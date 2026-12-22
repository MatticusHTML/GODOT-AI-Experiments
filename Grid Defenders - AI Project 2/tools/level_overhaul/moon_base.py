"""Mission 2's science bases (breakable, like the city), Moon props and the carrier Bastion.
Run: blender -b --factory-startup --python moon_base.py -- <out folder> <carrier out folder>"""
import sys, os, math, random, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import *
from mathutils import noise
OUT, OUT2 = sys.argv[sys.argv.index("--") + 1:][:2]
PI = math.pi
CYAN, GOLD, WARM, WHITE, RED = (.16, .72, 1, 1), (1, .50, .06, 1), (1, .74, .42, 1), (.92, .97, 1, 1), (1, .08, .04, 1)
INFO = {}


class Base(Kit):
    def __init__(self, seed, size, cell=(8, 7, 8)):
        super().__init__(seed)
        n = [max(1, round(size[0] / cell[0])), max(1, round(size[2] / cell[2]))]
        self.size = size
        def f(p):
            return (min(n[0] - 1, max(0, int((p[0] / size[0] + .5) * n[0]))), max(0, int((p[1] - .01) / cell[1])), min(n[1] - 1, max(0, int((p[2] / size[2] + .5) * n[1]))))
        self.cell = f

    def split(self, a, b, c, d, m, nu, nv, col=(1, 1, 1, 1), **k):
        """A big quad cut into nu x nv, so it breaks along the chunks."""
        L = lambda p, q, t: tuple(p[i] + (q[i] - p[i]) * t for i in range(3))
        w, h = math.dist(a, b), math.dist(b, c)
        for i in range(nu):
            for j in range(nv):
                P = lambda s, t: L(L(a, b, s), L(d, c, s), t)
                s0, s1, t0, t1 = i / nu, (i + 1) / nu, j / nv, (j + 1) / nv
                self.quad(P(s0, t0), P(s1, t0), P(s1, t1), P(s0, t1), m, ((w * s0, h * t0), (w * s1, h * t0), (w * s1, h * t1), (w * s0, h * t1)), col=col, **k)

    def win(self, a, b, c, d, lit=.85):
        r = self.r
        self.quad(a, b, c, d, "window", ((0, 0), (1, 0), (1, 1), (0, 1)), (math.dist(a, b), math.dist(b, c)), (r.random(), r.random(), (r.uniform(.65, 1) if r.random() < lit else 0), 1))

    def plinth(self, x, z, rad, h=1.2, seg=16):
        """A foundation that goes 5 m into the ground, so slopes don't show a gap."""
        self.lathe(x, z, [(rad + .8, -5), (rad + .5, 0), (rad, h), (0, h)], "concrete", seg)

    def insides(self, x, z, rad, y0, y1, step=3.6, seg=10):
        """Floors and columns that only show once it is broken."""
        self.core = True
        y = y0
        while y < y1 - .5:
            for i in range(seg):
                p, q = 2 * PI * i / seg, 2 * PI * (i + 1) / seg
                for r0, r1 in ((0, rad * .5), (rad * .5, rad)):
                    A, B = (x + math.cos(p) * r0, z - math.sin(p) * r0), (x + math.cos(q) * r0, z - math.sin(q) * r0)
                    C, D = (x + math.cos(q) * r1, z - math.sin(q) * r1), (x + math.cos(p) * r1, z - math.sin(p) * r1)
                    for yy in (y, y - .35):
                        self.quad((A[0], yy, A[1]), (D[0], yy, D[1]), (C[0], yy, C[1]), (B[0], yy, B[1]), "core")
            for i in range(4):
                a = PI / 2 * i + .5
                self.box(x + math.cos(a) * rad * .55 - .25, y, z + math.sin(a) * rad * .55 - .25, x + math.cos(a) * rad * .55 + .25, min(y + step, y1), z + math.sin(a) * rad * .55 + .25, "core")
            y += step
        self.core = False

    def done(self, name, kind):
        self.export(os.path.join(OUT, name + ".glb"))
        ch = {}
        for pts, m, uv, u2, col, key, core in self.q:
            b = ch.setdefault("%d_%d_%d" % key, [1e9] * 3 + [-1e9] * 3)
            for p in pts:
                for i in range(3):
                    b[i] = min(b[i], p[i]); b[i + 3] = max(b[i + 3], p[i])
        INFO[name] = {"kind": kind, "size": list(self.size), "chunks": {k: [round(v, 2) for v in b] for k, b in ch.items()}}


