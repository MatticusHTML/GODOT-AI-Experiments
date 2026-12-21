"""Zuzu the goldfish (after Matticus's reference pictures, 2026-12-21): a chubby, grumpy cartoon goldfish with a round
scaled body, huge green eyes under heavy brows, pouty lips, a tall dorsal fin and a big flowing forked tail.
He swims a lazy figure-eight around the fishbowl, wags his tail, flaps his fins, blinks and looks around.

Nose +Y, about 0.8 m long. Nodes the game drives: Zuzu_Eye_L / Zuzu_Eye_R (the eyeballs: ShipFX turns them toward
whatever is going on). Their parents Zuzu_EyeAim_* carry the idle look-around from the animation.
"""
import math, bmesh
from mathutils import Vector
from ab_kit import MB, empty, ring_pts, TAU

R_EYE = 0.094


def fish_path(p):
    """Where Zuzu is in the bowl (0..1 around his 8 second loop): a lazy figure-eight with a bob."""
    t = TAU * p
    return Vector((0.22 * math.sin(t), 0.15 * math.sin(2 * t), 0.06 * math.sin(3 * t) + 0.24))


def fin_sheet(M, name, parent, loc, rot, fn, nu, nv, thick=0.003):
    """A thin fin: the sheet plus a flipped copy a hair behind it, so it shows from both sides."""
    b = MB(M)
    b.grid(nu, nv, fn, "fin", uv=True)
    bm = b.bm
    bm.normal_update()
    faces = list(bm.faces)
    res = bmesh.ops.duplicate(bm, geom=list(bm.verts) + list(bm.edges) + faces)
    nv_ = [g for g in res["geom"] if isinstance(g, bmesh.types.BMVert)]
    nf = [g for g in res["geom"] if isinstance(g, bmesh.types.BMFace)]
    for v in nv_:
        v.co -= v.normal * thick
    bmesh.ops.reverse_faces(bm, faces=nf)
    return b.obj(name, parent, loc=loc, rot=rot, keep_normals=True)


