"""Lays out Hollow Pines, the big neighborhood: hills, streets, sidewalks, garden paths and where every house and prop stands.
Writes assets/town/{height.bin, maps.png, layout.json} and a map to look at.   py tools/build_town.py
x = east, z = south, meters. The town is 208 x 208 m (the old one was 104 x 104); the ground goes on to 160 m from the middle."""
import json, math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT = os.path.join(HERE, "assets", "town"); os.makedirs(OUT, exist_ok=True)
R = random.Random(77); EXT = 160; PX = 4; N = EXT * 2 * PX; HALF = 104
ROAD, WALK = 4.2, 6.3                                            # half width of the street, outer edge of the sidewalk

ROADS = {
    "main": [(-175, 15), (-104, 12), (-70, 6), (-30, 4), (0, 2), (35, 0), (70, -4), (104, -10), (175, -17)],
    "pine": [(-22, -175), (-16, -104), (-10, -70), (-4, -36), (0, 2), (4, 36), (2, 66), (-6, 104), (-13, 175)],
    "cradle": [(-8.6, -63), (20, -66), (48, -62), (62, -46), (65, -22), (66, -3.6)],
    "lullaby": [(-62, 5.4), (-66, 28), (-62, 50), (-44, 63), (-20, 66), (2.1, 64)],
    "manor": [(-8.8, -64), (-34, -62), (-56, -64), (-72, -70)],
}


def smooth(p, step=1.0):
    p = [np.array(q, float) for q in p]; p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]; out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        n = max(2, int(np.linalg.norm(c - b) / step))
        for i in range(n):
            t = i / n; out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-2]); return np.array(out)


road = {k: smooth(v) for k, v in ROADS.items()}
W2 = lambda x, z: ((x + EXT) * PX, (z + EXT) * PX)


def dist_to(draw):
    im = Image.new("L", (N, N), 0); draw(ImageDraw.Draw(im)); m = np.array(im) > 0
    return (ndi.distance_transform_edt(~m) - ndi.distance_transform_edt(m)) / PX


CUL = (-75, -71.5, 8.0)
def d_center(d):
    for p in road.values(): d.line([W2(*q) for q in p], fill=255, width=1)
center = np.abs(dist_to(d_center)); X, Z = np.meshgrid((np.arange(N) + .5) / PX - EXT, (np.arange(N) + .5) / PX - EXT)
rd = np.minimum(center - ROAD, np.hypot(X - CUL[0], Z - CUL[1]) - CUL[2])                      # distance to the curb, minus = on the street
at = lambda a, x, z: float(a[int(np.clip((z + EXT) * PX, 0, N - 1)), int(np.clip((x + EXT) * PX, 0, N - 1))])

# ------------------------------------------------------------------ houses: model, x, z, siding color, yaw (None = faces the street)
C = dict(cream=(.93, .86, .68), blue=(.42, .56, .72), green=(.46, .60, .48), white=(.95, .95, .92), red=(.62, .22, .18), yellow=(.95, .78, .42), lilac=(.68, .58, .78), teal=(.36, .62, .62), rose=(.85, .58, .55), grey=(.60, .62, .66), tan=(.78, .66, .50), manor=(.33, .32, .38))
SIZE = dict(craftsman=(12.8, 14.5), colonial=(12.4, 10.6), victorian=(12.6, 15), ranch=(15.4, 11.6), barnhouse=(9.8, 15), bungalow=(9.4, 13), manor=(16, 16.5), church=(10.4, 19.5), shop_milk=(12.6, 12.4), shop_sweet=(12.6, 12.4), watertower=(10, 10), gazebo=(7.4, 7.4))
H = [("colonial", -86, -8, "white"), ("craftsman", -45, -13, "green"), ("victorian", -23, -14, "rose"), ("barnhouse", 17, -16, "red"), ("ranch", 40, -16.5, "tan"), ("bungalow", 86, -25, "yellow"),
     ("bungalow", -88, 26, "teal"), ("ranch", -42, 21, "cream"), ("colonial", -20.5, 19.5, "blue"),
     ("craftsman", -44, 45, "yellow"), ("victorian", -20, 48, "lilac"), ("ranch", -84, 50, "grey"), ("barnhouse", -66, 72, "blue"), ("colonial", -44, 82, "cream"), ("bungalow", -22, 84, "rose"),
     ("craftsman", 21, 86, "blue"), ("victorian", 26, -46, "teal"), ("bungalow", 45, -43, "white"), ("colonial", 14, -84, "green"), ("barnhouse", 37, -84, "yellow"), ("craftsman", 62, -76, "red"), ("ranch", 84, -50, "blue"),
     ("bungalow", -25, -45, "lilac"), ("craftsman", -47, -46, "white"), ("ranch", -30, -80, "rose"), ("victorian", -53, -82, "yellow"),
     ("manor", -88, -86, "manor"), ("church", 78, 24, "white"), ("shop_milk", 22, 16, "white"), ("shop_sweet", 38, 15, "rose"), ("watertower", 88, 86, "white"), ("gazebo", 33, 42, "white")]
