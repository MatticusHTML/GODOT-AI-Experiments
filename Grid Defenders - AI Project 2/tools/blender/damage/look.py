"""Quick look at a ship glb from the game's side of things: rear three-quarter, front, top, left. look.py <out.png> <glb> [glb...]"""
import bpy, sys, math, mathutils
argv = sys.argv[sys.argv.index("--")+1:]
out, glbs = argv[0], argv[1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "BLENDER_EEVEE"
sc.render.resolution_x = sc.render.resolution_y = 640
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.35,0.45,0.65,1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sc.view_settings.view_transform = "Standard"
for rot,e in (((50,0,30),3.0),((60,0,200),1.5)):
    l = bpy.data.lights.new("s","SUN"); l.energy = e; o = bpy.data.objects.new("s",l); o.rotation_euler=[math.radians(a) for a in rot]; sc.collection.objects.link(o)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 60
shots = []
for gi,g in enumerate(glbs):
    before = set(sc.objects)
    bpy.ops.import_scene.gltf(filepath=g)
    new = [o for o in sc.objects if o not in before]
    for o in new:
        if o.name.startswith("FX_"): o.hide_render = True
    for vi,(d) in enumerate([(5.2,-6.5,4.2),(-5.5,6.0,2.6),(0.3,-1.2,9.0),(-8.5,-0.8,1.0)]):
        # glTF -Z forward becomes +Y in Blender; behind the ship is -Y
        cam.location = d
        cam.rotation_euler = (mathutils.Vector((0,0,0)) - mathutils.Vector(d)).to_track_quat("-Z","Y").to_euler()
        p = out.replace(".png", f"_{gi}_{vi}.png"); sc.render.filepath = p; bpy.ops.render.render(write_still=True); shots.append(p)
    for o in new: bpy.data.objects.remove(o, do_unlink=True)
import numpy as np
W=640; H=640
sheet = np.zeros((H*len(glbs), W*4, 4), dtype=np.float32)
for i,p in enumerate(shots):
    im = bpy.data.images.load(p); a = np.array(im.pixels[:],dtype=np.float32).reshape(H,W,4); r=i//4; c=i%4
    sheet[H*(len(glbs)-1-r):H*(len(glbs)-r), W*c:W*(c+1)] = a
im = bpy.data.images.new("s", W*4, H*len(glbs)); im.pixels = sheet.ravel(); im.filepath_raw = out; im.file_format="PNG"; im.save()
import os
for p in shots: os.remove(p)
print("DONE")
