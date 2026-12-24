"""Redline's ship "Redline" with a Poly Haven skin. Same shape, size and markers as before: the needle, the low canopy, the one big engine.
See skin.py. The wings, fin and gold trim are the old parts with softer edges; hull, canopy and engine are the old outlines made rounder."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin import *
SRC = os.path.join(os.path.dirname(HERE), "ship_sources", "rhys.glb")
TABLE = {"hull": ("#c4142a", .3, .3), "wing": ("#c4142a", .3, .3), "cowl": ("#c4142a", .3, .3), "white": ("#f1f3ee", 0, .3), "gold": ("#e8a92c", .9, .3), "dark": ("#2b2d33", .7, .4), "chrome": ("#b8bec9", .9, .25),
         "rubber": ("#1a1b20", 0, .7)}
ROLES = tuple(TABLE)
SECS = [(3.1, .0, .0, -.02), (2.0, .17, .15, 0), (.9, .36, .33, .02), (0, .52, .48, .03), (-.9, .60, .56, .03), (-1.45, .70, .66, .02)]      # y, width, height, middle
CAN = [(.75, .0, .0, .20), (.35, .26, .24, .25), (-.25, .32, .34, .29), (-.80, .24, .20, .27), (-1.05, .0, .0, .26)]


def track(secs, y):          # a smooth curve through the old cross sections
    for i in range(len(secs) - 1):
        a, b = secs[i], secs[i + 1]
        if b[0] <= y <= a[0]:
            t = (y - a[0]) / (b[0] - a[0]); out = []
            for k in (1, 2, 3):
                d = (b[k] - a[k]) / (b[0] - a[0]); p = secs[max(0, i - 1)]; q = secs[min(len(secs) - 1, i + 2)]
                m0 = (d + (a[k] - p[k]) / (a[0] - p[0])) / 2 if i else d; m1 = (d + (q[k] - b[k]) / (q[0] - b[0])) / 2 if i < len(secs) - 2 else d; h = b[0] - a[0]
                out.append((2*t**3 - 3*t*t + 1) * a[k] + (t**3 - 2*t*t + t) * h * m0 + (3*t*t - 2*t**3) * b[k] + (t**3 - t*t) * h * m1)
            return out
    return list(secs[-1][1:])


def point(secs, y, a, soft=.5, grow=0.0):
    w, h, c = track(secs, y); e = math.pi / 8; r = math.cos(e) / math.cos((a + e) % (2 * e) - e); r = r + (.962 - r) * soft
    return Vector((math.cos(a) * r * (w / 2 + grow), y, c + math.sin(a) * r * (h / 2 + grow)))


def ys(a, b, n): return [a + (b - a) * i / n for i in range(n + 1)]


def old_parts(M, names, bevel):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=SRC); got = []
    look = {"Redline_Crimson": "wing", "Redline_White": "white", "Redline_Gold": "gold", "Redline_DarkMetal": "dark", "Redline_Chrome": "chrome"}
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.name.split(".")[0] in names:
            mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = Matrix(); o.data.transform(mw)
            for s in o.material_slots: s.material = M[look[s.material.name.split(".")[0]]]
            got.append(o)
    for o in [o for o in bpy.data.objects if o not in before and o not in got]: bpy.data.objects.remove(o)
    for o in got: finish(o, bevel[o.name.split(".")[0]], 20, 34)
    return got


def body(M, root, open_cockpit=False):
    b = MB(M); N = 64
    rows = [3.085, 3.03, 2.9, 2.7, 2.45, 2.2] + ys(2.0, -1.45, 30); rings = [[point(SECS, y, TAU * k / N, .5 + .5 * max(0, min(1, (-.8 - y) / .4))) for k in range(N)] for y in rows]
    b.loft(rings, "hull", cap1=True, cap_key="dark", smooth=True)
    fus = finish(b.obj("Fuselage", root), 0, 30, 50)
    b = MB(M)
    # the engine: red cowl, brushed steel drum with a ring of cooling fins, burnt nozzle
    lathe(b, (0, 0, .02), [(-1.20, .30), (-1.285, .355), (-1.30, .372), (-1.53, .432), (-1.55, .432), (-1.552, .405), (-1.575, .405), (-1.58, .452), (-1.60, .460), (-1.725, .456), (-1.735, .435), (-1.915, .432), (-1.925, .452), (-2.13, .442), (-2.15, .436), (-2.155, .420), (-2.175, .420), (-2.18, .432), (-2.25, .400), (-2.25, .375), (-2.16, .335), (-2.06, .25)], 64,
          ["cowl"] * 5 + ["dark", "dark", "chrome", "chrome", "chrome", "dark", "dark", "chrome", "chrome", "chrome", "dark", "dark", "dark", "dark", "dark", "dark"], cap0=False, smooth=True)
    for k in range(40):
        a = TAU * k / 40; b.box((math.cos(a) * .446, -1.825, .02 + math.sin(a) * .446), (.036, .172, .014), "chrome", rot=(0, -math.degrees(a), 0), bevel=.004)
    for k in range(16):      # petals of the nozzle
        a = TAU * (k + .5) / 16; b.box((math.cos(a) * .412, -2.215, .02 + math.sin(a) * .412), (.014, .07, .115), "dark", rot=(0, -math.degrees(a), 13 * 0), bevel=.005)
    eng = finish(b.obj("Engine", root), .003, 32, 34)
    # two thin bows across the canopy
    if not open_cockpit:
        b = MB(M)
        for y in (.33, -.62): b.tube([point(CAN, y, math.radians(a), .5, .002) for a in range(-8, 189, 14)], .0085, "rubber", n=8, per=2)
        bows = [b.obj("Bows", root)]
    else: bows = []
    parts = old_parts(M, ("Wings", "Fin", "Trim_Gold"), {"Wings": .007, "Fin": .007, "Trim_Gold": .004})
    return fus, eng, bows, parts


def paint(m, role):
    g = S(m); T = {k: hexcol(v[0])[:3] for k, v in TABLE.items()}; left = g.step(g.x, .001, -.001)
    red = g.rgb(T["hull"]); ang = g.math("ARCTAN2", g.x, g.sub(g.z, .025)); rad = g.math("SQRT", g.add(g.math("POWER", g.x, 2.0), g.math("POWER", g.sub(g.z, .025), 2.0))); arc = g.mul(ang, rad)
    up = g.step(g.nz, .0, .3)
    if role == "hull":
        half = g.mul(rad, .30)      # the white racing stripe on the spine, as wide as the old top facet
        far = g.sub(g.math("ABSOLUTE", arc), half); on = g.mul(up, g.step(far, .001, -.001)); pin = g.mul(up, g.line(g.sub(far, .017), .0062))
        base = g.mix(on, red, T["white"]); base = g.mix(pin, base, T["white"])
        tip = g.step(g.y, 2.62, 2.625); base = g.mix(tip, base, (.60, .61, .64))
        st = (2.62, 2.05, 1.52, .98, -.98, -1.22); side = g.mul(g.inside(g.y, -1.22, 1.52), g.line(g.sub(g.z, .0), .0062))
        low = g.mul(g.inside(g.y, -1.22, .98), g.mul(g.step(g.nz, 0, -.05), g.line(g.sub(g.ax, .115), .0062)))
        wall = g.step(g.math("ABSOLUTE", g.nx), .3, .45); hatch = None; ring = None
        for c, hf in (((.55, .085), (.13, .040)), ((-.70, .10), (.12, .050)), ((1.22, .055), (.10, .024)), ((-1.05, -.10), (.075, .05))):
            d = g.rrect(g.y, g.z, c, hf, .016); l = g.mul(wall, g.line(d, .0055)); hatch = l if hatch is None else g.mx(hatch, l)
            t = g.mul(wall, g.step(d, 0, -.003)); ring = t if ring is None else g.mx(ring, t)
        seams = g.mx(g.at(g.y, *st), side, low, hatch)
        riv = g.mx(*[g.dots(g.sub(g.y, y + .017), arc, .034, .0042) for y in st[2:]])
        base = g.mix(g.mul(ring, .10), base, (.30, .01, .03))
        for file, c, sz in (("name.png", (.10, .115), (.46, .066)), ("small.png", (-.70, .10), (.17, .068))):
            for s in (1, -1):      # reads the right way round on both sides
                u = g.mul(g.y, float(-s if s > 0 else 1)); u = g.mul(g.y, -1.0) if s < 0 else g.y
                cc = (c[0] if s > 0 else -c[0], c[1]); dc, da = g.decal(file, u, g.z, cc, sz, g.mul(wall, g.step(g.x, 0, .001 * s))); base = g.mix(da, base, dc)
        c, r, me, h = coat(g, base, seams=seams, rivets=riv, wear=.2, edge=0, metal=.42, rough=.25); me = g.math("MULTIPLY", me, g.sub(1.0, g.mul(on, .8))); me = g.math("MAXIMUM", me, g.mul(tip, .9))
        return g.finish(m, c, r, me, h)
    if role in ("wing", "white"):
        flat = g.step(g.math("ABSOLUTE", g.nz), .5, .7); fin = g.step(g.math("ABSOLUTE", g.nx), .5, .7)
        sweep = g.add(g.y, g.mul(g.ax, .81)); l1 = g.mul(flat, g.mul(g.step(g.ax, .30, .31), g.mx(g.mul(g.at(sweep, -.22), g.step(g.y, -1.36, -1.35)), g.mul(g.at(g.y, -1.27), g.inside(g.ax, .30, 1.32)), g.mul(g.at(g.ax, .62, .98), g.step(g.y, .3, .29)))))
        l2 = g.mul(fin, g.mul(g.step(g.z, .30, .31), g.mx(g.at(g.z, .44), g.mul(g.at(g.y, -1.47), g.step(g.z, .72, .715)))))
        seams = g.mx(l1, l2); riv = g.mul(flat, g.mul(g.step(g.ax, .33, .34), g.mx(g.dots(g.sub(g.y, -1.288), g.ax, .04, .0042), g.mul(g.step(g.y, .3, .29), g.mx(g.dots(g.sub(g.ax, .637), g.y, .04, .0042), g.dots(g.sub(g.ax, .997), g.y, .04, .0042))))))
        base = red if role == "wing" else g.rgb(T["white"])
        if role == "wing":      # thin white line behind the front edge, and small stencils
            base = g.mix(g.mul(flat, g.mul(g.step(g.y, .3, .29), g.line(g.sub(sweep, -.30), .008))), base, T["white"])
            for s in (1, -1):
                dc, da = g.decal("nostep.png", g.x, g.y, (.80 * s, -1.33), (.24, .034), g.mul(g.step(g.nz, .5, .7), g.step(g.x, 0, .001 * s))); base = g.mix(da, base, dc)
        c, r, me, h = coat(g, base, seams=seams, rivets=riv, wear=.55 if role == "wing" else .25, edge=.014 if role == "wing" else 0, metal=.42 if role == "wing" else .02, rough=.25, seed=4.0)
        return g.finish(m, c, r, me, h)
    if role == "cowl":
        c, r, me, h = coat(g, g.mix(g.inside(g.y, -1.50, -1.455), red, T["white"]), seams=g.mx(g.at(g.y, -1.40), g.mul(g.step(g.y, -1.40, -1.401), g.line(g.mul(g.sub(g.math("FRACT", g.math("DIVIDE", ang, TAU / 8)), .5), .33), .0062))), rivets=g.dots(g.sub(g.y, -1.385), arc, .05, .005), wear=.35, edge=.009, metal=.42, rough=.25, seed=6.0)
        return g.finish(m, c, r, me, h)
    if role == "chrome":
        heat = g.step(g.add(g.y, g.mul(g.noise(3.0, 3.0), .10)), -1.86, -2.14); seams = g.mul(g.inside(g.y, -2.14, -1.92), g.line(g.mul(g.sub(g.math("FRACT", g.math("DIVIDE", ang, TAU / 10)), .5), .27), .0062))
        seams = g.mx(seams, g.dots(g.sub(g.y, -1.70), arc, .07, .006)); c, r, me, h = steel(g, (.47, .485, .52), "metal_plate_02", .8, heat=g.mul(heat, .9), seams=seams, amount=.60, rough=.47)
        return g.finish(m, c, r, me, h, ao=(.08, .35))
    if role == "gold":
        c, r, me, h = steel(g, T["gold"], "metal_plate_02", .9, amount=.18, rough=.28, wear=.15); return g.finish(m, c, r, me, h)
    if role == "dark":
        c, r, me, h = steel(g, (.085, .088, .10), "metal_plate_02", 1.0, amount=.6, rough=.45, metal=.6, wear=.18); return g.finish(m, c, r, me, h)
    c, r, me, h = coat(g, T["rubber"], "rubber_tiles", .8, .6, .6, 0.0, wear=0, edge=0, streaks=0); return g.finish(m, c, r, me, h)


def glows(M, root):
    b = MB(M); b.cyl((0, -2.2, .02), (0, -2.225, .02), .345, key="engine", seg=40); b.obj("Engine_Glow", root)
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=SRC)
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.name.split(".")[0] in ("FX_Flame",): mw = o.matrix_world.copy(); o.parent = root; o.matrix_world = mw
        else: bpy.data.objects.remove(o)


if __name__ == "__main__":
    reset(); ab_kit.scene = bpy.context.scene
    M = mats("Redline", TABLE | {"glass": ("#101c3c", .4, .06), "engine": ("#ffd2a8", 0, .3, 12.0, "#ff7a3d")}); M["glass"].name = "Redline_Canopy"; M["engine"].name = "Redline_EngineGlow"
    root = empty("Redline_Redline"); fus, eng, bows, parts = body(M, root)
    for o in parts: o.parent = root
    join([fus, eng, *bows, *parts], "Body")
    b = MB(M); rows = [.745, .70, .60] + ys(.5, -.9, 18) + [-1.0, -1.045]; b.loft([[point(CAN, y, TAU * k / 40) for k in range(40)] for y in rows], "glass", smooth=True); b.obj("Canopy", root)
    glows(M, root); empty("EngineGlow", (0, -2.27, .02), root); empty("Cockpit_Cam", (0, -.25, .55), root)
    for s, n in ((1, "R"), (-1, "L")): empty(f"Muzzle_{n}", (.2 * s, 1.45, -.17), root)
    bake_and_export("Rhys", "rhys", root, ROLES, paint)
