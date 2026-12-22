"""The Grid Defenders headquarters: a glass tower held between two tall blades, a launch terrace 84 m up with four long arms,
and the walled compound around it. Coordinates are the mission's own (x right, y above the street, -z = the way the squad
flies), so scripts/intro.gd just drops the pieces at the start of the level.
Run: blender -b --factory-startup --python hq.py -- <out folder>"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import *
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "."
W = (1, 1, 1, 1)
CYAN, GOLD, WHITE, BLUE = (.16, .72, 1, 1), (1, .50, .06, 1), (.92, .97, 1, 1), (.12, .40, 1, 1)
TZ = 56.0                                 # the tower's middle
DECK = 84.0                               # top of the launch terrace
PADS = [(-27, 2), (-9.5, -8), (9.5, -8), (27, 2)]

LET = {"G": [[(3.7, 5), (.9, 5), (0, 4.1), (0, .9), (.9, 0), (4, 0), (4, 2.5), (2.3, 2.5)]],
       "R": [[(0, 0), (0, 5), (3.1, 5), (4, 4.1), (4, 3.1), (3.2, 2.3), (0, 2.3)], [(2.1, 2.3), (4, 0)]],
       "I": [[(0, 0), (0, 5)]], "D": [[(0, 0), (0, 5), (2.9, 5), (4, 3.9), (4, 1.1), (2.9, 0), (-.4, 0)]],
       "E": [[(4, 5), (0, 5), (0, 0), (4, 0)], [(0, 2.5), (3.3, 2.5)]], "F": [[(4, 5), (0, 5), (0, -.45)], [(0, 2.5), (3.3, 2.5)]],
       "N": [[(0, -.45), (0, 5), (.5, 5), (3.5, 0), (4, 0), (4, 5.45)]],
       "S": [[(4, 5), (.8, 5), (0, 4.2), (0, 3.3), (.8, 2.5), (3.2, 2.5), (4, 1.7), (4, .8), (3.2, 0), (0, 0)]]}


def stroke(k, pts, half, P, depth, m, side, col):
    """A flat bent bar along pts, pushed out by depth."""
    n = len(pts); L, R = [], []
    for i in range(n):
        a = Vector(pts[max(0, i - 1)]); b = Vector(pts[i]); c = Vector(pts[min(n - 1, i + 1)])
        d0 = (b - a).normalized() if i else (c - b).normalized()
        d1 = (c - b).normalized() if i < n - 1 else d0
        t = (d0 + d1).normalized() if (d0 + d1).length > .01 else d0
        nn = Vector((-t.y, t.x)); s = half / max(.45, nn.dot(Vector((-d0.y, d0.x))))
        L.append(b + nn * s); R.append(b - nn * s)
    for i in range(n - 1):
        q = [R[i], R[i + 1], L[i + 1], L[i]]
        k.quad(*[P(p.x, p.y, depth) for p in q], m, col=col)
        k.quad(P(*R[i], 0), P(*R[i + 1], 0), P(*R[i + 1], depth), P(*R[i], depth), side)
        k.quad(P(*L[i + 1], 0), P(*L[i], 0), P(*L[i], depth), P(*L[i + 1], depth), side)
    for i in (0, n - 1):
        k.quad(P(*L[i], 0), P(*R[i], 0), P(*R[i], depth), P(*L[i], depth), side)


def text(k, word, cx, y, z, size, depth, away=-1, m="sign", col=WHITE, heavy=.47):
    """Standing letters. away = -1: read from in front of the tower (looking toward +z), +1: read from behind."""
    s = size / 5.0
    wid = [0 if c == "I" else (2.4 if c == " " else 4) for c in word]
    total = sum(wid) + 1.75 * (len(word) - 1)
    at = -total / 2
    for c, w in zip(word, wid):
        for line in LET.get(c, []):
            stroke(k, line, heavy, lambda a, b, n, at=at: (cx + away * (a + at) * s, y + b * s, z + away * n), depth, m, "hulldark", col)
        at += w + 1.75
    return total * s


def emblem(k, cx, cy, z, r, away=-1, depth=.7):
    """The squadron's badge: a hexagon, a grid, a blue core and the gold arrow."""
    P = lambda a, b, n: (cx + away * a, cy + b, z + away * n)
    hexa = [(math.sin(math.pi / 3 * i) * r, math.cos(math.pi / 3 * i) * r) for i in range(7)]
    for i in range(6):
        k.quad(P(0, 0, .1), P(*hexa[i], .1), P(*hexa[i + 1], .1), P(0, 0, .1), "hulldark", col=(.35, .45, .8, 1))
        k.quad(P(*hexa[i], .1), P(*hexa[i], -1.2), P(*hexa[i + 1], -1.2), P(*hexa[i + 1], .1), "hull")
    ring = lambda f: [(a * f, b * f) for a, b in hexa] + [(hexa[1][0] * f, hexa[1][1] * f)]
    stroke(k, ring(.94), r * .045, P, depth, "sign", "hulldark", CYAN)
    stroke(k, ring(.72), r * .014, P, .25, "sign", "hulldark", (.35, .6, .7, 1))
    for t in (-.26, 0, .26):
        e = .60 - abs(t) * .3
        stroke(k, [(t * r, -e * r), (t * r, e * r)], r * .010, P, .2, "sign", "hulldark", (.3, .5, .6, 1))
        stroke(k, [(-e * r, t * r), (e * r, t * r)], r * .010, P, .2, "sign", "hulldark", (.3, .5, .6, 1))
    core = [(math.cos(a * math.pi / 8) * r * .2, math.sin(a * math.pi / 8) * r * .2) for a in range(17)]
    for i in range(16):
        k.quad(P(0, 0, depth), P(*core[i], depth), P(*core[i + 1], depth), P(0, 0, depth), "sign", col=BLUE)
    stroke(k, [(0, -.13 * r), (.46 * r, -.33 * r), (0, .52 * r), (-.46 * r, -.33 * r), (0, -.13 * r)], r * .05, P, depth * 1.5, "sign", "gold", GOLD)


