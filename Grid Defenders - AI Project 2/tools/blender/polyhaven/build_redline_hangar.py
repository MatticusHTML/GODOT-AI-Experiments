"""Redline's ship at its true size, about 44 ft (2.5 x the game ship), for scenes where somebody stands next to it. Never used in missions.
Same outside as build_redline.py, plus a see-through canopy that can open, a cockpit he fits in at 6'1", landing gear, a turbine and a ladder.

  --fit <pilot.glb>   only checks that the seated pilot fits (no bake, no picture)
Nodes: Body, Canopy (turns around X to open), Ladder, Pilot_Seat (where his hips go), Ground (y of the floor)."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_redline import *
import build_redline as R
from mathutils import Quaternion as Q
SCALE, HIP, LEAN, GROUND = 2.5, Vector((0, -.32, .115)), 34.0, -.63
HINGE = Vector((0, -1.0, .262)); ROLES2 = ROLES + ("tub", "leather")


def hull_in(p, grow=0.0):
    if not -1.45 <= p.y <= 3.1: return False
    w, h, c = track(SECS, p.y); a = math.atan2((p.z - c) / max(h, .001), p.x / max(w, .001)); q = point(SECS, p.y, a, .5, grow); return math.hypot(p.x, p.z - c) < math.hypot(q.x, q.z - c)


def rim(y):             # where the glass meets the hull on the right side
    lo, hi = math.radians(-85), math.radians(80)
    for _ in range(30):
        m = (lo + hi) / 2; lo, hi = (m, hi) if hull_in(point(CAN, y, m)) else (lo, m)
    return hi


def section(y, inset=.011, wall=.028):          # the cockpit opening: straight walls that follow the hull further down
    wc = max(.006, point(CAN, y, rim(y)).x - inset); w, h, c = track(SECS, y); a, b = w / 2 * .95 - wall, h / 2 * .95 - wall; pts = []
    for i in range(13):
        t = math.pi / 2 * i / 12; z = c - b * math.cos(t); x = a * math.sin(t); pts.append((min(x, wc), z))
    return pts + [(wc, .16), (wc, .9)]


def room_tables():       # the free space inside, looked up per slice: half width at every height
    Y = np.linspace(-.99, .69, 85); Z = np.linspace(-.30, .60, 181); H = np.full((len(Y), len(Z)), -1.0)
    for i, y in enumerate(Y):
        r = point(CAN, y, rim(y)); s = section(y); H[i] = np.where((Z >= s[0][1]) & (Z <= r.z), np.interp(Z, [q[1] for q in s], [q[0] for q in s]), -1.0)
        g = [point(CAN, y, rim(y) + (math.pi / 2 - rim(y)) * k / 40) for k in range(41)]; up = (Z > r.z) & (Z <= g[-1].z); H[i][up] = np.interp(Z[up], [q.z for q in g], [q.x for q in g])
    return Y, Z, H


def seat_pilot(path, lean=LEAN):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path); new = [o for o in bpy.data.objects if o not in before]
    for o in [o for o in new if o.type == "MESH" and "Icosphere" in o.name]: new.remove(o); bpy.data.objects.remove(o)
    rig = next(o for o in new if o.type == "ARMATURE"); rig.animation_data_clear(); [b.matrix_basis.identity() for b in rig.pose.bones]
    for o in new:
        if o.type == "MESH" and o.data.shape_keys: [setattr(k, "value", 0) for k in o.data.shape_keys.key_blocks[1:]]
    X = lambda d: Q((1, 0, 0), math.radians(d)); Y = lambda d: Q((0, 1, 0), math.radians(d)); J = [("pelvis", X(-lean)), ("neck_01", X(lean * .55))]
    for s, q in (("l", 1), ("r", -1)): J += [("thigh_" + s, X(lean - 68)), ("calf_" + s, X(38)), ("upperarm_" + s, X(-28) @ Y(82 * q)), ("lowerarm_" + s, X(-52))]
    for b, q in J: pb = rig.pose.bones[b]; t = pb.bone.matrix_local.to_quaternion(); pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = t.inverted() @ q @ t
    bpy.context.view_layer.update(); hip = rig.matrix_world @ rig.pose.bones["thigh_l"].head; hip.x = 0
    return rig, hip, new


def fit(path):
    rig, hip, new = seat_pilot(path); dg = bpy.context.evaluated_depsgraph_get(); V = []
    for o in new:
        if o.type == "MESH": e = o.evaluated_get(dg); m = e.to_mesh(); V += [e.matrix_world @ v.co - hip for v in m.vertices]
    turn = Matrix.Rotation(math.pi, 4, "Z")      # the pilot model looks along -Y, the ship along +Y
    lo, hi = [min(v[i] for v in V) for i in range(3)], [max(v[i] for v in V) for i in range(3)]; print("STATS seated metres", [round(x, 3) for x in lo], [round(x, 3) for x in hi])
    V = np.array([(turn @ v)[:] for v in V[::3]]) / SCALE; Y, Z, H = room_tables()
    for y in (-.36, -.34, -.32, -.30, -.28):
        for z in (.095, .115, .135):
            i = np.clip(np.round((V[:, 1] + y - Y[0]) / (Y[1] - Y[0])).astype(int), 0, len(Y) - 1); k = np.clip(np.round((V[:, 2] + z - Z[0]) / (Z[1] - Z[0])).astype(int), 0, len(Z) - 1)
            d = H[i, k] - np.abs(V[:, 0]); bad = d < 0; hi_ = bad & (V[:, 2] > .15); low = bad & (V[:, 2] < -.10); mid = bad & ~hi_ & ~low
            print("STATS fit hip", y, z, "out %", round(100 * bad.mean(), 2), "head", int(hi_.sum()), "middle", int(mid.sum()), "feet", int(low.sum()), "of", len(V), "tops", [round(float(c) * SCALE, 2) for c in V[hi_][:, 1:].max(0)] if hi_.any() else "-")


def seated_copy(path, out):       # a still copy of the pilot in the seat, in metres, for pictures only (it goes to the work folder)
    rig, hip, new = seat_pilot(path); dg = bpy.context.evaluated_depsgraph_get(); r = empty("Seated"); at = Matrix.Translation(HIP * SCALE) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Translation(-hip)
    for o in [o for o in new if o.type == "MESH"]:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg); me.transform(at @ o.matrix_world); q = bpy.data.objects.new("S_" + o.name, me); bpy.context.scene.collection.objects.link(q); q.parent = r
    export_glb(out, r, animations=False)


def furnish(b):         # seat, consoles, pedals, dashboard and stick, placed around HIP
    back = math.radians(LEAN); up = Vector((0, -math.sin(back), math.cos(back))); fwd = Vector((0, math.cos(back), math.sin(back))); deg = math.degrees(back)
    pan = HIP + Vector((0, .055, -.062)); b.box(pan, (.215, .215, .034), "leather", rot=(12, 0, 0), bevel=.011)
    spine = HIP - fwd * .068 + up * .125
    b.box(spine, (.205, .034, .27), "leather", rot=(deg, 0, 0), bevel=.012)
    for s in (1, -1):
        b.box(spine + Vector((s * .098, 0, 0)) + fwd * .012, (.026, .05, .25), "leather", rot=(deg, 0, 0), bevel=.010); b.box(pan + Vector((s * .102, 0, .012)), (.022, .20, .036), "leather", rot=(12, 0, 0), bevel=.009)
        b.box(HIP + Vector((s * .128, .10, -.035)), (.026, .30, .030), "dark", bevel=.004)      # side consoles
        for k in range(4): b.cyl(HIP + Vector((s * .128, .02 + .05 * k, -.021)), HIP + Vector((s * .128, .02 + .05 * k, -.012)), .006, key="gold" if k == 1 else "chrome", seg=10)
        b.box(HIP + Vector((s * .045, .30, -.225)), (.045, .012, .055), "chrome", rot=(-25, 0, 0), bevel=.003)      # pedals
        b.tube([spine + Vector((s * .05, 0, 0)) + fwd * .022 + up * .12, spine + Vector((s * .046, 0, 0)) + fwd * .026, spine + Vector((s * .05, 0, 0)) + fwd * .03 - up * .12], .0065, "white", n=6, per=3, squash=(1.6, .5))
    b.box(HIP - fwd * .060 + up * .325, (.105, .036, .075), "leather", rot=(deg - 12, 0, 0), bevel=.012)
    dash = HIP + Vector((0, .445, .035)); b.box(dash, (.225, .11, .105), "tub", rot=(-18, 0, 0), bevel=.014); b.box(dash + Vector((0, .01, .062)), (.24, .13, .016), "leather", rot=(-6, 0, 0), bevel=.007)
    b.cyl(HIP + Vector((0, .20, -.17)), HIP + Vector((0, .185, .0)), .008, key="chrome", seg=10); b.box(HIP + Vector((0, .183, .022)), (.018, .020, .05), "rubber", rot=(12, 0, 0), bevel=.005)
    return dash


def screens(b, dash):
    for x, w in ((-.066, .058), (.0, .062), (.066, .058)): b.box(dash + Vector((x, -.059, -.004)), (w, .004, .050), "screen", rot=(-18, 0, 0))


def cockpit(M, root, fus):
    Y = ys(.60, -.94, 40); b = MB(M); rings = []
    for y in Y: s = section(y); rings.append([Vector((x, y, z)) for x, z in s] + [Vector((-x, y, z)) for x, z in s[::-1][:-1]])
    b.loft(rings, "tub", smooth=False); cut = b.obj("Cut")
    m = fus.modifiers.new("C", "BOOLEAN"); m.object = cut; m.operation = "DIFFERENCE"; m.solver = "EXACT"; m.material_mode = "TRANSFER"
    me = bpy.data.meshes.new_from_object(fus.evaluated_get(bpy.context.evaluated_depsgraph_get())); fus.modifiers.clear(); fus.data = me; bpy.data.objects.remove(cut)
    b = MB(M); R_ = [point(CAN, y, rim(y)) for y in ys(.70, -1.0, 34)]
    b.tube(R_ + [Vector((-p.x, p.y, p.z)) for p in R_[::-1]], .0105, "rubber", n=8, per=1)
    dash = furnish(b)
    tub = finish(b.obj("Cockpit", root), 0, 26, 40)
    b = MB(M); screens(b, dash)
    b.obj("Cockpit_Screens", root)
    return tub


def open_floor(o):       # the gold plate under the small ship's canopy would fill the cockpit
    bm = bmesh.new(); bm.from_mesh(o.data); seen = set()
    for f0 in list(bm.faces):
        if f0 in seen: continue
        isl, todo = [], [f0]; seen.add(f0)
        while todo:
            f = todo.pop(); isl.append(f)
            for e in f.edges:
                for q in e.link_faces:
                    if q not in seen: seen.add(q); todo.append(q)
        V = [v.co for f in isl for v in f.verts]; lo = [min(v[i] for v in V) for i in range(3)]; hi = [max(v[i] for v in V) for i in range(3)]
        if lo[2] > .05 and lo[1] > -1.2 and lo[0] < -.02 and hi[0] > .02: print("STATS plate removed", [round(x, 2) for x in lo], [round(x, 2) for x in hi]); bmesh.ops.delete(bm, geom=isl, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS"); bm.to_mesh(o.data); bm.free()


def turbine(M, root):
    b = MB(M); c = Vector((0, -2.09, .02)); b.tube([c, c + Vector((0, -.05, 0)), c + Vector((0, -.10, 0))], [(0, .085), (.5, .06), (1, .006)], "chrome", n=24, per=5)
    for k in range(22): a = TAU * k / 22; b.box((math.cos(a) * .185, -2.085, .02 + math.sin(a) * .185), (.21, .008, .040), "chrome", rot=(38, -math.degrees(a), 0), bevel=.002)
    return finish(b.obj("Turbine", root), 0, 26, 40)


LEGS = ((0, 1.12, .066, .030, True), (.52, -1.10, .098, .062, False), (-.52, -1.10, .098, .062, False))       # x, y, wheel radius, width, twin


def gear(M, root, solid, legs=LEGS, ground=GROUND):
    from mathutils.bvhtree import BVHTree
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); T = [BVHTree.FromObject(o, dg) for o in solid]
    def under(x, y): hits = [h[0].z for h in (t.ray_cast(Vector((x, y, -2)), Vector((0, 0, 1))) for t in T) if h[0]]; return min(hits)
    b = MB(M)
    for x, y, r, w, two in legs:
        top = under(x, y); axle = ground + r; s = (1 if x > 0 else -1) if x else 0
        for wx in ((x - .030, x + .030) if two else (x + s * .062,)):
            hw = w / 2; rows = [(-hw, r * .62), (-hw, r * .90), (-hw * .62, r), (hw * .62, r), (hw, r * .90), (hw, r * .62)]; rings = [[Vector((wx + u, y + math.cos(TAU * k / 32) * q, axle + math.sin(TAU * k / 32) * q)) for k in range(32)] for u, q in rows]
            b.loft(rings, "rubber", cap_key="rubber"); b.cyl((wx - hw * 1.04, y, axle), (wx + hw * 1.04, y, axle), r * .60, key="chrome", seg=24); b.cyl((wx - hw * 1.12, y, axle), (wx + hw * 1.12, y, axle), r * .20, key="gold", seg=12)
        b.cyl((x, y, top + .03), (x, y, axle + (top - axle) * .45), .021, key="white", seg=16); b.cyl((x, y, axle + (top - axle) * .5), (x, y, axle), .013, key="chrome", seg=16); b.cyl((x - (.046 if two else 0), y, axle), (x + (.046 if two else s * .10), y, axle), .010, key="chrome", seg=12)
        b.cyl((x, y + .17, top + .03), (x, y + .01, axle + (top - axle) * .5), .009, key="dark", seg=10); b.box((x, y + .02, top - .002), (.10, .26, .010), "dark", bevel=.003)
        for q in (1, -1): b.box((x + q * .062, y + .02, top - .045), (.007, .25, .095), "hull", rot=(0, q * -14, 0), bevel=.003)      # open doors
    return finish(b.obj("Gear", root), 0, 26, 40)


def ladder(M, root):
    y = -.02; top = point(CAN, y, rim(y)); b = MB(M); foot = Vector((-.50, y, GROUND)); head = Vector((-(top.x + .055), y, top.z + .015))
    for s in (1, -1):
        d = Vector((0, .062 * s, 0)); b.tube([foot + d, head + d], .0085, "chrome", n=10, per=1); b.tube([head + d, head + d + Vector((.026, 0, .022)), Vector((-(top.x - .012), y, top.z + .014)) + d], .0085, "gold", n=10, per=4); b.cyl(foot + d, foot + d + Vector((0, 0, .02)), .013, key="rubber", seg=10)
    for i in range(1, 9): p = foot.lerp(head, i / 9 + .02); b.cyl(p - Vector((0, .062, 0)), p + Vector((0, .062, 0)), .0070, key="chrome", seg=10)
    return finish(b.obj("Ladder", root), 0, 26, 40)


def canopy(M, root):
    b = MB(M); b.loft([[point(CAN, y, r + (math.pi - 2 * r) * k / 32) - HINGE for k in range(33)] for y in ys(.70, -1.0, 34) for r in (rim(y),)], "glass", closed=False, cap0=False, cap1=False)
    for y in (.33, -.62): r = rim(y); b.tube([point(CAN, y, r + (math.pi - 2 * r) * k / 14, .5, .002) - HINGE for k in range(15)], .0085, "rubber", n=8, per=2)
    o = b.obj("Canopy", root, loc=HINGE); return o


def paint(m, role):
    if role not in ("tub", "leather"): return R.paint(m, role)
    g = S(m)
    if role == "tub":
        c, r, me, h = coat(g, (.035, .038, .046), "painted_metal_shutter", 1.6, .6, .55, .1, seams=g.at(g.y, .32, -.05, -.55, w=.003), wear=.3, edge=.008, streaks=.1); return g.finish(m, c, r, me, h, ao=(.10, .35))
    k = g.grain("leather_white", 3.2); base = g.rgb(hexcol("#8f1220")[:3]); c = g.mix(1.0, base, g.vmath("SCALE", (1, 1, 1), scale=k), "MULTIPLY", clamp=False); c = g.mix(g.mul(g.edges(.012), .25), c, (.55, .20, .16))
    st = g.mul(g.step(g.math("ABSOLUTE", g.sub(g.math("FRACT", g.math("DIVIDE", g.x, .034)), .5)), .06, .02), g.step(g.ax, .086, .085)); c = g.mix(g.mul(st, .7), c, (.05, .006, .01))
    return g.finish(m, c, g.add(.46, g.shine("leather_white", 3.2)), 0.0, g.sub(g.mul(g.relief("leather_white", 3.2), .8), g.mul(st, .8)), ao=(.05, .4))


if __name__ == "__main__":
    reset(); ab_kit.scene = bpy.context.scene
    if arg("--seat"): seated_copy(arg("--seat"), os.path.join(OUT, "glb", "redline_seated.glb")); print("DONE"); sys.exit()
    if arg("--fit"): fit(arg("--fit")); print("DONE"); sys.exit()
    M = mats("RedlineHangar", TABLE | {"tub": ("#22242a", 0, .6), "leather": ("#8f1220", 0, .5), "glass": ("#16284e", .2, .05, 0.0, None, .34, True), "screen": ("#39d9ff", 0, .3, 2.0, "#39d9ff")})
    root = empty("Redline_Hangar"); fus, eng, bows, parts = body(M, root, True); g_ = gear(M, root, [fus, *parts]); tub = cockpit(M, root, fus); t = turbine(M, root)
    for o in parts:
        o.parent = root
        if o.name.startswith("Trim_Gold"): open_floor(o)
    join([fus, eng, *parts, tub, t, g_], "Body"); ladder(M, root); canopy(M, root); empty("Pilot_Seat", HIP, root); empty("Ground", (0, 0, GROUND), root); root.scale = (SCALE,) * 3
    if SHAPE: print("STATS", {o.name: (count_tris([o]), sorted({s.material.name for s in o.material_slots})) for o in root.children_recursive if o.type == "MESH"}); export_glb(os.path.join(OUT, "glb", "rhys_hangar_shape.glb"), root, animations=False); print("DONE"); sys.exit()
    bake_and_export("Rhys", "rhys_hangar", root, ROLES2, paint)
