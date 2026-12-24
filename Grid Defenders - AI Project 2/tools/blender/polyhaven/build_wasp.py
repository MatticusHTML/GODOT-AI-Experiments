"""Pippa's drone, the Wasp, with a Poly Haven skin: the same powder coat as her ship, bolted shell plates and a scorched tail."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sterling_skin import *


class Wasp(Ship):
    pink = "#ea2380"; tex = "weathered_pvc_tank"; scale = 1.0; rough = .38; bumps = .5; gold_scale = 1.5
    def seams(self, g, role):
        tail = g.step(g.y, .11, .10); ang = g.math("ARCTAN2", g.x, g.sub(g.z, .02)); return g.mul(g.mul(tail, g.step(g.z, .41, .40)), g.mx(g.at(g.y, -.20, -.40, -.60, w=.0065), g.mul(g.at(g.ax, .0, w=.0045), g.step(g.nz, -.2, -.4))))
    def rivets(self, g, role):
        ang = g.mul(g.math("ARCTAN2", g.x, g.sub(g.z, .02)), .36); return g.mul(g.mul(g.step(g.y, .11, .10), g.step(g.z, .41, .40)), g.mx(*[g.dots(g.sub(g.y, y - .022), ang, .058, .0080) for y in (-.20, -.40, -.60)]))
    def marks(self, g, b, role): return side_marks(g, b, "wasp_no.png", (-.10, .03), (.19, .139), g.step(g.math("ABSOLUTE", g.nx), .5, .7)) if role == "white" else b
    def after(self, g, role, c, r, me, h):
        k = g.mul(g.step(g.add(g.y, g.mul(g.sub(g.noise(7.0, 5.0, .65, 5.0), .5), .3)), -.58, -.86), .7); return g.mix(k, c, g.mix(.75, c, (.045, .035, .05))), g.add(r, g.mul(k, .3)), me, h


build("wasp", Wasp())
