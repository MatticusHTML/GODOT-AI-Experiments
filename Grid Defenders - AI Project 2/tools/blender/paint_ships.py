"""Paints a pilot ship: panel lines, panel-to-panel tint changes, grime, shadowed creases and bumpy seams, baked into
real textures (color, roughness, metal, normal) in Blender, then exported back to the game as a textured .glb.

  blender -b --factory-startup -t 4 --python tools/blender/paint_ships.py -- --ship tomas,rhys,pixel [--size 2048]

Reads the plain ships from tools/blender/ship_sources/<id>.glb (copies of the Blender pilot ships) and writes
assets/ships3d/<id>.glb. Glowing parts, glass, flames and screens keep their own materials (the game animates them).
"""
import bpy, os, sys, math, addon_utils

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(flag, default=None):
    return argv[argv.index(flag) + 1] if flag in argv else default


SHIPS = arg("--ship", "tomas,rhys,pixel").split(",")
SIZE = int(arg("--size", "2048"))
KEEP = ("FX_", "Engine_Glow", "Screen_Face", "Canopy", "Thruster_Glow", "Bubble_Glass")


def principled(m):
    return next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)


def paintable(ob):
    if ob.type != "MESH" or ob.name.startswith(KEEP):
        return False
    for slot in ob.material_slots:
        m = slot.material
        b = principled(m) if m and m.node_tree else None
        if b is None:
            return False
        if b.inputs["Emission Strength"].default_value > 0.01 and max(b.inputs["Emission Color"].default_value[:3]) > 0.01:
            return False
        if b.inputs["Alpha"].default_value < 0.99:
            return False
    return True


def link(nt, a, b):
    nt.links.new(a, b)


