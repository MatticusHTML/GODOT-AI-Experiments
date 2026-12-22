"""Paints the four ground textures for the sculptable land (seamless, packed the way Terrain3D wants them).
blender -b --factory-startup --python tools/build_ground_textures.py"""
import os, sys
import numpy as np
sys.argv = [sys.argv[0], "--", "none"]
here = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(here, "build_tree.py")).read().replace("__file__", repr(os.path.join(here, "build_tree.py"))), "build_tree", "exec"))
TEX = os.path.join(ROOT, "land", "textures"); S = 1024

def out(name, c, h, k, rough):
    h = (h - h.min()) / (h.max() - h.min())
    save_tex(name + "_color", np.dstack([c, h])); save_tex(name + "_normal", np.dstack([normal_map(h, k), np.clip(rough, 0, 1)]))

# grass: thousands of little painted blades over a dark base
r = np.random.default_rng(3); h = np.zeros((S, S)); tone = np.zeros((S, S)); patch = fn(S, S, 1.6, 41)
for _ in range(26000):
    x, y, a = r.random() * S, r.random() * S, r.uniform(0, TAU); L = r.uniform(14, 34); t = np.linspace(0, 1, int(L * 1.4)); b = r.uniform(-.5, .5); top = r.uniform(.45, 1)
    px, py = x + np.cos(a + b * t) * L * t, y + np.sin(a + b * t) * L * t; w = r.uniform(1.0, 2.2); tn = r.random()
    for o in np.arange(-w, w + .1, .8):
        k = np.abs(o) < w * (1 - t) + .4; ix = (px - np.sin(a) * o).astype(int)[k] % S; iy = (py + np.cos(a) * o).astype(int)[k] % S; v = (top * (.35 + .65 * t))[k]
        up = v > h[iy, ix]; h[iy[up], ix[up]] = v[up]; tone[iy[up], ix[up]] = tn
c = mix((0.17, 0.33, 0.055), mix((0.36, 0.56, 0.13), (0.52, 0.66, 0.20), tone), np.clip(h * .95, 0, 1)); c *= (1 + patch * .05)[..., None]
out("grass", c, h, 1.6, np.full((S, S), .88))
# dirt: soft clods and pebbles
f = fn(S, S, 1.25, 51, lo=2); fine = fn(S, S, .7, 52, lo=12); f1, f2, who = worley(S, S, 26, 26, 53, fn(S, S, 1.5, 54) * .3, fn(S, S, 1.5, 55) * .3); peb = smooth(.36, .22, f1) * (who > .72)
c = mix((.30, .20, .125), (.50, .355, .23), np.clip(.5 + f * .22 + fine * .06, 0, 1)); c = mix(c, mix((.50, .45, .39), (.66, .60, .52), who), peb * .85)
out("dirt", c, .45 + f * .09 + fine * .03 + peb * (.25 + .2 * who), 4.0, .95 - peb * .2)
# rock: big cracked slabs with ledges
wx, wy = fn(S, S, 1.7, 61) * .28, fn(S, S, 1.7, 62) * .28; f1, f2, i1 = worley(S, S, 5, 4, 63, wx, wy); g1, g2, i2 = worley(S, S, 14, 9, 64, wx * 2, wy * 2); f = fn(S, S, 1.4, 65, lo=2); fine = fn(S, S, .8, 66, lo=8)
e1, e2 = smooth(0, .16, f2 - f1), smooth(0, .12, g2 - g1); h = e1 * (.45 + .3 * i1) + e1 * e2 * (.10 + .14 * i2) + f * .035 + fine * .012
c = mix((.36, .345, .335), (.60, .575, .54), np.clip(i1 * .5 + i2 * .35 + f * .1, 0, 1)); c = mix((.19, .17, .16), c, .25 + .75 * e1); c = mix(c * .78, c, e2); c = mix(c, (.42, .47, .27), smooth(1.0, 1.9, fn(S, S, 1.5, 67) + fine * .2) * .6); c *= (1 + fine * .05)[..., None]
out("rock", c, h, 6.0, .86 - e1 * .1)
# sand: wind ripples
warp = fn(S, S, 1.9, 71); Y, X = np.mgrid[0:S, 0:S] / S; rip = np.sin((Y * 22 + warp * .55) * TAU) * .5 + .5; rip = rip ** 1.4; fine = fn(S, S, .35, 72, lo=30); f = fn(S, S, 1.6, 73)
c = mix((.76, .62, .40), (.93, .81, .58), np.clip(rip * .55 + .25 + f * .1 + fine * .05, 0, 1))
out("sand", c, rip * .7 + f * .06 + fine * .035, 3.0, np.full((S, S), .93))
print("DONE")