def sec(y):
    """Half width and half depth of the glass tower at a height."""
    t = max(0, min(1, y / 150))
    return 25 - 12.5 * t ** .8, 20 - 9.5 * t ** .8


def ring(y, n=36, grow=0.0, p=3.2):
    a, b = sec(y)
    out = []
    for i in range(n):
        t = 2 * math.pi * i / n
        c, s = math.cos(t), math.sin(t)
        q = (abs(c) ** p + abs(s) ** p) ** (-1 / p)
        out.append(((a + grow) * c * q, y, TZ + (b + grow) * s * q))
    return out


def tower():
    k = Kit(5); r = k.r; n = 36
    y = 11.0
    f = 0
    while y < 150:
        h = 4.0
        lo, mid, hi = ring(y), ring(y + 1.0), ring(y + h)
        tech = f % 9 == 8                         # every ninth floor is a dark service floor with a light line
        for i in range(n):
            j = (i + 1) % n
            w = math.dist(lo[i], lo[j])
            k.quad(lo[j], lo[i], mid[i], mid[j], "hulldark" if tech else "hull", ((w * (i + 1), y), (w * i, y), (w * i, y + 1), (w * (i + 1), y + 1)))
            if tech:
                k.quad(mid[j], mid[i], hi[i], hi[j], "hulldark")
                if i % 2:
                    a, b = ring(y + 1.8, grow=.12), ring(y + 2.2, grow=.12)
                    k.quad(a[j], a[i], b[i], b[j], "neon", col=CYAN)
            else:
                lit = 1.0 if r.random() < .75 else 0
                k.quad(mid[j], mid[i], hi[i], hi[j], "window", ((0, 0), (1, 0), (1, 1), (0, 1)), (w, 3.0), (r.random(), r.random(), lit * r.uniform(.6, 1), 1))
        a, b = ring(y + .85, grow=.35), ring(y + 1.1, grow=.35)
        for i in range(n):
            j = (i + 1) % n
            k.quad(a[j], a[i], b[i], b[j], "metal")
            k.quad(b[j], b[i], mid[i], mid[j], "metal")
            if i % 3 == 0:                        # slim ribs
                p, q, u = lo[i], hi[i], Vector((lo[i][0], 0, lo[i][2] - TZ)).normalized() * .55
                s = Vector((-u.z, 0, u.x)) * .28
                A = [(p[0] + s.x, y, p[2] + s.z), (p[0] - s.x, y, p[2] - s.z)]
                B = [(q[0] + s.x, y + h, q[2] + s.z), (q[0] - s.x, y + h, q[2] - s.z)]
                out = lambda v: (v[0] + u.x, v[1], v[2] + u.z)
                k.quad(out(A[1]), out(A[0]), out(B[0]), out(B[1]), "hull")
                k.quad(A[0], out(A[0]), out(B[0]), B[0], "hull"); k.quad(out(A[1]), A[1], B[1], out(B[1]), "hull")
        y += h; f += 1
    k.poly(ring(y), "roof")
    # crown: a glowing beacon ring and a mast
    k.lathe(0, TZ, [(9, y), (9, y + 5), (10.5, y + 6.5), (10.5, y + 8), (6, y + 9.5), (3, y + 16), (0, y + 16)], "hull", 28)
    k.lathe(0, TZ, [(10.6, y + 6.7), (10.6, y + 7.7)], "neon", 28, col=CYAN)
    k.lathe(0, TZ, [(9.1, y + 1.5), (9.1, y + 2.2)], "neon", 28, col=GOLD)
    k.tube((0, y + 16, TZ), (0, y + 44, TZ), .7, "metal", 8, .12)
    for i, q in enumerate((22, 28, 34)):
        k.lathe(0, TZ, [(1.9 - i * .4, y + q), (1.9 - i * .4, y + q + .4), (.3, y + q + .5)], "metal", 14)
    k.cyl(0, y + 44, TZ, y + 44.8, .4, .4, "neon", 10, col=(1, .1, .06, 1))
    # the two blades the tower is held between
    for s in (-1, 1):
        st = []
        for i in range(27):
            t = i / 26; Y = -1 + 181 * t
            a, b = sec(min(Y, 150))
            X = a + 3.4 + 9 * (1 - t) ** 3 - 5.5 * max(0, t - .8) ** 1.2 * 5
            z0 = TZ - (b + 5) * (1 - .75 * max(0, t - .72) / .28) - 9 * (1 - t) ** 2.4
            z1 = TZ + (b + 2) * (1 - .55 * max(0, t - .72) / .28)
            th = 2.6 - 1.7 * t
            st.append((Y, X, z0, z1, th))
        for i in range(26):
            A, B = st[i], st[i + 1]
            def cs(q):
                Y, X, z0, z1, th = q
                return [(s * (X - th * .25), Y, z0), (s * (X + th * .6), Y, z0 + 2.6), (s * (X + th), Y, z0 + 7), (s * (X + th), Y, z1 - 4), (s * (X + th * .2), Y, z1), (s * (X - th), Y, z1 - 4), (s * (X - th), Y, z0 + 6)]
            a, b = cs(A), cs(B)
            for q in range(7):
                q2 = (q + 1) % 7
                L = math.dist(a[q], a[q2])
                k.quad(a[q2], a[q], b[q], b[q2], "hull" if i % 4 else "hulldark", ((L, A[0]), (0, A[0]), (0, B[0]), (L, B[0])))
            if i > 1:                                # light seams: front edge and a gold line on the flank
                fr = lambda q, dz, dx: (s * (q[1] - q[4] * .25 + dx), q[0], q[2] - .25 + dz)
                k.quad(fr(A, 0, -.35), fr(A, 0, .4), fr(B, 0, .4), fr(B, 0, -.35), "neon", col=CYAN)
                fl = lambda q, z: (s * (q[1] + q[4] + .08), q[0], q[2] + 7.8 + z)
                if i % 4:
                    k.quad(fl(A, 0), fl(A, .5), fl(B, .5), fl(B, 0), "neon", col=GOLD)
            if i in (6, 10, 14, 18, 21):              # struts to the glass
                for zz in (-8, 6):
                    k.tube((s * (A[1] - A[4]), A[0], TZ + zz), (s * (sec(min(A[0], 150))[0] - 1.5), A[0] - 2, TZ + zz * .8), .5, "metal", 7)
    # the name, on a dark plate standing off the front of the tower
    zf = TZ - sec(100)[1] - 8.5
    def plate(x, y0, y1, z, d):
        c = 2.4
        pts = [(-x + c, y0), (x - c, y0), (x, y0 + c), (x, y1 - c), (x - c, y1), (-x + c, y1), (-x, y1 - c), (-x, y0 + c)]
        k.quad(*[(p[0], p[1], z) for p in (pts[1], pts[0], pts[7], pts[2])], "signplate"); k.quad(*[(p[0], p[1], z) for p in (pts[2], pts[7], pts[6], pts[3])], "signplate")
        k.quad(*[(p[0], p[1], z) for p in (pts[3], pts[6], pts[5], pts[4])], "signplate")
        for i in range(8):
            p, q = pts[i], pts[(i + 1) % 8]
            k.quad((p[0], p[1], z), (q[0], q[1], z), (q[0], q[1], z + d), (p[0], p[1], z + d), "hull")
            k.tube((p[0], p[1], z), (q[0], q[1], z), .16, "neon", 5, col=CYAN)
    plate(25.5, 101, 124, zf, 2.6)
    text(k, "GRID", 0, 111.4, zf - .1, 10.0, .9, m="sign")
    text(k, "DEFENDERS", 0, 103.8, zf - .1, 4.6, .9, m="sign", col=(.10, .62, 1, 1))
    for x in (-14, 14):
        for yy in (105, 120):
            k.tube((x, yy, zf + 2.4), (x * .7, yy, TZ - 8), .6, "metal", 8)
    emblem(k, 0, 137.5, TZ - sec(137)[1] - 1.8, 8.6)
    k.tube((0, 137.5, TZ - sec(137)[1] - .8), (0, 137.5, TZ), 2.2, "metal", 10)
    # the podium: a tall glass lobby under a sweeping canopy
    for (y0, y1, g, m) in ((0, 1.2, 7, "stone"), (1.2, 9.2, 4.5, "window"), (9.2, 11.6, 8.5, "hull")):
        a, b = ring(y0, grow=g), ring(y1, grow=g + (1.5 if m == "hull" else 0))
        for i in range(n):
            j = (i + 1) % n; w = math.dist(a[i], a[j])
            if m == "window":
                k.quad(a[j], a[i], b[i], b[j], m, ((0, 0), (1, 0), (1, 1), (0, 1)), (w, 8.0), (r.random(), r.random(), r.uniform(.8, 1), 1))
                if i % 2 == 0:
                    k.tube(a[i], b[i], .35, "hull", 6)
            else:
                k.quad(a[j], a[i], b[i], b[j], m)
    k.poly(ring(11.6, grow=10), "hulldark"); k.poly(ring(9.2, grow=8.5), "hulldark", up=False); k.poly(ring(1.2, grow=7), "stone")
    a, b = ring(10.0, grow=9.2), ring(10.5, grow=9.5)
    for i in range(n):
        j = (i + 1) % n
        k.quad(a[j], a[i], b[i], b[j], "neon", col=CYAN)
    # ---- the launch terrace
    cz, R = 42.0, 31.0
    k.lathe(0, cz, [(0, DECK), (R, DECK)], "hulldark", 40, a0=0, a1=math.pi)
    k.lathe(0, cz, [(R, DECK), (R + 1.3, DECK - .8), (R + 1.3, DECK - 2.2), (R - 1, DECK - 3.4), (R - 9, DECK - 7), (14, DECK - 13), (2, DECK - 22)], "hull", 40, a0=0, a1=math.pi)
    k.lathe(0, cz, [(R + 1.36, DECK - 1.2), (R + 1.36, DECK - 1.8)], "neon", 40, a0=0, a1=math.pi, col=CYAN)
    k.lathe(0, cz, [(R - 9.2, DECK - 6.8), (R - 9.6, DECK - 7.4)], "neon", 40, a0=0, a1=math.pi, col=GOLD)
    k.lathe(0, cz, [(R - 2.2, DECK + .04), (R - 1.5, DECK + .04)], "warn", 40, a0=0, a1=math.pi)
    k.lathe(0, cz, [(17, DECK + .04), (17.4, DECK + .04)], "neon", 40, a0=0, a1=math.pi, col=(.15, .42, .5, 1))
    for i in range(40):                                # glass rail, open where the arms leave
        t0, t1 = math.pi * i / 40, math.pi * (i + 1) / 40
        x = math.cos((t0 + t1) / 2) * R
        if any(abs(x - px * .82) < 3.6 for px, _ in PADS):
            continue
        A, B = [(math.cos(t) * (R - .3), cz - math.sin(t) * (R - .3)) for t in (t0, t1)]
        k.quad((A[0], DECK, A[1]), (B[0], DECK, B[1]), (B[0], DECK + 1.3, B[1]), (A[0], DECK + 1.3, A[1]), "railglass")
        k.tube((A[0], DECK + 1.3, A[1]), (B[0], DECK + 1.3, B[1]), .07, "metal", 5)
    # hangar doors behind the terrace
    zd = TZ - sec(DECK)[1] - .5
    k.box(-13.5, DECK, zd - .6, 13.5, DECK + 11, zd + 6, "hull")
    for i in range(3):
        x = -8.6 + 8.6 * i
        k.box(x - 3.7, DECK + .1, zd - .7, x + 3.7, DECK + 7.6, zd - .5, "hulldark")
        for q in range(4):
            k.box(x - 3.2, DECK + .8 + q * 1.7, zd - .8, x + 3.2, DECK + 1.9 + q * 1.7, zd - .68, "neon", col=(1, .72, .4, 1))
        k.box(x - 3.9, DECK + 7.7, zd - 1.0, x + 3.9, DECK + 8.0, zd - .6, "neon", col=CYAN)
    k.box(-13.9, DECK + 9.0, zd - 2.4, 13.9, DECK + 9.8, zd, "hull")
    # four arms reaching out over the avenue, each with a launch pad and the socket its pillar slides into
    for px, pz in PADS:
        x0 = px * .74
        z0 = cz - math.sqrt(max(1, (R - 3) ** 2 - x0 ** 2))
        A, B = Vector((x0, DECK, z0)), Vector((px, DECK, pz))
        d = (B - A).normalized(); sd = Vector((-d.z, 0, d.x))
        L = (B - A).length
        seg = 7
        def rib(t, wide, deep):
            c = A + (B - A) * t
            return [tuple(c + sd * wide), tuple(c + sd * (wide + .5) + Vector((0, -.7, 0))), tuple(c + sd * wide * .45 + Vector((0, -deep, 0))),
                    tuple(c - sd * wide * .45 + Vector((0, -deep, 0))), tuple(c - sd * (wide + .5) + Vector((0, -.7, 0))), tuple(c - sd * wide)]
        prev = None
        for i in range(seg + 1):
            t = i / seg
            cur = rib(t, 2.5 - .7 * t, 3.6 - 1.7 * t)
            if prev:
                for q in range(6):
                    q2 = (q + 1) % 6
                    m = "hulldark" if q == 5 else "hull"
                    k.quad(prev[q], prev[q2], cur[q2], cur[q], m)
                for sgn, q in ((1, 0), (-1, 5)):
                    lift = Vector((0, .06, 0))
                    a, b = Vector(prev[q]) + lift, Vector(cur[q]) + lift
                    k.quad(tuple(a - sd * sgn * .5), tuple(a - sd * sgn * .25), tuple(b - sd * sgn * .25), tuple(b - sd * sgn * .5), "neon", col=CYAN)
            prev = cur
        for q in range(int(L / 2.6)):                     # arrows down the middle of the arm
            c = A + d * (3 + q * 2.6) + Vector((0, .06, 0))
            if (c - A).length < L - 5:
                k.quad(tuple(c + sd * .8), tuple(c + d * .9), tuple(c + d * 1.5), tuple(c + sd * .8 + d * .6), "warn")
                k.quad(tuple(c - sd * .8), tuple(c - sd * .8 + d * .6), tuple(c + d * 1.5), tuple(c + d * .9), "warn")
        # braces from under the arm back to the tower
        for sgn in (-1, 1):
            k.tube(tuple(A + d * L * .55 + sd * sgn * .9 + Vector((0, -2.2, 0))), (x0 * .55 + sgn, DECK - 24, TZ - sec(60)[1] + 1.0), .62, "hull", 9, .9)
        # the pad: a ring you can see through, so the pillar and its glow show
        k.lathe(px, pz, [(1.75, DECK + .02), (4.6, DECK + .02), (5.2, DECK - .5), (5.2, DECK - 1.4), (4.2, DECK - 2.1), (1.9, DECK - 2.6)], "hull", 32)
        k.lathe(px, pz, [(3.5, DECK + .06), (3.9, DECK + .06)], "neon", 32, col=CYAN)
        k.lathe(px, pz, [(5.25, DECK - .7), (5.25, DECK - 1.1)], "neon", 32, col=GOLD)
        k.lathe(px, pz, [(1.7, DECK + .02), (1.7, DECK - 9.0), (1.95, DECK - 9.4), (0, DECK - 10.2)], "hulldark", 24)
        for q in (-3.4, -5.4, -7.4):
            k.lathe(px, pz, [(1.7, DECK + q), (2.05, DECK + q - .1), (2.05, DECK + q - .5), (1.7, DECK + q - .6)], "metal", 24)
        for q in range(8):
            a = math.pi / 4 * q + .4
            k.box(px + math.cos(a) * 4.3 - .16, DECK, pz + math.sin(a) * 4.3 - .16, px + math.cos(a) * 4.3 + .16, DECK + .22, pz + math.sin(a) * 4.3 + .16, "warn")
    k.export(os.path.join(OUT, "HQ_Tower.glb"), chunks=False)