def tubewin(k, a, b, r, seg=20, windows=(1, 8), step=2.6):
    """A pressurized module lying down: ribbed hull, port windows along both sides, domed ends."""
    a, b = Vector(a), Vector(b); d = (b - a); L = d.length; d /= L
    s = Vector((-d.z, 0, d.x)); up = Vector((0, 1, 0))
    P = lambda t, an, rr: tuple(a + d * t + (s * math.cos(an) + up * math.sin(an)) * rr)
    n = max(1, round(L / step))
    for i in range(n):
        t0, t1 = L * i / n, L * (i + 1) / n
        for q in range(seg):
            p0, p1 = 2 * PI * q / seg, 2 * PI * (q + 1) / seg
            side = q in (windows[0], windows[1])
            if side and i % 2 == 0:
                e = (t1 - t0) * .18
                k.quad(P(t0, p0, r), P(t0 + e, p0, r), P(t0 + e, p1, r), P(t0, p1, r), "hull"); k.quad(P(t1 - e, p0, r), P(t1, p0, r), P(t1, p1, r), P(t1 - e, p1, r), "hull")
                k.win(P(t0 + e, p0, r - .06), P(t1 - e, p0, r - .06), P(t1 - e, p1, r - .06), P(t0 + e, p1, r - .06))
            else:
                k.quad(P(t0, p0, r), P(t1, p0, r), P(t1, p1, r), P(t0, p1, r), "hull", ((t0, p0 * r), (t1, p0 * r), (t1, p1 * r), (t0, p1 * r)))
            k.quad(P(t0 - .16, p0, r + .16), P(t0 + .16, p0, r + .16), P(t0 + .16, p1, r + .16), P(t0 - .16, p1, r + .16), "hulldark")
    for (o, sg) in ((0, -1), (L, 1)):
        for j in range(4):
            r0, r1 = r * math.cos(PI / 8 * j), r * math.cos(PI / 8 * (j + 1))
            x0, x1 = o + sg * r * .5 * math.sin(PI / 8 * j), o + sg * r * .5 * math.sin(PI / 8 * (j + 1))
            for q in range(seg):
                p0, p1 = 2 * PI * q / seg, 2 * PI * (q + 1) / seg
                k.quad(P(x0, p0, r0), P(x1, p0, r1), P(x1, p1, r1), P(x0, p1, r0), "hull")


def dome(k, x, y, z, r, seg=20, rows=6, glass=.45, squash=.85):
    for j in range(rows):
        a0, a1 = PI / 2 * j / rows, PI / 2 * (j + 1) / rows
        for i in range(seg):
            p, q = 2 * PI * i / seg, 2 * PI * (i + 1) / seg
            f = lambda a, t, rr=r: (x + math.cos(a) * math.cos(t) * rr, y + math.sin(a) * rr * squash, z - math.cos(a) * math.sin(t) * rr)
            A, B, C, D = f(a0, p), f(a0, q), f(a1, q), f(a1, p)
            if 0 < j < rows - 1 and k.r.random() < glass:
                k.win(A, B, C, D, .9)
            else:
                k.quad(A, B, C, D, "hull", ((p * r, a0 * r), (q * r, a0 * r), (q * r, a1 * r), (p * r, a1 * r)))
            k.tube(f(a0, p, r + .05), f(a1, p, r + .05), .17, "hulldark", 5)
            if j:
                k.tube(f(a0, p, r + .05), f(a0, q, r + .05), .13, "hulldark", 5)


def airlock(k, x, z, dx, dz, r=2.6, L=7):
    """A short round corridor with a lit door, sticking out toward (dx, dz)."""
    a = Vector((x, 2.6, z)); d = Vector((dx, 0, dz)).normalized(); b = a + d * L
    s = Vector((-d.z, 0, d.x)); seg = 14
    for i in range(seg):
        p, q = 2 * PI * i / seg, 2 * PI * (i + 1) / seg
        f = lambda c, an, rr: tuple(c + (s * math.cos(an) + Vector((0, 1, 0)) * math.sin(an)) * rr)
        k.quad(f(a, p, r), f(b, p, r), f(b, q, r), f(a, q, r), "hull")
        for t in (.35, .7, 1.0):
            c = a + d * L * t
            k.quad(f(c - d * .25, p, r + .22), f(c + d * .1, p, r + .22), f(c + d * .1, q, r + .22), f(c - d * .25, q, r + .22), "warn" if t == 1 else "hulldark")
        k.quad(tuple(b), f(b, p, r), f(b, q, r), tuple(b), "hulldark")
    e = b + d * .06
    for sg in (-1, 1):
        k.quad(tuple(e + s * sg * .1 - Vector((0, 1.9, 0))), tuple(e + s * sg * 1.2 - Vector((0, 1.9, 0))), tuple(e + s * sg * 1.2 + Vector((0, 1.2, 0))), tuple(e + s * sg * .1 + Vector((0, 1.2, 0))), "metal")
    k.quad(tuple(e - s * 1.2 + Vector((0, 1.4, 0))), tuple(e + s * 1.2 + Vector((0, 1.4, 0))), tuple(e + s * 1.2 + Vector((0, 1.7, 0))), tuple(e - s * 1.2 + Vector((0, 1.7, 0))), "neon", col=CYAN)


def m_dome():
    k = Base(1, (34, 18, 34))
    k.plinth(0, 0, 15.5)
    k.lathe(0, 0, [(15.2, 1.2), (15.2, 4.6), (14.6, 5.0)], "hull", 24)
    for i in range(24):
        p, q = 2 * PI * (i + .15) / 24, 2 * PI * (i + .85) / 24
        f = lambda y, t: (math.cos(t) * 15.26, y, -math.sin(t) * 15.26)
        k.win(f(2.0, p), f(2.0, q), f(3.9, q), f(3.9, p)) if i % 2 else k.quad(f(3.2, p), f(3.2, q), f(3.4, q), f(3.4, p), "neon", col=CYAN)
    dome(k, 0, 4.9, 0, 14.6, 24, 7)
    k.lathe(0, 0, [(2.6, 17.0), (2.6, 18.4), (1.2, 19.2), (0, 19.2)], "hulldark", 14); k.lathe(0, 0, [(2.66, 17.7), (2.66, 18.1)], "neon", 14, col=GOLD)
    airlock(k, 0, 14.5, 0, 1); airlock(k, 14.5, 0, 1, 0)
    k.insides(0, 0, 13.6, 1.3, 14)
    k.done("Moon_Dome", "low")


