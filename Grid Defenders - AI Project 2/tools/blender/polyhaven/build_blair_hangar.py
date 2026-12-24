"""Blair's "First Place" at its true size, about 51 ft (2.5 x the game ship), for scenes where somebody stands next to it. Not used in missions.
The same ship as build_blair.py with a bubble canopy that opens, a white and pink cockpit she fits in at 6'3", landing gear and a ladder.

  --fit <pilot.glb>    only checks that the seated pilot fits     --seat <pilot.glb>   a still, seated copy for pictures
Nodes: Body, Canopy (turns around X to open), Cockpit_Screens, Ladder, Pilot_Seat (where her hips go), Ground (y of the floor)."""
import os, sys, runpy; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_redline_hangar as H, build_blair as B
from build_redline_hangar import *
SCALE, LEAN, GROUND, FLOOR = 2.5, 34.0, -.70, -.192; HIP = Vector((0, -.06, .090)); HINGE = Vector((0, -.41, .30)); G_ = {}
H.SCALE, H.LEAN, H.HIP = SCALE, LEAN, HIP; H.seat_pilot.__defaults__ = (LEAN,)
RY = [(-.42, .0), (-.36, .13), (-.10, .205), (.28, .195), (.70, .115), (.98, .02)]


def half(y): return max(.004, interp(RY, y))
def deck(x, y): return G_["deck"](x, y)


def section(y):          # half of the opening: from the middle of the floor out and up
    w = max(.004, half(y) - .016); f = FLOOR + .06 * max(0, y - .35) / .55; return [(0, f), (w * .72, f), (w, f + .09), (w, .75)]


def fit(path):
    rig, hip, new = seat_pilot(path, LEAN); dg = bpy.context.evaluated_depsgraph_get(); V = []
    for o in new:
        if o.type == "MESH": e = o.evaluated_get(dg); m = e.to_mesh(); V += [(e.matrix_world @ v.co - hip)[:] for v in list(m.vertices)[::3]]
    V = np.array(V) / SCALE; V[:, :2] *= -1; print("STATS seated metres", (V.min(0) * SCALE).round(2), (V.max(0) * SCALE).round(2)); Y = np.linspace(-.41, .97, 70); Z = np.linspace(-.3, .8, 221); T = []
    for y in Y:
        s = section(y); w = half(y); d = deck(w, y); side = np.interp(Z, [q[1] for q in s], [q[0] for q in s]); r = np.where(Z < s[0][1], -1, side); up = Z > d + .012
        r[up] = np.where(Z[up] - d < w * 1.02, w * np.sqrt(np.clip(1 - ((Z[up] - d) / (w * 1.02)) ** 2, 0, 1)), -1); T.append(r)
    T = np.array(T)
    for y in (-.06, -.02, .03, .07):
        for z in (.08, .09, .10):
            i = np.clip(((V[:, 1] + y - Y[0]) / (Y[1] - Y[0])).round().astype(int), 0, len(Y) - 1); k = np.clip(((V[:, 2] + z - Z[0]) / (Z[1] - Z[0])).round().astype(int), 0, len(Z) - 1); d = T[i, k] - np.abs(V[:, 0]); bad = d < 0
            print("STATS fit hip", y, z, "out %", round(100 * bad.mean(), 2), "worst cm", round(float(-d.min()) * SCALE * 100, 1), "high", int((bad & (V[:, 2] > .15)).sum()), "low", int((bad & (V[:, 2] < -.1)).sum()), "middle", int((bad & (abs(V[:, 2] - .025) <= .125)).sum()))


def paint(m, role):
    if role not in ("tub", "leather", "rubber"): return B.paint(m, {"hull": "white"}.get(role, role))
    g = S(m)
    if role == "leather":
        k = g.grain("leather_white", 3.2); stripe = g.mx(g.mul(g.step(g.ax, .030, .028), g.step(g.y, .20, .19)), g.step(g.y, .28, .29)); b = g.mix(stripe, g.rgb(hexcol("#f1ecf1")[:3]), hexcol("#ee1f7f")); c = g.mix(1.0, b, g.vmath("SCALE", (1, 1, 1), scale=k), "MULTIPLY", clamp=False)
        return g.finish(m, c, g.add(.46, g.shine("leather_white", 3.2)), 0.0, g.mul(g.relief("leather_white", 3.2), .8), ao=(.05, .4))
    c, r, me, h = coat(g, (.060, .048, .066) if role == "tub" else (.022, .022, .026), "painted_metal_shutter" if role == "tub" else "rubberized_track", 1.6, .5, .55, .1, seams=g.at(g.y, .62, .28, -.20, w=.003) if role == "tub" else None, wear=0, edge=0, streaks=.05); return g.finish(m, c, r, me, h, ao=(.10, .35))


