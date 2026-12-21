"""Paints ships and enemy units: detail is made with Blender shader nodes, baked with Cycles into real textures
(color, roughness, metal, normal, and glow for the Null), and exported back to the game as a textured .glb.

  blender -b --factory-startup -t 4 --python tools/blender/paint_ships.py -- --ship ines,juno      pilot ships
  blender ... paint_ships.py -- --unit Brood_Gnasher,Null_Cipher [--size 1024]                     enemy units
  blender ... paint_ships.py -- --unit brood     (or null, or all)                                 a whole faction

Three paint styles:
  panels   pilot ships: panel lines, panel-to-panel tint changes, grime, rust or dust, shadowed creases, bumpy seams.
           Each pilot has their own settings in PILOT_STYLE (a racer is clean and glossy, a salvage ship is rusty).
  organic  the Vhorr Brood: cracked chitin plates, mottled flesh, pitted bone. No straight lines.
  glass    the Null Concord: polished black glass with fine circuit traces, some of them glowing red.

Reads plain models from tools/blender/ship_sources/<id>.glb and tools/blender/unit_sources/<Model>.glb (copies of
the untextured Blender exports) and writes assets/ships3d/<id>.glb and assets/enemies3d/<Model>.glb.
Glowing parts, see-through parts, flames and screens keep their own materials (the game animates them).
"""
import bpy, os, sys, math, tempfile, addon_utils

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(flag, default=None):
    return argv[argv.index(flag) + 1] if flag in argv else default


KEEP = ("FX_", "Engine_Glow", "Screen_Face", "Canopy", "Thruster_Glow", "Bubble_Glass")

# pilot ships: (panel width, panel height, tint change 0-1, grime 0-1, rust 0-1, dust 0-1)
PILOT_STYLE = {
    "ines":   (1.05, 0.5, 0.5, 0.75, 0.12, 0.0),    # Bulwark: battered armor slabs
    "juno":   (1.7, 0.45, 0.3, 0.3, 0.0, 0.0),      # Tidebreaker: long clean board panels
    "ozzo":   (0.9, 0.75, 0.7, 0.85, 0.0, 0.25),    # Cairn: rough stone-like blocks
    "pixel":  (1.25, 0.62, 0.45, 0.6, 0.0, 0.0),    # Bitrunner (first test, kept)
    "sefa":   (1.3, 0.6, 0.25, 0.2, 0.0, 0.0),      # Lifeline: clean medical white
    "vexra":  (2.0, 0.8, 0.2, 0.15, 0.0, 0.0),      # Afterglow: stealth, almost seamless
    "hattie": (0.8, 0.4, 0.55, 0.8, 0.4, 0.0),      # Old Faithful: riveted, rusty vintage
    "tomas":  (1.25, 0.62, 0.45, 0.6, 0.0, 0.0),    # Whisper (first test, kept)
    "ylva":   (1.1, 0.55, 0.5, 0.8, 0.1, 0.0),      # Skaldbreaker: scorched bomber plates
    "nine":   (1.5, 0.7, 0.2, 0.15, 0.0, 0.0),      # Ninefold: clean drone
    "zuzu":   (1.4, 0.7, 0.3, 0.2, 0.0, 0.0),       # Bubblewing: toy-clean
    "rhys":   (1.25, 0.62, 0.45, 0.6, 0.0, 0.0),    # Redline (first test, kept)
    "priya":  (1.35, 0.7, 0.35, 0.25, 0.0, 0.0),    # Kite: tidy tactical panels
    "grek":   (0.75, 0.5, 0.9, 0.9, 0.55, 0.0),     # Anvil: mismatched salvage, lots of rust
    "mars":   (1.1, 0.55, 0.5, 0.6, 0.1, 0.6),      # Dust Devil: Mars dust everywhere
    "selk":   (1.6, 0.8, 0.25, 0.1, 0.0, 0.0),      # Chime: crystal, barely touched
}
BIG_UNITS = ("Brood_HiveTyrant", "Brood_Broodmaw", "Null_Arbiter", "Null_Monolith")


