"""Automatic quality checks for every Lambda frame. Free and rerunnable.

  python tools/check_lambda.py                       # checks assets/lambda (v2) and assets/lambda_v1
  python tools/check_lambda.py --dirs assets/lambda  # just one set

Per frame: skin chroma drift from the card reference, silver (hair+suit) tint, pink/magenta
tint pixels, cyan glow hue, stray blobs, silhouette size against the animation median, contact
with the canvas edge, feet-level contact count, and (attacks) whether a hit anchor exists.
These are flags to help a human review; the visual review has the final say.
Writes docs/lambda_checks_v2.json.
"""
import argparse
import json
import statistics
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from lambda_color import masks, rgb_to_hsv, rgb_to_lab
from lambda_fix import REF_SKIN_AB

ROOT = Path(__file__).resolve().parents[1]
SKIN_FLAG_DE = 6.0       # skin chroma further than this from the reference is flagged
SILVER_FLAG = 3.0        # silver a/b chroma further than this from neutral is flagged
PINK_FLAG_PX = 100
SIZE_LO, SIZE_HI = 0.60, 1.55
STANDING = {"idle", "walk_forward", "block", "jab", "uppercut", "kick", "psi_bolt", "tech_drone", "hit", "victory"}


def frame_report(path: Path, anim: str, i: int, meta: dict):
    arr = np.array(Image.open(path).convert("RGBA"))
    rgb, al = arr[..., :3], arr[..., 3]
    m = masks(rgb, al)
    lab = rgb_to_lab(rgb)
    r = {"frame": i, "flags": []}
    solid = al > 160
    r["area"] = int(solid.sum())
    ys, xs = np.where(solid)
    r["bbox"] = [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1] if len(xs) else None
    # skin
    if m["skin"].sum() >= 30:
        s = lab[m["skin"]].mean(0)
        de = float(np.linalg.norm(s[1:] - REF_SKIN_AB))
        r["skin_lab"] = [round(float(v), 1) for v in s]
        r["skin_dE"] = round(de, 1)
        if de > SKIN_FLAG_DE:
            r["flags"].append(f"skin chroma drift dE={de:.1f}")
    else:
        r["skin_lab"], r["skin_dE"] = None, None
    # silver (hair + suit)
    if m["silver"].sum() > 200:
        sv = lab[m["silver"]].mean(0)
        r["silver_lab"] = [round(float(v), 1) for v in sv]
        if abs(sv[1]) > SILVER_FLAG or sv[2] > SILVER_FLAG or sv[2] < -6:
            r["flags"].append(f"silver tint a={sv[1]:.1f} b={sv[2]:.1f}")
    # pink
    r["pink_px"] = int(m["pink"].sum())
    if r["pink_px"] > PINK_FLAG_PX:
        r["flags"].append(f"pink/magenta tint {r['pink_px']} px")
    # cyan glow hue
    if m["cyan"].sum() > 40:
        h, _, _ = rgb_to_hsv(rgb)
        r["cyan_hue"] = round(float(h[m["cyan"]].mean()), 1)
        if not 170 <= r["cyan_hue"] <= 198:
            r["flags"].append(f"cyan hue {r['cyan_hue']}")
    r["cyan_px"] = int(m["cyan"].sum())
    # stray blobs
    lab_, n = ndimage.label(al > 120, structure=np.ones((3, 3)))
    if n:
        areas = ndimage.sum(al > 120, lab_, range(1, n + 1))
        main = int(np.argmax(areas)) + 1
        strays = []
        for k in range(1, n + 1):
            if k == main or areas[k - 1] < 120:
                continue
            blob = lab_ == k
            cyanish = float((m["cyan"] & blob).sum() + (rgb[..., 2][blob] > 215).sum()) / blob.sum()
            strays.append({"area": int(areas[k - 1]), "cyanish": round(min(1.0, cyanish), 2)})
        r["strays"] = strays
        for s_ in strays:
            if s_["cyanish"] < 0.5:
                r["flags"].append(f"detached non-glow blob {s_['area']} px (possible extra limb)")
    # canvas edge contact
    h, w = al.shape
    if len(xs) and (xs.min() <= 1 or ys.min() <= 1 or xs.max() >= w - 2 or ys.max() >= h - 2):
        r["flags"].append("touches canvas edge")
    # feet-level contacts
    if len(ys) and anim in STANDING:
        band = np.zeros_like(solid)
        band[ys.max() - 14:ys.max() + 1] = solid[ys.max() - 14:ys.max() + 1]
        band = ndimage.binary_dilation(band, iterations=3)
        n_feet = ndimage.label(band)[1]
        r["feet_contacts"] = int(n_feet)
        if n_feet >= 3:
            r["flags"].append(f"{n_feet} separate things at foot level (extra leg/boot?)")
    # attack anchor
    anchors = meta.get("hit_anchor")
    if anchors is not None and (i >= len(anchors) or anchors[i] is None) and anim in ("jab", "uppercut", "kick", "sweep"):
        r["flags"].append("no hit anchor found")
    return r


def check_dir(d: Path) -> dict:
    man = json.loads((d / "frames.json").read_text())
    out = {}
    for anim, meta in man.items():
        if anim.startswith("_") or "derived_from" in meta or meta.get("kind") == "fx":
            continue
        rows = []
        for i in range(meta["frames"]):
            rows.append(frame_report(d / anim / f"{anim}_{i:02d}.png", anim, i, meta))
        if anim in STANDING and len(rows) > 2:
            med = statistics.median(r["area"] for r in rows)
            for r in rows:
                ratio = r["area"] / med
                r["area_ratio"] = round(ratio, 2)
                if not SIZE_LO <= ratio <= SIZE_HI:
                    r["flags"].append(f"silhouette area x{ratio:.2f} of the animation median")
        out[anim] = rows
    return out


def summarize(res: dict) -> dict:
    n = sum(len(v) for v in res.values())
    bad = sum(1 for v in res.values() for r in v if r["flags"])
    de = [r["skin_dE"] for v in res.values() for r in v if r["skin_dE"] is not None]
    return {"frames": n, "flagged_frames": bad, "skin_dE_max": max(de), "skin_dE_mean": round(sum(de) / len(de), 1),
            "pink_frames": sum(1 for v in res.values() for r in v if r["pink_px"] > PINK_FLAG_PX)}


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dirs", nargs="*", default=["assets/lambda_v1", "assets/lambda"])
    ap.add_argument("--out", default="docs/lambda_checks_v2.json")
    args = ap.parse_args()
    result = {}
    for d in args.dirs:
        res = check_dir(ROOT / d)
        result[d] = {"summary": summarize(res), "frames": res}
        print(f"== {d}: {result[d]['summary']}")
        for anim, rows in res.items():
            for r in rows:
                if r["flags"]:
                    print(f"   {anim} #{r['frame']}: " + "; ".join(r["flags"]))
    (ROOT / args.out).parent.mkdir(exist_ok=True)
    (ROOT / args.out).write_text(json.dumps(result, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