allp = np.concatenate([p for p in road.values()] + [np.array([[CUL[0], CUL[1]]])])


def near(x, z): i = np.argmin(np.hypot(allp[:, 0] - x, allp[:, 1] - z)); return allp[i]


items, houses = [], []
for m, x, z, c in H:
    q = near(x, z); yaw = math.atan2(-(q[0] - x), -(q[1] - z))
    yaw = round(yaw / (math.pi / 36)) * math.pi / 36
    if m in ("watertower", "gazebo"): yaw = 0.0
    if m.startswith("shop") or m == "church": yaw = round(yaw / (math.pi / 90)) * math.pi / 90
    houses.append(dict(m=m, x=x, z=z, yaw=yaw, tint=C[c]))
def local(h, lx, lz): c, s = math.cos(h["yaw"]), math.sin(h["yaw"]); return h["x"] + lx * c + lz * s, h["z"] - lx * s + lz * c

# ------------------------------------------------------------------ ground height
G = EXT * 2 + 1; gx, gz = np.meshgrid(np.arange(G) - EXT, np.arange(G) - EXT); gx = gx.astype(float); gz = gz.astype(float)
bump = lambda x, z, r, h: h * np.exp(-((gx - x) ** 2 + (gz - z) ** 2) / (2 * r * r))
base = 1.6 * np.sin(gx / 31 + .7) * np.cos(gz / 37 - .4) + 1.1 * np.sin(gx / 19 - gz / 26) + bump(-88, -88, 24, 6.0) + bump(80, 30, 20, 2.2) + bump(90, 88, 18, 3.0) + bump(-86, 60, 22, 2.0) - bump(33, 44, 20, 1.6)
edge = np.maximum(np.abs(gx), np.abs(gz)); base += np.clip((edge - 100) / 60, 0, 1) ** 1.5 * 12 * (.75 + .25 * np.sin(gx / 17) * np.cos(gz / 14))
samp = lambda f, x, z: ndi.map_coordinates(f, [np.atleast_1d(z) + EXT, np.atleast_1d(x) + EXT], order=1, mode="nearest")
soft = ndi.gaussian_filter(base, 6)
hgt = base.copy(); acc = np.zeros_like(hgt); wt = np.zeros_like(hgt)
S = lambda t: t * t * (3 - 2 * t)
for p in list(road.values()) + [np.array([[CUL[0], CUL[1]]])]:
    hp = samp(soft, p[:, 0], p[:, 1]); w0 = CUL[2] + 2 if len(p) == 1 else 7.2
    d2 = np.full(hgt.shape, 1e9); near_h = np.zeros(hgt.shape)
    for (x, z), h in zip(p[::2], hp[::2]):
        d = np.hypot(gx - x, gz - z); m = d < d2; d2[m] = d[m]; near_h[m] = h
    w = S(np.clip(1 - (d2 - w0) / 11, 0, 1)); acc += near_h * w ** 3; wt += w ** 3; hgt = hgt * (1 - 0) ; base = base
    locals()["mw"] = np.maximum(locals().get("mw", np.zeros_like(hgt)), w)