def principled(m):
    return next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)


def paintable(ob):
    if ob.type != "MESH" or ob.name.startswith(KEEP):
        return False
    if not ob.material_slots:
        return False
    for slot in ob.material_slots:
        m = slot.material
        b = principled(m) if m and m.node_tree else None
        if b is None:
            return False
        # real glow parts are left alone; a faint inner glow (crystal) still counts as paintable
        if b.inputs["Emission Strength"].default_value * max(b.inputs["Emission Color"].default_value[:3]) > 0.3:
            return False
        if b.inputs["Alpha"].default_value < 0.99:
            return False
    return True


# ---------------------------------------------------------------- small node helpers
class G:
    """Builds shader nodes in one material with short calls."""

    def __init__(self, m):
        self.nt = m.node_tree
        self.N = self.nt.nodes
        self.tc = self.N.new("ShaderNodeTexCoord")
        self.pos = self.tc.outputs["Object"]
        self.nrm = self.tc.outputs["Normal"]

    def link(self, a, b):
        self.nt.links.new(a, b)

    def val(self, v):
        n = self.N.new("ShaderNodeValue")
        n.outputs[0].default_value = v
        return n.outputs[0]

    def math(self, op, a, b=None, c=None, clamp=False):
        n = self.N.new("ShaderNodeMath")
        n.operation = op
        n.use_clamp = clamp
        for i, x in enumerate((a, b, c)):
            if x is None:
                continue
            if isinstance(x, (int, float)):
                n.inputs[i].default_value = x
            else:
                self.link(x, n.inputs[i])
        return n.outputs[0]

    def mix(self, fac, a, b, blend="MIX"):
        n = self.N.new("ShaderNodeMix")
        n.data_type = "RGBA"
        n.blend_type = blend
        for key, x in (("Factor", fac), ("A", a), ("B", b)):
            if isinstance(x, (int, float)):
                n.inputs[key].default_value = x
            elif isinstance(x, tuple):
                n.inputs[key].default_value = x if len(x) == 4 else (x[0], x[1], x[2], 1.0)
            else:
                self.link(x, n.inputs[key])
        return n.outputs["Result"]

    def ramp(self, fac, stops):
        n = self.N.new("ShaderNodeValToRGB")
        el = n.color_ramp.elements
        while len(el) < len(stops):
            el.new(0.5)
        for e, (p, c) in zip(el, stops):
            e.position = p
            e.color = c if isinstance(c, tuple) else (c, c, c, 1.0)
        self.link(fac, n.inputs[0])
        return n.outputs["Color"]

    def noise(self, scale, detail=6.0, rough=0.6, seed=0.0, vec=None):
        n = self.N.new("ShaderNodeTexNoise")
        if hasattr(n, "noise_dimensions"):
            n.noise_dimensions = "4D"
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        if "W" in n.inputs:
            n.inputs["W"].default_value = seed
        self.link(vec or self.pos, n.inputs["Vector"])
        return n.outputs["Fac"]

    def voronoi(self, scale, feature="DISTANCE_TO_EDGE", randomness=1.0):
        n = self.N.new("ShaderNodeTexVoronoi")
        n.voronoi_dimensions = "3D"
        n.feature = feature
        n.inputs["Scale"].default_value = scale
        n.inputs["Randomness"].default_value = randomness
        self.link(self.pos, n.inputs["Vector"])
        return n

    def ao(self, distance=0.35, dark=0.45):
        n = self.N.new("ShaderNodeAmbientOcclusion")
        n.inputs["Distance"].default_value = distance
        n.samples = 16
        return self.ramp(n.outputs["AO"], [(0.0, dark), (0.9, 1.0)])

    def triplanar_brick(self, width, height, mortar, tint):
        """Brick panels projected along each axis and blended by the surface direction.
        Returns (panel tint color ~1 on panels, seam mask 1 in seams)."""
        sep = self.N.new("ShaderNodeSeparateXYZ")
        self.link(self.pos, sep.inputs[0])
        an = self.N.new("ShaderNodeVectorMath")
        an.operation = "ABSOLUTE"
        self.link(self.nrm, an.inputs[0])
        sn = self.N.new("ShaderNodeSeparateXYZ")
        self.link(an.outputs[0], sn.inputs[0])
        px, py, pz = sep.outputs
        w = [self.math("POWER", sn.outputs[i], 4.0) for i in range(3)]
        total = self.math("ADD", self.math("ADD", w[0], w[1]), w[2])
        cols, facs = [], []
        for u, v in ((py, pz), (px, pz), (px, py)):
            comb = self.N.new("ShaderNodeCombineXYZ")
            self.link(u, comb.inputs[0])
            self.link(v, comb.inputs[1])
            br = self.N.new("ShaderNodeTexBrick")
            br.inputs["Scale"].default_value = 1.0
            br.inputs["Mortar Size"].default_value = mortar
            br.inputs["Mortar Smooth"].default_value = 0.35
            br.inputs["Brick Width"].default_value = width
            br.inputs["Row Height"].default_value = height
            br.inputs["Color1"].default_value = (1, 1, 1, 1)
            c2 = 1.0 - 0.3 * tint
            br.inputs["Color2"].default_value = (c2, c2, c2 + 0.02, 1)
            br.inputs["Mortar"].default_value = (0, 0, 0, 1)
            br.offset = 0.37
            br.offset_frequency = 3
            br.squash = 0.55
            br.squash_frequency = 2
            self.link(comb.outputs[0], br.inputs["Vector"])
            cols.append(br.outputs["Color"])
            facs.append(br.outputs["Fac"])
        color = None
        for cs, ws in zip(cols, w):
            sc = self.N.new("ShaderNodeVectorMath")
            sc.operation = "SCALE"
            self.link(cs, sc.inputs[0])
            self.link(ws, sc.inputs[3])
            if color is None:
                color = sc.outputs[0]
            else:
                ad = self.N.new("ShaderNodeVectorMath")
                ad.operation = "ADD"
                self.link(color, ad.inputs[0])
                self.link(sc.outputs[0], ad.inputs[1])
                color = ad.outputs[0]
        norm = self.N.new("ShaderNodeVectorMath")
        norm.operation = "SCALE"
        self.link(color, norm.inputs[0])
        self.link(self.math("DIVIDE", 1.0, total), norm.inputs[3])
        seam = None
        for fs, ws in zip(facs, w):
            t = self.math("MULTIPLY", fs, ws)
            seam = t if seam is None else self.math("ADD", seam, t)
        seam = self.math("DIVIDE", seam, total)
        return norm.outputs[0], seam

    def bump(self, height, strength, distance):
        n = self.N.new("ShaderNodeBump")
        n.inputs["Strength"].default_value = strength
        n.inputs["Distance"].default_value = distance
        self.link(height, n.inputs["Height"])
        return n.outputs["Normal"]


