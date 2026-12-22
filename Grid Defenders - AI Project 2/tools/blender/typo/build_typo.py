"""Typo's ship "Strikethrough": a black glass Null fighter that Typo painted white by hand (it missed some spots).

  blender -b --factory-startup -t 6 --python build_typo.py -- [--shape] [--size 2048] [--no-render]

--shape = flat colours only, no bake (for shaping). Uses ab_kit.py (the kit made for the Hive Tyrant and Zuzu's bowl).
Out: glb/typo.glb. Blender axes: nose +Y, up +Z.  Parts the game knows by name: Body, Canopy_Glass, Engine_Glow_*, FX_Flame_*,
Muzzle_*, EngineGlow_*, and the pilot: Typo_Head with Typo_Eyes, Typo_Flower (a dandelion on the dashboard).
"""
import bpy, bmesh, sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import ab_kit
from ab_kit import *
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
BASE = os.path.dirname(HERE); AI = os.path.join(BASE, "ai_images"); TEX = os.path.join(BASE, "tex")
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def arg(f, d=None): return argv[argv.index(f) + 1] if f in argv else d
SHAPE, SIZE = "--shape" in argv, int(arg("--size", "2048"))

reset(); ab_kit.scene = bpy.context.scene; scene = bpy.context.scene
M = mats("Typo", {
    # hull atlas
    "hull": ("#d9dce4", 0.0, 0.55), "bare": ("#10121b", 0.25, 0.10), "mech": ("#3a3e4a", 0.7, 0.4), "plaster": ("#f0bd3a", 0.0, 0.7),
    # pilot atlas
    "shell": ("#e6e2d8", 0.0, 0.45), "visor": ("#07080d", 0.1, 0.06), "suit": ("#1c1d26", 0.1, 0.55), "crack": ("#1a1614", 0.0, 0.9),
    "petal": ("#ffc814", 0.0, 0.6), "heart": ("#ff8a14", 0.0, 0.7), "stem": ("#4f9a2a", 0.0, 0.6), "aid": ("#f0bd3a", 0.0, 0.7),
    # these stay as they are
    "glass": ("#8fb8e8", 0.0, 0.04, 0.0, None, 0.10), "eye": ("#c9ecff", 0.0, 0.3, 5.0, "#62c4ff"),
    "halo": ("#7cc8ff", 0.0, 0.5, 1.6, "#3f9dff", 0.22), "engine": ("#d8f0ff", 0.0, 0.3, 8.0, "#6fc2ff"),
    "flame": ("#a9dcff", 0.0, 0.5, 6.0, "#4aa8ff"), "screen": ("#1c4a78", 0.0, 0.3, 1.2, "#3f9dff"), "undo": ("#e4f6ff", 0.0, 0.2, 5.0, "#7fd0ff"),
})
HULL, PILOT = ("hull", "bare", "mech", "plaster"), ("shell", "visor", "suit", "crack", "petal", "heart", "stem", "aid")
root = empty("Typo_Strikethrough")


def hull(b, pts, key, mirror=True):
    """A solid from its corner points (their convex hull), on both sides of the ship."""
    for s in ((1, -1) if mirror else (1,)):
        vs = [b.bm.verts.new((p[0] * s, p[1], p[2])) for p in pts]
        r = bmesh.ops.convex_hull(b.bm, input=vs)
        for g in r["geom"]:
            if isinstance(g, bmesh.types.BMFace): g.material_index = b.mi(key); g.smooth = False
        junk = [v for v in vs if v.is_valid and not v.link_faces]
        if junk: bmesh.ops.delete(b.bm, geom=junk, context="VERTS")

def stations(b, rows, key, key_fn=None, cap=True):
    """rows: (y, [half profile (x, z) from top middle to bottom middle])"""
    rings = []
    for y, half in rows:
        r = [Vector((x, y, z)) for x, z in half]
        r += [Vector((-x, y, z)) for x, z in reversed(half[1:-1])]
        rings.append(r)
    return b.loft(rings, key, key_fn=key_fn, cap0=cap, cap1=cap, smooth=False)

def finish(ob, bevel=0.0, angle=28):
    """Soft worn edges on flat facets."""
    bpy.context.view_layer.objects.active = ob
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1.0), verts=bm.verts, edges=bm.edges, delimit={"MATERIAL"})
    bm.to_mesh(ob.data); bm.free()
    if bevel:
        m = ob.modifiers.new("B", "BEVEL"); m.width = bevel; m.segments = 2; m.limit_method = "ANGLE"; m.angle_limit = math.radians(angle)
        m.use_clamp_overlap = True
    for p in ob.data.polygons: p.use_smooth = True
    ob.data.set_sharp_from_angle(angle=math.radians(38))
    m = ob.modifiers.new("W", "WEIGHTED_NORMAL"); m.keep_sharp = True; m.weight = 90
    m = ob.modifiers.new("T", "TRIANGULATE"); m.keep_custom_normals = True
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear(); ob.data = me; me.name = ob.name
    return ob

