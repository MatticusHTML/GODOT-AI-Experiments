"""Zuzu's skin, matched to Matticus's reference pictures (used by paints.paint_B_bowl for the fish roles).

Body: saturated red-orange on the back and tail end, orange on the sides, golden on the belly and a yellow-orange face.
Big soft scales (an AI image copied from the references, cropped to tile exactly) wrap around the body with their free
edges toward the tail, and fade out on the face. Fins: red-orange at the root to golden yellow at the edge, with soft
grooves between the sculpted rays (FinUV: u counts rays, v runs root to edge).
"""
import bpy
from ab_kit import hexcol

SCALES_MEAN_LUM = 0.479      # average brightness of the scale image (so 1.0 = "no change" when it shades the base coat)


def zuzu_paint(g, role, scales_png):
    """Returns (color, height, bump strength) node sockets for one of Zuzu's materials."""
    C = lambda h: (*hexcol(h)[:3], 1.0)
    if role == "fin":
        uvn = g.N.new("ShaderNodeUVMap")
        uvn.uv_map = "FinUV"
        sp = g.N.new("ShaderNodeSeparateXYZ")
        g.link(uvn.outputs["UV"], sp.inputs[0])
        fu, fv = sp.outputs[0], sp.outputs[1]
        groove = g.math("ABSOLUTE", g.math("SINE", g.math("MULTIPLY", fu, 3.14159265)))     # 0 between rays, 1 on a ray
        grad = g.ramp(fv, [(0.0, C("#e63c16")), (0.45, C("#f8681c")), (0.82, C("#ff9e2c")), (1.0, C("#ffcc4c"))])
        shade = g.ramp(groove, [(0.0, 0.74), (0.6, 1.0), (1.0, 1.06)])
        col = g.mix(1.0, grad, shade, "MULTIPLY", clamp=False)
        return col, groove, 0.6
    if role == "lid":
        return g.rgb(C("#fc9a38")), g.val(0.5), 0.0
    if role == "lip":
        return g.rgb(C("#ea5a20")), g.val(0.5), 0.0
    if role == "liner":
        return g.rgb(C("#a8301a")), g.val(0.5), 0.0
    sep = g.N.new("ShaderNodeSeparateXYZ")
    g.link(g.pos, sep.inputs[0])
    x, y, z = sep.outputs
    # around-the-body mapping for the scales: 4 tiles (16 scales) around, rows running toward the tail
    ang = g.math("DIVIDE", g.math("ARCTAN2", z, x), 6.283185)
    vec = g.N.new("ShaderNodeCombineXYZ")
    g.link(g.math("MULTIPLY", ang, 4.0), vec.inputs[0])
    g.link(g.math("MULTIPLY", y, 2.97), vec.inputs[1])
    img = bpy.data.images.load(scales_png, check_existing=True)
    t = g.N.new("ShaderNodeTexImage")
    t.image = img
    g.link(vec.outputs[0], t.inputs["Vector"])
    lum = g.bw(t.outputs["Color"])
    d = g.math("DIVIDE", lum, SCALES_MEAN_LUM)
    # the base coat: golden belly -> orange sides -> red-orange back; redder toward the tail; yellow-orange face
    base = g.ramp(g.math("MULTIPLY_ADD", z, 1.6, 0.5), [(0.05, C("#ffab3a")), (0.45, C("#fb7d22")), (0.9, C("#f2521a"))])
    rear = g.bw(g.ramp(g.math("MULTIPLY_ADD", y, -2.5, 0.5), [(0.75, 0.0), (1.25, 1.0)]))      # 0 ahead of y=-0.1, 1 by y=-0.3
    base = g.mix(g.math("MULTIPLY", rear, 0.5), base, C("#ee3e16"))
    face = g.bw(g.ramp(g.math("MULTIPLY_ADD", y, 2.5, 0.25), [(0.45, 0.0), (0.9, 1.0)]))       # 0 behind y=0.08, 1 by y=0.26
    base = g.mix(g.math("MULTIPLY", face, 0.85), base, C("#ffab3e"))
    # where the scales show: behind the face, fading under the belly
    m_face = g.bw(g.ramp(g.math("MULTIPLY_ADD", y, 2.5, 0.5), [(0.66, 1.0), (0.92, 0.0)]))      # 1 behind y=0.065, 0 by y=0.17
    m_belly = g.bw(g.ramp(g.math("MULTIPLY_ADD", z, 1.6, 0.5), [(0.06, 0.3), (0.3, 1.0)]))
    mask = g.math("MULTIPLY", m_face, m_belly)
    shade = g.bw(g.ramp(d, [(0.55, 0.84), (1.0, 1.0), (1.3, 1.1)]))
    scaled = g.mix(1.0, base, shade, "MULTIPLY", clamp=False)
    crease = g.bw(g.ramp(d, [(0.62, 1.0), (0.9, 0.0)]))
    scaled = g.mix(g.math("MULTIPLY", crease, 0.32), scaled, C("#d43a16"))
    col = g.mix(mask, base, scaled)
    height = g.math("MULTIPLY", g.bw(g.ramp(d, [(0.55, 0.0), (1.25, 1.0)])), mask)
    return col, height, 1.0
