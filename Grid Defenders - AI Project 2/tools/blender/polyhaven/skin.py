"""Poly Haven skins for the hero ships: real bumps, scuffs and shine from CC0 textures underneath, our own colours, panel lines
and markings on top. Shared by build_redline.py, build_blair.py, build_byte.py and build_zuzu.py.

  blender -b --factory-startup -t 8 --python build_<ship>.py -- --out <work folder> [--size 2048] [--shape]

--out holds polyhaven/<id>/{diff,nor,arm,disp}.jpg (see fetch.mjs), decals/, tex/ and glb/. Blender axes: nose +Y, up +Z.
"""
import os, sys, math, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(os.path.dirname(HERE), "sterling")]
from kit import *            # shapes, G (shader nodes), bake_maps, export_glb ...
import kit
PH = os.path.join(OUT, "polyhaven")


def mean_of(path, chan=None):
    im = bpy.data.images.load(path, check_existing=False); im.scale(64, 64); a = np.array(im.pixels[:], np.float32).reshape(-1, 4)[:, :3]; bpy.data.images.remove(im)
    return float((a @ np.array([.2126, .7152, .0722], np.float32)).mean() if chan is None else a[:, chan].mean())


class S(G):
    """G plus the Poly Haven layers, panel lines, rivets and markings. scale = how many of our units one metre of the ship is."""
    def __init__(self, m):
        super().__init__(m)
        s = self.N.new("ShaderNodeSeparateXYZ"); self.link(self.pos, s.inputs[0]); self.x, self.y, self.z = s.outputs
        g = self.N.new("ShaderNodeNewGeometry"); n = self.N.new("ShaderNodeSeparateXYZ"); self.link(self.nrm, n.inputs[0]); self.nx, self.ny, self.nz = n.outputs
        self.ax = self.math("ABSOLUTE", self.x)
    # short maths
    def add(self, a, b): return self.math("ADD", a, b)
    def sub(self, a, b): return self.math("SUBTRACT", a, b)
    def mul(self, a, b): return self.math("MULTIPLY", a, b)
    def mx(self, *a):
        r = a[0]
        for b in a[1:]: r = self.math("MAXIMUM", r, b)
        return r
    def mn(self, *a):
        r = a[0]
        for b in a[1:]: r = self.math("MINIMUM", r, b)
        return r
    def step(self, v, lo, hi):          # 0 at lo, 1 at hi, either way round
        n = self.N.new("ShaderNodeMapRange"); n.interpolation_type = "SMOOTHSTEP"; n.clamp = True
        self.link(v, n.inputs[0]) if hasattr(v, "is_output") else setattr(n.inputs[0], "default_value", v)
        flip = lo > hi
        n.inputs[1].default_value, n.inputs[2].default_value = (hi, lo) if flip else (lo, hi); n.inputs[3].default_value, n.inputs[4].default_value = (1, 0) if flip else (0, 1)
        return n.outputs[0]
    # Poly Haven
    def ph(self, id_, kind, scale, rot=(0, 0, 0)):
        v = self.pos
        if any(rot):
            mp = self.N.new("ShaderNodeMapping"); self.link(v, mp.inputs[0]); mp.inputs["Rotation"].default_value = [math.radians(a) for a in rot]; v = mp.outputs[0]
        return self.image(os.path.join(PH, id_, kind + ".jpg"), scale, "sRGB" if kind == "diff" else "Non-Color", vec=v).outputs["Color"]
    def grain(self, id_, scale, rot=(0, 0, 0)):      # its light and dark, 1 = average
        return self.math("DIVIDE", self.bw(self.ph(id_, "diff", scale, rot)), max(.004, srgb_to_lin(mean_of(os.path.join(PH, id_, "diff.jpg")))))
    def shine(self, id_, scale, rot=(0, 0, 0)):      # its roughness, 0 = average
        s = self.N.new("ShaderNodeSeparateColor"); self.link(self.ph(id_, "arm", scale, rot), s.inputs[0])
        return self.sub(s.outputs[1], mean_of(os.path.join(PH, id_, "arm.jpg"), 1))
    def relief(self, id_, scale, rot=(0, 0, 0)):
        return self.sub(self.bw(self.ph(id_, "disp", scale, rot)), mean_of(os.path.join(PH, id_, "disp.jpg")))
    # lines and rivets
    def line(self, d, w): return self.step(self.math("ABSOLUTE", d), w, w * .45)
    def at(self, axis, *where, w=.0062):
        return self.mx(*[self.line(self.sub(axis, v), w) for v in where])
    def inside(self, v, lo, hi, soft=.001): return self.mul(self.step(v, lo - soft, lo + soft), self.step(v, hi + soft, hi - soft))
    def rrect(self, u, v, c, half, r):               # distance to a rounded box, below 0 inside
        qx = self.sub(self.math("ABSOLUTE", self.sub(u, c[0])), half[0] - r); qy = self.sub(self.math("ABSOLUTE", self.sub(v, c[1])), half[1] - r)
        o = self.math("SQRT", self.add(self.math("POWER", self.mx(qx, 0.0), 2.0), self.math("POWER", self.mx(qy, 0.0), 2.0)))
        return self.sub(self.add(o, self.mn(self.mx(qx, qy), 0.0)), r)
    def dots(self, d, along, pitch, r=.0055):        # rivets: d = distance from the row, along = distance along it
        f = self.mul(self.sub(self.math("FRACT", self.math("DIVIDE", along, pitch)), .5), pitch)
        return self.step(self.math("SQRT", self.add(self.math("POWER", d, 2.0), self.math("POWER", f, 2.0))), r, r * .55)
    def decal(self, file, u, v, c, size, gate=None):
        """A marking laid flat on the ship. u, v = the two directions of the picture, c = its middle, size = width, height."""
        im = bpy.data.images.load(os.path.join(OUT, "decals", file), check_existing=True); im.alpha_mode = "CHANNEL_PACKED"
        cb = self.N.new("ShaderNodeCombineXYZ"); self.link(self.add(self.math("DIVIDE", self.sub(u, c[0]), size[0]), .5), cb.inputs[0]); self.link(self.add(self.math("DIVIDE", self.sub(v, c[1]), size[1]), .5), cb.inputs[1])
        n = self.N.new("ShaderNodeTexImage"); n.image = im; n.extension = "CLIP"; self.link(cb.outputs[0], n.inputs[0])
        return n.outputs["Color"], (self.mul(n.outputs["Alpha"], gate) if gate is not None else n.outputs["Alpha"])
    def edges(self, dist=.03, samples=12):           # 1 on outer edges, where paint wears first
        n = self.N.new("ShaderNodeAmbientOcclusion"); n.inside = True; n.samples = samples; n.inputs["Distance"].default_value = dist
        return self.step(n.outputs["AO"], .88, .45)
    def finish(self, m, col, rough, metal, height, bump=.004, ao=(.16, .55), emit=None):
        bs = principled(m); bs.inputs["Metallic"].default_value = 0.0; bs.inputs["Coat Weight"].default_value = 0.0      # the colour bake skips metal
        f = lambda v: self.val(v) if isinstance(v, (int, float)) else v
        return dict(color=self.mix(1.0, col, self.ao(*ao), "MULTIPLY"), rough=self.math("MINIMUM", self.math("MAXIMUM", f(rough), .05), 1.0), metal=self.math("MULTIPLY", f(metal), 1.0, clamp=True), normal=self.bump(height, 1.0, bump), emit=emit)