# --------------------------------------------------------------------------------------------- the hull
b = MB(M)
stations(b, [
    (2.36, [(0, .015), (.02, .010), (.045, -.030), (.02, -.050), (0, -.052)]),
    (1.90, [(0, .085), (.055, .070), (.135, -.030), (.085, -.105), (0, -.115)]),
    (1.15, [(0, .200), (.150, .170), (.330, -.015), (.210, -.180), (0, -.200)]),
    (0.75, [(0, .300), (.235, .270), (.440, -.005), (.290, -.225), (0, -.245)]),
    (0.10, [(0, .400), (.300, .390), (.580, .010), (.390, -.270), (0, -.290)]),
    (-.60, [(0, .560), (.270, .520), (.680, .020), (.470, -.270), (0, -.290)]),
    (-1.15, [(0, .480), (.250, .440), (.660, .030), (.470, -.220), (0, -.240)]),
    (-1.62, [(0, .300), (.200, .270), (.520, .030), (.380, -.130), (0, -.150)]),
], "hull")
# the black glass blade it was born with still shows along the chin and under the nose
hull(b, [(0, 2.30, -.045), (.10, 1.85, -.110), (.20, 1.15, -.195), (.27, .72, -.245), (0, 1.7, -.17), (0, .62, -.31), (.22, .3, -.31), (0, -.2, -.33), (.2, -.2, -.31)], "bare")
# wings: a wide inner blade and a swept outer blade
R0, R1, K0, K1, T0, T1 = (.50, .70, .0), (.50, -1.42, .0), (1.18, -.18, -.045), (1.12, -1.18, -.045), (2.08, -1.22, -.13), (1.98, -1.50, -.13)
hull(b, [R0, R1, K0, K1, (.50, .05, .12), (.50, -1.0, .10), (1.18, -.50, .012), (1.14, -.95, .010), (.50, .05, -.10), (.50, -1.0, -.10), (1.18, -.50, -.10), (1.14, -.95, -.10)], "hull")
hull(b, [(1.16, -.17, -.045), (1.12, -1.22, -.045), T0, T1, (1.16, -.52, .014), (1.14, -.95, .012), (1.16, -.52, -.10), (1.14, -.95, -.10), (1.95, -1.30, -.118), (1.95, -1.30, -.142)], "hull")
# second plate on the inner wing, and black glass leading edges
hull(b, [(.62, .12, .102), (.62, -.92, .100), (1.02, -.36, .044), (1.02, -.86, .042), (.62, .02, .128), (.62, -.84, .124), (1.0, -.42, .066), (1.0, -.80, .064)], "hull")
hull(b, [(.44, 1.02, -.02), (.52, .70, .035), (.52, .70, -.055), (1.20, -.20, -.028), (1.20, -.20, -.066), (.60, .50, -.01), (1.20, -.30, -.045)], "bare")
# little forward blades by the nose
hull(b, [(.22, 1.30, -.03), (.30, .88, -.02), (.78, .86, -.055), (.70, .78, -.055), (.30, 1.05, .02), (.30, 1.05, -.06)], "hull")
# tail fins, leaning out
def fin(s0, s1, th, key, y0=0.0):
    pts = []
    for (x, y, z), t in ((s0[0], th * .3), (s0[1], th), (s0[2], th * .4), (s1[0], th * .15), (s1[1], th * .3)):
        for q in (1, -1): pts.append((x + t * q * .9, y + y0, z + t * q * .4))
    hull(b, pts, key)
