"""Zuzu the goldfish, version 2 (after Matticus's reference pictures, 2026-12-21).

A chubby, grumpy cartoon goldfish: one sculpted body (the head bump, heavy brows, thick eye sockets, cheeks and mouth
mound are separate shapes merged by a voxel remesh and smoothed, like a clay sculpt), thick fins with ray ridges, huge
green eyes, pouty lips. A small skeleton bends his body and tail as he swims and flaps his side fins.

Nose +Y, about 0.9 m long. Nodes the game drives: Zuzu_Eye_L / Zuzu_Eye_R (the eyeballs: ShipFX turns them toward
whatever is going on). Their parents Zuzu_EyeAim_* carry the idle look-around from the animation.
UV layers on the body mesh: "UVMap" (the baked atlas) and "FinUV" (u across the rays, v from root to edge, fins only).
"""
import math, bpy, bmesh
from mathutils import Vector, Matrix, Quaternion
import ab_kit
from ab_kit import MB, empty, ring_pts, TAU

R_EYE = 0.11
EYE = Vector((0.109, 0.258, 0.05))         # right eye (mirror x for the left)
EYE_YAW = 14.0                               # the sockets face a little outward
GAZE_YAW = 0.0                               # both eyes look straight ahead together (eyes that drift apart look cursed)


def fish_path(p):
    """Where Zuzu is in the bowl (0..1 around his 8 second loop): a lazy figure-eight with a bob."""
    t = TAU * p
    return Vector((0.2 * math.sin(t), 0.14 * math.sin(2 * t), 0.06 * math.sin(3 * t) + 0.24))


