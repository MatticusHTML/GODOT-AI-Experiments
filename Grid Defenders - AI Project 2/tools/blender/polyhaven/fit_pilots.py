"""Does a pilot of the right height fit inside a ship at its true size? For pilots without a 3D body yet a plain mannequin is scaled to their height.
  blender -b --factory-startup --python fit_pilots.py -- --out <work folder> --man <mannequin.glb> [--only conrad]
A point of the body counts as inside when the air around the ship cannot reach it."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_redline_hangar as H
from build_redline_hangar import *
# ship: true size, pilot height in metres, body width, lean, hip spots to try (ship units)
SHIPS = dict(
    typo=(1.25, 1.524, 1.0, 30, [(0, y, z) for y in (-.05, .05, .15) for z in (.05, .12, .19)]),
    conrad=(2.75, 1.702, 1.45, 12, [(0, y, z) for y in (.10, .20, .30, .55) for z in (.0, .15, .30)]),
    celeste=(3.0, 1.803, 1.0, 20, [(0, y, z) for y in (1.40, 1.46, 1.52, 1.58) for z in (.98, 1.03, 1.08, 1.13)]),
    pippa=(2.0, 1.626, 1.0, 18, [(0, y, z) for y in (.36, .46, .56) for z in (-.02, .06, .14)]))


def room(T, v=.03):          # small cubes: everything the air outside cannot reach is inside the ship
    lo = T.reshape(-1, 3).min(0) - 3 * v; n = np.ceil((T.reshape(-1, 3).max(0) - lo) / v).astype(int) + 4; wall = np.zeros(n, bool); size = np.linalg.norm(T[:, [1, 2, 2]] - T[:, [0, 0, 1]], axis=2).max(1); K = np.clip(np.ceil(size / v * 1.6), 1, 160).astype(int)
    for k in np.unique(K):
        t = T[K == k]; u, w = np.meshgrid(np.arange(k + 1) / k, np.arange(k + 1) / k); m = u + w <= 1.0001; u, w = u[m], w[m]
        p = (t[:, None, 0] * (1 - u - w)[None, :, None] + t[:, None, 1] * u[None, :, None] + t[:, None, 2] * w[None, :, None]).reshape(-1, 3); i = ((p - lo) / v).astype(int); wall[i[:, 0], i[:, 1], i[:, 2]] = True
    air = np.zeros_like(wall); air[0] = True; free = ~wall; last = 0
    while air.sum() != last:
        last = air.sum()
        for _ in range(8):
            for ax in range(3):
                b = air.copy(); q = [slice(None)] * 3; r = [slice(None)] * 3; q[ax], r[ax] = slice(1, None), slice(None, -1); b[tuple(q)] |= air[tuple(r)]; b[tuple(r)] |= air[tuple(q)]; air = b & free
    return lo, v, air


def inside(R, P): lo, v, air = R; i = np.clip(((P - lo) / v).astype(int), 0, np.array(air.shape) - 1); return ~air[i[:, 0], i[:, 1], i[:, 2]]


for id_, (sc, tall, wide, lean, spots) in SHIPS.items():
    sc *= float(arg("--times", "1"))
    if arg("--only") and arg("--only") != id_: continue
    reset(); bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, "glb", id_ + ".glb")); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); bm = bmesh.new()
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o.name.startswith(("Body", "Canopy_Glass", "Goggles")): t = bmesh.new(); t.from_mesh(o.data); bmesh.ops.remove_doubles(t, verts=t.verts, dist=1e-4); t.transform(o.matrix_world); me = bpy.data.meshes.new("t"); t.to_mesh(me); bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces); T = np.array([[v.co[:] for v in f.verts] for f in bm.faces]); T = room(T)
    [bpy.data.objects.remove(o) for o in list(bpy.data.objects)]
    rig, hip, new = seat_pilot(arg("--man"), lean); dg = bpy.context.evaluated_depsgraph_get(); V = []
    for o in new:
        if o.type == "MESH": e = o.evaluated_get(dg); m = e.to_mesh(); V += [(e.matrix_world @ v.co - hip)[:] for v in list(m.vertices)[::25]]
    k = tall / 1.83 / sc; V = np.array(V); V = V * [-k * wide, -k, k]; best = None
    for s in spots:
        bad = V[~inside(T, V + np.array(s))]
        r = (len(bad) / len(V) * 100, s, np.round((bad.min(0), bad.max(0)), 2).tolist() if len(bad) else "-"); best = min(best or r, r, key=lambda q: q[0])
    print("STATS", id_, "size x", sc, "pilot", tall, "m, points", len(V), "best: out % 5.1f hip %s where %s" % best)
print("DONE")