fin([(.40, -.62, .30), (.42, -1.1, .32), (.44, -1.62, .20)], [(.86, -1.62, 1.18), (.87, -1.90, 1.20)], .040, "hull")
fin([(.44, -1.30, .28), (.45, -1.55, .24), (.46, -1.78, .14)], [(.84, -1.83, 1.05), (.85, -1.97, 1.06)], .030, "bare")
hull(b, [(.36, -.75, .36), (.50, -.75, .28), (.34, -1.60, .24), (.52, -1.60, .14), (.42, -1.0, .43), (.46, -1.45, .34)], "bare")
# engines: eight-sided cans with a stepped nozzle
for s in (1, -1):
    x, z = .30 * s, .07
    b.cyl((x, -1.05, z), (x, -1.78, z), .235, .225, key="hull", seg=8)
    b.cyl((x, -1.70, z), (x, -1.90, z), .205, .200, key="mech", seg=16)
    for k in range(8):
        a = TAU * (k + .5) / 8
        c = Vector((x + math.cos(a) * .200, -1.94, z + math.sin(a) * .200))
        b.box(c, (.135, .26, .030), "bare", rot=(0, -math.degrees(a) + 90, 0), bevel=.008)
    b.torus((x, -1.83, z), .218, .016, "mech", seg=24, sides=6, axis="Y")
    # air intake under the wing root
    hull(b, [(x * 1.35, .62, -.02), (x * 2.0, .50, -.02), (x * 1.30, .50, -.26), (x * 1.85, .42, -.24), (x * 1.3, -.7, -.05), (x * 2.1, -.7, -.05), (x * 1.3, -.7, -.25), (x * 1.8, -.7, -.22)], "hull", mirror=False)
    hull(b, [(x * 1.46, .60, -.055), (x * 1.86, .535, -.055), (x * 1.42, .535, -.215), (x * 1.76, .475, -.205), (x * 1.5, .40, -.07), (x * 1.8, .40, -.07), (x * 1.45, .40, -.2), (x * 1.7, .40, -.2)], "visor" if False else "bare", mirror=False)
    # the two Undo emitters under the wings
    gx = .98 * s
    hull(b, [(gx - .07, .10, -.15), (gx + .07, .10, -.15), (gx - .07, .10, -.05), (gx + .07, .10, -.05), (gx - .05, -.95, -.13), (gx + .05, -.95, -.13), (gx - .05, -.95, -.04), (gx + .05, -.95, -.04)], "hull", mirror=False)
    b.cyl((gx, .12, -.10), (gx, .34, -.10), .050, .042, key="mech", seg=12)
    b.torus((gx, .22, -.10), .052, .012, "bare", seg=20, sides=6, axis="Y")
    for k in range(3):
        a = TAU * k / 3 + .5
        b.box((gx + math.cos(a) * .058, .36, -.10 + math.sin(a) * .058), (.018, .16, .030), "bare", rot=(0, -math.degrees(a), 0), bevel=.004)
    # vents, a grab handle, a hatch: small things that make it a machine
    for k in range(4): b.box((.62 * s, .02 - .075 * k, .118 - .001 * k), (.12, .030, .030), "bare", rot=(0, 2 * s, 0), bevel=.004)
    b.tube([(.15 * s, 1.34, .145), (.15 * s, 1.32, .185), (.165 * s, 1.18, .205), (.165 * s, 1.16, .168)], .008, "mech", n=6, per=3)
    b.box((1.0 * s, -1.13, .0), (.26, .035, .022), "mech", rot=(0, 5 * s, -5 * s), bevel=.006)
b.cyl((0, -1.55, .10), (0, -1.86, .06), .075, .045, key="mech", seg=12)
b.cyl((.10, -.52, .54), (.115, -.60, .86), .008, .004, key="mech", seg=6)
b.sphere((.115, -.60, .87), .016, "mech", 10, 6)
# canopy rim
rim = [(.0, 1.12, .215), (.125, 1.00, .235), (.255, .74, .292), (.315, .22, .398), (.300, -.18, .455), (.225, -.47, .535), (0, -.56, .585)]
for s in (1, -1): b.tube([(x * s, y, z) for x, y, z in rim], .024, "bare", n=8, per=3)
body = finish(b.obj("Body", root), .009)
bvh = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())

def plaster_on(b, tree, at, direction, along, L=.17, WI=.052, key="plaster", lift=.010, off=Matrix()):
    """A sticking plaster laid over whatever is there: rays go from `at` along -direction."""
    d = Vector(direction).normalized(); x = Vector(along); x = (x - d * x.dot(d)).normalized(); y = d.cross(x)
    nu, nv, grid = 22, 6, []
    for i in range(nu + 1):
        u = (i / nu * 2 - 1) * L; ex = max(0.0, abs(u) - (L - WI)) / WI; h = WI * math.sqrt(max(.03, 1 - ex * ex)); row = []
        for j in range(nv + 1):
            t = j / nv * 2 - 1
            o = Vector(at) + x * u + y * t * h
            hit, n, _, _ = tree.ray_cast(o + d * .4, -d)
            hit = hit or o
            pad = .007 if abs(u) < L * .32 and abs(t) < .8 else 0
            row.append(b.bm.verts.new(off @ (hit + d * (lift * (1 - .75 * abs(t) ** 4) + pad))))
        grid.append(row)
    for i in range(nu):
        for j in range(nv):
            f = b.bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1])); f.material_index = b.mi(key); f.smooth = True

