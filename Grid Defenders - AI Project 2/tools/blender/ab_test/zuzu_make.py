"""Builds Zuzu alone and photographs him from the reference angles: run.sh zuzu_make.py  (saves blend/zuzu_v5.blend)"""
import bpy, sys, os, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import ab_kit, zuzu_fish as zf, zuzu_studio as st
t0 = time.time()
ab_kit.reset()
root = ab_kit.empty("ZuzuOnly")
anim = ab_kit.Anim(frames=192)
fish = zf.build_zuzu(root, anim)
anim.bake()
print("STATS tris", ab_kit.count_tris([o for o in root.children_recursive if o.type == "MESH"]), round(time.time() - t0, 1), "s")
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(HERE), "blend", "zuzu_v5.blend"))
fish.animation_data_clear(); fish.location = (0, 0, 0); fish.rotation_euler = (0, 0, 0)
ab_kit.scene.frame_set(30)
st.studio(samples=24)
st.shoot(os.path.join(os.path.dirname(os.path.dirname(HERE)), "Zuzu", "v5", "fish"), st.ANGLES, dist=2.9)
print("DONE", round(time.time() - t0, 1))