def cradle():
    """The pillar a ship rests on. The top of the head is at y = 0; it slides down into the arm to let the ship go."""
    k = Kit(6)
    k.lathe(0, 0, [(1.05, -8.2), (1.05, -.95)], "metal", 24)
    for y in (-2.2, -3.6, -5.0, -6.4):
        k.lathe(0, 0, [(1.12, y), (1.12, y + .16)], "neon", 24, col=CYAN)
    k.lathe(0, 0, [(1.05, -1.0), (1.6, -.7), (1.6, -.45), (1.15, -.3), (0, -.3)], "hull", 24)
    k.lathe(0, 0, [(1.62, -.66), (1.62, -.5)], "neon", 24, col=GOLD)
    for z in (-.85, .85):
        k.box(-.95, -.3, z - .22, .95, -.06, z + .22, "hulldark")
        k.box(-.8, -.06, z - .16, .8, 0, z + .16, "deckdark")
    k.export(os.path.join(OUT, "HQ_Cradle.glb"), chunks=False, smooth=True)
    # a clamp arm: foot at the origin, curving up and in (toward -x) to a soft pad; it swings out around its foot
    k = Kit(7)
    pts = [Vector((0, 0, 0)), Vector((.5, 1.3, 0)), Vector((.55, 2.8, 0)), Vector((.1, 4.1, 0)), Vector((-.55, 4.75, 0))]
    for i in range(4):
        w0, w1 = .42 - i * .06, .36 - i * .06
        a, b = pts[i], pts[i + 1]
        d = (b - a).normalized(); s = Vector((-d.y, d.x, 0))
        for (u, v) in ((1, 1), (1, -1), (-1, -1), (-1, 1)):
            pass
        ca = [a + s * w0 + Vector((0, 0, .34)), a - s * w0 + Vector((0, 0, .34)), a - s * w0 - Vector((0, 0, .34)), a + s * w0 - Vector((0, 0, .34))]
        cb = [b + s * w1 + Vector((0, 0, .28)), b - s * w1 + Vector((0, 0, .28)), b - s * w1 - Vector((0, 0, .28)), b + s * w1 - Vector((0, 0, .28))]
        for q in range(4):
            q2 = (q + 1) % 4
            k.quad(tuple(ca[q]), tuple(ca[q2]), tuple(cb[q2]), tuple(cb[q]), "hull" if i % 2 == 0 else "hulldark")
        k.tube(tuple(a - Vector((0, 0, .42))), tuple(a + Vector((0, 0, .42))), .34 - i * .04, "metal", 12, cap=True)
    k.tube((.95, .2, 0), (.85, 2.6, 0), .13, "metal", 8)
    k.box(-.85, 4.5, -.4, -.6, 5.0, .4, "deckdark")
    k.box(-.62, 4.55, -.42, -.54, 4.95, .42, "neon", col=CYAN)
    k.export(os.path.join(OUT, "HQ_Clamp.glb"), chunks=False)