# the cockpit floor and dashboard: dark, so Typo stands out against it
b = MB(M)
prof = sorted((y, x) for x, y, z in rim)
grid = []
for i in range(25):
    y = -.55 + i / 24 * 1.66; w_ = max(.002, interp(prof, y)); row = []
    for j in range(9):
        x = w_ * (j / 4 - 1); hit, _, _, _ = bvh.ray_cast(Vector((x * .97, y, 1.2)), Vector((0, 0, -1)))
        row.append(b.bm.verts.new((x, y, (hit.z if hit else .3) + .006)))
    grid.append(row)
for i in range(24):
    for j in range(8):
        f = b.bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1])); f.material_index = b.mi("suit")
b.box((0, .60, .335), (.30, .10, .07), "suit", rot=(-14, 0, 0), bevel=.012)
for s in (1, -1): b.box((.085 * s, .548, .372), (.075, .012, .034), "screen", rot=(-30, 0, 0))
b.obj("Cockpit", root)
b = MB(M)
plaster_on(b, bvh, (1.32, -.92, .05), (.05, 0, 1), (1, .7, 0), .20, .060)
plaster_on(b, bvh, (-.10, 1.45, .15), (-.35, 0, 1), (.5, 1, 0), .15, .046)
b.obj("Plasters", root)

# --------------------------------------------------------------------------------------------- canopy
b = MB(M)
stations(b, [
    (1.09, [(0, .235), (.060, .230), (.110, .225), (0, .20)]),
    (.74, [(0, .530), (.095, .505), (.245, .285), (0, .26)]),
    (.30, [(0, .815), (.125, .780), (.306, .385), (0, .36)]),
    (-.14, [(0, .845), (.125, .805), (.296, .445), (0, .42)]),
    (-.53, [(0, .600), (.080, .590), (.180, .540), (0, .50)]),
], "glass")
bm = b.bm; bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(v.co.z < .56 for v in f.verts) and f.calc_center_median().x ** 2 < .02 and all(abs(v.co.x) < 1e-5 or v.co.z < .56 for v in f.verts) and min(v.co.z for v in f.verts) in [v.co.z for v in f.verts if abs(v.co.x) < 1e-5]], context="FACES")
canopy = b.obj("Canopy_Glass", root)
b = MB(M)
for y, pts in ((.74, [(.245, .285), (.095, .505), (0, .530)]), (-.14, [(.296, .445), (.125, .805), (0, .845)])):
    p = [Vector((x, y, z)) for x, z in pts] + [Vector((-x, y, z)) for x, z in pts[-2::-1]]
    for a, c in zip(p, p[1:]): b.tube([a, c], .017, "hull", n=6, per=1, smooth=False)
p = [(0, 1.09, .235), (0, .74, .530)]; b.tube(p, .014, "hull", n=6, per=1, smooth=False)
p = [(0, -.14, .845), (0, -.53, .600)]; b.tube(p, .014, "hull", n=6, per=1, smooth=False)
finish(b.obj("Canopy_Frame", root), 0)

# --------------------------------------------------------------------------------------------- Typo, in the seat
b = MB(M)
b.sphere((0, .10, .36), (.215, .16, .115), "suit", 24, 12)
for s in (1, -1):
    hull(b, [(.03 * s, .245, .43), (.03 * s, .235, .505), (.17 * s, .16, .565), (.185 * s, .05, .575), (.15 * s, .16, .43), (.17 * s, .03, .43), (.02 * s, .215, .43), (.15 * s, .15, .555)], "suit", mirror=False)
finish(b.obj("Typo_Suit", root), .004)
HR = Vector((.165, .160, .188))
b = MB(M)
seg, rg = 40, 26
vs = b.sphere((0, 0, 0), 1.0, "shell", seg, rg)
def egg(p):
    q = Vector(p).normalized(); k = 1.0 + .06 * q.z - .05 * max(0, -q.z) ** 2
    return Vector((q.x * HR.x * k, q.y * HR.y * k, q.z * HR.z))
def face_e(q):                    # below 1 inside the dark face panel (an ellipse seen from the front)
    return (q.x / .80) ** 2 + ((q.z + .16) / .50) ** 2 if q.y > 0 else 9
for v in vs:
    q = v.co.normalized(); v.co = egg(q) * (.96 if face_e(q) < 1 else 1.0)