def build_zuzu(M, root, anim):
    fish = empty("Zuzu", (0, 0, 0), root)
    # ---- body: a round, short loft, blunt at the face
    prof = [(-0.30, 0.03, 0.045, 0.0), (-0.25, 0.06, 0.085, 0.0), (-0.16, 0.13, 0.17, 0.01), (-0.05, 0.185, 0.225, 0.02),
            (0.05, 0.205, 0.235, 0.02), (0.13, 0.2, 0.215, 0.01), (0.2, 0.175, 0.18, -0.005), (0.25, 0.14, 0.14, -0.02),
            (0.285, 0.09, 0.09, -0.035), (0.3, 0.03, 0.03, -0.045)]

    def bmod(a):     # a slightly fuller belly, a softer back
        return 1.0 + 0.04 * max(0.0, -math.sin(a)) - 0.03 * max(0.0, math.sin(a)) ** 6

    b = MB(M)
    b.loft([ring_pts((0, y, cz), rx, rz, 36, bmod) for (y, rx, rz, cz) in prof], "fish", cap_key="fish")
    for s in (1, -1):
        # grumpy brow ridges: heavy rolls of skin sloping down toward the middle
        b.tube([(s * 0.165, 0.2, 0.105), (s * 0.11, 0.25, 0.128), (s * 0.05, 0.272, 0.112), (s * 0.012, 0.28, 0.078)],
               [(0, 0.012), (0.4, 0.026), (0.85, 0.022), (1, 0.01)], "fish", n=14, per=6)
        b.sphere((s * 0.1, 0.225, -0.055), (0.06, 0.055, 0.05), "fish", seg=18, rings=10)     # cheeks
    b.obj("Zuzu_Body", fish, subsurf=1)
    # pouty lips
    b = MB(M)
    # a grumpy pout: a thick upper lip arched in the middle and drooping at the corners, a lower lip pushed forward
    up = [Vector((x, 0.0 - 0.012 * (x / 0.06) ** 2, 0.016 * (1.0 - (x / 0.062) ** 2) - 0.004)) for x in (-0.064, -0.035, 0.0, 0.035, 0.064)]
    b.tube(up, [(0, 0.008), (0.2, 0.019), (0.5, 0.023), (0.8, 0.019), (1, 0.008)], "lip", n=12, per=4)
    lo = [Vector((x, 0.008 - 0.01 * (x / 0.045) ** 2, -0.018 + 0.008 * (1.0 - (x / 0.045) ** 2))) for x in (-0.046, -0.022, 0.0, 0.022, 0.046)]
    b.tube(lo, [(0, 0.008), (0.5, 0.02), (1, 0.008)], "lip", n=12, per=4)
    lips = b.obj("Zuzu_Lips", fish, loc=(0, 0.285, -0.07), rot=(6, 0, 0), subsurf=1)
    anim.add(lips, lambda p: {"scale": (1.0 + 0.06 * math.sin(TAU * 16 * p), 1.0, 1.0 + 0.1 * math.sin(TAU * 16 * p))})
    # ---- eyes: big eyeballs with a green iris image on their front, under grumpy half lids
    for s, side in ((1, "R"), (-1, "L")):
        pos = Vector((s * 0.092, 0.255, 0.035))
        aim = empty(f"Zuzu_EyeAim_{side}", pos, fish, rot=(0, 0, -s * 14))
        b = MB(M)
        b.sphere((0, 0, 0), R_EYE, "iris", seg=32, rings=18, rot=(90, 0, 0))   # poles to the sides, not the front
        lay = b.bm.loops.layers.uv.get("UVMap") or b.bm.loops.layers.uv.new("UVMap")
        for f in b.bm.faces:
            for l in f.loops:
                co = l.vert.co
                if co.y > -0.25 * R_EYE:
                    l[lay].uv = (0.5 + co.x * 1.55 / (2.05 * R_EYE), 0.5 + co.z * 1.55 / (2.05 * R_EYE))
                else:
                    l[lay].uv = (0.03, 0.5)
        b.obj(f"Zuzu_Eye_{side}", aim)
        anim.add(aim, lambda p, s=s: {"rot": (9.0 * math.sin(TAU * 3 * p + 0.4), 0, 24.0 * math.sin(TAU * 2 * p))})
        # upper lid: the top of a slightly bigger sphere, tilted down toward the nose for the grumpy look
        b = MB(M)
        b.sphere((0, 0, 0), R_EYE * 1.12, "fish", seg=28, rings=16)
        bmesh.ops.delete(b.bm, geom=[v for v in b.bm.verts if v.co.z < R_EYE * 0.34], context="VERTS")
        lid = b.obj(f"Zuzu_Lid_{side}", fish, loc=pos, rot=(-12, s * 16, -s * 14))

        def blink(p, s=s):
            k = 0.0
            for c in (0.31, 0.78):          # two slow grumpy blinks per loop
                d = abs(p - c) * 192.0
                if d < 5.0:
                    k = max(k, 1.0 - d / 5.0)
            return {"rot": (-58.0 * k, 0, 0)}
        anim.add(lid, blink)
        b = MB(M)
        b.torus((0, 0, 0), R_EYE * 1.0, R_EYE * 0.16, "fish", seg=28, sides=8, axis="Y", arc=(200, 340))
        b.obj(f"Zuzu_LowerLid_{side}", fish, loc=pos + Vector((0, 0.012, 0.0)), rot=(0, 0, -s * 14))

    # ---- fins
    def dorsal(u, v):        # tall, swept back, with a wavy edge
        y = 0.12 - u * 0.36 - v * 0.12 * (0.6 + u)
        h = (0.06 + 0.2 * math.sin(math.pi * min(1.0, u * 1.25)) ** 0.8) * v
        z = 0.2 + h - 0.02 * u + 0.012 * math.sin(u * 30) * v
        return Vector((0.008 * math.sin(v * 3 + u * 5), y, z))
    df = fin_sheet(M, "Zuzu_Dorsal", fish, (0, 0, 0), (0, 0, 0), dorsal, 14, 6)
    anim.add(df, lambda p: {"rot": (0, 5.0 * math.sin(TAU * 12 * p + 1.0), 0)})
    # tail: a pivot inside the back of the body wags, the forked fin follows a beat later
    tail = empty("Zuzu_TailPivot", (0, -0.2, 0.0), fish)
    anim.add(tail, lambda p: {"rot": (0, 0, 16.0 * math.sin(TAU * 12 * p))})
    b = MB(M)
    b.tube([(0, 0.0, 0.0), (0, -0.07, 0.0), (0, -0.13, 0.0)], [(0, 0.09), (1, 0.035)], "fish", n=20, per=3,
           squash=(0.6, 1.0))
    b.obj("Zuzu_Peduncle", tail, subsurf=1)
    caud = empty("Zuzu_CaudalPivot", (0, -0.12, 0.0), tail)
    anim.add(caud, lambda p: {"rot": (0, 0, 22.0 * math.sin(TAU * 12 * p - 1.1))})

    def caudal(u, v):        # u: root to tips, v: bottom lobe to top lobe
        a = (v - 0.5) * 2.0
        spread = 0.05 + 0.24 * u
        fork = 1.0 - 0.45 * math.exp(-(a * a) * 6.0) * u        # the notch in the middle
        y = -u * 0.34 * fork - 0.04 * abs(a) * u
        return Vector((0.02 * math.sin(u * 4 + a * 2) * u, y, a * spread))
    cf = fin_sheet(M, "Zuzu_Tail", caud, (0, 0, 0), (0, 0, 0), caudal, 12, 12)
    anim.add(cf, lambda p: {"rot": (0, 0, 10.0 * math.sin(TAU * 12 * p - 2.0))})
    for s, side in ((1, "R"), (-1, "L")):
        def pect(u, v, s=s):
            return Vector((s * (0.01 + u * 0.06), -u * 0.12 - (v - 0.5) * 0.05, (v - 0.5) * 0.07 * (1.0 - 0.4 * u)))
        pf = fin_sheet(M, f"Zuzu_Pectoral_{side}", fish, (s * 0.17, 0.08, -0.07), (0, s * 25, -s * 20), pect, 6, 4)
        anim.add(pf, lambda p, s=s: {"rot": (0, s * 25.0 * math.sin(TAU * 16 * p + (0 if s > 0 else 1.6)), 0)})

        def pelv(u, v, s=s):
            return Vector((s * u * 0.02, -u * 0.08 - (v - 0.5) * 0.03, -u * 0.05 + (v - 0.5) * 0.02))
        vf = fin_sheet(M, f"Zuzu_Pelvic_{side}", fish, (s * 0.07, -0.02, -0.2), (0, 0, 0), pelv, 4, 3)
        anim.add(vf, lambda p: {"rot": (12.0 * math.sin(TAU * 12 * p + 0.5), 0, 0)})

    def anal(u, v):
        return Vector((0.0, -0.14 - u * 0.1 - v * 0.04, -0.15 - v * 0.08 * (1 - u * 0.5)))
    fin_sheet(M, "Zuzu_Anal", fish, (0, 0, 0), (0, 0, 0), anal, 6, 4)

    # ---- the swim: a lazy figure-eight around the bowl, facing where he goes, banking into the turns
    def heading(p):
        d = fish_path((p + 0.004) % 1.0) - fish_path((p - 0.004) % 1.0)
        return math.atan2(-d.x, d.y), d

    unwrap = {"last": None, "off": 0.0}

    def swim(p):
        yaw, d = heading(p)
        # keep the yaw continuous so the keys never spin the long way round
        if unwrap["last"] is not None:
            while yaw + unwrap["off"] - unwrap["last"] > math.pi:
                unwrap["off"] -= TAU
            while yaw + unwrap["off"] - unwrap["last"] < -math.pi:
                unwrap["off"] += TAU
        yaw += unwrap["off"]
        unwrap["last"] = yaw
        y2, _ = heading((p + 0.01) % 1.0)
        turn = math.atan2(math.sin(y2 - yaw), math.cos(y2 - yaw))
        pitch = math.degrees(math.atan2(d.z, math.hypot(d.x, d.y)))
        return {"loc": tuple(fish_path(p)), "rot": (pitch, max(-25.0, min(25.0, -math.degrees(turn) * 6.0)), math.degrees(yaw))}
    anim.add(fish, swim)
    return fish
