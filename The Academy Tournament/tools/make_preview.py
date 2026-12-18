"""Renders previews/lambda_preview_720p.mp4 offline: no game window, no screen capture.

  python tools/make_preview.py

Frames are drawn with Pillow from assets/lambda/, sound effects from assets/audio/*.wav are
mixed with numpy, and ffmpeg encodes 1280x720 / 30 fps H.264 + AAC. Nothing here costs money
(run tools/gen_sfx.py once beforehand to create the sound clips).
"""
import json
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
from scipy.io import wavfile

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "lambda"
AUDIO = ROOT / "assets" / "audio"
OUT = ROOT / "previews" / "lambda_preview_720p_v2.mp4"
W, H, FPS = 1280, 720, 30
S = 1.5                       # sprite scale (448px canvas -> 672px)
FLOOR_Y = 590
SR = 44100
CYAN = (110, 235, 255)
M = json.loads((ASSETS / "frames.json").read_text())
PX = M["_meta"]["pivot_x"]          # feet pivot inside a frame canvas
BY = M["_meta"]["baseline_y"]

FONT_PATH = "C:/Windows/Fonts/bahnschrift.ttf"


def font(size: int):
    try:
        return ImageFont.truetype(FONT_PATH, size)
    except OSError:
        return ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", size)


# ------------------------------------------------------------------ sprite cache

_sprites: dict = {}
_fx: dict = {}


def n_frames(anim: str) -> int:
    return M[anim]["frames"]


def sprite(anim: str, i: int) -> Image.Image:
    key = (anim, i)
    if key not in _sprites:
        src, idx = anim, i
        if anim == "walk_back":
            src, idx = "walk_forward", n_frames("walk_forward") - 1 - i
        im = Image.open(ASSETS / src / f"{src}_{idx:02d}.png").convert("RGBA")
        _sprites[key] = im.resize((round(im.width * S), round(im.height * S)), Image.LANCZOS)
    return _sprites[key]


def fx_frame(anim: str, i: int, scale: float) -> Image.Image:
    key = (anim, i, round(scale, 3))
    if key not in _fx:
        im = Image.open(ASSETS / anim / f"{anim}_{i:02d}.png").convert("RGB")
        _fx[key] = im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.LANCZOS)
    return _fx[key]


def strike_point(anim: str, i: int):
    """Hit anchor of a sprite frame relative to the feet pivot, in video pixels (x right, y down).
    Comes from frames.json (hit_anchor), found from the leading fist / foot / glow, not guessed here."""
    anchors = M[anim].get("hit_anchor")
    if anchors:
        j = i
        while j >= 0 and anchors[j] is None:     # no anchor on this frame: keep the last known one
            j -= 1
        if j >= 0:
            return anchors[j][0] * S, anchors[j][1] * S
    # animations without an anchor (block shield): right-most solid point
    a = np.asarray(sprite(anim, i))[..., 3]
    ys, xs = np.where(a > 160)
    xmax = xs.max()
    sel = ys[xs >= xmax - 6]
    return xmax - PX * S, float(np.median(sel)) - BY * S


# ------------------------------------------------------------------ backgrounds and helpers

_bg: dict = {}
_glow: dict = {}


def background(scroll: int) -> Image.Image:
    scroll %= 110
    if scroll in _bg:
        return _bg[scroll]
    im = Image.new("RGB", (W, H), (14, 16, 24))
    d = ImageDraw.Draw(im)
    for y in range(0, FLOOR_Y):  # soft vertical gradient wall
        k = y / FLOOR_Y
        d.line([(0, y), (W, y)], fill=(int(12 + 14 * k), int(14 + 22 * k), int(22 + 40 * k)))
    # distant pillars
    for i in range(-1, 8):
        x = i * 220 - (scroll * 0.25)
        d.rectangle([x, 120, x + 46, FLOOR_Y], fill=(16, 20, 32))
        d.rectangle([x + 44, 120, x + 47, FLOOR_Y], fill=(30, 70, 90))
    d.rectangle([0, FLOOR_Y, W, H], fill=(18, 20, 28))
    for j in range(1, 6):
        y = FLOOR_Y + j * j * 5
        d.line([(0, y), (W, y)], fill=(34, 56, 70))
    for i in range(-14, 26):
        x = W / 2 + i * 110 - scroll
        d.line([(x, FLOOR_Y), (W / 2 + (x - W / 2) * 2.8, H)], fill=(34, 56, 70))
    d.line([(0, FLOOR_Y), (W, FLOOR_Y)], fill=(80, 190, 215), width=2)
    _bg[scroll] = im
    return im


