"""Street and country props for Mission 1. Run: blender -b --factory-startup --python props.py -- <out folder> [names]
Trees (leaf cards with rounded normals), cars, lamps, traffic lights, a bus stop, hedges, the river bridge."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import *
from mathutils import Matrix, noise

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = argv[0], argv[1:]


def fin(k, name, smooth=False):
    k.export(os.path.join(OUT, name + ".glb"), chunks=False, smooth=smooth)


# ---------------------------------------------------------------- trees
def tree(name, seed, h, crown, squash=1.0, cards=150, trunk=.24, conifer=False):
    """Trunk and limbs as tapered tubes; the crown is leaf-cluster cards on several overlapping balls. Card normals point
    away from the crown's middle, so the whole tree is lit like one soft round shape."""
    r = random.Random(seed)
    clear()
    k = Kit(seed)
    pts = [Vector((0, 0, 0))]
    for i in range(1, 5):
        pts.append(Vector((r.uniform(-.12, .12) * i, h * .62 * i / 4, r.uniform(-.12, .12) * i)))
    for i in range(4):
        k.tube(pts[i], pts[i + 1], trunk * (1 - i * .18), "bark", 9, trunk * (1 - (i + 1) * .18))
    k.tube((0, -.3, 0), (0, .35, 0), trunk * 1.7, "bark", 9, trunk)
    balls = []
    cy = h * .66
    if conifer:
        for i in range(7):
            t = i / 6
            balls.append((Vector((0, h * (.2 + .76 * t), 0)), crown * (1.05 - t * .88), .34))
    else:
        for i in range(8):
            a = i * 2.4 + r.uniform(-.4, .4)
            q = crown * r.uniform(.35, .62)
            c = Vector((math.cos(a) * q, cy + r.uniform(-.35, .5) * crown * squash, math.sin(a) * q))
            balls.append((c, crown * r.uniform(.46, .62), .85))
            k.tube(pts[2 + i % 3], c, trunk * .42, "bark", 6, .04)
        balls.append((Vector((0, cy + crown * .42 * squash, 0)), crown * .62, .9))
    k.export(os.path.join(OUT, name + ".glb"), chunks=False)      # makes the trunk mesh object "Whole"
    ob = bpy.data.objects["Whole"]
    verts, faces, uvs, nors, cols = [], [], [], [], []
    mid = Vector((0, cy, 0))
    per = max(1, cards // len(balls))
    for c, rad, fl in balls:
        for j in range(per):
            u = 1 - 2 * (j + .5) / per
            a = j * 2.39996 + r.random()
            s = math.sqrt(1 - u * u)
            n = Vector((s * math.cos(a), u * fl, s * math.sin(a)))
            p = c + Vector((n.x, n.y, n.z)) * rad * r.uniform(.62, 1.0)
            out = (n + Vector((r.uniform(-.55, .55), r.uniform(-.3, .55), r.uniform(-.55, .55)))).normalized()
            if conifer:
                out = Vector((n.x, .75, n.z)).normalized()
            t1 = out.cross(Vector((0, 1, 0)) if abs(out.y) < .9 else Vector((1, 0, 0))).normalized()
            t2 = out.cross(t1)
            q = r.uniform(0, 6.28)
            t1, t2 = t1 * math.cos(q) + t2 * math.sin(q), t2 * math.cos(q) - t1 * math.sin(q)
            sz = rad * (r.uniform(.5, .72) if not conifer else r.uniform(.42, .6))
            nn = ((p - mid).normalized() * .8 + Vector((0, .45, 0)) + out * .25).normalized()
            ao = min(1, .42 + .62 * ((p - mid).length / (crown * 1.05)) + .18 * (p.y - cy) / crown)
            i0 = len(verts)
            for a1, b1, uu, vv in ((-1, -1, 0, 0), (1, -1, 1, 0), (1, 1, 1, 1), (-1, 1, 0, 1)):
                v = p + t1 * a1 * sz + t2 * b1 * sz
                verts.append((v.x, -v.z, v.y)); uvs.append((uu, vv)); nors.append((nn.x, -nn.z, nn.y))
                g = r.uniform(.85, 1.1) * ao
                cols.append((g * r.uniform(.9, 1.1), g, g * .9, max(0, min(1, (p.y + rad) / h))))
            faces.append((i0, i0 + 1, i0 + 2, i0 + 3))
    me = bpy.data.meshes.new("Leaves")
    me.from_pydata(verts, [], faces)
    me.materials.append(mat("leaves"))
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(uvs, np.float32).ravel())
    ca = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER"); ca.data.foreach_set("color", np.clip(np.array(cols, np.float32), 0, 1).ravel())
    me.shade_smooth()
    me.normals_split_custom_set([Vector(n) for n in nors])
    ob2 = bpy.data.objects.new("Leaves", me)
    bpy.context.scene.collection.objects.link(ob2)
    # join, keeping both materials in one mesh so a MultiMesh can draw it
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); ob2.select_set(True)
    bpy.context.view_layer.objects.active = ob
    if "UV2" in ob.data.uv_layers:
        ob.data.uv_layers.remove(ob.data.uv_layers["UV2"])
    bpy.ops.object.join()
    save_glb(os.path.join(OUT, name + ".glb"))
    print("STATS", name, "faces", len(ob.data.polygons))


