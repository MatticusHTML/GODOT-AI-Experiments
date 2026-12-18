"""Turns raw/<anim>.png sheets into clean game frames. Free: no API calls, safe to re-run.

  python tools/process_lambda.py            # every sheet found in raw/
  python tools/process_lambda.py --only idle jab

Steps: slice the grid -> remove the background (real alpha, magenta key, or rembg for
white) -> one scale per sheet matched to idle -> feet on a fixed baseline and a fixed
horizontal pivot -> assets/lambda/<anim>/<anim>_NN.png + frames.json + previews.
"""
import argparse
import json
import statistics
from pathlib import Path

import numpy as np
from PIL import Image

from lambda_anims import ANIMS
from lambda_fix import correct_colors, find_anchor, fx_center

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "raw"
OUT = ROOT / "assets" / "lambda"
PREV = ROOT / "previews"

CANVAS_W = 640        # frame canvas (v2: wider, so long kicks / blasts are not clipped)
CANVAS_H = 448
CANVAS = CANVAS_H
BASELINE = 416        # feet row inside the canvas
PIVOT_X = 256
TARGET_H = 330        # standing height in pixels, picked from idle
FX_SCALE = 0.5
BG_PREVIEW = (24, 27, 36, 255)

_rembg = {}


def rembg_cutout(img: Image.Image) -> Image.Image:
    from rembg import new_session, remove
    if "s" not in _rembg:
        _rembg["s"] = new_session("isnet-general-use")
    return remove(img, session=_rembg["s"])


def magenta_key(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = np.minimum(r, b) - g
    alpha = np.clip(1.0 - (m - 60.0) / 120.0, 0.0, 1.0)
    spill = np.clip(m, 0, None)
    r2 = np.clip(r - spill * 0.9, 0, 255)
    b2 = np.clip(b - spill * 0.9, 0, 255)
    out = np.dstack([r2, g, b2, alpha * 255.0]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def background_kind(sheet: Image.Image) -> str:
    rgba = sheet.convert("RGBA")
    px = [rgba.getpixel(p) for p in [(2, 2), (rgba.width - 3, 2), (2, rgba.height - 3), (rgba.width - 3, rgba.height - 3)]]
    if all(p[3] < 10 for p in px):
        return "alpha"
    if all(p[0] > 200 and p[2] > 200 and p[1] < 80 for p in px):
        return "magenta"
    return "other"


def cutout(cell: Image.Image, kind: str) -> Image.Image:
    if kind == "alpha":
        return cell.convert("RGBA")
    if kind == "magenta":
        return magenta_key(cell)
    return rembg_cutout(cell.convert("RGB"))


def drop_edge_slivers(img: Image.Image) -> Image.Image:
    """Removes small pieces that touch the cell edge: they are bleed from the neighbouring cell."""
    from scipy import ndimage
    arr = np.array(img)
    mask = arr[..., 3] > 24
    labels, n = ndimage.label(mask, structure=np.ones((3, 3)))
    if n < 2:
        return img
    areas = ndimage.sum(mask, labels, range(1, n + 1))
    biggest = max(areas)
    h, w = mask.shape
    for i in range(1, n + 1):
        ys, xs = np.where(labels == i)
        touches = xs.min() <= 1 or ys.min() <= 1 or xs.max() >= w - 2 or ys.max() >= h - 2
        if touches and areas[i - 1] < 0.15 * biggest:
            arr[labels == i] = 0
    return Image.fromarray(arr, "RGBA")


def drop_fx_strays(cell: Image.Image) -> Image.Image:
    """Removes light that belongs to the neighbouring cell (spark tips cut by the cell border)."""
    from scipy import ndimage
    arr = np.array(cell.convert("RGB"))
    lum = arr.max(-1)
    lab, n = ndimage.label(lum > 28, structure=np.ones((3, 3)))
    if n < 2:
        return cell
    areas = ndimage.sum(lum > 28, lab, range(1, n + 1))
    big = max(areas)
    h, w = lum.shape
    for i in range(1, n + 1):
        ys, xs = np.where(lab == i)
        if (xs.min() <= 1 or ys.min() <= 1 or xs.max() >= w - 2 or ys.max() >= h - 2) and areas[i - 1] < 0.25 * big:
            grow = ndimage.binary_dilation(lab == i, iterations=3)
            arr[grow] = 0
    return Image.fromarray(arr, "RGB")


def bbox_of(img: Image.Image, thresh: int = 24):
    a = np.asarray(img)[..., 3]
    ys, xs = np.where(a > thresh)
    if len(xs) == 0:
        return None
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def pivot_x(img: Image.Image, mode: str) -> float:
    a = np.asarray(img)[..., 3].astype(np.float32)
    h = a.shape[0]
    if mode == "torso":
        # upper-body band: ignores legs and long extended limbs below it
        band = a[int(h * 0.12):int(h * 0.55)]
    else:
        band = a
    cols = band.sum(axis=0)
    if cols.sum() <= 0:
        return img.width / 2
    return float((cols * np.arange(len(cols))).sum() / cols.sum())


def slice_cells(sheet: Image.Image, spec: dict):
    cw, ch = sheet.width // spec["cols"], sheet.height // spec["rows"]
    for i in range(spec["frames"]):
        c, r = i % spec["cols"], i // spec["cols"]
        yield sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))