rh = np.where(wt > 0, acc / np.maximum(wt, 1e-9), 0); rh = np.where(wt > 0, ndi.gaussian_filter(np.where(wt > 0, rh, base), 1.5), 0)
hgt = base * (1 - mw) + rh * mw
for h in houses:
    w, d = SIZE[h["m"]]; w = w / 2 + 1.2; d = d / 2 + 1.0; c, s = math.cos(h["yaw"]), math.sin(h["yaw"])
    if h["m"] == "colonial": pass
    lx = (gx - h["x"]) * c - (gz - h["z"]) * s; lz = (gx - h["x"]) * s + (gz - h["z"]) * c
    x1 = w + (6 if h["m"] == "colonial" else 0); x0 = -w - (4.6 if h["m"] == "ranch" else 0)
    out = np.maximum(np.maximum(lx - x1, x0 - lx), np.abs(lz) - d); k = S(np.clip(1 - out / 5.0, 0, 1))
    y = float(samp(hgt, h["x"], h["z"])[0]); fx, fz = local(h, 0, -d - 3); y = y * .55 + float(samp(hgt, fx, fz)[0]) * .45
    onroad = np.clip(1 - (np.where(True, samp(rd[::PX, ::PX], gx.ravel(), gz.ravel()).reshape(G, G), 0) - 1.5) / 1.5, 0, 1); k = k * (1 - onroad)
    hgt = hgt * (1 - k) + y * k; h["y"] = y
Y = lambda x, z: float(samp(hgt, x, z)[0])

# ------------------------------------------------------------------ paths, driveways, and a map of what is taken
occ = rd < (WALK - ROAD) + .2; occ_im = Image.fromarray((occ * 255).astype(np.uint8)); od = ImageDraw.Draw(occ_im)
def foot(x, z, yaw, w, d, pad=0.0):
    c, s = math.cos(yaw), math.sin(yaw); return [W2(x + a * c + b * s, z - a * s + b * c) for a, b in ((-w / 2 - pad, -d / 2 - pad), (w / 2 + pad, -d / 2 - pad), (w / 2 + pad, d / 2 + pad), (-w / 2 - pad, d / 2 + pad))]
def free(x, z, r=0.6):
    if max(abs(x), abs(z)) > HALF - 1.5 - r: return False
    a = np.array(occ_im.crop((int((x + EXT - r) * PX), int((z + EXT - r) * PX), int((x + EXT + r) * PX) + 1, int((z + EXT + r) * PX) + 1))); return not a.any()
def put(m, x, z, yaw=0.0, r=0.6, force=False, **kw):
    if not force and not free(x, z, r): return False
    od.ellipse([*W2(x - r, z - r), *W2(x + r, z + r)], fill=255); items.append(dict(m=m, x=round(x, 3), y=round(Y(x, z), 3), z=round(z, 3), yaw=round(yaw, 4), **kw)); return True
for h in houses:
    w, d = SIZE[h["m"]]; od.polygon(foot(h["x"], h["z"], h["yaw"], w, d, .8), fill=255)
    if h["m"] == "colonial": x, z = local(h, 8.9, .2); od.polygon(foot(x, z, h["yaw"], 6.4, 7, .5), fill=255)
    if h["m"] == "ranch": x, z = local(h, -9.6, -.2); od.polygon(foot(x, z, h["yaw"], 5, 8, .3), fill=255)
