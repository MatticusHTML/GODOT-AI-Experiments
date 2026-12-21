"""The two paints. A = Blender only (procedural shader nodes). B = the OpenAI images (box-projected swatches).
Both are baked to the same atlas layout, so the only difference between A and B is where the detail came from."""
import os, bpy
from ab_kit import G, principled, hexcol

AI = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "ai_images")
TILE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "tex")


def base_of(m):
    b = principled(m)
    return (tuple(b.inputs["Base Color"].default_value), b.inputs["Roughness"].default_value,
            b.inputs["Metallic"].default_value, tuple(b.inputs["Emission Color"].default_value),
            b.inputs["Emission Strength"].default_value)


# =============================================================================================== A: Blender only
def paint_A_tyrant(m, role):
    base, rough0, metal0, ecol, estr = base_of(m)
    g = G(m)
    out = {}
    if role in ("chitin", "chitin_dark"):
        cells = g.voronoi(1.15, "DISTANCE_TO_EDGE", 1.0)
        crack = g.ramp(cells.outputs["Distance"], [(0.0, 1.0), (0.035, 0.0)])
        wear = g.ramp(cells.outputs["Distance"], [(0.03, 1.0), (0.12, 0.0)])            # worn plate edges
        cellcol = g.voronoi(1.15, "F1", 1.0)
        tint = g.ramp(cellcol.outputs["Color"], [(0.0, 0.72), (1.0, 1.15)])
        mottle = g.noise(1.6, 7.0, 0.62, 1.0)
        fine = g.noise(18.0, 4.0, 0.55, 3.0)
        scratch = g.ramp(g.noise(9.0, 2.0, 0.5, 5.0, dist=4.0), [(0.48, 0.0), (0.5, 1.0), (0.52, 0.0)])
        col = g.mix(1.0, base, tint, "MULTIPLY")
        col = g.mix(1.0, col, g.ramp(mottle, [(0.3, 1.25), (0.7, 0.6)]), "MULTIPLY")
        col = g.mix(g.math("MULTIPLY", wear, 0.55), col, (0.55, 0.26, 0.17))
        col = g.mix(g.math("MULTIPLY", scratch, 0.35), col, (0.6, 0.38, 0.3))
        col = g.mix(crack, col, (0.04, 0.02, 0.01))
        # acid light leaking through some cracks
        leak = g.ramp(g.noise(0.9, 2.0, 0.5, 9.0), [(0.64, 0.0), (0.7, 1.0)])
        glow = g.math("MULTIPLY", crack, leak)
        col = g.mix(glow, col, (0.35, 0.9, 0.1))
        rough = g.math("MULTIPLY_ADD", fine, 0.25, 0.32, clamp=True)
        rough = g.math("MAXIMUM", rough, g.math("MULTIPLY", crack, 0.85))
        rough = g.math("MAXIMUM", rough, g.math("MULTIPLY", wear, 0.45))
        height = g.math("SUBTRACT", 1.0, g.math("MAXIMUM", crack, g.math("MULTIPLY", scratch, 0.3)))
        height = g.math("MULTIPLY_ADD", fine, 0.15, height)
        out["normal"] = g.bump(height, 0.7, 0.03)
        out["emit"] = g.mix(glow, (0, 0, 0), (0.45, 1.0, 0.12))
    elif role == "bone":
        sep = g.N.new("ShaderNodeSeparateXYZ")
        g.link(g.pos, sep.inputs[0])
        streak = g.noise(5.0, 6.0, 0.62, 2.0, vec=g.vmath("MULTIPLY", g.pos, (1.0, 1.0, 5.0)))
        pits = g.voronoi(26.0, "F1", 1.0)
        pit = g.ramp(pits.outputs["Distance"], [(0.0, 1.0), (0.14, 0.0)])
        stain = g.ramp(g.noise(1.8, 4.0, 0.6, 6.0), [(0.5, 0.0), (0.75, 1.0)])
        col = g.mix(1.0, base, g.ramp(streak, [(0.3, 0.7), (0.7, 1.08)]), "MULTIPLY")
        col = g.mix(g.math("MULTIPLY", stain, 0.6), col, (0.32, 0.2, 0.1))
        col = g.mix(g.math("MULTIPLY", pit, 0.7), col, (0.3, 0.22, 0.14))
        rough = g.math("MULTIPLY_ADD", streak, 0.3, 0.38, clamp=True)
        out["normal"] = g.bump(g.math("SUBTRACT", g.math("MULTIPLY", streak, 0.4), pit), 0.6, 0.02)
        out["emit"] = None
    elif role == "flesh":
        veins = g.voronoi(3.0, "DISTANCE_TO_EDGE", 1.0)
        vein = g.ramp(veins.outputs["Distance"], [(0.0, 1.0), (0.04, 0.0)])
        mottle = g.noise(4.0, 6.0, 0.6, 4.0)
        col = g.mix(mottle, base, g.mix(1.0, base, (0.55, 0.3, 0.42), "MULTIPLY"))
        col = g.mix(vein, col, (0.25, 0.03, 0.08))
        rough = g.math("MULTIPLY_ADD", mottle, 0.15, 0.12, clamp=True)
        out["normal"] = g.bump(g.math("SUBTRACT", 1.0, vein), 0.5, 0.02)
        out["emit"] = None
    else:   # sac and eye: glowing flesh with dark veins and bright nodules
        k = 1.0 if role == "sac" else 3.0
        veins = g.voronoi(2.2 * k, "DISTANCE_TO_EDGE", 1.0)
        vein = g.ramp(veins.outputs["Distance"], [(0.0, 1.0), (0.05, 0.0)])
        small = g.voronoi(7.0 * k, "DISTANCE_TO_EDGE", 1.0)
        svein = g.ramp(small.outputs["Distance"], [(0.0, 0.7), (0.03, 0.0)])
        nod = g.ramp(g.voronoi(9.0 * k, "F1", 1.0).outputs["Distance"], [(0.0, 1.0), (0.18, 0.0)])
        mottle = g.noise(3.0 * k, 5.0, 0.6, 7.0)
        lum = g.ramp(mottle, [(0.3, 0.55), (0.75, 1.0)])
        glowc = g.mix(1.0, (0.45, 1.0, 0.12), lum, "MULTIPLY")
        glowc = g.mix(nod, glowc, (0.62, 1.0, 0.25))
        dark = g.math("MAXIMUM", g.math("MULTIPLY", vein, 1.0), g.math("MULTIPLY", svein, 1.3))
        col = g.mix(dark, glowc, (0.2, 0.05, 0.04))
        out["emit"] = g.mix(1.0, g.mix(dark, glowc, (0.0, 0.0, 0.0)), (0.55, 0.55, 0.55), "MULTIPLY")
        rough = g.math("MULTIPLY_ADD", mottle, 0.1, 0.12, clamp=True)
        out["normal"] = g.bump(g.math("SUBTRACT", 1.0, dark), 0.6, 0.015)
    out["color"] = g.mix(1.0, col, g.ao(1.4, 0.5), "MULTIPLY")
    out["rough"] = rough
    out["metal"] = g.val(min(metal0, 0.15))
    return out


