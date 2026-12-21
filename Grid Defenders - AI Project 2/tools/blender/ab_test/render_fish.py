"""Renders Zuzu alone, swimming one full loop, with the camera following him (frames for the preview GIF).
  blender -b blend/bowl_B.blend --python scripts/render_fish.py -- <out folder> [step]"""
import bpy, sys, os, math
from mathutils import Vector
argv = sys.argv[sys.argv.index("--") + 1:]
out = argv[0]
step = int(argv[1]) if len(argv) > 1 else 2
os.makedirs(out, exist_ok=True)
sc = bpy.context.scene
fish = bpy.data.objects["Zuzu"]
keep = set(fish.children_recursive) | {fish}
for o in sc.objects:
    if o.type == "MESH":
        o.hide_render = o not in keep
cam = sc.camera
cam.data.lens = 60
sc.render.engine = "BLENDER_EEVEE"
sc.eevee.taa_render_samples = 24
sc.render.resolution_x, sc.render.resolution_y = 640, 520
sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.02, 0.07, 0.13, 1)
sc.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.2
n = 0
for f in range(0, 192, step):
    sc.frame_set(f)
    bpy.context.view_layer.update()
    c = fish.matrix_world.translation
    # a fixed camera direction (from the front-right, a little above), following his position
    loc = c + Vector((0.95, 1.55, 0.45)) * 0.8
    cam.location = loc
    cam.rotation_euler = (c - loc).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(out, f"f_{n:04d}.png")
    bpy.ops.render.render(write_still=True)
    n += 1
print("DONE", n)