DOOR = dict(craftsman=(0, -6.9), colonial=(0, -5.6), victorian=(-.3 + .9, -7.4), ranch=(1.0 + 1.6, -3.9), barnhouse=(-1.0 + 1.9 + .3, -7.2), bungalow=(.2, -6), manor=(0, -8), church=(0, -10.4), shop_milk=(-1.5, -4.8), shop_sweet=(-1.5, -4.8))
paths = []; cars = []
for h in houses:
    if h["m"] not in DOOR: continue
    lx, lz = DOOR[h["m"]]; a = local(h, lx, lz); q = near(*local(h, lx, lz - 6)); b = (a[0] + (q[0] - a[0]) * .82, a[1] + (q[1] - a[1]) * .82)
    dr = local(h, lx, lz - 4); paths.append(([a, dr if math.dist(a, q) > 12 else ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), b], 1.5 if h["m"] not in ("church", "manor") else 2.6)); h["path"] = lx
    g = {"colonial": (8.9, -3), "ranch": (-9.6, -4)}.get(h["m"])
    if g:
        a = local(h, *g); q = near(*local(h, g[0], g[1] - 8)); dirv = np.array(local(h, 0, -1)) - np.array(local(h, 0, 0)); L = math.dist(a, q) - 3.4
        b = (a[0] + dirv[0] * L, a[1] + dirv[1] * L); paths.append(([a, b], 3.6)); cx, cz = a[0] + dirv[0] * 4.2, a[1] + dirv[1] * 4.2; cars.append((cx, cz, h["yaw"] + (0 if R.random() < .5 else math.pi), "drive"))
for x0, z0, x1, z1 in ((26, 22, 33, 38), (33, 38, 33, 60), (33, 46, 7, 47), (33, 60, 44, 70), (37, 42, 66, 40)): paths.append(([(x0, z0), (x1, z1)], 1.8))
def d_path(d):
    for pts, w in paths:
        q = [W2(*p) for p in pts]; d.line(q, fill=255, width=int(w * PX), joint="curve")
pd = dist_to(d_path)
for pts, w in paths: od.line([W2(*p) for p in pts], fill=255, width=int((w + .5) * PX), joint="curve")

# ------------------------------------------------------------------ street furniture
def along(name, step, off, start=0.0, side=1):
    p = road[name]; seg = np.hypot(*np.diff(p, axis=0).T); s = np.concatenate([[0], np.cumsum(seg)]); t = start
    while t < s[-1]:
        i = min(np.searchsorted(s, t), len(p) - 2); d = p[i + 1] - p[i]; d /= np.linalg.norm(d); n = np.array([-d[1], d[0]]) * side; x, z = p[i] + n * off
        yield float(x), float(z), math.atan2(-n[0] * -1, -n[1] * -1), t; t += step       # yaw: front (-z) looks at the street
def inside(x, z, m=2): return max(abs(x), abs(z)) < HALF - m
street_free = lambda x, z, lim=.9: at(rd, x, z) > lim and at(pd, x, z) > .5
li = 0
for name in road:
    for side in (1, -1):
        for x, z, yaw, t in along(name, 27, ROAD + 1.0, 7 if side == 1 else 20.5, side):
            if inside(x, z) and at(rd, x, z) > .8 and at(pd, x, z) > .5: li += 1; items.append(dict(m="lamp", x=x, y=Y(x, z), z=z, yaw=yaw, on=li % 6 != 4)); od.ellipse([*W2(x - .5, z - .5), *W2(x + .5, z + .5)], fill=255)
poles = []
for x, z, yaw, t in along("main", 29, WALK + .8, 3, -1):
    if inside(x, z, -40): poles.append(len(items)); items.append(dict(m="pole", x=x, y=Y(x, z), z=z, yaw=yaw + math.pi / 2, wire=1)); od.ellipse([*W2(x - .5, z - .5), *W2(x + .5, z + .5)], fill=255)
for name in road:
    for side in (1, -1):
        for x, z, yaw, t in along(name, 17, WALK + 1.7, 13 if side == 1 else 5, side):
            if inside(x, z, 4) and R.random() < .72: put("Tree_Street", x, z, R.random() * 6.28, r=1.1, s=round(R.uniform(.62, .85), 3))
        for x, z, yaw, t in along(name, 41, ROAD + .7, 16, side):
            if inside(x, z) and street_free(x, z, .45): put("hydrant", x, z, yaw, r=.25, force=True)
        for x, z, yaw, t in along(name, 33, ROAD + 1.7, 11 + 9 * side, side):
            if inside(x, z) and street_free(x, z): put(R.choice(["bench", "bin", "bin"]), x, z, yaw, r=.3, force=True)