def paint_A_bowl(m, role):
    base, rough0, metal0, ecol, estr = base_of(m)
    g = G(m)
    out = {"emit": None}
    if role in ("orange", "lilac"):
        panels, seam = g.triplanar_brick(0.62, 0.34, 0.007, 0.22)
        dirt = g.noise(6.0, 8.0, 0.62, 2.0 if role == "orange" else 5.0)
        grime = g.ramp(dirt, [(0.45, 1.0), (0.78, 0.82)])
        chips = g.ramp(g.noise(14.0, 6.0, 0.7, 8.0), [(0.68, 0.0), (0.72, 1.0)])
        chips = g.math("MULTIPLY", chips, g.math("MULTIPLY_ADD", seam, 0.8, 0.2))
        col = g.mix(1.0, base, panels, "MULTIPLY")
        col = g.mix(seam, col, g.mix(1.0, col, (0.55, 0.5, 0.55), "MULTIPLY"))
        col = g.mix(1.0, col, grime, "MULTIPLY")
        col = g.mix(chips, col, (0.62, 0.64, 0.68))
        rough = g.math("MULTIPLY_ADD", seam, 0.3, rough0)
        rough = g.math("MULTIPLY_ADD", dirt, 0.15, rough, clamp=True)
        metal = g.math("MULTIPLY_ADD", chips, 0.6, metal0, clamp=True)
        out["normal"] = g.bump(g.math("SUBTRACT", 1.0, g.math("MAXIMUM", seam, g.math("MULTIPLY", chips, 0.5))), 0.5, 0.006)
    elif role in ("mech", "chrome"):
        ribs = g.wave(28.0, "BANDS", "Y", 0.0)
        rib = g.ramp(ribs, [(0.3, 0.0), (0.7, 1.0)])
        smudge = g.noise(9.0, 6.0, 0.6, 3.0)
        col = g.mix(1.0, base, g.ramp(smudge, [(0.3, 1.12), (0.75, 0.75)]), "MULTIPLY")
        col = g.mix(g.math("MULTIPLY", rib, 0.25), col, (0.05, 0.05, 0.06))
        rough = g.math("MULTIPLY_ADD", smudge, 0.2, rough0, clamp=True)
        metal = g.val(metal0)
        out["normal"] = g.bump(rib, 0.25, 0.004)
    elif role in ("fish", "lip", "lid"):
        cells = g.voronoi(55.0, "F1", 0.25)
        edge = g.ramp(g.voronoi(55.0, "DISTANCE_TO_EDGE", 0.25).outputs["Distance"], [(0.0, 1.0), (0.12, 0.0)])
        col = g.mix(edge, base, (1.0, 0.75, 0.25))
        col = g.mix(1.0, col, g.ramp(g.noise(6.0, 4.0, 0.6, 3.0), [(0.3, 0.85), (0.75, 1.1)]), "MULTIPLY")
        if role == "lip":
            col = g.mix(1.0, col, (0.8, 0.62, 0.52), "MULTIPLY")
        rough = g.val(0.25)
        metal = g.val(0.0)
        out["normal"] = g.bump(g.math("SUBTRACT", 1.0, edge), 0.35, 0.003)
    elif role == "fin":
        rays = g.ramp(g.wave(90.0, "BANDS", "X", 0.6), [(0.0, 0.75), (0.5, 1.0)])
        grad = g.ramp(g.noise(3.0, 3.0, 0.5, 9.0), [(0.3, (1.0, 0.42, 0.08, 1)), (0.7, (1.0, 0.75, 0.18, 1))])
        col = g.mix(1.0, grad, rays, "MULTIPLY")
        rough = g.val(0.32)
        metal = g.val(0.0)
        out["normal"] = g.bump(rays, 0.25, 0.003)
    elif role in ("jelly", "blush"):
        spots = g.ramp(g.voronoi(26.0, "F1", 1.0).outputs["Distance"], [(0.0, 1.0), (0.2, 0.0)])
        veins = g.ramp(g.voronoi(9.0, "DISTANCE_TO_EDGE", 1.0).outputs["Distance"], [(0.0, 0.6), (0.04, 0.0)])
        mottle = g.noise(7.0, 5.0, 0.6, 2.0)
        col = g.mix(1.0, base, g.ramp(mottle, [(0.3, 0.85), (0.75, 1.12)]), "MULTIPLY")
        col = g.mix(spots, col, (1.0, 0.85, 0.55))
        col = g.mix(veins, col, g.mix(1.0, col, (0.75, 0.5, 0.45), "MULTIPLY"))
        rough = g.val(0.18)
        metal = g.val(0.0)
        out["normal"] = g.bump(g.math("ADD", spots, g.math("MULTIPLY", mottle, 0.3)), 0.3, 0.004)
        if role == "jelly":
            out["emit"] = g.mix(1.0, col, (0.55, 0.3, 0.15), "MULTIPLY")
    else:   # eye, pupil, lamp: clean glossy
        col = g.rgb(base)
        rough = g.val(rough0)
        metal = g.val(metal0)
        out["normal"] = g.bump(g.val(0.5), 0.0, 0.01)
        if role == "lamp":
            out["emit"] = g.rgb(ecol)
    out["color"] = g.mix(1.0, col, g.ao(0.12, 0.45), "MULTIPLY")
    out["rough"] = rough
    out["metal"] = metal
    return out