def on_face(k, a):               # the dark face panel: a smooth oval laid over the front of the head
    x, z = .80 * k * math.cos(a), -.16 + .50 * k * math.sin(a)
    return egg((x, math.sqrt(max(0, 1 - x * x - z * z)), z))
N_ = 48; rings = [[b.bm.verts.new(on_face(k, TAU * j / N_) * 1.003) for j in range(N_)] for k in (.12, .35, .6, .8, .93, 1.0)]
for r0_, r1_ in zip(rings, rings[1:]):
    for j in range(N_):
        f = b.bm.faces.new((r0_[j], r1_[j], r1_[(j + 1) % N_], r0_[(j + 1) % N_])); f.material_index = b.mi("visor"); f.smooth = True
f = b.bm.faces.new(rings[0]); f.material_index = b.mi("visor"); f.smooth = True
lipp = [on_face(1.0, TAU * j / N_) * 1.004 for j in range(N_ + 1)]
b.tube(lipp, .0055, "suit", n=6, per=1)
for s in (1, -1):
    b.cyl((.150 * s, -.005, -.01), (.186 * s, -.005, -.01), .066, .058, key="shell", seg=20)
    b.cyl((.182 * s, -.005, -.01), (.194 * s, -.005, -.01), .040, .036, key="suit", seg=16)
def on(ax, az, k=1.004):         # a point on the head by angle right and up from the front
    a, e = math.radians(ax), math.radians(az)
    return egg((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))) * k
for line in ([(-6, 86), (4, 72), (0, 64), (12, 56), (10, 48), (24, 42), (22, 34), (38, 27), (40, 20)], [(12, 56), (22, 54), (27, 58)], [(24, 42), (33, 42)], [(-6, 86), (170, 78), (160, 64), (172, 55)]):
    b.tube([on(*p) for p in line], .0032, "crack", n=5, per=1)
tmp = bpy.data.meshes.new("t"); b.bm.normal_update(); b.bm.to_mesh(tmp); hb = bmesh.new(); hb.from_mesh(tmp); htree = BVHTree.FromBMesh(hb); hb.free()
d = on(20, 47).normalized(); plaster_on(b, htree, d * .10, d, (1, 0, .12), .062, .021, "aid", .004)
d = on(205, 40).normalized(); plaster_on(b, htree, d * .10, d, (1, 0, -.5), .066, .022, "aid", .004)
head = b.obj("Typo_Head", root, loc=(0, .10, .625), sharp=45)
b = MB(M)
def disc(c, r, key, lift):
    c = Vector(c); n = 24; ctr = None; rings = []
    for k in (0.0, .5, 1.0):
        ring = []
        for j in range(n):
            a = TAU * j / n; q = Vector((c.x + math.cos(a) * r * k, 0, c.z + math.sin(a) * r * k * 1.06))
            yy = HR.y * math.sqrt(max(.02, 1 - (q.x / HR.x) ** 2 - (q.z / HR.z) ** 2)); ring.append(b.bm.verts.new((q.x, yy * .972 + lift, q.z)))
            if k == 0: break
        rings.append(ring)
    for j in range(n):
        for f in ((rings[0][0], rings[1][j], rings[1][(j + 1) % n]), (rings[1][j], rings[2][j], rings[2][(j + 1) % n], rings[1][(j + 1) % n])):
            f = b.bm.faces.new(f); f.material_index = b.mi(key); f.smooth = True
            f.normal_update()
            if f.normal.y < 0: f.normal_flip()
for s in (1, -1): disc((.060 * s, 0, -.030), .0225, "eye", .0095)
eyes = b.obj("Typo_Eyes", head, loc=(0, 0, -.030), keep_normals=True)
for v in eyes.data.vertices: v.co.z += .030
b = MB(M)
for s in (1, -1): disc((.060 * s, 0, -.030), .040, "halo", .0065)
b.obj("Typo_EyeHalo", head, keep_normals=True)

# a real dandelion in a tiny pot on the dashboard
b = MB(M)
b.cyl((0, 0, -.075), (0, 0, -.012), .024, .031, key="suit", seg=14)
b.tube([(0, 0, -.02), (.008, 0, .05), (-.006, 0, .10), (.004, .002, .148)], .0062, "stem", n=8, per=4)
for a in (.4, 2.5, 4.4):
    dx, dy = math.cos(a), math.sin(a)
    b.grid(6, 2, lambda u, v: Vector((dx * u * .075 - dy * (v - .5) * .030 * math.sin(math.pi * min(1, u * .9 + .08)) * (1 + .5 * math.sin(u * 19)), dy * u * .075 + dx * (v - .5) * .030 * math.sin(math.pi * min(1, u * .9 + .08)) * (1 + .5 * math.sin(u * 19)), .0 + .055 * math.sin(u * 2.2))), "stem", uv=False)
