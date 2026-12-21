"""Builds one model of the A/B test, paints it, bakes it and exports a .glb (+ a quick preview render).

  blender -b --factory-startup -t 6 --python build_ab.py -- --model tyrant|bowl --variant A|B|none [--size 4096]

  --variant none   geometry only, flat colors, quick preview (for shaping)
  --variant A      Blender only: procedural paint (paints.paint_A_*)
  --variant B      OpenAI images: the AI swatches, wing and emblem (paints.paint_B_*)
"""
import bpy, os, sys, math, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib
import ab_kit, models_hd, paints
for m in (ab_kit, models_hd, paints):
    importlib.reload(m)
from ab_kit import *
from mathutils import Vector

BASE = os.path.dirname(HERE)
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(flag, default=None):
    return argv[argv.index(flag) + 1] if flag in argv else default


MODEL = arg("--model", "tyrant")
VAR = arg("--variant", "none")
NAME = {"tyrant": "Brood_HiveTyrant", "bowl": "zuzu", "zuzu": "zuzu_only"}[MODEL]
SIZE = int(arg("--size", "4096" if MODEL == "tyrant" else "2048"))
GLB = os.path.join(BASE, "glb")
TEX = os.path.join(BASE, "tex")
REN = os.path.join(BASE, "renders")
for d in (GLB, TEX, REN):
    os.makedirs(d, exist_ok=True)
t0 = time.time()