def base_of(m):
    b = principled(m)
    return (tuple(b.inputs["Base Color"].default_value), b.inputs["Roughness"].default_value,
            b.inputs["Metallic"].default_value)


# ---------------------------------------------------------------- the three paint styles
def paint_panels(m, seed, style):
    """Pilot ships. Returns dict(color, rough, metal, normal, emit=None)."""
    pw, ph, tint, grime, rust, dust = style
    base, rough0, metal0 = base_of(m)
    g = G(m)
    panels, seam = g.triplanar_brick(pw, ph, 0.013, tint)
    dirt = g.noise(3.5, 8.0, 0.62, seed)
    grime_c = g.ramp(dirt, [(0.42, 1.0), (0.75, 1.0 - 0.42 * grime)])
    col = g.mix(1.0, base, panels, "MULTIPLY")
    col = g.mix(seam, col, g.mix(1.0, col, (0.3, 0.3, 0.33), "MULTIPLY"))
    col = g.mix(1.0, col, grime_c, "MULTIPLY")
    rough = g.math("MULTIPLY_ADD", seam, 0.3, rough0)
    rough = g.math("MULTIPLY_ADD", dirt, 0.25 * (0.5 + grime), rough, clamp=True)
    metal = g.val(metal0)
    if rust > 0.0:
        patch = g.noise(2.2, 5.0, 0.7, seed + 7.0)
        fine = g.noise(18.0, 3.0, 0.5, seed + 3.0)
        mask = g.ramp(g.math("MULTIPLY_ADD", fine, 0.25, patch), [(0.62 - 0.22 * rust, 0.0), (0.78 - 0.18 * rust, 1.0)])
        # rust also creeps along the seams
        mask = g.math("MAXIMUM", mask, g.math("MULTIPLY", seam, 0.6 * rust))
        col = g.mix(mask, col, g.mix(fine, (0.28, 0.11, 0.05), (0.45, 0.22, 0.09)))
        rough = g.math("MAXIMUM", rough, g.math("MULTIPLY", mask, 0.9))
        metal = g.math("MULTIPLY", metal, g.math("SUBTRACT", 1.0, mask))
    if dust > 0.0:
        # dust settles on faces that point up, and in soft patches
        sep = g.N.new("ShaderNodeSeparateXYZ")
        g.link(g.nrm, sep.inputs[0])
        up = g.math("MULTIPLY", g.math("MAXIMUM", sep.outputs[2], 0.0), 0.8)
        patch = g.noise(1.6, 4.0, 0.6, seed + 11.0)
        mask = g.math("MULTIPLY", g.math("ADD", up, g.math("MULTIPLY", patch, 0.6)), dust, clamp=True)
        col = g.mix(mask, col, (0.62, 0.36, 0.2))
        rough = g.math("MAXIMUM", rough, g.math("MULTIPLY", mask, 0.85))
    col = g.mix(1.0, col, g.ao(0.35, 0.45), "MULTIPLY")
    normal = g.bump(g.math("SUBTRACT", 1.0, seam), 0.55, 0.012)
    return {"color": col, "rough": rough, "metal": metal, "normal": normal, "emit": None}