top = Vector((.004, .002, .152))
b.sphere(top, (.020, .020, .013), "heart", 14, 8)
for ring, (n, r, up) in enumerate(((16, .058, .005), (14, .048, .016), (11, .034, .024))):
    for k in range(n):
        a = TAU * (k + ring * .5) / n; dv = Vector((math.cos(a), math.sin(a), 0)); sd = Vector((-dv.y, dv.x, 0)) * .0085
        p0, p1 = top + dv * .008 + Vector((0, 0, up * .3)), top + dv * r + Vector((0, 0, up))
        hull(b, [p0 + sd * .6, p0 - sd * .6, p1 + sd, p1 - sd, (p0 + p1) / 2 + Vector((0, 0, .005)), p1 - Vector((0, 0, .004))], "petal", mirror=False)
flower = b.obj("Typo_Flower", root, loc=(.0, .66, .355), rot=(38, 0, 0))

# --------------------------------------------------------------------------------------------- lights, flames, markers
for s, side in ((1, "R"), (-1, "L")):
    x, z = .30 * s, .07
    b = MB(M); b.cyl((x, -1.905, z), (x, -1.915, z), .170, key="engine", seg=24); b.obj(f"Engine_Glow_{side}", root)
    b = MB(M); b.tube([(x, -1.93, z), (x, -2.12, z), (x, -2.5, z), (x, -2.95, z)], [(0, .150), (.18, .160), (.6, .090), (1, .004)], "flame", n=14, per=4); b.obj(f"FX_Flame_{side}", root)
    empty(f"EngineGlow_{side}", (x, -1.95, z), root)
    gx = .98 * s
    b = MB(M); b.torus((0, 0, 0), .036, .010, "undo", seg=20, sides=8, axis="Y"); b.sphere((0, 0, 0), .017, "undo", 12, 8); b.obj(f"Undo_Light_{side}", root, loc=(gx, .40, -.10))
    empty(f"Muzzle_{side}", (gx, .52, -.10), root)
empty("Cockpit_Cam", (0, .3, .66), root)

# --------------------------------------------------------------------------------------------- idle: Typo looks around, blinks, the flower nods
anim = Anim(frames=192)
def bump(p, c, w): d = abs(p - c); return max(0.0, 1 - d / w)
def smooth(t): return t * t * (3 - 2 * t)
def head_pose(p):
    yaw = 26 * smooth(min(1, bump(p, .22, .11) * 1.8)) - 30 * smooth(min(1, bump(p, .62, .12) * 1.8))
    tilt = 11 * smooth(min(1, bump(p, .84, .10) * 1.8))
    return dict(rot=(-5 * smooth(min(1, bump(p, .84, .10) * 1.8)) + 1.5 * math.sin(TAU * p * 2), tilt, -yaw), loc=(0, 0, .004 * math.sin(TAU * p * 3)))
anim.add(head, head_pose)
anim.add(eyes, lambda p: dict(scale=(1, 1, 1 - .93 * max(bump(p, .115, .012), bump(p, .47, .012), bump(p, .505, .012), bump(p, .93, .012)))))
anim.add(flower, lambda p: dict(rot=(4 * math.sin(TAU * p * 3), 7 * math.sin(TAU * p * 2 + .6), 0)))
if not SHAPE: anim.bake()
bpy.context.view_layer.update()
meshes = [o for o in root.children_recursive if o.type == "MESH"]
print("STATS objects", len(meshes), "tris", count_tris(meshes), {o.name: count_tris([o]) for o in meshes})


