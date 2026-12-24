"""Zuzu's ship "Bubblewing" with a Poly Haven skin. The finished ship is opened as it is (fish, bowl, joints and idle animation untouched) and only its paint is baked again:
the old picture stays underneath, with real enamel, rubber and a little sea salt on top. Zuzu himself is never touched."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin import *
NAME = "zuzu_B_Paint"


def paint(m, role):
    g = S(m); bs = principled(m); src = {k: bs.inputs[k].links[0].from_socket for k in ("Base Color", "Roughness", "Metallic", "Normal", "Emission Color") if bs.inputs[k].links}
    base = src["Base Color"]; hsv = g.N.new("ShaderNodeSeparateColor"); hsv.mode = "HSV"; g.link(base, hsv.inputs[0]); hue, sat, val = hsv.outputs
    black = g.step(val, .10, .05); enamel = g.mul(g.step(sat, .25, .45), g.sub(1.0, black)); wn = g.N.new("ShaderNodeNewGeometry").outputs["Position"]
    k = g.grain("green_metal_rust", 1.5); kr = g.grain("rubber_tiles", 2.4); tint = lambda c, v, a: g.mix(a, c, g.mix(1.0, c, g.vmath("SCALE", (1, 1, 1), scale=v), "MULTIPLY", clamp=False), clamp=False)
    c = tint(tint(base, k, g.mul(enamel, .85)), kr, g.mul(black, .9))
    e = g.edges(.022); fine = g.noise(30.0, 4.0, .65, 2.0); big = g.noise(5.0, 3.0, .6, 4.0)
    chip = g.mul(enamel, g.mul(g.step(g.add(g.mul(e, .60), g.add(g.mul(fine, .45), g.mul(big, .35))), .92, .95), g.step(e, .1, .4)))
    c = g.mix(g.mul(g.mul(e, enamel), .22), c, g.mix(.55, c, (1.0, .92, .84))); c = g.mix(chip, c, (.40, .40, .42))
    salt = g.mul(g.mul(g.step(g.grain("rusty_metal_02", 1.3), 1.15, 1.5), g.step(big, .45, .62)), g.mul(g.sub(1.0, e), .30)); c = g.mix(salt, c, (.80, .84, .82))
    run = g.N.new("ShaderNodeMapping"); g.link(g.pos, run.inputs[0]); run.inputs["Scale"].default_value = (16.0, 16.0, 1.6); st = g.mul(g.step(g.noise(1.0, 4.0, .6, 7.0, vec=run.outputs[0]), .55, .78), .35); c = g.mix(st, c, g.mix(1.0, c, (.45, .36, .36), "MULTIPLY"))
    r0 = src["Roughness"]; r0 = g.bw(r0) if r0.type == "RGBA" else r0
    r = g.add(g.add(r0, g.mul(enamel, g.sub(g.mul(g.shine("green_metal_rust", 1.5), 1.5), .06))), g.add(g.mul(black, g.add(.16, g.shine("rubber_tiles", 2.4))), g.mul(salt, .4)))
    m0 = src["Metallic"]; m0 = g.bw(m0) if m0.type == "RGBA" else m0; me = g.mx(m0, g.mul(chip, .8))
    h = g.sub(g.add(g.mul(g.mul(g.relief("rubber_tiles", 2.4), black), .9), g.mul(g.relief("green_metal_rust", 1.5), .3)), g.mul(chip, .4))
    out = g.finish(m, c, r, me, h, emit=src.get("Emission Color"), ao=(.07, .62)); out["normal"] = g.bump(h, 1.0, .0035, normal=src["Normal"]) if "Normal" in src else out["normal"]; return out


if __name__ == "__main__":
    reset(); ab_kit.scene = bpy.context.scene; bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, "before", "zuzu.glb"))
    for o in list(bpy.data.objects):
        if o.name.startswith("Icosphere"): bpy.data.objects.remove(o)
    old = bpy.data.materials[NAME]; es = principled(old).inputs["Emission Strength"].default_value; root = bpy.data.objects["Zuzu_Fishbowl"]; old["role"] = "old"
    obs = [o for o in bpy.data.objects if o.type == "MESH" and any(s.material == old for s in o.material_slots)]; print("STATS parts", len(obs), "glow", es)
    if bpy.data.actions: bpy.context.scene.frame_set(0)
    imgs, _ = bake_maps(obs, ("old",), "zuzu", SIZE, paint, os.path.join(OUT, "tex"), samples=10)
    pm = textured_material(NAME, imgs, es); old.name = "old_paint"; pm.name = NAME
    for o in obs:
        for s in o.material_slots:
            if s.material == old: s.material = pm
    lo, hi = min(a.frame_range[0] for a in bpy.data.actions), max(a.frame_range[1] for a in bpy.data.actions); bpy.context.scene.frame_start, bpy.context.scene.frame_end = int(lo), int(round(hi)); print("STATS frames", lo, hi, bpy.context.scene.render.fps)
    export_glb(os.path.join(OUT, "glb", "zuzu.glb"), root); print("DONE")
