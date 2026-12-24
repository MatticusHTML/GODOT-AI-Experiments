"""Pippa's "Prototype 9" with a Poly Haven skin: workshop powder coat, brushed brass, burn marks round the lightning prongs and her own notes in marker."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sterling_skin import *


class Pippa(Ship):
    pink = "#e63a92"; tex = "weathered_pvc_tank"; scale = .7; rough = .36; bumps = .42; gold_scale = 1.1
    def seams(self, g, role):
        nose = g.mul(g.step(g.y, .27, .28), g.step(g.y, 1.56, 1.55)); back = g.step(g.y, -1.09, -1.10); wall = g.step(g.math("ABSOLUTE", g.nx), .3, .5)
        return g.mx(g.mul(nose, g.at(g.y, .60, 1.06, 1.36)), g.mul(g.mul(back, g.step(g.z, .60, .59)), g.at(g.y, -1.30, -1.62)), g.mul(g.mul(back, wall), g.line(g.rrect(g.y, g.z, (-1.46, .27), (.10, .075), .018), .005)), g.mul(g.step(g.z, .66, .67), g.at(g.z, .90, 1.16)))
    def rivets(self, g, role):
        t = g.add(g.x, g.z); return g.mx(*[g.mul(g.step(g.ax, .60, .59), g.dots(g.sub(g.y, y), t, .052, .0068)) for y in (.575, 1.035, 1.335, -1.325, -1.645)])
    def marks(self, g, b, role):
        if role != "white": return b
        wall = g.mul(g.step(g.math("ABSOLUTE", g.nx), .3, .5), g.step(g.math("ABSOLUTE", g.nz), .75, .6))
        b = side_marks(g, b, "p9_name.png", (-1.46, .27), (.19, .13), wall); return side_marks(g, b, "p9_tally.png", (1.17, .02), (.30, .12), wall)
    def after(self, g, role, c, r, me, h):
        soot = g.mul(g.step(g.add(g.y, g.mul(g.sub(g.noise(5.0, 5.0, .65, 5.0), .5), .75)), 1.35, 2.05), .92); smoke = g.mul(g.step(g.add(g.y, g.mul(g.sub(g.noise(4.0, 5.0, .65, 6.0), .5), .6)), -1.55, -2.15), .65); k = g.mx(soot, smoke)
        return g.mix(k, c, g.mix(.75, c, (.045, .035, .05))), g.add(r, g.mul(k, .30)), g.mul(me, g.sub(1.0, g.mul(k, .5))), h


build("pippa", Pippa())
