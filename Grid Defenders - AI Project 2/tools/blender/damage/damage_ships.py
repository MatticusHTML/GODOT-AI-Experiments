"""Damaged versions of the hero ships, made from the finished models in assets/ships3d.

  blender -b --factory-startup --python damage_ships.py -- --ship rhys|pixel|zuzu|typo --stage 1|2|3 --game <game folder> --out <folder> [--size 1024]

Stage 1 = 75 to 50 health (scuffed), 2 = 50 to 25 (torn), 3 = under 25 (barely flying).
Each ship has a list of hits. A hit grows from stage to stage, so the ship keeps its old wounds as it gets worse:
  tear = radius of the hole torn in the hull at stages 1, 2, 3   soot = radius of the burn around it
What comes out is <ship>_dmg<stage>.glb with only what changed: the torn hull under its old name (the game swaps the mesh),
the damaged paint, and extra parts named DMG_* (machinery inside the holes, torn rims, loose cables, bandages) plus
empties Smoke_*, Spark_*, Fire_* where the game puts its effects.
Blender axes: forward is +Y, up is +Z, the camera in the game sits behind (-Y) and above.
"""
import bpy, bmesh, sys, os, math, random, addon_utils
from mathutils import Vector, noise, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
def arg(f, d=None): return argv[argv.index(f) + 1] if f in argv else d
SHIP, STAGE = arg("--ship"), int(arg("--stage"))
GAME, OUT, SIZE = arg("--game"), arg("--out"), int(arg("--size", "1024"))
HERE = os.path.dirname(os.path.abspath(__file__))
AI = os.path.join(os.path.dirname(HERE), "ai_images")
S = STAGE - 1
random.seed(7)

# pos (Blender world), tear radii, soot radii, gone = the piece is missing altogether (a wingtip, a fin)
def H(pos, tear, soot, gone=False): return dict(pos=Vector(pos), tear=tear[S], soot=soot[S] * (1.3 if S == 0 else 1.0), gone=gone)
SHIPS = {
    "rhys": dict(hull=["Body"], wear=(0.30, 0.42, 0.60), thick=0.035, flat=False, hits=[
        H((-0.95, -1.05, 0.0), (0.13, 0.22, 0.33), (0.40, 0.65, 0.95)),
        H((0.28, -1.75, 0.45), (0.09, 0.17, 0.27), (0.38, 0.60, 0.90)),
        H((-0.32, -0.35, 0.10), (0.0, 0.10, 0.17), (0.18, 0.36, 0.55)),
        H((1.62, -1.65, -0.1), (0.10, 0.34, 0.78), (0.35, 0.65, 1.15), True),
        H((0.0, -1.75, 0.92), (0.0, 0.24, 0.42), (0.20, 0.45, 0.65), True),
        H((0.06, 1.9, 0.08), (0.0, 0.0, 0.07), (0.25, 0.50, 0.85)),
        H((0.30, 0.55, 0.05), (0.0, 0.07, 0.12), (0.12, 0.30, 0.42)),
    ]),
    "pixel": dict(hull=["Body"], wear=(0.28, 0.40, 0.56), thick=0.045, flat=False, hits=[
        H((0.42, -0.66, 0.66), (0.14, 0.24, 0.36), (0.42, 0.65, 0.95)),
        H((-0.38, -0.78, -0.28), (0.0, 0.17, 0.27), (0.25, 0.45, 0.70)),
        H((0.52, 0.72, 0.56), (0.0, 0.10, 0.17), (0.20, 0.34, 0.50)),
        H((1.10, -0.15, -0.45), (0.07, 0.17, 0.25), (0.30, 0.45, 0.65)),
        H((-1.05, -0.05, 0.86), (0.0, 0.12, 0.25), (0.22, 0.40, 0.75)),
        H((-0.72, 0.25, 0.05), (0.06, 0.16, 0.28), (0.26, 0.45, 0.70)),
        H((-0.15, 0.1, 0.78), (0.0, 0.0, 0.18), (0.0, 0.25, 0.50)),
    ]),
    "zuzu": dict(hull=["Band", "FrontCollar", "RearCollar", "Pods_Fins"], wear=(0.26, 0.38, 0.52), thick=0.02, flat=False, hits=[
        H((0.76, -0.45, 0.05), (0.05, 0.11, 0.17), (0.28, 0.42, 0.62)),
        H((-0.70, -0.80, 0.10), (0.0, 0.10, 0.16), (0.25, 0.40, 0.62)),
        H((-0.10, -0.75, 1.10), (0.0, 0.16, 0.30), (0.20, 0.38, 0.60), True),
        H((0.25, 0.50, 0.66), (0.0, 0.07, 0.13), (0.18, 0.32, 0.50)),
        H((0.48, -1.0, -0.62), (0.0, 0.0, 0.0), (0.22, 0.50, 0.80)),
        H((-0.50, 1.35, 0.55), (0.0, 0.0, 0.0), (0.22, 0.42, 0.62)),
        H((-0.55, -1.5, 0.62), (0.0, 0.0, 0.0), (0.0, 0.30, 0.55)),
        H((0.10, 0.10, -0.76), (0.0, 0.0, 0.0), (0.0, 0.25, 0.40)),
    ]),
    # Typo's white paint comes off and the black glass Null fighter underneath shows again. "spare": the painted
    # dandelions (x, y, z, radius) never get a scratch.
    "typo": dict(hull=["Body"], wear=(0.34, 0.52, 0.80), thick=0.03, flat=False, under=(0.010, 0.012, 0.024), spare=[(-1.02, -0.66, 0.03, 0.46), (0.48, -0.62, 0.33, 0.33), (-0.48, -0.62, 0.33, 0.33)], hits=[
        H((-0.24, -1.32, 0.40), (0.09, 0.16, 0.24), (0.34, 0.55, 0.80)),
        H((0.84, -0.50, 0.10), (0.09, 0.18, 0.28), (0.34, 0.52, 0.75)),
        H((2.02, -1.38, -0.13), (0.10, 0.32, 0.60), (0.32, 0.60, 0.95), True),
        H((-0.87, -1.80, 1.16), (0.0, 0.26, 0.50), (0.20, 0.45, 0.70), True),
        H((0.10, 1.62, 0.10), (0.0, 0.05, 0.10), (0.22, 0.42, 0.62)),
        H((-0.42, 0.36, 0.20), (0.0, 0.08, 0.13), (0.16, 0.30, 0.42)),
        H((-1.72, -1.28, -0.08), (0.0, 0.07, 0.13), (0.16, 0.28, 0.40)),
    ]),
}
CFG = SHIPS[SHIP]
HITS = CFG["hits"]