def radial(size: int, power: float = 2.2) -> np.ndarray:
    yy, xx = np.mgrid[-1:1:size * 1j, -1:1:size * 1j]
    r = np.clip(1 - np.sqrt(xx ** 2 + yy ** 2), 0, 1) ** power
    return r


def glow_img(level: int) -> Image.Image:
    if level not in _glow:
        r = radial(420, 2.4) * (0.10 + 0.012 * level)
        arr = np.dstack([r * 90, r * 220, r * 255]).clip(0, 255).astype(np.uint8)
        _glow[level] = Image.fromarray(arr, "RGB")
    return _glow[level]


_shadow = None


def shadow(width: int) -> Image.Image:
    global _shadow
    if _shadow is None:
        im = Image.new("L", (520, 90), 0)
        ImageDraw.Draw(im).ellipse([40, 25, 480, 65], fill=170)
        _shadow = im.filter(ImageFilter.GaussianBlur(14))
    return _shadow.resize((width, max(8, int(width * 90 / 520))), Image.LANCZOS)


def blit(dst: Image.Image, src: Image.Image, x: int, y: int) -> None:
    x0, y0 = max(x, 0), max(y, 0)
    x1, y1 = min(x + src.width, dst.width), min(y + src.height, dst.height)
    if x1 <= x0 or y1 <= y0:
        return
    crop = src.crop((x0 - x, y0 - y, x1 - x, y1 - y))
    if src.mode == "RGBA":
        dst.paste(crop.convert("RGB"), (x0, y0), crop.getchannel("A"))
    else:
        dst.paste(crop, (x0, y0))


def add_blit(dst: Image.Image, src: Image.Image, x: int, y: int) -> None:
    """Additive blend (light adds up, black adds nothing)."""
    x0, y0 = max(x, 0), max(y, 0)
    x1, y1 = min(x + src.width, dst.width), min(y + src.height, dst.height)
    if x1 <= x0 or y1 <= y0:
        return
    crop = src.crop((x0 - x, y0 - y, x1 - x, y1 - y)).convert("RGB")
    region = dst.crop((x0, y0, x1, y1))
    dst.paste(ImageChops.add(region, crop), (x0, y0))


_orb = None


