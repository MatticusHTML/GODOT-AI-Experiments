"""The two high-poly models of the A/B test. Same mesh for A and B: only the paint differs.

  build_tyrant()   the Hive Tyrant, Mission 1 boss (Brood_HiveTyrant): 4 glowing sacs = Core_1..4
  build_bowl()     Wobble's new ship: a see-through fishbowl in a metal cage, 8 mechanical tentacles
                   (4 front guns = Muzzle_1..4, 4 back thrusters), Wobble swimming inside

Each returns (root, anim, bake_roles, extra) and leaves an idle loop keyed on the timeline.
"""
import math, random
from mathutils import Vector, Matrix, Euler, Quaternion
from ab_kit import *


def seg_frames(pts):
    """World matrices for a chain of segments from point i to i+1 (+Y along the segment, low twist)."""
    out = []
    up = Vector((0, 0, 1))
    prev_x = None
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b)
        y = (b - a).normalized()
        x = (prev_x - y * prev_x.dot(y)) if prev_x is not None else y.cross(up)
        if x.length < 1e-4:
            x = y.orthogonal()
        x.normalize()
        z = x.cross(y).normalized()
        prev_x = x
        M = Matrix((x, y, z)).transposed().to_4x4()
        M.translation = a
        out.append((M, (b - a).length))
    return out


def place(ob, world, parent):
    ob.parent = parent
    pw = parent.matrix_world if parent else Matrix()
    ob.matrix_basis = pw.inverted() @ world
    bpy.context.view_layer.update()


# =============================================================================================== HIVE TYRANT
TYRANT_MATS = {
    "chitin": ("#7a301f", 0.15, 0.3), "chitin_dark": ("#26110d", 0.15, 0.35), "bone": ("#d6bb8c", 0.05, 0.5),
    "flesh": ("#a8455a", 0.0, 0.3), "sac": ("#8fe83a", 0.0, 0.25, 2.0, "#9dff3a"),
    "eye": ("#b8ff6a", 0.0, 0.1, 3.0, "#9dff3a"),
    "membrane": ("#b08a60", 0.0, 0.35, 0.0, None, 0.5, True),
}
TYRANT_GLOW = {"engine": ("#d8ffb0", 0.0, 0.3, 10.0, "#9dff3a"), "flame": ("#b8ff6a", 0.0, 0.5, 7.0, "#7dff2a")}
TYRANT_BAKE = ("chitin", "chitin_dark", "bone", "flesh", "sac", "eye")


def body_profile():
    """(y, rx, rz, cz, kind) rings for the thorax + abdomen, back to front."""
    rows = []
    # abdomen: 7 overlapping plates; the front (head-side) plate's rear lip covers the next one
    edges = [-11.0, -9.9, -8.6, -7.2, -5.8, -4.4, -3.1, -1.9]
    def r_at(y):
        t = (y + 11.2) / 9.6
        return 0.55 + 1.85 * math.sin(math.pi * min(1.0, max(0.0, t)) * 0.92) ** 0.75
    for k in range(len(edges) - 1):
        yb, yf = edges[k], edges[k + 1]
        r = r_at((yb + yf) / 2)
        cz = 0.25 * (k / 6)
        rows += [(yb + 0.01, r * 0.76, r * 0.66, cz, "gap"), (yb + 0.06, r * 1.05, r * 0.93, cz, "lip"),
                 (yb + 0.26, r * 1.07, r * 0.95, cz, "plate"), ((yb + yf) / 2, r * 1.0, r * 0.9, cz, "plate"),
                 (yf - 0.18, r * 0.9, r * 0.8, cz, "plate"), (yf - 0.03, r * 0.8, r * 0.7, cz, "gap")]
    # waist, thorax (two big plates), neck
    rows += [(-1.6, 0.95, 0.85, 0.3, "flesh"), (-1.0, 1.05, 0.95, 0.35, "flesh"),
             (-0.75, 1.9, 1.7, 0.45, "lip"), (-0.5, 2.25, 1.95, 0.5, "plate"), (0.3, 2.55, 2.15, 0.55, "plate"),
             (1.0, 2.5, 2.1, 0.55, "plate"), (1.15, 2.2, 1.85, 0.55, "gap"), (1.25, 2.6, 2.2, 0.6, "lip"),
             (1.6, 2.7, 2.3, 0.6, "plate"), (2.5, 2.55, 2.2, 0.6, "plate"), (3.3, 2.05, 1.8, 0.55, "plate"),
             (3.75, 1.5, 1.35, 0.5, "gap"), (4.1, 1.2, 1.1, 0.5, "flesh"), (4.5, 1.15, 1.05, 0.5, "flesh")]
    return rows