def m_hab():
    k = Base(2, (44, 16, 26))
    for i, (x0, x1, y, z, r) in enumerate(((-20, 20, 4.6, -6, 3.6), (-20, 20, 4.6, 5.5, 3.6), (-13, 13, 11.6, 0, 3.3))):
        tubewin(k, (x0, y, z), (x1, y, z), r)
        for j in range(5):
            x = x0 + 3 + (x1 - x0 - 6) * j / 4
            for s in (-1, 1):
                k.tube((x, y - r * .6, z + s * r * .7), (x, -4 if y < 6 else 7.5, z + s * (r + .8 if y < 6 else r)), .24, "metal", 7)
        k.tube((x0 + 1, y + r + .25, z), (x1 - 1, y + r + .25, z), .18, "neon", 6, col=(CYAN, GOLD, CYAN)[i])
    k.lathe(-9, -.3, [(2.5, 0), (2.5, 14)], "hull", 14); k.lathe(9, -.3, [(2.5, 0), (2.5, 14)], "hull", 14)
    airlock(k, 0, 8, 0, 1, 2.5, 6)
    for x in (-14, 0, 14):
        k.box(x - 1.5, 8.3, 4.4, x + 1.5, 9.4, 6.6, "metal")
    k.tube((6, 14.9, 0), (6, 22, 0), .12, "metal", 6, .05); k.cyl(6, 22, 0, 22.4, .22, .22, "neon", 8, col=RED)
    k.core = True
    for y, z in ((3.4, -6), (3.4, 5.5), (10.6, 0)):
        k.split((-19, y, z + 3), (19, y, z + 3), (19, y, z - 3), (-19, y, z - 3), "core", 6, 1)
        for j in range(7):
            k.split((-18 + j * 6, y, z - 3), (-18 + j * 6, y, z + 3), (-18 + j * 6, y + 3, z + 3), (-18 + j * 6, y + 3, z - 3), "core", 1, 1)
    k.core = False
    k.done("Moon_Hab", "low")


def m_lab():
    k = Base(3, (32, 26, 32)); n = 16
    k.plinth(0, 0, 14.5)
    f = lambda r, y, i: (math.cos(2 * PI * i / n + PI / n) * r, y, -math.sin(2 * PI * i / n + PI / n) * r)
    y = 1.2
    for fl, (r0, r1) in enumerate(((14, 14.4), (14.4, 13.2), (11, 11.2), (11.2, 10))):
        for i in range(n):
            k.quad(f(r0, y, i), f(r0, y, i + 1), f(r0, y + 1.3, i + 1), f(r0, y + 1.3, i), "hull")
            k.win(f(r0 - .1, y + 1.3, i), f(r0 - .1, y + 1.3, i + 1), f(r1 - .1, y + 4.4, i + 1), f(r1 - .1, y + 4.4, i), .8)
            k.quad(f(r1 + .4, y + 4.4, i), f(r1 + .4, y + 4.4, i + 1), f(r1 + .4, y + 5.4, i + 1), f(r1 + .4, y + 5.4, i), "hulldark")
            k.quad(f(r1 - .1, y + 4.4, i), f(r1 - .1, y + 4.4, i + 1), f(r1 + .4, y + 4.4, i + 1), f(r1 + .4, y + 4.4, i), "hulldark")
            k.tube(f(r0 + .1, y + 1.2, i), f(r1 + .3, y + 4.6, i), .26, "hull", 6)
            if fl % 2 == 0:
                k.quad(f(r1 + .46, y + 4.8, i), f(r1 + .46, y + 4.8, i + 1), f(r1 + .46, y + 5.05, i + 1), f(r1 + .46, y + 5.05, i), "neon", col=CYAN)
        y += 5.4
        k.lathe(0, 0, [(0, y), (r1 * .5, y), (r1 + .4, y)], "hulldark", n)
    dome(k, 0, y, 0, 6, 16, 4, .3)
    for i in range(6):
        a = i * 1.05 + .3
        k.box(math.cos(a) * 12.4 - .9, 12.0, math.sin(a) * 12.4 - .9, math.cos(a) * 12.4 + .9, 13.4, math.sin(a) * 12.4 + .9, "metal")
    airlock(k, 0, 13, 0, 1)
    k.insides(0, 0, 12.6, 1.3, 11, 5.4, 12); k.insides(0, 0, 9.6, 12.1, 22, 5.4, 12)
    k.done("Moon_Lab", "mid")


