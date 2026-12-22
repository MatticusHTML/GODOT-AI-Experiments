"""The Moon of Mission 2, 2 km wide and 10 km long at 1 m per pixel. Run: py moon_land.py <out folder> [preview.png]

What the photos show (Apollo 15 at Hadley Rille, LROC views of Tycho and Copernicus) and what is built here:
  * craters in every size, many more small than large (about size^-2), old ones worn to soft dishes, young ones crisp
  * a simple crater is a bowl about 1/5 as deep as it is wide with a raised rim and an ejecta apron that fades by 2.5 radii;
    a big one has a flat floor, stepped (terraced) walls and a group of central peaks
  * mountains are smooth and rounded, not jagged: billions of years of small impacts wear every edge down
  * a sinuous rille (a collapsed lava channel) winds through the plain, with boulders and layers near its lip
  * wrinkle ridges cross the lava plains; fresh craters throw bright rays over darker soil
The flight path runs along u = 0. rail_y (saved as json) is a smooth line above the ground for the squad to follow.
"""
import sys, json, os, time
from land_common import *

OUT = sys.argv[1]
M, W, H = 1.0, 2048, 10240
U0, D0 = -1024.0, -640.0
rng = np.random.default_rng(1969)
t0 = time.time()
u = (U0 + np.arange(W) * M).astype(np.float32)[None, :]
d = (D0 + np.arange(H) * M).astype(np.float32)[:, None]
au = np.abs(u)

# ---------------------------------------------------------------- plains, swells and the smooth old mountains
h = fbm(H, W, M, U0, D0, 1 / 900, 3, 3) * 16 + fbm(H, W, M, U0, D0, 1 / 210, 4, 9) * 5
big = fbm(H, W, M, U0, D0, 1 / 1100, 3, 21) * 0.5 + 0.5
mass = fbm(H, W, M, U0, D0, 1 / 620, 5, 33, 0.42) * 0.5 + 0.5
bend = fbm(H, W, M, U0, D0, 1 / 700, 2, 41) * 110
edge = smoothstep(170, 640, au + bend)
h += edge * (np.power(np.clip(mass * 0.75 + big * 0.55 - 0.32, 0, None), 1.45) * 560)
# a handful of isolated massifs standing on the plain
for cu, cd, r, a in [(-330, 1500, 210, 150), (300, 2350, 180, 120), (-260, 3900, 170, 110), (380, 4550, 240, 190), (-400, 6500, 260, 210),
                     (290, 7350, 190, 130), (-300, 8500, 220, 170)]:
    q = np.sqrt((u - cu) ** 2 + ((d - cd) * 0.75) ** 2) / r
    q = q + fbm(H, W, M, U0, D0, 1 / 160, 4, 55) * 0.3
    h += a * np.exp(-(q ** 2) * 1.7)
# wrinkle ridges on the lava plain
for k in range(5):
    line = d - (900 + k * 1900) - u * (0.5 - 0.25 * k) - fbm(H, W, M, U0, D0, 1 / 330, 3, 70 + k) * 190
    h += 5.0 * np.exp(-(line / 26) ** 2) * (1 - edge) + 2.2 * np.exp(-((line - 34) / 12) ** 2) * (1 - edge)
print("base %.0fs" % (time.time() - t0))


