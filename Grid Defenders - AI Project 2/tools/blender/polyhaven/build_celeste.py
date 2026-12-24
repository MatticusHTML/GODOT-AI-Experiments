"""Celeste's "Swan Song" with a Poly Haven skin: silky feathers with fine barbs, porcelain lacquer and brushed gold."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sterling_skin import *


class Celeste(Ship):
    pink = "#e0549a"; tex = "blue_metal_plate"; scale = .8; rough = .38; bumps = .12
    def barbs(self, g):      # fine lines that run along the feathers: out on the wings, back on the body and tail
        out = []
        for sc, rot in (((2.2, 46.0, 46.0), (0, 0, .0)), ((46.0, 2.6, 30.0), (0, 0, 0))):
            mp = g.N.new("ShaderNodeMapping"); g.link(g.pos, mp.inputs[0]); mp.inputs["Scale"].default_value = sc; out.append(g.noise(1.0, 3.0, .55, 3.0, vec=mp.outputs[0]))
        k = g.step(g.ax, .62, .80); return g.add(g.mul(out[0], k), g.mul(out[1], g.sub(1.0, k)))
    def seams(self, g, role):
        eng = g.mul(g.step(g.y, -.86, -.87), g.mul(g.step(g.z, .56, .55), g.step(g.ax, .96, .95))); breast = g.mul(g.step(g.z, .10, .09), g.step(g.ax, .8, .79))
        return g.mx(g.mul(eng, g.at(g.y, -1.04, -1.50)), g.mul(breast, g.at(g.y, 1.46, 1.0, .48, -.12, w=.005)))
    def marks(self, g, b, role): return side_marks(g, b, "ss_name.png", (-1.27, .20), (.38, .070), g.mul(g.step(g.math("ABSOLUTE", g.nx), .4, .6), g.step(g.ax, .74, .76))) if role == "white" else b
    def after(self, g, role, c, r, me, h):
        if role not in ("white", "white2", "pink"): return c, r, me, h
        neck = g.mul(g.mul(g.step(g.y, .02, .06), g.step(g.z, .16, .24)), g.step(g.ax, .50, .46)); k = g.add(g.mul(self.barbs(g), g.sub(1.0, g.mul(neck, .85))), g.mul(neck, .425)); soft = g.mul(g.step(k, .60, .38), g.mul(g.sub(1.0, neck), .42 if role != "pink" else .50))
        c = g.mix(soft, c, g.mix(1.0, c, (.62, .52, .66) if role != "pink" else (.62, .30, .50), "MULTIPLY")); return c, g.add(r, g.mul(g.sub(k, .5), .22)), me, g.add(h, g.mul(k, 1.1))


build("celeste", Celeste())