def bowl(k, c, d, R, depth, m="hull", seg=28, rows=5, ribs=True):
    """A dish: opening toward d."""
    c, d = Vector(c), Vector(d).normalized()
    s = d.cross(Vector((0, 1, 0)) if abs(d.y) < .95 else Vector((1, 0, 0))).normalized(); t = s.cross(d)
    f = lambda r, a, o=0: tuple(c + d * ((r / R) ** 2 * depth - depth + o) + (s * math.cos(a) + t * math.sin(a)) * r)
    for j in range(rows):
        for i in range(seg):
            a0, a1 = 2 * PI * i / seg, 2 * PI * (i + 1) / seg
            r0, r1 = R * j / rows, R * (j + 1) / rows
            k.quad(f(r0, a0), f(r1, a0), f(r1, a1), f(r0, a1), m, ((r0, a0 * 6), (r1, a0 * 6), (r1, a1 * 6), (r0, a1 * 6)))
            k.quad(f(r0, a1, -.25), f(r1, a1, -.25), f(r1, a0, -.25), f(r0, a0, -.25), "hulldark")
            if ribs and i % 4 == 0 and j < rows - 1:
                k.tube(f(r0, a0, -.7), f(r1, a0, -.7), .16, "metal", 5)
            if j == rows - 1:
                k.tube(f(R, a0), f(R, a1), .16, "metal", 5)
    tip = c + d * R * .62
    for i in range(3):
        k.tube(f(R * .72, 2 * PI * i / 3), tuple(tip), .13, "metal", 6)
    k.tube(tuple(tip - d * .9), tuple(tip + d * .5), .75, "hulldark", 10, cap=True); k.tube(tuple(tip + d * .5), tuple(tip + d * .8), .35, "neon", 8, col=RED, cap=True)


def m_dish():
    k = Base(4, (30, 34, 30))
    k.plinth(0, 0, 9)
    k.lathe(0, 0, [(8.6, 1.2), (8.2, 5), (5, 7), (4.2, 13), (5, 14), (5, 16), (0, 16)], "hull", 18)
    k.lathe(0, 0, [(8.55, 3.0), (8.5, 3.35)], "neon", 18, col=GOLD); k.lathe(0, 0, [(5.06, 14.8), (5.06, 15.2)], "neon", 18, col=CYAN)
    for s in (-1, 1):
        k.box(s * 4.6 - .8, 14, -2.4, s * 4.6 + .8, 21, 2.4, "hulldark"); k.tube((s * 3.6, 20, 0), (s * 5.8, 20, 0), 1.5, "metal", 14, cap=True)
    bowl(k, (0, 24.5, 1.5), (.18, .72, .67), 14.5, 4.6)
    k.tube((0, 20, 0), (0, 21.5, .8), 2.6, "hulldark", 12, 1.6, cap=True)
    k.box(9, -3, -3.4, 14, 3.6, 3.4, "hull"); k.box(9.5, 1.2, 3.42, 13.5, 2.6, 3.5, "neon", col=WARM)
    k.insides(0, 0, 4.2, 5, 14, 4.2, 8)
    k.done("Moon_Dish", "mid")


def m_observatory():
    k = Base(5, (28, 26, 28)); seg = 28
    k.plinth(0, 0, 12.4)
    k.lathe(0, 0, [(12, 1.2), (12, 7), (12.6, 7.4), (12.6, 9.2), (11.6, 9.8)], "hull", seg); k.lathe(0, 0, [(12.66, 8.0), (12.66, 8.5)], "neon", seg, col=CYAN)
    for i in range(seg):
        if i % 3 == 0:
            p, q = 2 * PI * i / seg, 2 * PI * (i + 1) / seg
            g = lambda y, t: (math.cos(t) * 12.05, y, -math.sin(t) * 12.05)
            k.win(g(3, p), g(3, q), g(5.6, q), g(5.6, p))
    rows, R = 7, 11.6
    for j in range(rows):
        a0, a1 = PI / 2 * j / rows, PI / 2 * (j + 1) / rows
        for i in range(seg):
            if i in (6, 7) and j >= 1:                 # the open slit, looking up and ahead
                continue
            p, q = 2 * PI * i / seg, 2 * PI * (i + 1) / seg
            f = lambda a, t, rr=R: (math.cos(a) * math.cos(t) * rr, 9.8 + math.sin(a) * rr, -math.cos(a) * math.sin(t) * rr)
            k.quad(f(a0, p), f(a0, q), f(a1, q), f(a1, p), "hull", ((p * R, a0 * R), (q * R, a0 * R), (q * R, a1 * R), (p * R, a1 * R)))
            k.quad(f(a0, q, R - .35), f(a0, p, R - .35), f(a1, p, R - .35), f(a1, q, R - .35), "hulldark")
            if i in (6, 8):
                k.tube(f(a0, p, R + .1), f(a1, p, R + .1), .32, "hulldark", 6)
    k.tube((0, 11, 1.5), (0, 20.5, -8.2), 2.3, "hulldark", 18, cap=True); k.tube((0, 20.2, -7.9), (0, 21.2, -8.95), 2.6, "hull", 18, cap=False); k.tube((0, 20.4, -8.1), (0, 20.6, -8.3), 2.2, "carglass", 18, cap=True)
    airlock(k, 0, 11.6, 0, 1, 2.4, 6)
    k.insides(0, 0, 11, 1.3, 9, 4.2, 12)
    k.done("Moon_Observatory", "mid")