KIND = ["Car_Sedan", "Car_SUV", "Car_Van", "Car_Sedan"]
for name, t0s in (("main", (58, 96, 150, 196, 246, 282)), ("pine", (92, 128, 214, 262)), ("cradle", (30, 74)), ("lullaby", (30, 72, 96)), ("manor", (28,))):
    for i, t0 in enumerate(t0s):
        side = 1 if i % 2 else -1; x, z, yaw, _ = next(along(name, 9999, 2.9, t0, side))
        if inside(x, z, 4) and -3 < at(rd, x, z) < -1.0: cars.append((x, z, yaw + math.pi / 2 * side, "street"))
for i, (x, z, yaw, w) in enumerate(cars): items.append(dict(m=KIND[i % 4], x=x, y=Y(x, z), z=z, yaw=yaw, paint=round(R.random(), 3))); od.ellipse([*W2(x - 2, z - 2), *W2(x + 2, z + 2)], fill=255)
bx, bz, by, _ = next(along("main", 9999, 2.6, 226, -1)); items.append(dict(m="Car_Bus", x=bx, y=Y(bx, bz), z=bz, yaw=by + math.pi / 2, paint=.5))

# ------------------------------------------------------------------ gardens
for h in houses:
    if h["m"] in ("watertower", "gazebo"): continue
    w, d = SIZE[h["m"]]; home = h["m"] not in ("church", "shop_milk", "shop_sweet"); lx = h.get("path", 0)
    if home:
        # picket fence along the front, plank fence at the back
        fz = -d / 2 - 4.6
        for lx2 in (-w / 2 + 1.7, w / 2 - 1.2):
            x, z = local(h, lx2, -d / 2 - 1.3)
            if at(rd, x, z) > 2.6 and at(pd, x, z) > .6 and h["m"] != "manor": put("Hedge", x, z, h["yaw"] + math.pi / 2, r=.8, force=True, s=.5)
        x, z = local(h, R.uniform(-6, 6), d / 2 + 3.7); put(R.choice(["shed", "doghouse", "shed", "doghouse", "swings"]), x, z, h["yaw"], r=1.7)
        for i in range(-4, 5):
            x, z = local(h, i * 2.4, fz)
            if at(rd, x, z) > 2.35 and at(pd, x, z) > .9: put("fence", x, z, h["yaw"], r=.8)
        for i in range(-4, 5):
            x, z = local(h, i * 2.5, d / 2 + 6.9)
            if at(rd, x, z) > 3: put("plankfence", x, z, h["yaw"], r=.8)
        for s in (-1, 1):
            for i in range(4):
                x, z = local(h, s * 11.3, d / 2 + 5.7 - i * 2.5)
                if at(rd, x, z) > 3: put("plankfence", x, z, h["yaw"] + math.pi / 2, r=.8)
        x, z = local(h, lx + 1.6, fz - .9); q = near(x, z); dd = math.dist((x, z), q); k = (ROAD + .55) / dd; mx, mz = q[0] + (x - q[0]) * k, q[1] + (z - q[1]) * k
        if at(rd, mx, mz) > .3 and at(pd, mx, mz) > .3: put("mailbox", mx, mz, h["yaw"], r=.2, force=True)
        for lx2, lz2, m, r in [(R.uniform(-8, 8), d / 2 + 4, "Tree_Round", 1.4), (R.uniform(-9, -5), -d / 2 - 2.6, R.choice(["Tree_Round", "Tree_Big"]), 1.4)]:
            x, z = local(h, lx2, lz2); put(m, x, z, h["yaw"] + R.random() * 6.28, r=r, **({"s": round(R.uniform(.55, .8), 3)} if m.startswith("Tree") else {}))
        for m in R.sample(["pumpkin", "gnome", "tricycle", "pumpkin", "bin", "gnome"], 3): x, z = local(h, lx + R.choice([-1, 1]) * R.uniform(1.4, 4.5), -d / 2 - R.uniform(.9, 3.6)); put(m, x, z, h["yaw"] + R.uniform(-.5, .5), r=.35)