# ---------------------------------------------------------------- cars: a body lofted through cross sections
def loft(k, stations, m, seg=20, power=3.2, col=(1, 1, 1, 1), cap=True):
    """stations: (z, half width, y low, y high). Rounded-box sections, smooth-shaded later."""
    rings = []
    for z, w, y0, y1 in stations:
        ring = []
        for i in range(seg):
            t = 2 * math.pi * i / seg
            c, s = math.cos(t), math.sin(t)
            f = lambda v: math.copysign(abs(v) ** (2 / power), v)
            ring.append((f(c) * w, (y0 + y1) / 2 + f(s) * (y1 - y0) / 2, z))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            k.quad(a[j], a[i], b[i], b[j], m, col=col)
    if cap:
        for ring, up in ((rings[0], 1), (rings[-1], 0)):
            c = tuple(sum(p[i] for p in ring) / seg for i in range(3))
            for i in range(seg):
                j = (i + 1) % seg
                a, b = (ring[i], ring[j]) if up else (ring[j], ring[i])
                k.quad(c, a, b, c, m, col=col)


def car(name, L, W, H, kind):
    k = Kit(5)
    w, z = W / 2, L / 2
    y0 = .28
    belt = H * .56
    if kind == "sedan":
        body = [(-z, w * .72, y0 + .15, belt * .86), (-z + .12, w * .88, y0 + .04, belt * .92), (-z + .6, w * .97, y0, belt * .97), (-z * .42, w, y0, belt * 1.03),
                (0, w, y0, belt * 1.06), (z * .5, w, y0, belt * 1.06), (z - .5, w * .97, y0, belt * 1.05), (z - .1, w * .88, y0 + .05, belt * 1.0), (z, w * .74, y0 + .18, belt * .92)]
        cab = [(-z * .36, w * .70, belt * .9, belt * 1.02), (-z * .06, w * .80, belt * .9, H * .985), (z * .16, w * .82, belt * .9, H), (z * .42, w * .79, belt * .9, H * .96), (z * .76, w * .70, belt * .9, belt * 1.06)]
    elif kind == "suv":
        body = [(-z, w * .8, y0 + .2, belt * .95), (-z + .12, w * .93, y0 + .08, belt), (-z + .7, w, y0 + .05, belt * 1.05), (-z * .4, w, y0 + .05, belt * 1.1), (z * .5, w, y0 + .05, belt * 1.1), (z - .12, w * .95, y0 + .08, belt * 1.08), (z, w * .84, y0 + .2, belt * 1.0)]
        cab = [(-z * .40, w * .74, belt, belt * 1.08), (-z * .16, w * .83, belt, H * .985), (z * .3, w * .85, belt, H), (z * .84, w * .82, belt, H * .96), (z * .94, w * .76, belt, belt * 1.1)]
    elif kind == "van":
        body = [(-z, w * .84, y0 + .2, H * .42), (-z + .15, w * .95, y0 + .08, H * .5), (-z + .75, w, y0 + .05, H * .6), (-z + 1.5, w, y0 + .05, H * .97), (0, w, y0 + .05, H), (z - .15, w * .98, y0 + .05, H * .99), (z, w * .92, y0 + .15, H * .95)]
        cab = [(-z + .55, w * .86, H * .5, H * .56), (-z + 1.42, w * 1.012, H * .52, H * .9), (-z + 2.0, w * 1.012, H * .52, H * .88)]
    else:   # bus
        body = [(-z, w * .92, y0 + .1, H * .93), (-z + .15, w * .99, y0, H * .99), (-z + .6, w, y0, H), (z - .5, w, y0, H), (z, w * .95, y0 + .1, H * .96)]
        cab = [(-z - .02, w * .84, H * .38, H * .86), (-z + .3, w * 1.012, H * .40, H * .84), (z - .8, w * 1.012, H * .42, H * .82)]
    loft(k, body, "carpaint")
    loft(k, cab, "carglass", 20, 4.0)
    if kind in ("sedan", "suv"):         # painted roof and pillars over the glass
        zz = [(c[0], c[1] * .9, c[3] - .05, c[3] + .012) for c in cab[1:4]]
        loft(k, zz, "carpaint", 12, 4)
    wr = .34 if kind != "bus" else .5
    for sx in (-1, 1):
        for zc in ((-z * .62, z * .60) if kind != "bus" else (-z * .66, z * .5)):
            x0, x1 = sx * (w - .22), sx * (w + .015)
            for a, b, rr, m in ((x0, x1, wr, "dark"), (x1, x1 + sx * .012, wr * .62, "metal")):
                n = 16
                for i in range(n):
                    p, q = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
                    P = lambda x, t, s=1: (x, wr + math.sin(t) * rr * s, zc + math.cos(t) * rr * s)
                    A, B, C, D = P(a, p), P(a, q), P(b, q), P(b, p)
                    k.quad(*((A, B, C, D) if sx < 0 else (B, A, D, C)), m)
                    c = (b, wr, zc)
                    k.quad(*((c, P(b, p), P(b, q), c) if sx > 0 else (c, P(b, q), P(b, p), c)), m)
    yl = belt * .72 if kind != "bus" else .8
    for sx in (-1, 1):
        k.box(sx * w * .62 - .2, yl, -z - .02, sx * w * .62 + .2, yl + .16, -z + .18, "headlight", col=(1, .95, .8, 1))
        k.box(sx * w * .64 - .2, yl + .08, z - .16, sx * w * .64 + .2, yl + .24, z + .02, "taillight", col=(1, .06, .03, 1))
    if kind == "sedan" and name.endswith("Taxi"):
        k.box(-.4, H, -.1, .4, H + .2, .15, "neon", col=(1, .75, .2, 1))
    k.box(-w * .5, .34, -z - .015, w * .5, .5, -z + .05, "dark")
    fin(k, name, True)