def paint_organic(m, seed, scale_hint):
    """The Brood: living armor. Chitin cracks into plates, flesh is wet and veined, bone is pitted and streaked."""
    base, rough0, metal0 = base_of(m)
    name = m.name.lower()
    g = G(m)
    k = 1.0 / max(0.6, scale_hint)        # big creatures get proportionally bigger plates
    cells = g.voronoi(5.0 * k, "DISTANCE_TO_EDGE", 1.0)
    crack = g.ramp(cells.outputs["Distance"], [(0.0, 1.0), (0.06, 0.0)])          # 1 in the cracks
    cellcol = g.voronoi(5.0 * k, "F1", 1.0)
    plate_tint = g.ramp(g.math("FRACT", g.math("MULTIPLY", cellcol.outputs["Distance"], 3.7)), [(0.0, 0.78), (1.0, 1.08)])
    mottle = g.noise(2.6 * k, 6.0, 0.65, seed)
    speck = g.noise(22.0 * k, 3.0, 0.5, seed + 5.0)
    if "flesh" in name:
        veins = g.voronoi(3.2 * k, "DISTANCE_TO_EDGE", 1.0)
        vein = g.ramp(veins.outputs["Distance"], [(0.0, 1.0), (0.035, 0.0)])
        col = g.mix(mottle, base, g.mix(1.0, base, (0.55, 0.3, 0.42), "MULTIPLY"))
        col = g.mix(vein, col, (0.22, 0.03, 0.09))
        col = g.mix(g.math("MULTIPLY", speck, 0.35), col, (0.9, 0.55, 0.6))
        rough = g.math("MULTIPLY_ADD", mottle, 0.2, 0.18, clamp=True)
        height = g.math("SUBTRACT", 1.0, vein)
        bump = g.bump(height, 0.5, 0.02)
    elif "bone" in name:
        sep = g.N.new("ShaderNodeSeparateXYZ")
        g.link(g.pos, sep.inputs[0])
        streak = g.noise(9.0 * k, 4.0, 0.6, seed + 2.0)
        pits = g.voronoi(14.0 * k, "F1", 1.0)
        pit = g.ramp(pits.outputs["Distance"], [(0.0, 1.0), (0.18, 0.0)])
        col = g.mix(1.0, base, g.ramp(streak, [(0.3, 0.72), (0.7, 1.05)]), "MULTIPLY")
        col = g.mix(g.math("MULTIPLY", pit, 0.7), col, (0.35, 0.28, 0.18))
        col = g.mix(g.math("MULTIPLY", crack, 0.5), col, (0.3, 0.24, 0.16))
        rough = g.math("MULTIPLY_ADD", streak, 0.3, 0.45, clamp=True)
        bump = g.bump(g.math("SUBTRACT", 1.0, g.math("MAXIMUM", pit, crack)), 0.6, 0.02)
    else:   # chitin and dark shell
        col = g.mix(1.0, base, plate_tint, "MULTIPLY")
        col = g.mix(1.0, col, g.ramp(mottle, [(0.35, 1.1), (0.75, 0.62)]), "MULTIPLY")
        # a faint sick green sheen in the cracks, like the glow leaking through
        col = g.mix(crack, col, (0.05, 0.09, 0.02))
        col = g.mix(g.math("MULTIPLY", speck, 0.25), col, (0.5, 0.42, 0.3))
        rough = g.math("MULTIPLY_ADD", mottle, 0.3, 0.25, clamp=True)
        rough = g.math("MAXIMUM", rough, g.math("MULTIPLY", crack, 0.8))
        bump = g.bump(g.math("SUBTRACT", 1.0, crack), 0.8, 0.03)
    col = g.mix(1.0, col, g.ao(0.5 * max(1.0, scale_hint), 0.35), "MULTIPLY")
    return {"color": col, "rough": rough, "metal": g.val(min(metal0, 0.15)), "normal": bump, "emit": None}


