"""Close look at his face from the saved model, with and without parts of the material (to find where a flaw comes from)."""
import bpy, sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import zuzu_studio as st
bpy.ops.wm.open_mainfile(filepath=os.path.join(os.path.dirname(HERE), "blend", "zuzu_v5.blend"))
f = bpy.data.objects["Zuzu"]; f.animation_data_clear(); f.location = (0, 0, 0); f.rotation_euler = (0, 0, 0)
bpy.context.scene.frame_set(30)
st.studio(res=(640, 480), samples=16)
V = os.path.join(os.path.dirname(os.path.dirname(HERE)), "Zuzu", "v5")
kw = dict(c=(0, 0.25, 0.08), dist=1.1)
st.shoot(V + "/zoom_all", [("a", -8, 8)], **kw)
m = bpy.data.materials["Zuzu_Skin"]; b = [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
nl = b.inputs["Normal"].links[0]; ns = nl.from_socket; m.node_tree.links.remove(nl)
st.shoot(V + "/zoom_nonormal", [("a", -8, 8)], **kw)
m.node_tree.links.new(ns, b.inputs["Normal"])
for k in ("Base Color", "Emission Color"):
    for l in list(b.inputs[k].links): m.node_tree.links.remove(l)
    b.inputs[k].default_value = (.8, .35, .08, 1)
st.shoot(V + "/zoom_nocolor", [("a", -8, 8)], **kw)
