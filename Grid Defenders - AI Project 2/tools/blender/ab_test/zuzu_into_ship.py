"""Puts the finished Zuzu (blend/zuzu_v5.blend) into his fishbowl ship and exports the game file. The ship itself is
not touched or baked again.   run.sh zuzu_into_ship.py A|B"""
import bpy, sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
BASE = os.path.dirname(HERE)
var = sys.argv[-1]
bpy.ops.wm.open_mainfile(filepath=os.path.join(BASE, "blend", f"bowl_{var}.blend"))
import addon_utils
addon_utils.enable("io_scene_gltf2")
import ab_kit
ab_kit.scene = bpy.context.scene
root = bpy.data.objects["Zuzu_Fishbowl"]
old = bpy.data.objects.get("Zuzu")
if old:
    for o in list(old.children_recursive) + [old]:
        bpy.data.objects.remove(o)
bpy.ops.outliner.orphans_purge(do_recursive=True)
with bpy.data.libraries.load(os.path.join(BASE, "blend", "zuzu_v5.blend")) as (src, dst):
    dst.objects = [n for n in src.objects if n.startswith("Zuzu") and n != "ZuzuOnly"]
for o in dst.objects:
    bpy.context.scene.collection.objects.link(o)
fish = bpy.data.objects["Zuzu"]
fish.parent = root
for o in list(bpy.data.objects):
    if o.name.startswith("ZuzuOnly"):
        bpy.data.objects.remove(o)
sc = bpy.context.scene
sc.render.fps, sc.frame_start, sc.frame_end = 24, 0, 192
sc.frame_set(0)
bpy.context.view_layer.update()
print("STATS", var, "tris", ab_kit.count_tris(root.children_recursive), "fish tris", ab_kit.count_tris(fish.children_recursive))
ab_kit.export_glb(os.path.join(BASE, "glb", f"zuzu_{var}_v5.glb"), root)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BASE, "blend", f"bowl_{var}_v5.blend"))
print("DONE")