# --------------------------------------------------------------------------------------------- paint
def paint(m, role):
    g = G(m); bs = principled(m); base = tuple(bs.inputs["Base Color"].default_value); r0 = bs.inputs["Roughness"].default_value; m0 = bs.inputs["Metallic"].default_value
    out = {"emit": None}
    def thr(v, lo, hi): return g.ramp(v, [(lo, 0.0), (hi, 1.0)])
    if role in ("hull", "bare", "shell"):
        k = 1.0 if role != "shell" else 4.0
        sw = g.image(os.path.join(AI, "typo_paint.png"), scale=.50 * k, blend=.12)
        lum = g.bw(sw.outputs["Color"])
        strokes = g.ramp(lum, [(.72, .70), (.93, .93), (1.0, 1.0)])          # bristle lines, pushed a little so they read in the game
        big = g.noise(1.05, 3.0, .55, 4.0)
        panels, seam = g.triplanar_brick(.44, .30, .006, .18)
        facet = g.voronoi(2.6, "F1", 1.0)
        glass = g.mix(g.bw(facet.outputs["Color"]), (.006, .007, .014), (.022, .026, .055))
        glass = g.mix(g.math("MULTIPLY", seam, .45), glass, (.08, .13, .24))
        cream = g.mix(g.noise(2.2, 4.0, .6, 2.0), hexcol("#e9e9ea"), hexcol("#d3d8e2"))
        white = g.mix(1.0, cream, strokes, "MULTIPLY")
        white = g.mix(g.math("MULTIPLY", seam, .15), white, (.18, .19, .24))
        cover = thr(lum, .34, .50)
        missed = g.math("SUBTRACT", 1.0, thr(g.math("MULTIPLY_ADD", lum, -.16, big), .425, .445))       # whole areas it never got to
        thin = g.ramp(g.math("MULTIPLY_ADD", lum, .55, g.math("MULTIPLY", big, .6)), [(.52, 0.0), (.60, 1.0)])
        if role == "hull": on_ = g.math("MULTIPLY", cover, g.math("MULTIPLY", missed, thin))
        elif role == "shell": on_ = g.val(1.0)
        else: on_ = g.math("MULTIPLY", thr(g.noise(3.2, 6.0, .7, 8.0), .66, .67), cover)                 # a few drips on the bare glass
        col = g.mix(on_, glass, white)
        out["rough"] = g.math("MULTIPLY_ADD", on_, .46, .10); out["metal"] = g.math("MULTIPLY_ADD", on_, -.30, .30)
        h = g.math("ADD", g.math("MULTIPLY", on_, g.math("MULTIPLY_ADD", lum, .5, .6)), g.math("MULTIPLY", seam, -.22))
        if role == "hull":
            # the dandelions Typo painted: one on each side and a big one on the left wing
            sep = g.N.new("ShaderNodeSeparateXYZ"); g.link(g.pos, sep.inputs[0]); X, Y, Z = sep.outputs
            gn = g.N.new("ShaderNodeNewGeometry"); sn = g.N.new("ShaderNodeSeparateXYZ"); g.link(gn.outputs["Normal"], sn.inputs[0])
            def decal(col, uu, vv, gate):
                cb = g.N.new("ShaderNodeCombineXYZ"); g.link(uu, cb.inputs[0]); g.link(vv, cb.inputs[1])
                t = g.N.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(AI, "typo_dandelion.png"), check_existing=True); t.extension = "CLIP"; g.link(cb.outputs[0], t.inputs[0])
                a = g.math("MULTIPLY", thr(t.outputs["Alpha"], .35, .6), gate)
                return g.mix(a, col, t.outputs["Color"]), a
            al = []
            for s in (1, -1):
                u = g.math("MULTIPLY_ADD", Y, s / .60, .5 + s * .62 / .60)
                v = g.math("MULTIPLY_ADD", Z, 1 / .41, -.125 / .41)
                gate = g.math("MULTIPLY", g.math("GREATER_THAN", g.math("MULTIPLY", sn.outputs[0], s), .45), g.math("LESS_THAN", g.math("MULTIPLY", X, s), .70))
                gate = g.math("MULTIPLY", gate, g.math("GREATER_THAN", g.math("MULTIPLY", X, s), .24))
                col, a = decal(col, u, v, gate); al.append(a)
            u = g.math("MULTIPLY_ADD", g.math("MULTIPLY_ADD", Y, .25, X), 1 / .74, .5 + (1.02 + .165) / .74); v = g.math("MULTIPLY_ADD", Y, 1 / .78, .5 + .66 / .78)
            col, a = decal(col, u, v, g.math("MULTIPLY", g.math("GREATER_THAN", sn.outputs[2], .5), g.math("LESS_THAN", X, -.5))); al.append(a)
            dec = g.math("MAXIMUM", g.math("MAXIMUM", al[0], al[1]), al[2])
            out["rough"] = g.math("MAXIMUM", out["rough"], g.math("MULTIPLY", dec, .5)); out["metal"] = g.math("MULTIPLY", out["metal"], g.math("SUBTRACT", 1.0, dec))
        out["normal"] = g.bump(h, .5 if role != "shell" else .25, .008)
    elif role == "mech":
        t = g.image(os.path.join(AI, "mech_tile.png"), scale=2.2); lum = g.bw(t.outputs["Color"])
        col = g.mix(1.0, t.outputs["Color"], (.8, .85, 1.0), "MULTIPLY"); out["rough"] = g.math("MULTIPLY_ADD", lum, -.2, .5); out["metal"] = g.val(.7); out["normal"] = g.bump(lum, .5, .006)
    elif role in ("plaster", "aid"):
        k = 1.0 if role == "plaster" else 2.7
        dots = g.ramp(g.voronoi(34.0 * k, "F1", .15).outputs["Distance"], [(.16, 1.0), (.24, 0.0)])
        col = g.mix(g.noise(6 * k, 3.0, .5, 1.0), hexcol("#ffc93a"), hexcol("#f2ab1c")); col = g.mix(g.math("MULTIPLY", dots, .55), col, hexcol("#a86a10"))
        out["rough"] = g.val(.7); out["metal"] = g.val(0.0); out["normal"] = g.bump(dots, -.4, .004)
    else:
        n = g.noise(24.0, 3.0, .55, 3.0)
        col = g.mix(1.0, g.rgb(base), g.ramp(n, [(.3, .82), (.75, 1.12)]) if role not in ("visor", "crack") else g.val(1.0), "MULTIPLY")
        out["rough"] = g.val(r0); out["metal"] = g.val(m0); out["normal"] = g.bump(n, .2 if role != "visor" else 0.0, .003)
        if role in ("petal", "heart", "stem"): out["emit"] = g.mix(1.0, col, (.16,) * 3, "MULTIPLY")
    out["color"] = g.mix(1.0, col, g.ao(.22 if role in HULL else .05, .42), "MULTIPLY") if role != "visor" else col
    return out