def paint_A_membrane(m):
    """The wing in UV space: u = root to tip, v = trailing (0) to leading (1) edge. Returns (color, alpha) sockets."""
    g = G(m)
    sep = g.N.new("ShaderNodeSeparateXYZ")
    g.link(g.uv, sep.inputs[0])
    u, v = sep.outputs[0], sep.outputs[1]
    # outline: a long ellipse, straighter along the leading edge
    c = g.math("MULTIPLY_ADD", u, 0.08, 0.5)
    du = g.math("DIVIDE", g.math("SUBTRACT", u, 0.5), 0.5)
    dv = g.math("SUBTRACT", v, c)
    h = g.math("ADD", g.math("MULTIPLY", g.math("GREATER_THAN", dv, 0.0), -0.03), 0.47)
    e = g.math("ADD", g.math("POWER", g.math("ABSOLUTE", du), 2.4), g.math("POWER", g.math("DIVIDE", dv, h), 2.0))
    shape = g.ramp(e, [(0.9, 1.0), (1.0, 0.0)])
    edge = g.ramp(e, [(0.82, 0.0), (0.92, 1.0), (1.0, 1.0)])
    # vein cells (in a stretched space so cells are longer along the wing)
    st = g.N.new("ShaderNodeCombineXYZ")
    g.link(g.math("MULTIPLY", u, 3.1), st.inputs[0])
    g.link(v, st.inputs[1])
    cells = g.voronoi(7.5, "DISTANCE_TO_EDGE", 0.9, vec=st.outputs[0], dims="2D")
    vein = g.ramp(cells.outputs["Distance"], [(0.0, 1.0), (0.03, 1.0), (0.07, 0.0)])
    # main veins: long bands from the root fanning out
    mv = g.wave(9.0, "BANDS", "Y", 1.5, vec=st.outputs[0], profile="SIN")
    main = g.ramp(mv, [(0.0, 1.0), (0.12, 0.0)])
    veins = g.math("MAXIMUM", vein, main)
    irid = g.noise(3.0, 3.0, 0.5, 2.0, vec=st.outputs[0])
    mem = g.ramp(irid, [(0.3, (0.75, 0.45, 0.18, 1)), (0.5, (0.7, 0.38, 0.55, 1)), (0.7, (0.4, 0.7, 0.35, 1))])
    root_glow = g.ramp(u, [(0.0, 1.0), (0.3, 0.0)])
    vcol = g.mix(g.math("MULTIPLY", root_glow, main), (0.12, 0.03, 0.02), (0.45, 1.0, 0.15))
    col = g.mix(veins, mem, vcol)
    col = g.mix(edge, col, (0.18, 0.05, 0.03))
    spot = g.ramp(g.math("ADD", g.math("POWER", g.math("DIVIDE", g.math("SUBTRACT", u, 0.9), 0.04), 2.0),
                         g.math("POWER", g.math("DIVIDE", g.math("SUBTRACT", v, 0.86), 0.05), 2.0)), [(0.8, 1.0), (1.0, 0.0)])
    col = g.mix(spot, col, (0.08, 0.02, 0.02))
    alpha = g.math("MULTIPLY", shape, g.math("MINIMUM", 1.0, g.math("ADD", 0.3, g.math("MULTIPLY", g.math("MAXIMUM", veins, g.math("MAXIMUM", edge, spot)), 0.62))))
    return col, alpha


