"""The 'more polygons' pass for Mission 1's Earth props (shared by the three test versions).

  blender -b --factory-startup -t 6 --python props_hd.py -- <in folder assets/earth3d> <out folder assets/earth_hd>

Hard shapes (walls, roofs, cars, metal) get rounded bevels, so edges catch the light instead of ending in a razor line.
Soft shapes (leaves, rock, straw, dirt, Brood growth) are subdivided and pushed in and out with noise, so tree crowns turn
into lumpy leafy clumps and rocks into real boulders. Material names are kept, so the game can swap in textures.
"""
import bpy, bmesh, os, sys, math
from mathutils import Vector, noise

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, DST = argv[0], argv[1]
os.makedirs(DST, exist_ok=True)
SOFT = ("leaf", "rock", "straw", "dirt", "brood_flesh", "brood_chitin", "scorch")
NO_BEVEL = ("glass", "win", "lamp", "headlight", "taillight", "fire", "line_", "asphalt", "sign_")


def mat_key(m):
    return (m.name if m else "").lower().replace("earth_", "")


def process(ob):
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    keys = [mat_key(s.material) for s in ob.material_slots]
    soft = [f for f in bm.faces if keys and any(k in keys[f.material_index] for k in SOFT)]
    if soft:
        edges = list({e for f in soft for e in f.edges})
        size = max(ob.dimensions) or 1.0
        cuts = 3 if size < 4 else 2
        bmesh.ops.subdivide_edges(bm, edges=edges, cuts=cuts, use_grid_fill=True, smooth=0.6)
        vs = {v for f in bm.faces if keys and any(k in keys[f.material_index] for k in SOFT) for v in f.verts}
        bm.normal_update()
        seed = Vector((hash(ob.name) % 97, 3.1, 7.7))
        for v in vs:
            p = v.co * (2.2 / max(0.5, size ** 0.5)) + seed
            k = "rock" if any("rock" in keys[f.material_index] for f in v.link_faces) else "soft"
            amp = (0.09 if k == "rock" else 0.12) * max(0.6, size ** 0.5)
            v.co += v.normal * noise.noise(p) * amp
        for f in bm.faces:
            if keys and any(k in keys[f.material_index] for k in SOFT):
                f.smooth = True
    bm.to_mesh(me)
    bm.free()
    hard = [i for i, k in enumerate(keys) if not any(s in k for s in SOFT + NO_BEVEL)]
    if hard:
        # bevel only edges between hard faces: mark them with a vertex group of hard-face verts
        vg = ob.vertex_groups.new(name="hard")
        idx = {v for p in me.polygons if p.material_index in hard for v in p.vertices}
        vg.add(list(idx), 1.0, "REPLACE")
        bev = ob.modifiers.new("Bevel", "BEVEL")
        bev.width = min(0.08, 0.02 * max(ob.dimensions))
        bev.segments = 2
        bev.limit_method = "VGROUP"
        bev.vertex_group = "hard"
        bev.harden_normals = False
        bev.miter_outer = "MITER_ARC"
    try:
        me.set_sharp_from_angle(angle=math.radians(32))
    except Exception:
        pass
    for p in me.polygons:
        p.use_smooth = True


done = 0
for f in sorted(os.listdir(SRC)):
    if not f.endswith(".glb"):
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, f))
    before = after = 0
    for ob in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        before += sum(len(p.vertices) - 2 for p in ob.data.polygons)
        process(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    for ob in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        ev = ob.evaluated_get(dg)
        after += sum(len(p.vertices) - 2 for p in ev.data.polygons)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(DST, f), export_format="GLB", use_selection=True, export_apply=True,
                              export_cameras=False, export_lights=False, export_yup=True, export_animations=False)
    print("HD", f, before, "->", after)
    done += 1
print("DONE", done)