def build_tyrant():
    M = mats("Tyrant", TYRANT_MATS)
    GL = mats("TyrantGlow", TYRANT_GLOW)
    root = empty("Brood_HiveTyrant", size=3.0)
    anim = Anim(frames=96)
    rnd = random.Random(7)

    # ------------------------------------------------------------- body (thorax + abdomen)
    rows = body_profile()
    def mod(a):    # a raised spine ridge on top, a flatter belly
        top = max(0.0, math.sin(a))
        return 1.0 + 0.07 * top ** 10 - 0.06 * max(0.0, -math.sin(a)) ** 2
    rings = [ring_pts((0, y, cz), rx, rz, 40, mod) for (y, rx, rz, cz, kind) in rows]
    kinds = [r[4] for r in rows]
    def band_key(i, j):
        k = kinds[i]
        a = TAU * j / 40
        if k in ("gap", "flesh") or kinds[i + 1] in ("gap",) and k != "plate":
            return "flesh"
        if k == "lip":
            return "chitin_dark"
        return "chitin_dark" if math.sin(a) < -0.55 else "chitin"
    b = MB(M)
    b.loft(rings, "chitin", key_fn=band_key, cap_key="chitin_dark")
    b.obj("Body", root, subsurf=1)

    # spines down the back and along the plate rims
    b = MB(M)
    for (y, rx, rz, cz, kind) in rows:
        if kind != "lip":
            continue
        h = 0.5 + 0.55 * rz
        top = Vector((0, y + 0.1, cz + rz * 1.05))
        b.tube([top + Vector((0, 0.25, -0.15)), top + Vector((0, -0.2, h * 0.6)), top + Vector((0, -0.75, h))],
               [(0, 0.26 * rz ** 0.5), (1, 0.0)], "bone", n=10, per=5, tip=True,
               ring_mod=lambda u, a: 1.0 + 0.12 * (math.sin(u * 30) > 0.6))
        for s in (1, -1):
            side = Vector((s * rx * 1.0, y + 0.05, cz + rz * 0.35))
            b.tube([side, side + Vector((s * 0.45, -0.25, 0.25)), side + Vector((s * 0.7, -0.7, 0.35))],
                   [(0, 0.14 * rz ** 0.5), (1, 0.0)], "bone", n=8, per=4, tip=True)
    b.obj("Spines", root)

    # ------------------------------------------------------------- head
    head = empty("HeadPivot", (0, 4.3, 0.55), root)
    b = MB(M)
    hp = [(0.0, 1.25, 1.1, 0.0), (0.5, 1.7, 1.4, 0.12), (1.3, 1.95, 1.5, 0.15), (2.1, 1.85, 1.35, 0.1),
          (2.9, 1.45, 1.05, 0.0), (3.6, 0.95, 0.7, -0.18), (4.1, 0.5, 0.42, -0.32), (4.35, 0.18, 0.2, -0.4)]
    def hmod(a):   # brow ridges over the eyes
        return 1.0 + 0.1 * math.exp(-((math.sin(a) - 0.7) ** 2) * 40) + 0.04 * max(0.0, math.sin(a)) ** 8
    hrings = [ring_pts((0, y, cz), rx, rz, 36, hmod) for (y, rx, rz, cz) in hp]
    b.loft(hrings, "chitin", key_fn=lambda i, j: "bone" if (0.35 < math.sin(TAU * j / 36) and i < 3) else
           ("chitin_dark" if math.sin(TAU * j / 36) < -0.4 else "chitin"), cap_key="chitin_dark")
    # mouth: a glowing throat under the snout
    b.sphere((0, 3.75, -0.55), (0.42, 0.35, 0.28), "sac", seg=16, rings=8)
    b.obj("Head", head, subsurf=1)
    b = MB(M)
    for (x, y, z, r) in ((1.2, 3.0, 0.45, 0.32), (1.45, 2.3, 0.75, 0.27), (0.85, 3.5, 0.25, 0.21)):
        for s in (1, -1):
            b.sphere((s * x, y, z), (r * 0.9, r * 1.15, r * 0.85), "eye", seg=18, rings=10)
            b.torus((s * x, y, z), r * 0.98, r * 0.16, "chitin_dark", seg=20, sides=6, axis="X")
    b.obj("Eyes", head)
    # crown of horns
    b = MB(M)
    ridge = lambda u, a: 1.0 + 0.1 * max(0.0, math.sin(u * 46.0)) ** 3
    for s in (1, -1):
        b.tube([(s * 0.75, 1.1, 1.15), (s * 1.3, 0.2, 2.4), (s * 2.0, -1.2, 3.4), (s * 2.9, -2.6, 3.7)],
               [(0, 0.46), (0.6, 0.26), (1, 0.0)], "bone", n=14, per=8, tip=True, ring_mod=ridge)
        b.tube([(s * 1.35, 1.6, 0.95), (s * 2.3, 1.0, 1.6), (s * 3.4, 0.2, 1.75), (s * 4.0, -0.6, 1.4)],
               [(0, 0.34), (1, 0.0)], "bone", n=12, per=7, tip=True, ring_mod=ridge)
        b.tube([(s * 1.55, 2.3, -0.2), (s * 2.2, 3.0, -0.75), (s * 2.35, 3.9, -1.25), (s * 2.0, 4.6, -1.35)],
               [(0, 0.26), (1, 0.0)], "bone", n=12, per=7, tip=True)
        b.tube([(s * 1.0, 2.0, 1.25), (s * 1.3, 1.6, 2.0), (s * 1.6, 0.9, 2.5)], [(0, 0.16), (1, 0.0)], "bone",
               n=10, per=5, tip=True)
    b.tube([(0, 1.7, 1.45), (0, 1.0, 2.5), (0, -0.2, 3.2), (0, -1.4, 3.35)], [(0, 0.32), (1, 0.0)], "bone",
           n=12, per=8, tip=True, squash=(0.6, 1.0), ring_mod=ridge)
    b.obj("Crown", head)
    # mandibles (they chew)
    for s, side in ((1, "R"), (-1, "L")):
        piv = Vector((s * 0.75, 3.45, -0.5))
        b = MB(M)
        b.tube([(0, 0, 0), (s * 0.75, 0.75, -0.05), (s * 0.55, 1.75, -0.12), (s * 0.05, 2.45, -0.2)],
               [(0, 0.3), (0.5, 0.24), (1, 0.0)], "bone", n=12, per=7, tip=True, squash=(1.0, 0.5))
        for k, (x, y) in enumerate(((0.55, 1.2), (0.45, 1.55), (0.3, 1.9))):
            p = Vector((s * x, y, -0.1))
            b.tube([p, p + Vector((-s * 0.32, 0.12, -0.02))], [(0, 0.08), (1, 0.0)], "bone", n=6, per=1, tip=True)
        b.sphere((0, 0, 0), 0.32, "chitin_dark", seg=12, rings=6)
        mob = b.obj(f"Mandible_{side}", head, loc=piv)
        anim.add(mob, lambda p, s=s: {"rot": (0, 0, s * (6.0 * math.sin(TAU * 2 * p) - 4.0))})
    empty("Muzzle_L", (-0.3, 4.4, -0.55), head)
    empty("Muzzle_R", (0.3, 4.4, -0.55), head)
    anim.add(head, lambda p: {"rot": (2.0 * math.sin(TAU * p), 0, 3.0 * math.sin(TAU * p + 1.0))})

    # ------------------------------------------------------------- the four glowing sacs (weak points)
    sacs = [((2.3, 1.4, 0.35), (1.05, 1.35, 1.1)), ((-2.3, 1.4, 0.35), (1.05, 1.35, 1.1)),
            ((2.15, -5.4, 0.25), (1.0, 1.5, 1.05)), ((-2.15, -5.4, 0.25), (1.0, 1.5, 1.05))]
    for i, (c, r) in enumerate(sacs):
        s = 1 if c[0] > 0 else -1
        b = MB(M)
        b.sphere((0, 0, 0), r, "sac", seg=28, rings=16)
        # a cage of bone ribs holding the sac
        for k, ang in enumerate((-50, 0, 50)):
            pts = []
            for q in range(9):
                t = math.radians(-70 + 140 * q / 8)
                v = Vector((math.cos(t) * r[0] * 1.04 * s, math.sin(math.radians(ang)) * r[1] * 0.75, math.sin(t) * r[2] * 1.04))
                v.y += math.cos(t) * math.sin(math.radians(ang)) * 0.15
                pts.append(v)
            b.tube(pts, [(0, 0.09), (0.5, 0.12), (1, 0.09)], "bone", n=8, per=3)
        sob = b.obj(f"Sac_{i + 1}", root, loc=c)
        empty(f"Core_{i + 1}", (0, 0, 0), sob)
        anim.add(sob, lambda p, i=i: {"scale": (1.0 + 0.045 * math.sin(TAU * 2 * p + i), 1.0 + 0.03 * math.sin(TAU * 2 * p + i + 0.5),
                                                1.0 + 0.045 * math.sin(TAU * 2 * p + i))})

    # ------------------------------------------------------------- legs (6, tucked, twitching)
    for li, (y, fwd) in enumerate(((2.7, 0.8), (1.0, 0.1), (-0.5, -0.8))):
        for s, side in ((1, "R"), (-1, "L")):
            hip = Vector((s * 1.35, y, -1.25))
            b = MB(M)
            b.sphere((0, 0, 0), 0.42, "chitin_dark", seg=14, rings=8)
            knee = Vector((s * 2.3, fwd * 0.9, 0.9))
            b.tube([(0, 0, 0), knee * 0.5 + Vector((0, 0, 0.25)), knee], [(0, 0.36), (1, 0.27)], "chitin", n=14, per=5,
                   ring_mod=lambda u, a: 1.0 + 0.08 * math.exp(-((u - 0.85) ** 2) * 80))
            b.sphere(knee, 0.3, "chitin_dark", seg=12, rings=6)
            femur = b.obj(f"Leg_{side}{li + 1}", root, loc=hip)
            b = MB(M)
            foot = Vector((s * 0.9, fwd * 1.1 - 0.4, -3.1))
            b.tube([(0, 0, 0), foot * 0.45 + Vector((s * 0.15, 0, 0.1)), foot], [(0, 0.24), (1, 0.13)], "chitin", n=12, per=5)
            for k in range(3):   # spikes on the shin
                p = foot * (0.3 + 0.2 * k)
                b.tube([p, p + Vector((s * 0.05, 0.25, 0.22))], [(0, 0.06), (1, 0.0)], "bone", n=6, per=1, tip=True)
            b.tube([foot, foot + Vector((s * 0.1, 0.35, -0.5)), foot + Vector((s * 0.05, 0.85, -0.55))],
                   [(0, 0.13), (1, 0.0)], "bone", n=8, per=5, tip=True)
            shin = b.obj(f"Shin_{side}{li + 1}", femur, loc=knee)
            ph = li * 0.33 + (0.5 if s < 0 else 0)
            anim.add(femur, lambda p, s=s, ph=ph: {"rot": (5.0 * math.sin(TAU * (p + ph)), 0, s * 4.0 * math.sin(TAU * (2 * p + ph)))})
            anim.add(shin, lambda p, s=s, ph=ph: {"rot": (7.0 * math.sin(TAU * (p + ph) + 1.2), 0, 0)})

    # ------------------------------------------------------------- wings (2 pairs, buzzing)
    WS, WC, SWEEP = 12.5, 4.0, 1.4
    def wing_surface(u, v, s):
        x = u * WS
        y = (v - 0.5) * WC - u * SWEEP
        z = 0.22 * math.sin(math.pi * v) * (1.0 - 0.6 * u) - 0.55 * u * u
        return Vector((s * x, y, z))
    wing_objs = []
    for (y0, z0, sweep, ph, name, size) in ((1.9, 2.0, -10.0, 0.0, "Fore", 1.0), (0.0, 1.85, -32.0, 0.22, "Hind", 0.86)):
        for s, side in ((1, "R"), (-1, "L")):
            b = MB(M)
            b.grid(28, 10, lambda u, v, s=s: wing_surface(u, v, s) * size, "membrane", uv=True)
            if s < 0:
                import bmesh as _bm
                _bm.ops.reverse_faces(b.bm, faces=b.bm.faces)
            b.sphere((0, 0, 0), (0.5, 0.7, 0.35), "chitin_dark", seg=12, rings=6)
            wob = b.obj(f"Wing{name}_{side}", root, loc=(s * 1.0, y0, z0), rot=(0, -s * 16.0, s * sweep), keep_normals=True)
            wing_objs.append(wob)
            anim.add(wob, lambda p, s=s, ph=ph: {"rot": (4.0 * math.sin(TAU * (8 * p + ph) + 1.3), -s * 24.0 * math.sin(TAU * (8 * p + ph)), 0)})

    # ------------------------------------------------------------- tail stinger (a curling chain)
    parent, pos = root, Vector((0, -11.0, 0.0))
    seg = [(1.1, 0.56), (1.0, 0.5), (0.9, 0.43), (0.8, 0.36), (0.7, 0.3)]
    chain = []
    for k, (L, r) in enumerate(seg):
        b = MB(M)
        b.tube([(0, 0, 0), (0, -L * 0.5, 0), (0, -L, 0)], [(0, r * 1.08), (0.2, r * 1.12), (0.8, r * 0.95), (1, r * 0.8)],
               "chitin", n=24, per=3, key_fn=lambda i, j: "chitin_dark" if math.sin(TAU * j / 24) > 0.5 else "chitin")
        b.sphere((0, -L, 0), r * 0.82, "flesh", seg=16, rings=8)
        top = Vector((0, -L * 0.3, r))
        b.tube([top, top + Vector((0, -0.25, 0.35))], [(0, 0.1), (1, 0.0)], "bone", n=6, per=1, tip=True)
        ob = b.obj(f"Tail_{k + 1}", parent, loc=pos, rot=(-14.0 if k else -6.0, 0, 0))
        chain.append(ob)
        anim.add(ob, lambda p, k=k: {"rot": (5.0 * math.sin(TAU * (2 * p - k * 0.09)), 0, 6.0 * math.sin(TAU * (p - k * 0.07)))})
        parent, pos = ob, Vector((0, -L, 0))
    b = MB(M)
    b.sphere((0, -0.35, 0), (0.42, 0.55, 0.4), "sac", seg=18, rings=10)
    b.tube([(0, -0.6, 0), (0, -1.4, -0.15), (0, -2.1, -0.55), (0, -2.5, -1.05)], [(0, 0.24), (1, 0.0)], "bone", n=12,
           per=6, tip=True)
    sting = b.obj("Stinger", parent, loc=pos, rot=(-12.0, 0, 0))
    anim.add(sting, lambda p: {"rot": (8.0 * math.sin(TAU * 2 * p - 0.6), 0, 0)})

    # ------------------------------------------------------------- acid jets (engine glow + flames)
    for s in (1, -1):
        c = Vector((s * 1.0, -9.2, -0.75))
        b = MB(GL)
        b.cyl(c, c + Vector((0, -0.08, 0)), 0.38, key="engine", seg=20)
        b.obj(f"Engine_Glow_{'R' if s > 0 else 'L'}", root)
        b = MB(GL)
        b.tube([c + Vector((0, -0.1, 0)), c + Vector((0, -1.9, 0))], [(0, 0.34), (1, 0.02)], "flame", n=14, per=1)
        b.obj(f"FX_Flame_{'R' if s > 0 else 'L'}", root)
        empty(f"EngineGlow_{'R' if s > 0 else 'L'}", c, root)

    # a slow breathing bob for the whole body
    body_anim = [o for o in root.children if o.name in ("Body",)]
    return root, anim, TYRANT_BAKE, {"wings": wing_objs, "mats": M}


