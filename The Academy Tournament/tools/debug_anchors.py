"""Proof strips for effect centering. For every frame of an attack: the sprite, the impact flash placed
exactly like the viewer/video place it, a RED cross at the hit anchor and a GREEN cross at the measured
centre of the flash as it was actually drawn. Prints and stores the distance between the two.

  python tools/debug_anchors.py            # writes previews/debug_anchors/<anim>.png + docs/lambda_anchor_proof.json
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageChops

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "lambda"
OUT = ROOT / "previews" / "debug_anchors"
M = json.loads((ASSETS / "frames.json").read_text())
PX, BY = M["_meta"]["pivot_x"], M["_meta"]["baseline_y"]
SCALE = 0.8          # impact flash scale used on strikes
STRIKE = {"jab": 1, "uppercut": 3, "kick": 2, "sweep": 2}
LAST = {"jab": 2, "uppercut": 3, "kick": 3, "sweep": 3}   # last frame the flash follows the anchor
CW, CH = 560, 560


def anchor_of(anim, i):
    a = M[anim].get("hit_anchor")
    if not a:
        return None
    while i >= 0 and a[i] is None:
        i -= 1
    return None if i < 0 else (a[i][0], a[i][1])


def draw_cross(d, x, y, col, r=10):
    d.line([(x - r, y), (x + r, y)], fill=col, width=2)
    d.line([(x, y - r), (x, y + r)], fill=col, width=2)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    proof = {}
    fx_imgs = [Image.open(ASSETS / "fx_psi_impact" / f"fx_psi_impact_{k:02d}.png").convert("RGB") for k in range(3)]
    for anim, sfr in STRIKE.items():
        n = M[anim]["frames"]
        sheet = Image.new("RGB", (CW * n, CH), (20, 22, 30))
        rows = []
        for i in range(n):
            spr = Image.open(ASSETS / anim / f"{anim}_{i:02d}.png").convert("RGBA")
            tile = Image.new("RGB", (CW, CH), (20, 22, 30))
            # sprite placed so the feet pivot sits at (tx, ty)
            tx, ty = 200, CH - 130
            bg = tile.convert("RGBA")
            bg.alpha_composite(spr, (tx - PX, ty - BY))
            tile = bg.convert("RGB")
            a = anchor_of(anim, i)
            d = ImageDraw.Draw(tile)
            d.text((8, 6), f"{anim} #{i}", fill=(255, 255, 0))
            if a is not None and sfr <= i <= LAST[anim]:        # flash follows the anchor while the strike is held
                ax, ay = tx + a[0], ty + a[1]
                fx = fx_imgs[1 if i == sfr else min(2, 1 + (i - sfr))]
                c = M["fx_psi_impact"]["fx_center"][1 if i == sfr else min(2, 1 + (i - sfr))]
                fxs = fx.resize((round(fx.width * SCALE), round(fx.height * SCALE)), Image.LANCZOS)
                px, py = round(ax - c[0] * SCALE), round(ay - c[1] * SCALE)
                layer = Image.new("RGB", tile.size, (0, 0, 0))
                layer.paste(fxs, (px, py))
                tile = ImageChops.add(tile, layer)
                arr = np.asarray(layer).astype(np.float32)
                lum = arr.max(-1) ** 2
                ys, xs = np.mgrid[0:lum.shape[0], 0:lum.shape[1]]
                gx, gy = float((lum * xs).sum() / lum.sum()), float((lum * ys).sum() / lum.sum())
                dist = float(np.hypot(gx - ax, gy - ay))
                d = ImageDraw.Draw(tile)
                draw_cross(d, ax, ay, (255, 40, 40), 14)
                draw_cross(d, gx, gy, (40, 255, 40), 8)
                rows.append({"frame": i, "anchor": [round(ax - tx, 1), round(ay - ty, 1)],
                             "flash_centre_offset_px": round(dist, 2)})
                d.text((8, 22), f"anchor->flash centre: {dist:.1f}px", fill=(200, 255, 200))
            elif a is not None:
                ax, ay = tx + a[0], ty + a[1]
                draw_cross(d, ax, ay, (255, 40, 40), 14)
                d.text((8, 22), "anchor only (before strike)", fill=(200, 200, 200))
                rows.append({"frame": i, "anchor": [round(a[0], 1), round(a[1], 1)], "flash_centre_offset_px": None})
            sheet.paste(tile, (i * CW, 0))
        sheet.save(OUT / f"{anim}.png")
        proof[anim] = rows
        worst = max((r["flash_centre_offset_px"] for r in rows if r["flash_centre_offset_px"] is not None), default=None)
        print(f"{anim:9s} strike frame {sfr}: worst flash-centre offset {worst} px  -> {OUT / (anim + '.png')}")
    (ROOT / "docs" / "lambda_anchor_proof.json").write_text(json.dumps(proof, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