def paint_glass(m, seed, scale_hint):
    """The Null: black glass. Fine circuit traces, a few of them lit red, and smudges that break up the mirror."""
    base, rough0, metal0 = base_of(m)
    name = m.name.lower()
    g = G(m)
    k = max(0.7, scale_hint)
    big, seam_big = g.triplanar_brick(2.4 * k, 1.2 * k, 0.01 * k, 0.5)
    # the circuit: long parallel traces with a rare cross-link, not a wall of bricks
    fine, seam_fine = g.triplanar_brick(1.9 * k, 0.11 * k, 0.012 * k, 0.3)
    smudge = g.noise(3.0 / k, 5.0, 0.6, seed)
    if "gun" in name:
        # gunmetal: darker seams, brushed look
        col = g.mix(1.0, base, big, "MULTIPLY")
        col = g.mix(seam_big, col, (0.02, 0.02, 0.025))
        col = g.mix(g.math("MULTIPLY", seam_fine, 0.5), col, (0.05, 0.05, 0.06))
        col = g.mix(1.0, col, g.ramp(smudge, [(0.3, 1.1), (0.75, 0.75)]), "MULTIPLY")
        rough = g.math("MULTIPLY_ADD", smudge, 0.25, 0.22, clamp=True)
    else:
        # obsidian: traces a touch lighter than the glass
        col = g.mix(seam_fine, base, (0.09, 0.095, 0.11))
        col = g.mix(seam_big, col, (0.16, 0.16, 0.18))
        col = g.mix(1.0, col, g.ramp(smudge, [(0.3, 1.15), (0.8, 0.8)]), "MULTIPLY")
        rough = g.math("MULTIPLY_ADD", smudge, 0.16, 0.06, clamp=True)
        rough = g.math("MAXIMUM", rough, g.math("MULTIPLY", seam_fine, 0.35))
    # which traces are lit: big soft patches switch stretches of circuit on
    lit_zone = g.ramp(g.noise(0.9 / k, 2.0, 0.5, seed + 9.0), [(0.56, 0.0), (0.63, 1.0)])
    lit = g.math("MULTIPLY", seam_fine, lit_zone)
    emit = g.mix(lit, (0, 0, 0), (1.0, 0.06, 0.04))
    col = g.mix(1.0, col, g.ao(0.4 * k, 0.5), "MULTIPLY")
    normal = g.bump(g.math("SUBTRACT", 1.0, g.math("MAXIMUM", seam_big, g.math("MULTIPLY", seam_fine, 0.6))), 0.4, 0.01 * k)
    return {"color": col, "rough": rough, "metal": g.val(metal0), "normal": normal, "emit": emit}