# ---------------------------------------------------------------- street furniture
def lamp():
    k = Kit()
    k.cyl(0, 0, 0, .5, .26, .2, "dark", 10)
    k.tube((0, .5, 0), (0, 8.2, 0), .1, "dark", 8, .07)
    p = [(0, 8.2, 0), (.35, 8.9, 0), (1.1, 9.3, 0), (2.4, 9.4, 0)]
    for a, b in zip(p, p[1:]):
        k.tube(a, b, .065, "dark", 8)
    k.box(1.7, 9.33, -.17, 3.0, 9.47, .17, "dark")
    k.box(1.8, 9.29, -.12, 2.9, 9.33, .12, "neon", col=(1, .78, .45, 1))
    k.box(-.04, 5.2, -.9, .04, 6.6, -.12, "fabric", col=(.08, .25, .6, 1))
    k.box(-.05, 5.7, -.75, .05, 6.1, -.3, "neon", col=(.3, .85, 1, 1))
    fin(k, "Lamp")


def traffic():
    k = Kit()
    k.tube((0, 0, 0), (0, 6.6, 0), .13, "dark", 8, .1)
    k.tube((0, 6.3, 0), (8, 6.7, 0), .1, "dark", 8, .06)
    for x in (4.4, 7.6):
        k.box(x - .22, 5.4, -.2, x + .22, 6.7, .2, "dark")
        for q, c in ((6.4, (1, .1, .05, 1)), (6.05, (.12, .1, .02, 1)), (5.7, (.02, .12, .05, 1))):
            k.cyl(x, 0, 0, 0, 0, 0, "dark", 3) if False else None
            k.quad((x - .13, q - .13, .21), (x + .13, q - .13, .21), (x + .13, q + .13, .21), (x - .13, q + .13, .21), "neon", col=c)
    k.box(-.3, 2.2, -.12, .3, 2.7, .12, "dark")
    fin(k, "Traffic_Light")