if not SHAPE:
    rest_pose(anim)
    for roles, tag, size in ((HULL, "typo", SIZE), (PILOT, "typo_pilot", 1024)):
        obs = [o for o in meshes if any(s.material and s.material.get("role") in roles for s in o.material_slots)]
        unwrap(obs, roles, .003)
        imgs, _ = bake_maps(obs, roles, tag, size, paint, TEX)
        pm = textured_material("typo_Paint" if tag == "typo" else "typo_Pilot", imgs, emit_strength=1.0)
        swap_materials(obs, {r: pm for r in roles})
    # parts of one object that now share a paint become one surface
    for o in meshes:
        me = o.data; first = {}; remap = {}
        for i, m in enumerate(me.materials): remap[i] = first.setdefault(m.name, i)
        idx = [remap[p.material_index] for p in me.polygons]; keep = sorted(set(idx)); mm = [me.materials[i] for i in keep]
        me.materials.clear()
        for m in mm: me.materials.append(m)
        for p, i in zip(me.polygons, idx): p.material_index = keep.index(i)
    export_glb(os.path.join(BASE, "glb", "typo.glb"), root)

# --------------------------------------------------------------------------------------------- pictures
if "--no-render" not in argv:
    sc = scene; sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"; sc.frame_set(0)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; bg = w.node_tree.nodes["Background"]; bg.inputs[0].default_value = (.30, .40, .62, 1); bg.inputs[1].default_value = .7
    for rot, e in (((48, 0, 35), 3.0), ((65, 0, 205), 1.6)):
        l = bpy.data.lights.new("s", "SUN"); l.energy = e; o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in rot]; sc.collection.objects.link(o)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 50
    for o in meshes:
        if o.name.startswith("FX_"): o.hide_render = True
    import numpy as np
    A = []; RX, RY = 900, 620; sc.render.resolution_x, sc.render.resolution_y = RX, RY
    for i, (pos, look, lens) in enumerate((((-4.3, 4.6, 1.9), (0, .1, .15), 50), ((0, -7.2, 2.6), (0, 0, .2), 50), ((3.6, -4.8, 2.9), (0, 0, .1), 50), ((-6.6, .2, .9), (0, .1, .2), 50), ((-.01, -.4, 7.2), (0, 0, 0), 50), ((-.75, 2.1, 1.15), (0, .25, .58), 50))):
        cam.location = pos; cam.data.lens = lens; cam.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        p = os.path.join(BASE, "renders", f"_{i}.png"); sc.render.filepath = p; bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(p); A.append(np.array(im.pixels[:], dtype=np.float32).reshape(RY, RX, 4)); os.remove(p)
    sheet = np.concatenate([np.concatenate(A[3:], 1), np.concatenate(A[:3], 1)], 0)
    im = bpy.data.images.new("s", RX * 3, RY * 2); im.pixels.foreach_set(sheet.ravel()); im.filepath_raw = os.path.join(BASE, "renders", "shape.png" if SHAPE else "typo.png"); im.file_format = "PNG"; im.save()
print("DONE")