# =============================================================================================== B: OpenAI images
def ai(name):
    """The tileable version of an AI swatch (made by build_ab.make_tileable)."""
    return os.path.join(TILE, f"{name}_tile.png")


def swatch(g, name, scale, blend=0.3):
    n = g.image(ai(name), scale=scale, blend=blend)
    return n


def paint_B_tyrant(m, role):
    base, rough0, metal0, ecol, estr = base_of(m)
    g = G(m)
    out = {}
    if role in ("chitin", "chitin_dark"):
        t = swatch(g, "tyrant_chitin", 0.2)
        col = g.mix(1.0, t.outputs["Color"], (1.45, 1.35, 1.3), "MULTIPLY")
        if role == "chitin_dark":
            col = g.mix(1.0, col, (0.45, 0.4, 0.4), "MULTIPLY")
        sep = g.N.new("ShaderNodeSeparateColor")
        g.link(t.outputs["Color"], sep.inputs[0])
        green = g.math("SUBTRACT", sep.outputs[1], g.math("MULTIPLY", sep.outputs[0], 0.9), clamp=True)
        glow = g.ramp(green, [(0.04, 0.0), (0.2, 1.0)])
        lum = g.bw(t.outputs["Color"])
        out["emit"] = g.mix(glow, (0, 0, 0), (0.45, 1.0, 0.12))
        rough = g.ramp(lum, [(0.0, 0.62), (0.5, 0.32)])
        out["rough"] = g.bw(rough)
        out["normal"] = g.bump(lum, 0.8, 0.03)
    elif role == "bone":
        t = swatch(g, "tyrant_bone", 0.9)
        col = t.outputs["Color"]
        lum = g.bw(col)
        out["rough"] = g.math("MULTIPLY_ADD", lum, -0.2, 0.6, clamp=True)
        out["normal"] = g.bump(lum, 0.6, 0.02)
        out["emit"] = None
    elif role == "flesh":
        t = swatch(g, "tyrant_sac", 0.7)
        hs = g.N.new("ShaderNodeHueSaturation")
        hs.inputs["Hue"].default_value = 0.2      # green -> magenta-red (0.5 = no change)
        hs.inputs["Saturation"].default_value = 0.75
        hs.inputs["Value"].default_value = 0.6
        g.link(t.outputs["Color"], hs.inputs["Color"])
        col = hs.outputs[0]
        lum = g.bw(t.outputs["Color"])
        out["rough"] = g.val(0.18)
        out["normal"] = g.bump(lum, 0.5, 0.02)
        out["emit"] = None
    else:   # sac, eye
        t = swatch(g, "tyrant_sac", 0.55 if role == "sac" else 1.6)
        col = t.outputs["Color"]
        lum = g.bw(col)
        out["emit"] = g.mix(g.ramp(lum, [(0.15, 1.0), (0.4, 0.0)]), col, (0, 0, 0))
        out["rough"] = g.val(0.14)
        out["normal"] = g.bump(lum, 0.6, 0.015)
    out["color"] = g.mix(1.0, col, g.ao(1.4, 0.3), "MULTIPLY")
    out["metal"] = g.val(min(metal0, 0.15))
    return out