def _apply(ob):
    """Bake an object's modifiers into its mesh."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old = ob.data
    ob.data = me
    bpy.data.meshes.remove(old)
    return me


# ----------------------------------------------------------------------------------------------- the sculpt
def sculpt_body(M, parent):
    b = MB({"fish": M["fish"]})
    # tall and round like the references: nearly as deep as he is long, with a short tail stalk
    prof = [(-0.31, 0.022, 0.045, 0.0), (-0.28, 0.038, 0.07, 0.0), (-0.23, 0.085, 0.14, 0.005), (-0.15, 0.15, 0.225, 0.012),
            (-0.05, 0.195, 0.272, 0.018), (0.05, 0.21, 0.283, 0.02), (0.13, 0.206, 0.262, 0.012), (0.195, 0.188, 0.225, 0.0),
            (0.245, 0.158, 0.182, -0.015), (0.283, 0.112, 0.126, -0.03), (0.305, 0.045, 0.05, -0.04)]

    def bmod(a):     # a fuller belly, a slightly sharper back
        return 1.0 + 0.045 * max(0.0, -math.sin(a)) - 0.03 * max(0.0, math.sin(a)) ** 6
    b.loft([ring_pts((0, y, cz), rx, rz, 40, bmod) for (y, rx, rz, cz) in prof], "fish")
    b.sphere((0, 0.185, 0.15), (0.135, 0.105, 0.09), "fish", seg=24, rings=14)            # forehead bump
    b.sphere((0, 0.272, -0.088), (0.08, 0.05, 0.052), "fish", seg=20, rings=12)            # mouth mound
    for s in (1, -1):
        e = Vector((s * EYE.x, EYE.y, EYE.z))
        yaw = Matrix.Rotation(math.radians(-s * EYE_YAW), 4, "Z")
        # the socket: a thick roll of skin around the eye
        before = b.snapshot()
        b.torus((0, -0.02, 0), R_EYE * 1.06, 0.03, "fish", seg=28, sides=12, axis="Y")
        b.transform_since(before, Matrix.Translation(e) @ yaw)
        # the brow: a heavy ridge over the eye, sloping down toward the nose (grumpy)
        before = b.snapshot()
        b.sphere((0, 0, 0), (0.082, 0.06, 0.036), "fish", seg=22, rings=12)
        b.transform_since(before, Matrix.Translation(e + Vector((-s * 0.012, -0.008, 0.094))) @ yaw
                          @ Matrix.Rotation(math.radians(-s * 24.0), 4, "Y") @ Matrix.Rotation(math.radians(-14.0), 4, "X"))
        b.sphere(e + Vector((s * 0.03, -0.035, -0.105)), (0.075, 0.07, 0.055), "fish", seg=18, rings=10)   # cheek
    ob = b.obj("Zuzu_Body", parent)
    # merge the shapes into one skin (voxel remesh), soften it, then thin it out to a game-size mesh
    rm = ob.modifiers.new("Remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = 0.0085
    rm.use_smooth_shade = True
    sm = ob.modifiers.new("Smooth", "SMOOTH")
    sm.factor = 0.7
    sm.iterations = 14
    me = _apply(ob)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    dec = ob.modifiers.new("Decimate", "DECIMATE")
    dec.ratio = min(1.0, 26000.0 / max(1, tris))
    me = _apply(ob)
    if not me.materials:
        me.materials.append(M["fish"])
    for p in me.polygons:
        p.use_smooth = True
        p.material_index = 0
    me.uv_layers.new(name="UVMap")
    me.uv_layers.new(name="FinUV")
    return ob


# ----------------------------------------------------------------------------------------------- thick fins
def thick_fin(M, name, parent, fn, nu, nv, t_root=0.022, t_edge=0.004, rays=9, ridge=0.0035, group=None):
    """A fin with body to it: fn(u, v) is its middle surface (u across the rays, v from root to edge). It is thick at
    the root and thin at the edge, with raised rays on both sides. Returns the object (FinUV = (u, v))."""
    b = MB({"fin": M["fin"]})
    bm = b.bm
    bm.loops.layers.uv.new("UVMap")
    finuv = bm.loops.layers.uv.new("FinUV")
    eps = 1e-3

    def frame(u, v):
        p = fn(u, v)
        du = fn(min(1.0, u + eps), v) - fn(max(0.0, u - eps), v)
        dv = fn(u, min(1.0, v + eps)) - fn(u, max(0.0, v - eps))
        n = du.cross(dv)
        return p, (n.normalized() if n.length > 1e-9 else Vector((1, 0, 0)))
    top, bot = [], []
    for i in range(nu + 1):
        rt, rb = [], []
        for j in range(nv + 1):
            u, v = i / nu, j / nv
            p, n = frame(u, v)
            t = (t_root + (t_edge - t_root) * v ** 0.7) * (0.55 + 0.45 * math.sin(math.pi * u) ** 0.5)
            r = ridge * abs(math.sin(u * math.pi * rays)) ** 0.6 * (0.3 + 0.7 * v) * math.sin(math.pi * min(1.0, u * 1.02)) ** 0.3
            rt.append(bm.verts.new(p + n * (t * 0.5 + r)))
            rb.append(bm.verts.new(p - n * (t * 0.5 + r)))
        top.append(rt)
        bot.append(rb)

    def quad(vs, uvs):
        f = bm.faces.new(vs)
        f.smooth = True
        f.material_index = 0
        for loop, uv in zip(f.loops, uvs):
            loop[finuv].uv = (uv[0] * rays, uv[1])      # u counts rays: the paint's grooves sit between the ridges
    for i in range(nu):
        for j in range(nv):
            uv = [(i / nu, j / nv), ((i + 1) / nu, j / nv), ((i + 1) / nu, (j + 1) / nv), (i / nu, (j + 1) / nv)]
            quad((top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1]), uv)
            quad((bot[i][j + 1], bot[i + 1][j + 1], bot[i + 1][j], bot[i][j]), [uv[3], uv[2], uv[1], uv[0]])
    for i in range(nu):                    # close the rim
        for j in (0, nv):
            u0, u1, v = i / nu, (i + 1) / nu, j / nv
            quad((top[i][j], bot[i][j], bot[i + 1][j], top[i + 1][j]), [(u0, v), (u0, v), (u1, v), (u1, v)])
    for j in range(nv):
        for i in (0, nu):
            u, v0, v1 = i / nu, j / nv, (j + 1) / nv
            quad((top[i][j], bot[i][j], bot[i][j + 1], top[i][j + 1]), [(u, v0), (u, v0), (u, v1), (u, v1)])
    ob = b.obj(name, parent, subsurf=1)
    if group:
        vg = ob.vertex_groups.new(name=group)
        vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    return ob


def build_fins(M, parent):
    fins = []

    # dorsal: a tall sail that rises steeply to a point and leans back, with a hollow trailing edge (like the references)
    def dorsal(u, v):
        base = Vector((0.0, 0.11 - u * 0.33, 0.262 + 0.02 * math.sin(math.pi * u) - 0.06 * u * u))
        length = 0.07 + 0.3 * math.exp(-((u - 0.3) / 0.2) ** 2) + 0.05 * (1.0 - u)
        lean = math.radians(12.0 + 52.0 * u ** 0.8)
        wave = 0.016 * math.sin(u * 7.0 + 0.5) * v
        return base + Vector((wave, -math.sin(lean) * length * v, math.cos(lean) * length * v))
    fins.append(thick_fin(M, "fin_dorsal", parent, dorsal, 18, 8, t_root=0.036, rays=6, ridge=0.008))

    # tail: two long leaf-shaped lobes spreading up-back and down-back from a short stalk, deeply forked
    def caudal(u, v):
        t = abs(u - 0.5) * 2.0                              # 0 in the fork, 1 at the outer edge of a lobe
        sgn = 1.0 if u >= 0.5 else -1.0
        ang = math.radians(14.0 + 60.0 * t)
        length = 0.06 + 0.42 * math.sin(math.pi * (0.05 + 0.87 * t)) ** 0.8
        r = length * v + 0.015
        curl = 0.045 * math.sin(t * 3.0 + 0.4) * v * v * sgn
        return Vector((curl, -0.3 - math.cos(ang) * r - 0.03 * v * v * t, sgn * math.sin(ang) * r))
    fins.append(thick_fin(M, "fin_tail", parent, caudal, 28, 9, t_root=0.036, rays=8, ridge=0.008))

    for s, side in ((1, "R"), (-1, "L")):
        # pectoral: a paddle on each side, angled back and down
        def pect(u, v, s=s):
            base = Vector((s * 0.185, 0.09 - 0.05 * (u - 0.5), -0.11 + 0.045 * (u - 0.5)))
            out = Vector((s * 0.07, -0.12, -0.09 + 0.07 * (u - 0.5)))
            return base + out * v * (0.75 + 0.25 * math.sin(math.pi * u))
        fins.append(thick_fin(M, f"fin_pec_{side}", parent, pect, 8, 5, t_root=0.016, rays=5, ridge=0.002, group=f"part_Pec{side}"))

        # pelvic: a smaller pair under the belly
        def pelv(u, v, s=s):
            base = Vector((s * 0.06, 0.0 - 0.05 * (u - 0.5), -0.25))
            out = Vector((s * 0.03, -0.09, -0.09 + 0.05 * (u - 0.5)))
            return base + out * v * (0.7 + 0.3 * math.sin(math.pi * u))
        fins.append(thick_fin(M, f"fin_pelv_{side}", parent, pelv, 6, 4, t_root=0.014, rays=4, ridge=0.002))

    def anal(u, v):
        base = Vector((0.0, -0.15 - 0.07 * u, -0.2 + 0.06 * u))
        return base + Vector((0.0, -0.07 - 0.03 * u, -0.1 + 0.03 * u)) * v * (0.7 + 0.3 * math.sin(math.pi * u))
    fins.append(thick_fin(M, "fin_anal", parent, anal, 6, 4, t_root=0.014, rays=4, ridge=0.002))
    return fins


# ----------------------------------------------------------------------------------------------- the rig
BONES = [  # name, head, tail, parent
    ("Head", (0, 0.3, 0.0), (0, 0.05, 0.0), None),
    ("Spine", (0, 0.05, 0.0), (0, -0.13, 0.0), "Head"),
    ("Tail1", (0, -0.13, 0.0), (0, -0.28, 0.0), "Spine"),
    ("Tail2", (0, -0.28, 0.0), (0, -0.45, 0.0), "Tail1"),
    ("Tail3", (0, -0.45, 0.0), (0, -0.7, 0.0), "Tail2"),
    ("PecR", (0.185, 0.09, -0.11), (0.255, -0.03, -0.2), "Head"),
    ("PecL", (-0.185, 0.09, -0.11), (-0.255, -0.03, -0.2), "Head"),
]
SPINE = ["Head", "Spine", "Tail1", "Tail2", "Tail3"]
JOINTS = [0.05, -0.13, -0.28, -0.45]           # y of the joints between the spine bones
BLEND = 0.09                                  # how far either side of a joint the bend is shared


def spine_weights(y):
    """How much each spine bone holds a point at y (smooth across the joints)."""
    seg = 0
    for k, j in enumerate(JOINTS):
        if y < j:
            seg = k + 1
    w = [0.0] * 5
    w[seg] = 1.0
    for k, j in enumerate(JOINTS):
        d = (y - j) / BLEND
        if -1.0 < d < 1.0:
            t = 0.5 + 0.5 * d                  # 1 on the front bone's side
            t = t * t * (3 - 2 * t)
            w = [0.0] * 5
            w[k] = t
            w[k + 1] = 1.0 - t
    return w


def rig(fish, body):
    arm = bpy.data.armatures.new("Zuzu_Rig")
    rig_ob = bpy.data.objects.new("Zuzu_Rig", arm)
    ab_kit.scene.collection.objects.link(rig_ob)
    rig_ob.parent = fish
    bpy.ops.object.select_all(action="DESELECT")
    rig_ob.select_set(True)
    bpy.context.view_layer.objects.active = rig_ob
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, par in BONES:
        eb = arm.edit_bones.new(name)
        eb.head, eb.tail = head, tail
        if par:
            eb.parent = arm.edit_bones[par]
    bpy.ops.object.mode_set(mode="OBJECT")
    groups = {b[0]: body.vertex_groups.new(name=b[0]) for b in BONES}
    part = {}
    for side in ("R", "L"):
        g = body.vertex_groups.get(f"part_Pec{side}")
        if g:
            part[g.index] = f"Pec{side}"
    for v in body.data.vertices:
        pec = next((part[g.group] for g in v.groups if g.group in part and g.weight > 0.5), None)
        if pec:
            # the fin's root stays on the body, the rest follows its own bone
            root = Vector(BONES[5][1]) if pec == "PecR" else Vector(BONES[6][1])
            k = min(1.0, (v.co - root).length / 0.05)
            groups[pec].add([v.index], k, "REPLACE")
            if k < 1.0:
                groups["Head"].add([v.index], 1.0 - k, "REPLACE")
            continue
        for name, w in zip(SPINE, spine_weights(v.co.y)):
            if w > 0.001:
                groups[name].add([v.index], w, "REPLACE")
    for n in ("part_PecR", "part_PecL"):
        g = body.vertex_groups.get(n)
        if g:
            body.vertex_groups.remove(g)
    body.parent = rig_ob
    mod = body.modifiers.new("Armature", "ARMATURE")
    mod.object = rig_ob
    return rig_ob


def bone_turn(rig_ob, name, axis):
    """A function angle(deg) -> quaternion that turns a pose bone about an axis given in the fish's own space."""
    m = rig_ob.data.bones[name].matrix_local.to_3x3()
    local = (m.inverted() @ Vector(axis)).normalized()
    return lambda deg: Quaternion(local, math.radians(deg))


