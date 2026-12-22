"""The breakable city kit for Mission 1. Run: blender -b --factory-startup --python buildings.py -- <out folder> [names]

Every building is made bay by bay from real wall relief (frames, sills, piers, balconies, fins), with window glass on its own
material so the game can draw lit rooms behind it (scripts/window.gdshader). Materials are only names here; the game
fills them in (scripts/city_kit.gd):
  brick concrete plaster stone metal dark   walls and trim, UV in meters
  window     glass: UV 0..1 over the pane, UV2 = pane size in meters, color = random (r, g: which room; b: lit or not)
  shop       street-level store fronts (atlas), billboard (atlas), neon (color comes from the vertex)
  core       the broken insides, roof  gravel roofs
"""
import sys, os, math, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import *

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = argv[0], argv[1:]
MANIFEST = {}


class Building(Kit):
    def __init__(self, seed, cell=(11, 12, 11), size=(30, 30)):
        super().__init__(seed)
        nx, nz = max(1, round(size[0] / cell[0])), max(1, round(size[1] / cell[2]))
        self.size, self.grid, self.cy = size, (nx, nz), cell[1]
        cx, cz = size[0] / nx, size[1] / nz
        self.cs = (cx, cz)

        def f(p):
            i = min(nx - 1, max(0, int((p[0] + size[0] / 2) / cx)))
            k = min(nz - 1, max(0, int((p[2] + size[1] / 2) / cz)))
            return (i, max(0, int((p[1] - 0.01) / self.cy)), k)
        self.cell = f
        self.lit = 0.55

    # a wall panel lives in (s along the wall, t up, n outward); origin at the bay's lower left seen from outside
    def panel(self, o, sdir, ndir, w, y, h, style):
        r = self.r

        def P(s, t, n):
            return (o[0] + sdir[0] * s + ndir[0] * n, y + t, o[1] + sdir[1] * s + ndir[1] * n)
        s0 = o[2]          # running distance along the facade, so textures line up from bay to bay
        mid = P(w / 2, h / 2, -0.4)

        def Q(a, b, c, d, m, col=(1, 1, 1, 1)):
            uv = tuple((s0 + q[0] + q[2] * 0.7, y + q[1] + q[2] * 0.3) for q in (a, b, c, d))
            self.quad(P(*a), P(*b), P(*c), P(*d), m, uv, col=col, at=mid)

        def slab(a0, b0, a1, b1, n0, n1, m, col=(1, 1, 1, 1), under=0.55):
            """A raised strip on the wall from (a0, b0) to (a1, b1), sides from n0 out to n1."""
            Q((a0, b0, n1), (a1, b0, n1), (a1, b1, n1), (a0, b1, n1), m, col)
            Q((a0, b1, n1), (a1, b1, n1), (a1, b1, n0), (a0, b1, n0), m, col)
            dk = (col[0] * under, col[1] * under, col[2] * under, 1)
            Q((a0, b0, n0), (a1, b0, n0), (a1, b0, n1), (a0, b0, n1), m, dk)
            Q((a0, b0, n0), (a0, b0, n1), (a0, b1, n1), (a0, b1, n0), m, dk)
            Q((a1, b0, n1), (a1, b0, n0), (a1, b1, n0), (a1, b1, n1), m, dk)

        def glass(a0, b0, a1, b1, n):
            lit = 1.0 if r.random() < self.lit else 0.0
            c = (r.random(), r.random(), lit * r.uniform(0.55, 1.0), 1)
            self.quad(P(a0, b0, n), P(a1, b0, n), P(a1, b1, n), P(a0, b1, n), "window", ((0, 0), (1, 0), (1, 1), (0, 1)),
                      (a1 - a0, b1 - b0), c, at=mid)

        def hole(a0, b0, a1, b1, n, wall, frame="dark", mull=1, col=(1, 1, 1, 1)):
            """The wall around a window opening, its reveals, a thin frame and the glass set back by n."""
            Q((0, 0, 0), (w, 0, 0), (w, b0, 0), (0, b0, 0), wall, col)
            Q((0, b1, 0), (w, b1, 0), (w, h, 0), (0, h, 0), wall, col)
            Q((0, b0, 0), (a0, b0, 0), (a0, b1, 0), (0, b1, 0), wall, col)
            Q((a1, b0, 0), (w, b0, 0), (w, b1, 0), (a1, b1, 0), wall, col)
            dk, lt = tuple(c * 0.5 for c in col[:3]) + (1,), tuple(c * 0.85 for c in col[:3]) + (1,)
            Q((a0, b0, 0), (a1, b0, 0), (a1, b0, -n), (a0, b0, -n), wall, lt)
            Q((a0, b1, -n), (a1, b1, -n), (a1, b1, 0), (a0, b1, 0), wall, dk)
            Q((a0, b0, 0), (a0, b0, -n), (a0, b1, -n), (a0, b1, 0), wall, dk)
            Q((a1, b0, -n), (a1, b0, 0), (a1, b1, 0), (a1, b1, -n), wall, dk)
            f = 0.09
            for k in range(mull + 1):
                x = a0 + (a1 - a0) * k / mull
                x = min(max(x, a0 + f / 2), a1 - f / 2)
                Q((x - f / 2, b0, -n + .05), (x + f / 2, b0, -n + .05), (x + f / 2, b1, -n + .05), (x - f / 2, b1, -n + .05), frame)
            for yy in (b0, b1 - f):
                Q((a0, yy, -n + .05), (a1, yy, -n + .05), (a1, yy + f, -n + .05), (a0, yy + f, -n + .05), frame)
            glass(a0, b0, a1, b1, -n)

        st, wall = style["kind"], style.get("wall", "plaster")
        col = style.get("col", (1, 1, 1, 1))
        if st == "curtain":
            sp = style.get("spandrel", 0.75)
            glass(0, sp, w, h, 0)
            Q((0, 0, 0.02), (w, 0, 0.02), (w, sp, 0.02), (0, sp, 0.02), style.get("sp_mat", "dark"), style.get("sp_col", (1, 1, 1, 1)))
            f = style.get("fin", 0.22)
            slab(0, 0, 0.14, h, 0, f, "metal", col)
            slab(w / 2 - 0.05, sp, w / 2 + 0.05, h, 0, 0.08, "metal", col)
            slab(0, sp - 0.1, w, sp + 0.05, 0, 0.12, "metal", col)
            if style.get("led") and r.random() < 0.04:
                slab(0, sp - 0.1, w, sp + 0.12, 0, 0.2, "neon", style["led"])
        elif st == "ribbon":
            sp = 1.35
            Q((0, 0, 0), (w, 0, 0), (w, sp, 0), (0, sp, 0), wall, col)
            slab(0, sp - .12, w, sp, 0, .22, wall, col)
            slab(0, h - .28, w, h, -0.3, 0.12, wall, col)
            glass(0, sp, w, h - .28, -0.3)
            Q((0, sp, 0), (w, sp, 0), (w, sp, -0.3), (0, sp, -0.3), wall, col)
            for x in (0.0, w / 2):
                slab(x, sp, x + .1, h - .28, -0.3, -0.16, "dark")
        elif st == "punched":
            k = style.get("n", 1)
            m = style.get("margin", 0.16)
            ww = w / k
            for j in range(k):
                # shift a sub-bay sideways by making its own panel
                oo = (o[0] + sdir[0] * ww * j, o[1] + sdir[1] * ww * j, s0 + ww * j)
                self._punch(oo, sdir, ndir, ww, y, h, style, wall, col, m, mid)
        elif st == "deco":
            hole(w * .2, 1.0, w * .8, h - .55, 0.4, wall, "metal", 2, col)
            slab(0, 0, w * .13, h, 0, .5, wall, col)
            slab(w * .87, 0, w, h, 0, .5, wall, col)
            slab(w * .2, .12, w * .8, .85, 0, .1, style.get("orn", "metal"), (0.85, 0.7, 0.45, 1))
            for j in range(3):
                x = w * (.29 + .21 * j)
                slab(x - .07, .12, x + .07, .85, .1, .22, style.get("orn", "metal"), (0.85, 0.7, 0.45, 1))
        elif st == "balcony":
            hole(w * .1, .12, w * .9, h - .45, 0.25, wall, "dark", 3, col)
            slab(0, -.08, w, .12, 0, 1.55, "concrete", (.95, .95, .95, 1))
            if style.get("rail", "glass") == "glass":
                a = P(0.05, .12, 1.5), P(w - .05, .12, 1.5), P(w - .05, 1.15, 1.5), P(0.05, 1.15, 1.5)
                self.quad(*a, "railglass", at=mid)
                slab(0.02, 1.12, w - .02, 1.2, 1.44, 1.54, "metal")
            else:
                for j in range(9):
                    x = .05 + (w - .1) * j / 8
                    slab(x - .02, .12, x + .02, 1.12, 1.46, 1.5, "dark")
                slab(0, 1.1, w, 1.17, 1.43, 1.53, "dark")
            slab(0, .12, .1, h - .08, 0, 1.5, wall, col)
            if r.random() < .4:
                x = r.uniform(.3, w - 1)
                slab(x, .12, x + .6, r.uniform(.6, 1.1), .5, 1.1, "leafbox", (r.uniform(.5, 1), 1, .5, 1))
        elif st == "shop":
            k = r.randrange(8)
            cu, cv = (k % 4) / 4, 1 - (k // 4 + 1) / 2
            e = .004
            self.quad(P(.25, .05, .02), P(w - .25, .05, .02), P(w - .25, h - .4, .02), P(.25, h - .4, .02), "shop",
                      ((cu + e, cv + e), (cu + .25 - e, cv + e), (cu + .25 - e, cv + .5 - e), (cu + e, cv + .5 - e)), at=mid)
            Q((0, 0, 0), (w, 0, 0), (w, h, 0), (0, h, 0), wall, col)
            slab(0, 0, .28, h, 0, .32, wall, col)
            slab(w - .28, 0, w, h, 0, .32, wall, col)
            slab(0, h - .42, w, h, 0, .45, wall, col)
            if r.random() < .55:
                c = r.choice([(.75, .12, .1, 1), (.1, .3, .22, 1), (.12, .2, .45, 1), (.8, .55, .1, 1), (.85, .82, .75, 1)])
                y0 = h * .60
                self.quad(P(.35, y0, 1.5), P(w - .35, y0, 1.5), P(w - .35, y0 + .75, .1), P(.35, y0 + .75, .1), "fabric", col=c, at=mid)
                self.quad(P(.35, y0 - .22, 1.5), P(w - .35, y0 - .22, 1.5), P(w - .35, y0, 1.5), P(.35, y0, 1.5), "fabric", col=c, at=mid)
        elif st == "lobby":
            glass(0.1, .1, w - .1, h - .5, -.5)
            slab(0, h - .5, w, h, -.5, .25, "metal", col)
            slab(0, h - .62, w, h - .5, 0, .3, "neon", style.get("led", (1, .85, .6, 1)))
            slab(0, 0, .3, h, -.5, .1, "stone", col)
            Q((0, 0, 0), (w, 0, 0), (w, .12, 0), (0, .12, 0), "stone", col)
        elif st == "deck":            # an open parking level
            slab(0, -.1, w, 1.05, -.25, 0, "concrete", col)
            slab(0, h - .35, w, h - .1, -.25, 0, "concrete", col)
            slab(0, 1.05, .45, h - .35, -.45, 0, "concrete", col)
            self.quad(P(0, .0, -3), P(w, .0, -3), P(w, h, -3), P(0, h, -3), "deckdark", at=mid)
            for j in range(2):
                self.quad(P(w * (.2 + .45 * j), h - .5, -1.6), P(w * (.35 + .45 * j), h - .5, -1.6), P(w * (.35 + .45 * j), h - .42, -1.6),
                          P(w * (.2 + .45 * j), h - .42, -1.6), "neon", col=(1, .95, .8, 1), at=mid)
        elif st == "blank":
            Q((0, 0, 0), (w, 0, 0), (w, h, 0), (0, h, 0), wall, col)
        elif st == "metalwall":
            Q((0, 0, 0), (w, 0, 0), (w, h, 0), (0, h, 0), "metal", col)
            for j in range(int(w / .8)):
                slab(j * .8, 0, j * .8 + .18, h, 0, .1, "metal", col)

    def _punch(self, o, sdir, ndir, w, y, h, style, wall, col, m, mid):
        r = self.r

        def P(s, t, n):
            return (o[0] + sdir[0] * s + ndir[0] * n, y + t, o[1] + sdir[1] * s + ndir[1] * n)
        s0 = o[2]

        def Q(a, b, c, d, mm, cc=col):
            uv = tuple((s0 + q[0] + q[2] * .7, y + q[1] + q[2] * .3) for q in (a, b, c, d))
            self.quad(P(*a), P(*b), P(*c), P(*d), mm, uv, col=cc, at=mid)
        a0, a1, b0, b1, n = w * m, w * (1 - m), style.get("sill", 1.0), h - style.get("head", .55), .32
        Q((0, 0, 0), (w, 0, 0), (w, b0, 0), (0, b0, 0), wall)
        Q((0, b1, 0), (w, b1, 0), (w, h, 0), (0, h, 0), wall)
        Q((0, b0, 0), (a0, b0, 0), (a0, b1, 0), (0, b1, 0), wall)
        Q((a1, b0, 0), (w, b0, 0), (w, b1, 0), (a1, b1, 0), wall)
        dk = tuple(c * .5 for c in col[:3]) + (1,)
        Q((a0, b1, -n), (a1, b1, -n), (a1, b1, 0), (a0, b1, 0), wall, dk)
        Q((a0, b0, 0), (a0, b0, -n), (a0, b1, -n), (a0, b1, 0), wall, dk)
        Q((a1, b0, -n), (a1, b0, 0), (a1, b1, 0), (a1, b1, -n), wall, dk)
        sm = style.get("trim", "stone")
        for (x0, y0, x1, y1, out) in ((a0 - .12, b0 - .2, a1 + .12, b0, .16), (a0 - .1, b1, a1 + .1, b1 + .28, .1)):
            Q((x0, y0, out), (x1, y0, out), (x1, y1, out), (x0, y1, out), sm, (1, 1, 1, 1))
            Q((x0, y1, out), (x1, y1, out), (x1, y1, -n if y0 < b0 else 0), (x0, y1, -n if y0 < b0 else 0), sm, (1, 1, 1, 1))
            Q((x0, y0, 0), (x1, y0, 0), (x1, y0, out), (x0, y0, out), sm, (.45, .45, .45, 1))
        f, fr = .1, style.get("frame", "frame")
        for x in (a0 + f / 2, (a0 + a1) / 2, a1 - f / 2):
            Q((x - f / 2, b0, -n + .05), (x + f / 2, b0, -n + .05), (x + f / 2, b1, -n + .05), (x - f / 2, b1, -n + .05), fr, (1, 1, 1, 1))
        for yy in (b0, (b0 + b1) / 2, b1 - f):
            Q((a0, yy, -n + .06), (a1, yy, -n + .06), (a1, yy + f, -n + .06), (a0, yy + f, -n + .06), fr, (1, 1, 1, 1))
        lit = 1.0 if r.random() < self.lit else 0.0
        self.quad(P(a0, b0, -n), P(a1, b0, -n), P(a1, b1, -n), P(a0, b1, -n), "window", ((0, 0), (1, 0), (1, 1), (0, 1)),
                  (a1 - a0, b1 - b0), (r.random(), r.random(), lit * r.uniform(.55, 1), 1), at=mid)
        if style.get("ac") and r.random() < .22:
            x = (a0 + a1) / 2
            for a, b, c, d, cc in (((x - .4, b0, .5), (x + .4, b0, .5), (x + .4, b0 + .5, .5), (x - .4, b0 + .5, .5), 1),
                                   ((x - .4, b0 + .5, .5), (x + .4, b0 + .5, .5), (x + .4, b0 + .5, -.2), (x - .4, b0 + .5, -.2), 1),
                                   ((x - .4, b0, -.2), (x - .4, b0, .5), (x - .4, b0 + .5, .5), (x - .4, b0 + .5, -.2), .6),
                                   ((x + .4, b0, .5), (x + .4, b0, -.2), (x + .4, b0 + .5, -.2), (x + .4, b0 + .5, .5), .6)):
                Q(a, b, c, d, "metal", (cc, cc, cc, 1))

    # ---------------------------------------------------------------- whole floors
    def tier(self, foot, y0, floors, fh, style, bay=3.6, ground=None, gh=4.6, band=None, cornice=None):
        """Wrap floors of wall panels round a footprint [(x, z)...] that runs counter-clockwise seen from above (+x right, +z near).
        ground = style of the street level. Returns the height reached."""
        y = y0
        n = len(foot)
        for f in range(floors):
            st, h = (ground, gh) if (ground and f == 0) else (style, fh)
            if callable(st):
                st = st(f)
            run = 0.0
            for i in range(n):
                a, b = foot[i], foot[(i + 1) % n]
                L = math.dist(a, b)
                sd = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
                nd = (-sd[1], sd[0])                       # outward for this winding
                bw = bay * (1.6 if st["kind"] in ("shop",) else 1.0)
                k = max(1, round(L / bw))
                w = L / k
                stt = st
                if st.get("faces") and i not in st["faces"]:
                    stt = st["other"]
                for j in range(k):
                    self.panel((a[0] + sd[0] * w * j, a[1] + sd[1] * w * j, run + w * j), sd, nd, w, y, h, stt)
                run += L
            self.floor(foot, y)
            y += h
        if cornice:
            self.ring(foot, y - .5, y + .35, cornice[0], cornice[1], cornice[2] if len(cornice) > 2 else (1, 1, 1, 1))
            self.ring(foot, y - .95, y - .5, cornice[0] * .5, cornice[1], (.8, .8, .8, 1))
        self.spans = getattr(self, "spans", [])
        return y

    def ring(self, foot, y0, y1, out, m, col=(1, 1, 1, 1)):
        """A band round the building that sticks out (cornices, belt courses, parapets), cut per chunk column."""
        n = len(foot)
        big = grow(foot, out)
        for i in range(n):
            a, b, A, B = foot[i], foot[(i + 1) % n], big[i], big[(i + 1) % n]
            k = max(1, round(math.dist(a, b) / 5.5))
            L = lambda p, q, t: (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)
            for j in range(k):
                p, q, P_, Q_ = L(a, b, j / k), L(a, b, (j + 1) / k), L(A, B, j / k), L(A, B, (j + 1) / k)
                self.quad((P_[0], y0, P_[1]), (Q_[0], y0, Q_[1]), (Q_[0], y1, Q_[1]), (P_[0], y1, P_[1]), m, col=col)
                self.quad((P_[0], y1, P_[1]), (Q_[0], y1, Q_[1]), (q[0], y1, q[1]), (p[0], y1, p[1]), m, col=col)
                self.quad((p[0], y0, p[1]), (q[0], y0, q[1]), (Q_[0], y0, Q_[1]), (P_[0], y0, P_[1]), m, col=tuple(c * .5 for c in col[:3]) + (1,))

    def floor(self, foot, y, m="core", top=None):
        """The concrete slab of one floor, cut into chunk cells with ragged edges. Only seen once the building is broken."""
        self.core = True
        warp, self.warp = self.warp, self.warp
        nx, nz = self.grid
        cx, cz = self.cs
        inn = grow(foot, -0.45)
        r = self.r
        for i in range(nx):
            for k in range(nz):
                x0, z0 = -self.size[0] / 2 + i * cx, -self.size[1] / 2 + k * cz
                # clip the footprint to this cell, then roughen the cut
                p = clip(inn, x0, z0, x0 + cx, z0 + cz)
                if len(p) < 3:
                    continue
                pts = []
                for a, b in zip(p, p[1:] + p[:1]):
                    pts.append(a)
                    L = math.dist(a, b)
                    cut = min(abs(a[0] - b[0]) < 1e-4 and min(abs(a[0] - x0), abs(a[0] - x0 - cx)) or 9,
                              abs(a[1] - b[1]) < 1e-4 and min(abs(a[1] - z0), abs(a[1] - z0 - cz)) or 9)
                    s = max(1, int(L / 1.6))
                    for q in range(1, s):
                        t = q / s
                        nxx, nzz = (b[1] - a[1]) / L, -(b[0] - a[0]) / L
                        e = r.uniform(-.1, 1.3)
                        pts.append((a[0] + (b[0] - a[0]) * t - nxx * e, a[1] + (b[1] - a[1]) * t - nzz * e))
                mid = (sum(q[0] for q in p) / len(p), y + .3, sum(q[1] for q in p) / len(p))
                up = [(q[0], y + .02, q[1]) for q in pts]
                dn = [(q[0], y - .36, q[1]) for q in pts]
                self.poly(up, "carpet" if y > 1 else m, True, at=mid, col=(r.uniform(.6, 1), r.uniform(.6, 1), r.uniform(.6, 1), 1))
                self.poly(dn, m, False, at=mid)
                for q in range(len(up)):
                    w = (q + 1) % len(up)
                    self.quad(dn[q], dn[w], up[w], up[q], m, at=mid)
                # a column and a stub of an inner wall
                c = (mid[0] + r.uniform(-2, 2), mid[2] + r.uniform(-2, 2))
                self.box(c[0] - .3, y, c[1] - .3, c[0] + .3, y + 3.6, c[1] + .3, m, at=mid, bottom=False)
                if y > 1:
                    v = r.uniform(.5, .9)
                    q = r.uniform(1.4, 3.4)
                    self.box(c[0] - .08, y, c[1], c[0] + .08, y + q, c[1] + cz * .36, "plaster", at=mid, bottom=False, col=(v, v * r.uniform(.8, 1), v * r.uniform(.7, 1), 1))
        self.core = False

    def roof(self, foot, y, m="roof", parapet=1.0, wall="concrete", col=(1, 1, 1, 1), junk=1.0):
        nx, nz = self.grid
        cx, cz = self.cs
        inn = grow(foot, -.35)
        for i in range(nx):
            for k in range(nz):
                x0, z0 = -self.size[0] / 2 + i * cx, -self.size[1] / 2 + k * cz
                p = clip(inn, x0, z0, x0 + cx, z0 + cz)
                if len(p) >= 3:
                    self.poly([(q[0], y, q[1]) for q in p], m, at=(sum(q[0] for q in p) / len(p), y - .3, sum(q[1] for q in p) / len(p)))
        if parapet:
            nn = len(foot)
            for i in range(nn):
                a, b, A, B = foot[i], foot[(i + 1) % nn], inn[i], inn[(i + 1) % nn]
                n = max(1, round(math.dist(a, b) / 5.5))
                for j in range(n):
                    L = lambda p, q, t: (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)
                    p, q, P_, Q_ = L(a, b, j / n), L(a, b, (j + 1) / n), L(A, B, j / n), L(A, B, (j + 1) / n)
                    at = ((p[0] + P_[0]) / 2, y - .3, (p[1] + P_[1]) / 2)
                    self.quad((p[0], y, p[1]), (q[0], y, q[1]), (q[0], y + parapet, q[1]), (p[0], y + parapet, p[1]), wall, col=col, at=at)
                    self.quad((p[0], y + parapet, p[1]), (q[0], y + parapet, q[1]), (Q_[0], y + parapet, Q_[1]), (P_[0], y + parapet, P_[1]), "metal", at=at)
                    self.quad((Q_[0], y, Q_[1]), (P_[0], y, P_[1]), (P_[0], y + parapet, P_[1]), (Q_[0], y + parapet, Q_[1]), wall, col=(.6, .6, .6, 1), at=at)
        r = self.r
        xs, zs = [p[0] for p in inn], [p[1] for p in inn]
        W, D = max(xs) - min(xs), max(zs) - min(zs)
        ox, oz = (max(xs) + min(xs)) / 2, (max(zs) + min(zs)) / 2
        for k in range(int(junk * W * D / 75)):
            x, z = ox + r.uniform(-.34, .34) * W, oz + r.uniform(-.34, .34) * D
            t, at = r.random(), (x, y - .3, z)
            if t < .45:            # air handler with a fan on top
                w, d, h = r.uniform(1.6, 3.4), r.uniform(1.4, 2.4), r.uniform(1.1, 1.9)
                self.box(x - w / 2, y + .25, z - d / 2, x + w / 2, y + h, z + d / 2, "metal", at=at)
                self.cyl(x - w * .2, y + h, z, y + h + .2, d * .32, d * .32, "dark", 12, at=at)
                self.box(x + w * .1, y + .4, z + d / 2, x + w * .45, y + h - .2, z + d / 2 + .06, "dark", at=at)
            elif t < .7:           # duct run
                L = r.uniform(3, 7)
                self.box(x - .35, y + .3, z - L / 2, x + .35, y + 1.0, z + L / 2, "metal", at=at)
                self.box(x - .35, y + .0, z + L / 2 - .7, x + .35, y + .3, z + L / 2, "metal", at=at)
            elif t < .85:          # vents
                for q in range(3):
                    self.cyl(x + q * .9, y, z, y + 1.1, .18, .18, "metal", 8, at=at)
                    self.cyl(x + q * .9, y + 1.1, z, y + 1.4, .34, .1, "metal", 8, at=at)
            else:                  # skylight
                self.box(x - 1.4, y, z - .9, x + 1.4, y + .4, z + .9, "metal", at=at)
                self.quad((x - 1.3, y + .42, z + .8), (x + 1.3, y + .42, z + .8), (x + 1.3, y + .42, z - .8), (x - 1.3, y + .42, z - .8), "neon", col=(1, .85, .6, 1), at=at)

    def stairhead(self, x, z, y, wall="concrete", col=(1, 1, 1, 1)):
        self.box(x - 2.2, y, z - 1.8, x + 2.2, y + 3, z + 1.8, wall, "roof", col=col, at=(x, y - .3, z))
        self.box(x - .6, y, z + 1.8, x + .6, y + 2.2, z + 1.88, "dark", at=(x, y - .3, z))
        self.box(x - .4, y + 2.35, z + 1.8, x + .4, y + 2.55, z + 1.95, "neon", col=(1, .8, .5, 1), at=(x, y - .3, z))

    def watertank(self, x, z, y):
        at = (x, y - .3, z)
        for a, b in ((-1.3, -1.3), (1.3, -1.3), (1.3, 1.3), (-1.3, 1.3)):
            self.tube((x + a, y, z + b), (x + a * .85, y + 3.2, z + b * .85), .12, "dark", 6, at=at)
        self.cyl(x, y + 3.2, z, y + 3.35, 2.1, 2.1, "dark", 18, at=at)
        self.cyl(x, y + 3.35, z, y + 6.6, 1.95, 1.9, "planks", 18, at=at)
        self.cyl(x, y + 6.6, z, y + 8.1, 2.15, .05, "dark", 18, False, at=at)
        for q in (4, 5, 6):
            self.cyl(x, y + q, z, y + q + .1, 2.0, 2.0, "dark", 18, at=at)

    def antenna(self, x, z, y, h):
        at = (x, y - .3, z)
        self.tube((x, y, z), (x, y + h * .55, z), .32, "metal", 8, .22, at=at)
        self.tube((x, y + h * .55, z), (x, y + h, z), .16, "metal", 6, .05, at=at)
        for k in range(3):
            self.cyl(x, y + h * (.3 + .2 * k), z, y + h * (.3 + .2 * k) + .5, .5, .5, "neon", 8, col=(1, .12, .08, 1), at=at)
        for a in range(3):
            t = a * 2.094
            self.tube((x + math.cos(t) * 2.4, y, z + math.sin(t) * 2.4), (x, y + h * .4, z), .06, "dark", 4, at=at)

    def billboard(self, x, y, z, w, h, k, ndir=(0, 1), legs=0.0):
        """A lit screen. k = which ad (0-5). ndir = the way it looks (x, z)."""
        sd = (ndir[1], -ndir[0])
        P = lambda s, t, n: (x + sd[0] * s + ndir[0] * n, y + t, z + sd[1] * s + ndir[1] * n)
        at = P(0, h / 2, -1)
        cu, cv, e = (k % 3) / 3, 1 - (k // 3 + 1) / 2, .003
        self.quad(P(-w / 2, 0, .16), P(w / 2, 0, .16), P(w / 2, h, .16), P(-w / 2, h, .16), "billboard",
                  ((cu + e, cv + e), (cu + 1 / 3 - e, cv + e), (cu + 1 / 3 - e, cv + .5 - e), (cu + e, cv + .5 - e)), at=at)
        for (a, b, c, d) in ((-w / 2 - .3, -.3, w / 2 + .3, 0), (-w / 2 - .3, h, w / 2 + .3, h + .3), (-w / 2 - .3, 0, -w / 2, h), (w / 2, 0, w / 2 + .3, h)):
            self.quad(P(a, b, .3), P(c, b, .3), P(c, d, .3), P(a, d, .3), "dark", at=at)
            self.quad(P(a, d, .3), P(c, d, .3), P(c, d, -.3), P(a, d, -.3), "dark", at=at)
        self.quad(P(w / 2 + .3, -.3, -.3), P(-w / 2 - .3, -.3, -.3), P(-w / 2 - .3, h + .3, -.3), P(w / 2 + .3, h + .3, -.3), "dark", at=at)
        self.quad(P(w / 2 + .3, -.3, .3), P(w / 2 + .3, -.3, -.3), P(w / 2 + .3, h + .3, -.3), P(w / 2 + .3, h + .3, .3), "dark", at=at)
        self.quad(P(-w / 2 - .3, -.3, -.3), P(-w / 2 - .3, -.3, .3), P(-w / 2 - .3, h + .3, .3), P(-w / 2 - .3, h + .3, -.3), "dark", at=at)
        if legs:
            for s in (-w * .35, 0, w * .35):
                self.tube(P(s, -legs, -1.6), P(s, h * .8, -.3), .14, "dark", 6, at=at)
                self.tube(P(s, -legs, -.2), P(s, 0, -.2), .16, "dark", 6, at=at)

    def sign(self, x, y0, z, h, col, ndir=(1, 0)):
        """A tall neon blade sign that sticks out from the wall."""
        at = (x - ndir[0] * 2, y0 + h / 2, z - ndir[1] * 2)
        a, b = (.22, 1.5) if ndir[0] == 0 else (1.5, .22)
        self.box(x - a, y0, z - b, x + a, y0 + h, z + b, "dark", at=at)
        n = int(h / 1.9)
        for i in range(n):
            t = y0 + .5 + i * 1.9
            e, f = (.27, 1.05) if ndir[0] == 0 else (1.05, .27)
            if self.r.random() < .85:
                self.box(x - e, t, z - f, x + e, t + 1.2, z + f, "neon", col=col, at=at)

    def done(self, name, **info):
        path = os.path.join(OUT, name + ".glb")
        self.export(path)
        tops = {}
        for pts, m, uv, u2, col, key, core in self.q:
            if key is None:
                continue
            lo, hi = tops.setdefault("%d_%d_%d" % key, ([1e9] * 3, [-1e9] * 3))
            for p in pts:
                for i in range(3):
                    lo[i], hi[i] = min(lo[i], p[i]), max(hi[i], p[i])
        MANIFEST[name] = dict(info, size=[self.size[0], max(v[1][1] for v in tops.values()), self.size[1]],
                              chunks={k: [round(x, 2) for x in v[0] + v[1]] for k, v in tops.items()})


def grow(foot, e):
    """Push a convex footprint out by e."""
    n, out = len(foot), []
    for i in range(n):
        p, a, b = foot[i], foot[i - 1], foot[(i + 1) % n]
        n1 = (-(p[1] - a[1]), p[0] - a[0]); L = math.hypot(*n1); n1 = (n1[0] / L, n1[1] / L)
        n2 = (-(b[1] - p[1]), b[0] - p[0]); L = math.hypot(*n2); n2 = (n2[0] / L, n2[1] / L)
        k = 1 + n1[0] * n2[0] + n1[1] * n2[1]
        out.append((p[0] + (n1[0] + n2[0]) / k * e, p[1] + (n1[1] + n2[1]) / k * e))
    return out


def clip(poly, x0, z0, x1, z1):
    def cut(p, f, g):
        out = []
        for i in range(len(p)):
            a, b = p[i], p[(i + 1) % len(p)]
            if f(a) >= 0:
                out.append(a)
            if (f(a) >= 0) != (f(b) >= 0):
                t = f(a) / (f(a) - f(b))
                out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
        return out
    for f in (lambda q: q[0] - x0, lambda q: x1 - q[0], lambda q: q[1] - z0, lambda q: z1 - q[1]):
        poly = cut(poly, f, None) if poly else poly
    return poly


def rect(w, d, ch=0.0, ox=0.0, oz=0.0):
    """Counter-clockwise seen from above with +z toward you: outward normal is (-dz, dx)."""
    x, z = w / 2, d / 2
    if ch <= 0:
        p = [(-x, z), (x, z), (x, -z), (-x, -z)]
    else:
        p = [(-x + ch, z), (x - ch, z), (x, z - ch), (x, -z + ch), (x - ch, -z), (-x + ch, -z), (-x, -z + ch), (-x, z - ch)]
    # the wall helper expects the outside on the left of the walking direction turned by (-sz, sx)
    return [(a + ox, b + oz) for a, b in p]


def ngon(r, n, a0=0.0):
    return [(math.cos(-(a0 + 2 * math.pi * i / n)) * r, math.sin(-(a0 + 2 * math.pi * i / n)) * r) for i in range(n)]


W1 = (1, 1, 1, 1)
CYAN, AMBER, PINK, VIOLET = (.25, .85, 1, 1), (1, .62, .2, 1), (1, .2, .55, 1), (.6, .35, 1, 1)
LOBBY = {"kind": "lobby", "led": (1, .8, .5, 1)}


def shopwall(wall, col=W1):
    return {"kind": "shop", "wall": wall, "col": col}


def tower_glass():
    b = Building(11, size=(32, 32))
    f = rect(32, 32, 5)
    st = {"kind": "curtain", "led": CYAN, "col": (.9, .95, 1, 1)}
    y = b.tier(f, 0, 27, 3.9, lambda k: st if k % 9 else {"kind": "ribbon", "wall": "metal", "col": (.5, .55, .6, 1)}, 3.2, LOBBY, 7)
    f2 = rect(24, 24, 4)
    b.roof(f, y, junk=.3)
    y2 = b.tier(f2, y, 6, 3.9, st, 3.2)
    b.roof(f2, y2, junk=.6)
    for i in range(8):                     # the lit crown
        a, c = f2[i], f2[(i + 1) % 8]
        n = max(1, round(math.dist(a, c) / 2))
        for j in range(n):
            t = j / n
            x, z = a[0] + (c[0] - a[0]) * t, a[1] + (c[1] - a[1]) * t
            b.box(x - .12, y2, z - .12, x + .12, y2 + 7, z + .12, "metal", at=(x, y2 - .5, z))
    b.ring(f2, y2 + 6.6, y2 + 7.1, .3, "metal")
    b.ring(f2, y2 + 3.2, y2 + 3.6, .2, "neon", CYAN)
    b.antenna(0, 0, y2, 24)
    b.done("Tower_Glass", kind="tower")


def tower_deco():
    b = Building(12, size=(34, 34))
    s = {"kind": "deco", "wall": "stone", "col": (1, .95, .86, 1)}
    y = b.tier(rect(34, 34), 0, 11, 4.0, s, 3.4, LOBBY, 7.5, cornice=(.9, "stone"))
    b.roof(rect(34, 34), y, junk=.3, wall="stone")
    y1 = y
    y = b.tier(rect(26, 26), y, 9, 4.0, s, 3.4, cornice=(.8, "stone"))
    b.roof(rect(26, 26), y, junk=.2, wall="stone")
    y = b.tier(rect(18, 18), y, 8, 4.0, s, 3.4, cornice=(.8, "stone"))
    b.roof(rect(18, 18), y, junk=0, wall="stone")
    w = 13
    for k in range(5):                     # stepped crown, each step lit from below
        b.box(-w / 2, y, -w / 2, w / 2, y + 2.6, w / 2, "stone", "roof", col=(1, .95, .86, 1), at=(0, y - 1, 0))
        b.ring(rect(w, w), y + .1, y + .4, .25, "neon", AMBER)
        y += 2.6; w -= 2.3
    b.tube((0, y, 0), (0, y + 20, 0), .7, "metal", 8, .06, at=(0, y - 8, 0))
    b.cyl(0, y + 7, 0, y + 7.8, .9, .9, "neon", 8, col=(1, .15, .1, 1), at=(0, y - 8, 0))
    b.done("Tower_Deco", kind="tower")


def tower_twist():
    b = Building(13, size=(34, 34), cell=(12, 12, 12))
    H = 32 * 3.9 + 7

    def warp(p):
        t = max(0.0, p[1] - 7) / H
        a = t * 1.35
        k = 1 - .18 * t
        c, s = math.cos(a) * k, math.sin(a) * k
        return (p[0] * c - p[2] * s, p[1], p[0] * s + p[2] * c)
    b.warp = warp
    f = rect(27, 27, 3.5)
    y = b.tier(f, 0, 33, 3.9, {"kind": "curtain", "col": (1, .82, .6, 1), "sp_col": (.8, .6, .45, 1), "led": AMBER, "fin": .4}, 3.3, LOBBY, 7)
    b.roof(f, y, parapet=2.5, wall="metal", junk=.5)
    b.ring(f, y + 2.5, y + 2.9, .25, "neon", AMBER)
    b.done("Tower_Twist", kind="tower")


def tower_hex():
    b = Building(14, size=(36, 34), cell=(12, 12, 12))
    f = ngon(18, 6, math.pi / 6)
    y = b.tier(f, 0, 9, 3.8, {"kind": "ribbon", "wall": "plaster", "col": (.97, .98, 1, 1)}, 3.6, LOBBY, 7)
    for seg in range(2):                   # sky gardens between the blocks
        b.roof(f, y, parapet=.9, wall="concrete", junk=0, m="grassroof")
        for i in range(6):
            p = grow(f, -1.6)[i]
            b.cyl(p[0], y, p[1], y + 6.5, .55, .55, "concrete", 10, False)
        for i in range(8):
            a = b.r.uniform(0, 6.28); q = b.r.uniform(9, 13)
            x, z = math.cos(a) * q, math.sin(a) * q
            b.tube((x, y, z), (x, y + 1.7, z), .1, "dark", 5)
            for k in range(7):
                u, v = b.r.uniform(-1, 1), b.r.uniform(0, 6.28)
                b.cyl(x + math.cos(v) * .7, y + 1.6 + u * .5, z + math.sin(v) * .7, y + 2.6 + u * .5, .8, .3, "leafbox", 6, col=(.7, 1, .5, 1))
        core = ngon(9, 6, math.pi / 6)
        b.tier(core, y, 1, 6.5, {"kind": "curtain"}, 3.0)
        y += 6.5
        y = b.tier(f, y, 9 - seg * 3, 3.8, {"kind": "ribbon", "wall": "plaster", "col": (.97, .98, 1, 1)}, 3.6)
    b.roof(f, y, junk=.5)
    b.ring(f, y + .9, y + 1.25, .3, "neon", (.4, .7, 1, 1))
    b.cyl(0, y, 0, y + .5, 7, 7, "concrete", 28)     # helipad
    b.cyl(0, y + .5, 0, y + .52, 5.4, 5.4, "neon", 28, col=(.9, .75, .2, 1))
    b.cyl(0, y + .52, 0, y + .54, 4.9, 4.9, "concrete", 28)
    b.done("Tower_Hex", kind="tower")


def tower_slab():
    b = Building(15, size=(44, 18), cell=(11, 12, 9))
    bal = {"kind": "balcony", "wall": "plaster", "col": (.93, .95, .97, 1), "faces": (0, 2), "other": {"kind": "punched", "wall": "plaster", "col": (.62, .68, .74, 1), "n": 1, "margin": .25}}
    y = b.tier(rect(44, 18), 0, 25, 3.2, bal, 4.4, shopwall("concrete"), 5)
    b.roof(rect(44, 18), y, junk=.6)
    b.stairhead(-12, 0, y)
    b.stairhead(12, 0, y)
    b.antenna(16, 0, y, 14)
    b.done("Tower_Slab", kind="tower")


def tower_black():
    b = Building(16, size=(28, 36), cell=(10, 13, 12))
    f = rect(28, 36, 2)
    y = b.tier(f, 0, 35, 3.9, {"kind": "curtain", "col": (.2, .22, .26, 1), "sp_col": (.25, .27, .32, 1), "spandrel": .5, "fin": .5}, 3.5, LOBBY, 8)
    b.roof(f, y, junk=.4)
    for (x, z) in ((-14, 0), (14, 0)):       # light ribbons running up the short sides
        for k in range(int(y / 6)):
            b.box(x - .55, 6 + k * 6, z - .35, x + .55, 12 + k * 6 - .05, z + .35, "neon", col=VIOLET)
    for k in range(6):                      # sloped fin crown
        z = -15 + k * 6
        b.box(-13, y, z - .3, 13, y + 3 + k * 2.4, z + .3, "metal", col=(.2, .22, .26, 1), at=(0, y - .5, z))
        b.box(-13, y + 3 + k * 2.4, z - .35, 13, y + 3.3 + k * 2.4, z + .35, "neon", col=VIOLET, at=(0, y - .5, z))
    b.billboard(0, y - 26, 18.3, 16, 20, 0)
    b.billboard(0, y - 26, -18.3, 16, 20, 5, (0, -1))
    b.done("Tower_Black", kind="tower")


def tower_brick():
    b = Building(17, size=(30, 26), cell=(10, 11, 9))
    s = {"kind": "punched", "wall": "brick", "ac": True}
    y = b.tier(rect(30, 26), 0, 14, 3.5, s, 3.3, shopwall("stone"), 5, cornice=(1.0, "stone"))
    b.roof(rect(30, 26), y, wall="brick", junk=.4)
    y = b.tier(rect(20, 18, 0, -3, 0), y, 6, 3.5, s, 3.3, cornice=(.8, "stone"))
    b.roof(rect(20, 18, 0, -3, 0), y, wall="brick", junk=.4)
    b.watertank(-6, 0, y)
    b.stairhead(2, 0, y, "brick")
    b.done("Tower_Brick", kind="tower")


def fire_escape(b, x, z, y0, floors, fh, nd=1):
    for k in range(floors):
        y = y0 + k * fh
        at = (x, y + 1, z - nd)
        b.box(x - 2.6, y, min(z, z + nd * 1.3), x + 2.6, y + .1, max(z, z + nd * 1.3), "dark", at=at)
        for q in (0.5, 1.05):
            b.tube((x - 2.6, y + q, z + nd * 1.3), (x + 2.6, y + q, z + nd * 1.3), .035, "dark", 4, at=at)
        for s in range(8):
            b.tube((x - 2.6 + s * .743, y, z + nd * 1.3), (x - 2.6 + s * .743, y + 1.05, z + nd * 1.3), .025, "dark", 4, at=at)
        if k < floors - 1:
            for e in (0.3, 1.0):
                b.tube((x - 2 + 4 * (k % 2), y, z + nd * e), (x + 2 - 4 * (k % 2), y + fh, z + nd * e), .05, "dark", 4, at=at)


def mid_brick():
    b = Building(21, size=(28, 24), cell=(9.5, 7.2, 12))
    y = b.tier(rect(28, 24), 0, 6, 3.6, {"kind": "punched", "wall": "brick", "ac": True, "col": (1, .92, .85, 1)}, 3.2, shopwall("stone", (.8, .75, .7, 1)), 4.8, cornice=(1.0, "stone"))
    b.roof(rect(28, 24), y, wall="brick", junk=.7)
    fire_escape(b, -5, 12.05, 4.8, 5, 3.6)
    fire_escape(b, 5, -12.05, 4.8, 5, 3.6, -1)
    b.watertank(7, -4, y)
    b.stairhead(-6, 2, y, "brick")
    b.billboard(-4, y + 2.2, 8, 11, 7.4, 1, legs=2.2)
    b.done("Mid_Brick", kind="mid")


def mid_office():
    b = Building(22, size=(34, 28), cell=(11.5, 7.6, 14))
    y = b.tier(rect(34, 28, 3), 0, 8, 3.8, {"kind": "ribbon", "wall": "concrete", "col": (.95, .93, .9, 1)}, 3.6, LOBBY, 6)
    b.roof(rect(34, 28, 3), y, junk=.8)
    b.box(-6, y, -5, 6, y + 4, 5, "metal", "roof", at=(0, y - .5, 0))
    b.ring(rect(12, 10), y + 3.2, y + 3.5, .15, "neon", (.3, .8, 1, 1))
    b.billboard(0, 12, 14.2, 13, 9, 4)
    b.billboard(0, 12, -14.2, 13, 9, 2, (0, -1))
    b.done("Mid_Office", kind="mid")


def mid_apt():
    b = Building(23, size=(30, 22), cell=(10, 6.6, 11))
    o = {"kind": "punched", "wall": "plaster", "col": (.95, .74, .55, 1), "ac": True, "trim": "plaster"}
    y = b.tier(rect(30, 22), 0, 10, 3.2, {"kind": "balcony", "wall": "plaster", "col": (1, .85, .68, 1), "rail": "bars", "faces": (0, 2), "other": o}, 4.3, shopwall("plaster", (.7, .62, .55, 1)), 4.6, cornice=(.6, "plaster"))
    b.roof(rect(30, 22), y, wall="plaster", junk=.7)
    b.stairhead(0, 0, y, "plaster", (1, .85, .68, 1))
    b.done("Mid_Apt", kind="mid")


def mid_hotel():
    b = Building(24, size=(26, 26), cell=(9, 8, 13))
    s = {"kind": "deco", "wall": "stone", "col": (.92, .87, .8, 1)}
    y = b.tier(rect(26, 26), 0, 12, 3.6, s, 3.3, LOBBY, 6.5, cornice=(1.1, "stone"))
    b.roof(rect(26, 26), y, wall="stone", junk=.5)
    b.ring(rect(26, 26), y + .5, y + .8, .5, "neon", PINK)
    b.sign(13.9, 12, 10.5, 24, PINK, (1, 0))
    b.sign(-13.9, 12, 10.5, 24, PINK, (-1, 0))
    b.sign(10.5, 12, 13.9, 24, PINK, (0, 1))
    b.done("Mid_Hotel", kind="mid")


def mid_park():
    b = Building(25, size=(36, 30), cell=(12, 6.4, 15))
    y = b.tier(rect(36, 30), 0, 6, 3.2, {"kind": "deck", "wall": "concrete"}, 5.2, shopwall("concrete"), 4.6)
    b.roof(rect(36, 30), y, wall="concrete", junk=0, m="concrete")
    for i in range(11):
        for s in (-1, 1):
            if b.r.random() < .6:
                x, z = -15 + i * 3, s * 10
                c = b.r.choice([(.8, .1, .1, 1), (.9, .9, .92, 1), (.1, .2, .5, 1), (.05, .05, .06, 1), (.5, .52, .55, 1)])
                b.box(x - .9, y + .3, z - 2.1, x + .9, y + 1.0, z + 2.1, "carpaint", col=c)
                b.box(x - .78, y + 1.0, z - 1.2, x + .78, y + 1.5, z + 1.1, "dark")
    b.sign(18.6, 6, 10, 12, (.2, .5, 1, 1), (1, 0))
    b.sign(-18.6, 6, 10, 12, (.2, .5, 1, 1), (-1, 0))
    b.done("Mid_Park", kind="mid")


def mid_store():
    b = Building(26, size=(40, 30), cell=(10, 7.5, 10))
    y = b.tier(rect(40, 30, 2), 0, 5, 4.6, lambda k: {"kind": "curtain", "led": PINK, "spandrel": 1.2, "sp_mat": "stone"} if k in (1, 4) else {"kind": "blank", "wall": "stone", "col": (.9, .9, .94, 1)}, 3.6, LOBBY, 6.5, cornice=(.8, "metal"))
    b.roof(rect(40, 30, 2), y, junk=.8)
    for k, x in enumerate((-12, 0, 12)):
        b.billboard(x, 11.8, 15.3, 10.8, 9, (3, 0, 1)[k])
        b.billboard(x, 11.8, -15.3, 10.8, 9, (2, 4, 5)[k], (0, -1))
    b.billboard(20.3, 11.8, 0, 17, 9.5, 3, (1, 0))
    b.billboard(-20.3, 11.8, 0, 17, 9.5, 5, (-1, 0))
    b.ring(rect(40, 30, 2), y + .8, y + 1.2, .4, "neon", PINK)
    b.done("Mid_Store", kind="mid")


def low_shops():
    b = Building(31, size=(34, 17), cell=(8.5, 5, 8.5))
    cols = [(1, .8, .7, 1), (.8, .9, 1, 1), (1, .95, .75, 1), (.75, .85, .75, 1)]
    walls = ["brick", "plaster", "plaster", "brick"]
    for i in range(4):
        f = rect(8.5, 17, 0, -12.75 + i * 8.5, 0)
        n = 2 + (i % 2)
        y = b.tier(f, 0, n, 3.6, {"kind": "punched", "wall": walls[i], "col": cols[i], "ac": True}, 2.9, shopwall(walls[i], cols[i]), 4.4, cornice=(.35, "stone"))
        b.roof(f, y, wall=walls[i], col=cols[i], junk=.8)
    b.billboard(-8, 4.4 + 3.6 + 1.6, 3, 8, 5.4, 2, legs=1.6)
    b.done("Low_Shops", kind="low")


def low_warehouse():
    b = Building(32, size=(38, 26), cell=(9.5, 10, 13))
    y = b.tier(rect(38, 26), 0, 1, 8, {"kind": "metalwall", "col": (.62, .72, .8, 1)}, 4.8)
    for k in range(4):                    # saw-tooth roof with lit glass
        x0 = -19 + k * 9.5
        for s in range(3):
            z0, z1 = -13 + s * 8.667, -13 + (s + 1) * 8.667
            at = (x0 + 4.7, 7.5, (z0 + z1) / 2)
            b.quad((x0, 8, z1), (x0 + 9.5, 11, z1), (x0 + 9.5, 11, z0), (x0, 8, z0), "metal", col=(.6, .63, .66, 1), at=at)
            b.quad((x0 + 9.5, 8, z1), (x0 + 9.5, 8, z0), (x0 + 9.5, 11, z0), (x0 + 9.5, 11, z1), "window", ((0, 0), (1, 0), (1, 1), (0, 1)), (8.6, 3), (.3, .4, .9, 1), at=at)
        for z in (13, -13):
            s = 1 if z > 0 else -1
            p = [(x0, 8, z), (x0 + 9.5, 8, z), (x0 + 9.5, 11, z)]
            p = p if s > 0 else [p[1], p[0], p[2]]
            b.quad(p[0], p[1], p[2], p[2], "metal", col=(.62, .72, .8, 1), at=(x0 + 4.7, 7.5, z * .8))
    for x in (-10, 4):
        b.box(x - 2.6, 0, 13, x + 2.6, 4.8, 13.15, "dark")
        b.box(x - 2.8, 4.9, 13, x + 2.8, 5.2, 13.7, "neon", col=(1, .75, .4, 1))
    b.done("Low_Warehouse", kind="low")


def house(name, seed, wall, col, roofc, w=13, d=10, two=True, garage=True):
    b = Building(seed, size=(w + (6 if garage else 0), d + 4), cell=(6.5, 3.6, 7))
    r = b.r
    ox = -3 if garage else 0
    b.lit = .75
    st = {"kind": "punched", "wall": wall, "col": col, "n": 1, "margin": .24, "trim": "frame", "sill": .9, "head": .6}
    f = rect(w, d, 0, ox, 0)
    y = b.tier(f, .5, 2 if two else 1, 3.0, st, 3.25)
    b.ring(rect(w, d, 0, ox, 0), 0, .5, .12, "stone")

    def gable(x0, x1, z0, z1, y0, rise, over=.6, along="x"):
        """A gable roof with overhang, gutters and end walls. The ridge runs along x or z."""
        t = .22
        if along == "x":
            zm = (z0 + z1) / 2
            n = 3
            for k in range(n):
                a, c = x0 - over + (x1 - x0 + 2 * over) * k / n, x0 - over + (x1 - x0 + 2 * over) * (k + 1) / n
                lo = y0 - over * rise / (zm - z0)
                at1, at2 = ((a + c) / 2, y0, zm + 1.5), ((a + c) / 2, y0, zm - 1.5)
                b.quad((a, lo + t, z1 + over), (c, lo + t, z1 + over), (c, y0 + rise + t, zm), (a, y0 + rise + t, zm), "rooftile", col=roofc, at=at1)
                b.quad((c, lo + t, z0 - over), (a, lo + t, z0 - over), (a, y0 + rise + t, zm), (c, y0 + rise + t, zm), "rooftile", col=roofc, at=at2)
                b.quad((c, lo, z1 + over), (a, lo, z1 + over), (a, y0 + rise, zm), (c, y0 + rise, zm), "frame", col=(.5, .5, .5, 1), at=at1)
                b.quad((a, lo, z0 - over), (c, lo, z0 - over), (c, y0 + rise, zm), (a, y0 + rise, zm), "frame", col=(.5, .5, .5, 1), at=at2)
                b.box(a, lo - .02, z1 + over, c, lo + t + .04, z1 + over + .16, "frame", at=at1)
                b.box(a, lo - .02, z0 - over - .16, c, lo + t + .04, z0 - over, "frame", at=at2)
            for x, s in ((x0, -1), (x1, 1)):
                p = [(x, y0, z0), (x, y0, z1), (x, y0 + rise, zm)] if s < 0 else [(x, y0, z1), (x, y0, z0), (x, y0 + rise, zm)]
                b.quad(p[0], p[1], p[2], p[2], wall, ((0, 0), (z1 - z0, 0), ((z1 - z0) / 2, rise), ((z1 - z0) / 2, rise)), col=col)
                e = x + s * over
                lo = y0 - over * rise / (zm - z0)
                for zz in (z0 - over, z1 + over):
                    q = [(e, lo, zz), (e, y0 + rise, zm), (e, y0 + rise + t, zm), (e, lo + t, zz)]
                    if (zz > zm) == (s > 0):
                        q = q
                    else:
                        q = q[::-1]
                    b.quad(*q, "frame", at=(x - s, y0, (zz + zm) / 2))
        else:
            xm = (x0 + x1) / 2
            lo = y0 - over * rise / (xm - x0)
            b.quad((x1 + over, lo + t, z1 + over), (x1 + over, lo + t, z0), (xm, y0 + rise + t, z0), (xm, y0 + rise + t, z1 + over), "rooftile", col=roofc)
            b.quad((x0 - over, lo + t, z0), (x0 - over, lo + t, z1 + over), (xm, y0 + rise + t, z1 + over), (xm, y0 + rise + t, z0), "rooftile", col=roofc)
            b.quad((x0, y0, z1), (x1, y0, z1), (xm, y0 + rise, z1), (xm, y0 + rise, z1), wall, ((0, 0), (x1 - x0, 0), ((x1 - x0) / 2, rise), ((x1 - x0) / 2, rise)), col=col)
            for a in (x0 - over, x1 + over):
                q = [(a, lo, z1 + over), (xm, y0 + rise, z1 + over), (xm, y0 + rise + t, z1 + over), (a, lo + t, z1 + over)]
                b.quad(*(q if a < xm else q[::-1]), "frame")
    gable(ox - w / 2, ox + w / 2, -d / 2, d / 2, y, d * .34)
    if two:                                  # a dormer gable over the front
        gable(ox - 2.6, ox + 2.6, 0, d / 2 + .05, y, 2.2, .35, "z")
        b.quad((ox - .8, y + .3, d / 2 + .1), (ox + .8, y + .3, d / 2 + .1), (ox + .8, y + 1.4, d / 2 + .1), (ox - .8, y + 1.4, d / 2 + .1), "window", ((0, 0), (1, 0), (1, 1), (0, 1)), (1.6, 1.1), (r.random(), r.random(), .9, 1))
    # porch: steps, posts, a shed roof, a door with a lamp
    z = d / 2
    b.box(ox - 3.4, 0, z, ox + 3.4, .5, z + 2.2, "planks")
    b.box(ox - 1.1, 0, z + 2.2, ox + 1.1, .25, z + 2.7, "stone")
    for x in (-3.2, -1.2, 1.2, 3.2):
        b.box(ox + x - .1, .5, z + 1.95, ox + x + .1, 2.95, z + 2.15, "frame")
    b.quad((ox - 3.7, 2.85, z + 2.5), (ox + 3.7, 2.85, z + 2.5), (ox + 3.7, 3.7, z), (ox - 3.7, 3.7, z), "rooftile", col=roofc, at=(ox, 3, z + .5))
    b.quad((ox + 3.7, 2.8, z + 2.5), (ox - 3.7, 2.8, z + 2.5), (ox - 3.7, 3.65, z), (ox + 3.7, 3.65, z), "frame", at=(ox, 3, z + .5))
    b.box(ox - .55, .5, z + .02, ox + .55, 2.7, z + .1, "planks", col=(.75, .25, .2, 1))
    b.box(ox + .8, 2.1, z + .02, ox + 1.05, 2.5, z + .25, "neon", col=(1, .75, .4, 1))
    # chimney
    x = ox - w * .3
    b.box(x - .55, y, -1.9, x + .55, y + d * .34 + 1.5, -.8, "brick", at=(x, y, -1.3))
    b.box(x - .7, y + d * .34 + 1.5, -2.05, x + .7, y + d * .34 + 1.75, -.65, "stone", at=(x, y, -1.3))
    if garage:
        gx = ox + w / 2
        fz = d / 2 - .6
        g = [(gx, fz), (gx + 6, fz), (gx + 6, -d / 2 + 1), (gx, -d / 2 + 1)]
        for i in range(3):
            a, c = g[i], g[i + 1]
            L = math.dist(a, c); sd = ((c[0] - a[0]) / L, (c[1] - a[1]) / L)
            b.panel((a[0], a[1], 0), sd, (-sd[1], sd[0]), L, 0, 3.1, {"kind": "blank", "wall": wall, "col": col})
        gable(gx, gx + 6, -d / 2 + 1, fz, 3.1, 2.0, .4)
        b.box(gx + .8, 0, fz + .0, gx + 5.2, 2.5, fz + .08, "frame")
        for k in range(1, 4):
            b.box(gx + .8, k * .62, fz + .08, gx + 5.2, k * .62 + .05, fz + .11, "dark")
        b.box(gx + 2.8, 2.65, fz, gx + 3.2, 2.85, fz + .2, "neon", col=(1, .8, .5, 1))
    b.floor(f, .5)
    b.done(name, kind="house")


def skybridge():
    """A glass footbridge across the boulevard, between two buildings. Built along x; 56 m long."""
    b = Building(41, size=(56, 6), cell=(7, 12, 6))
    n = 14
    for i in range(n):
        x0, x1 = -28 + i * 4, -28 + (i + 1) * 4
        for s in (1, -1):
            z = 2.6 * s
            A, B = ((x0, x1) if s > 0 else (x1, x0))
            b.quad((A, .5, z), (B, .5, z), (B, 3.7, z), (A, 3.7, z), "window", ((0, 0), (1, 0), (1, 1), (0, 1)), (4, 3.2), (b.r.random(), b.r.random(), .9, 1))
            b.box(x0, -.1, z - .15, x1, .5, z + .15, "metal", col=(.85, .88, .92, 1))
            b.box(x0, 3.7, z - .15, x1, 4.2, z + .15, "metal", col=(.85, .88, .92, 1))
            b.box(x0, .05, z + s * .15 - .04, x1, .22, z + s * .15 + .04, "neon", col=CYAN)
            b.tube((x0, .4, z + s * .2), (x1, 3.8, z + s * .2) if i % 2 else (x0 + 4, 3.8, z + s * .2), .13, "metal", 6)
            b.tube((x0, 3.8, z + s * .2), (x1, .4, z + s * .2), .13, "metal", 6)
            b.box(x0 - .12, 0, z - .22, x0 + .12, 4, z + .22, "metal", col=(.5, .55, .6, 1))
        b.quad((x0, 4.2, 2.75), (x1, 4.2, 2.75), (x1, 4.2, -2.75), (x0, 4.2, -2.75), "metal")
        b.quad((x0, -.1, -2.75), (x1, -.1, -2.75), (x1, -.1, 2.75), (x0, -.1, 2.75), "metal", col=(.5, .5, .5, 1))
        b.core = True
        b.box(x0 + .3, 0, -2.4, x1 - .3, .3, 2.4, "core")
        b.core = False
    b.billboard(0, 4.6, 2.2, 15, 5, 0)
    b.done("Sky_Bridge", kind="bridge")


ALL = {"Tower_Glass": tower_glass, "Tower_Deco": tower_deco, "Tower_Twist": tower_twist, "Tower_Hex": tower_hex, "Tower_Slab": tower_slab,
       "Tower_Black": tower_black, "Tower_Brick": tower_brick, "Mid_Brick": mid_brick, "Mid_Office": mid_office, "Mid_Apt": mid_apt,
       "Mid_Hotel": mid_hotel, "Mid_Park": mid_park, "Mid_Store": mid_store, "Low_Shops": low_shops, "Low_Warehouse": low_warehouse,
       "House_A": lambda: house("House_A", 51, "siding", (.95, .95, .9, 1), (.45, .3, .25, 1)),
       "House_B": lambda: house("House_B", 52, "brick", W1, (.35, .37, .42, 1), 14, 10.5),
       "House_C": lambda: house("House_C", 53, "siding", (.55, .7, .82, 1), (.32, .33, .36, 1), 12, 10, True, False),
       "House_D": lambda: house("House_D", 54, "plaster", (1, .88, .68, 1), (.75, .38, .25, 1), 15, 10, False),
       "House_E": lambda: house("House_E", 55, "siding", (.72, .8, .62, 1), (.4, .33, .3, 1), 13, 9.5),
       "Sky_Bridge": skybridge}
if __name__ == "__main__":
    for n in (ONLY or ALL):
        ALL[n]()
    p = os.path.join(OUT, "city.json" if not ONLY else "city_%s.json" % ONLY[0])
    json.dump(MANIFEST, open(p, "w"))
    print("DONE")