def paint_B_bowl(m, role):
    base, rough0, metal0, ecol, estr = base_of(m)
    g = G(m)
    out = {"emit": None}
    if role in ("orange", "lilac", "mech", "chrome"):
        name = {"orange": "bowl_orange", "lilac": "bowl_lilac", "mech": "bowl_mech", "chrome": "bowl_mech"}[role]
        t = swatch(g, name, 1.1 if role in ("orange", "lilac") else 2.2)
        col = t.outputs["Color"]
        lum = g.bw(col)
        if role == "chrome":
            col = g.mix(1.0, col, (1.9, 1.9, 2.0), "MULTIPLY")
        out["rough"] = g.math("MULTIPLY_ADD", lum, -0.2 if role != "chrome" else -0.1, rough0 + 0.1, clamp=True)
        out["metal"] = g.val(metal0)
        out["normal"] = g.bump(lum, 0.45, 0.006)
    elif role in ("fish", "lip", "lid", "fin"):
        col, lum, bump_k = zuzu_paint(g, role, ai("zuzu_scales"), ai("zuzu_fin"))
        out["rough"] = g.val(0.2 if role != "fin" else 0.28)
        out["metal"] = g.val(0.0)
        out["normal"] = g.bump(lum, bump_k, 0.004)
        out["emit"] = g.mix(1.0, col, (0.07, 0.05, 0.03), "MULTIPLY")
    elif role in ("jelly", "blush"):
        t = swatch(g, "bowl_jelly", 3.0)
        col = t.outputs["Color"]
        if role == "blush":
            col = g.mix(0.6, col, (1.0, 0.5, 0.62))
        out["rough"] = g.val(0.18)
        out["metal"] = g.val(0.0)
        out["normal"] = g.bump(g.bw(col), 0.3, 0.004)
        if role == "jelly":
            out["emit"] = g.mix(1.0, col, (0.55, 0.3, 0.15), "MULTIPLY")
    else:
        col = g.rgb(base)
        out["rough"] = g.val(rough0)
        out["metal"] = g.val(metal0)
        out["normal"] = g.bump(g.val(0.5), 0.0, 0.01)
        if role == "lamp":
            out["emit"] = g.rgb(ecol)
    out["color"] = g.mix(1.0, col, g.ao(0.12, 0.45), "MULTIPLY")
    return out