for x, z, m, yaw, r in [(48, 72, "slide", .4, 2.2), (40, 78, "swings", 1.2, 2.4), (52, 80, "roundabout", 0, 1.9), (46, 64, "bench", 2.7, .9), (56, 73, "bench", -1.6, .9), (28, 38, "bench", 1.0, .9), (39, 46, "bench", -2.2, .9), (30, 48, "bench", .2, .9), (68, 13, "churchsign", 0, 1.2)]: put(m, x, z, yaw, r, force=True)
for i in range(5):
    for j in range(4): put("gravestone", 70 + i * 4.2 + R.uniform(-.4, .4), 44 + j * 4.4 + R.uniform(-.4, .4), math.pi + R.uniform(-.12, .12), r=.6)
for i in range(9): put("fence", 67.6 + i * 2.4, 40.4, 0, r=.7); put("fence", 67.6 + i * 2.4, 61, 0, r=.7)
for name, s, off in (("main", 84, 9.0), ("main", 262, 9.0), ("pine", 84, 9.0), ("pine", 262, 9.0)):
    side = -1; x, z, yaw, t = next(along(name, 9999, off, s, side)); d = np.array(near(x, z)); put("townsign", x, z, math.atan2(x, z) + math.pi if False else yaw, r=1.3)
n = 0
while n < 74:
    x, z = R.uniform(-100, 100), R.uniform(-100, 100)
    if at(rd, x, z) > 4.5 and free(x, z, 2.3): n += put(R.choice(["Tree_Big", "Tree_Round", "Tree_Pine", "Tree_Big"]), x, z, R.random() * 6.28, r=2.3, s=round(R.uniform(.6, .95), 3))
n = 0
while n < 26:
    x, z = R.uniform(-100, 100), R.uniform(-100, 100)
    if at(rd, x, z) > 3.5 and free(x, z, .9): n += put("rock", x, z, R.random() * 6.28, r=.9, s=round(R.uniform(.5, 1.5), 2))
forest = []; pts = np.zeros((0, 2)); tries = 0
while len(forest) < 560 and tries < 40000:
    tries += 1; x, z = R.uniform(-150, 150), R.uniform(-150, 150); e = max(abs(x), abs(z))
    if e < 108.5 or at(rd, x, z) < 3.5: continue
    if len(pts) and np.min(np.hypot(pts[:, 0] - x, pts[:, 1] - z)) < (3.4 if e < 122 else 5): continue
    pts = np.vstack([pts, [x, z]]); forest.append([round(x, 2), round(Y(x, z) - .1, 2), round(z, 2), round(R.random() * 6.28, 2), round(R.uniform(.8, 1.35), 2), R.random() < .82])

# ------------------------------------------------------------------ curbs, dashes, files
curbs = []
def curb(pts):
    run = []
    for x, z in pts:
        ok = at(rd, x, z) > -.35 and max(abs(x), abs(z)) < 158 and at(pd, x, z) > -.2
        if ok: run.append([round(float(x), 3), round(Y(x, z), 3), round(float(z), 3)])
        else:
            if len(run) > 2: curbs.append(run)
            run = []
    if len(run) > 2: curbs.append(run)
for k, p in road.items():
    d = np.gradient(p, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]; n = np.stack([-d[:, 1], d[:, 0]], 1); curb(p + n * ROAD); curb((p - n * ROAD)[::-1])