def make_tileable(name):
    """AI swatches are 'seamless' by request only; blend in a half-shifted copy so the edges really wrap."""
    import numpy as np
    dst = os.path.join(TEX, f"{name}_tile.png")
    if os.path.exists(dst):
        return dst
    img = bpy.data.images.load(os.path.join(BASE, "ai_images", f"{name}.png"))
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    sh = np.roll(np.roll(px, h // 2, 0), w // 2, 1)
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.maximum(np.abs(xx / (w - 1) - 0.5), np.abs(yy / (h - 1) - 0.5)) * 2.0
    m = np.clip((1.0 - d) / 0.3, 0.0, 1.0)
    m = m * m * (3 - 2 * m)
    out = px * m[..., None] + sh * (1.0 - m[..., None])
    out[..., 3] = 1.0
    o = bpy.data.images.new(f"{name}_tile", w, h, alpha=False)
    o.pixels.foreach_set(out.astype(np.float32).ravel())
    o.filepath_raw = dst
    o.file_format = "PNG"
    o.save()
    print("TILEABLE", dst)
    return dst


def ai_wing_image(w=2048, h=1024):
    """The AI wing, cropped to its alpha and stretched over the wing's UV rectangle."""
    import numpy as np
    img = bpy.data.images.load(os.path.join(BASE, "ai_images", "tyrant_wing.png"))
    W, H = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)
    ys, xs = np.where(px[..., 3] > 0.04)
    crop = px[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy()
    ch, cw = crop.shape[:2]
    o = bpy.data.images.new("wing_B", cw, ch, alpha=True)
    o.pixels.foreach_set(crop.ravel())
    o.scale(w, h)
    p = os.path.join(TEX, f"{NAME}_B_wing.png")
    o.filepath_raw = p
    o.file_format = "PNG"
    o.save()
    o.source = "FILE"
    o.reload()
    return o


def bake_wing_A(wing, mem_mat, w=2048, h=1024):
    """Bakes the procedural wing (color + alpha, in UV space) into one RGBA image."""
    import numpy as np
    setup_cycles(4)
    col_sock, alpha_sock = paints.paint_A_membrane(mem_mat)
    nt = mem_mat.node_tree
    b = principled(mem_mat)
    imgs = {"c": bpy.data.images.new("wingA_c", w, h, alpha=False), "a": bpy.data.images.new("wingA_a", w, h, alpha=False)}
    dummy = bpy.data.images.new("wing_dummy", 16, 16)
    for s in wing.material_slots:
        m = s.material
        node = m.node_tree.nodes.get("BAKE_TARGET") or m.node_tree.nodes.new("ShaderNodeTexImage")
        node.name = "BAKE_TARGET"
        node.image = dummy
        m.node_tree.nodes.active = node
    tgt = nt.nodes.get("BAKE_TARGET")
    bpy.ops.object.select_all(action="DESELECT")
    wing.select_set(True)
    bpy.context.view_layer.objects.active = wing
    sc = bpy.context.scene
    sc.render.bake.margin = 4
    for key, sock in (("c", col_sock), ("a", alpha_sock)):
        tgt.image = imgs[key]
        nt.nodes.active = tgt
        for l in list(b.inputs["Emission Color"].links):
            nt.links.remove(l)
        nt.links.new(sock, b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = 1.0
        bpy.ops.object.bake(type="EMIT")
    c = np.array(imgs["c"].pixels[:], dtype=np.float32).reshape(h, w, 4)
    a = np.array(imgs["a"].pixels[:], dtype=np.float32).reshape(h, w, 4)
    c[..., 3] = a[..., 0]
    o = bpy.data.images.new("wing_A", w, h, alpha=True)
    o.pixels.foreach_set(c.ravel())
    p = os.path.join(TEX, f"{NAME}_A_wing.png")
    o.filepath_raw = p
    o.file_format = "PNG"
    o.save()
    o.source = "FILE"
    o.reload()
    return o


def zuzu_iris_image(var):
    import numpy as np
    if var == "B":
        # the AI eye, with everything outside the iris turned into clean white so the edges of the eyeball stay white
        src = bpy.data.images.load(os.path.join(BASE, "ai_images", "zuzu_iris.png"))
        w, h = src.size
        a = np.array(src.pixels[:], dtype=np.float32).reshape(h, w, 4)
        yy, xx = np.mgrid[0:h, 0:w]
        r = np.sqrt(((xx / (w - 1)) * 2 - 1) ** 2 + ((yy / (h - 1)) * 2 - 1) ** 2)
        k = np.clip((r - 0.86) / 0.06, 0.0, 1.0)[..., None]
        k = np.maximum(k, 1.0 - a[..., 3:4])        # the AI left the corners see-through: they are white too
        a[..., :3] = a[..., :3] * (1 - k) + np.array([0.94, 0.94, 0.95], np.float32) * k
        a[..., 3] = 1.0
        img = bpy.data.images.new("zuzu_iris_B", w, h, alpha=False)
        img.pixels.foreach_set(a.ravel())
        p = os.path.join(TEX, "zuzu_iris_B.png")
        img.filepath_raw = p
        img.file_format = "PNG"
        img.save()
        return img
    n = 512
    yy, xx = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
    r = np.sqrt(xx * xx + yy * yy)
    ang = np.arctan2(yy, xx)
    streak = 0.85 + 0.15 * np.sin(ang * 60) * np.sin(ang * 23 + r * 9)
    col = np.ones((n, n, 4), np.float32)
    iris = r < 0.86
    g = np.clip(1.0 - (r / 0.86) ** 2 * 0.55, 0, 1) * streak
    col[iris, 0] = 0.05 * g[iris]
    col[iris, 1] = 0.55 * g[iris]
    col[iris, 2] = 0.12 * g[iris]
    ring = (r > 0.78) & (r < 0.86)
    col[ring, :3] *= 0.45
    col[r < 0.33, :3] = 0.01
    glint = ((xx + 0.35) ** 2 + (yy - 0.4) ** 2) < 0.012
    col[glint, :3] = 1.0
    col[r >= 0.86, :3] = 0.93
    img = bpy.data.images.new("zuzu_iris_A", n, n, alpha=False)
    img.pixels.foreach_set(col.ravel())
    p = os.path.join(TEX, "zuzu_iris_A.png")
    img.filepath_raw = p
    img.file_format = "PNG"
    img.save()
    return img


# ------------------------------------------------------------------------------------------------- quick render
def preview(root, tag, shots):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 32
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 960, 640
    w = bpy.data.worlds.new("W")
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = hexcol("#1a2440")
    bg.inputs["Strength"].default_value = 0.7
    for nm, rot, e, col in (("Key", (50, 10, 140), 3.5, "#fff1e0"), ("Rim", (-60, 0, -30), 2.5, "#8fb4ff"),
                            ("Fill", (70, 0, 40), 0.8, "#c9d6ff")):
        ld = bpy.data.lights.new(nm, "SUN")
        ld.energy = e
        ld.color = hexcol(col)[:3]
        ob = bpy.data.objects.new(nm, ld)
        sc.collection.objects.link(ob)
        ob.rotation_euler = [math.radians(a) for a in rot]
    cd = bpy.data.cameras.new("Cam")
    cd.lens = 50
    cd.clip_end = 1000
    cam = bpy.data.objects.new("Cam", cd)
    sc.collection.objects.link(cam)
    sc.camera = cam
    objs = [o for o in root.children_recursive if o.type == "MESH"]
    if "--fish" in argv:
        # close-ups of Zuzu alone: hide the ship around him
        fish = bpy.data.objects["Zuzu"]
        keep = set(fish.children_recursive) | {fish}
        for o in objs:
            o.hide_render = o not in keep
        objs = [o for o in objs if o in keep]
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for o in objs:
        for v in o.bound_box:
            p = o.matrix_world @ Vector(v)
            lo = Vector(map(min, lo, p))
            hi = Vector(map(max, hi, p))
    c = (lo + hi) / 2
    rad = (hi - lo).length / 2
    for name, az, el, k in shots:
        d = rad * k
        a, e = math.radians(az), math.radians(el)
        loc = c + Vector((math.sin(a) * math.cos(e) * d, math.cos(a) * math.cos(e) * d, math.sin(e) * d))
        cam.location = loc
        cam.rotation_euler = (c - loc).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(REN, f"{tag}{'_fish' if '--fish' in argv else ''}_{name}.png")
        bpy.ops.render.render(write_still=True)
        print("RENDERED", sc.render.filepath)


def soft_skin(m):
    """Zuzu's skin in Blender renders: a little light bleeding through, like the soft look of the references.
    (The game adds its own rim light and glow; glTF carries neither.)"""
    b = principled(m)
    for key, val in (("Subsurface Weight", 0.35), ("Subsurface Scale", 0.04)):
        if key in b.inputs:
            b.inputs[key].default_value = val
    if "Subsurface Radius" in b.inputs:
        b.inputs["Subsurface Radius"].default_value = (1.0, 0.35, 0.12)


def preview_zuzu(root, tag):
    """Studio renders of Zuzu from the same angles as Matticus's reference pictures (dark navy backdrop, soft light)."""
    sc = bpy.context.scene
    fish = bpy.data.objects["Zuzu"]
    fish.animation_data_clear()
    fish.location = (0, 0, 0)
    fish.rotation_euler = (0, 0, 0)
    sc.frame_set(40)
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 64
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 640, 600
    w = bpy.data.worlds.new("Studio")
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    cam_bg = nt.nodes.new("ShaderNodeBackground")
    cam_bg.inputs["Color"].default_value = hexcol("#0d1b2a")
    amb = nt.nodes.new("ShaderNodeBackground")
    amb.inputs["Color"].default_value = hexcol("#d8dde8")
    amb.inputs["Strength"].default_value = 0.55
    lp = nt.nodes.new("ShaderNodeLightPath")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs["Fac"])
    nt.links.new(amb.outputs[0], mix.inputs[1])
    nt.links.new(cam_bg.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    cd = bpy.data.cameras.new("Cam")
    cd.lens = 70
    cam = bpy.data.objects.new("Cam", cd)
    sc.collection.objects.link(cam)
    sc.camera = cam
    lights = []
    for nm, e, col, ang in (("Key", 2.6, "#fff6ec", 35), ("Fill", 0.9, "#dfe8ff", 60), ("Rim", 1.6, "#ffe9d0", 20)):
        ld = bpy.data.lights.new(nm, "SUN")
        ld.energy = e
        ld.color = hexcol(col)[:3]
        ld.angle = math.radians(ang)
        ob = bpy.data.objects.new(nm, ld)
        sc.collection.objects.link(ob)
        lights.append(ob)
    c = Vector((0, -0.08, 0.03))
    for name, az, el in (("a_front", -38, 6), ("b_side", -105, 8), ("c_rear", 150, 14), ("d_rear2", -150, 10)):
        a, e = math.radians(az), math.radians(el)
        d = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
        cam.location = c + d * 3.0
        cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
        # light rig follows the camera: key from the upper right of the view, fill from the left, rim from behind
        right = d.cross(Vector((0, 0, 1))).normalized()
        for ob, dirv in zip(lights, (d * 0.7 - right * 0.5 + Vector((0, 0, 0.75)), d * 0.6 + right * 0.8 + Vector((0, 0, 0.1)),
                                     -d * 0.8 + right * 0.2 + Vector((0, 0, 0.6)))):
            ob.rotation_euler = (-dirv).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(REN, f"{tag}_{name}.png")
        bpy.ops.render.render(write_still=True)
        print("RENDERED", sc.render.filepath)


# ------------------------------------------------------------------------------------------------- main
reset()
if MODEL == "tyrant":
    root, anim, roles, extra = models_hd.build_tyrant()
    shots = [("front", 25, 28, 2.4), ("side", 90, 12, 2.4), ("top", 0, 80, 2.4), ("rear", 200, 25, 2.4)]
elif MODEL == "zuzu":
    # the fish alone (no ship): a quick loop for getting his look right
    import zuzu_fish
    importlib.reload(zuzu_fish)
    M_ = mats("Bowl", models_hd.BOWL_MATS)
    root = empty("ZuzuOnly")
    anim = Anim(frames=192)
    zuzu_fish.build_zuzu(M_, root, anim)
    roles, extra = ("fish", "fin", "lip", "lid", "liner"), {"mats": M_}
    shots = []
else:
    root, anim, roles, extra = models_hd.build_bowl()
    shots = [("front", 30, 22, 2.6), ("rear", 160, 25, 2.6), ("side", 90, 5, 2.6), ("top", 180, 75, 2.6)]
anim.bake()
bpy.context.view_layer.update()
meshes = [o for o in root.children_recursive if o.type == "MESH"]
print("STATS", NAME, "objects", len(meshes), "tris", count_tris(meshes))

if VAR in ("A", "B"):
    if VAR == "B":
        for n in {"tyrant": ("tyrant_chitin", "tyrant_bone", "tyrant_sac"), "zuzu": ("zuzu_scales", "zuzu_fin"),
                  "bowl": ("bowl_orange", "bowl_lilac", "bowl_mech", "bowl_jelly", "zuzu_scales", "zuzu_fin")}[MODEL]:
            make_tileable(n)
    # Zuzu gets a texture of his own (he is small next to the ship, and would get very few pixels of a shared one)
    FISH_ROLES = ("fish", "fin", "lip", "lid", "liner") if MODEL == "bowl" else ()
    fish_roles_all = FISH_ROLES
    roles = tuple(r for r in roles if r not in FISH_ROLES)
    bake_objs = [o for o in meshes if any(s.material and s.material.get("role") in roles for s in o.material_slots)]
    unwrap(bake_objs, roles)
    style = {("tyrant", "A"): paints.paint_A_tyrant, ("tyrant", "B"): paints.paint_B_tyrant,
             ("bowl", "A"): paints.paint_A_bowl, ("bowl", "B"): paints.paint_B_bowl,
             ("zuzu", "A"): paints.paint_A_bowl, ("zuzu", "B"): paints.paint_B_bowl}[(MODEL, VAR)]
    tag = f"{NAME}_{VAR}"
    imgs, paths = bake_maps(bake_objs, roles, tag, SIZE, style, TEX)
    mapping = {}
    main = textured_material(f"{tag}_Paint", imgs, emit_strength=2.2 if MODEL == "tyrant" else (1.0 if MODEL == "zuzu" else 2.5))
    if MODEL == "zuzu":
        soft_skin(main)
    for r in roles:
        mapping[r] = main
    if FISH_ROLES:
        fish_objs = [o for o in meshes if any(s.material and s.material.get("role") in FISH_ROLES for s in o.material_slots)]
        unwrap(fish_objs, FISH_ROLES)
        fimgs, _ = bake_maps(fish_objs, FISH_ROLES, f"{tag}_Zuzu", 2048, style, TEX)
        fmat = textured_material(f"{tag}_ZuzuPaint", fimgs, emit_strength=1.0)
        soft_skin(fmat)
        for r in FISH_ROLES:
            mapping[r] = fmat
    if MODEL == "tyrant":
        mem = extra["mats"]["membrane"]
        wing_img = bake_wing_A(extra["wings"][0], mem) if VAR == "A" else ai_wing_image()
        wm = textured_material(f"{tag}_Wing", {"color": wing_img}, alpha_img=True, double=True)
        principled(wm).inputs["Roughness"].default_value = 0.3
        mapping["membrane"] = wm
    if MODEL in ("bowl", "zuzu"):
        # Zuzu's eyes: a green iris image on the front of each eyeball (A: drawn by numpy, B: painted by the AI)
        mapping["iris"] = textured_material(f"{tag}_ZuzuEye", {"color": zuzu_iris_image(VAR)})
        eb = principled(mapping["iris"])
        eb.inputs["Roughness"].default_value = 0.3
        # a little glow of their own, so the whites stay white on the dark side of the eye
        tex_node = [n for n in mapping["iris"].node_tree.nodes if n.type == "TEX_IMAGE"][0]
        mapping["iris"].node_tree.links.new(tex_node.outputs["Color"], eb.inputs["Emission Color"])
        eb.inputs["Emission Strength"].default_value = 0.35
        for n in mapping["iris"].node_tree.nodes:
            if n.type == "TEX_IMAGE":
                n.extension = "EXTEND"
    swap_materials(meshes, mapping)
    if MODEL == "bowl" and VAR == "B":
        # the AI squadron emblem as a sticker on both side plates
        emb = bpy.data.images.load(os.path.join(BASE, "ai_images", "zuzu_emblem.png"))
        dm = textured_material(f"{tag}_Emblem", {"color": emb}, alpha_img=True)
        principled(dm).inputs["Roughness"].default_value = 0.35
        band = [o for o in meshes if o.name == "Band"][0]
        for s in (1, -1):
            b = MB({"decal": dm})
            # a square sticker facing out, u running front-to-back so the text reads right on both sides
            b.grid(1, 1, lambda u, v, s=s: Vector((s * 1.158, (0.17 - 0.34 * u) * (-s), -0.15 + 0.3 * v)), "decal", uv=True)
            ob = b.obj(f"Emblem_{'R' if s > 0 else 'L'}", root, keep_normals=True)
            ob.data.polygons[0].use_smooth = False
            n = ob.data.polygons[0].normal
            if n.x * s < 0:
                ob.data.flip_normals()
    out = os.path.join(GLB, f"{NAME}_{VAR}.glb")
    export_glb(out, root)
    if MODEL == "zuzu":
        preview_zuzu(root, f"zuzu_{VAR}")
    else:
        preview(root, f"{MODEL}_{VAR}", shots)
else:
    preview(root, f"{MODEL}_shape", shots)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BASE, "blend", f"{MODEL}_{VAR}.blend"))
print("DONE in %.0f s" % (time.time() - t0))