# =============================================================================================== FISHBOWL SHIP
BOWL_MATS = {
    "orange": ("#ff8a2a", 0.35, 0.35), "lilac": ("#b79cff", 0.45, 0.3), "mech": ("#3b3f4a", 0.8, 0.35),
    "chrome": ("#c9ced8", 1.0, 0.12), "jelly": ("#ff9a4a", 0.0, 0.25, 1.2, "#ff7a2a"),
    "eye": ("#ffffff", 0.0, 0.12), "pupil": ("#14101c", 0.0, 0.08), "blush": ("#ff7fa0", 0.0, 0.3),
    "lamp": ("#fff3c4", 0.0, 0.2, 6.0, "#ffd46b"),
}
BOWL_GLOW = {
    "glass": ("#c9f4ff", 0.0, 0.03, 0.0, None, 0.14), "bubble": ("#ffffff", 0.0, 0.05, 0.6, "#bff4ff", 0.55),
    "gunglow": ("#b8fbff", 0.0, 0.2, 7.0, "#5ff4ff"), "engine": ("#bff4ff", 0.0, 0.3, 8.0, "#5fd0ff"),
    "flame": ("#9feeff", 0.0, 0.5, 6.0, "#5fd0ff"),
}
BOWL_BAKE = ("orange", "lilac", "mech", "chrome", "jelly", "eye", "pupil", "blush", "lamp")
BOWL_R = 0.95


