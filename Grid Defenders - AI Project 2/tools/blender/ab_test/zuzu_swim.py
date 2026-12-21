"""Films Zuzu alone swimming his whole loop on the references' navy backdrop: run.sh zuzu_swim.py <out folder> <first> <last> (frames, every 2nd)"""
import bpy, sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import zuzu_studio as st
out, a, b = sys.argv[-3], int(sys.argv[-2]), int(sys.argv[-1])
bpy.ops.wm.open_mainfile(filepath=os.path.join(os.path.dirname(HERE), "blend", "zuzu_v5.blend"))
st.studio(res=(600, 600), samples=24)
sc = bpy.context.scene
f = bpy.data.objects["Zuzu"]
for n in range(a, b, 2):
    sc.frame_set(n)
    p = f.matrix_world.translation
    st.aim(-28, 10, c=(p.x, p.y - 0.02, p.z + 0.07), dist=2.95)
    sc.render.filepath = os.path.join(out, f"f_{n // 2:04d}.png")
    bpy.ops.render.render(write_still=True)
print("DONE")