bpy.ops.wm.read_factory_settings(use_empty=True)
addon_utils.enable("cycles", default_set=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.samples = 1
try:
    pr = bpy.context.preferences.addons["cycles"].preferences
    pr.compute_device_type = "OPTIX"; pr.get_devices()
    for d in pr.devices: d.use = True
    sc.cycles.device = "GPU"
except Exception as e:
    print("CPU bake:", e)
bpy.ops.import_scene.gltf(filepath=os.path.join(GAME, "assets", "ships3d", SHIP + ".glb"))
for ob in list(sc.objects):
    if ob.animation_data: ob.animation_data_clear()
sc.frame_set(0)
bpy.context.view_layer.update()
hulls = [bpy.data.objects[n] for n in CFG["hull"]]
paint = hulls[0].material_slots[0].material
painted = [o for o in sc.objects if o.type == "MESH" and any(s.material == paint for s in o.material_slots)]
root = hulls[0]
while root.parent: root = root.parent

# put every hit right on the hull
for h in HITS:
    best = None
    for o in painted:
        inv = o.matrix_world.inverted()
        ok, loc, nrm, _ = o.closest_point_on_mesh(inv @ h["pos"])
        if ok:
            w = o.matrix_world @ loc
            d = (w - h["pos"]).length
            if best is None or d < best[0]: best = (d, w, (o.matrix_world.to_3x3() @ nrm).normalized())
    if not h["gone"]: h["pos"] = best[1]
    h["nrm"] = best[2]
    print("STATS hit moved %.2f" % best[0])


# ---------------------------------------------------------------- the damaged paint, baked onto the old texture layout
def bake_paint():
    nt = paint.node_tree
    N, L = nt.nodes, nt.links
    b = next(n for n in N if n.type == "BSDF_PRINCIPLED")
    def src(key):
        s = b.inputs[key]
        return s.links[0].from_socket if s.links else None
    base, rough, metal, normal, emit = [src(k) for k in ("Base Color", "Roughness", "Metallic", "Normal", "Emission Color")]
    def node(t, **kw):
        n = N.new(t)
        for k, v in kw.items(): setattr(n, k, v)
        return n
    def sock(v, inp):
        if isinstance(v, (int, float)): inp.default_value = v
        elif isinstance(v, tuple): inp.default_value = v if len(inp.default_value) == len(v) else (*v, 1.0)
        else: L.new(v, inp)
    def m(op, a, c=None, d=None, clamp=False):
        n = node("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, v in enumerate((a, c, d)):
            if v is not None: sock(v, n.inputs[i])
        return n.outputs[0]
    def smooth(v, lo, hi):      # 0 at lo, 1 at hi (lo may be the bigger one)
        n = node("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        sock(v, n.inputs["Value"])
        flip = lo > hi
        n.inputs["From Min"].default_value, n.inputs["From Max"].default_value = (hi, lo) if flip else (lo, hi)
        n.inputs["To Min"].default_value, n.inputs["To Max"].default_value = (1, 0) if flip else (0, 1)
        return n.outputs["Result"]
    def mix(f, a, c, blend="MIX"):
        n = node("ShaderNodeMix", data_type="RGBA", blend_type=blend)
        sock(f, n.inputs["Factor"]); 
        ia = [i for i in n.inputs if i.name == "A" and i.type == "RGBA"][0]; ib = [i for i in n.inputs if i.name == "B" and i.type == "RGBA"][0]
        for v, inp in ((a, ia), (c, ib)):
            if isinstance(v, tuple): inp.default_value = (*v[:3], 1.0)
            else: L.new(v, inp)
        return [o for o in n.outputs if o.type == "RGBA"][0]
    pos = node("ShaderNodeNewGeometry").outputs["Position"]
    def nz(scale, detail=5.0, rough_=0.6, stretch=None):
        v = pos
        if stretch:
            mp = node("ShaderNodeMapping"); L.new(pos, mp.inputs["Vector"]); mp.inputs["Scale"].default_value = stretch
            mp.inputs["Rotation"].default_value = (0.0, 0.0, 0.18); v = mp.outputs[0]
        n = node("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail; n.inputs["Roughness"].default_value = rough_
        L.new(v, n.inputs["Vector"]); return n.outputs[0]
    def box_tex(name, scale):
        im = bpy.data.images.load(os.path.join(AI, name + ".png"), check_existing=True)
        mp = node("ShaderNodeMapping"); L.new(pos, mp.inputs["Vector"]); mp.inputs["Scale"].default_value = (scale,) * 3
        n = node("ShaderNodeTexImage", image=im, projection="BOX", projection_blend=0.2); L.new(mp.outputs[0], n.inputs[0]); return n.outputs["Color"]
    ragged = m("SUBTRACT", nz(5.0, 6.0, 0.7), 0.5)
    fine = nz(16.0, 5.0, 0.65)
    burn, bare, ember = None, None, None
    for h in HITS:
        dn = node("ShaderNodeVectorMath", operation="DISTANCE"); L.new(pos, dn.inputs[0]); dn.inputs[1].default_value = h["pos"]
        d = dn.outputs["Value"]
        if h["soot"] > 0:
            w = m("MULTIPLY_ADD", ragged, h["soot"] * 1.5, d)
            s = smooth(w, h["soot"], h["soot"] * 0.25)
            burn = s if burn is None else m("MAXIMUM", burn, s)
        r = max(h["tear"], h["soot"] * 0.22)
        if r > 0:
            w = m("MULTIPLY_ADD", ragged, r * 1.6, d)
            s = smooth(w, r * 1.9, r * 1.45)
            bare = s if bare is None else m("MAXIMUM", bare, s)
        if h["tear"] > 0 and STAGE >= 2:
            w = m("MULTIPLY_ADD", ragged, h["tear"] * 0.7, d)
            s = smooth(w, h["tear"] * (1.16 if STAGE == 2 else 1.24), h["tear"] * 1.0)
            ember = s if ember is None else m("MAXIMUM", ember, s)
    # long scrapes along the flight direction, in patches, plus chipped paint
    wear = CFG["wear"][S]
    scr = smooth(nz(1.0, 7.0, 0.72, (26.0, 1.6, 26.0)), 0.66 - 0.10 * wear, 0.70 - 0.10 * wear)
    patch = smooth(nz(1.7, 3.0), 0.60 - 0.28 * wear, 0.70 - 0.22 * wear)
    chips = smooth(m("MULTIPLY_ADD", fine, 0.5, m("MULTIPLY", nz(2.6, 4.0), 0.5)), 0.63 - 0.10 * wear, 0.645 - 0.10 * wear)
    worn = m("MAXIMUM", m("MULTIPLY", scr, patch), chips)
    if CFG.get("under"): worn = m("MAXIMUM", worn, smooth(nz(2.3, 7.0, 0.68), 0.64 - 0.15 * wear, 0.65 - 0.15 * wear))      # whole flakes of paint
    near = bare                                   # bare metal right at a wound
    bare = m("MAXIMUM", bare, m("MULTIPLY", worn, 0.9))
    metal_tex = box_tex("burnt", 0.85)
    if CFG.get("under"): metal_tex = mix(smooth(near, 0.75, 1.0), mix(smooth(nz(3.0, 2.0), 0.4, 0.6), CFG["under"], tuple(c * 2.6 for c in CFG["under"])), metal_tex)
    for x_, y_, z_, r_ in CFG.get("spare", []):
        dn = node("ShaderNodeVectorMath", operation="DISTANCE"); L.new(pos, dn.inputs[0]); dn.inputs[1].default_value = (x_, y_, z_)
        keep = smooth(dn.outputs["Value"], r_ * 0.86, r_ * 1.12)
        bare, burn = m("MULTIPLY", bare, keep), m("MULTIPLY", burn, m("MULTIPLY_ADD", keep, 0.8, 0.2))
    grime = smooth(nz(2.2, 7.0, 0.65), 0.40, 0.80)
    col = mix(m("MULTIPLY", grime, 0.25 + 0.5 * wear), base, mix(1.0, base, (0.34, 0.31, 0.30), "MULTIPLY"))
    col = mix(bare, col, metal_tex)
    soot = m("MULTIPLY", burn, m("MULTIPLY_ADD", fine, 0.5, 0.62), clamp=True)
    col = mix(m("MULTIPLY", soot, 0.93), col, (0.012, 0.011, 0.013))
    rgh = m("MULTIPLY_ADD", soot, 0.35, m("MULTIPLY_ADD", bare, -0.05, rough if rough else 0.5), clamp=True)
    met = m("MULTIPLY", m("MAXIMUM", metal if metal else 0.0, m("MULTIPLY", bare, 0.75)), m("SUBTRACT", 1.0, m("MULTIPLY", soot, 0.8)))
    em = (0.0, 0.0, 0.0)
    if emit: em = emit
    if ember:
        k = m("MULTIPLY", ember, smooth(fine, 0.46, 0.66))
        glow = mix(k, (0, 0, 0), (1.0, 0.20, 0.025))
        em = mix(1.0, em, glow, "ADD") if emit else glow
    bump = node("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.55; bump.inputs["Distance"].default_value = 0.02
    L.new(m("SUBTRACT", 1.0, m("ADD", m("MULTIPLY", bare, 0.8), m("MULTIPLY", soot, m("MULTIPLY", fine, 0.6)))), bump.inputs["Height"])
    if normal: L.new(normal, bump.inputs["Normal"])

    out = next(n for n in N if n.type == "OUTPUT_MATERIAL")
    em_node = node("ShaderNodeEmission")
    imgs = {}
    sc.render.bake.margin = 8
    bpy.ops.object.select_all(action="DESELECT")
    for o in painted: o.select_set(True); o.hide_render = False
    bpy.context.view_layer.objects.active = painted[0]
    target = node("ShaderNodeTexImage"); N.active = target
    for k, v in (("color", col), ("rough", rgh), ("metal", met), ("emit", em), ("normal", None)):
        if k == "emit" and not ember and not emit: continue
        im = bpy.data.images.new(f"{SHIP}_dmg{STAGE}_{k}", SIZE, SIZE, alpha=False, is_data=k in ("rough", "metal", "normal"))
        target.image = im
        for l in list(out.inputs["Surface"].links): L.remove(l)
        if k == "normal":
            for l in list(b.inputs["Normal"].links): L.remove(l)
            L.new(bump.outputs[0], b.inputs["Normal"]); L.new(b.outputs[0], out.inputs["Surface"])
            bpy.ops.object.bake(type="NORMAL")
        else:
            for l in list(em_node.inputs[0].links): L.remove(l)
            if isinstance(v, tuple): em_node.inputs[0].default_value = (*v, 1.0)
            else: L.new(v, em_node.inputs[0])
            L.new(em_node.outputs[0], out.inputs["Surface"])
            bpy.ops.object.bake(type="EMIT")
        im.filepath_raw = os.path.join(OUT, "..", "tex", im.name + ".png"); im.file_format = "PNG"; im.save(); im.source = "FILE"; im.reload()
        imgs[k] = im
        print("BAKED", k)
    pm = bpy.data.materials.new(f"{SHIP}_Damaged"); pm.use_nodes = True
    t = pm.node_tree; pb = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
    def tx(k, cs):
        n = t.nodes.new("ShaderNodeTexImage"); n.image = imgs[k]; imgs[k].colorspace_settings.name = cs; return n.outputs[0]
    t.links.new(tx("color", "sRGB"), pb.inputs["Base Color"])
    t.links.new(tx("rough", "Non-Color"), pb.inputs["Roughness"]); t.links.new(tx("metal", "Non-Color"), pb.inputs["Metallic"])
    nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(tx("normal", "Non-Color"), nm.inputs["Color"]); t.links.new(nm.outputs[0], pb.inputs["Normal"])
    if "emit" in imgs:
        t.links.new(tx("emit", "sRGB"), pb.inputs["Emission Color"]); pb.inputs["Emission Strength"].default_value = 2.0
    return pm


# ---------------------------------------------------------------- tearing the hull
def edge_noise(p, r):
    """How far a tear's edge wanders in or out at this spot (-1 to 1): a big wobble plus sharp teeth."""
    k = 1.6 / max(r, 0.05)
    return 0.6 * noise.noise(p * k) + 0.55 * noise.noise(p * k * 3.1 + Vector((3, 1, 7)))

def tear_depth(p, grow=1.0, only=None):
    """Above 0 inside a tear. Scaled so 1 = the middle, 0 = the edge, -1 = one radius outside."""
    best = -9.0
    for h in HITS:
        if h["tear"] <= 0 or (only is not None and h["gone"] != only): continue
        d = (p - h["pos"]).length / (h["tear"] * grow)
        if d < 2.6: best = max(best, 1.0 - d + 0.34 * edge_noise(p, h["tear"]))
    return best

def plain(name, rgb, rough_=0.6, metal_=0.0, emit_=0.0):
    m_ = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m_.use_nodes = True
    b = next(n for n in m_.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Roughness"].default_value = rough_; b.inputs["Metallic"].default_value = metal_
    if emit_: b.inputs["Emission Color"].default_value = (*rgb, 1); b.inputs["Emission Strength"].default_value = emit_
    return m_

M_IN, M_RIM = plain("DMG_Innards", (0.2, 0.2, 0.22)), plain("DMG_Torn", (0.45, 0.42, 0.4), 0.5, 0.6)
CABLES = [plain("DMG_CableRed", (0.55, 0.05, 0.04)), plain("DMG_CableYellow", (0.75, 0.42, 0.04)), plain("DMG_CableTeal", (0.04, 0.36, 0.36))]

def refine(bm, mw, near, skip_inside=False):
    """Split long edges where a tear or a dent will be, so the edge can be ragged."""
    for _ in range(7):
        long_ = []
        for e in bm.edges:
            mid = mw @ ((e.verts[0].co + e.verts[1].co) * 0.5)
            ln = ((mw @ e.verts[0].co) - (mw @ e.verts[1].co)).length
            for h in HITS:
                if h["tear"] <= 0: continue
                d = (mid - h["pos"]).length - ln * 0.5
                if skip_inside and d + ln < h["tear"] * 0.45: continue            # torn away anyway
                if d < h["tear"] * near and ln > (max(0.040, h["tear"] * 0.20) if d < h["tear"] * 1.5 else max(0.09, h["tear"] * 0.45)):
                    long_.append(e); break
        if not long_: break
        bmesh.ops.subdivide_edges(bm, edges=long_, cuts=1)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])

def heat_layer(bm): return bm.verts.layers.float_color.get("Heat") or bm.verts.layers.float_color.new("Heat")

def box_uv(bm, mw, scale):
    uv = bm.loops.layers.uv.active or bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        n = f.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            p = mw @ l.vert.co
            u = [(p.y, p.z), (p.x, p.z), (p.x, p.y)][ax]
            l[uv].uv = (u[0] * scale, u[1] * scale)

def new_obj(name, bm, mats, like):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for x in mats: me.materials.append(x)
    if "Heat" in me.color_attributes:
        me.color_attributes.active_color = me.color_attributes["Heat"]; me.color_attributes.render_color_index = 0
    ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob)
    ob.parent = root; ob.matrix_world = like
    return ob

made = []
def tear(ob, mat):
    mw = ob.matrix_world.copy(); inv = mw.inverted(); inv3 = inv.to_3x3()
    # 1. what shows inside the holes: the same shape a little smaller, dressed as machinery
    core = bmesh.new(); core.from_mesh(ob.data)
    bmesh.ops.triangulate(core, faces=core.faces[:]); bmesh.ops.remove_doubles(core, verts=core.verts[:], dist=0.0005)
    refine(core, mw, 1.7); core.normal_update()
    th = CFG["thick"]
    shift = {v: (inv3 @ ((mw.to_3x3() @ v.normal).normalized() * -th)) for v in core.verts}
    for v, d in shift.items(): v.co += d
    dead = []
    for f in core.faces:
        c = mw @ f.calc_center_median()
        if tear_depth(c, 1.35) < 0.0 or tear_depth(c, 0.80, True) > 0.0: dead.append(f)
    bmesh.ops.delete(core, geom=dead, context="FACES")
    if core.faces:
        core.normal_update(); lay = heat_layer(core)
        for v in core.verts:
            t = tear_depth(mw @ v.co)
            heat = max(0.0, 1.0 - abs(t) * 2.2) * (0.0 if STAGE < 2 else 1.0)
            v[lay] = (heat, heat, heat, 1)
        box_uv(core, mw, 1.5)
        for f in core.faces: f.smooth = False
        made.append(new_obj("DMG_Core_" + ob.name, core, [M_IN], mw))
    else: core.free()
    # 2. the hull itself: dents, holes, curled edges
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.triangulate(bm, faces=bm.faces[:]); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.0005)
    refine(bm, mw, 2.2, True); bm.normal_update()
    moves = {}
    for v in bm.verts:
        p = mw @ v.co; n = (mw.to_3x3() @ v.normal).normalized(); off = Vector()
        for h in HITS:
            r = h["tear"]
            if r <= 0 or h["gone"]: continue
            d = (p - h["pos"]).length / r
            if d < 2.2:
                off -= n * r * 0.20 * (1 - d / 2.2) ** 0.7                     # caved in around the hit
        t = tear_depth(p)
        if -0.38 < t < 0.05 and off.length > 0:
            curl = (t + 0.38) / 0.43
            off += n * curl ** 2 * (0.10 + 0.22 * abs(noise.noise(p * 9.0))) * 0.55    # torn metal curls out
        moves[v] = off
    dead = [f for f in bm.faces if tear_depth(mw @ f.calc_center_median()) > 0.0]
    old_edges = {e for e in bm.edges if len(e.link_faces) < 2}
    keep_open = {tuple(sorted((v.index for v in e.verts))) for e in old_edges}
    for v, off in moves.items():
        if off.length > 0: v.co += inv3 @ (off.normalized() * min(off.length, 0.13))
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    # 3. a lip of bare metal along every torn edge
    rim_edges = [e for e in bm.edges if len(e.link_faces) == 1 and -0.6 < tear_depth(mw @ ((e.verts[0].co + e.verts[1].co) * 0.5)) < 0.9 and e not in old_edges]
    rim = bmesh.new(); lay = heat_layer(rim)
    for e in rim_edges:
        a, c = e.verts; na, nc = a.normal, c.normal
        inn = th * 1.15
        q = [a.co.copy(), c.co.copy(), c.co + inv3 @ ((mw.to_3x3() @ nc).normalized() * -inn), a.co + inv3 @ ((mw.to_3x3() @ na).normalized() * -inn)]
        vs = [rim.verts.new(x) for x in q]
        for i, v in enumerate(vs):
            hh = 0.0 if STAGE < 2 else (0.55 if i > 1 else 0.25) * (0.5 + noise.noise(mw @ v.co * 6.0))
            v[lay] = (max(0, hh),) * 3 + (1,)
        rim.faces.new(vs)
    if rim.faces:
        rim.normal_update(); box_uv(rim, mw, 1.2)
        made.append(new_obj("DMG_Rim_" + ob.name, rim, [M_RIM], mw))
    else: rim.free()
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    for f in bm.faces: f.smooth = not CFG["flat"]; f.material_index = 0
    bm.to_mesh(ob.data); bm.free()
    ob.data.materials.clear(); ob.data.materials.append(mat)
    if not CFG["flat"]:
        bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(42))
    print("STATS", ob.name, len(ob.data.polygons), "tris")
    made.append(ob)


def tube(pts, r, mat, name, like=None, seg=6):
    bm = bmesh.new(); rings = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        x = t.orthogonal().normalized(); y = t.cross(x)
        rings.append([bm.verts.new(p + (x * math.cos(a) + y * math.sin(a)) * r) for a in [math.tau * k / seg for k in range(seg)]])
    for a, c in zip(rings, rings[1:]):
        for k in range(seg): bm.faces.new((a[k], a[(k + 1) % seg], c[(k + 1) % seg], c[k]))
    bm.faces.new(rings[-1]); bm.faces.new(rings[0][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for f in bm.faces: f.smooth = len(f.verts) == 4
    return bm

def cable(start, out_dir, length, r, i, name="DMG_Cable"):
    """A loose cable that comes out of a hole and trails back in the wind."""
    pts = []; p = start.copy(); d = out_dir.normalized()
    n = 9
    for k in range(n):
        pts.append(p.copy())
        d = (d + Vector((random.uniform(-.25, .25), -0.45, random.uniform(-.28, .16)))).normalized()
        p += d * length / n
    made.append(new_obj(f"{name}_{len(made)}", tube(pts, r, None, name), [CABLES[i % 3]], Matrix.Identity(4)))

def mark(kind, pos, i):
    e = bpy.data.objects.new(f"{kind}_{i}", None); sc.collection.objects.link(e); e.parent = root
    e.matrix_world = Matrix.Translation(pos); made.append(e)


# ---------------------------------------------------------------- go
mat = bake_paint()

if SHIP == "pixel" and STAGE >= 2:
    # the antenna gets bent; at the end its top-left thruster hangs off its arm
    ang = math.radians(38 if STAGE == 2 else 74); base = Vector((0.42, -0.35, 0.92))
    rot = Matrix.Translation(base) @ Matrix.Rotation(ang, 4, Vector((0.55, -0.6, 0)).cross(Vector((0, 0, 1))).normalized() * -1) @ Matrix.Translation(-base)
    beacon = bpy.data.objects["Antenna_Vents"]
    for ob in (hulls[0], beacon):
        mw = ob.matrix_world; inv = mw.inverted()
        for v in ob.data.vertices:
            p = mw @ v.co
            if (Vector((p.x, p.y)) - Vector((base.x, base.y))).length < 0.13 and p.z > base.z: v.co = inv @ (rot @ p)
    made.append(beacon)
if SHIP == "pixel" and STAGE == 3:
    piv = Vector((-0.78, 0.0, 0.62))
    rot = Matrix.Translation(piv + Vector((-0.10, -0.06, -0.10))) @ Matrix.Rotation(math.radians(-24), 4, "Y") @ Matrix.Rotation(math.radians(17), 4, "X") @ Matrix.Translation(-piv)
    for n in ("Body", "Thruster_Glow", "FX_Flames"):
        ob = bpy.data.objects[n]; mw = ob.matrix_world; inv = mw.inverted()
        for v in ob.data.vertices:
            p = mw @ v.co
            if p.x < -0.80 and p.z > 0.28: v.co = inv @ (rot @ p)
        if n == "FX_Flames":      # that thruster is dead: no flame
            bm = bmesh.new(); bm.from_mesh(ob.data)
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if (mw @ v.co).x < -0.6 and (mw @ v.co).z > 0.0], context="VERTS")
            bm.to_mesh(ob.data); bm.free()
        if n != "Body": made.append(ob)
    for h in HITS:
        if abs(h["pos"].x + 1.05) < 0.2 and h["pos"].z > 0.7: h["pos"] = rot @ h["pos"]

for ob in hulls: tear(ob, mat)

n_sm = 0
for i, h in enumerate(HITS):
    if h["tear"] > 0.08:
        outd = h["nrm"]
        spot = h["pos"]
        if h["gone"]:        # that piece is missing: hang the cables on what is left of the hull
            best = None
            for ob in made:
                if ob.type != "MESH" or not ob.name.startswith("DMG_Core"): continue
                ok, loc, _, _ = ob.closest_point_on_mesh(ob.matrix_world.inverted() @ spot)
                if ok and (best is None or ((ob.matrix_world @ loc) - spot).length < (best - spot).length): best = ob.matrix_world @ loc
            if best is None: continue
            outd = (spot - best).normalized(); spot = best
        for k in range({1: 0, 2: 1, 3: 3}[STAGE] if h["tear"] > 0.12 or SHIP == "zuzu" else 0):
            st = spot + Vector([random.uniform(-.35, .35) * (0.10 if h["gone"] else h["tear"]) for _ in range(3)]) - outd * 0.03
            cable(st, outd, random.uniform(0.35, 0.6) * (0.7 if SHIP == "zuzu" else 1.0), 0.014 if SHIP != "zuzu" else 0.011, i + k)
want = {"typo": [0, 1, 2], "rhys": [0, 1, 3], "pixel": [0, 3, 4], "zuzu": [1, 0, 4]}[SHIP]
for i, k in enumerate(want[:STAGE]): mark("Smoke", HITS[k]["pos"], i + 1)
if STAGE >= 2:
    for i, k in enumerate({"typo": [1, 5, 3], "rhys": [0, 2, 3], "pixel": [1, 5, 4], "zuzu": [1, 3, 4]}[SHIP][:STAGE]): mark("Spark", HITS[k]["pos"], i + 1)
if STAGE == 3:
    for i, k in enumerate({"typo": [0, 1], "rhys": [1, 0], "pixel": [0, 1], "zuzu": [0, 1]}[SHIP]): mark("Fire", HITS[k]["pos"], i + 1)

if SHIP == "zuzu":
    # a sticking plaster on the cracked bowl (two at the end). Bowl radius is 0.95 in the ship's own units.
    tan, pad = plain("DMG_Plaster", (0.80, 0.47, 0.30), 0.75), plain("DMG_PlasterPad", (0.93, 0.83, 0.70), 0.9)
    def plaster(direction, spin, name, L_=0.34, W_=0.105):
        z = Vector(direction).normalized(); x = z.orthogonal().normalized(); y = z.cross(x)
        c, s_ = math.cos(spin), math.sin(spin); x, y = x * c + y * s_, y * c - x * s_
        bm = bmesh.new(); nu, nv = 26, 8; grid = []
        for iu in range(nu + 1):
            u = (iu / nu * 2 - 1) * L_
            ex = max(0.0, abs(u) - (L_ - W_)) / W_
            half = W_ * math.sqrt(max(0.02, 1 - ex * ex))
            row = []
            for iv in range(nv + 1):
                t = iv / nv * 2 - 1; v = t * half
                lift = 0.972 + 0.016 * (1 - abs(t) ** 4) + (0.012 if abs(u) < 0.10 and abs(t) < 0.8 else 0)
                row.append(bm.verts.new((z + x * u / 0.95 + y * v / 0.95).normalized() * lift))
            grid.append(row)
        for iu in range(nu):
            for iv in range(nv):
                f = bm.faces.new((grid[iu][iv], grid[iu + 1][iv], grid[iu + 1][iv + 1], grid[iu][iv + 1])); f.smooth = True
                f.material_index = 1 if abs((iu + 0.5) / nu * 2 - 1) * L_ < 0.10 and 0 < iv < nv - 1 else 0
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        if sum((f.calc_center_median().dot(f.normal) for f in bm.faces)) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        made.append(new_obj(name, bm, [tan, pad], root.matrix_world))
    if STAGE >= 2: plaster((0.42, -0.62, 0.66), 0.5, "DMG_PlasterA")
    if STAGE == 3:
        plaster((0.42, -0.62, 0.66), 0.5 + math.pi / 2, "DMG_PlasterB", 0.30)
        plaster((-0.62, -0.45, 0.45), 0.2, "DMG_PlasterC")
        # one back tentacle is shot off half way: a stump with cables for the game to hang on its third joint (Tail3)
        for k in range(4):
            a = k * 1.7; st = Vector((math.cos(a) * 0.045, 0.24, math.sin(a) * 0.045))      # joints run along local -Z in glTF = +Y here
            pts = [st]; d = Vector((math.cos(a) * 0.3, 1, math.sin(a) * 0.3)).normalized()
            for j in range(7): d = (d + Vector((random.uniform(-.4, .4), 0, random.uniform(-.4, .4)))).normalized(); pts.append(pts[-1] + d * 0.05)
            ob = new_obj(f"DMG_At_Tail3_Seg3_{k}", tube(pts, 0.013, None, ""), [CABLES[k % 3]], Matrix.Identity(4))
            ob.parent = None; ob.matrix_world = Matrix.Identity(4); made.append(ob)
        bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=0.10, radius2=0.075, depth=0.06, matrix=Matrix.Translation((0, 0.25, 0)) @ Matrix.Rotation(math.radians(-90), 4, "X"))
        for v in bm.verts: v.co += Vector((0, abs(noise.noise(v.co * 30)) * 0.05, 0))
        lay = heat_layer(bm)
        for v in bm.verts: v[lay] = (0.8, 0.8, 0.8, 1)
        bm.normal_update(); box_uv(bm, Matrix.Identity(4), 3.0)
        ob = new_obj("DMG_At_Tail3_Seg3_cap", bm, [M_IN], Matrix.Identity(4)); ob.parent = None; ob.matrix_world = Matrix.Identity(4); made.append(ob)