def detail_nodes(m, seed):
    """Adds the procedural paint to one material. Returns (color socket, roughness socket, metal value, bump normal)."""
    nt = m.node_tree
    N = nt.nodes
    b = principled(m)
    base = tuple(b.inputs["Base Color"].default_value)
    rough0 = b.inputs["Roughness"].default_value
    metal0 = b.inputs["Metallic"].default_value
    tc = N.new("ShaderNodeTexCoord")
    # triplanar brick panels: one brick pattern per axis, blended by which way the surface faces
    sep_p = N.new("ShaderNodeSeparateXYZ")
    link(nt, tc.outputs["Object"], sep_p.inputs[0])
    absn = N.new("ShaderNodeVectorMath"); absn.operation = "ABSOLUTE"
    link(nt, tc.outputs["Normal"], absn.inputs[0])
    sep_n = N.new("ShaderNodeSeparateXYZ")
    link(nt, absn.outputs[0], sep_n.inputs[0])

    def brick(u, v, scale, width, height):
        comb = N.new("ShaderNodeCombineXYZ")
        link(nt, u, comb.inputs[0])
        link(nt, v, comb.inputs[1])
        br = N.new("ShaderNodeTexBrick")
        br.inputs["Scale"].default_value = scale
        br.inputs["Mortar Size"].default_value = 0.013
        br.inputs["Mortar Smooth"].default_value = 0.35
        br.inputs["Brick Width"].default_value = width
        br.inputs["Row Height"].default_value = height
        br.inputs["Color1"].default_value = (1.0, 1.0, 1.0, 1)
        br.inputs["Color2"].default_value = (0.86, 0.86, 0.88, 1)
        br.inputs["Mortar"].default_value = (0.0, 0.0, 0.0, 1)
        br.offset = 0.37
        br.offset_frequency = 3
        br.squash = 0.55
        br.squash_frequency = 2
        link(nt, comb.outputs[0], br.inputs["Vector"])
        return br

    px, py, pz = sep_p.outputs
    bx = brick(py, pz, 1.0, 1.25, 0.62)
    by = brick(px, pz, 1.0, 1.25, 0.62)
    bz = brick(px, py, 1.0, 1.25, 0.62)
    # weights: the axis the normal points along most
    def weight(axis_out):
        pw = N.new("ShaderNodeMath"); pw.operation = "POWER"
        link(nt, axis_out, pw.inputs[0]); pw.inputs[1].default_value = 4.0
        return pw.outputs[0]
    wx, wy, wz = weight(sep_n.outputs[0]), weight(sep_n.outputs[1]), weight(sep_n.outputs[2])
    tot = N.new("ShaderNodeMath"); tot.operation = "ADD"
    link(nt, wx, tot.inputs[0]); link(nt, wy, tot.inputs[1])
    tot2 = N.new("ShaderNodeMath"); tot2.operation = "ADD"
    link(nt, tot.outputs[0], tot2.inputs[0]); link(nt, wz, tot2.inputs[1])

    def blend(sock_x, sock_y, sock_z, is_color):
        acc = None
        for s, w in ((sock_x, wx), (sock_y, wy), (sock_z, wz)):
            mul = N.new("ShaderNodeVectorMath" if is_color else "ShaderNodeMath")
            if is_color:
                mul.operation = "SCALE"
                link(nt, s, mul.inputs[0]); link(nt, w, mul.inputs[3])
            else:
                mul.operation = "MULTIPLY"
                link(nt, s, mul.inputs[0]); link(nt, w, mul.inputs[1])
            if acc is None:
                acc = mul.outputs[0]
            else:
                add = N.new("ShaderNodeVectorMath" if is_color else "ShaderNodeMath")
                add.operation = "ADD"
                link(nt, acc, add.inputs[0]); link(nt, mul.outputs[0], add.inputs[1])
                acc = add.outputs[0]
        div = N.new("ShaderNodeVectorMath" if is_color else "ShaderNodeMath")
        if is_color:
            div.operation = "SCALE"
            inv = N.new("ShaderNodeMath"); inv.operation = "DIVIDE"; inv.inputs[0].default_value = 1.0
            link(nt, tot2.outputs[0], inv.inputs[1])
            link(nt, acc, div.inputs[0]); link(nt, inv.outputs[0], div.inputs[3])
        else:
            div.operation = "DIVIDE"
            link(nt, acc, div.inputs[0]); link(nt, tot2.outputs[0], div.inputs[1])
        return div.outputs[0]

    panels = blend(bx.outputs["Color"], by.outputs["Color"], bz.outputs["Color"], True)   # 0 in seams, ~1 on panels
    seam = blend(bx.outputs["Fac"], by.outputs["Fac"], bz.outputs["Fac"], False)            # 1 in seams
    # grime: soft noise, darker in creases (ambient occlusion)
    noise = N.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 3.5
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.62
    if hasattr(noise, "noise_dimensions"):
        noise.noise_dimensions = "4D"
    if "W" in noise.inputs:
        noise.inputs["W"].default_value = seed
    link(nt, tc.outputs["Object"], noise.inputs["Vector"])
    gr = N.new("ShaderNodeValToRGB")
    gr.color_ramp.elements[0].position = 0.42
    gr.color_ramp.elements[0].color = (1, 1, 1, 1)
    gr.color_ramp.elements[1].position = 0.75
    gr.color_ramp.elements[1].color = (0.62, 0.6, 0.58, 1)
    link(nt, noise.outputs["Fac"], gr.inputs[0])
    ao = N.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.35
    ao.samples = 16
    aor = N.new("ShaderNodeValToRGB")
    aor.color_ramp.elements[0].position = 0.0
    aor.color_ramp.elements[0].color = (0.45, 0.45, 0.45, 1)
    aor.color_ramp.elements[1].position = 0.9
    aor.color_ramp.elements[1].color = (1, 1, 1, 1)
    link(nt, ao.outputs["AO"], aor.inputs[0])
    # color = base * panels (seams go dark, panels vary a little) * grime * crease shadow
    seam_dark = N.new("ShaderNodeMix"); seam_dark.data_type = "RGBA"; seam_dark.blend_type = "MIX"
    seam_dark.inputs["Factor"].default_value = 0.0
    link(nt, seam, seam_dark.inputs["Factor"])
    seam_dark.inputs["A"].default_value = (1, 1, 1, 1)
    seam_dark.inputs["B"].default_value = (0.3, 0.3, 0.33, 1)
    c1 = N.new("ShaderNodeMix"); c1.data_type = "RGBA"; c1.blend_type = "MULTIPLY"; c1.inputs["Factor"].default_value = 1.0
    c1.inputs["A"].default_value = base
    link(nt, panels, c1.inputs["B"])
    c2 = N.new("ShaderNodeMix"); c2.data_type = "RGBA"; c2.blend_type = "MULTIPLY"; c2.inputs["Factor"].default_value = 1.0
    link(nt, c1.outputs["Result"], c2.inputs["A"]); link(nt, seam_dark.outputs["Result"], c2.inputs["B"])
    c3 = N.new("ShaderNodeMix"); c3.data_type = "RGBA"; c3.blend_type = "MULTIPLY"; c3.inputs["Factor"].default_value = 1.0
    link(nt, c2.outputs["Result"], c3.inputs["A"]); link(nt, gr.outputs["Color"], c3.inputs["B"])
    c4 = N.new("ShaderNodeMix"); c4.data_type = "RGBA"; c4.blend_type = "MULTIPLY"; c4.inputs["Factor"].default_value = 1.0
    link(nt, c3.outputs["Result"], c4.inputs["A"]); link(nt, aor.outputs["Color"], c4.inputs["B"])
    # roughness: grime and seams are rougher
    rmix = N.new("ShaderNodeMath"); rmix.operation = "MULTIPLY_ADD"
    link(nt, seam, rmix.inputs[0]); rmix.inputs[1].default_value = 0.3; rmix.inputs[2].default_value = rough0
    g_inv = N.new("ShaderNodeMath"); g_inv.operation = "SUBTRACT"; g_inv.inputs[0].default_value = 1.0
    link(nt, noise.outputs["Fac"], g_inv.inputs[1])
    r2 = N.new("ShaderNodeMath"); r2.operation = "MULTIPLY_ADD"; r2.use_clamp = True
    link(nt, noise.outputs["Fac"], r2.inputs[0]); r2.inputs[1].default_value = 0.25
    link(nt, rmix.outputs[0], r2.inputs[2])
    # bumpy seams for the normal map
    bump = N.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.55
    bump.inputs["Distance"].default_value = 0.012
    inv_seam = N.new("ShaderNodeMath"); inv_seam.operation = "SUBTRACT"; inv_seam.inputs[0].default_value = 1.0
    link(nt, seam, inv_seam.inputs[1])
    link(nt, inv_seam.outputs[0], bump.inputs["Height"])
    return c4.outputs["Result"], r2.outputs[0], metal0, bump.outputs["Normal"]