def tentacle(M, GL, root, anim, name, pts, r0, r1, tip, idx, frames_per_loop, cycles, amp, phase, keys):
    """A mechanical tentacle: rigid armored segments on chrome ball joints, each a child of the one before.
    pts: centerline control points (world). tip: 'gun' or 'jet'."""
    path = catmull(pts, 3)
    # resample to n equal segments
    L = [0.0]
    for a, b in zip(path, path[1:]):
        L.append(L[-1] + (b - a).length)
    n = len(pts) + 1
    eq = []
    for k in range(n + 1):
        d = L[-1] * k / n
        for i in range(len(L) - 1):
            if L[i + 1] >= d:
                t = (d - L[i]) / max(1e-9, L[i + 1] - L[i])
                eq.append(path[i].lerp(path[i + 1], t))
                break
        else:
            eq.append(path[-1])
    fr = seg_frames(eq)
    parent = root
    segs = []
    for k, (W, seglen) in enumerate(fr):
        r = r0 + (r1 - r0) * k / max(1, len(fr) - 1)
        b = MB(M)
        b.sphere((0, 0, 0), r * 1.02, "chrome", seg=12, rings=6)
        sleeve = keys[k % len(keys)]
        b.tube([(0, seglen * 0.16, 0), (0, seglen * 0.55, 0), (0, seglen * 0.93, 0)],
               [(0, r * 1.05), (0.12, r * 1.22), (0.3, r * 1.2), (0.85, r * 1.12), (1, r * 0.96)], sleeve, n=16, per=2,
               ring_mod=lambda u, a: 1.0 + 0.06 * (0.25 < (u * 3.0) % 1.0 < 0.4))
        b.cyl((0, seglen * 0.12, 0), (0, seglen * 0.17, 0), r * 1.08, key="mech", seg=16)
        ob = b.obj(f"{name}_Seg{k + 1}", None, sharp=40)
        place(ob, W, parent)
        segs.append(ob)
        parent = ob
    last = segs[-1]
    tl = fr[-1][1]
    rt = r1
    if tip == "gun":
        b = MB(M)
        b.cyl((0, tl, 0), (0, tl + 0.06, 0), rt * 1.45, key="chrome", seg=18)
        b.cyl((0, tl + 0.06, 0), (0, tl + 0.42, 0), rt * 1.6, rt * 1.45, key="mech", seg=18)
        b.torus((0, tl + 0.2, 0), rt * 1.62, rt * 0.18, "lilac", seg=20, sides=6, axis="Y")
        b.torus((0, tl + 0.36, 0), rt * 1.5, rt * 0.16, "orange", seg=20, sides=6, axis="Y")
        b.obj(f"{name}_Gun", last, sharp=40)
        b = MB(GL)
        b.cyl((0, tl + 0.43, 0), (0, tl + 0.44, 0), rt * 1.1, key="gunglow", seg=18)
        b.obj(f"{name}_GunGlow", last)
        empty(f"Muzzle_{idx}", (0, tl + 0.5, 0), last)
    else:
        b = MB(M)
        b.cyl((0, tl, 0), (0, tl + 0.12, 0), rt * 1.1, rt * 1.5, key="mech", seg=16)
        b.torus((0, tl + 0.12, 0), rt * 1.5, rt * 0.14, "chrome", seg=18, sides=6, axis="Y")
        b.obj(f"{name}_Nozzle", last, sharp=40)
        mount = empty(f"{name}_Jet", (0, tl + 0.13, 0), last, rot=(0, 0, 180))
        b = MB(GL)
        b.cyl((0, 0, 0), (0, -0.01, 0), rt * 1.25, key="engine", seg=16)
        b.obj(f"Engine_Glow_{name}", mount)
        b = MB(GL)
        b.tube([(0, -0.02, 0), (0, -0.55, 0)], [(0, rt * 1.15), (1, 0.01)], "flame", n=12, per=1)
        b.obj(f"FX_Flame_{name}", mount)
        empty(f"EngineGlow_{name}", (0, 0, 0), mount)
    # the wave: each joint bends a little later than the one before
    for k, ob in enumerate(segs):
        w = (k + 1) / len(segs)
        anim.add(ob, lambda p, k=k, w=w: {"rot": (amp * w * math.sin(TAU * (cycles * p - k * 0.11 + phase)), 0,
                                                    amp * 0.6 * w * math.sin(TAU * (cycles * p - k * 0.09 + phase + 0.3)))})
    return segs


