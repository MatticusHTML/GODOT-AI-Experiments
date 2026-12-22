"""The land under Mission 1: 2 km wide, 10 km long at 2 m per pixel, in path space. Run: py earth_land.py <out> [preview.png]

Zones along the route (d = meters flown), written to earth.json so the game and the shaders use the same numbers:
  downtown 0..2500, suburbs 2500..3750, farmland, hills and the river 3750..5250, the second city from 5250 on.
The lane under the squad (|u| < 30) stays at height 0 the whole way, except where the river cuts through it.
"""
import sys, json
from land_common import *

OUT = sys.argv[1]
M, W, H = 2.0, 1024, 5120
U0, D0 = -1024.0, -1000.0
Z = {"city1_end": 2500.0, "suburb_end": 3750.0, "city2": 5250.0, "river": 4500.0}
u = (U0 + np.arange(W) * M).astype(np.float32)[None, :]
d = (D0 + np.arange(H) * M).astype(np.float32)[:, None]
au = np.abs(u)
urban = np.clip((1 - smoothstep(Z["city1_end"] - 80, Z["city1_end"] + 160, d)) + smoothstep(Z["city2"] - 160, Z["city2"] + 80, d), 0, 1)
suburb = smoothstep(Z["city1_end"] - 80, Z["city1_end"] + 160, d) * (1 - smoothstep(Z["suburb_end"] - 100, Z["suburb_end"] + 250, d))
country = np.clip(1 - urban - suburb, 0, 1)

roll = fbm(H, W, M, U0, D0, 1 / 420, 4, 5) * 0.5 + 0.5
mnt = fbm(H, W, M, U0, D0, 1 / 780, 7, 15, 0.47, True) * 0.5 + 0.5
broad = fbm(H, W, M, U0, D0, 1 / 1300, 2, 25) * 0.5 + 0.5
warp = fbm(H, W, M, U0, D0, 1 / 260, 3, 35) * 90
start = 470 * urban + 330 * suburb + 62 * country               # how far out the land stays level
full = start + 300 * urban + 330 * suburb + 330 * country
rise = smoothstep(0, 1, np.clip((au + warp * smoothstep(60, 200, au) - start) / (full - start), 0, 1))
h = rise * (roll * 38 + np.power(np.clip(mnt * 0.8 + broad * 0.5 - 0.45, 0, None), 1.5) * (330 * smoothstep(0, 900, au + 250)))
h += (suburb * 7 + country * 11) * np.clip(roll - 0.35, 0, 1) * smoothstep(34, 150, au)
h += fbm(H, W, M, U0, D0, 1 / 46, 3, 45) * 1.6 * smoothstep(40, 130, au) * (1 - urban) + rise * fbm(H, W, M, U0, D0, 1 / 30, 3, 47) * 2.5
# farm terraces and drainage: run water downhill a few times so slopes get gullies
hh = h.copy()
for k in range(5):
    g = ndi.gaussian_filter(hh, 3 + k * 2)
    lap = ndi.gaussian_laplace(hh, 4 + k * 2)
    hh -= np.clip(lap * 14, -2.2, 2.2) * -1.0 * rise * 0.35
h = hh
# a bay on the left of the first city: the waterfront
bay = smoothstep(0, 170, -u - (455 + 55 * np.sin(d * 0.004) + 25 * np.sin(d * 0.013))) * smoothstep(250, 600, d) * (1 - smoothstep(2350, 2750, d))
h = h * (1 - bay) + (-9) * bay
# the river: winds across the valley under the bridge
rc = Z["river"] + 70 * np.sin(u * 0.006) * smoothstep(60, 400, au) + 0.0006 * u * u * 0.4
rw = 62 + 10 * np.sin(u * 0.011)
q = np.abs(d - rc) / rw
bed = 1 - smoothstep(0.72, 1.12, q)
plain = 1 - smoothstep(1.1, 4.2, q)
h = h * (1 - plain * 0.82)
h = h * (1 - bed) + (-9.5) * bed
# a couple of lakes out in the farmland
for cu, cd, r in [(-260, 4050, 90), (330, 4900, 110), (420, 3300, 80)]:
    e = np.hypot(u - cu, (d - cd) * 0.8) / r + fbm(H, W, M, U0, D0, 1 / 60, 3, 61) * 0.25
    k = 1 - smoothstep(0.75, 1.15, e)
    h = h * (1 - k) + (-5) * k
lane = 1 - smoothstep(30, 60, au)
h = h * (1 - lane * (1 - bed)) + 0
json.dump({"m": M, "u0": U0, "d0": D0, "w": W, "h": H, "zones": Z}, open(os.path.join(OUT, "earth.json"), "w"))
nx, nz = normals(h, M)
S = np.array([0.55, 0.42, 0.72]); S /= np.linalg.norm(S)       # toward the evening sun: right, up, ahead
hl = np.hypot(S[0], S[2])
sun = sun_visibility(h.astype(np.float32), M, S[0] / hl, S[2] / hl, S[1] / hl, 0.03, 900)
shade = np.clip(0.5 + cavity(h, M, 16) / 14 + fbm(H, W, M, U0, D0, 1 / 190, 4, 71) * 0.22, 0, 1)
save(OUT, "earth", h, nx, nz, sun, shade)
if len(sys.argv) > 2:
    preview(sys.argv[2], np.maximum(h, -1.3), M, sun, None, 2)