# ---------------------------------------------------------------- craters
@njit(parallel=True, cache=True)
def stamp(h, shade, cu, cd, R, fresh, seed, u0, d0, m, complex_):
    H, W = h.shape
    reach = R * 2.8
    j0, j1 = max(0, int((cd - reach - d0) / m)), min(H, int((cd + reach - d0) / m) + 1)
    i0, i1 = max(0, int((cu - reach - u0) / m)), min(W, int((cu + reach - u0) / m) + 1)
    if j1 <= j0 or i1 <= i0:
        return
    # the ground level the crater was dug into, so a crater on a slope tilts with it
    jc, ic = min(H - 1, max(0, int((cd - d0) / m))), min(W - 1, max(0, int((cu - u0) / m)))
    base = h[jc, ic]
    depth = 0.40 * R * fresh if not complex_ else 0.24 * R * fresh
    rim = 0.075 * R * fresh
    nray = 9 + seed % 9
    for j in prange(j0, j1):
        for i in range(i0, i1):
            x, y = u0 + i * m - cu, d0 + j * m - cd
            r = np.sqrt(x * x + y * y)
            if r > reach:
                continue
            an = np.arctan2(y, x)
            wob = pnoise(np.cos(an) * 2.2 + seed, np.sin(an) * 2.2, seed) * 0.10 + pnoise(np.cos(an) * 6 + seed, np.sin(an) * 6, seed + 5) * 0.035
            q = r / (R * (1 + wob))
            if q < 1.0:
                if complex_:
                    # flat floor, terraced wall, central peaks
                    if q < 0.52:
                        z = -depth + pnoise(x / R * 9, y / R * 9, seed + 2) * R * 0.012
                    else:
                        t = (q - 0.52) / 0.48
                        steps = 3.0
                        s = t * steps + pnoise(np.cos(an) * 2.3, np.sin(an) * 2.3 + seed, seed + 3) * 1.1 + pnoise(x / R * 7, y / R * 7, seed + 11) * 0.7
                        s = min(steps, max(0.0, s))
                        f = s - np.floor(s)
                        tt = (np.floor(s) + f ** 3.0 * 0.85 + f * 0.15) / steps
                        tt = min(1.0, max(0.0, tt * 0.5 + t * t * 0.5)) if q < 0.97 else tt * 0.0 + (t * t) * (1 - (q - 0.97) / 0.03) + (q - 0.97) / 0.03
                        z = -depth + (depth + rim) * tt
                    pk = np.sqrt((x + R * 0.05) ** 2 + (y * 1.25) ** 2) / R
                    p2 = np.sqrt((x - R * 0.12) ** 2 + (y - R * 0.08) ** 2) / R
                    rough = 1 + 0.55 * pnoise(x / R * 11, y / R * 11, seed + 8) + 0.3 * pnoise(x / R * 26, y / R * 26, seed + 9)
                    z += depth * 0.62 * rough * (np.exp(-(pk / 0.10) ** 2) + 0.6 * np.exp(-(p2 / 0.06) ** 2))
                    flat = 1.0
                else:
                    z = -depth + (depth + rim) * q ** (2.0 + (1 - fresh) * 0.4)
                    flat = 0.55 * fresh
                k = (1 - q * q) * flat
                h[j, i] = (h[j, i] * (1 - k) + base * k) + z
                shade[j, i] += fresh ** 3 * 0.10 * (1 - q * 0.5)
            else:
                e = q - 1.0
                z = rim * np.exp(-e * 3.1) * (1 + 0.35 * pnoise(x / R * 5, y / R * 5, seed + 1) * min(1.0, e * 4))
                # hummocky apron: low ridges that run away from the rim
                z += rim * 0.35 * pnoise(an * 7.0, e * 2.2, seed + 4) * np.exp(-e * 2.0) * min(1.0, e * 5) * fresh
                h[j, i] += z
                if fresh > 0.8:
                    ray = max(0.0, pnoise(np.cos(an) * nray * 0.5, np.sin(an) * nray * 0.5, seed + 6) + 0.12)
                    shade[j, i] += ((0.16 * np.exp(-e * 2.6)) + ray * 0.5 * np.exp(-e * 1.1)) * (fresh - 0.8) * 5 * 0.55


shade = np.zeros((H, W), np.float32)
heroes = [  # u, d, radius, freshness: set pieces along the route
    (-175, 640, 95, .85), (120, 1130, 62, .95), (-60, 1750, 80, .6), (210, 1950, 120, .8), (-230, 2650, 130, .75), (150, 3050, 70, .95),
    (30, 3560, 105, .7), (-190, 4250, 85, .9), (240, 3750, 110, .55), (-330, 5000, 150, .7), (300, 6350, 120, .85), (-150, 7000, 75, .95),
    (90, 7650, 90, .7), (-240, 7900, 120, .6), (180, 8600, 100, .9), (-90, 9100, 80, .8)]
jobs = []
n_total = 5200
rad = 5.0 * (1 - rng.random(n_total)) ** (-1 / 1.85)
rad = np.clip(rad, 5, 120)
for r in sorted(rad, reverse=True):
    jobs.append((rng.uniform(U0, -U0), rng.uniform(D0, D0 + H * M), r, float(np.clip(rng.beta(1.5, 2.4) + 0.12, 0.12, 1.0)), False))
stamp(h, shade, 0.0, 5650.0, 370.0, 0.95, 77, U0, D0, M, True)          # the giant one the squad dives into
for k, (cu, cd, R, f) in enumerate(heroes):
    stamp(h, shade, float(cu), float(cd), float(R), f, 100 + k, U0, D0, M, R > 118)
for k, (cu, cd, R, f, c) in enumerate(jobs):
    # nothing deep right on the launch and boss stretches of the path; keep rims in the lane low
    if abs(cu) < R + 16 and R > 26:
        cu = cu + np.sign(cu + 0.01) * (R + 20)
    stamp(h, shade, float(cu), float(cd), float(R), float(f), 1000 + k, U0, D0, M, False)