def build_bowl():
    M = mats("Bowl", BOWL_MATS)
    GL = mats("BowlGlow", BOWL_GLOW)
    root = empty("Wobble_Fishbowl", size=1.0)
    anim = Anim(frames=192)
    R = BOWL_R

    # ------------------------------------------------------------- the bowl (see-through all round)
    b = MB(GL)
    b.sphere((0, 0, 0), R, "glass", seg=48, rings=24)
    b.obj("Bowl_Glass", root)

    # ------------------------------------------------------------- the metal cage
    def band_sec(u, a, Rr, r):   # rounded-rectangle section: 0.12 thick, 0.26 tall
        ca, sa = math.cos(a), math.sin(a)
        k = 6.0
        rr = (abs(ca) ** k + abs(sa) ** k) ** (-1.0 / k)
        return Rr + 0.07 * ca * rr, 0.13 * sa * rr
    b = MB(M)
    b.torus((0, 0, 0), 1.03, 0.1, "orange", seg=96, sides=20, axis="Z", sec=band_sec,
            key_fn=lambda i, j: "lilac" if j in (4, 5, 6, 14, 15, 16) else ("mech" if j in (9, 10, 11) else "orange"))
    # headlamps, side armor plates, rear pods mounts
    for s in (1, -1):
        a = math.radians(26)
        p = Vector((s * 1.1 * math.sin(a), 1.1 * math.cos(a), 0))
        d = Vector((s * math.sin(a), math.cos(a), 0))
        b.cyl(p - d * 0.05, p + d * 0.08, 0.11, 0.12, key="mech", seg=20)
        b.cyl(p + d * 0.08, p + d * 0.1, 0.085, key="lamp", seg=20)
        b.box((s * 1.13, 0.0, 0.0), (0.05, 0.46, 0.34), "orange", bevel=0.02)
    b.obj("Band", root, sharp=35)

    def collar_sec(u, a, Rr, r):
        ca, sa = math.cos(a), math.sin(a)
        k = 4.0
        rr = (abs(ca) ** k + abs(sa) ** k) ** (-1.0 / k)
        return Rr + 0.075 * ca * rr, 0.06 * sa * rr
    for y, nm in ((0.6, "FrontCollar"), (-0.6, "RearCollar")):
        rr = math.sqrt(R * R - y * y) + 0.07
        b = MB(M)
        b.torus((0, y, 0), rr, 0.07, "lilac" if y < 0 else "orange", seg=72, sides=16, axis="Y", sec=collar_sec,
                key_fn=lambda i, j, y=y: "chrome" if j in (7, 8) else ("lilac" if y < 0 else "orange"))
        # four mounting blocks at the diagonals, where the tentacles plug in
        for ang in (45, 135, 225, 315):
            t = math.radians(ang)
            c = Vector((math.cos(t) * rr, y, math.sin(t) * rr))
            b.box(c, (0.2, 0.18, 0.2), "mech", rot=(0, -ang, 0), bevel=0.03)
            b.cyl(c + Vector((0, 0.08 if y > 0 else -0.08, 0)), c + Vector((0, 0.13 if y > 0 else -0.13, 0)), 0.1,
                  key="chrome", seg=16)
        # side struts tie the collar to the band
        for s in (1, -1):
            b.box((s * (rr + 0.02), y * 0.98, 0), (0.12, 0.22, 0.16), "mech", bevel=0.03)
        b.obj(nm, root, sharp=35)

    # rear engine pods on the band, plus fins
    b = MB(M)
    for s in (1, -1):
        x = s * 0.86
        b.tube([(x, -0.55, 0), (x, -0.85, 0), (x, -1.15, 0)], [(0, 0.15), (0.5, 0.19), (1, 0.16)], "orange", n=24, per=2,
               key_fn=lambda i, j: "orange")
        b.torus((x, -0.8, 0), 0.195, 0.03, "lilac", seg=28, sides=6, axis="Y")
        b.torus((x, -1.0, 0), 0.185, 0.03, "lilac", seg=28, sides=6, axis="Y")
        b.cyl((x, -1.15, 0), (x, -1.3, 0), 0.15, 0.13, key="mech", seg=24)
        b.cyl((x, -0.55, 0), (x, -0.45, 0), 0.12, key="chrome", seg=20)
    # dorsal and ventral fins on the rear collar
    rr = math.sqrt(R * R - 0.36) + 0.07
    for zs, h in ((1, 0.55), (-1, 0.32)):
        prof = [(-0.5, 0.0), (-0.75, 0.0), (-1.1, h * 0.9), (-0.95, h), (-0.55, h * 0.35)]
        rings = []
        for t in (-0.035, 0.035):
            rings.append([Vector((t, y, zs * (rr + z))) for (y, z) in prof])
        b.loft(rings, "lilac", cap0=True, cap1=True, smooth=False)
    b.obj("Pods_Fins", root, sharp=35)
    for s, side in ((1, "R"), (-1, "L")):
        x = s * 0.86
        b = MB(GL)
        b.cyl((x, -1.3, 0), (x, -1.31, 0), 0.12, key="engine", seg=20)
        b.obj(f"Engine_Glow_{side}", root)
        b = MB(GL)
        b.tube([(x, -1.32, 0), (x, -2.1, 0)], [(0, 0.12), (1, 0.01)], "flame", n=14, per=1)
        b.obj(f"FX_Flame_{side}", root)
        empty(f"EngineGlow_{side}", (x, -1.3, 0), root)

    # ------------------------------------------------------------- 8 mechanical tentacles
    rr_f = math.sqrt(R * R - 0.36) + 0.07
    k = 0
    for zs in (1, -1):
        for s in (1, -1):
            c = Vector((s * rr_f * 0.7071, 0.72, zs * rr_f * 0.7071))
            pts = [c, c + Vector((s * 0.28, 0.22, zs * 0.16)), c + Vector((s * 0.42, 0.58, zs * 0.12)),
                   c + Vector((s * 0.4, 0.98, zs * 0.0)), c + Vector((s * 0.33, 1.28, -zs * 0.04))]
            k += 1
            tentacle(M, GL, root, anim, f"Gun{k}", pts, 0.125, 0.1, "gun", k, 192, 2, 4.0, k * 0.25,
                     ["orange", "lilac"])
    k = 0
    for zs in (1, -1):
        for s in (1, -1):
            c = Vector((s * rr_f * 0.7071, -0.72, zs * rr_f * 0.7071))
            pts = [c, c + Vector((s * 0.25, -0.33, zs * 0.22)), c + Vector((s * 0.38, -0.8, zs * 0.3)),
                   c + Vector((s * 0.36, -1.3, zs * 0.2)), c + Vector((s * 0.28, -1.75, zs * 0.08))]
            k += 1
            tentacle(M, GL, root, anim, f"Tail{k}", pts, 0.115, 0.07, "jet", k, 192, 6, 11.0, k * 0.17,
                     ["lilac", "orange"])

    # ------------------------------------------------------------- Wobble, swimming inside
    jelly = empty("Wobble", (0, 0.0, 0.1), root)
    jelly.scale = (1.3, 1.3, 1.3)
    b = MB(M)
    prof = [(0.0, 0.3), (0.1, 0.29), (0.19, 0.255), (0.26, 0.19), (0.3, 0.1), (0.315, 0.02), (0.3, -0.04),
            (0.22, -0.02), (0.1, 0.02), (0.0, 0.03)]
    rings = []
    for (r, z) in prof[1:-1]:
        rings.append([Vector((math.cos(TAU * j / 32) * r * (1.0 + (0.05 * math.cos(8 * TAU * j / 32) if z < 0.05 else 0)),
                              math.sin(TAU * j / 32) * r * (1.0 + (0.05 * math.cos(8 * TAU * j / 32) if z < 0.05 else 0)), z))
                      for j in range(32)])
    b.loft(rings, "jelly", cap0=True, cap1=True)
    b.obj("Wobble_Bell", jelly, subsurf=1)
    face = empty("Wobble_FaceMount", (0, 0, 0), jelly)
    b = MB(M)
    for s in (1, -1):
        a = math.radians(90 - 22 * s)
        p = Vector((math.cos(a) * 0.265, math.sin(a) * 0.265, 0.13))
        b.sphere(p, (0.075, 0.045, 0.085), "eye", seg=16, rings=10, rot=(0, 0, 90 - (90 - 22 * s)))
        b.sphere(p + Vector((0, 0.03, -0.005)), (0.05, 0.025, 0.058), "pupil", seg=14, rings=8, rot=(0, 0, 22 * s))
        b.sphere(p + Vector((s * -0.015, 0.05, 0.025)), 0.016, "eye", seg=8, rings=5)
        b.sphere(Vector((math.cos(math.radians(90 - 42 * s)) * 0.27, math.sin(math.radians(90 - 42 * s)) * 0.27, 0.04)),
                 (0.04, 0.012, 0.025), "blush", seg=10, rings=6, rot=(0, 0, 42 * s))
    b.torus((0, 0.282, 0.035), 0.05, 0.012, "pupil", seg=16, sides=6, axis="Y", arc=(200, 340))
    b.obj("Wobble_Face", face)
    # tentacles under the bell
    for i in range(8):
        a = TAU * (i + 0.5) / 8
        r = 0.2 if i % 2 else 0.12
        base = Vector((math.cos(a) * r, math.sin(a) * r, -0.02))
        pts = [Vector((0, 0, 0))]
        Lk = 0.42 if i % 2 else 0.3
        for q in range(1, 6):
            t = q / 5
            pts.append(Vector((math.cos(a) * 0.05 * t + 0.035 * math.sin(t * 7 + i), math.sin(a) * 0.05 * t + 0.03 * math.cos(t * 6 + i),
                               -Lk * t)))
        b = MB(M)
        b.tube(pts, [(0, 0.03 if i % 2 else 0.04), (1, 0.008)], "jelly", n=8, per=3, squash=(1.0, 0.55))
        tob = b.obj(f"Wobble_Tentacle{i + 1}", jelly, loc=base)
        anim.add(tob, lambda p, i=i: {"rot": (14.0 * math.sin(TAU * (4 * p) - i * 0.4), 10.0 * math.sin(TAU * (4 * p) - i * 0.4 + 1.2), 0)})
    anim.add(jelly, lambda p: {"loc": (0.17 * math.sin(TAU * p), 0.12 * math.sin(TAU * 2 * p + 0.6), 0.09 * math.sin(TAU * 3 * p)),
                               "rot": (8.0 * math.sin(TAU * 2 * p), 6.0 * math.sin(TAU * 3 * p), 360.0 * p)})
    bell = [o for o in jelly.children if o.name == "Wobble_Bell"][0]
    anim.add(bell, lambda p: {"scale": (1.0 + 0.06 * math.sin(TAU * 4 * p), 1.0 + 0.06 * math.sin(TAU * 4 * p),
                                        1.0 - 0.08 * math.sin(TAU * 4 * p))})

    # ------------------------------------------------------------- bubbles rising inside the bowl
    rnd = random.Random(3)
    for i in range(14):
        ang = rnd.random() * TAU
        rad = 0.15 + rnd.random() * 0.5
        x, y = math.cos(ang) * rad, math.sin(ang) * rad
        top = math.sqrt(max(0.05, (R - 0.08) ** 2 - rad * rad))
        size = 0.018 + rnd.random() * 0.03
        b = MB(GL)
        b.sphere((0, 0, 0), size, "bubble", seg=10, rings=6)
        bob = b.obj(f"Bubble_{i + 1}", root, loc=(x, y, -top))
        cyc = rnd.choice((2, 3, 4))
        ph = rnd.random()
        anim.add(bob, lambda p, cyc=cyc, ph=ph, top=top, x=x: {
            "loc": (0.03 * math.sin(TAU * 4 * ((cyc * p + ph) % 1.0)), 0, 2 * top * ((cyc * p + ph) % 1.0)),
            "scale": max(0.001, min(1.0, ((cyc * p + ph) % 1.0) * 12, (1.0 - (cyc * p + ph) % 1.0) * 12))})

    root.scale = (0.8, 0.8, 0.8)
    return root, anim, BOWL_BAKE, {"mats": M}