# =============================================================================================== Zuzu the goldfish
def zuzu_paint(g, role, scales_png, fin_png):
    """Zuzu's skin, painted where it belongs instead of projected from six sides.
    Body: orange-red on the back fading to golden on the belly and a lighter face; the scale image wraps around the
    body (rows run toward the tail) and fades out on the face and belly. Fins: the ray image follows each fin's own
    rays (FinUV), orange at the root and golden yellow at the edge. Returns (color, height, bump strength)."""
    C = lambda h: hexcol(h)[:3]
    if role == "fin":
        uvn = g.N.new("ShaderNodeUVMap")
        uvn.uv_map = "FinUV"
        sp = g.N.new("ShaderNodeSeparateXYZ")
        g.link(uvn.outputs["UV"], sp.inputs[0])
        fu, fv = sp.outputs[0], sp.outputs[1]
        vec = g.N.new("ShaderNodeCombineXYZ")
        g.link(g.math("MULTIPLY", fu, 4.0), vec.inputs[0])
        g.link(g.math("MULTIPLY", fv, 1.0), vec.inputs[1])
        img = bpy.data.images.load(fin_png, check_existing=True)
        t = g.N.new("ShaderNodeTexImage")
        t.image = img
        g.link(vec.outputs[0], t.inputs["Vector"])
        lum = g.bw(t.outputs["Color"])
        grad = g.ramp(fv, [(0.0, (*C("#ee4f14"), 1)), (0.45, (*C("#ff8a1e"), 1)), (0.85, (*C("#ffc832"), 1)), (1.0, (*C("#ffe060"), 1))])
        col = g.mix(1.0, grad, g.ramp(lum, [(0.25, 0.72), (0.75, 1.12)]), "MULTIPLY", clamp=False)
        return col, lum, 0.5
    sep = g.N.new("ShaderNodeSeparateXYZ")
    g.link(g.pos, sep.inputs[0])
    x, y, z = sep.outputs
    if role == "lid":
        base = g.rgb((*C("#ff8a22"), 1))
        return base, g.val(0.5), 0.0
    if role == "lip":
        base = g.rgb((*C("#e2501c"), 1))
        return base, g.val(0.5), 0.0
    # around-the-body mapping for the scales
    ang = g.math("DIVIDE", g.math("ARCTAN2", z, x), 6.283185)
    vec = g.N.new("ShaderNodeCombineXYZ")
    g.link(g.math("MULTIPLY", ang, 2.0), vec.inputs[0])
    g.link(g.math("MULTIPLY", y, 1.7), vec.inputs[1])
    img = bpy.data.images.load(scales_png, check_existing=True)
    t = g.N.new("ShaderNodeTexImage")
    t.image = img
    g.link(vec.outputs[0], t.inputs["Vector"])
    lum = g.bw(t.outputs["Color"])
    # the base coat
    base = g.ramp(g.math("MULTIPLY_ADD", z, 2.0, 0.5), [(0.05, (*C("#ffb43c"), 1)), (0.45, (*C("#ff7c1c"), 1)), (0.9, (*C("#ee4a14"), 1))])
    face = g.bw(g.ramp(g.math("MULTIPLY_ADD", y, 2.5, 0.25), [(0.5, 0.0), (0.95, 1.0)]))        # 0 behind y=0.1, 1 by y=0.28
    base = g.mix(g.math("MULTIPLY", face, 0.6), base, (*C("#ff9426"), 1))
    # where the scales show: the body behind the face, fading out under the belly
    m_face = g.bw(g.ramp(g.math("MULTIPLY_ADD", y, 2.5, 0.5), [(0.62, 1.0), (0.95, 0.0)]))      # 1 behind y=0.05, 0 by y=0.18
    m_belly = g.bw(g.ramp(g.math("MULTIPLY_ADD", z, 2.0, 0.5), [(0.1, 0.25), (0.35, 1.0)]))
    mask = g.math("MULTIPLY", m_face, m_belly)
    scaled = g.mix(1.0, base, g.ramp(lum, [(0.28, 0.5), (0.4, 0.92), (0.58, 1.3)]), "MULTIPLY", clamp=False)
    col = g.mix(mask, base, scaled)
    return col, g.math("MULTIPLY", g.bw(g.ramp(lum, [(0.28, 0.0), (0.58, 1.0)])), mask), 0.9
