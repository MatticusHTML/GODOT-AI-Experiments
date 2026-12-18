"""Draws THE NEON FROG RACER as a neon sign, and animates it.

  python commercial/make_logo.py still     -> the transparent PNG logo
  python commercial/make_logo.py intro     -> frames for the 5 second intro (sign boots up, slams at 4.0 s)
  python commercial/make_logo.py endcard   -> frames for the end card

It uses the game's own pixel font (assets/fonts/retro.png) so the spelling is exact.
Frames go to a work folder; commercial/assemble.py turns them into video.
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
COMMERCIAL = Path(__file__).resolve().parents[2] / "Commercial"   # the one place this folder is spelled out
assert COMMERCIAL.is_dir(), f"Commercial folder not found at {COMMERCIAL}"   # never create a mistyped sibling folder
OUT = COMMERCIAL
WORK = Path.home() / "AppData" / "Local" / "Temp" / "claude" / "s" / "516599926442" / "scratchpad" / "commercial_work"
W, H = 1920, 1080
FPS = 30

PINK = (255, 43, 214)
CYAN = (0, 229, 255)
YELLOW = (255, 225, 77)
GREEN = (57, 255, 20)
WHITE = (255, 255, 255)


# --- The pixel font ------------------------------------------------------------------------

def load_font() -> dict:
    atlas = Image.open(ROOT / "assets" / "fonts" / "retro.png").convert("RGBA")
    glyphs = {}
    for line in (ROOT / "assets" / "fonts" / "retro.fnt").read_text().splitlines():
        if line.startswith("char "):
            f = dict(p.split("=") for p in line.split()[1:])
            ch = chr(int(f["id"]))
            if ch.isupper() or ch.isdigit() or ch in ".!":
                x, y, w, h = int(f["x"]), int(f["y"]), int(f["width"]), int(f["height"])
                glyphs[ch] = atlas.crop((x, y, x + w, y + h)).getchannel("A")
    return glyphs


GLYPHS = load_font()
UNIT = 6  # one font "pixel" is 6 pixels in the atlas


def letter_mask(ch: str, scale: float) -> Image.Image:
    g = GLYPHS[ch]
    size = (round(g.width * scale / UNIT * 1.0), round(g.height * scale / UNIT * 1.0))
    return g.resize(size, Image.NEAREST)


# --- Neon drawing ----------------------------------------------------------------------------

def glow(mask: Image.Image, color: tuple, tube: float, body: float = 0.07) -> tuple[np.ndarray, tuple[int, int]]:
    """A glowing hollow outline of a shape. Returns a float image (RGB, may exceed 1) and the margin added."""
    pad = 130
    m = Image.new("L", (mask.width + 2 * pad, mask.height + 2 * pad), 0)
    m.paste(mask, (pad, pad))
    t = max(3, int(tube))
    inner = m.filter(ImageFilter.MinFilter(2 * t + 1 if (2 * t + 1) % 2 else 2 * t + 2))
    outline = ImageChops.subtract(m, inner)                    # the glowing tube along the edge
    core_filter = max(3, int(t * 0.5) * 2 + 1)
    core = ImageChops.subtract(outline, outline.filter(ImageFilter.MinFilter(core_filter)))  # hot center line
    col = np.array(color, dtype=np.float32) / 255.0
    tube_a = np.asarray(outline, dtype=np.float32)[..., None] / 255.0
    core_a = np.asarray(core, dtype=np.float32)[..., None] / 255.0
    body_a = np.asarray(inner, dtype=np.float32)[..., None] / 255.0
    img = tube_a * col * 1.25 + core_a * np.array([1, 1, 1], np.float32) * 0.55 + body_a * col * body
    halo = 0
    for radius, weight in [(7, 0.9), (20, 0.75), (48, 0.55)]:
        blurred = np.asarray(outline.filter(ImageFilter.GaussianBlur(radius)), dtype=np.float32)[..., None] / 255.0
        halo = halo + blurred * col * weight * (1.0 + radius / 35.0)
    return img + halo, (pad, pad)


class Piece:
    """One glowing part of the sign (a letter, the frog, a stripe) that can flicker on by itself."""

    def __init__(self, name: str, mask: Image.Image, at: tuple[int, int], color: tuple, tube: float, start: float):
        self.name = name
        self.patch, (px, py) = glow(mask, color, tube)
        self.x = at[0] - px
        self.y = at[1] - py
        self.start = start
        self.color = color
        rng = random.Random(hash(name) & 0xFFFF)
        # A strip of 0/1 values, 30 per second, that makes the tube stutter on.
        self.stutter = [1 if rng.random() < 0.38 + 0.08 * i else 0 for i in range(10)]
        self.buzz = rng.random() * 6.28

    def level(self, t: float) -> float:
        """How lit this piece is at time t: 0.07 (a dark tube) to 1.0."""
        if t < self.start:
            return 0.07
        k = int((t - self.start) * 30)
        if k < len(self.stutter):
            return 0.07 + 0.93 * self.stutter[k] * (0.55 + 0.45 * ((k % 3) / 2.0))
        return 0.94 + 0.06 * math.sin(t * 38.0 + self.buzz) * math.sin(t * 7.0)


def text_pieces(text: str, scale: float, center_x: int, top: int, color: tuple, tube: float, first_start: float, step: float) -> tuple[list[Piece], int]:
    advance = 6 * scale
    width = len(text) * advance - scale
    x = center_x - width / 2.0
    pieces = []
    for i, ch in enumerate(text):
        if ch != " ":
            mask = letter_mask(ch, scale)
            pieces.append(Piece(f"{text}-{i}", mask, (round(x), top), color, tube, first_start + i * step))
        x += advance
    return pieces, round(7 * scale)


def frog_emblem(size: int) -> Image.Image:
    """A line-art frog head with sunglasses, as one mask per color."""
    s = 3
    base = size * s
    layers = {}
    for name in ["head", "glasses"]:
        layers[name] = Image.new("L", (base, base), 0)
    d = ImageDraw.Draw(layers["head"])
    w = int(base * 0.045)
    d.ellipse((base * 0.08, base * 0.30, base * 0.92, base * 0.92), outline=255, width=w)           # head
    for cx in (0.30, 0.70):
        d.arc((base * (cx - 0.17), base * 0.08, base * (cx + 0.17), base * 0.42), 160, 380, fill=255, width=w)  # the tops of the eyes
    d.arc((base * 0.26, base * 0.55, base * 0.74, base * 0.86), 20, 160, fill=255, width=w)         # smile
    d.ellipse((base * 0.44, base * 0.50, base * 0.47, base * 0.53), fill=255)
    d.ellipse((base * 0.53, base * 0.50, base * 0.56, base * 0.53), fill=255)
    g = ImageDraw.Draw(layers["glasses"])
    for cx in (0.30, 0.70):
        g.rounded_rectangle((base * (cx - 0.15), base * 0.20, base * (cx + 0.15), base * 0.39), radius=int(base * 0.04), outline=255, width=int(w * 1.1))
    g.line((base * 0.45, base * 0.28, base * 0.55, base * 0.28), fill=255, width=w)
    for n in layers:
        layers[n] = layers[n].resize((size, size), Image.LANCZOS)
    return layers


def build_logo(k: float = 1.0, dy: int = 0) -> list[Piece]:
    """The whole sign. `k` shrinks or grows it, `dy` moves it down (pixels)."""
    pieces = []
    layers = frog_emblem(int(370 * k))
    cx = W // 2
    frog_x = cx - int(185 * k)
    pieces.append(Piece("frog-head", layers["head"], (frog_x, int(30 * k) + dy), GREEN, 8 * k, 0.55))
    pieces.append(Piece("frog-glasses", layers["glasses"], (frog_x, int(30 * k) + dy), PINK, 7 * k, 1.0))
    top1 = int(430 * k) + dy
    line1, h1 = text_pieces("THE NEON FROG", 17 * k, cx, top1, PINK, 8 * k, 1.35, 0.075)
    top2 = top1 + h1 + int(45 * k)
    line2, h2 = text_pieces("RACER", 30 * k, cx, top2, CYAN, 11 * k, 2.45, 0.16)
    pieces += line1 + line2
    # Racing stripes on each side of RACER
    y = top2 + h2 // 2
    half = int(5 * 6 * 30 * k / 2)
    bar_w = int(360 * k)
    for n, (color, shift) in enumerate([(YELLOW, -26), (PINK, 26)]):
        for side in (-1, 1):
            bar = Image.new("L", (bar_w, max(8, int(22 * k))), 255)
            x = cx + half + int(60 * k) if side > 0 else cx - half - int(60 * k) - bar_w
            pieces.append(Piece(f"stripe-{n}-{side}", bar, (x, y + int(shift * k)), color, 5 * k, 3.3 + 0.08 * n))
    return pieces


def render_layer(pieces: list[Piece], t: float, only_lit: bool = False) -> np.ndarray:
    """All the sign pieces added together on a transparent (black) 1920x1080 canvas."""
    canvas = np.zeros((H, W, 3), dtype=np.float32)
    for p in pieces:
        level = 1.0 if only_lit else p.level(t)
        h, w = p.patch.shape[:2]
        x0, y0 = max(p.x, 0), max(p.y, 0)
        x1, y1 = min(p.x + w, W), min(p.y + h, H)
        if x1 > x0 and y1 > y0:
            canvas[y0:y1, x0:x1] += p.patch[y0 - p.y:y1 - p.y, x0 - p.x:x1 - p.x] * level
    return canvas


# --- Backdrop: a retro sunset over a scrolling grid ---------------------------------------------

def build_backdrop() -> np.ndarray:
    ys = np.linspace(0, 1, H, dtype=np.float32)[:, None, None]
    sky = np.array([[0.015, 0.0, 0.05]], np.float32) * (1 - ys) + np.array([[0.20, 0.02, 0.30]], np.float32) * ys ** 2.2
    img = np.broadcast_to(sky, (H, W, 3)).copy()
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    cx, cy, r = W / 2, H * 0.64, 250
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    sun = np.clip((r - d) / 6.0, 0, 1)
    band = ((yy - (cy - r)) / (2 * r))
    slits = (np.sin(band * 60.0) > -0.2 + band * 1.1).astype(np.float32)
    top = np.array([1.0, 0.85, 0.2], np.float32)
    bottom = np.array([1.0, 0.1, 0.55], np.float32)
    mix = np.clip(band, 0, 1)[..., None]
    sun_color = top * (1 - mix) + bottom * mix
    img += (sun * np.where(band > 0.35, slits, 1.0))[..., None] * sun_color * 0.34
    img[int(cy):] *= 0.18  # below the horizon is the dark floor
    return np.clip(img, 0, 2)


def grid_overlay(t: float) -> np.ndarray:
    """Perspective floor lines, scrolling toward the camera."""
    img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(img)
    horizon = int(H * 0.64)
    for k in range(-24, 25):
        d.line([(W / 2 + k * 14, horizon), (W / 2 + k * 190, H)], fill=150, width=2)
    phase = (t * 0.9) % 1.0
    for n in range(14):
        z = (n + phase) / 14.0
        y = horizon + (H - horizon) * z ** 2.4
        d.line([(0, y), (W, y)], fill=int(170 * z), width=2)
    blur = img.filter(ImageFilter.GaussianBlur(1.2))
    a = np.asarray(blur, dtype=np.float32)[..., None] / 255.0
    return a * np.array([0.9, 0.2, 1.0], np.float32) * 0.8


def stars(rng: random.Random) -> np.ndarray:
    img = np.zeros((H, W, 3), np.float32)
    for _ in range(160):
        x, y = rng.randrange(W), rng.randrange(int(H * 0.55))
        img[y:y + 2, x:x + 2] += rng.uniform(0.3, 1.0)
    return img


# --- Putting frames together ----------------------------------------------------------------------

def to_image(arr: np.ndarray) -> Image.Image:
    # Soft "filmic" roll-off so bright neon doesn't just clip to flat white.
    mapped = 1.0 - np.exp(-arr * 1.15)
    return Image.fromarray((np.clip(mapped, 0, 1) * 255).astype(np.uint8))


def intro_frames(folder: Path) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    pieces = build_logo(1.0, 80)
    backdrop = build_backdrop()
    star = stars(random.Random(3))
    total = 5.0
    for f in range(int(total * FPS)):
        t = f / FPS
        frame = backdrop * (0.12 + 0.88 * min(1.0, max(0.0, (t - 0.9) / 2.2))) + star * 0.5
        frame = frame + grid_overlay(t) * min(1.0, t / 1.5)
        sign = render_layer(pieces, t)
        punch = 1.0
        if t >= 4.0:
            e = t - 4.0
            punch = 1.0 + 0.07 * math.exp(-e * 11.0) * math.cos(e * 24.0)
            sign = sign * (1.0 + 1.5 * math.exp(-e * 9.0))  # brighter for a moment
        if abs(punch - 1.0) > 0.002:
            im = to_image(sign * 0.5)
            w2, h2 = round(W * punch), round(H * punch)
            im = im.resize((w2, h2), Image.BILINEAR).crop(((w2 - W) // 2, (h2 - H) // 2, (w2 - W) // 2 + W, (h2 - H) // 2 + H))
            sign = np.asarray(im, dtype=np.float32) / 255.0 * 2.0
        frame = frame + sign
        if t >= 3.95:
            e = t - 4.0
            streak = np.zeros((H, W, 3), np.float32)
            row = int(H * 0.55)
            length = int(min(1.0, max(0.0, (e + 0.05) * 5.0)) * W)
            streak[row - 3:row + 3, W // 2 - length // 2:W // 2 + length // 2] = np.array([0.7, 1.0, 1.0])
            streak = np.asarray(Image.fromarray((np.clip(streak, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5)), dtype=np.float32) / 255.0
            frame = frame + streak * 2.0 * math.exp(-max(e, 0) * 5.0)
            frame = frame + max(0.0, 0.55 - max(e, 0.0) * 3.2)  # the flash
        to_image(frame).save(folder / f"f{f:04d}.png")


def endcard_frames(folder: Path) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    pieces = build_logo(0.78, 34)
    for p in pieces:
        p.start = -1.0
    small = []
    backdrop = build_backdrop()
    star = stars(random.Random(5))
    font = {}
    total = 6.0
    # Tagline lines, built from the same pixel font.
    def line(text: str, scale: float, y: int, color: tuple, start: float) -> list[Piece]:
        got, _ = text_pieces(text, scale, W // 2, y, color, max(3, scale * 0.3), start, 0.03)
        return got
    tag = line("NEON. FROG. RACING.", 9, 735, YELLOW, 0.3)
    soon = line("COMING SOON", 7, 820, WHITE, 1.2)
    for f in range(int(total * FPS)):
        t = f / FPS
        frame = backdrop + star * 0.5 + grid_overlay(t + 2.0)
        frame = frame + render_layer(pieces, 10.0) * (0.96 + 0.04 * math.sin(t * 38.0))
        frame = frame + render_layer(tag, t) + render_layer(soon, t)
        if t < 0.25:
            frame = frame + (0.25 - t) * 4.0
        fade = min(1.0, max(0.0, (total - t) / 0.6))
        to_image(frame * fade).save(folder / f"f{f:04d}.png")


def still(path: Path) -> None:
    pieces = build_logo()
    lit = render_layer(pieces, 10.0, only_lit=True)
    rgb = 1.0 - np.exp(-lit * 1.15)
    alpha = np.clip(rgb.max(axis=2) * 1.35, 0, 1)
    color = np.where(alpha[..., None] > 0.001, rgb / np.maximum(alpha[..., None], 1e-4), 0)
    rgba = np.dstack([np.clip(color, 0, 1), alpha])
    img = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA")
    img = img.crop(img.getbbox())
    pad = 40
    out = Image.new("RGBA", (img.width + 2 * pad, img.height + 2 * pad), (0, 0, 0, 0))
    out.paste(img, (pad, pad))
    path.parent.mkdir(parents=True, exist_ok=True)
    out.save(path)


if __name__ == "__main__":
    what = sys.argv[1]
    if what == "still":
        still(OUT / "logo" / "the_neon_frog_racer_logo.png")
    elif what == "intro":
        intro_frames(WORK / "intro")
    elif what == "endcard":
        endcard_frames(WORK / "endcard")
    print("done", what)
