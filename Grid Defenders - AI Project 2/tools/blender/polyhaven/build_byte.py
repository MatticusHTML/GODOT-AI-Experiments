"""Byte's ship "Bitrunner" with a Poly Haven skin: the same boxy ship, now yellow machine paint with real scrapes, rubber stripes and bolted steel."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin import *
SRC = os.path.join(os.path.dirname(HERE), "ship_sources", "pixel.glb")
ROLES = ("yellow", "dark", "stripe", "screen"); LOOK = {"Bitrunner_Yellow": "yellow", "Bitrunner_DarkMetal": "dark", "Bitrunner_Stripe": "stripe", "Bitrunner_Screen": "screen"}


def paint(m, role):
    g = S(m); az = g.math("ABSOLUTE", g.z); ay = g.math("ABSOLUTE", g.y)
    fx, fy, fz = (g.step(g.math("ABSOLUTE", n), .6, .8) for n in (g.nx, g.ny, g.nz)); box = g.mul(g.step(g.ax, .79, .78), g.step(az, .69, .68))
    front = g.mul(fy, box); side = g.mul(fx, box); top = g.mul(fz, box)
    if role == "yellow":
        # plates: one line round the middle that steps down beside the screen, corner bolts, a hatch on each side
        jog = g.mix(g.step(g.y, .08, .081), g.val(-.10), g.val(.06)); jog = g.bw(jog)
        seams = g.mx(g.mul(side, g.mx(g.line(g.sub(g.z, jog), .0085), g.mul(g.line(g.sub(g.y, .08), .0085), g.inside(g.z, -.10, .06)), g.line(g.rrect(g.y, g.z, (.50, -.36), (.12, .13), .03), .0075))), g.mul(front, g.mul(g.step(g.ax, .50, .51), g.line(g.sub(g.z, -.08), .0085))),
                     g.mul(top, g.line(g.sub(g.y, -.24), .0085)), g.mul(g.step(g.ax, .80, .82), g.mx(g.at(g.y, .20, -.32, w=.0075))))
        bolt = None
        for u, v, w_ in ((g.ax, az, front), (ay, az, side), (g.ax, ay, top)):
            d = g.math("SQRT", g.add(g.math("POWER", g.sub(u, .595 if v is az else .56), 2.0), g.math("POWER", g.sub(v, .53 if v is az else .56), 2.0))); h_ = g.mul(w_, g.mx(g.mul(g.step(d, .030, .027), .8), g.line(g.sub(d, .034), .008))); bolt = h_ if bolt is None else g.mx(bolt, h_)
        b = g.rgb(hexcol("#f2b01a")[:3])
        for file, u, v, c, sz, gate in (("bit_name.png", g.y, g.z, (.44, .27), (.44, .070), g.mul(side, g.step(g.x, 0, .001))), ("bit_name.png", g.mul(g.y, -1.0), g.z, (-.44, .27), (.44, .070), g.mul(side, g.step(g.x, 0, -.001))),
                ("bit_up.png", g.y, g.z, (-.57, -.36), (.17, .22), g.mul(side, g.step(g.x, 0, .001))), ("bit_up.png", g.mul(g.y, -1.0), g.z, (.57, -.36), (.17, .22), g.mul(side, g.step(g.x, 0, -.001))),
                ("bit_code.png", g.mul(g.x, -1.0), g.z, (.50, -.545), (.17, .060), g.mul(front, g.step(g.y, 0, .001)))):
            dc, da = g.decal(file, u, v, c, sz, gate); b = g.mix(g.mul(da, .92), b, dc)
        c, r, me, h = coat(g, b, "rusty_metal_03", .55, .0, .40, .12, seams=seams, wear=.95, edge=.045, line=(.05, .028, .004), streaks=.30, bumps=.10, under=(.36, .35, .34), seed=3.0)
        # the rust photo decides where the paint is scraped to metal: only its darkest spots, and mostly low down
        dk = g.step(g.add(g.grain("rusty_metal_03", .55), g.mul(g.noise(1.7, 3.0), 1.1)), .78, .66); dk = g.mul(dk, .85)
        c = g.mix(dk, c, g.mix(g.noise(20.0), (.20, .085, .025), (.33, .30, .27))); r = g.add(r, g.mul(dk, .25)); me = g.mx(me, g.mul(dk, .55)); h = g.sub(h, g.mul(dk, .3))
        dirt = g.mul(g.step(g.noise(2.2, 6.0, .65, 5.0), .48, .78), .38); c = g.mix(dirt, c, g.mix(1.0, c, (.46, .34, .22), "MULTIPLY"))
        c = g.mix(g.mul(bolt, .85), c, (.10, .10, .11)); h = g.add(h, g.mul(bolt, .8)); me = g.mx(me, g.mul(bolt, .8)); return g.finish(m, c, r, me, h, bump=.006, ao=(.20, .42))
    if role == "stripe":
        k = g.grain("rubber_tiles", 1.1); c = g.mix(1.0, g.rgb((.010, .011, .014)), g.vmath("SCALE", (1, 1, 1), scale=k), "MULTIPLY", clamp=False); e = g.edges(.03); c = g.mix(g.mul(e, .12), c, (.10, .10, .11))
        return g.finish(m, c, g.add(.80, g.shine("rubber_tiles", 1.1)), 0.0, g.mul(g.relief("rubber_tiles", 1.1), .9), bump=.006)
    if role == "screen": return g.finish(m, g.rgb((.002, .008, .006)), .12, 0.0, g.val(0.0))
    vent = g.mul(g.step(g.y, -.6, -.61), g.val(0.0))
    c, r, me, h = steel(g, (.13, .14, .17), "metal_plate_02", 1.1, amount=.75, rough=.40, metal=.75, wear=.9, bumps=.25); return g.finish(m, c, r, me, h, bump=.006)


if __name__ == "__main__":
    reset(); ab_kit.scene = bpy.context.scene; M = mats("Bitrunner", {r: ("#888888", 0, .5) for r in ROLES}); bpy.ops.import_scene.gltf(filepath=SRC)
    root = next(o for o in bpy.data.objects if o.type == "EMPTY" and o.parent is None); hull_ = []; mixed = bpy.data.objects["Antenna_Vents"]
    # the red beacon keeps its glow, so it stays a part of its own
    bpy.ops.object.select_all(action="DESELECT"); mixed.select_set(True); bpy.context.view_layer.objects.active = mixed; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.separate(type="MATERIAL"); bpy.ops.object.mode_set(mode="OBJECT")
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        merge_slots(o); names = [s.material.name for s in o.material_slots]
        if any(n in LOOK for n in names):
            for s in o.material_slots: s.material = M[LOOK[s.material.name]]
            hull_.append(finish(o, {"Body": .035, "Screen": .010, "Thrusters": .012}.get(o.name, .005), 24, 32))
        elif "Beacon" in names[0]: beacon = o
    body = join(hull_, "_tmp"); beacon.name = beacon.data.name = "Antenna_Vents"; body.name = body.data.name = "Body"
    bake_and_export("Pixel", "pixel", root, ROLES, paint)