if SHIP == "typo":
    from mathutils.bvhtree import BVHTree
    yellow, pad = plain("DMG_Plaster", (0.86, 0.50, 0.03), 0.75), plain("DMG_PlasterPad", (0.95, 0.66, 0.14), 0.9)
    lit = plain("DMG_GlassCrack", (0.75, 0.90, 1.0), 0.4, 0.0, 0.5)
    tree = BVHTree.FromObject(hulls[0], bpy.context.evaluated_depsgraph_get()); to_w = hulls[0].matrix_world; to_l = to_w.inverted()
    def surf(o, d):
        h, _, _, _ = tree.ray_cast(to_l @ (o + d * 0.4), (to_l.to_3x3() @ -d).normalized()); return to_w @ h if h else None
    def plaster(at, direction, along, name, L_=0.20, W_=0.058, like=None, on=surf, lift=0.012):
        """A sticking plaster laid over whatever is there (it bridges holes)."""
        d = Vector(direction).normalized(); x = Vector(along); x = (x - d * x.dot(d)).normalized(); y = d.cross(x); at = Vector(at)
        bm = bmesh.new(); nu, nv = 22, 6; grid = []; last = at
        for i in range(nu + 1):
            u = (i / nu * 2 - 1) * L_; ex = max(0.0, abs(u) - (L_ - W_)) / W_; half = W_ * math.sqrt(max(0.03, 1 - ex * ex)); row = []
            for j in range(nv + 1):
                t = j / nv * 2 - 1; o = at + x * u + y * t * half; h = on(o, d)
                if h is None or abs((h - o).dot(d)) > 0.12: h = o + d * (last - o).dot(d)
                last = h
                row.append(bm.verts.new(h + d * (lift * (1 - 0.7 * abs(t) ** 4) + (0.5 * lift if abs(u) < L_ * 0.32 and abs(t) < 0.8 else 0))))
            grid.append(row)
        for i in range(nu):
            for j in range(nv):
                f = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1])); f.smooth = True
                f.material_index = 1 if abs((i + 0.5) / nu * 2 - 1) < 0.32 and 0 < j < nv - 1 else 0
        bm.normal_update()
        if sum(f.normal.dot(d) for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        ob = new_obj(name, bm, [yellow, pad], Matrix.Identity(4)); made.append(ob); return ob
    plaster((0.17, -1.28, 0.40), (0.35, 0, 1.0), (0.5, 1, 0), "DMG_PlasterA")
    if STAGE >= 2:
        plaster((-1.42, -0.98, 0.0), (0, 0, 1), (1, -0.6, 0), "DMG_PlasterB")
        plaster((0.0, -0.80, 0.53), (0, 0, 1), (1, 0.5, 0), "DMG_PlasterC", 0.22)
    if STAGE == 3:
        plaster((0.0, -0.80, 0.545), (0, 0, 1), (1, -0.5, 0), "DMG_PlasterD", 0.22)
        plaster((1.12, -0.98, 0.03), (0, 0, 1), (1, 0.35, 0), "DMG_PlasterE", 0.18)
    # cracks across the canopy
    glass = bpy.data.objects["Canopy_Glass"]; gtree = BVHTree.FromObject(glass, bpy.context.evaluated_depsgraph_get()); gl = glass.matrix_world.inverted()
    def crack(at, d, n, reach):
        at, d = Vector(at), Vector(d).normalized(); x = d.orthogonal().normalized(); y = d.cross(x)
        for k in range(n):
            a = math.tau * k / n + random.uniform(-0.25, 0.25); q = at.copy(); pts = []
            for j in range(7):
                h, _, _, _ = gtree.ray_cast(gl @ (q + d * 0.5), -d)
                if h is None or ((glass.matrix_world @ h) - at).length > reach * 1.5: break
                pts.append(glass.matrix_world @ h + d * 0.004)
                a += random.uniform(-0.55, 0.55); q += (x * math.cos(a) + y * math.sin(a)) * reach * random.uniform(0.6, 1.2) / 6
            if len(pts) > 2: made.append(new_obj(f"DMG_Crack_{len(made)}", tube(pts, 0.0036, None, "", seg=4), [lit], Matrix.Identity(4)))
    if STAGE >= 2: crack((0.20, 0.12, 0.62), (1, 0, 0.45), 7, 0.24)
    if STAGE == 3: crack((-0.16, 0.45, 0.60), (-1, 0.3, 0.6), 8, 0.28); crack((0.10, -0.32, 0.72), (0.3, -1, 1.2), 7, 0.24)
    # Typo's eyes: brave, then worried, then one of them is failing
    eyes = bpy.data.objects["Typo_Eyes"]
    for v in eyes.data.vertices:
        s_ = 1 if v.co.x > 0 else -1; dx, dz = v.co.x * s_ - 0.060, v.co.z
        if STAGE >= 2: v.co.y += 0.004
        if STAGE == 2: v.co.z = min(dz, 0.007 - 0.55 * dx)                       # lids slope down toward the outside: worried
        if STAGE == 3: v.co.z = max(-0.006, min(0.006, dz)) if s_ < 0 else dz * 1.28; v.co.x = v.co.x if s_ < 0 else s_ * (0.060 + dx * 1.28)
    if STAGE >= 2: made.append(eyes)
    # and one more plaster for the head
    if STAGE == 3:
        hd = bpy.data.objects["Typo_Head"]; ht = BVHTree.FromObject(hd, bpy.context.evaluated_depsgraph_get())
        def onhead(o, d): h, _, _, _ = ht.ray_cast(o + d * 0.3, -d); return h
        for n_, d_, al in (("A", (0.35, -0.8, 0.75), (1, 0, 0.5)), ("B", (-0.62, 0.55, 0.70), (0.8, 0.6, 0.1))):
            d_ = Vector(d_).normalized(); ob = plaster(d_ * 0.12, d_, al, f"DMG_At_Typo_Head_{n_}", 0.066, 0.021, on=onhead, lift=0.005)
            ob.parent = None; ob.matrix_world = Matrix.Identity(4)

# export only what changed
bpy.ops.object.select_all(action="DESELECT")
root.select_set(True)
for o in made: o.select_set(True); o.hide_render = False
fn = os.path.join(OUT, f"{SHIP}_dmg{STAGE}.glb")
bpy.ops.export_scene.gltf(filepath=fn, export_format="GLB", use_selection=True, export_apply=False, export_yup=True, export_tangents=True,
    export_image_format="WEBP", export_image_quality=88, export_animations=False, export_skins=False, export_cameras=False, export_lights=False,
    export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print("EXPORTED", fn, os.path.getsize(fn) // 1024, "KB", sum(len(o.data.polygons) for o in made if o.type == "MESH"), "faces")
# a full picture ship for a quick look: old model with the changed parts
if arg("--look"):
    for o in list(sc.objects):
        if o not in made and o.type == "MESH" and any(s.material == paint for s in o.material_slots):
            for s in o.material_slots:
                if s.material == paint: s.material = mat
    for m_, f in ((M_IN, "innards"), (M_RIM, "burnt")):
        t = m_.node_tree; n = t.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(os.path.join(AI, f + ".png"), check_existing=True)
        t.links.new(n.outputs[0], next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    for o in list(sc.objects):
        if o.name.startswith("DMG_At"): o.hide_render = True
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=arg("--look"), export_format="GLB", export_image_format="WEBP", export_animations=False)
print("DONE")
