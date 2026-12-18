"""Draws the game icon: assets/icon/icon.png and icon.ico"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

S = 512
art = Image.new("RGBA", (S, S))
d = ImageDraw.Draw(art)
green, dark = (125, 255, 60, 255), (12, 4, 28, 255)
d.ellipse((60, 150, 452, 450), fill=green)                 # head
for x in (150, 362):
    d.ellipse((x - 92, 58, x + 92, 242), fill=green)       # eye bumps
for x in (150, 362):
    d.rounded_rectangle((x - 82, 108, x + 82, 204), 40, fill=dark, outline=(255, 43, 214, 255), width=12)
    d.line((x - 40, 137, x + 8, 137), fill=(0, 229, 255, 255), width=16)
d.line((228, 146, 284, 146), fill=(255, 43, 214, 255), width=14)  # sunglasses bridge
d.arc((150, 210, 362, 390), 20, 160, fill=dark, width=18)         # smug smile

out = Image.new("RGBA", (S, S))
ImageDraw.Draw(out).rounded_rectangle((0, 0, S - 1, S - 1), 110, fill=dark, outline=(0, 229, 255, 255), width=16)
small = Image.new("RGBA", (S, S))
small.paste(art.resize((440, 440), Image.LANCZOS), (36, 42))
out = Image.alpha_composite(out, small.filter(ImageFilter.GaussianBlur(20)))  # neon glow
out = Image.alpha_composite(out, small)
folder = Path(__file__).resolve().parents[1] / "assets" / "icon"
folder.mkdir(parents=True, exist_ok=True)
icon = out.resize((256, 256), Image.LANCZOS)
icon.save(folder / "icon.png")
icon.save(folder / "icon.ico", sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
print("wrote", folder)