def paint_crystal(m, seed):
    """Chime's living crystal: frosted facets, bright fracture lines inside, and a soft glow along the fractures."""
    base, rough0, metal0 = base_of(m)
    b = principled(m)
    glow = tuple(b.inputs["Emission Color"].default_value)
    g = G(m)
    cells = g.voronoi(2.6, "DISTANCE_TO_EDGE", 1.0)
    fract = g.ramp(cells.outputs["Distance"], [(0.0, 1.0), (0.03, 0.0)])            # 1 on the fracture lines
    facet = g.voronoi(2.6, "F1", 1.0)
    tint = g.ramp(g.math("FRACT", g.math("MULTIPLY", facet.outputs["Distance"], 2.9)), [(0.0, 0.8), (1.0, 1.12)])
    frost = g.noise(7.0, 6.0, 0.6, seed)
    col = g.mix(1.0, base, tint, "MULTIPLY")
    col = g.mix(g.math("MULTIPLY", frost, 0.35), col, (0.92, 0.98, 1.0))
    col = g.mix(fract, col, (0.85, 1.0, 1.0))
    rough = g.math("MULTIPLY_ADD", frost, 0.35, 0.04, clamp=True)
    emit = g.mix(fract, g.mix(1.0, glow, tint, "MULTIPLY"), (0.25, 0.75, 0.9))
    col = g.mix(1.0, col, g.ao(0.3, 0.6), "MULTIPLY")
    normal = g.bump(g.math("SUBTRACT", 1.0, fract), 0.5, 0.012)
    return {"color": col, "rough": rough, "metal": g.val(metal0), "normal": normal, "emit": emit}


# ---------------------------------------------------------------- baking
def bake(body, kind, image, setup):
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