def busstop():
    k = Kit()
    for x in (-2.2, 2.2):
        for z in (-.7, .7):
            k.tube((x, 0, z), (x, 2.6, z), .05, "metal", 6)
    k.box(-2.5, 2.6, -1, 2.5, 2.72, 1, "dark")
    k.box(-2.2, 2.55, -.1, 2.2, 2.6, .1, "neon", col=(.9, .95, 1, 1))
    k.quad((-2.2, .2, -.7), (2.2, .2, -.7), (2.2, 2.4, -.7), (-2.2, 2.4, -.7), "railglass")
    k.box(-1.5, .45, -.5, 1.5, .55, 0, "planks")
    e = .003
    for s, x in ((1, 2.24), (-1, 2.16)):
        a = ((x, .3, .6 * s), (x, .3, -.6 * s), (x, 2.3, -.6 * s), (x, 2.3, .6 * s))
        k.quad(*a, "billboard", ((1 / 3 + e, .5 + e), (2 / 3 - e, .5 + e), (2 / 3 - e, 1 - e), (1 / 3 + e, 1 - e)))
    fin(k, "Bus_Stop")


def fence():
    k = Kit()
    for i in range(13):
        x = -6 + i
        k.box(x - .05, 0, -.05, x + .05, 1.15, .05, "frame")
        for j in range(5):
            q = x + .1 + j * .18
            if i < 12:
                k.box(q, .08, -.02, q + .12, 1.0, .02, "frame")
    for y in (.25, .8):
        k.box(-6, y, -.045, 6, y + .08, .0, "frame")
    fin(k, "Fence")


def hedge():
    k = Kit(3)
    n = 14
    for i in range(n):
        for j in range(3):
            pass
    st = [(-3 + 6 * i / n, .5 + .08 * math.sin(i * 1.7), 0, 1.15 + .1 * math.sin(i * 2.3)) for i in range(n + 1)]
    loft(k, st, "leafbox", 14, 4, (.8, 1, .7, 1))
    fin(k, "Hedge", True)


