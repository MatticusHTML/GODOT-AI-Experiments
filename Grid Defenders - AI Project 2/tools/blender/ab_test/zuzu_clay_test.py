"""Quick clay look of the sculpt from the reference angles: run.sh zuzu_clay_test.py [voxel] [paint]"""
import bpy, sys, os, time, math, importlib
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import zuzu_sculpt as zs, zuzu_studio as st
argv = sys.argv[sys.argv.index("--") + 1:]
t0 = time.time()
bpy.ops.wm.read_factory_settings(use_empty=True)
vox = float(argv[0]) if argv else 0.004
pts, quads, G = zs.clay_mesh(vox)
print("STATS clay", len(pts), "points", round(time.time() - t0, 1), "s")
me = bpy.data.meshes.new("clay")
me.vertices.add(len(pts)); me.vertices.foreach_set("co", pts.astype(np.float32).ravel())
me.loops.add(len(quads) * 4); me.loops.foreach_set("vertex_index", quads.astype(np.int32).ravel())
me.polygons.add(len(quads)); me.polygons.foreach_set("loop_start", np.arange(len(quads), dtype=np.int32) * 4)
me.update(calc_edges=True); me.validate(); me.shade_smooth()
ob = bpy.data.objects.new("clay", me); bpy.context.scene.collection.objects.link(ob)
PAINT = "paint" in argv
if PAINT:
    ss = ob.modifiers.new("s", "SUBSURF"); ss.levels = 1; ss.render_levels = 1
    dg = bpy.context.evaluated_depsgraph_get(); me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); ob.modifiers.clear(); ob.data = me2; me = me2
    n = len(me.vertices); P = np.empty(n * 3, np.float32); me.vertices.foreach_get("co", P)
    P2, col, rough = zs.finish(P.reshape(-1, 3).astype(float), zs.Field(G, vox))
    me.vertices.foreach_set("co", P2.astype(np.float32).ravel()); me.update()
    lin = np.where(col <= 0.04045, col / 12.92, ((col + 0.055) / 1.055) ** 2.4)
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.concatenate([lin, rough[:, None]], 1).astype(np.float32).ravel())
    print("STATS painted", n, round(time.time() - t0, 1), "s")
m = bpy.data.materials.new("clay"); m.use_nodes = True
b = [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
b.inputs["Base Color"].default_value = (0.85, 0.33, 0.08, 1); b.inputs["Roughness"].default_value = 0.4
if PAINT:
    a = m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"
    m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"]); m.node_tree.links.new(a.outputs["Alpha"], b.inputs["Roughness"])
    b.inputs["Subsurface Weight"].default_value = 0.2; b.inputs["Subsurface Scale"].default_value = 0.03; b.inputs["Subsurface Radius"].default_value = (1, .35, .12)
me.materials.append(m)
st.test_eyes(zs)
st.studio()
st.shoot(os.path.join(os.path.dirname(os.path.dirname(HERE)), "Zuzu", "v5", "clay"), st.ANGLES)
print("DONE", round(time.time() - t0, 1))
