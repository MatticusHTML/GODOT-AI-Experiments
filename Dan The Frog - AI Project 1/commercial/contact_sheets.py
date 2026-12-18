"""Pulls one frame from the middle of every shot out of a rendered movie and lays them out in labelled sheets."""
import json
import subprocess
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
movie, outdir = Path(sys.argv[1]), Path(sys.argv[2])
outdir.mkdir(parents=True, exist_ok=True)
tl = json.loads((HERE / "timeline.json").read_text())
marks = [("LOGO", 2.2), ("LOGO slam", 4.3)]
for i, s in enumerate(tl["shots"]):
    marks.append((f"#{i} {s['kind']} {s.get('level', '')}{s.get('scene', '')}{s.get('car', '')}", s["t"] + s["dur"] * 0.55))
marks.append(("END CARD", tl["end_card"] + 2.0))
font = ImageFont.truetype("C:/Windows/Fonts/consolab.ttf", 15)
frames = []
for label, t in marks:
    png = outdir / f"m{len(frames):02d}.png"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", f"{t:.2f}", "-i", str(movie), "-frames:v", "1", str(png)], check=True)
    im = Image.open(png).convert("RGB").resize((480, 270))
    banner = Image.new("RGB", (480, 292), (0, 0, 0))
    banner.paste(im, (0, 22))
    ImageDraw.Draw(banner).text((4, 3), f"{t:5.1f}s  {label}", font=font, fill=(255, 255, 0))
    frames.append(banner)
per = 12
for n in range(0, len(frames), per):
    sheet = Image.new("RGB", (4 * 480, 3 * 292), (30, 30, 30))
    for k, im in enumerate(frames[n:n + per]):
        sheet.paste(im, ((k % 4) * 480, (k // 4) * 292))
    sheet.save(outdir / f"sheet{n // per}.png")
print(len(frames), "frames,", (len(frames) + per - 1) // per, "sheets")
