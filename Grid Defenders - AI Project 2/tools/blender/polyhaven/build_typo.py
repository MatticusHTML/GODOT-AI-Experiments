"""Typo's ship "Strikethrough" with a Poly Haven skin. The finished ship is opened as it is (Typo, the dandelion and the idle animation untouched) and only the ship's paint is baked again:
the white house paint now has thickness, dust and flaked edges over the black glass, and the machinery is real metal."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin import *
NAME = "typo_Paint"


def paint(m, role):
    g = S(m); bs = principled(m); src = {k: bs.inputs[k].links[0].from_socket for k in ("Base Color", "Roughness", "Metallic", "Normal") if bs.inputs[k].links}
    base = src["Base Color"]; hsv = g.N.new("ShaderNodeSeparateColor"); hsv.mode = "HSV"; g.link(base, hsv.inputs[0]); hue, sat, val = hsv.outputs; f = lambda s: g.bw(s) if s.type == "RGBA" else s
    white = g.mul(g.step(val, .22, .42), g.step(sat, .45, .25)); r0, m0 = f(src["Roughness"]), f(src["Metallic"]); mech = g.step(m0, .42, .60); glass = g.mul(g.step(val, .16, .08), g.sub(1.0, mech)); hold = lambda c, k, a: g.mix(a, c, g.mix(1.0, c, g.vmath("SCALE", (1, 1, 1), scale=k), "MULTIPLY", clamp=False), clamp=False)
    c = hold(hold(base, g.grain("weathered_pvc_tank", .8), g.mul(white, .75)), g.grain("metal_plate_02", 1.1), g.mul(mech, .8))
    e = g.edges(.028); fine = g.noise(28.0, 4.0, .65, 2.0); big = g.noise(4.0, 3.0, .6, 4.0)
    flake = g.mul(white, g.step(g.add(g.mul(e, .30), g.add(g.mul(fine, .45), g.mul(big, .42))), .84, .87)); c = g.mix(flake, c, (.010, .012, .022))      # black glass where the paint came off
    halo = g.mul(g.mul(white, g.sub(1.0, flake)), g.step(g.add(g.mul(e, .30), g.add(g.mul(fine, .45), g.mul(big, .42))), .79, .84)); c = g.mix(g.mul(halo, .35), c, (1.0, 1.0, 1.0))
    run = g.N.new("ShaderNodeMapping"); g.link(g.pos, run.inputs[0]); run.inputs["Scale"].default_value = (12.0, 1.1, 12.0); st = g.mul(g.mul(g.step(g.noise(1.0, 4.0, .6, 7.0, vec=run.outputs[0]), .54, .78), white), .40); c = g.mix(st, c, g.mix(1.0, c, (.50, .47, .46), "MULTIPLY"))
    dust = g.mul(g.mul(glass, g.step(g.grain("rusty_metal_02", 1.1), 1.1, 1.6)), .10); c = g.mix(dust, c, (.55, .60, .70))
    r = g.add(g.add(r0, g.mul(white, g.mul(g.shine("weathered_pvc_tank", .8), 1.2))), g.add(g.mul(mech, g.shine("metal_plate_02", 1.1)), g.mul(dust, 2.0))); r = g.add(g.mul(r, g.sub(1.0, flake)), g.mul(flake, .14))
    h = g.sub(g.add(g.mul(g.relief("weathered_pvc_tank", .8), g.mul(white, .5)), g.mul(g.relief("metal_plate_02", 1.1), g.mul(mech, .5))), g.mul(flake, .9))
    out = g.finish(m, c, r, m0, h, ao=(.08, .62)); out["normal"] = g.bump(h, 1.0, .0035, normal=src["Normal"]) if "Normal" in src else out["normal"]; return out


if __name__ == "__main__":
    reset(); ab_kit.scene = bpy.context.scene; bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, "before", "typo.glb"))
    for o in list(bpy.data.objects):
        if o.name.startswith("Icosphere"): bpy.data.objects.remove(o)
    old = bpy.data.materials[NAME]; root = bpy.data.objects["Typo_Strikethrough"]; old["role"] = "old"
    obs = [o for o in bpy.data.objects if o.type == "MESH" and any(s.material == old for s in o.material_slots)]; print("STATS parts", [o.name for o in obs]); bpy.context.scene.frame_set(0)
    imgs, _ = bake_maps(obs, ("old",), "typo", SIZE, paint, os.path.join(OUT, "tex"), samples=10); pm = textured_material(NAME, imgs, 1.0); old.name = "old_paint"; pm.name = NAME
    for o in obs:
        for s in o.material_slots:
            if s.material == old: s.material = pm
    lo, hi = min(a.frame_range[0] for a in bpy.data.actions), max(a.frame_range[1] for a in bpy.data.actions); bpy.context.scene.frame_start, bpy.context.scene.frame_end = int(lo), int(round(hi)); print("STATS frames", lo, hi, bpy.context.scene.render.fps)
    export_glb(os.path.join(OUT, "glb", "typo.glb"), root); print("DONE")