def paint_model(src, out, tag, style_fn, size):
    """style_fn(material, seed) -> dict of sockets. Paints every plain (not glowing, not see-through) part."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("cycles", default_set=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 16
    sc.cycles.device = "CPU"
    bpy.ops.import_scene.gltf(filepath=src)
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
    if not meshes:
        print("NOTHING TO PAINT", tag)
        return
    print("PAINT", tag, len(meshes), "parts")
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    body = bpy.context.view_layer.objects.active
    body.name = "Body"
    for slot in body.material_slots:
        slot.material = slot.material.copy()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004, area_weight=0.0, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    outs = {}
    for i, slot in enumerate(body.material_slots):
        outs[slot.material.name] = style_fn(slot.material, float(i) * 1.7 + (sum(map(ord, tag)) % 17))
    has_emit = any(o["emit"] is not None for o in outs.values())
    imgs = {
        "color": bpy.data.images.new(f"{tag}_color", size, size, alpha=False),
        "rough": bpy.data.images.new(f"{tag}_rough", size, size, alpha=False, is_data=True),
        "metal": bpy.data.images.new(f"{tag}_metal", size, size, alpha=False, is_data=True),
        "normal": bpy.data.images.new(f"{tag}_normal", size, size, alpha=False, is_data=True),
    }
    if has_emit:
        imgs["emit"] = bpy.data.images.new(f"{tag}_glow", size, size, alpha=False)

    def wire(field):
        def f(m):
            nt = m.node_tree
            b = principled(m)
            o = outs[m.name]
            for key in ("Base Color", "Roughness", "Normal", "Emission Color", "Metallic"):
                for l in list(b.inputs[key].links):
                    nt.links.remove(l)
            b.inputs["Emission Strength"].default_value = 0.0
            if field == "color":
                nt.links.new(o["color"], b.inputs["Base Color"])
            elif field == "rough":
                nt.links.new(o["rough"], b.inputs["Roughness"])
            elif field == "metal":       # bake metal through the emission pass
                nt.links.new(o["metal"], b.inputs["Emission Color"])
                b.inputs["Emission Strength"].default_value = 1.0
            elif field == "normal":
                nt.links.new(o["normal"], b.inputs["Normal"])
            elif field == "emit":
                if o["emit"] is not None:
                    nt.links.new(o["emit"], b.inputs["Emission Color"])
                    b.inputs["Emission Strength"].default_value = 1.0
        return f

    bake(body, "DIFFUSE", imgs["color"], wire("color"))
    bake(body, "ROUGHNESS", imgs["rough"], wire("rough"))
    bake(body, "EMIT", imgs["metal"], wire("metal"))
    bake(body, "NORMAL", imgs["normal"], wire("normal"))
    if has_emit:
        bake(body, "EMIT", imgs["emit"], wire("emit"))
    # write the maps to disk and reload them, so the glTF exporter embeds real pixels
    tmpdir = os.environ.get("PAINT_DEBUG_DIR") or tempfile.mkdtemp(prefix="paint_")
    for k, img in imgs.items():
        img.filepath_raw = os.path.join(tmpdir, f"{tag}_{k}.png")
        img.file_format = "PNG"
        img.save()
        img.source = "FILE"
        img.reload()

    pm = bpy.data.materials.new(f"{tag}_Paint")
    pm.use_nodes = True
    nt = pm.node_tree
    b = principled(pm)

    def tex(img, colorspace):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        img.colorspace_settings.name = colorspace
        return n

    nt.links.new(tex(imgs["color"], "sRGB").outputs["Color"], b.inputs["Base Color"])
    # glTF wants metal in blue and roughness in green of one image; the exporter packs them from these two
    nt.links.new(tex(imgs["rough"], "Non-Color").outputs["Color"], b.inputs["Roughness"])
    nt.links.new(tex(imgs["metal"], "Non-Color").outputs["Color"], b.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex(imgs["normal"], "Non-Color").outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    if has_emit:
        nt.links.new(tex(imgs["emit"], "sRGB").outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = 1.4 if tag == "selk" else 2.5
    body.data.materials.clear()
    body.data.materials.append(pm)
    for p in body.data.polygons:
        p.material_index = 0
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=False,
                              export_cameras=False, export_lights=False, export_yup=True, export_tangents=True,
                              export_image_format="JPEG", export_jpeg_quality=90)
    print("EXPORTED", out, os.path.getsize(out))


if arg("--ship"):
    for sid in arg("--ship").split(","):
        st = PILOT_STYLE.get(sid, PILOT_STYLE["rhys"])
        fn = (lambda m, seed: paint_crystal(m, seed)) if sid == "selk" else (lambda m, seed, st=st: paint_panels(m, seed, st))
        paint_model(os.path.join(HERE, "ship_sources", f"{sid}.glb"), os.path.join(GAME, "assets", "ships3d", f"{sid}.glb"),
                    sid, fn, int(arg("--size", "2048")))

if arg("--unit"):
    src_dir = os.path.join(HERE, "unit_sources")
    want = arg("--unit").split(",")
    names = sorted(f[:-4] for f in os.listdir(src_dir) if f.endswith(".glb"))
    picked = [n for n in names if n in want or "all" in want or n.split("_")[0].lower() in want]
    for name in picked:
        big = name in BIG_UNITS
        hint = 3.0 if big else 1.0
        fn = paint_organic if name.startswith("Brood_") else paint_glass
        size = int(arg("--size", "2048" if big else "1024"))
        paint_model(os.path.join(src_dir, f"{name}.glb"), os.path.join(GAME, "assets", "enemies3d", f"{name}.glb"),
                    name, lambda m, seed, fn=fn, hint=hint: fn(m, seed, hint), size)
print("DONE")
