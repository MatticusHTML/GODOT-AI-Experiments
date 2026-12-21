"""Zuzu the goldfish, version 5: the game model (2026-12-21).

zuzu_sculpt.py makes the clay. Here it becomes a game character, the usual artist way:
  high-poly sculpt with carved scales and painted skin -> light game mesh -> bake color, roughness and normals onto it,
then a skeleton (body wave, tail lobes, top fin, side fins, brows, mouth), eyeballs, blinking lids and the idle swim.

Nodes the game drives: Zuzu_Eye_L / Zuzu_Eye_R (the eyeballs: ShipFX turns them toward whatever is going on).
"""
import math, os, bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix, Quaternion
import ab_kit
from ab_kit import MB, empty, TAU, hexcol, principled, textured_material
import zuzu_sculpt as zs

TEX = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "tex")
VOX = 0.0045 if os.environ.get("ZUZU_QUICK") else 0.003          # ZUZU_QUICK=1: a rough sculpt in a third of the time, for trying things
TRIS = 30000
SIZE = 2048


def fish_path(p):
    """Where Zuzu is in the bowl (0..1 around his 8 second loop): a lazy figure-eight with a slow bob."""
    t = TAU * p
    return Vector((0.20 * math.sin(t), 0.13 * math.sin(2 * t), 0.030 * math.sin(2 * t + 0.8) + 0.13))


# ----------------------------------------------------------------------------------------------- sculpt -> game mesh
def _mesh(name, pts, quads):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(pts))
    me.vertices.foreach_set("co", pts.astype(np.float32).ravel())
    me.loops.add(len(quads) * 4)
    me.loops.foreach_set("vertex_index", quads.astype(np.int32).ravel())
    me.polygons.add(len(quads))
    me.polygons.foreach_set("loop_start", np.arange(len(quads), dtype=np.int32) * 4)
    me.update(calc_edges=True)
    me.validate()
    me.shade_smooth()
    ob = bpy.data.objects.new(name, me)
    ab_kit.scene.collection.objects.link(ob)
    return ob


