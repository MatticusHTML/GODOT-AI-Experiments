"""Blair's ship "First Place" with a Poly Haven skin: the same model (../sterling/build_blair.py), spotless pearl white, hot pink, brushed gold and polished chrome."""
import os, sys, runpy; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin import *


def paint(m, role):
    g = S(m); T = dict(white="#f3eff4", white2="#ddd5e2", pink="#ee1f7f", gold="#e2a63c", chrome="#c9ccd8", gun="#4b4854", dark="#17141c"); base = hexcol(T[role])[:3]
    flat = g.step(g.math("ABSOLUTE", g.nz), .5, .7); wall = g.step(g.math("ABSOLUTE", g.nx), .3, .45); body = g.step(g.ax, .66, .64); wing = g.mul(flat, g.step(g.ax, .66, .68))
    if role in ("white", "white2", "pink"):
        needle = g.step(g.y, .44, .46)
        hatch = None
        for c, h in (((1.62, -.055), (.12, .030)), ((.92, -.06), (.10, .045)), ((-.36, .088), (.15, .048)), ((-.95, .05), (.16, .055))):
            l = g.mul(wall, g.line(g.rrect(g.y, g.z, c, h, .018), .0050)); hatch = l if hatch is None else g.mx(hatch, l)
        chord = g.add(g.y, g.mul(g.ax, .37)); fin = g.mul(g.step(g.math("ABSOLUTE", g.nx), .6, .8), g.step(g.z, .60, .62))
        seams = g.mx(g.mul(g.mul(body, g.step(g.z, .60, .58)), g.at(g.y, 2.72, 1.98, 1.32, -.18, -.68, -1.24, w=.0055)), hatch, g.mul(wing, g.mx(g.at(g.ax, 1.02, 1.52, 2.08, w=.0055), g.at(chord, -.95, w=.0055))), g.mul(fin, g.at(g.z, .86, 1.20, 1.48, w=.0055)))
        ang = g.mul(g.math("ARCTAN2", g.x, g.sub(g.z, .02)), .3)
        riv = g.mx(g.mul(g.mul(body, needle), g.mx(*[g.dots(g.sub(g.y, y + .02), ang, .036, .0044) for y in (1.32, 1.98)])), g.mul(wing, g.mx(*[g.dots(g.sub(g.ax, x + .02), g.y, .042, .0044) for x in (1.02, 1.52, 2.08)])))
        b = g.rgb(base)
        if role == "white":
            for file, c, sz in (("fp_name.png", (1.27, .010), (.50, .058)), ("fp_touch.png", (-.36, .088), (.24, .068))):
                for s in (1, -1):
                    u = g.y if s > 0 else g.mul(g.y, -1.0); dc, da = g.decal(file, u, g.z, (c[0] * s, c[1]), sz, g.mul(wall, g.mul(body, g.step(g.x, 0, .001 * s)))); b = g.mix(da, b, dc)
        pearl = g.noise(1.1, 2.0, .5, 9.0)
        if role != "pink": b = g.mix(g.mul(g.step(pearl, .40, .72), .16), b, (.86, .70, .90))      # mother of pearl
        c, r, me, h = coat(g, b, "blue_metal_plate", .55, .42, .27, .04 if role != "pink" else .22, seams=seams, rivets=riv, wear=0, edge=0, line=(.13, .09, .15) if role != "pink" else (.12, .004, .04), streaks=.05, bumps=.18, under=(.8, .8, .84))
        return g.finish(m, c, r, me, h, bump=.0035, ao=(.18, .5))
    rad = g.math("SQRT", g.add(g.math("POWER", g.x, 2.0), g.math("POWER", g.sub(g.z, .07), 2.0))); ang = g.math("ARCTAN2", g.x, g.sub(g.z, .07)); eng = g.step(g.y, -1.45, -1.47)
    if role == "chrome":
        seams = g.mx(g.mul(eng, g.at(g.y, -2.06, -2.26, -2.56, w=.0055)), g.mul(g.mul(eng, g.inside(g.y, -2.26, -2.06)), g.line(g.mul(g.sub(g.math("FRACT", g.math("DIVIDE", ang, TAU / 12)), .5), .31), .0055)))
        riv = g.mul(eng, g.mx(*[g.dots(g.sub(g.y, y), g.mul(ang, .59), .062, .0055) for y in (-2.035, -2.285)])); heat = g.mul(eng, g.step(g.add(g.y, g.mul(g.noise(3.0, 3.0), .08)), -2.50, -2.72))
        c, r, me, h = steel(g, (.62, .64, .70), "corrugated_iron_03", .5, amount=.30, rough=.31, heat=g.mul(heat, .55), seams=g.mx(seams, riv), bumps=.02, wear=.4); return g.finish(m, c, r, me, h, ao=(.08, .4))
    if role == "gold":
        c, r, me, h = steel(g, base, "metal_plate_02", .7, amount=.16, rough=.22, bumps=.05, wear=.25, seams=g.mul(eng, g.mx(g.at(g.y, -1.70, w=.0055), g.dots(g.sub(g.y, -1.80), g.mul(ang, .55), .058, .006)))); return g.finish(m, c, r, me, h, ao=(.10, .4))
    c, r, me, h = steel(g, base, "metal_plate_02", .9, amount=.5, rough=.40, metal=.7 if role == "gun" else .3, wear=.3); return g.finish(m, c, r, me, h)


def done(id_, M, root, *a, **k): bake_and_export("blair", "blair", root, kit.PAINTED, paint)
if __name__ == "__main__": kit.done = done; runpy.run_path(os.path.join(os.path.dirname(HERE), "sterling", "build_blair.py"))