def m_tower():
    k = Base(6, (20, 48, 20), (10, 9, 10)); n = 12
    k.plinth(0, 0, 8.5, 2.0)
    k.lathe(0, 0, [(7.6, 2), (4.2, 9), (3.4, 14), (3.2, 31), (4.4, 34), (8.4, 36), (8.8, 37)], "hull", n)
    for i in range(4):
        a = PI / 2 * i + PI / 4
        for y0, y1, r0, r1 in ((2, 16, 9.2, 5.2), (16, 34, 5.2, 5.0)):
            k.tube((math.cos(a) * r0, y0, math.sin(a) * r0), (math.cos(a) * r1, y1, math.sin(a) * r1), .4, "metal", 7)
    for y in (12, 18, 24, 30):
        k.lathe(0, 0, [(5.3, y), (5.3, y + .5), (3.2, y + .5)], "hulldark", n); k.lathe(0, 0, [(5.36, y + .12), (5.36, y + .36)], "neon", n, col=CYAN)
    f = lambda r, y, i: (math.cos(2 * PI * i / n) * r, y, -math.sin(2 * PI * i / n) * r)
    for i in range(n):
        k.win(f(8.6, 37, i), f(8.6, 37, i + 1), f(9.8, 41, i + 1), f(9.8, 41, i), 1.0); k.tube(f(8.65, 37, i), f(9.85, 41, i), .22, "hulldark", 6)
    k.lathe(0, 0, [(10.6, 41), (10.8, 42), (7, 43.4), (3, 44), (0, 44)], "hulldark", n); k.lathe(0, 0, [(10.86, 41.3), (10.86, 41.75)], "neon", n, col=GOLD)
    bowl(k, (4.0, 46.5, 0), (.5, .6, .3), 2.6, .8, seg=14, rows=3, ribs=False); k.tube((4, 43.6, 0), (4, 45.6, 0), .3, "metal", 6)
    k.tube((-2, 44, 0), (-2, 53, 0), .2, "metal", 6, .07); k.cyl(-2, 53, 0, 53.5, .3, .3, "neon", 8, col=RED)
    k.insides(0, 0, 7.6, 36.6, 40, 5, 10); k.insides(0, 0, 3.0, 3, 32, 5, 8)
    k.done("Moon_Tower", "tower")


def m_green():
    k = Base(7, (46, 11, 20)); n = 14; R = 8.6
    k.box(-22.5, -5, -9.4, 22.5, 1.2, 9.4, "concrete")
    for j in range(16):
        x0, x1 = -21.5 + j * 43 / 16, -21.5 + (j + 1) * 43 / 16
        for i in range(n):
            a0, a1 = PI * i / n, PI * (i + 1) / n
            f = lambda x, a, r=R: (x, 1.2 + math.sin(a) * r, math.cos(a) * r)
            if i in (0, n - 1) or j in (0, 15):
                k.quad(f(x0, a0), f(x1, a0), f(x1, a1), f(x0, a1), "hull")
            else:
                k.quad(f(x0, a0), f(x1, a0), f(x1, a1), f(x0, a1), "railglass")
            k.tube(f(x0, a0), f(x0, a1), .18, "hull", 5)
            if i % 2 == 0:
                k.tube(f(x0, a0), f(x1, a0), .11, "hull", 5)
        if 0 < j < 15:
            for z in (-5, 0, 5):
                k.box(x0 + .2, 1.2, z - 1.4, x1 - .2, 2.0, z + 1.4, "hulldark"); h = k.r.uniform(1.0, 2.2)
                k.box(x0 + .3, 2.0, z - 1.3, x1 - .3, 2.0 + h, z + 1.3, "leafbox", col=(k.r.uniform(.7, 1.1), k.r.uniform(.9, 1.2), .7, 1))
            k.box(x0 + .1, 8.2, -.25, x1 - .1, 8.5, .25, "neon", col=(1, .35, .85, 1))
            for z in (-5, 5):
                k.box(x0 + .1, 6.2, z - .15, x1 - .1, 6.4, z + .15, "neon", col=(1, .45, .8, 1))
    for s in (-1, 1):
        for i in range(n):
            a0, a1 = PI * i / n, PI * (i + 1) / n
            f = lambda a: (s * 21.5, 1.2 + math.sin(a) * R, math.cos(a) * R)
            k.quad((s * 21.5, 1.2, 0), f(a0), f(a1), (s * 21.5, 1.2, 0), "hull")
        airlock(k, s * 20.5, 0, s, 0, 2.2, 5)
    k.core = True
    k.split((-21, 1.25, 8), (21, 1.25, 8), (21, 1.25, -8), (-21, 1.25, -8), "core", 6, 3)
    k.core = False
    k.done("Moon_Greenhouse", "low")


def m_reactor():
    k = Base(8, (34, 24, 24))
    for x in (-8.5, 8.5):
        k.plinth(x, 0, 7)
        k.lathe(x, 0, [(6.8, 1.2), (5.2, 8), (4.7, 13), (5.0, 18), (5.6, 21), (5.1, 21), (4.4, 14)], "hull", 24)
        for y, r in ((4, 6.15), (10, 5.05), (19.8, 5.42)):
            k.lathe(x, 0, [(r + .1, y), (r + .1, y + .45)], "neon", 24, col=GOLD if y > 15 else CYAN)
        k.lathe(x, 0, [(0, 17), (4.6, 17)], "neon", 20, col=(.35, .75, 1, 1))
        for i in range(8):
            a = PI / 4 * i
            k.tube((x + math.cos(a) * 7.6, 0, math.sin(a) * 7.6), (x + math.cos(a) * 5.3, 9.5, math.sin(a) * 5.3), .3, "metal", 6)
    k.box(-4, -4, -5, 4, 7.5, 5, "hull"); k.box(-4.05, 3, -3.6, 4.05, 5.2, 3.6, "window", col=(.4, .7, .95, 1))
    for z in (-2.4, 0, 2.4):
        k.tube((-6, 9, z), (6, 9, z), .55, "metal", 10); k.tube((-3, 7.5, z), (-3, 9, z), .55, "metal", 10)
    k.tube((12, 1, 6), (16, 1, 6), .8, "metal", 10)
    k.insides(-8.5, 0, 4.6, 2, 14, 5, 8); k.insides(8.5, 0, 4.6, 2, 14, 5, 8)
    k.done("Moon_Reactor", "mid")


