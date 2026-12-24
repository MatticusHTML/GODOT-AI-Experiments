"""Conrad's "Hostile Takeover" with a Poly Haven skin: bank-vault armour, a real leather dog collar and a leather nose."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sterling_skin import *


class Conrad(Ship):
    pink = "#c2266c"; tex = "blue_metal_plate"; scale = .5; bumps = .34; rough = .36; alt = {"white2": ("metal_plate", .8, .30, .22)}
    def seams(self, g, role):
        back = g.step(g.y, .47, .46); body = g.mul(back, g.step(g.ax, .99, .98)); head = g.mul(g.step(g.y, .86, .87), g.step(g.y, 1.95, 1.94)); wing = g.step(g.ax, 1.14, 1.15); eng = g.mul(g.step(g.z, .13, .14), g.mul(g.step(g.ax, .5, .51), back))
        side = g.step(g.math("ABSOLUTE", g.nx), .35, .55)
        return g.mx(g.mul(body, g.at(g.y, .02, -.42, -.86, -1.30, w=.0075)), g.mul(g.mul(back, side), g.at(g.z, .16, w=.007)), g.mul(eng, g.at(g.y, -.68, -1.18, w=.007)), g.mul(head, g.mx(g.at(g.y, 1.22, w=.007), g.mul(g.step(g.z, .10, .11), g.at(g.ax, .30, w=.006)))), g.mul(g.mul(wing, g.step(g.z, .14, .13)), g.at(g.ax, 1.62, 2.06, w=.0065)))
    def rivets(self, g, role):
        back = g.step(g.y, .47, .46); head = g.step(g.y, .86, .87); t = g.add(g.x, g.mul(g.z, .9))
        return g.mx(g.mul(back, g.mx(*[g.dots(g.sub(g.y, y + .03), t, .085, .0105) for y in (.02, -.42, -.86, -1.30)])), g.mul(head, g.dots(g.sub(g.y, 1.255), t, .085, .0105)), g.mul(g.step(g.ax, 1.14, 1.15), g.mx(*[g.dots(g.sub(g.ax, x + .028), g.y, .075, .0095) for x in (1.62, 2.06)])))
    def marks(self, g, b, role):
        if role != "white": return b
        wall = g.step(g.math("ABSOLUTE", g.nx), .3, .5)
        b = side_marks(g, b, "ht_name.png", (-.62, -.06), (.62, .078), g.mul(wall, g.step(g.ax, 1.0, .99))); up = g.mul(g.step(g.nz, .5, .7), g.step(g.ax, 1.14, 1.15))
        for s in (1, -1): dc, da = g.decal("sa_crest.png", g.x, g.y, (1.34 * s, -.52), (.26, .26), g.mul(up, g.step(g.x, 0, .001 * s))); b = g.mix(da, b, dc)
        return b
    def after(self, g, role, c, r, me, h):
        if role == "pink":      # the collar: thick stitched leather
            rad = g.math("SQRT", g.add(g.math("POWER", g.x, 2.0), g.math("POWER", g.sub(g.z, .06), 2.0))); k = g.mul(g.inside(g.y, .47, .85), g.step(rad, .86, .88)); L = list(leather(g, "#b01c5c", 1.5))
            ang = g.mul(g.math("ARCTAN2", g.x, g.sub(g.z, .06)), 1.05); dash = g.step(g.math("ABSOLUTE", g.sub(g.math("FRACT", g.math("DIVIDE", ang, .055)), .5)), .36, .30); st = g.mul(dash, g.at(g.y, .525, .795, w=.0095))
            L[0] = g.mix(st, L[0], (.95, .72, .34)); L[3] = g.add(L[3], g.mul(st, .8)); return swap(g, k, (c, r, me, h), tuple(L))
        if role == "dark":      # the nose
            k = g.mul(g.step(g.y, 1.88, 1.90), g.step(g.z, .02, .04)); L = list(leather(g, "#201a22", 3.2)); L[1] = g.sub(L[1], .16); return swap(g, k, (c, r, me, h), tuple(L))
        return c, r, me, h


build("conrad", Conrad())