def extract_char(name: str, spec: dict) -> dict:
    sheet = Image.open(RAW / f"{name}.png")
    kind = background_kind(sheet)
    cuts, warns = [], []
    for i, cell in enumerate(slice_cells(sheet, spec)):
        cut = drop_edge_slivers(cutout(cell, kind))
        bb = bbox_of(cut)
        if bb is None:
            warns.append(f"cell {i}: empty")
            continue
        if bb[0] <= 2 or bb[1] <= 2 or bb[2] >= cut.width - 2 or bb[3] >= cut.height - 2:
            warns.append(f"cell {i}: touches the cell edge (may be clipped)")
        if bb[2] >= cut.width - 2:
            # light/beam runs into the cell edge: fade it out softly instead of leaving a hard cut line
            arr = np.array(cut)
            ramp = np.clip((cut.width - np.arange(cut.width)) / 70.0, 0, 1)
            arr[..., 3] = (arr[..., 3] * np.minimum(1.0, ramp)[None, :]).astype(np.uint8)
            cut = Image.fromarray(arr, "RGBA")
            warns.append(f"cell {i}: beam reached the right cell edge, faded out softly")
            bb = bbox_of(cut)
        cuts.append((cut.crop(bb), bb))
    heights = [bb[3] - bb[1] for _, bb in cuts]
    cell_h = sheet.height // spec["rows"]
    return {"cuts": cuts, "kind": kind, "warns": warns, "cell_h": cell_h,
            "median_h": statistics.median(heights) if heights else 1}


def build_frame(cut: Image.Image, scale: float, pivot_mode: str) -> tuple:
    w, h = max(1, round(cut.width * scale)), max(1, round(cut.height * scale))
    small = cut.resize((w, h), Image.LANCZOS)
    px = pivot_x(small, pivot_mode)
    x, y = round(PIVOT_X - px), BASELINE - h
    canvas = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    clipped = x < 0 or y < 0 or x + w > CANVAS_W
    canvas.alpha_composite(small, (max(x, 0), max(y, 0)), (max(-x, 0), max(-y, 0)))
    return canvas, clipped


