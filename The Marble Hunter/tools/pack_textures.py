"""Copies the textures the game uses into assets/ as compact .webp files, and makes the wood and siding variants.
py tools/pack_textures.py <folder with the ground textures> <folder with the painted images> <folder with the baby textures>"""
import sys, os, glob
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
A, AI, BT = sys.argv[1:4]; HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); P = lambda *a: os.path.join(HERE, "assets", *a)
def save(im, path, q=90): os.makedirs(os.path.dirname(path), exist_ok=True); im.save(path, quality=q, method=4)
for n in "asphalt bark brick concrete forest grass metal paving slate soil stonewall".split():
    save(Image.open(f"{A}/{n}_albedo.png").convert("RGB"), P("town/tex", n + ".webp")); save(Image.open(f"{A}/{n}_normal.png").convert("RGB"), P("town/tex", n + "_n.webp"), 94)
pl = np.asarray(Image.open(f"{A}/planks_albedo.png").convert("RGB")).astype(float) / 255; l = pl @ (.3, .59, .11); l = (l - l.min()) / (np.percentile(l, 99) - l.min()); l = np.clip(l, 0, 1)[..., None]
save(Image.fromarray((np.clip(np.array([.13, .085, .055]) * (1 - l) + np.array([.62, .46, .32]) * l, 0, 1) * 255).astype(np.uint8)), P("town/tex/wood.webp")); save(Image.open(f"{A}/planks_normal.png").convert("RGB"), P("town/tex/wood_n.webp"), 94)
def normal(im, k): g = np.asarray(im.convert("L")).astype(float) / 255; g = ndi.gaussian_filter(g, 1.0, mode="wrap"); dx = ndi.sobel(g, 1, mode="wrap") * k; dy = ndi.sobel(g, 0, mode="wrap") * k; n = np.dstack([-dx, dy, np.ones_like(g)]); n /= np.linalg.norm(n, axis=2)[..., None]; return Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8))
sd = Image.open(f"{AI}/siding.png").convert("RGB"); save(sd, P("town/tex/siding.webp")); save(normal(sd, 1.4), P("town/tex/siding_n.webp"), 94)
for n in ("signs", "blocks"): save(Image.open(f"{AI}/{n}.png").convert("RGB"), P("town/tex", n + ".webp"))
for f in glob.glob(f"{AI}/m_*.png"): save(Image.open(f).convert("RGB"), P("marbles", os.path.basename(f)[2:-4] + ".webp"), 92)
for n in ("menu_bg", "select_bg"): save(Image.open(f"{AI}/{n}.png").convert("RGB"), P("ui", n + ".webp"), 94)
save(Image.open(f"{AI}/logo.png"), P("ui/logo.webp"), 95)
for b in ("giggles", "peekaboo", "lullaby"):
    for k in ("color", "normal", "rough"): im = Image.open(f"{BT}/{b}_{k}.png").convert("RGB"); save(im.resize((1024, 1024), 1) if k == "rough" else im, P("babies", f"{b}_{k}.webp"), 93)
# warning marks painted on the ground: ring, sweep, lane, and a soft dot
S = 512; y, x = np.mgrid[0:S, 0:S]; x = (x + .5) / S * 2 - 1; y = (y + .5) / S * 2 - 1; r = np.hypot(x, y); a = np.arctan2(x, -y)
band = lambda v, c, w, s=.012: np.clip((w - np.abs(v - c)) / s, 0, 1); inn = lambda v, e, s=.012: np.clip((e - v) / s, 0, 1)
def mark(n, m): save(Image.fromarray(np.dstack([np.full((S, S, 3), 255, np.uint8), (np.clip(m, 0, 1) * 255).astype(np.uint8)]), "RGBA"), P("ui", n + ".webp"), 95)
mark("mark_ring", band(r, .92, .05) + inn(r, .9) * (.16 + .34 * r ** 3) + band(r, .5, .012) * .6)
arc = inn(np.abs(a), 1.45, .02) * inn(r, .97); mark("mark_sweep", arc * (r > .22) * (.18 + .3 * r ** 2 + band(r, .92, .045) + .5 * (np.sin(r * 26 - a * 3) > .55) * .5))
mark("mark_lane", inn(np.abs(x), .96) * inn(np.abs(y), .98) * (.16 + band(np.abs(x), .88, .06) + .7 * (np.abs(((y * 6 + np.abs(x) * 1.6) % 1) - .5) < .13)))
print("textures packed")