def coat(g, base, tex="green_metal_rust", scale=.9, amount=.85, rough=.26, metal=.35, seams=None, rivets=None, under=(.42, .43, .46), wear=.35, seed=1.0, line=(.022, .008, .012), rot=(0, 0, 0), bumps=.45, edge=.02, streaks=.25):
    """Sprayed and polished paint: colour, roughness, metal, height. seams, rivets = masks. under = the metal where the paint has worn off."""
    k = g.grain(tex, scale, rot); soft = g.noise(1.3, 3.0, .55, seed)
    col = g.mix(amount, base if hasattr(base, "is_output") else g.rgb(base), g.mix(1.0, base if hasattr(base, "is_output") else g.rgb(base), g.vmath("SCALE", (1, 1, 1), scale=k), "MULTIPLY", clamp=False), clamp=False)
    col = g.mix(1.0, col, g.ramp(soft, [(.3, (.84, .82, .86)), (.7, (1.0, 1.0, 1.0))]), "MULTIPLY")
    flow = g.N.new("ShaderNodeMapping"); g.link(g.pos, flow.inputs[0]); flow.inputs["Scale"].default_value = (14.0, .9, 14.0)
    st = g.noise(1.0, 4.0, .6, seed + 3, vec=flow.outputs[0]); col = g.mix(g.mul(g.step(st, .56, .78), streaks), col, g.mix(1.0, col, (.42, .38, .42), "MULTIPLY"))
    sh = g.shine(tex, scale, rot); r = g.add(g.add(g.mul(sh, 1.6), rough), g.mul(g.step(st, .5, .8), .08))
    h = g.mul(g.relief(tex, scale, rot), bumps); met = g.val(metal)
    fine = g.noise(26.0, 4.0, .65, seed + 5); big = g.noise(3.4, 3.0, .6, seed + 8)
    if edge:
        e = g.edges(edge); chip = g.mul(g.step(g.add(g.mul(e, .62), g.add(g.mul(fine, .45), g.mul(big, .35))), 1.02 - .22 * wear, 1.05 - .22 * wear), g.step(e, .15, .5))
        col = g.mix(g.mul(e, .16), col, g.mix(.5, col, (1.0, .92, .90)))           # edges catch a little light, like a highlight a painter adds
        col = g.mix(chip, col, under); met = g.mix(chip, met, g.val(.85)); r = g.mix(chip, r, g.val(.38)); h = g.sub(h, g.mul(chip, .25))
    if seams is not None:
        col = g.mix(g.mul(seams, .95), col, line); r = g.add(r, g.mul(seams, .3)); h = g.sub(h, g.mul(seams, 1.0))
    if rivets is not None:
        col = g.mix(g.mul(rivets, .45), col, g.mix(.5, col, under)); h = g.add(h, g.mul(rivets, .45)); 
    b = lambda s: g.bw(s) if s.type == "RGBA" else s
    return col, b(r), b(met), b(h)


