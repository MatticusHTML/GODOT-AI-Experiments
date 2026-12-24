"""The Sterling family's Poly Haven paint, shared by build_conrad.py, build_celeste.py, build_pippa.py and build_wasp.py (Blair's is in build_blair.py).
Showroom white and pink over real sheet metal, brushed gold, polished chrome. No rust: they would fire somebody."""
import os, sys, runpy; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin import *
STERLING = os.path.join(os.path.dirname(HERE), "sterling")
WHITE, WHITE2, GOLD, CHROME, GUN, DARK = "#f3eff4", "#ddd5e2", "#e2a63c", "#c9ccd8", "#4b4854", "#17141c"


class Ship:
    pink = "#ee1f7f"; tex = "blue_metal_plate"; scale = .55; rough = .36; bumps = .18; gold_scale = .7; alt = {}      # alt = another texture for one role: (id, scale, amount, bumps)
    def seams(self, g, role): return None
    def rivets(self, g, role): return None
    def marks(self, g, b, role): return b
    def after(self, g, role, c, r, me, h): return c, r, me, h      # last word on every part
    def paint(self, m, role):
        g = S(m)
        if role in ("white", "white2", "pink"):
            hx = {"white": WHITE, "white2": WHITE2, "pink": self.pink}[role]; b = g.rgb(hexcol(hx)[:3])
            if role != "pink": b = g.mix(g.mul(g.step(g.noise(1.1, 2.0, .5, 9.0), .40, .72), .16), b, (.86, .70, .90))      # mother of pearl
            b = self.marks(g, b, role)
            t, sc, am, bu = self.alt.get(role, (self.tex, self.scale, .55, self.bumps)); c, r, me, h = coat(g, b, t, sc, am, self.rough, .04 if role != "pink" else .22, seams=self.seams(g, role), rivets=self.rivets(g, role), wear=0, edge=0,
                               line=(.13, .09, .15) if role != "pink" else (.12, .004, .04), streaks=.05, bumps=bu, under=(.8, .8, .84)); ao = (.18, .5)
        elif role == "chrome": c, r, me, h = steel(g, (.62, .64, .70), "corrugated_iron_03", .5, amount=.30, rough=.24, bumps=.02, wear=.4); ao = (.08, .4)
        elif role == "gold": c, r, me, h = steel(g, hexcol(GOLD)[:3], "metal_plate_02", self.gold_scale, amount=.22, rough=.25, bumps=.05, wear=.25); ao = (.10, .4)
        else: c, r, me, h = steel(g, hexcol(GUN if role == "gun" else DARK)[:3], "metal_plate_02", .9, amount=.5, rough=.42, metal=.7 if role == "gun" else .3, wear=.3); ao = (.14, .5)
        c, r, me, h = self.after(g, role, c, r, me, h); return g.finish(m, c, r, me, h, bump=.0035, ao=ao)


def leather(g, base, scale=2.2):      # colour, roughness, metal, height
    b = g.rgb(hexcol(base)[:3]); c = g.mix(1.0, b, g.vmath("SCALE", (1, 1, 1), scale=g.grain("leather_white", scale)), "MULTIPLY", clamp=False)
    return c, g.add(.44, g.shine("leather_white", scale)), g.val(0.0), g.mul(g.relief("leather_white", scale), .9)


def swap(g, k, a, b): return tuple(g.mix(k, x, y) if i == 0 else g.add(g.mul(x, g.sub(1.0, k)), g.mul(y, k)) for i, (x, y) in enumerate(zip(a, b)))


def side_marks(g, b, file, c, size, wall):      # the same marking on both sides, the right way round
    for s in (1, -1): dc, da = g.decal(file, g.y if s > 0 else g.mul(g.y, -1.0), g.z, (c[0] * s, c[1]), size, g.mul(wall, g.step(g.x, 0, .001 * s))); b = g.mix(da, b, dc)
    return b


def build(id_, ship):
    def done(_id, M, root, views=None, anim=None, *a, **k): bake_and_export(id_, id_, root, kit.PAINTED, ship.paint, anim)
    kit.done = done; runpy.run_path(os.path.join(STERLING, f"build_{id_}.py"))
