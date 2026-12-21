"""Makes one Earth texture set (20 tileable materials: albedo, normal, roughness) for the Mission 1 three-way test.

  blender -b --factory-startup -t 6 --python earth_tex.py -- --style A|B|C --out <folder> [--size 1024] [--only grass,rock]

  A  Blender only: every material is a procedural node recipe, baked flat.
  B  OpenAI images: each AI swatch is made tileable, and its normal + roughness are baked from its own shading.
  C  Stratum 512x (Pat's pack, not ours to share): albedo, normal and smoothness converted from the pack's LabPBR maps.
"""
import bpy, os, sys, math
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(HERE)), "AB Test", "scripts"))
from ab_kit import G, reset, setup_cycles, principled, hexcol

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
arg = lambda f, d=None: argv[argv.index(f) + 1] if f in argv else d
STYLE = arg("--style", "A")
OUT = arg("--out")
SIZE = int(arg("--size", "1024"))
ONLY = arg("--only", "")
AI = os.path.join(os.path.dirname(HERE), "ai_images")
STRATUM = r"D:\GODOT - Hard Drive Assetts\GODOT - Assets\stratum512x\assets\minecraft\textures\block"
os.makedirs(OUT, exist_ok=True)

SLOTS = ["grass", "crop", "soil", "forest", "rock", "sand", "snow", "paving", "asphalt", "plaster", "stonewall", "brick",
         "planks", "concrete", "rooftile", "slate", "metal", "bark", "leaves", "straw"]
if ONLY:
    SLOTS = [s for s in SLOTS if s in ONLY.split(",")]

STRATUM_MAP = {"grass": "grass_block_top", "crop": "hay_block_top", "soil": "farmland_moist", "forest": "podzol_top",
               "rock": "stone", "sand": "sand", "snow": "snow", "paving": "smooth_stone", "asphalt": "black_concrete_powder",
               "plaster": "white_concrete", "stonewall": "stone_bricks", "brick": "bricks", "planks": "spruce_planks",
               "concrete": "gray_concrete", "rooftile": "red_terracotta", "slate": "deepslate_tiles", "metal": "iron_block",
               "bark": "oak_log", "leaves": "moss_block", "straw": "hay_block_side"}