# ---------------------------------------------------------------- props (one mesh each)
def prop(k, name, smooth=False, out=None):
    k.export(os.path.join(out or OUT, name + ".glb"), chunks=False, smooth=smooth)


def props():
    k = Kit(20)                                             # solar array on a tracker, facing the sun (right, up, ahead)
    d = Vector((.66, .50, -.60)).normalized(); s = d.cross(Vector((0, 1, 0))).normalized(); t = s.cross(d)
    c = Vector((0, 5.2, 0)); P = lambda a, b, n=0: tuple(c + s * a + t * b + d * n)
    k.tube((0, -3, 0), (0, 4.8, 0), .35, "metal", 10); k.tube(P(-6.4, 0, -.4), P(6.4, 0, -.4), .2, "metal", 8)
    for i in range(6):
        for j in range(3):
            a, b = -6.3 + i * 2.1, -3.15 + j * 2.1
            k.quad(P(a + .06, b + .06), P(a + 2.04, b + .06), P(a + 2.04, b + 2.04), P(a + .06, b + 2.04), "solar", ((0, 0), (1, 0), (1, 1), (0, 1)))
    k.quad(P(-6.4, -3.25, -.08), P(-6.4, 3.25, -.08), P(6.4, 3.25, -.08), P(6.4, -3.25, -.08), "hull")
    prop(k, "Moon_Solar")
    k = Kit(21)                                             # landing pad
    k.lathe(0, 0, [(14.5, -4), (14, .5), (13.4, .9), (0, .9)], "concrete", 32); k.lathe(0, 0, [(12.4, .94), (12.9, .94)], "neon", 32, col=CYAN); k.lathe(0, 0, [(8.2, .93), (8.7, .93)], "warn", 32)
    for i in range(12):
        a = PI / 6 * i; k.tube((math.cos(a) * 13.7, .5, math.sin(a) * 13.7), (math.cos(a) * 13.7, 1.6, math.sin(a) * 13.7), .16, "neon", 7, col=GOLD, cap=True)
    prop(k, "Moon_Pad")
    k = Kit(22)                                             # lander
    for i in range(8):
        a0, a1 = PI / 4 * i + PI / 8, PI / 4 * (i + 1) + PI / 8
        f = lambda r, y, a: (math.cos(a) * r, y, math.sin(a) * r)
        for r0, y0, r1, y1, m in ((3.4, 2, 3.6, 4.6, "gold"), (3.6, 4.6, 2.6, 5.2, "hulldark"), (2.6, 5.2, 2.8, 7.8, "hull"), (2.8, 7.8, 1.5, 9.4, "hull"), (1.5, 9.4, 0, 9.6, "hulldark"), (3.4, 2, 0, 1.8, "gold")):
            k.quad(f(r1, y1, a0), f(r1, y1, a1), f(r0, y0, a1), f(r0, y0, a0), m)
        if i % 2 == 0:
            a = a0; k.tube(f(3.3, 3.4, a), f(5.8, .5, a), .2, "metal", 7); k.tube(f(3.2, 2.1, a), f(5.8, .5, a), .13, "metal", 6); k.cyl(math.cos(a) * 5.8, .05, math.sin(a) * 5.8, .4, .8, .6, "metal", 12)
            k.quad(f(2.68, 6, a0 + .15), f(2.68, 6, a1 - .15), f(2.8, 7.2, a1 - .15), f(2.8, 7.2, a0 + .15), "window", ((0, 0), (1, 0), (1, 1), (0, 1)), (1.6, 1.2), (.4, .3, 1, 1))
    k.lathe(0, 0, [(.7, 2), (1.3, .7), (1.2, .7), (.6, 2)], "metal", 14); k.tube((.8, 9.4, 0), (.8, 11.4, 0), .06, "metal", 5)
    prop(k, "Moon_Lander")
    k = Kit(23)                                             # rover, 5.5 m
    k.box(-1.1, .8, -2.6, 1.1, 1.3, 2.6, "hulldark"); k.box(-1.0, 1.3, -.2, 1.0, 2.6, 2.3, "hull"); k.box(-1.02, 1.8, .2, 1.02, 2.4, 1.9, "window", col=(.2, .6, 1, 1))
    k.quad((-1, 1.3, -1.5), (-1, 2.6, -.2), (1, 2.6, -.2), (1, 1.3, -1.5), "carglass"); k.box(-.9, 1.3, -2.5, .9, 1.6, -1.6, "gold")
    for s2 in (-1, 1):
        for z in (-1.9, 0, 1.9):
            k.tube((s2 * 1.05, .62, z), (s2 * 1.6, .62, z), .62, "metal", 14, cap=True)
        k.box(s2 * .7 - .16, 1.05, -2.66, s2 * .7 + .16, 1.25, -2.58, "headlight", col=(1, .95, .85, 1))
    k.tube((.7, 2.6, 1.8), (.7, 4.2, 1.8), .04, "metal", 5)
    prop(k, "Moon_Rover")
    k = Kit(24)                                             # path light
    k.tube((0, -1, 0), (0, 2.6, 0), .1, "metal", 7); k.tube((0, 2.3, 0), (0, 2.7, 0), .2, "neon", 8, col=WARM, cap=True)
    prop(k, "Moon_Light")
    k = Kit(25)                                             # tank farm
    for i in range(3):
        x = -7 + i * 7
        k.lathe(x, 0, [(0, 2)] + [(3 * math.sin(PI * j / 10), 4.4 - 3 * math.cos(PI * j / 10)) for j in range(1, 11)], "hull", 18); k.lathe(x, 0, [(3.05, 4.1), (3.05, 4.7)], "warn", 18)
        for q in range(4):
            a = PI / 2 * q + PI / 4; k.tube((x + math.cos(a) * 2.6, -2, math.sin(a) * 2.6), (x + math.cos(a) * 2.2, 4, math.sin(a) * 2.2), .2, "metal", 6)
    k.tube((-7, 1.4, 0), (7, 1.4, 0), .3, "metal", 8)
    prop(k, "Moon_Tanks")
    # boulders: a cube cut by random planes, then roughened
    import bmesh
    for name, seed in (("Moon_Rock_A", 1), ("Moon_Rock_B", 2), ("Moon_Rock_C", 3)):
        clear(); r = random.Random(seed); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1)
        planes = [(Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized(), r.uniform(.55, .85)) for _ in range(11)]
        for v in bm.verts:
            p = v.co.copy()
            for n_, dd in planes:
                e = p.dot(n_) - dd
                if e > 0:
                    p -= n_ * e * .92
            q = p * 1.6 + Vector((seed * 7, 0, 0))
            p *= 1 + .10 * noise.noise(q * 1.3) + .05 * noise.noise(q * 3.7) + .022 * noise.noise(q * 9)
            v.co = Vector((p.x * 1.15, p.y, p.z * .78))
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(32)); me.materials.append(mat("moonrock")); me.uv_layers.new(name="UVMap")
        bpy.context.scene.collection.objects.link(bpy.data.objects.new("Whole", me)); save_glb(os.path.join(OUT, name + ".glb"))