def orb(size: int) -> Image.Image:
    r = radial(size, 1.6)
    arr = np.dstack([r * 160, r * 240, r * 255]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


# ------------------------------------------------------------------ the frame renderer

def render(st: dict) -> Image.Image:
    if st.get("title"):
        return render_title(st)
    scene = background(st.get("scroll", 0)).copy()
    x = int(st.get("x", W // 2))
    y = int(FLOOR_Y)
    lift = int(st.get("lift", 0))
    anim, fr = st.get("anim"), st.get("frame", 0)
    if anim:
        add_blit(scene, glow_img(st.get("glow", 6)), x - 210, y - 420 - lift // 2)
        sw = int(420 * max(0.45, 1 - lift / 420))
        sh = shadow(sw)
        scene.paste((0, 0, 0), (x - sh.width // 2, y - sh.height // 2 + 8), sh.point(lambda v: int(v * 0.8)))
        sp = sprite(anim, fr)
        blit(scene, sp, int(x - PX * S), int(y - BY * S - lift))
    for kind, a, b, c, d_ in st.get("fx", []):
        if kind == "frame":    # (kind, anim, frame, (x, y), scale)
            im = fx_frame(a, b, d_)
            ccx, ccy = M[a]["fx_center"][b]          # measured light centre of this effect frame
            add_blit(scene, im, int(round(c[0] - ccx * d_)), int(round(c[1] - ccy * d_)))
        elif kind == "orb":    # (kind, size, _, (x, y), _)
            im = orb(a)
            add_blit(scene, im, int(c[0] - im.width / 2), int(c[1] - im.height / 2))
    if st.get("shake", 0) > 0.5:
        k = st["shake"]
        dx, dy = int(np.sin(st["n"] * 2.7) * k), int(np.cos(st["n"] * 3.9) * k * 0.6)
        scene = ImageChops.offset(scene, dx, dy)
    if st.get("flash", 0) > 0.01:
        scene = Image.blend(scene, Image.new("RGB", (W, H), (200, 245, 255)), min(1.0, st["flash"]))
    draw_hud(scene, st)
    if st.get("fade", 0) > 0.01:
        scene = Image.blend(scene, Image.new("RGB", (W, H), (0, 0, 0)), min(1.0, st["fade"]))
    return scene


def text_glow(im: Image.Image, xy, text, fnt, fill=(235, 250, 255), glow=CYAN, anchor="mm", blur=10):
    layer = Image.new("RGB", im.size, (0, 0, 0))
    ImageDraw.Draw(layer).text(xy, text, font=fnt, fill=glow, anchor=anchor)
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    im.paste(ImageChops.add(im, layer))
    ImageDraw.Draw(im).text(xy, text, font=fnt, fill=fill, anchor=anchor)


_f = {}


def F(size: int):
    if size not in _f:
        _f[size] = font(size)
    return _f[size]


def draw_hud(im: Image.Image, st: dict) -> None:
    d = ImageDraw.Draw(im)
    d.text((34, 30), "LAMBDA", font=F(26), fill=(150, 225, 240))
    d.text((34 + 118, 36), "ANIMATION TEST", font=F(17), fill=(110, 150, 165))
    label = st.get("label")
    if label:
        text_glow(im, (W // 2, 655), label, F(54))
        sub = st.get("sub")
        if sub:
            ImageDraw.Draw(im).text((W // 2, 700), sub, font=F(20), fill=(130, 175, 190), anchor="mm")
    if st.get("combo"):
        text_glow(im, (W - 70, 90), f"{st['combo']} HIT" + ("S" if st["combo"] > 1 else ""), F(46), anchor="rm", blur=8)


def render_title(st: dict) -> Image.Image:
    im = background(0).copy()
    t = st["title_t"]
    # Lambda idle on the right, glowing
    add_blit(im, glow_img(8), 1000 - 210, 330 - 210 + 120)
    add_blit(im, glow_img(8), 1000 - 210, 330 - 210 + 120)
    sp = sprite("idle", int(t * 8) % n_frames("idle"))
    blit(im, sp, int(1030 - PX * S), int(FLOOR_Y - BY * S))
    k = min(1.0, t / 0.8)
    text_glow(im, (135, 270), "LAMBDA", F(140), anchor="lm", blur=16)
    ImageDraw.Draw(im).line([(135, 355), (135 + int(520 * k), 355)], fill=(110, 235, 255), width=3)
    ImageDraw.Draw(im).text((140, 400), "ANIMATION TEST", font=F(44), fill=(215, 240, 250), anchor="lm")
    ImageDraw.Draw(im).text((140, 462), "Apex Institute / Vista Valley", font=F(30), fill=(120, 170, 185), anchor="lm")
    return im if st.get("fade", 0) < 0.01 else Image.blend(im, Image.new("RGB", (W, H), (0, 0, 0)), min(1.0, st["fade"]))


# ------------------------------------------------------------------ recorder and segments

class Rec:
    def __init__(self):
        self.states: list = []
        self.sfx_events: list = []

    @property
    def now(self) -> float:
        return len(self.states) / FPS

    def push(self, st: dict) -> None:
        st["n"] = len(self.states)
        self.states.append(st)

    def sfx(self, t: float, name: str, gain: float = 1.0) -> None:
        self.sfx_events.append((t, name, gain))

    def run(self, dur: float, fn) -> None:
        for i in range(round(dur * FPS)):
            self.push(fn(i / FPS))


def sub_text(anim: str, fr: int) -> str:
    return f"{n_frames(anim) if anim != 'walk_back' else n_frames('walk_forward')} frames  -  {M[anim]['fps']} fps  -  frame {fr + 1}"


def base(anim, fr, label=None, x=W // 2, **kw) -> dict:
    st = dict(anim=anim, frame=fr, x=x, label=label, glow=6 + int(3 * np.sin(len(str(kw)) + fr)))
    if label and anim in M:
        st["sub"] = sub_text(anim, fr)
    st.update(kw)
    return st


def impact_fx(t: float, ts: float, pos, scale=0.5):
    """Small additive impact flash + screen shake + white flash, starting at ts."""
    dt = t - ts
    out = {"fx": [], "flash": 0.0, "shake": 0.0}
    if 0 <= dt < 0.25:
        p = pos(t) if callable(pos) else pos
        out["fx"].append(("frame", "fx_psi_impact", min(2, int(dt * 12)), p, scale))
    if 0 <= dt < 0.12:
        out["flash"] = 0.22 * (1 - dt / 0.12)
    if 0 <= dt < 0.22:
        out["shake"] = 9 * (1 - dt / 0.22)
    return out


def merge(a: dict, b: dict) -> dict:
    a = dict(a)
    a["fx"] = a.get("fx", []) + b["fx"]
    a["flash"] = max(a.get("flash", 0), b["flash"])
    a["shake"] = max(a.get("shake", 0), b["shake"])
    return a


# events per animation: (frame, sound, gain, impact_scale or None)
STRIKES = {
    "jab": [(0, "whoosh", 0.7, None), (1, "punch", 1.0, 0.45)],
    "uppercut": [(1, "whoosh", 0.8, None), (3, "punch", 1.0, 0.55)],
    "kick": [(1, "whoosh", 0.8, None), (2, "kick", 1.0, 0.6)],
    "sweep": [(1, "whoosh", 0.8, None), (2, "kick", 0.9, 0.5)],
    "block": [(1, "block", 1.0, 0.5)],
    "hit": [(0, "punch", 1.0, 0.0)],
}


def rep_oneshot(rec: Rec, anim: str, label: str, x=W // 2, hold=0.45, gap=0.3, combo=None):
    fps, n = M[anim]["fps"], n_frames(anim)
    t0 = rec.now
    strikes = STRIKES.get(anim, [])
    for fr, snd, gain, _sc in strikes:
        rec.sfx(t0 + fr / fps, snd, gain)

    def fn(t):
        fr = min(int(t * fps), n - 1)
        st = base(anim, fr, label, x)
        for sfr, _snd, _g, sc in strikes:
            if sc is not None:
                def at(tt, sfr=sfr, sc=sc):
                    cur = min(int(tt * fps), n - 1)    # follows the anchor of the frame being shown
                    if sc > 0:
                        p = strike_point(anim, max(cur, sfr))
                        return (x + p[0], FLOOR_Y + p[1])
                    return (x - 20, FLOOR_Y - 330)
                st = merge(st, impact_fx(t, sfr / fps, at, sc if sc > 0 else 0.7))
        if anim == "hit":   # extra: a hit makes her flicker
            st["glow"] = 12 if int(t * 20) % 2 == 0 else 2
        return st

    rec.run(n / fps + hold, fn)
    rec.run(gap, lambda t: base("idle", int(t * 8) % n_frames("idle"), label, x))


def seg_loop(rec: Rec, anim: str, label: str, loops: int, scroll_speed=0.0, steps=()):
    fps, n = M[anim]["fps"], n_frames(anim)
    t0 = rec.now
    for k in range(loops):
        for fr in steps:
            rec.sfx(t0 + (k * n + fr) / fps, "footstep", 0.55)
    start = 0

    def fn(t):
        fr = int(t * fps) % n
        return base(anim, fr, label, scroll=int(t * scroll_speed))

    rec.run(loops * n / fps, fn)


def seg_jump(rec: Rec, label="JUMP", reps=2):
    for _ in range(reps):
        t0 = rec.now
        dur = 0.8
        rec.sfx(t0 + 0.02, "whoosh", 0.6)
        rec.sfx(t0 + dur, "footstep", 0.8)

        def fn(t):
            u = min(t / dur, 1.0)
            fr = min(3, int(u * 4))
            return base("jump", fr, label, lift=int(4 * 200 * u * (1 - u)))

        rec.run(dur + 0.35, fn)
        rec.run(0.3, lambda t: base("idle", int(t * 8) % 6, label))


def seg_psi(rec: Rec, label="PSI BOLT", reps=2, x=430):
    fps, n = M["psi_bolt"]["fps"], n_frames("psi_bolt")
    for _ in range(reps):
        t0 = rec.now
        rec.sfx(t0, "psi_bolt", 0.95)
        t_fire = t0 + 5 / fps
        release = strike_point("psi_bolt", 5)
        px0, py = x + release[0] - 30, FLOOR_Y + release[1]
        speed = 900.0
        t_hit = (1180 - px0) / speed
        rec.sfx(t_fire + t_hit, "flash", 1.0)
        total = 5 / fps + t_hit + 0.7

        def fn(t):
            fr = min(int(t * fps), n - 1)
            st = base("psi_bolt", fr, label, x)
            tf = t - 5 / fps
            if tf >= 0 and tf < t_hit:
                px = px0 + speed * tf
                st["fx"] = [("frame", "fx_psi_projectile", int(tf * 12) % 4, (px, py), 0.95)]
            elif tf >= t_hit:
                st = merge(st, impact_fx(t, 5 / fps + t_hit, (1180, py), 1.5))
            return st

        rec.run(total, fn)
        rec.run(0.25, lambda t: base("idle", int(t * 8) % 6, label, x))


def seg_drone(rec: Rec, label="TECH DRONE", reps=2, x=430):
    fps, n = M["tech_drone"]["fps"], n_frames("tech_drone")
    for _ in range(reps):
        t0 = rec.now
        rec.sfx(t0 + 0.1, "drone", 0.9)
        t_launch = 5 / fps
        pos = strike_point("tech_drone", 5)
        px0, py = x + pos[0], FLOOR_Y + pos[1]
        speed = 700.0
        t_hit = (1150 - px0) / speed
        rec.sfx(t0 + t_launch + t_hit, "flash", 0.5)
        total = t_launch + t_hit + 0.6

        def fn(t):
            st = base("tech_drone", min(int(t * fps), n - 1), label, x)
            tf = t - t_launch
            if 0 <= tf < t_hit:
                px = px0 + speed * tf
                st["fx"] = [("orb", 64, 0, (px, py - 10 * np.sin(tf * 12)), 0)] + \
                           [("orb", 28, 0, (px - 26 * k, py), 0) for k in range(1, 5)]
            elif tf >= t_hit:
                st = merge(st, impact_fx(t, t_launch + t_hit, (1150, py), 0.8))
            return st

        rec.run(total, fn)
        rec.run(0.25, lambda t: base("idle", int(t * 8) % 6, label, x))


def seg_fx(rec: Rec, reps=3):
    """The two effect sheets on their own, additive over the arena."""
    for _ in range(reps):
        t0 = rec.now
        speed, y = 800.0, 380
        t_hit = (1100 - 200) / speed
        rec.sfx(t0 + 0.02, "psi_bolt", 0.7)
        rec.sfx(t0 + t_hit, "flash", 1.0)

        def fn(t):
            st = dict(label="EFFECTS", sub="psi projectile (4 frames loop)  +  impact (3 frames)", fx=[])
            if t < t_hit:
                st["fx"] = [("frame", "fx_psi_projectile", int(t * 12) % 4, (200 + speed * t, y), 1.2)]
            else:
                st = merge(st, impact_fx(t, t_hit, (1100, y), 2.0))
            return st

        rec.run(t_hit + 0.8, fn)


def seg_combo(rec: Rec):
    """Walk in, jab, uppercut, kick, psi bolt. Gameplay-style, no holds."""
    x = 260.0
    hits = 0
    walk_speed = 250.0
    # walk in
    t0 = rec.now
    for k in (0, 3):
        for loop in range(2):
            rec.sfx(t0 + (loop * 6 + k) / 10, "footstep", 0.5)
    pos0 = x

    def walk(t):
        return base("walk_forward", int(t * 10) % 6, "COMBO", int(pos0 + walk_speed * t), scroll=0)

    rec.run(1.2, walk)
    x = pos0 + walk_speed * 1.2
    for anim, name in (("jab", "JAB"), ("uppercut", "UPPERCUT"), ("kick", "KICK")):
        hits += 1
        fps, n = M[anim]["fps"], n_frames(anim)
        t0 = rec.now
        for fr, snd, gain, _sc in STRIKES[anim]:
            rec.sfx(t0 + fr / fps, snd, gain)
        xx, cnt = int(x), hits

        def fn(t, anim=anim, name=name, fps=fps, n=n, xx=xx, cnt=cnt):
            st = base(anim, min(int(t * fps), n - 1), name, xx, combo=cnt)
            for sfr, _s, _g, sc in STRIKES[anim]:
                if sc:
                    def at(tt, sfr=sfr, anim=anim, fps=fps, n=n, xx=xx):
                        p = strike_point(anim, max(min(int(tt * fps), n - 1), sfr))
                        return (xx + p[0], FLOOR_Y + p[1])
                    st = merge(st, impact_fx(t, sfr / fps, at, sc))
            return st

        rec.run(n / fps + 0.12, fn)
        x += 22
    # back off a step then psi bolt
    hits += 1
    fps, n = M["psi_bolt"]["fps"], n_frames("psi_bolt")
    t0 = rec.now
    rec.sfx(t0, "psi_bolt", 0.95)
    release = strike_point("psi_bolt", 5)
    px0, py = x + release[0] - 30, FLOOR_Y + release[1]
    speed = 950.0
    t_hit = (1190 - px0) / speed
    rec.sfx(t0 + 5 / fps + t_hit, "flash", 1.0)
    xx, cnt = int(x), hits

    def psi(t):
        st = base("psi_bolt", min(int(t * fps), n - 1), "PSI BOLT", xx, combo=cnt - 1)
        tf = t - 5 / fps
        if 0 <= tf < t_hit:
            st["fx"] = [("frame", "fx_psi_projectile", int(tf * 12) % 4, (px0 + speed * tf, py), 0.95)]
        elif tf >= t_hit:
            st = merge(st, impact_fx(t, 5 / fps + t_hit, (1190, py), 1.7))
            st["combo"] = cnt
        else:
            st["combo"] = cnt - 1
        return st

    rec.run(5 / fps + t_hit + 0.8, psi)
    # victory
    t0 = rec.now
    rec.sfx(t0 + 0.05, "victory", 0.9)
    vf, vn = M["victory"]["fps"], n_frames("victory")
    rec.run(vn / vf + 1.2, lambda t: base("victory", min(int(t * vf), vn - 1), "VICTORY", xx, combo=cnt))


def build_timeline() -> Rec:
    rec = Rec()
    # title card
    rec.run(3.6, lambda t: dict(title=True, title_t=t, fade=max(0.0, 1 - t / 0.5) + max(0.0, (t - 3.1) / 0.5)))
    segs_start = []

    def seg(fn, *a, **k):
        start = len(rec.states)
        fn(*a, **k)
        segs_start.append((start, len(rec.states)))

    seg(seg_loop, rec, "idle", "IDLE", 3)
    seg(seg_loop, rec, "walk_forward", "WALK FORWARD", 4, scroll_speed=250, steps=(0, 3))
    seg(seg_loop, rec, "walk_back", "WALK BACK", 4, scroll_speed=-200, steps=(0, 3))
    for _ in range(3):
        fps, n = M["crouch"]["fps"], n_frames("crouch")
        rec.run(n / fps + 0.45, lambda t: base("crouch", min(int(t * fps), n - 1), "CROUCH"))
        rec.run(0.3, lambda t: base("idle", int(t * 8) % 6, "CROUCH"))
    segs_start.append((0, 0))
    seg(seg_jump, rec)
    for anim, label, reps in (("block", "BLOCK", 3), ("jab", "JAB", 3), ("uppercut", "UPPERCUT", 3),
                              ("kick", "KICK", 3), ("sweep", "SWEEP", 3)):
        for _ in range(reps):
            rep_oneshot(rec, anim, label)
    seg(seg_psi, rec)
    seg(seg_drone, rec)
    seg(seg_fx, rec, 2)
    for _ in range(3):
        rep_oneshot(rec, "hit", "HIT", hold=0.4)
    # KO: stays down, then she is back up
    for _ in range(2):
        fps, n = M["ko"]["fps"], n_frames("ko")
        t0 = rec.now
        rec.sfx(t0 + 0.05, "whoosh", 0.6)
        rec.sfx(t0 + 3 / fps, "ko_thud", 1.0)

        def ko(t):
            st = base("ko", min(int(t * fps), n - 1), "KO")
            if 3 / fps <= t < 3 / fps + 0.25:
                st["shake"] = 11 * (1 - (t - 3 / fps) / 0.25)
            return st

        rec.run(n / fps + 1.0, ko)
        rec.run(0.25, lambda t: base("idle", int(t * 8) % 6, "KO"))
    for _ in range(2):
        t0 = rec.now
        rec.sfx(t0 + 0.05, "victory", 0.85)
        vf, vn = M["victory"]["fps"], n_frames("victory")
        rec.run(vn / vf + 1.0, lambda t: base("victory", min(int(t * vf), vn - 1), "VICTORY"))
        rec.run(0.25, lambda t: base("idle", int(t * 8) % 6, "VICTORY"))
    seg_combo(rec)
    # end: fade out on the victory pose
    n_end = round(2.2 * FPS)
    last = dict(rec.states[-1])
    for i in range(n_end):
        st = dict(last)
        st.update(label=None, combo=None, fade=min(1.0, i / n_end), flash=0, shake=0, fx=[])
        rec.push(st)
    # short fade-in at the start of every segment is handled by brief dips
    for i in range(1, len(rec.states)):
        a, b = rec.states[i - 1], rec.states[i]
        if a.get("label") != b.get("label") and not a.get("title") and not b.get("title") and b.get("label"):
            for k in range(4):
                if i + k < len(rec.states) and not rec.states[i + k].get("fade"):
                    rec.states[i + k]["fade"] = 0.5 * (1 - k / 4)
    return rec


# ------------------------------------------------------------------ audio

def load_clip(name: str) -> np.ndarray:
    sr, x = wavfile.read(AUDIO / f"{name}.wav")
    assert sr == SR
    return x.astype(np.float32) / 32768.0


def mix_audio(events, duration: float, path: Path) -> None:
    out = np.zeros(int(duration * SR) + SR, dtype=np.float32)
    cache = {}
    for t, name, gain in events:
        clip = cache.setdefault(name, load_clip(name))
        i = int(t * SR)
        if i < 0 or i >= len(out):
            continue
        seg = clip[: len(out) - i] * gain
        out[i:i + len(seg)] += seg
    out = out[: int(duration * SR)]
    # gentle fades so the file starts and ends cleanly, then normalise
    f = int(0.02 * SR)
    out[:f] *= np.linspace(0, 1, f)
    out[-int(0.6 * SR):] *= np.linspace(1, 0, int(0.6 * SR))
    peak = np.abs(out).max()
    out = np.tanh(out / max(peak, 1e-6) * 1.4) / np.tanh(1.4) * 0.89
    stereo = np.stack([out, out], axis=1)
    wavfile.write(path, SR, (stereo * 32767).astype(np.int16))


# ------------------------------------------------------------------ main

def main() -> None:
    rec = build_timeline()
    dur = len(rec.states) / FPS
    print(f"timeline: {len(rec.states)} frames = {dur:.1f} s, {len(rec.sfx_events)} sound events")
    OUT.parent.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "mix.wav"
        mix_audio(rec.sfx_events, dur, wav)
        cmd = ["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
               "-r", str(FPS), "-i", "-", "-i", str(wav),
               "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p",
               "-c:a", "aac", "-b:a", "192k", "-shortest",
               "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:v", "+bitexact", "-flags:a", "+bitexact",
               "-bsf:v", "filter_units=remove_types=6", "-metadata", "title=Lambda animation test",
               "-movflags", "+faststart", str(OUT)]
        p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
        for i, st in enumerate(rec.states):
            p.stdin.write(render(st).tobytes())
            if i % 300 == 0:
                print(f"  rendered {i}/{len(rec.states)}", flush=True)
        p.stdin.close()
        p.wait()
    # blank the encoder name that the mp4 codec descriptor carries (same length, file stays valid)
    data = OUT.read_bytes()
    tag = b"\x0cLavc libx264"
    if tag in data:
        OUT.write_bytes(data.replace(tag, b"\x00" * len(tag)))
    print("wrote", OUT, f"{OUT.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