def steel(g, base, tex="corrugated_iron_03", scale=1.2, rough=.32, metal=.9, amount=.5, heat=None, seams=None, bumps=.12, seed=2.0, spin=None, wear=True):
    """Bare metal: brushed around (spin = the angle round an engine), grimy in the corners, blued by heat where heat is 1."""
    k = g.grain(tex, scale); col = g.mix(amount, g.rgb(base), g.mix(1.0, g.rgb(base), g.vmath("SCALE", (1, 1, 1), scale=k), "MULTIPLY", clamp=False), clamp=False)
    mp = g.N.new("ShaderNodeMapping"); g.link(g.pos, mp.inputs[0]); mp.inputs["Scale"].default_value = (2.0, 70.0, 2.0)
    br = g.noise(1.0, 3.0, .6, seed, vec=mp.outputs[0]); col = g.mix(1.0, col, g.ramp(br, [(.3, .74), (.7, 1.0)]), "MULTIPLY")
    r = g.add(g.add(rough, g.mul(g.shine(tex, scale), .6)), g.mul(g.sub(br, .5), .25)); h = g.add(g.mul(g.relief(tex, scale), bumps), g.mul(br, .06))
    if heat is not None:      # straw, then purple, then blue
        col = g.mix(g.mul(heat, .75), col, g.ramp(heat, [(0.0, (.62, .60, .58)), (.35, (.62, .42, .20)), (.62, (.36, .16, .30)), (.85, (.10, .16, .42)), (1.0, (.16, .15, .18))]))
    if wear: e = g.edges(.02); col = g.mix(g.mul(e, .5 * float(wear)), col, (.78, .79, .82))
    if seams is not None: col = g.mix(g.mul(seams, .85), col, (.02, .02, .025)); h = g.sub(h, seams); r = g.add(r, g.mul(seams, .3))
    b = lambda s: g.bw(s) if s.type == "RGBA" else s
    return col, b(r), g.val(metal), b(h)


def bake_and_export(tag, name, root, roles, paint, anim=None, size=None):
    """Bakes every part painted with one of `roles` into one set of pictures and writes glb/<name>.glb. The paint is called <tag>_Paint, which the game looks for."""
    if anim: anim.bake(); rest_pose(anim)
    bpy.context.view_layer.update(); obs = [o for o in root.children_recursive if o.type == "MESH" and any(s.material and s.material.get("role") in roles for s in o.material_slots)]
    print("STATS tris", count_tris(obs), {o.name: count_tris([o]) for o in obs})
    unwrap(obs, roles, .0025); imgs, _ = bake_maps(obs, roles, name, size or SIZE, paint, os.path.join(OUT, "tex"), samples=10)
    pm = textured_material(tag + "_Paint", imgs); swap_materials(obs, {r: pm for r in roles})
    for o in obs: merge_slots(o)
    export_glb(os.path.join(OUT, "glb", name + ".glb"), root, animations=bool(anim)); print("DONE")


def merge_slots(o):
    me = o.data; first = {}; remap = {i: first.setdefault(m.name, i) for i, m in enumerate(me.materials)}
    idx = [remap[p.material_index] for p in me.polygons]; keep = sorted(set(idx)); mm = [me.materials[i] for i in keep]; me.materials.clear()
    for m in mm: me.materials.append(m)
    for p, i in zip(me.polygons, idx): p.material_index = keep.index(i)


def join(obs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = o.data.name = name; return o