def compound():
    k = Kit(8)
    X, ZB, ZF = 90.0, 118.0, -104.0
    # the forecourt: big slabs with joints, a darker service lane, left open where the avenue runs in
    for x0 in range(-90, 90, 15):
        for z0 in range(-104, 118, 15):
            if abs(x0 + 7.5) < 24 and z0 < 15:
                continue
            c = .8 + .25 * k.r.random()
            z1, x1 = min(z0 + 15, ZB), min(x0 + 15, X)
            k.quad((x0 + .06, .22, z1 - .06), (x1 - .06, .22, z1 - .06), (x1 - .06, .22, z0 + .06), (x0 + .06, .22, z0 + .06), "concrete", ((x0, z1), (x1, z1), (x1, z0), (x0, z0)), col=(c, c, c, 1))
    k.box(-X, 0, ZF, X, .17, ZB, "deckdark", bottom=False)
    for s in (-1, 1):
        for i in range(13):                              # a row of lights leading in from the gate
            z = ZF + 8 + i * 8
            k.box(s * 23.2 - .5, .2, z - .12, s * 23.2 + .5, .32, z + .12, "neon", col=GOLD if i % 2 else CYAN)
    # perimeter wall: sloped base, posts with lamps, a light line on top
    def wall(x0, z0, x1, z1):
        d = Vector((x1 - x0, 0, z1 - z0)); L = d.length; d /= L; n = Vector((-d.z, 0, d.x))
        N = max(1, round(L / 12))
        prof = [(-1.7, 0), (-1.1, 1.6), (-.8, 6.2), (-1.0, 6.4), (-1.0, 7.0), (1.0, 7.0), (1.0, 6.4), (.8, 6.2), (1.1, 1.6), (1.7, 0)]
        for i in range(N):
            a = Vector((x0, 0, z0)) + d * L * i / N; b = a + d * L / N
            for q in range(len(prof) - 1):
                p0, p1 = prof[q], prof[q + 1]
                k.quad(tuple(a + n * p0[0] + Vector((0, p0[1], 0))), tuple(b + n * p0[0] + Vector((0, p0[1], 0))), tuple(b + n * p1[0] + Vector((0, p1[1], 0))),
                       tuple(a + n * p1[0] + Vector((0, p1[1], 0))), "concrete" if q in (0, 8) else ("hull" if q in (1, 7) else "hulldark"))
            for sg in (-1, 1):
                k.quad(tuple(a + d * .9 + n * sg * 1.05 + Vector((0, 6.6, 0))), tuple(b - d * .9 + n * sg * 1.05 + Vector((0, 6.6, 0))),
                       tuple(b - d * .9 + n * sg * 1.05 + Vector((0, 6.8, 0))), tuple(a + d * .9 + n * sg * 1.05 + Vector((0, 6.8, 0))), "neon", col=CYAN)
            c = a
            for dx in (0,):
                P = lambda u, v, y: tuple(c + d * u + n * v + Vector((0, y, 0)))
                for (u0, u1, v) in ((-.7, .7, 2.0),):
                    for sg in (-1, 1):
                        k.quad(P(u0, sg * v, 0), P(u1, sg * v, 0), P(u1, sg * 1.3, 7.9), P(u0, sg * 1.3, 7.9), "hulldark")
                        k.quad(P(u0 * sg, -v, 0), P(u0 * sg, v, 0), P(u0 * sg, 1.3, 7.9), P(u0 * sg, -1.3, 7.9), "hulldark")
                    k.quad(P(u0, -1.3, 7.9), P(u1, -1.3, 7.9), P(u1, 1.3, 7.9), P(u0, 1.3, 7.9), "hull")
                k.quad(P(-.25, 1.75, 3.6), P(.25, 1.75, 3.6), P(.25, 1.55, 6.0), P(-.25, 1.55, 6.0), "neon", col=(1, .8, .5, 1))
                k.quad(P(-.25, -1.75, 3.6), P(.25, -1.75, 3.6), P(.25, -1.55, 6.0), P(-.25, -1.55, 6.0), "neon", col=(1, .8, .5, 1))
    wall(-X, ZF, -24, ZF); wall(24, ZF, X, ZF); wall(X, ZF, X, ZB); wall(X, ZB, -X, ZB); wall(-X, ZB, -X, ZF)
    # the gate over the avenue
    for s in (-1, 1):
        for i, (w, y0, y1) in enumerate(((3.6, 0, 3), (3.0, 3, 13), (3.6, 13, 18.5))):
            k.box(s * 23 - w, y0, ZF - w * .8, s * 23 + w, y1, ZF + w * .8, "hulldark" if i == 1 else "hull")
        k.box(s * 19.95 - .08, 3.6, ZF - 1, s * 19.95 + .08, 12.4, ZF + 1, "neon", col=CYAN)
        for z in (-2.5, 2.5):
            k.box(s * 23 - 1.6, 4.5, ZF + z - .06, s * 23 + 1.6, 11.5, ZF + z + .06, "window", col=(.3, .5, 1, 1))
        k.box(s * 27.4 - 1.2, 0, ZF + 6, s * 27.4 + 1.6, 3.2, ZF + 10, "hull"); k.box(s * 27.4 - 1.3, 1.4, ZF + 6.6, s * 27.4 + 1.7, 2.6, ZF + 9.4, "neon", col=(1, .85, .6, 1))
    k.box(-20, 13.6, ZF - 1.8, 20, 18, ZF + 1.8, "hull"); k.box(-20, 13.3, ZF - 1.4, 20, 13.6, ZF + 1.4, "neon", col=(1, .9, .75, 1))
    for away in (-1, 1):
        k.box(-19, 14, ZF + away * 1.85 - .1, 19, 17.7, ZF + away * 1.85 + .1, "hulldark")
        text(k, "GRID DEFENDERS", 0, 14.7, ZF + away * 1.95, 2.3, .25, away)
    # guard towers
    for gx, gz in ((-X, ZF), (X, ZF), (-X, ZB), (X, ZB), (-X, 8), (X, 8)):
        k.lathe(gx, gz, [(3.6, 0), (2.6, 2.5), (2.1, 14), (3.4, 16.5), (4.6, 17.2), (4.6, 18.0)], "hull", 8)
        for q in range(8):
            t0, t1 = math.pi / 4 * q, math.pi / 4 * (q + 1)
            f = lambda R, y, t: (gx + math.cos(t) * R, y, gz - math.sin(t) * R)
            k.quad(f(4.2, 18, t0), f(4.2, 18, t1), f(4.7, 21, t1), f(4.7, 21, t0), "window", ((0, 0), (1, 0), (1, 1), (0, 1)), (3.4, 3), (k.r.random(), k.r.random(), .9, 1))
            k.tube(f(4.25, 18, t0), f(4.75, 21, t0), .16, "hulldark", 5)
            k.quad(f(4.65, 17.3, t0), f(4.65, 17.3, t1), f(4.65, 17.7, t1), f(4.65, 17.7, t0), "neon", col=CYAN)
        k.lathe(gx, gz, [(5.5, 21), (5.6, 21.6), (2, 22.8), (0, 22.8)], "hulldark", 8)
        k.tube((gx, 22.8, gz), (gx, 28, gz), .12, "metal", 6, .05); k.cyl(gx, 28, gz, 28.4, .2, .2, "neon", 8, col=(1, .1, .05, 1))
    # hangars with their doors open toward the gate
    for s in (-1, 1):
        for hx in (62,):
            for hz in (84, 46):
                cx = s * hx; R = 13.5; n = 20; z0, z1 = hz - 15, hz + 15
                for i in range(n):
                    t0, t1 = math.pi * i / n, math.pi * (i + 1) / n
                    a, b = (math.cos(t0) * R, math.sin(t0) * R * .82), (math.cos(t1) * R, math.sin(t1) * R * .82)
                    k.quad((cx + a[0], a[1], z1), (cx + a[0], a[1], z0), (cx + b[0], b[1], z0), (cx + b[0], b[1], z1), "metal", ((i * 2, z1), (i * 2, z0), (i * 2 + 2, z0), (i * 2 + 2, z1)))
                    k.quad((cx + a[0] * .93, a[1] * .93, z1), (cx + a[0] * .93, a[1] * .93, z0), (cx + b[0] * .93, b[1] * .93, z0), (cx + b[0] * .93, b[1] * .93, z1), "hulldark")
                    k.quad((cx, 0, z1), (cx + a[0], a[1], z1), (cx + b[0], b[1], z1), (cx, 0, z1), "metal")
                    for e, m, c in ((1.04, "hull", W), (.955, "neon", CYAN)):
                        k.quad((cx + a[0] * e, a[1] * e, z0 - .1 - .1 * (m == "neon")), (cx + b[0] * e, b[1] * e, z0 - .1 - .1 * (m == "neon")), (cx + b[0] * (e - .06), b[1] * (e - .06), z0 - .1 - .1 * (m == "neon")), (cx + a[0] * (e - .06), a[1] * (e - .06), z0 - .1 - .1 * (m == "neon")), m, col=c)
                k.box(cx - 12.4, .24, z0, cx + 12.4, .3, z1, "deckdark")
                for q in range(4):
                    k.box(cx - 7, 9.4, z0 + 4 + q * 7, cx + 7, 9.6, z0 + 4.8 + q * 7, "neon", col=(1, .85, .62, 1))
                k.box(cx - 3.5, .3, hz + 5, cx + 3.5, 5, hz + 12, "hull"); k.box(cx - 8.8, .3, hz + 8, cx - 5, 3.2, hz + 13, "warn")
    # landing circles
    for s in (-1, 1):
        for pz in (-28, -66):
            px = s * 58
            k.lathe(px, pz, [(0, .36), (11, .36), (11.6, .2)], "hulldark", 40)
            k.lathe(px, pz, [(9.6, .4), (10.2, .4)], "neon", 40, col=CYAN)
            k.lathe(px, pz, [(6.8, .4), (7.1, .4)], "warn", 40)
            stroke(k, [(0, -3.5), (2.7, -4.6), (0, 4.8), (-2.7, -4.6), (0, -3.5)], .5, lambda a, b, n, px=px, pz=pz: (px + a, .42, pz - b), 0, "warn", "warn", W)
    # floodlight masts and fuel tanks
    for s in (-1, 1):
        for z in (-85, -48, -8, 30):
            x = s * 82
            k.tube((x, 0, z), (x, 19, z), .4, "metal", 8, .24)
            k.box(x - 2.2, 18.6, z - .4, x + 2.2, 19.0, z + .4, "hulldark")
            for q in range(4):
                k.box(x - 2.0 + q * 1.05, 17.9, z - .45, x - 1.2 + q * 1.05, 18.6, z + .2, "hulldark"); k.quad((x - 1.95 + q * 1.05 + .7, 17.95, z - .47), (x - 1.95 + q * 1.05, 17.95, z - .47), (x - 1.95 + q * 1.05, 18.55, z - .47), (x - 1.95 + q * 1.05 + .7, 18.55, z - .47), "neon", col=(1, .93, .8, 1))
        for q in range(3):
            x, z = s * 36, 88 + q * 9.5
            k.lathe(x, z, [(3.8, .2), (3.8, 7.5), (3.2, 8.6), (0, 9.2)], "hull", 20); k.lathe(x, z, [(3.85, 5.4), (3.85, 6.0)], "warn", 20)
            k.tube((x, 1, z), (x - s * 5, 1, z), .25, "metal", 7)
    k.export(os.path.join(OUT, "HQ_Compound.glb"), chunks=False)


if __name__ == "__main__":
    tower(); cradle(); compound()
    print("DONE")