# ---------------------------------------------------------------- the carrier Bastion
def carrier():
    """Origin: the middle of the flight deck's surface. Bow toward -z. The launch lanes run down the deck at x = -11, 0, 11."""
    from hq import text, emblem
    k = Kit(30)
    st = [(-76, 9, 1.6, 1.0), (-70, 13, 2.4, 3.0), (-52, 20, 4.5, 7), (-20, 23, 6.5, 10), (20, 24, 7.5, 12), (48, 24, 7.5, 12), (58, 21, 6.5, 10)]
    def cs(q):
        z, w, e, dp = q
        return [(-w, 0, z), (-w - 1.2, -.8, z), (-w - 1.2, -e * .55, z), (-w * .8, -e, z), (-w * .42, -dp, z), (w * .42, -dp, z), (w * .8, -e, z), (w + 1.2, -e * .55, z), (w + 1.2, -.8, z), (w, 0, z)]
    for i in range(len(st) - 1):
        N = 5
        for n in range(N):
            L = lambda t: tuple(st[i][j] + (st[i + 1][j] - st[i][j]) * t for j in range(4))
            a, b = cs(L(n / N)), cs(L((n + 1) / N))
            for q in range(9):
                w = math.dist(a[q], a[q + 1])
                k.quad(a[q + 1], a[q], b[q], b[q + 1], "hulldark" if q in (2, 6) or (n == 2 and q in (3, 5)) else "hull", ((a[q + 1][2], w), (a[q][2], 0), (b[q][2], 0), (b[q + 1][2], w)))
            k.quad(a[0], a[9], b[9], b[0], "deckdark")
            for sg, q in ((-1, 2), (1, 7)):
                p0, p1 = a[q], b[q]
                k.quad((p0[0] + sg * .1, p0[1] + .3, p0[2]), (p1[0] + sg * .1, p1[1] + .3, p1[2]), (p1[0] + sg * .1, p1[1] + .75, p1[2]), (p0[0] + sg * .1, p0[1] + .75, p0[2]), "neon", col=CYAN if i % 2 else GOLD)
                for w0 in (.15, .55):
                    zz = [p0[2] + (p1[2] - p0[2]) * t for t in (w0, w0 + .3)]; xx = [p0[0] + (p1[0] - p0[0]) * t + sg * .12 for t in (w0, w0 + .3)]
                    k.quad((xx[0], p0[1] + 1.4, zz[0]), (xx[1], p1[1] + 1.4, zz[1]), (xx[1], p1[1] + 2.2, zz[1]), (xx[0], p0[1] + 2.2, zz[0]), "window", ((0, 0), (1, 0), (1, 1), (0, 1)), (2.4, .8), (k.r.random(), k.r.random(), .9, 1))
    a, b = cs(st[0]), cs(st[-1])
    for q in range(1, 8):
        k.quad(a[0], a[q], a[q + 1], a[9], "hull"); k.quad(b[9], b[q + 1], b[q], b[0], "hulldark")
    # deck: panels, lane lines and arrows, edge lights
    for x in (-15.5, -5.5, 5.5, 15.5):
        k.box(x - .16, 0, -66, x + .16, .05, 46, "warn", bottom=False)
    for x in (-11, 0, 11):
        for z in range(-62, 40, 8):
            k.quad((x - 1.4, .05, z + 2.2), (x, .05, z), (x, .05, z + 1), (x - 1.4, .05, z + 3.2), "frame"); k.quad((x + 1.4, .05, z + 2.2), (x + 1.4, .05, z + 3.2), (x, .05, z + 1), (x, .05, z), "frame")
        for z in range(-66, 44, 6):
            for s in (-1, 1):
                k.box(x + s * 3.2 - .15, 0, z - .5, x + s * 3.2 + .15, .12, z + .5, "neon", col=CYAN)
        k.box(x - 3.4, 0, 27, x + 3.4, .5, 27.8, "hulldark"); k.quad((x - 3.4, .5, 27.8), (x + 3.4, .5, 27.8), (x + 3.4, 4.2, 30), (x - 3.4, 4.2, 30), "hull"); k.quad((x - 3.2, .8, 27.82), (x + 3.2, .8, 27.82), (x + 3.2, 1.2, 28.1), (x - 3.2, 1.2, 28.1), "neon", col=GOLD)
    # the island on the right edge: stepped, sloped, with a wide bridge window
    for (x0, x1, y0, y1, z0, z1, t) in ((17.5, 26, 0, 6, -14, 30, 1.0), (18.3, 25.4, 6, 12, -9, 25, 1.4), (18.6, 25.0, 12, 16.5, -5, 14, .8)):
        c0 = [(x0, y0, z1), (x1, y0, z1), (x1, y0, z0), (x0, y0, z0)]; c1 = [(x0 + t * .5, y1, z1 - t * 2), (x1 - t * .5, y1, z1 - t * 2), (x1 - t * .5, y1, z0 + t * 3), (x0 + t * .5, y1, z0 + t * 3)]
        for q in range(4):
            q2 = (q + 1) % 4; k.quad(c0[q], c0[q2], c1[q2], c1[q], "hull")
            for yy, hh, m in ((.55, .24, "window"),):
                lp = lambda A, B, t: tuple(A[i] + (B[i] - A[i]) * t for i in range(3))
                p0, p1 = lp(c0[q], c1[q], yy), lp(c0[q2], c1[q2], yy); p2, p3 = lp(c0[q2], c1[q2], yy + hh), lp(c0[q], c1[q], yy + hh)
                cen = Vector(((x0 + x1) / 2, 0, (z0 + z1) / 2)); n = max(1, round(math.dist(p0, p1) / 2.4))
                for j in range(n):
                    g = lambda A, B, t: tuple(Vector(A).lerp(Vector(B), t) + (Vector(A).lerp(Vector(B), t) - cen).normalized() * Vector((1, 0, 1)).length * 0 + Vector((0, 0, 0)))
                    off = (Vector(p1) - Vector(p0)).cross(Vector(p3) - Vector(p0)).normalized() * .06
                    A, B, C, D = (Vector(p0).lerp(Vector(p1), (j + .08) / n) + off, Vector(p0).lerp(Vector(p1), (j + .92) / n) + off, Vector(p3).lerp(Vector(p2), (j + .92) / n) + off, Vector(p3).lerp(Vector(p2), (j + .08) / n) + off)
                    k.quad(tuple(A), tuple(B), tuple(C), tuple(D), "window", ((0, 0), (1, 0), (1, 1), (0, 1)), (2.2, 1.4), (k.r.random(), k.r.random(), 1, 1))
        k.quad(*c1, "hulldark")
    k.tube((21.8, 16.5, 4), (21.8, 27, 4), .5, "metal", 8, .15); k.box(18.8, 20, 3.8, 24.8, 20.4, 4.2, "metal"); k.cyl(21.8, 27, 4, 27.5, .25, .25, "neon", 8, col=RED)
    bowl(k, (21.8, 19.0, 11), (-.3, .7, -.6), 2.6, .8, seg=16, rows=3, ribs=False); k.tube((21.8, 15, 10), (21.8, 18.4, 11), .35, "metal", 7)
    text(k, "GRID", 17.4, 1.6, 8, 3.2, .16, away=1) if False else None
    # the name down both flanks
    for s in (-1, 1):
        kk = Kit(31); text(kk, "GRID DEFENDERS", 0, 0, 0, 3.4, .25, away=1)
        for pts, m, uv, u2, col, key, core in kk.q:
            k.q.append((tuple((s * (24.9 + p[2]), p[1] - 4.6, 14 - s * p[0]) for p in pts), m, uv, u2, col, None, False))
    # flank guns and engines
    for s in (-1, 1):
        for z in (-40, -14, 34):
            x = s * (22.5 if z > -30 else 21); k.lathe(x, z, [(2.6, -1), (2.4, .9), (1.6, 1.8), (0, 1.9)], "hulldark", 14)
            for q in (-.5, .5):
                k.tube((x + q, 1.3, z), (x + q + s * .6, 2.6, z - 5), .2, "metal", 8)
    for x in (-15, -5, 5, 15):
        k.tube((x, -4.4, 54), (x, -4.4, 64), 3.6, "hulldark", 20, 4.2); k.tube((x, -4.4, 57), (x, -4.4, 58.4), 4.2, "hull", 20, 4.3); k.tube((x, -4.4, 62.0), (x, -4.4, 62.2), 3.5, "neon", 20, col=(.35, .75, 1, 1), cap=True)
    prop(k, "Carrier", out=OUT2)


for f in (m_dome, m_hab, m_lab, m_dish, m_observatory, m_tower, m_green, m_reactor, props, carrier):
    f()
json.dump(INFO, open(os.path.join(OUT, "moon.json"), "w"))
print("DONE", {n: len(v["chunks"]) for n, v in INFO.items()})