print("craters %.0fs" % (time.time() - t0))

# ---------------------------------------------------------------- the rille: a winding flat-bottomed channel
dd = d[:, 0]
centre = 95 + 120 * np.sin(dd * 0.0042) + 45 * np.sin(dd * 0.0113 + 1.3) + 14 * np.sin(dd * 0.031)
amt = smoothstep(1300, 1700, dd) * (1 - smoothstep(5000, 5250, dd)) + smoothstep(6250, 6600, dd) * (1 - smoothstep(8800, 9100, dd))
slope = np.gradient(centre, dd)
dist = np.abs(u - centre[:, None]) / np.sqrt(1 + slope[:, None] ** 2)
wid = 34 + 9 * np.sin(dd * 0.017)[:, None]
prof = 1 - smoothstep(0.35, 1.0, (dist + fbm(H, W, M, U0, D0, 1 / 28, 3, 91) * 5) / wid)
base = ndi.gaussian_filter1d(ndi.gaussian_filter1d(h, 30, axis=0), 12, axis=1)
h = h * (1 - prof * amt[:, None]) + (base - 21) * prof * amt[:, None]
shade += prof * amt[:, None] * 0.05

# ---------------------------------------------------------------- wear and small craters
steep = np.hypot(*np.gradient(ndi.gaussian_filter(h, 1.2), M))
soft = ndi.gaussian_filter(h, 2.2)
h = h * 0.35 + soft * 0.65
h += fbm(H, W, M, U0, D0, 1 / 16, 3, 101) * 0.45 + fbm(H, W, M, U0, D0, 1 / 60, 3, 103) * 1.1
# rocky ledges where it is steep (fresh walls, peaks)
h += smoothstep(0.55, 1.0, steep) * fbm(H, W, M, U0, D0, 1 / 13, 4, 107, 0.55, True) * 2.0
n = 30000
r2 = np.clip(1.6 * (1 - rng.random(n)) ** (-1 / 2.0), 1.6, 9)
uu = rng.normal(0, 210, n); uu = np.where(np.abs(uu) > 1000, rng.uniform(-1000, 1000, n), uu)
for k in range(n):
    stamp(h, shade, float(uu[k]), float(rng.uniform(D0, D0 + H)), float(r2[k]), float(np.clip(rng.beta(1.6, 1.8) + .1, .15, 1)), 9000 + k, U0, D0, M, False)
print("small craters %.0fs" % (time.time() - t0))

# ---------------------------------------------------------------- the line the squad flies: over the ground, smooth
lane = h[:, int(-U0) - 24:int(-U0) + 25]
floor = ndi.maximum_filter1d(np.percentile(lane, 97, axis=1), 41)
line = ndi.gaussian_filter1d(ndi.maximum_filter1d(floor, 121), 85)
line = np.maximum(line, ndi.gaussian_filter1d(floor, 25))
line = ndi.gaussian_filter1d(line, 40)
h -= line[int(0 - D0)]                     # the launch point is height 0
line = line - line[int(0 - D0)]
json.dump({"m": M, "u0": U0, "d0": D0, "w": W, "h": H, "rail_step": 10, "rail": [round(float(v), 2) for v in line[::10]]},
          open(os.path.join(OUT, "moon.json"), "w"))
nx, nz = normals(h, M)
S = np.array([0.66, 0.50, 0.60]); S /= np.linalg.norm(S)            # toward the sun: right, up, ahead. scripts/moon_scenery.gd uses the same
hl = np.hypot(S[0], S[2])
sun = sun_visibility(h.astype(np.float32), M, S[0] / hl, S[2] / hl, S[1] / hl, 0.012, 900)
cav = cavity(h, M, 9) / 5.0 + cavity(h, M, 40) / 30.0
tone = fbm(H, W, M, U0, D0, 1 / 420, 4, 111) * 0.10 + fbm(H, W, M, U0, D0, 1 / 40, 3, 113) * 0.05
sh = np.clip(0.5 + tone + np.clip(cav, -0.3, 0.25) * 0.55 + np.clip(shade, 0, 0.45) + (edge - 0.3) * 0.07, 0.05, 1)
save(OUT, "moon", h, nx, nz, sun, sh)
print("rail %.1f..%.1f  max climb %.2f" % (line.min(), line.max(), np.abs(np.gradient(line)).max()), "%.0fs" % (time.time() - t0))
if len(sys.argv) > 2:
    preview(sys.argv[2], h, M, sun, sh * 1.6, 5)
