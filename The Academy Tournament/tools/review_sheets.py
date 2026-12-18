"""Zoomed per-animation review sheets for frame-by-frame inspection.
  python tools/review_sheets.py <assets_dir> <out_dir>
"""
import sys, json
from pathlib import Path
from PIL import Image, ImageDraw

src = Path(sys.argv[1]); out = Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
man = json.loads((src / "frames.json").read_text())
CW, CH = 400, 380
for anim, info in man.items():
    if anim.startswith("_") or "derived_from" in info:
        continue
    n = info["frames"]
    files = sorted((src / anim).glob("*.png"))
    cols = 3 if n > 4 else 2
    if info.get("kind") == "fx":
        continue
    rows = (n + cols - 1) // cols
    sheet = Image.new("RGB", (cols * CW, rows * CH), (120, 124, 134))
    d = ImageDraw.Draw(sheet)
    for i, f in enumerate(files):
        im = Image.open(f).convert("RGBA")
        cell = Image.new("RGBA", (CW, CH), (120, 124, 134, 255))
        crop = im.crop((24, 60, 424, 440))
        cell.alpha_composite(crop.resize((CW, CH)) if False else crop.crop((0, 0, CW, CH)))
        x, y = (i % cols) * CW, (i // cols) * CH
        sheet.paste(cell.convert("RGB"), (x, y))
        d.line([(x, y + 416 - 60), (x + CW, y + 416 - 60)], fill=(255, 80, 80), width=1)   # feet baseline
        d.line([(x + 224 - 24, y), (x + 224 - 24, y + CH)], fill=(80, 255, 80), width=1)   # pivot
        d.text((x + 8, y + 6), f"{anim} #{i}", fill=(255, 255, 0))
    sheet.save(out / f"{anim}.png")
print("done")