def bake(body, kind, image, setup):
    """setup(material, nodes) wires what should be baked; then bake into `image`."""
    for slot in body.material_slots:
        m = slot.material
        nt = m.node_tree
        node = nt.nodes.get("BAKE_TARGET") or nt.nodes.new("ShaderNodeTexImage")
        node.name = "BAKE_TARGET"
        node.image = image
        nt.nodes.active = node
        setup(m)
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    sc = bpy.context.scene
    sc.render.bake.margin = 6
    if kind == "DIFFUSE":
        sc.render.bake.use_pass_direct = False
        sc.render.bake.use_pass_indirect = False
        sc.render.bake.use_pass_color = True
    bpy.ops.object.bake(type=kind)


def main_ship(sid):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("cycles", default_set=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 16
    sc.cycles.device = "CPU"
    bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "ship_sources", f"{sid}.glb"))
    # split mixed meshes by material, so a glowing trim on a hull keeps its glow and the rest gets painted
    for o in [o for o in sc.objects if o.type == "MESH" and not o.name.startswith(KEEP) and len(o.material_slots) > 1]:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.separate(type="MATERIAL")
        bpy.ops.object.mode_set(mode="OBJECT")
    for o in sc.objects:
        if o.type == "MESH":
            for i in range(len(o.material_slots) - 1, -1, -1):   # drop slots a piece no longer uses
                if not any(p.material_index == i for p in o.data.polygons):
                    o.active_material_index = i
                    bpy.context.view_layer.objects.active = o
                    bpy.ops.object.material_slot_remove()
    meshes = [o for o in sc.objects if paintable(o)]
    print("PAINT", sid, [o.name for o in meshes])
    # one object, one atlas
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    body = bpy.context.view_layer.objects.active
    body.name = "Body"
    # make material copies unique to this body (glTF can share them with kept parts)
    for slot in body.material_slots:
        slot.material = slot.material.copy()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, area_weight=0.0, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    imgs = {
        "color": bpy.data.images.new(f"{sid}_paint_color", SIZE, SIZE, alpha=False),
        "rough": bpy.data.images.new(f"{sid}_paint_rough", SIZE, SIZE, alpha=False, is_data=True),
        "metal": bpy.data.images.new(f"{sid}_paint_metal", SIZE, SIZE, alpha=False, is_data=True),
        "normal": bpy.data.images.new(f"{sid}_paint_normal", SIZE, SIZE, alpha=False, is_data=True),
    }
    outs = {}
    for i, slot in enumerate(body.material_slots):
        outs[slot.material.name] = detail_nodes(slot.material, float(i) * 1.7 + len(sid))

    def wire(field):
        def f(m):
            nt = m.node_tree
            b = principled(m)
            col, rough, metal, nrm = outs[m.name]
            for l in list(b.inputs["Base Color"].links) + list(b.inputs["Roughness"].links) + list(b.inputs["Normal"].links) \
                    + list(b.inputs["Emission Color"].links):
                nt.links.remove(l)
            if field == "color":
                nt.links.new(col, b.inputs["Base Color"])
            elif field == "rough":
                nt.links.new(rough, b.inputs["Roughness"])
            elif field == "metal":
                # bake metal through emission
                b.inputs["Emission Color"].default_value = (metal, metal, metal, 1)
                b.inputs["Emission Strength"].default_value = 1.0
            elif field == "normal":
                nt.links.new(nrm, b.inputs["Normal"])
        return f

    bake(body, "DIFFUSE", imgs["color"], wire("color"))
    bake(body, "ROUGHNESS", imgs["rough"], wire("rough"))
    bake(body, "EMIT", imgs["metal"], wire("metal"))
    bake(body, "NORMAL", imgs["normal"], wire("normal"))
    print("BAKED", sid)
    # write the maps to disk and reload them, so the glTF exporter embeds real pixels
    import tempfile
    tmpdir = os.environ.get("PAINT_DEBUG_DIR") or tempfile.mkdtemp(prefix="paint_")
    for k, img in imgs.items():
        img.filepath_raw = os.path.join(tmpdir, f"{sid}_{k}.png")
        img.file_format = "PNG"
        img.save()
        img.source = "FILE"
        img.reload()

    # the final material: the four baked maps
    pm = bpy.data.materials.new(f"{sid.capitalize()}_Paint")
    pm.use_nodes = True
    nt = pm.node_tree
    b = principled(pm)
    def tex(img, colorspace):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        img.colorspace_settings.name = colorspace
        return n
    tc_ = tex(imgs["color"], "sRGB")
    nt.links.new(tc_.outputs["Color"], b.inputs["Base Color"])
    tr = tex(imgs["rough"], "Non-Color")
    tm = tex(imgs["metal"], "Non-Color")
    # glTF wants metal in blue and roughness in green of one image; the exporter packs them from these two
    nt.links.new(tr.outputs["Color"], b.inputs["Roughness"])
    nt.links.new(tm.outputs["Color"], b.inputs["Metallic"])
    tn = tex(imgs["normal"], "Non-Color")
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 1.0
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    body.data.materials.clear()
    body.data.materials.append(pm)
    for p in body.data.polygons:
        p.material_index = 0

    out = os.path.join(GAME, "assets", "ships3d", f"{sid}.glb")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=False,
                              export_cameras=False, export_lights=False, export_yup=True, export_tangents=True,
                              export_image_format="JPEG", export_jpeg_quality=90)
    print("EXPORTED", out, os.path.getsize(out))

for sid in SHIPS:
    main_ship(sid)
print("DONE")