# ----------------------------------------------------------------------------------------------- the fish
def build_zuzu(M, root, anim):
    fish = empty("Zuzu", (0, 0, 0), root)
    body = sculpt_body(M, fish)
    fins = build_fins(M, fish)
    # one mesh for the body and fins, so one skeleton bends all of it
    bpy.ops.object.select_all(action="DESELECT")
    for o in fins + [body]:
        o.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.data.uv_layers.active = body.data.uv_layers["UVMap"]
    body.data.uv_layers["UVMap"].active_render = True
    rig_ob = rig(fish, body)

    # pouty lips: a thick upper lip arched in the middle and drooping at the corners, a lower lip pushed forward
    b = MB(M)
    up = [Vector((x, 0.0 - 0.012 * (x / 0.06) ** 2, 0.016 * (1.0 - (x / 0.062) ** 2) - 0.004)) for x in (-0.064, -0.035, 0.0, 0.035, 0.064)]
    b.tube(up, [(0, 0.008), (0.2, 0.02), (0.5, 0.025), (0.8, 0.02), (1, 0.008)], "lip", n=12, per=4)
    lo = [Vector((x, 0.008 - 0.01 * (x / 0.045) ** 2, -0.02 + 0.008 * (1.0 - (x / 0.045) ** 2))) for x in (-0.046, -0.022, 0.0, 0.022, 0.046)]
    b.tube(lo, [(0, 0.008), (0.5, 0.022), (1, 0.008)], "lip", n=12, per=4)
    lips = b.obj("Zuzu_Lips", fish, loc=(0, 0.312, -0.1), rot=(6, 0, 0), subsurf=1)
    anim.add(lips, lambda p: {"scale": (1.0 + 0.06 * math.sin(TAU * 16 * p), 1.0, 1.0 + 0.12 * math.sin(TAU * 16 * p))})

    # eyes: big eyeballs with the green iris image on their front, and upper lids that blink
    for s, side in ((1, "R"), (-1, "L")):
        pos = Vector((s * EYE.x, EYE.y, EYE.z))
        aim = empty(f"Zuzu_EyeAim_{side}", pos, fish, rot=(0, 0, -s * GAZE_YAW))
        b = MB(M)
        b.sphere((0, 0, 0), R_EYE, "iris", seg=32, rings=18, rot=(90, 0, 0))
        lay = b.bm.loops.layers.uv.get("UVMap") or b.bm.loops.layers.uv.new("UVMap")
        for f in b.bm.faces:
            for l in f.loops:
                co = l.vert.co
                if co.y > -0.25 * R_EYE:
                    l[lay].uv = (0.5 + co.x / (2.0 * R_EYE), 0.5 + co.z / (2.0 * R_EYE))      # the image spans the eye's full width
                else:
                    l[lay].uv = (0.03, 0.5)
        b.obj(f"Zuzu_Eye_{side}", aim)
        anim.add(aim, lambda p: {"rot": (5.0 * math.sin(TAU * 3 * p + 0.4), 0, 12.0 * math.sin(TAU * 2 * p))})
        b = MB(M)
        b.sphere((0, 0, 0), R_EYE * 1.07, "lid", seg=28, rings=16)
        bmesh.ops.delete(b.bm, geom=[v for v in b.bm.verts if v.co.z < R_EYE * 0.62], context="VERTS")
        # the lid's edge and the eye opening are lined in dark red, like the references
        zmin = min(v.co.z for v in b.bm.verts)
        rim = max(math.hypot(v.co.x, v.co.y) for v in b.bm.verts if v.co.z < zmin + 1e-5)
        b.torus((0, 0, zmin), rim, 0.004, "liner", seg=32, sides=6, axis="Z")     # the lash line, right on the lid's edge
        lid = b.obj(f"Zuzu_Lid_{side}", fish, loc=pos, rot=(-4, s * 13, -s * EYE_YAW))

        def blink(p):
            k = 0.0
            for c in (0.31, 0.78):          # two slow grumpy blinks per loop
                d = abs(p - c) * 192.0
                if d < 5.0:
                    k = max(k, 1.0 - d / 5.0)
            return {"rot": (-72.0 * k, 0, 0)}
        anim.add(lid, blink)

    # ---- the swim: a wave runs down his body into the tail; the side fins paddle
    for name, amp, lag in (("Spine", 5.0, 0.0), ("Tail1", 11.0, 0.7), ("Tail2", 17.0, 1.4), ("Tail3", 24.0, 2.2)):
        pb = rig_ob.pose.bones[name]
        turn = bone_turn(rig_ob, name, (0, 0, 1))
        anim.add(pb, lambda p, turn=turn, amp=amp, lag=lag: {"quat": turn(amp * math.sin(TAU * 12 * p - lag))})
    for name, s in (("PecR", 1), ("PecL", -1)):
        pb = rig_ob.pose.bones[name]
        turn = bone_turn(rig_ob, name, (0, 1, 0))
        anim.add(pb, lambda p, turn=turn, s=s: {"quat": turn(s * (28.0 * math.sin(TAU * 16 * p + (0 if s > 0 else 1.6)) - 8.0))})

    # ---- where he goes: a lazy figure-eight around the bowl, facing where he swims, banking into the turns
    def heading(p):
        d = fish_path((p + 0.004) % 1.0) - fish_path((p - 0.004) % 1.0)
        return math.atan2(-d.x, d.y), d

    unwrap = {"last": None, "off": 0.0}

    def swim(p):
        yaw, d = heading(p)
        if unwrap["last"] is not None:      # keep the yaw continuous so the keys never spin the long way round
            while yaw + unwrap["off"] - unwrap["last"] > math.pi:
                unwrap["off"] -= TAU
            while yaw + unwrap["off"] - unwrap["last"] < -math.pi:
                unwrap["off"] += TAU
        yaw += unwrap["off"]
        unwrap["last"] = yaw
        y2, _ = heading((p + 0.01) % 1.0)
        turn = math.atan2(math.sin(y2 - yaw), math.cos(y2 - yaw))
        pitch = math.degrees(math.atan2(d.z, math.hypot(d.x, d.y)))
        sway = -3.0 * math.sin(TAU * 12 * p + 0.4)          # the head sways a little against the tail
        return {"loc": tuple(fish_path(p)), "rot": (pitch, max(-25.0, min(25.0, -math.degrees(turn) * 6.0)), math.degrees(yaw) + sway)}
    anim.add(fish, swim)
    return fish