def done(id_, M, root, *a, **k):
    G_.update(sys._getframe(1).f_globals)
    if arg("--fit"): fit(arg("--fit")); return
    root.name = "FirstPlace_Hangar"; body = bpy.data.objects["Body"]
    for o in list(root.children_recursive):
        if o.name.startswith(("FX_", "Canopy_Glass", "EngineGlow", "Muzzle", "Engine_Glow")): bpy.data.objects.remove(o)
    M = M | mats("FirstPlaceHangar", {"tub": ("#3a323c", 0, .6), "leather": ("#f1ecf1", 0, .5), "rubber": ("#16161a", 0, .7), "hull": ("#f0ecf1", 0, .4), "see": ("#6e1a50", .1, .05, 0.0, None, .30, True), "screen": ("#ff5fae", 0, .3, 2.0, "#ff5fae")}); Y = ys(.93, -.392, 30)
    b = MB(M); b.loft([[Vector((x, y, z)) for x, z in section(y)] + [Vector((-x, y, z)) for x, z in section(y)[::-1][:-1]] for y in Y], "tub", smooth=False); cut = b.obj("Cut")
    n0 = len(body.data.polygons); m = body.modifiers.new("C", "BOOLEAN"); m.object = cut; m.operation = "DIFFERENCE"; m.solver = "EXACT"; m.use_self = True; m.material_mode = "TRANSFER"
    me = bpy.data.meshes.new_from_object(body.evaluated_get(bpy.context.evaluated_depsgraph_get())); body.modifiers.clear(); body.data = me; bpy.data.objects.remove(cut); print("STATS cut", n0, "->", len(me.polygons))
    b = MB(M); dash = H.furnish(b); b.tube(G_["rim"], .0228, "gold", n=10, per=5)      # a clean new rim over the one the cut went through
    tub = finish(b.obj("Cockpit", root), 0, 26, 40)
    b = MB(M); screens(b, dash); b.obj("Cockpit_Screens", root)
    g_ = gear(M, root, [body], ((0, 1.35, .066, .030, True), (.52, -1.05, .098, .062, False), (-.52, -1.05, .098, .062, False)), GROUND)
    join([body, tub, g_], "Body")
    # the ladder leans on the left side of the cockpit
    y = .10; w = half(y); z = deck(w, y); foot, head = Vector((-.74, y, GROUND)), Vector((-(w + .078), y, z + .04)); b = MB(M)
    for s in (1, -1):
        d = Vector((0, .062 * s, 0)); b.tube([foot + d, head + d], .0085, "chrome", n=10, per=1); b.tube([head + d, head + d + Vector((.035, 0, .03)), Vector((-(w + .006), y, z + .028)) + d], .0085, "gold", n=10, per=4); b.cyl(foot + d, foot + d + Vector((0, 0, .02)), .013, key="rubber", seg=10)
    for i in range(1, 11): p = foot.lerp(head, i / 11 + .01); b.cyl(p - Vector((0, .062, 0)), p + Vector((0, .062, 0)), .0070, key="chrome", seg=10)
    finish(b.obj("Ladder", root), 0, 26, 40)
    b = MB(M); dome = lambda u, v: Vector((math.cos(math.pi * v) * half(-.41 + 1.38 * u), -.41 + 1.38 * u, deck(math.cos(math.pi * v) * half(-.41 + 1.38 * u), -.41 + 1.38 * u) + math.sin(math.pi * v) * half(-.41 + 1.38 * u) * 1.02)) - HINGE
    b.grid(30, 24, dome, "see"); b.tube([dome(.40, k / 14) * 1.0 for k in range(15)], .0080, "gold", n=8, per=2); b.obj("Canopy", root, loc=HINGE)
    empty("Pilot_Seat", HIP, root); empty("Ground", (0, 0, GROUND), root); root.scale = (SCALE,) * 3
    if SHAPE: export_glb(os.path.join(OUT, "glb", "blair_hangar_shape.glb"), root, animations=False); return
    bake_and_export("blair", "blair_hangar", root, kit.PAINTED + ("tub", "leather", "rubber", "hull"), paint)


if __name__ == "__main__":
    if arg("--seat"): reset(); ab_kit.scene = bpy.context.scene; seated_copy(arg("--seat"), os.path.join(OUT, "glb", "blair_seated.glb")); print("DONE"); sys.exit()
    kit.done = done; runpy.run_path(os.path.join(os.path.dirname(HERE), "sterling", "build_blair.py")); print("DONE")
