"""A small photo studio for Zuzu: the references' navy backdrop, soft lights that follow the camera, same angles."""
import bpy, math, os
from mathutils import Vector
import ab_kit
from ab_kit import hexcol

# name, azimuth, elevation (0 = facing us, negative = his nose points to our left)
ANGLES = [("1_front", -4, 2), ("2_threeq", -36, 6), ("3_low", -28, -14), ("4_side", -92, 6), ("5_rear", -132, 8), ("6_rear2", 140, 12)]


def studio(res=(640, 600), samples=48):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = samples
    for a in ("use_raytracing",):
        if hasattr(sc.eevee, a):
            setattr(sc.eevee, a, True)
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = res
    w = bpy.data.worlds.new("Studio")
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    nt = w.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    out, bg, amb, lp, mix = N("ShaderNodeOutputWorld"), N("ShaderNodeBackground"), N("ShaderNodeBackground"), N("ShaderNodeLightPath"), N("ShaderNodeMixShader")
    bg.inputs["Color"].default_value = hexcol("#0d1b2a")
    amb.inputs["Color"].default_value = hexcol("#d8dde8")
    amb.inputs["Strength"].default_value = 0.5
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs["Fac"])
    nt.links.new(amb.outputs[0], mix.inputs[1])
    nt.links.new(bg.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    cd = bpy.data.cameras.new("Cam")
    cd.lens = 70
    cam = bpy.data.objects.new("Cam", cd)
    sc.collection.objects.link(cam)
    sc.camera = cam
    for nm, e, col, ang in (("Key", 2.7, "#fff6ec", 25), ("Fill", 0.7, "#dfe8ff", 60), ("Rim", 2.2, "#ffe0c0", 15)):
        ld = bpy.data.lights.new(nm, "SUN")
        ld.energy, ld.color, ld.angle = e, hexcol(col)[:3], math.radians(ang)
        sc.collection.objects.link(bpy.data.objects.new(nm, ld))


def aim(az, el, c=(0, -0.14, 0.06), dist=3.35):
    c = Vector(c)
    a, e = math.radians(az), math.radians(el)
    d = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
    cam = bpy.context.scene.camera
    cam.location = c + d * dist
    cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
    right = d.cross(Vector((0, 0, 1))).normalized()
    up = Vector((0, 0, 1))
    for nm, v in (("Key", d * 0.75 - right * 0.45 + up * 0.85), ("Fill", d * 0.6 + right * 0.8 + up * 0.1), ("Rim", -d * 0.7 + right * 0.5 + up * 0.7)):
        bpy.data.objects[nm].rotation_euler = (-v).to_track_quat("-Z", "Y").to_euler()


def shoot(prefix, angles, **kw):
    for nm, az, el in angles:
        aim(az, el, **kw)
        bpy.context.scene.render.filepath = f"{prefix}_{nm}.png"
        bpy.ops.render.render(write_still=True)
    print("RENDERED", prefix)


def test_eyes(zs):
    """Plain stand-in eyeballs for clay checks."""
    for s in (1, -1):
        for r, col, off in ((zs.R_EYE, (0.9, 0.9, 0.88, 1), 0.0), (0.075, (0.02, 0.35, 0.05, 1), 0.0465), (0.04, (0.004, 0.004, 0.004, 1), 0.0825)):
            yaw = math.radians(4)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=r,
                                                 location=(s * zs.EYE[0] + s * math.sin(yaw) * off, zs.EYE[1] + off, zs.EYE[2]))
            o = bpy.context.object
            bpy.ops.object.shade_smooth()
            m = bpy.data.materials.new("e")
            m.use_nodes = True
            b = [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
            b.inputs["Base Color"].default_value = col
            b.inputs["Roughness"].default_value = 0.15
            o.data.materials.append(m)