def bridge():
    """The big red suspension bridge that carries the highway over the river. The squad flies between its towers. Built along z."""
    k = Kit(9)
    red = (.62, .13, .07, 1)
    L, W, TX = 90, 15.5, 18.5
    N = 30
    for i in range(N):
        z0, z1 = -L + 2 * L * i / N, -L + 2 * L * (i + 1) / N
        k.box(-W, -1.6, z0, W, -.25, z1, "metal", col=red)
        for s in (-1, 1):
            k.box(s * W - .25, -.3, z0, s * W + .25, .9, z1, "metal", col=red)
            x = s * (W + .6)
            k.tube((x, -4.2, z0), (x, -4.2, z1), .28, "metal", 6, col=red)
            k.tube((x, -4.2, z0 if i % 2 else z1), (x, -1, z1 if i % 2 else z0), .2, "metal", 6, col=red)
            k.box(s * W * .92 - .1, .9, z0 + 2.9, s * W * .92 + .1, 1.0, z0 + 3.1, "neon", col=(1, .8, .5, 1))
    towers = (-46, 46)
    H = 46
    for z in towers:
        for s in (-1, 1):
            for j in range(6):
                y0, y1 = -14 + j * (H + 14) / 6, -14 + (j + 1) * (H + 14) / 6
                a, b = 2.0 - j * .16, 2.5 - j * .2
                k.box(s * TX - a, y0, z - b, s * TX + a, y1, z + b, "metal", col=red)
                k.box(s * TX - a - .2, y1 - .5, z - b - .2, s * TX + a + .2, y1, z + b + .2, "metal", col=red)
            k.cyl(s * TX, H, z, H + 1.2, .5, .5, "neon", 10, col=(1, .12, .08, 1))
        for y in (25, 34, 43):
            k.box(-TX, y, z - 1.1, TX, y + 2.6, z + 1.1, "metal", col=red)
            k.box(-TX, y - .25, z - .5, TX, y, z + .5, "neon", col=(1, .55, .3, 1))
        k.box(-TX - 5, -16, z - 6, TX + 5, -9, z + 6, "concrete")
    for s in (-1, 1):
        cab = lambda z: 12 + (H - 13) * (z / 46) ** 2 if abs(z) <= 46 else H - 1 - (abs(z) - 46) * (H - 1) / 48
        pz = [-94 + 188 * i / 64 for i in range(65)]
        for a, b in zip(pz, pz[1:]):
            k.tube((s * TX, cab(a), a), (s * TX, cab(b), b), .42, "metal", 8, col=red)
        for i in range(1, 40):
            z = -92 + 184 * i / 40
            if abs(abs(z) - 46) > 3 and cab(z) > 1:
                k.tube((s * TX, cab(z), z), (s * (W + .4), 0, z), .07, "metal", 5, col=red)
            if i % 2 == 0 and cab(z) > 2:
                k.cyl(s * TX, cab(z) + .4, z, cab(z) + .8, .25, .25, "neon", 6, col=(1, .85, .6, 1))
    fin(k, "River_Bridge")


ALL = {"Tree_Street": lambda: tree("Tree_Street", 3, 8.5, 2.7, 1.1, 190, .2), "Tree_Big": lambda: tree("Tree_Big", 8, 13, 4.9, .85, 260, .42),
       "Tree_Round": lambda: tree("Tree_Round", 21, 9.5, 3.8, .9, 200, .3), "Tree_Pine": lambda: tree("Tree_Pine", 5, 15, 3.3, 1, 210, .3, True),
       "Car_Sedan": lambda: car("Car_Sedan", 4.7, 1.88, 1.45, "sedan"), "Car_Taxi": lambda: car("Car_Taxi", 4.7, 1.88, 1.5, "sedan"),
       "Car_SUV": lambda: car("Car_SUV", 4.75, 1.98, 1.78, "suv"), "Car_Van": lambda: car("Car_Van", 5.6, 2.05, 2.4, "van"), "Car_Bus": lambda: car("Car_Bus", 11.5, 2.55, 3.2, "bus"),
       "Lamp": lamp, "Traffic_Light": traffic, "Bus_Stop": busstop, "Fence": fence, "Hedge": hedge, "River_Bridge": bridge}
for n in (ONLY or ALL):
    ALL[n]()
print("DONE")