def save(arr, path):
    """arr: HxWx4 float 0..1 (row 0 = bottom, Blender order)."""
    h, w = arr.shape[:2]
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=False)
    img.pixels.foreach_set(np.ascontiguousarray(arr, dtype=np.float32).ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def load(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(img)
    return a


def tileable(a):
    h, w = a.shape[:2]
    sh = np.roll(np.roll(a, h // 2, 0), w // 2, 1)
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.maximum(np.abs(xx / (w - 1) - 0.5), np.abs(yy / (h - 1) - 0.5)) * 2.0
    m = np.clip((1.0 - d) / 0.3, 0.0, 1.0)
    m = (m * m * (3 - 2 * m))[..., None]
    out = a * m + sh * (1.0 - m)
    out[..., 3] = 1.0
    return out


# ----------------------------------------------------------------------------------------------- C: Stratum
def do_stratum(slot):
    base = os.path.join(STRATUM, STRATUM_MAP[slot])
    col = load(base + ".png")
    nrm = load(base + "_n.png")
    spec = load(base + "_s.png")
    if col[..., 3].min() < 0.99:                 # cut-out textures: fill the holes with their own average color
        a = col[..., 3:4]
        avg = (col[..., :3] * a).sum((0, 1)) / max(1e-3, a.sum())
        col[..., :3] = col[..., :3] * a + avg * (1 - a)
    col[..., 3] = 1.0
    # LabPBR: normal XY in R,G (DirectX, so green is flipped for Godot's OpenGL convention), AO in B, height in A
    x = nrm[..., 0] * 2 - 1
    y = -(nrm[..., 1] * 2 - 1)
    z = np.sqrt(np.clip(1 - x * x - y * y, 0, 1))
    n = np.stack([x * 0.5 + 0.5, y * 0.5 + 0.5, z * 0.5 + 0.5, np.ones_like(x)], -1)
    ao = nrm[..., 2:3]
    col[..., :3] *= (0.55 + 0.45 * ao)
    rough = 1.0 - spec[..., 0:1]                 # perceptual smoothness -> roughness
    metal = (spec[..., 1:2] > 229.5 / 255).astype(np.float32)
    r = np.concatenate([rough, rough, rough, np.ones_like(rough)], -1)
    m = np.concatenate([metal, metal, metal, np.ones_like(metal)], -1)
    save(col, os.path.join(OUT, f"{slot}_albedo.png"))
    save(n, os.path.join(OUT, f"{slot}_normal.png"))
    save(r, os.path.join(OUT, f"{slot}_rough.png"))
    if metal.max() > 0:
        save(m, os.path.join(OUT, f"{slot}_metal.png"))


# ----------------------------------------------------------------------------------------------- A: recipes
C = lambda h: hexcol(h)[:3]


def recipe(g, slot):
    """Returns (color socket, height socket, roughness socket). g.pos = UV scaled to repeats of the tile."""
    v = g.uv
    S = lambda s: g.vmath("SCALE", v, scale=s)
    n = lambda sc, det=6.0, r=0.6, seed=0.0, vec=None, dist=0.0: g.noise(sc, det, r, seed, vec=vec or v, dist=dist)
    vor = lambda sc, feat="F1", rnd=1.0, vec=None: g.voronoi(sc, feat, rnd, vec=vec or v)
    stretch = lambda sx, sy: g.vmath("MULTIPLY", v, (sx, sy, 1.0))
    if slot == "grass":
        blades = n(140.0, 3.0, 0.5, 1.0, vec=stretch(1.0, 0.35))
        clump = n(9.0, 6.0, 0.6, 2.0)
        col = g.ramp(g.math("MULTIPLY_ADD", blades, 0.6, g.math("MULTIPLY", clump, 0.4)),
                     [(0.3, C("#2f5a16")), (0.5, C("#4f7d22")), (0.7, C("#7fa23a"))])
        soil = g.ramp(n(40.0, 4.0, 0.6, 3.0), [(0.68, 0.0), (0.74, 1.0)])
        col = g.mix(soil, col, C("#4a3a22"))
        return col, blades, g.val(0.92)
    if slot == "crop":
        rows = g.wave(22.0, "BANDS", "X", 2.0, vec=v)
        stalk = n(120.0, 3.0, 0.5, 4.0, vec=stretch(1.0, 0.2))
        col = g.ramp(g.math("MULTIPLY_ADD", rows, 0.35, g.math("MULTIPLY", stalk, 0.65)),
                     [(0.25, C("#8c6f2a")), (0.5, C("#c9a24a")), (0.75, C("#e2c56a"))])
        green = g.ramp(n(5.0, 4.0, 0.6, 5.0), [(0.62, 0.0), (0.72, 0.5)])
        col = g.mix(green, col, C("#7d8f3a"))
        return col, g.math("MULTIPLY_ADD", rows, 0.5, stalk), g.val(0.85)
    if slot == "soil":
        furrow = g.wave(14.0, "BANDS", "X", 1.5, vec=v)
        clods = vor(45.0).outputs["Distance"]
        grain = n(60.0, 8.0, 0.65, 6.0)
        col = g.ramp(g.math("MULTIPLY_ADD", furrow, 0.5, g.math("MULTIPLY", grain, 0.5)),
                     [(0.2, C("#2c1f14")), (0.55, C("#4e3824")), (0.85, C("#6d5236"))])
        return col, g.math("ADD", furrow, g.math("MULTIPLY", clods, 0.3)), g.val(0.95)
    if slot == "forest":
        leaves = vor(28.0, "F1").outputs["Color"]
        needles = n(160.0, 2.0, 0.5, 7.0, vec=stretch(0.25, 1.0), dist=3.0)
        moss = g.ramp(n(6.0, 5.0, 0.6, 8.0), [(0.6, 0.0), (0.7, 1.0)])
        col = g.mix(1.0, g.ramp(g.bw(leaves), [(0.0, C("#3a2614")), (0.5, C("#6b4320")), (1.0, C("#8d6a32"))]),
                    g.ramp(needles, [(0.3, 0.6), (0.7, 1.1)]), "MULTIPLY")
        col = g.mix(moss, col, C("#3f5a22"))
        return col, g.math("ADD", g.bw(leaves), needles), g.val(0.9)
    if slot in ("rock", "stonewall"):
        if slot == "stonewall":
            br = g.N.new("ShaderNodeTexBrick")
            br.inputs["Scale"].default_value = 4.0
            br.inputs["Mortar Size"].default_value = 0.025
            br.inputs["Brick Width"].default_value = 0.7
            br.inputs["Row Height"].default_value = 0.32
            br.inputs["Color1"].default_value = (*C("#a59c8a"), 1)
            br.inputs["Color2"].default_value = (*C("#8e8a80"), 1)
            br.inputs["Mortar"].default_value = (*C("#5d5850"), 1)
            g.link(v, br.inputs["Vector"])
            grain = n(30.0, 8.0, 0.65, 9.0)
            col = g.mix(1.0, br.outputs["Color"], g.ramp(grain, [(0.3, 0.8), (0.7, 1.12)]), "MULTIPLY")
            return col, g.math("SUBTRACT", 1.0, br.outputs["Fac"]), g.val(0.85)
        cracks = g.ramp(vor(6.0, "DISTANCE_TO_EDGE").outputs["Distance"], [(0.0, 1.0), (0.03, 0.0)])
        grain = n(25.0, 10.0, 0.7, 10.0)
        lichen = g.ramp(n(18.0, 5.0, 0.6, 11.0), [(0.66, 0.0), (0.7, 1.0)])
        col = g.ramp(grain, [(0.3, C("#5e5d5a")), (0.55, C("#87847d")), (0.8, C("#a9a59b"))])
        col = g.mix(lichen, col, C("#a0a46a"))
        col = g.mix(cracks, col, C("#2e2c2a"))
        return col, g.math("SUBTRACT", grain, cracks), g.val(0.88)
    if slot == "sand":
        grain = n(200.0, 3.0, 0.5, 12.0)
        rip = g.wave(9.0, "BANDS", "Y", 4.0, vec=v)
        peb = g.ramp(vor(70.0).outputs["Distance"], [(0.0, 1.0), (0.12, 0.0)])
        col = g.ramp(g.math("MULTIPLY_ADD", grain, 0.7, g.math("MULTIPLY", rip, 0.3)), [(0.3, C("#b39467")), (0.7, C("#dcc293"))])
        col = g.mix(g.math("MULTIPLY", peb, 0.4), col, C("#7d725f"))
        return col, g.math("ADD", rip, peb), g.val(0.95)
    if slot == "snow":
        drift = n(4.0, 6.0, 0.6, 13.0)
        fine = n(90.0, 3.0, 0.5, 14.0)
        col = g.ramp(g.math("MULTIPLY_ADD", drift, 0.7, g.math("MULTIPLY", fine, 0.3)), [(0.3, C("#c9d6e6")), (0.7, C("#f4f7fb"))])
        return col, drift, g.val(0.55)
    if slot in ("paving", "brick", "rooftile", "slate", "planks", "concrete", "metal"):
        P = {"paving": (4.0, 0.5, 0.5, 0.015, "#a9aaa5", "#9a9b96", "#4f504c", 0.5),
             "brick": (8.0, 0.5, 0.25, 0.03, "#a4513a", "#8a3f2e", "#b9b3a6", 0.5),
             "rooftile": (8.0, 0.5, 0.3, 0.02, "#b5512f", "#9a3f25", "#5a2416", 0.5),
             "slate": (7.0, 0.45, 0.3, 0.02, "#46505c", "#3a424c", "#1c2128", 0.5),
             "planks": (6.0, 3.0, 0.17, 0.012, "#8f2e22", "#7a2a20", "#2c1c16", 0.0),
             "concrete": (3.0, 0.8, 0.4, 0.006, "#a2a4a5", "#9c9e9f", "#76797b", 0.0),
             "metal": (10.0, 1.0, 1.0, 0.0, "#b1b6bc", "#a9aeb4", "#8c9198", 0.0)}[slot]
        sc, bw, rh, mortar, c1, c2, cm, off = P
        br = g.N.new("ShaderNodeTexBrick")
        br.inputs["Scale"].default_value = sc
        br.inputs["Mortar Size"].default_value = mortar
        br.inputs["Brick Width"].default_value = bw
        br.inputs["Row Height"].default_value = rh
        br.inputs["Color1"].default_value = (*C(c1), 1)
        br.inputs["Color2"].default_value = (*C(c2), 1)
        br.inputs["Mortar"].default_value = (*C(cm), 1)
        br.offset = off
        vec = stretch(1.0, 1.0) if slot != "planks" else g.vmath("MULTIPLY", v, (1.0, 1.0, 1.0))
        g.link(vec, br.inputs["Vector"])
        grain = n(40.0, 8.0, 0.6, 15.0, vec=stretch(1.0, 6.0) if slot == "planks" else None)
        col = g.mix(1.0, br.outputs["Color"], g.ramp(grain, [(0.3, 0.82), (0.7, 1.12)]), "MULTIPLY")
        height = g.math("SUBTRACT", 1.0, br.outputs["Fac"])
        if slot == "metal":
            corr = g.wave(30.0, "BANDS", "X", 0.0, vec=v)
            rust = g.ramp(n(6.0, 6.0, 0.65, 16.0), [(0.6, 0.0), (0.72, 1.0)])
            col = g.mix(g.math("MULTIPLY", rust, 0.7), col, C("#7a4a2a"))
            height = corr
        if slot == "planks":
            wear = g.ramp(n(8.0, 7.0, 0.7, 17.0), [(0.55, 0.0), (0.68, 1.0)])
            col = g.mix(wear, col, C("#8a8277"))
        stain = g.ramp(n(3.0, 5.0, 0.6, 18.0), [(0.55, 0.0), (0.8, 0.35)])
        col = g.mix(stain, col, C("#3a3632"))
        rough = {"metal": 0.45, "slate": 0.55, "rooftile": 0.75}.get(slot, 0.88)
        return col, height, g.val(rough)
    if slot == "asphalt":
        grain = n(260.0, 3.0, 0.5, 19.0)
        agg = g.ramp(vor(150.0).outputs["Distance"], [(0.0, 1.0), (0.1, 0.0)])
        patch = g.ramp(n(3.0, 4.0, 0.6, 20.0), [(0.58, 0.0), (0.64, 1.0)])
        col = g.ramp(grain, [(0.3, C("#24262a")), (0.7, C("#3e4146"))])
        col = g.mix(g.math("MULTIPLY", agg, 0.5), col, C("#6b6d70"))
        col = g.mix(patch, col, C("#18191b"))
        return col, g.math("ADD", grain, agg), g.val(0.9)
    if slot == "plaster":
        trowel = n(7.0, 8.0, 0.7, 21.0, dist=1.5)
        stain = g.ramp(n(2.5, 5.0, 0.6, 22.0), [(0.6, 0.0), (0.85, 1.0)])
        col = g.ramp(trowel, [(0.3, C("#cfcabd")), (0.7, C("#e6e2d6"))])
        col = g.mix(g.math("MULTIPLY", stain, 0.4), col, C("#8e877a"))
        return col, trowel, g.val(0.85)
    if slot == "bark":
        furrows = n(10.0, 8.0, 0.7, 23.0, vec=stretch(6.0, 0.6), dist=2.0)
        col = g.ramp(furrows, [(0.25, C("#251a12")), (0.55, C("#5a4733")), (0.8, C("#7d6b56"))])
        return col, furrows, g.val(0.93)
    if slot == "leaves":
        cells = vor(18.0, "F1", 1.0)
        edge = g.ramp(vor(18.0, "DISTANCE_TO_EDGE").outputs["Distance"], [(0.0, 0.0), (0.08, 1.0)])
        shade = g.ramp(g.bw(cells.outputs["Color"]), [(0.0, C("#24501f")), (0.5, C("#3f7a2c")), (1.0, C("#6fa23e"))])
        col = g.mix(1.0, shade, g.ramp(edge, [(0.0, 0.35), (1.0, 1.0)]), "MULTIPLY")
        return col, edge, g.val(0.7)
    if slot == "straw":
        fib = n(30.0, 6.0, 0.6, 24.0, vec=stretch(0.12, 1.0), dist=1.0)
        col = g.ramp(fib, [(0.3, C("#8f7330")), (0.55, C("#c9a54e")), (0.8, C("#e9d07a"))])
        return col, fib, g.val(0.9)
    raise KeyError(slot)


def b_recipe(g, slot):
    img = bpy.data.images.load(os.path.join(OUT, "_tile_" + slot + ".png"), check_existing=True)
    n = g.N.new("ShaderNodeTexImage")
    n.image = img
    g.link(g.uv, n.inputs["Vector"])
    lum = g.bw(n.outputs["Color"])
    return n.outputs["Color"], lum, g.math("MULTIPLY_ADD", lum, -0.3, 0.95, clamp=True)


BUMP = {"grass": 0.6, "crop": 0.6, "soil": 0.8, "forest": 0.7, "rock": 0.9, "sand": 0.4, "snow": 0.3, "paving": 0.6,
        "asphalt": 0.5, "plaster": 0.3, "stonewall": 0.8, "brick": 0.8, "planks": 0.7, "concrete": 0.4, "rooftile": 0.9,
        "slate": 0.7, "metal": 0.6, "bark": 1.0, "leaves": 0.8, "straw": 0.7}


def do_baked(slot):
    """A and B: bake a flat 1x1 plane with the slot's material into albedo, normal and roughness."""
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    bpy.ops.mesh.primitive_plane_add(size=1.0)
    plane = bpy.context.active_object
    m = bpy.data.materials.new(slot)
    try:
        m.use_nodes = True
    except Exception:
        pass
    plane.data.materials.append(m)
    g = G(m)
    if STYLE == "B":
        a = tileable(load(os.path.join(AI, slot + ".png")))
        save(a, os.path.join(OUT, "_tile_" + slot + ".png"))
        col, height, rough = b_recipe(g, slot)
    else:
        col, height, rough = recipe(g, slot)
    b = principled(m)
    nt = m.node_tree
    tgt = nt.nodes.new("ShaderNodeTexImage")
    nt.nodes.active = tgt
    sc = bpy.context.scene
    sc.render.bake.margin = 0
    out = {}
    for field, kind in (("albedo", "DIFFUSE"), ("normal", "NORMAL"), ("rough", "ROUGHNESS")):
        img = bpy.data.images.new(f"{slot}_{field}", SIZE, SIZE, alpha=False, is_data=field != "albedo")
        tgt.image = img
        for k in ("Base Color", "Normal", "Roughness"):
            for l in list(b.inputs[k].links):
                nt.links.remove(l)
        if field == "albedo":
            nt.links.new(col, b.inputs["Base Color"])
            sc.render.bake.use_pass_direct = False
            sc.render.bake.use_pass_indirect = False
            sc.render.bake.use_pass_color = True
        elif field == "normal":
            nt.links.new(g.bump(height, BUMP[slot], 0.004), b.inputs["Normal"])
        else:
            nt.links.new(rough, b.inputs["Roughness"])
        bpy.ops.object.bake(type=kind)
        out[field] = np.array(img.pixels[:], dtype=np.float32).reshape(SIZE, SIZE, 4)
    for field, a in out.items():
        if STYLE == "A":
            a = tileable(a)
        a[..., 3] = 1.0
        save(a, os.path.join(OUT, f"{slot}_{field}.png"))
    if STYLE == "B":
        os.remove(os.path.join(OUT, "_tile_" + slot + ".png"))


reset()
if STYLE in ("A", "B"):
    setup_cycles(1)
for s in SLOTS:
    if STYLE == "C":
        do_stratum(s)
    else:
        do_baked(s)
    print("SLOT", STYLE, s)
print("DONE")
