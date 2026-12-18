"""Draws the Final Boss's pixel-art banner: assets/textures/skull_frog.png"""
from pathlib import Path
from PIL import Image

# R = red cloth, G = gold trim, W = bone, K = black
ART = [
    "GGGGGGGGGGGGGGGGGG",
    "GRRRRRRRRRRRRRRRRG",
    "GRRRRRRRRRRRRRRRRG",
    "GRRWWWRRRRRRWWWRRG",
    "GRWWWWWRRRRWWWWWRG",
    "GRWKKKWRRRRWKKKWRG",
    "GRWKRKWWWWWWKRKWRG",
    "GRWKKKWWWWWWKKKWRG",
    "GRWWWWWWWWWWWWWWRG",
    "GRWWWWWKWWKWWWWWRG",
    "GRWWWWWWWWWWWWWWRG",
    "GRWKKKKKKKKKKKKWRG",
    "GRWKWKWKWKWKWKKWRG",
    "GRRWKKKKKKKKKKWRRG",
    "GRRRWWWWWWWWWWRRRG",
    "GRRRRRRRRRRRRRRRRG",
    "GRRRRRRRRRRRRRRRRG",
    "GRRRRRRRRRRRRRRRRG",
    "GGRRRRRRRRRRRRRRGG",
    "G.GGRRRRRRRRRRGG.G",
]
C = {"R": (120, 0, 28, 255), "G": (255, 179, 0, 255), "W": (240, 232, 214, 255),
     "K": (14, 0, 10, 255), ".": (120, 0, 28, 255)}
img = Image.new("RGBA", (18, len(ART)))
for y, row in enumerate(ART):
    for x, ch in enumerate(row):
        img.putpixel((x, y), C[ch])
out = Path(__file__).resolve().parents[1] / "assets" / "textures" / "skull_frog.png"
img.resize((img.width * 16, img.height * 16), Image.NEAREST).save(out)
print("wrote", out)