def _apply(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old = ob.data
    ob.data = me
    bpy.data.meshes.remove(old)
    return me


def _coords(me):
    P = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", P)
    return P.reshape(-1, 3).astype(float)


def _only(*obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[-1]


def sculpted_body():
    """Returns the game mesh with Zuzu's baked skin material."""
    pts, quads, G = zs.clay_mesh(VOX)
    field = zs.Field(G, VOX)
    pts = zs.settle(pts, field)
    low = _mesh("Zuzu_Body", pts, quads)
    high = _mesh("Zuzu_High", pts, quads)
    # the detailed sculpt: finer mesh, scales carved in, skin painted
    m = high.modifiers.new("fine", "SUBSURF")
    m.levels = m.render_levels = 1
    me = _apply(high)
    P2, col, rough = zs.finish(zs.settle(_coords(me), field), field)
    me.vertices.foreach_set("co", P2.astype(np.float32).ravel())
    me.update()
    lin = np.where(col <= 0.04045, col / 12.92, ((col + 0.055) / 1.055) ** 2.4)
    for nm, data in (("Skin", lin), ("Rough", np.repeat(rough[:, None], 3, 1))):
        ca = me.color_attributes.new(nm, "FLOAT_COLOR", "POINT")
        ca.data.foreach_set("color", np.concatenate([data, np.ones((len(data), 1))], 1).astype(np.float32).ravel())
    print("STATS sculpt points", len(me.vertices))
    # the game mesh
    d = low.modifiers.new("light", "DECIMATE")
    d.ratio = TRIS / (2 * len(quads))
    lme = _apply(low)
    lme.shade_smooth()
    lme.uv_layers.new(name="UVMap")
    _only(low)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(48), island_margin=0.004, area_weight=0.3, correct_aspect=True, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    # bake the sculpt onto it
    ab_kit.setup_cycles(1)
    hm = bpy.data.materials.new("Zuzu_HighPaint")
    hm.use_nodes = True
    nt = hm.node_tree
    pb = principled(hm)
    pb.inputs["Base Color"].default_value = (0, 0, 0, 1)
    att = nt.nodes.new("ShaderNodeVertexColor")
    nt.links.new(att.outputs["Color"], pb.inputs["Emission Color"])
    pb.inputs["Emission Strength"].default_value = 1.0
    me.materials.clear()
    me.materials.append(hm)
    lm = bpy.data.materials.new("Zuzu_BakeTo")
    lm.use_nodes = True
    node = lm.node_tree.nodes.new("ShaderNodeTexImage")
    lm.node_tree.nodes.active = node
    lme.materials.append(lm)
    bk = ab_kit.scene.render.bake
    bk.use_selected_to_active, bk.cage_extrusion, bk.max_ray_distance, bk.margin = True, 0.006, 0.013, 12
    _only(high, low)
    imgs = {}
    for key, kind in (("color", "EMIT"), ("rough", "EMIT"), ("normal", "NORMAL")):
        img = bpy.data.images.new(f"Zuzu_{key}", SIZE, SIZE, alpha=False, is_data=key != "color")
        node.image = img
        att.layer_name = "Rough" if key == "rough" else "Skin"
        bpy.ops.object.bake(type=kind)
        img.filepath_raw = os.path.join(TEX, f"zuzu_v5_{key}.png")
        img.file_format = "PNG"
        img.save()
        img.source = "FILE"
        img.reload()
        imgs[key] = img
        print("BAKED", key)
    bk.use_selected_to_active = False
    mat = textured_material("Zuzu_Skin", imgs)
    glow(mat, 0.10)
    soft_skin(mat)
    lme.materials.clear()
    lme.materials.append(mat)
    hme = high.data
    bpy.data.objects.remove(high)
    bpy.data.meshes.remove(hme)
    return low


def glow(mat, k):
    """A little light of its own from the color image, so he never goes muddy in the shade."""
    b = principled(mat)
    tex = next(l.from_node for l in b.inputs["Base Color"].links)
    mat.node_tree.links.new(tex.outputs["Color"], b.inputs["Emission Color"])
    b.inputs["Emission Strength"].default_value = k


def soft_skin(mat):
    b = principled(mat)
    b.inputs["Subsurface Weight"].default_value = 0.2
    b.inputs["Subsurface Scale"].default_value = 0.03
    b.inputs["Subsurface Radius"].default_value = (1.0, 0.35, 0.12)


def _image(name, px):
    n = px.shape[0]
    img = bpy.data.images.new(name, n, n, alpha=True)
    img.pixels.foreach_set(px.astype(np.float32).ravel())
    img.filepath_raw = os.path.join(TEX, f"{name}.png")
    img.file_format = "PNG"
    img.save()
    img.source = "FILE"
    img.reload()
    return img


def eye_image():
    """The eye: warm white, a big green iris with drawn fibers (lighter at the bottom), round pupil, two sparkles."""
    n = 1024
    yy, xx = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
    r = np.hypot(xx, yy)
    a = np.arctan2(yy, xx)
    col = np.ones((n, n, 4))
    hx = zs.hx
    col[..., :3] = hx("#fbfaf4")

    def lay(m, c):
        m = np.clip(m, 0, 1)[..., None]
        col[..., :3] = col[..., :3] * (1 - m) + (hx(c) if isinstance(c, str) else c) * m
    soft = lambda rad, w: np.clip((rad - r) / w + 0.5, 0, 1)
    lay(zs.sstep(0.66, 1.0, r) * 0.30, "#e9b9a0")                         # the white warms up toward the lids
    IR, PU = 0.61, 0.32
    lay(np.clip(1 - np.abs(r - IR) / 0.07, 0, 1) * 0.35, "#8fae8c")        # soft edge around the iris
    t = np.clip((r - PU) / (IR - PU), 0, 1)
    low = np.clip(0.5 - yy / (2 * IR), 0, 1)
    iris = hx("#0f8f3c") * (1 - low[..., None]) + hx("#6be23c") * low[..., None]
    fib = 0.5 + 0.22 * np.sin(a * 37 + 1.5 * np.sin(a * 9)) + 0.16 * np.sin(a * 71 + 2) + 0.12 * np.sin(a * 23 + 4 * t)
    iris = iris * (1 + 0.34 * (fib - 0.5) * np.sin(np.pi * np.clip(t * 1.05, 0, 1)))[..., None]
    lay(soft(IR, 0.012), iris)
    lay(soft(IR, 0.012) * np.exp(-((r - PU - 0.055) / 0.045) ** 2) * 0.55 * (0.6 + 0.8 * fib), "#c9f55a")   # bright ring by the pupil
    lay(soft(IR, 0.012) * zs.sstep(IR - 0.13, IR, r) * 0.85, "#0a4a22")      # dark outer ring
    lay(soft(IR, 0.012) * zs.sstep(0.02, 0.62, yy) * 0.45, "#06361c")       # shade from the brow
    lay(soft(PU, 0.016), "#07090a")
    spot = lambda x, y, rad, k: lay(np.clip((rad - np.hypot(xx - x, yy - y)) / 0.014 + 0.5, 0, 1) * k, "#ffffff")
    spot(-0.205, 0.225, 0.125, 1.0)
    spot(0.20, -0.235, 0.058, 0.92)
    return _image("zuzu_eye_v5", np.clip(col, 0, 1))


def shade_image():
    """The soft shadow the lids throw on the eye (a see-through layer just in front of the eyeball)."""
    n = 256
    qu, qr = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
    qu, qr = qu * zs.R_EYE, qr * zs.R_EYE
    up, lo = zs.lid_lines(qr)
    rr = np.hypot(qr, qu)
    side = np.minimum(qu - lo, 0.1165 - rr)
    k = 0.62 * np.exp(-np.clip(np.minimum(up - qu, 0.1165 - rr + 0.01), 0, 1) / 0.017) + 0.30 * np.exp(-np.clip(side, 0, 1) / 0.009)
    px = np.empty((n, n, 4))
    px[..., :3] = zs.hx("#4a140c")
    px[..., 3] = np.clip(k, 0, 0.8)
    return _image("zuzu_eyeshade_v5", px)


def flat_mat(name, color, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = principled(m)
    b.inputs["Base Color"].default_value = hexcol(color)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Emission Color"].default_value = hexcol(color)
    b.inputs["Emission Strength"].default_value = 0.10
    return m


# ----------------------------------------------------------------------------------------------- the rig
BONES = [  # name, head, tail, parent
    ("Head", (0, 0.30, 0.0), (0, 0.05, 0.0), None),
    ("Spine", (0, 0.05, 0.0), (0, -0.13, 0.0), "Head"),
    ("Tail1", (0, -0.13, 0.0), (0, -0.28, 0.01), "Spine"),
    ("Tail2", (0, -0.28, 0.01), (0, -0.40, 0.014), "Tail1"),
    ("Tail3", (0, -0.40, 0.014), (0, -0.52, 0.014), "Tail2"),
    ("LobeUp", (0, -0.47, 0.13), (0, -0.70, 0.36), "Tail3"),
    ("LobeLo", (0, -0.45, -0.09), (0, -0.57, -0.29), "Tail3"),
    ("Dorsal1", (0, -0.03, 0.26), (0, -0.07, 0.37), "Spine"),
    ("Dorsal2", (0, -0.07, 0.37), (0, -0.17, 0.50), "Dorsal1"),
    ("Mouth", (0, 0.25, -0.115), (0, 0.33, -0.115), "Head"),
    ("BrowR", (0.13, 0.24, 0.16), (0.13, 0.33, 0.16), "Head"),
    ("BrowL", (-0.13, 0.24, 0.16), (-0.13, 0.33, 0.16), "Head"),
    ("PecR", tuple(zs.PEC_O), tuple(zs.PEC_O + 0.2 * zs.PEC_A), "Head"),
    ("PecL", tuple(zs.PEC_O * (-1, 1, 1)), tuple((zs.PEC_O + 0.2 * zs.PEC_A) * (-1, 1, 1)), "Head"),
]
SPINE = ["Head", "Spine", "Tail1", "Tail2", "Tail3"]
JOINTS = [0.05, -0.13, -0.28, -0.40]


def weights(P):
    """How much each bone holds each point: smooth everywhere, so nothing creases when he moves."""
    x, y, z = P.T
    ax = np.abs(x)
    s = [zs.sstep(j + w, j - w, y) for j, w in zip(JOINTS, (0.10, 0.09, 0.075, 0.06))]
    W = {}
    rest = np.ones(len(P))
    chain = [rest] + s + [np.zeros(len(P))]
    for i, nm in enumerate(SPINE):
        W[nm] = np.clip(chain[i] - chain[i + 1], 0, 1)

    def take(nm, k):
        for o in W:
            W[o] = W[o] * (1 - k)
        W[nm] = k
    take("LobeUp", zs.sstep(-0.40, -0.62, y) * zs.sstep(0.0, 0.17, z))
    take("LobeLo", zs.sstep(-0.40, -0.56, y) * zs.sstep(0.03, -0.14, z))
    f = zs.fin_fields(x, y, z)
    ondorsal = zs.sstep(0.02, 0.0, f["dorsal"])
    take("Dorsal1", ondorsal * zs.sstep(0.25, 0.36, z))
    take("Dorsal2", ondorsal * zs.sstep(0.35, 0.49, z))
    take("Mouth", 0.9 * np.exp(-((ax / 0.085) ** 2 + ((y - 0.31) / 0.06) ** 2 + ((z + 0.118) / 0.042) ** 2) ** 1.5))
    b = 0.9 * np.exp(-(((ax - 0.13) / 0.095) ** 2 + ((y - 0.31) / 0.10) ** 2 + ((z - 0.172) / 0.045) ** 2) ** 1.5)
    take("BrowR", b * zs.sstep(-0.015, 0.03, x))
    take("BrowL", b * zs.sstep(0.015, -0.03, x))
    a = (ax - zs.PEC_O[0]) * zs.PEC_A[0] + (y - zs.PEC_O[1]) * zs.PEC_A[1] + (z - zs.PEC_O[2]) * zs.PEC_A[2]
    k = zs.sstep(0.03, 0.0, f["pec"]) * zs.sstep(0.0, 0.065, a)
    take("PecR", k * (x > 0))
    take("PecL", k * (x < 0))
    # a game skeleton allows four bones per point
    names = list(W)
    M = np.stack([W[n] for n in names], 1)
    cut = np.sort(M, 1)[:, -4][:, None]
    M = np.where(M >= cut, M, 0)
    return names, M / M.sum(1, keepdims=True)


def rig(fish, body):
    arm = bpy.data.armatures.new("Zuzu_Rig")
    ob = bpy.data.objects.new("Zuzu_Rig", arm)
    ab_kit.scene.collection.objects.link(ob)
    ob.parent = fish
    _only(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, par in BONES:
        eb = arm.edit_bones.new(name)
        eb.head, eb.tail = head, tail
        if par:
            eb.parent = arm.edit_bones[par]
    bpy.ops.object.mode_set(mode="OBJECT")
    names, M = weights(_coords(body.data))
    for k, nm in enumerate(names):
        g = body.vertex_groups.new(name=nm)
        for i in np.nonzero(M[:, k] > 0.002)[0]:
            g.add([int(i)], float(M[i, k]), "REPLACE")
    body.parent = ob
    body.modifiers.new("Armature", "ARMATURE").object = ob
    return ob


def turner(rig_ob, name):
    """angle(axis in the fish's own space, degrees)... -> quaternion for a pose bone."""
    inv = rig_ob.data.bones[name].matrix_local.to_3x3().inverted()

    def f(*turns):
        q = Quaternion()
        for axis, deg in turns:
            q = Quaternion((inv @ Vector(axis)).normalized(), math.radians(deg)) @ q
        return q
    return f


# ----------------------------------------------------------------------------------------------- timing
def bump(p, at, width):
    """0..1..0 around moment `at` of the loop (wraps around)."""
    d = abs((p - at + 0.5) % 1.0 - 0.5) / width
    return 0.0 if d >= 1 else (1 - d * d) ** 2


def beat(p):
    """The tail beat: a few strong strokes, then a glide, twice per loop (nobody swims like a metronome)."""
    phase = TAU * 10 * p + 1.1 * math.sin(TAU * 2 * p)
    power = 0.62 + 0.38 * math.cos(TAU * 2 * p)
    return phase, power


def heading(p):
    d = fish_path((p + 0.004) % 1.0) - fish_path((p - 0.004) % 1.0)
    return math.atan2(-d.x, d.y), d


def turning(p):
    """How hard he is turning: degrees of heading per 1% of the loop, smoothed (+ = to his left)."""
    s = 0.0
    for k in range(-3, 4):
        a, b = heading((p + k * 0.008 - 0.005) % 1.0)[0], heading((p + k * 0.008 + 0.005) % 1.0)[0]
        s += math.degrees(math.atan2(math.sin(b - a), math.cos(b - a)))
    return max(-14.0, min(14.0, s / 7))


BLINKS = (0.07, 0.40, 0.435, 0.76)          # one of them is a double blink
SQUINTS = ((0.22, 0.10), (0.60, 0.09))       # moments he narrows his eyes at something


# ----------------------------------------------------------------------------------------------- the fish
def build_zuzu(root, anim):
    fish = empty("Zuzu", (0, 0, 0), root)
    body = sculpted_body()
    rig_ob = rig(fish, body)
    eye_mat = textured_material("Zuzu_EyePaint", {"color": eye_image()})
    principled(eye_mat).inputs["Roughness"].default_value = 0.12
    glow(eye_mat, 0.30)
    shade_mat = textured_material("Zuzu_EyeShade", {"color": shade_image()}, alpha_img=True)
    principled(shade_mat).inputs["Roughness"].default_value = 1.0
    M = {"eye": eye_mat, "shade": shade_mat, "lid": flat_mat("Zuzu_LidSkin", "#ffa62f", 0.46), "lash": flat_mat("Zuzu_Lash", "#8e2a18", 0.4)}
    for m in (eye_mat, shade_mat):
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE":
                n.extension = "EXTEND"

    def ball(key, radius, name, parent, mirror=1, keep=None, **kw):
        b = MB(M)
        b.sphere((0, 0, 0), radius, key, seg=48, rings=28, rot=(90, 0, 0))
        if keep:
            bmesh.ops.delete(b.bm, geom=[v for v in b.bm.verts if not keep(v.co)], context="VERTS")
        lay = b.bm.loops.layers.uv.get("UVMap") or b.bm.loops.layers.uv.new("UVMap")
        for f in b.bm.faces:
            for l in f.loops:
                c = l.vert.co
                front = c.y > -0.2 * radius
                l[lay].uv = (0.5 + mirror * c.x / (2 * radius), 0.5 + c.z / (2 * radius)) if front else (0.03, 0.5)
        return b.obj(name, parent, **kw)

    slope = math.degrees(math.atan(zs.UPPER[1]))
    for s, side in ((1, "R"), (-1, "L")):
        pos = Vector((s * zs.EYE[0], zs.EYE[1], zs.EYE[2]))
        aim_ob = empty(f"Zuzu_EyeAim_{side}", pos, fish)
        ball("eye", zs.R_EYE, f"Zuzu_Eye_{side}", aim_ob)
        anim.add(aim_ob, lambda p: {"rot": (4.0 * math.sin(TAU * 3 * p + 0.4), 0, 10.0 * math.sin(TAU * 2 * p))})
        # the lids' shadow on the eye (named so the game leaves its material alone)
        ball("shade", zs.R_EYE * 1.005, f"ZuzuShade_{side}", fish, mirror=s, keep=lambda c: c.y > 0.02, loc=pos, rot=(0, 0, -s * zs.EYE_YAW))
        # the blinking lid: a half dome that hides up inside the brow and rolls down over the eye
        hinge = empty(f"Zuzu_LidHinge_{side}", pos, fish, rot=(0, -s * slope, -s * zs.EYE_YAW))
        b = MB(M)
        b.sphere((0, 0, 0), zs.LID_R, "lid", seg=40, rings=24)
        bmesh.ops.delete(b.bm, geom=[v for v in b.bm.verts if v.co.z < -1e-4], context="VERTS")
        b.torus((0, 0, 0.0012), zs.LID_R - 0.0004, 0.0024, "lash", seg=48, sides=6, axis="Z")
        lid = b.obj(f"Zuzu_Lid_{side}", hinge)

        def lid_angle(p):
            shut = max(bump(p, c, 0.017) for c in BLINKS)
            narrow = 15.0 * max(bump(p, c, w) ** 0.6 for c, w in SQUINTS)
            return {"rot": ((48.0 - narrow) * (1 - shut) - 70.0 * shut, 0, 0)}
        anim.add(lid, lid_angle)

    # ---- the swim: a wave runs down his body into the tail, and he bends into his turns
    pose = rig_ob.pose.bones
    Z, Y, X = (0, 0, 1), (0, 1, 0), (1, 0, 0)

    def wave(name, amp, lag, steer, extra=None):
        t = turner(rig_ob, name)

        def f(p):
            ph, pw = beat(p)
            turns = [(Z, amp * pw * math.sin(ph - lag) - steer * turning(p))]
            if extra:
                turns += extra(p, ph, pw)
            return {"quat": t(*turns)}
        anim.add(pose[name], f)
    wave("Spine", 4.0, 0.0, 0.35)
    wave("Tail1", 7.5, 0.6, 0.5)
    wave("Tail2", 11.0, 1.25, 0.5)
    wave("Tail3", 11.0, 1.9, 0.3)
    # the lobes trail behind the stroke, the lower one a touch later, and twist a little
    wave("LobeUp", 9.0, 2.5, 0.1, lambda p, ph, pw: [(Y, 3.0 * pw * math.sin(ph - 3.1)), (X, 3.0 * math.sin(TAU * 2 * p))])
    wave("LobeLo", 8.5, 2.7, 0.1, lambda p, ph, pw: [(Y, -3.0 * pw * math.sin(ph - 3.3)), (X, -3.0 * math.sin(TAU * 2 * p))])
    for name, amp, lag in (("Dorsal1", 3.5, 1.0), ("Dorsal2", 7.0, 1.9)):
        t = turner(rig_ob, name)
        anim.add(pose[name], lambda p, t=t, amp=amp, lag=lag: {
            "quat": t((Y, amp * beat(p)[1] * math.sin(beat(p)[0] - lag) + 0.5 * amp / 3.5 * turning(p)))})
    for name, s in (("PecR", 1), ("PecL", -1)):
        t = turner(rig_ob, name)

        def paddle(p, t=t, s=s):
            ph = TAU * 8 * p + (0.0 if s > 0 else 0.9)
            k = 1.25 - 0.55 * beat(p)[1]          # they work hardest while the tail glides
            return {"quat": t((Y, s * (-15.0 * k * math.sin(ph) + 6.0)), (Z, s * 11.0 * k * math.sin(ph - 1.1)))}
        anim.add(pose[name], paddle)

    # ---- the face: he breathes, scowls when he squints, and his brows bounce when he blinks
    anim.add(pose["Mouth"], lambda p: {"scale": (1.0 - 0.05 * math.sin(TAU * 8 * p), 1.0 + 0.05 * math.sin(TAU * 8 * p),
                                                  1.0 + 0.10 * math.sin(TAU * 8 * p) + 0.12 * bump(p, 0.90, 0.05))})
    for name, s in (("BrowR", 1), ("BrowL", -1)):
        t = turner(rig_ob, name)
        inv = rig_ob.data.bones[name].matrix_local.to_3x3().inverted()

        def brow(p, t=t, s=s, inv=inv):
            scowl = max(bump(p, c, w) ** 0.6 for c, w in SQUINTS)
            blink = max(bump(p, c, 0.022) for c in BLINKS)
            lift = bump(p, 0.90 if s > 0 else 0.905, 0.07)      # one curious look per loop, one brow higher
            up = 0.010 * lift * (1.0 if s > 0 else 0.45) - 0.007 * scowl - 0.005 * blink
            return {"loc": tuple(inv @ Vector((0, 0, up))), "quat": t((Y, s * (-4.0 * scowl + 5.0 * lift)))}
        anim.add(pose[name], brow)

    # ---- where he goes: a lazy figure-eight around the bowl, facing where he swims, leaning into the turns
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
        ph, pw = beat(p)
        pitch = math.degrees(math.atan2(d.z, math.hypot(d.x, d.y)))
        return {"loc": tuple(fish_path(p)), "rot": (max(-12.0, min(12.0, 0.6 * pitch)), -1.3 * turning(p), math.degrees(yaw) - 3.0 * pw * math.sin(ph + 0.5))}
    anim.add(fish, swim)
    return fish