def make_gif(frames, fps, path: Path, loop: bool, bg=BG_PREVIEW, size=None):
    rendered = []
    for f in frames:
        bgimg = Image.new("RGBA", f.size, bg)
        bgimg.alpha_composite(f)
        im = bgimg.convert("RGB")
        if size:
            im = im.resize(size, Image.LANCZOS)
        rendered.append(im)
    hold = rendered + ([rendered[-1]] * 4 if not loop else [])
    rendered[0].save(path, save_all=True, append_images=hold[1:], duration=int(1000 / fps),
                     loop=0 if loop else 1, disposal=2)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*")
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    PREV.mkdir(exist_ok=True)

    names = [n for n in ANIMS if (RAW / f"{n}.png").exists() and (not args.only or n in args.only)]
    extracted = {n: extract_char(n, ANIMS[n]) for n in names if ANIMS[n].get("kind", "char") == "char"}

    # scale: idle defines the standing height; other standing sheets are matched to it
    scales = {n: TARGET_H / e["median_h"] for n, e in extracted.items() if ANIMS[n]["standing"]}
    # Sheets with crouching / airborne / lying poses cannot be matched by height. The model draws
    # a standing figure at a fairly constant fraction of the cell height, so use that instead.
    fracs = [e["median_h"] / e["cell_h"] for n, e in extracted.items() if ANIMS[n]["standing"]]
    frac = statistics.median(fracs) if fracs else 0.85
    manifest_path = OUT / "frames.json"
    manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() and args.only else {}
    manifest["_meta"] = {"version": 2, "canvas_w": CANVAS_W, "canvas_h": CANVAS_H, "baseline_y": BASELINE, "pivot_x": PIVOT_X, "faces": "right"}

    for name in names:
        spec = ANIMS[name]
        folder = OUT / name
        folder.mkdir(parents=True, exist_ok=True)
        for old in folder.glob("*.png"):
            old.unlink()
        frames, notes = [], []
        extra = {}
        if name in extracted:
            e = extracted[name]
            s = scales.get(name) or TARGET_H / (frac * e["cell_h"]) * spec.get("scale_mul", 1.0)
            for i, (cut, _bb) in enumerate(e["cuts"]):
                frame, clipped = build_frame(cut, s, spec["pivot"])
                if clipped:
                    notes.append(f"frame {i} clipped by the canvas")
                frame, cinfo = correct_colors(frame)
                extra.setdefault("color", []).append(cinfo)
                if spec.get("anchor"):
                    a = find_anchor(frame, spec["anchor"][i] if isinstance(spec["anchor"], list) else spec["anchor"])
                    extra.setdefault("hit_anchor", []).append(
                        None if a is None else [round(a[0] - PIVOT_X, 1), round(a[1] - BASELINE, 1)])
                frames.append(frame)
            notes += e["warns"]
            info = f"bg={e['kind']} scale={s:.3f}"
        else:  # fx: black background, kept as RGB for additive blend
            sheet = Image.open(RAW / f"{name}.png").convert("RGB")
            for cell in slice_cells(sheet, spec):
                # v2: centre every effect frame on its own light centroid (the model drew them a
                # little off centre inside their cells, which made the impact look misplaced)
                (ccx, ccy), _t, _h = fx_center(cell)
                bw = cell.width
                bh = cell.width if cell.height > cell.width * 1.4 else cell.height
                bx, by = (round(ccx - bw / 2) if bh == bw else 0), round(ccy - bh / 2)  # long bolts: only centre vertically
                cell = cell.crop((bx, by, bx + bw, by + bh))
                cell = drop_fx_strays(cell)
                cell = cell.resize((round(cell.width * FX_SCALE), round(cell.height * FX_SCALE)), Image.LANCZOS)
                frames.append(cell.convert("RGBA"))
            cs = [fx_center(f) for f in frames]
            extra["fx_center"] = [[round(c[0][0], 1), round(c[0][1], 1)] for c in cs]
            extra["fx_head_x"] = [round(c[2], 1) for c in cs]
            extra["fx_size"] = [frames[0].width, frames[0].height]
            extra["fx_touches_border"] = [c[1] for c in cs]
            for i, c in enumerate(cs):
                if c[1]:
                    notes.append(f"fx frame {i}: bright light touches the frame border")
            info = "fx on black"
        for i, f in enumerate(frames):
            f.save(folder / f"{name}_{i:02d}.png")
        manifest[name] = {"frames": len(frames), "fps": spec["fps"], "loop": spec["loop"],
                          "kind": spec.get("kind", "char"), "notes": notes, **extra}
        make_gif(frames, spec["fps"], PREV / f"{name}_v2.gif", spec["loop"], size=(CANVAS_W // 2, CANVAS_H // 2) if name in extracted else None)
        print(f"{name:18s} {len(frames)} frames  {info}  {'; '.join(notes) if notes else ''}")

    if "walk_forward" in manifest:
        manifest["walk_back"] = {"derived_from": "walk_forward", "reverse": True, "fps": 10, "loop": True,
                                 "kind": "char", "frames": manifest["walk_forward"]["frames"]}
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")

    # contact sheet from everything on disk
    rows = []
    for n in ANIMS:
        folder = OUT / n
        files = sorted(folder.glob("*.png")) if folder.exists() else []
        if files:
            rows.append((n, [Image.open(f).convert("RGBA") for f in files]))
    if rows:
        cell, label_w = 220, 130
        maxcols = max(len(fr) for _, fr in rows)
        sheet = Image.new("RGBA", (label_w + maxcols * cell, len(rows) * cell), BG_PREVIEW)
        from PIL import ImageDraw
        d = ImageDraw.Draw(sheet)
        for r, (n, fr) in enumerate(rows):
            d.text((8, r * cell + cell // 2 - 6), n, fill=(210, 230, 240, 255))
            for c, f in enumerate(fr):
                t = f.resize((cell, round(cell * f.height / f.width)), Image.LANCZOS)
                sheet.alpha_composite(t, (label_w + c * cell, r * cell))
        sheet.convert("RGB").save(PREV / "contact_sheet_v2.png")
        print("contact sheet:", PREV / "contact_sheet_v2.png")


if __name__ == "__main__":
    main()
