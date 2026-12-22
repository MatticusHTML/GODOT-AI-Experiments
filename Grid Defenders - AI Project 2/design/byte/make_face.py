"""Byte's picture: only the face screen, in the look of the Discord icon GIF Matticus likes.

  python design/byte/make_face.py      writes assets/portraits/pixel.webp (still) and assets/portraits/pixel_faces.webp
                                       (a strip of faces; scripts/game.gd plays them as a live picture)
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
N, PITCH, OX, OY = 512, 28, 7, 5          # picture size, cell size and grid start, as in the GIF


def eyes(dx=0, dy=0):
    return {(x + dx, y + dy): (0.55 if (x in (6, 13) and y == 5) else 1.0) for x in (4, 5, 6, 11, 12, 13) for y in range(5, 9)}


SMILE = {(5, 11): 1.0, (12, 11): 1.0, **{(x, 12): 1.0 for x in range(6, 12)}}
BLINK = {(x, 7): 1.0 for x in (4, 5, 6, 11, 12, 13)}
JOY = {(4, 7): 1.0, (5, 6): 1.0, (6, 7): 1.0, (11, 7): 1.0, (12, 6): 1.0, (13, 7): 1.0}


def mouth(top, bottom, a, b):
    m = {}
    for y in range(top, bottom + 1):
        for x in range(a, b + 1):
            if y == bottom and bottom - top > 1 and x in (a, b):
                continue                                                  # rounded at the bottom
            m[(x, y)] = 1.0 if y in (top, bottom) or x in (a, b) else 0.5
    return m


LAUGH = mouth(10, 12, 5, 12)
FACES = [                                  # the order is used in scripts/game.gd
    {**eyes(), **SMILE}, {**eyes(-1), **SMILE}, {**eyes(1), **SMILE}, {**eyes(1, -1), **SMILE}, {**BLINK, **SMILE}, {**JOY, **LAUGH},
    {**eyes(), **mouth(11, 12, 6, 11)}, {**eyes(), **mouth(10, 12, 6, 11)}, {**eyes(), **mouth(10, 13, 6, 11)}, {**BLINK, **mouth(10, 12, 6, 11)},
]


def draw(cells):
    lit = np.zeros((N, N))
    for (x, y), v in cells.items():
        lit[OY + y * PITCH:OY + y * PITCH + 24, OX + x * PITCH:OX + x * PITCH + 24] = v
    li = Image.fromarray((lit * 255).astype("uint8"))
    g1 = np.asarray(li.filter(ImageFilter.GaussianBlur(9))) / 255.0
    g2 = np.asarray(li.filter(ImageFilter.GaussianBlur(24))) / 255.0
    out = np.ones((N, N, 3)) * np.array([4, 14, 8])
    yy, xx = np.mgrid[0:N, 0:N]
    out[((xx - OX) % PITCH >= 24) | ((yy - OY) % PITCH >= 24)] = (1, 6, 3)      # the unlit pixels of the screen
    out += (g1 * 0.8 + g2 * 1.15)[..., None] * np.array([62, 190, 104])
    k = lit[..., None]
    out = out * (1 - k) + k * np.array([172, 247, 205])
    out *= np.where(yy % 4 < 2, 1.0, 0.93)[..., None]
    im = Image.fromarray(np.clip(out, 0, 255).astype("uint8"))
    return im.crop((49, 47, 465, 463))                                    # a little closer, so it reads at small sizes


if __name__ == "__main__":
    P = ROOT / "assets" / "portraits"
    faces = [draw(f) for f in FACES]
    faces[0].resize((512, 512), Image.LANCZOS).save(P / "pixel.webp", "WEBP", quality=92, method=6)
    strip = Image.new("RGB", (256 * len(faces), 256))
    for i, f in enumerate(faces):
        strip.paste(f.resize((256, 256), Image.LANCZOS), (256 * i, 0))
    strip.save(P / "pixel_faces.webp", "WEBP", quality=92, method=6)