curb([(CUL[0] + math.cos(-t) * CUL[2], CUL[1] + math.sin(-t) * CUL[2]) for t in np.linspace(0, 2 * math.pi, 52)][::-1])
def d_dash(d):
    for k, p in road.items():
        for i in range(0, len(p) - 4, 7):
            q = p[i:i + 4]
            others = min(np.min(np.hypot(o[:, 0] - q[1][0], o[:, 1] - q[1][1])) for kk, o in road.items() if kk != k)
            if others > 9 and math.hypot(q[1][0] - CUL[0], q[1][1] - CUL[1]) > 10: d.line([W2(*v) for v in q], fill=255, width=1)
dash = np.abs(dist_to(d_dash)); wood = np.clip((np.maximum(np.abs(X), np.abs(Z)) - 98) / 10, 0, 1); wood = np.maximum(wood, np.exp(-((X + 88) ** 2 + (Z + 88) ** 2) / (2 * 15 ** 2)) * .8)
enc = lambda v: np.clip(v * 255 + .5, 0, 255).astype(np.uint8)
Image.fromarray(np.dstack([enc(.5 + rd / 16), enc(.5 + pd / 8), enc(ndi.gaussian_filter(wood, 6)), enc(dash / 4)]), "RGBA").save(os.path.join(OUT, "maps.png"))
hgt.astype("<f4").tofile(os.path.join(OUT, "height.bin"))
for h in houses: h["y"] = round(h["y"], 3); h["yaw"] = round(h["yaw"], 4); h.pop("path", None)
for i in items:
    for k in ("x", "y", "z", "yaw"): i[k] = round(i[k], 3)
json.dump(dict(houses=houses, items=items, forest=forest, curbs=curbs, roads={k: [[round(float(a), 2), round(float(b), 2)] for a, b in p[::4]] for k, p in road.items()}), open(os.path.join(OUT, "layout.json"), "w"), separators=(",", ":"))
from collections import Counter
print(Counter(i["m"] for i in items)); print("height", hgt[56:265, 56:265].min(), hgt[56:265, 56:265].max(), "steepest", np.abs(np.gradient(hgt[56:265, 56:265])).max(), "forest", len(forest), "curbs", len(curbs))
if len(sys.argv) > 1:
    im = np.zeros((N, N, 3), np.uint8); sh = ndi.zoom(hgt, N / G, order=1)[:N, :N]; g = np.clip(90 + sh * 9, 0, 255); im[..., 1] = g; im[..., 0] = g * .6; im[..., 2] = g * .5; im[rd < 2.1] = (170, 170, 170); im[pd < 0] = (190, 170, 130); im[rd < 0] = (60, 60, 66); im[dash < .2] = (240, 200, 60)
    im = Image.fromarray(im); d = ImageDraw.Draw(im); COL = dict(lamp=(255, 240, 120), fence=(255, 255, 255), plankfence=(140, 90, 50), pole=(90, 50, 20))
    for h in houses: w, dd = SIZE[h["m"]]; d.polygon(foot(h["x"], h["z"], h["yaw"], w, dd), fill=tuple(int(v * 255) for v in h["tint"]), outline=(0, 0, 0)); a = W2(*local(h, 0, -dd / 2)); d.ellipse([a[0] - 4, a[1] - 4, a[0] + 4, a[1] + 4], fill=(255, 0, 0)); d.text(W2(h["x"] - 4, h["z"]), h["m"][:9], fill=(0, 0, 0))
    for i in items: a = W2(i["x"], i["z"]); r = 7 if i["m"].startswith("Tree") else 3; d.ellipse([a[0] - r, a[1] - r, a[0] + r, a[1] + r], fill=COL.get(i["m"], (20, 90, 20) if r == 7 else (255, 120, 40) if i["m"].startswith("Car") else (200, 60, 200)))
    for f in forest: a = W2(f[0], f[2]); d.ellipse([a[0] - 5, a[1] - 5, a[0] + 5, a[1] + 5], fill=(10, 60, 20))
    d.rectangle([*W2(-104, -104), *W2(104, 104)], outline=(255, 0, 0)); im.save(sys.argv[1])
