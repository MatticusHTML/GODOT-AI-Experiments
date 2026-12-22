"""Grows the whole apple tree from scratch: wood, leaves, apples, grass, ground, sign and every texture.
Run headless:  blender -b --factory-startup --python tools/build_tree.py -- [all|tex|mesh]
Everything is worked out in Godot's space (Y up, metres) and only flipped to Blender's when a mesh is saved.
"""
import bpy, sys, os, math
import numpy as np
from mathutils import noise as mn, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELS, TEX, DATA = (os.path.join(ROOT, "assets", d) for d in ("models", "textures", "data"))
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
WHAT = args[0] if args else "all"
rng = np.random.default_rng(77)
TAU = math.tau

def norm(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def ground_h(x, z):
    r2 = x * x + z * z
    r = np.sqrt(r2)
    roll = 0.16 * np.sin(x * 0.33 + 1.0) * np.cos(z * 0.27) + 0.07 * np.sin(x * 0.9 + z * 0.6)
    return 0.13 * np.exp(-r2 / 2.2) + roll * smooth(1.0, 6.0, r) + 0.0004 * np.maximum(r - 20, 0) ** 2

# ------------------------------------------------------------------ meshes
class Geo:
    def __init__(self):
        self.v, self.f, self.uv, self.m, self.c, self.n = [], [], [], [], [], 0
    def add(self, v, f, uv, mat=0, col=None):
        v = np.asarray(v, float)
        self.v.append(v); self.uv.append(np.asarray(uv, float))
        self.c.append(np.ones((len(v), 4)) if col is None else np.asarray(col, float))
        self.f += [tuple(i + self.n for i in q) for q in f]
        self.m += [mat] * len(f)
        self.n += len(v)

def save_mesh(name, geo, mats=("mat",), normals=None):
    v = np.concatenate(geo.v); uv = np.concatenate(geo.uv); col = np.concatenate(geo.c)
    me = bpy.data.meshes.new(name)
    me.from_pydata(np.column_stack([v[:, 0], -v[:, 2], v[:, 1]]).tolist(), [], geo.f)
    for m in mats:
        me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
    me.polygons.foreach_set("material_index", geo.m)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    li = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", li)
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv[li].ravel())
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", col.ravel())
    if normals is None:
        # average the normals across UV seams so no seam line shows
        pn = np.empty(len(me.polygons) * 3); me.polygons.foreach_get("normal", pn); pn = pn.reshape(-1, 3)
        pa = np.empty(len(me.polygons)); me.polygons.foreach_get("area", pa)
        lt = np.empty(len(me.polygons), int); me.polygons.foreach_get("loop_total", lt)
        acc = np.zeros((len(v), 3)); np.add.at(acc, li, np.repeat(pn * pa[:, None], lt, axis=0))
        _, inv = np.unique(np.round(v, 5), axis=0, return_inverse=True); inv = inv.ravel()
        w = np.zeros((inv.max() + 1, 3)); np.add.at(w, inv, acc)
        nn = norm(w[inv])
    else:
        nn = np.column_stack([normals[:, 0], -normals[:, 2], normals[:, 1]])
    me.normals_split_custom_set_from_vertices(nn.tolist())
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=os.path.join(MODELS, name + ".glb"), use_selection=True, export_format="GLB",
                              export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
    print("STATS", name, "verts", len(v), "faces", len(geo.f))

def frames(pts):
    """Parallel-transport frames so tubes never twist."""
    t = np.gradient(pts, axis=0); t = norm(t)
    a = np.array([1.0, 0, 0]) if abs(t[0][0]) < 0.8 else np.array([0, 0, 1.0])
    n = norm(a - t[0] * a.dot(t[0])); N = [n]
    for i in range(1, len(pts)):
        n = N[-1] - t[i] * N[-1].dot(t[i]); N.append(norm(n))
    N = np.array(N); return t, N, np.cross(t, N)

def tube(geo, pts, rad, seg, repeats=1, mat=0, disp=None, col=None, v0=0.0):
    pts = np.asarray(pts, float); rad = np.asarray(rad, float); k = len(pts)
    t, N, B = frames(pts)
    ang = np.linspace(0, TAU, seg + 1); ca, sa = np.cos(ang), np.sin(ang)
    ds = np.r_[0, np.linalg.norm(np.diff(pts, axis=0), axis=1)]
    vv = v0 + np.cumsum(ds / np.maximum(TAU * rad / repeats, 1e-4))
    ring = N[:, None, :] * ca[None, :, None] + B[:, None, :] * sa[None, :, None]
    R = np.repeat(rad[:, None], seg + 1, 1)
    if disp is not None:
        R = R + disp(pts, rad, ring)
        R[:, -1] = R[:, 0]
    V = pts[:, None, :] + ring * R[..., None]
    uv = np.stack([np.repeat(np.linspace(0, repeats, seg + 1)[None], k, 0), np.repeat(vv[:, None], seg + 1, 1)], -1)
    w = seg + 1
    F = [(i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j) for i in range(k - 1) for j in range(seg)]
    geo.add(V.reshape(-1, 3), F, uv.reshape(-1, 2), mat, None if col is None else np.repeat(col, w, 0))

def resample(pts, rad, step):
    """Smooth Catmull-Rom through the points, with ring spacing that follows the thickness."""
    pts = np.asarray(pts); rad = np.asarray(rad); P, R = [], []
    e = np.vstack([2 * pts[0] - pts[1], pts, 2 * pts[-1] - pts[-2]])
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = e[i:i + 4]
        n = max(1, int(np.ceil(np.linalg.norm(p2 - p1) / max(step(rad[i]), 1e-3))))
        for t in np.arange(n) / n:
            P.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
            R.append(rad[i] + (rad[i + 1] - rad[i]) * t)
    return np.array(P + [pts[-1]]), np.array(R + [rad[-1]])

# ------------------------------------------------------------------ the tree skeleton
CROWN_C, CROWN_R = np.array([0.05, 2.5, 0.0]), np.array([1.75, 1.28, 1.7])

def grow():
    P, par = [], []
    def add(p, q): P.append(np.asarray(p, float)); par.append(q); return len(P) - 1
    D = 0.065; last = -1; trunk = []
    for y in np.arange(-0.12, 1.02, D):
        last = add([0.13 * math.sin(y * 2.1), y, 0.07 * math.sin(y * 2.9 + 0.4) - 0.027], last); trunk.append(last)
    # five main limbs leave the trunk at different heights, like a pruned orchard tree
    for i, (az, h, rise, n) in enumerate([(0.3, -1, .95, 10), (1.65, -3, .62, 11), (2.75, -2, .8, 10), (4.0, -4, .58, 11), (5.2, -1, .85, 10)]):
        q = trunk[h]; d = norm([math.cos(az), rise * 0.55, math.sin(az)])
        side = np.array([-math.sin(az), 0, math.cos(az)]); bend = rng.uniform(-1, 1)
        for s in range(n):
            d = norm(d + np.array([0, 0.055 * rise * 1.4, 0]) + side * bend * 0.05 * math.sin(s * 0.8) + rng.normal(0, 0.055, 3))
            q = add(P[q] + d * D, q)
    # attraction points fill the crown; branches grow towards them (space colonisation)
    A = []
    while len(A) < 3000:
        u = rng.uniform(-1, 1, 3); r = np.linalg.norm(u)
        if r > 1 or rng.random() > 0.2 + 0.8 * r: continue
        d = Vector(u / max(r, 1e-6)); lump = 1.03 + 0.44 * mn.noise(d * 2.1 + Vector((3, 1, 7))) + 0.16 * mn.noise(d * 5.0)
        p = CROWN_C + u * CROWN_R * lump
        if p[1] < 1.22 + 0.25 * (1 - min(1, math.hypot(p[0], p[2]) / 1.2)): continue
        if mn.noise(Vector(p * 1.55) + Vector((5, 2, 1))) < -0.17: continue   # air pockets between the clumps
        A.append(p)
    A = np.array(A)
    for it in range(150):
        X = np.array(P); best = np.full(len(A), 1e9); who = np.zeros(len(A), int)
        for s in range(0, len(X), 1500):
            d = np.linalg.norm(A[:, None] - X[None, s:s + 1500], axis=2); j = d.argmin(1); m = d[np.arange(len(A)), j]
            b = m < best; best[b] = m[b]; who[b] = j[b] + s
        keep = best > 0.115; A, best, who = A[keep], best[keep], who[keep]
        act = best < 0.75
        if not act.any(): break
        grew = 0
        for q in np.unique(who[act]):
            d = norm(A[(who == q) & act] - P[q]).sum(0); d = norm(d) + rng.normal(0, 0.17, 3) + np.array([0, 0.05, 0])
            p = P[q] + norm(d) * D
            if np.min(np.linalg.norm(X - p, axis=1)) < D * 0.45: continue
            add(p, int(q)); grew += 1
        if not grew: break
    P = np.array(P); par = np.array(par); n = len(P)
    kids = [[] for _ in range(n)]
    for i in range(1, n): kids[par[i]].append(i)
    cnt = np.zeros(n)
    for i in range(n - 1, -1, -1):
        cnt[i] = max(1, sum(cnt[k] for k in kids[i]))
    tip, base = 0.0034, 0.135
    rad = tip * cnt ** (math.log(base / tip) / math.log(cnt[0]))
    main = [max(k, key=lambda j: cnt[j]) if k else -1 for k in kids]
    for _ in range(3):   # relax the zig-zags, keep a little gnarl
        Q = P.copy()
        for i in range(1, n):
            if main[i] >= 0: Q[i] = 0.5 * P[i] + 0.25 * (P[par[i]] + P[main[i]])
        P = Q
    # weight of fruit pulls the outer branches down a touch
    rho = np.hypot(P[:, 0], P[:, 2]); P[:, 1] -= 0.05 * np.maximum(rho - 0.6, 0) ** 2
    chains = []; heads = [(0, -1)]
    while heads:
        h, q = heads.pop(); c = [h]
        while main[c[-1]] >= 0:
            i = c[-1]; heads += [(k, i) for k in kids[i] if k != main[i]]; c.append(main[i])
        chains.append((q, c))
    print("STATS skeleton nodes", n, "tips", int(cnt[0]), "chains", len(chains))
    return P, rad, chains

KNOTS = [(0.62, 0.9, 0.05), (0.36, 3.6, 0.04), (0.8, 5.0, 0.045)]  # height, angle, size

def bark_disp(pts, rad, ring):
    out = np.zeros(ring.shape[:2])
    for i in range(len(pts)):
        r = rad[i]
        if r < 0.018: continue
        for j in range(ring.shape[1] - 1):
            d = ring[i, j]; p = pts[i] + d * r
            # long twisted muscles under the bark, then lumps
            q = Vector((p[0] * 7, p[1] * 2.0, p[2] * 7)); big = mn.noise(q) * 0.16
            q2 = Vector((p[0] * 26, p[1] * 8, p[2] * 26)); ridg = (0.45 - abs(mn.noise(q2))) * 0.10
            f = big + ridg
            if r > 0.07:
                a = math.atan2(d[2], d[0]); y = p[1]
                low = math.exp(-max(y - 0.02, 0) / 0.17)
                f += low * (0.42 + 0.55 * max(0, math.cos(a * 3 + 0.7)) ** 1.5 + 0.35 * max(0, math.cos(a * 2 - 1.1)) ** 2)
                for ky, ka, ks in KNOTS:
                    da = (a - ka + math.pi) % TAU - math.pi; e = math.hypot((y - ky), da * r) / ks
                    f += 0.30 * math.exp(-(e - 0.75) ** 2 * 5) - 0.22 * math.exp(-e * e * 6)
            out[i, j] = f * r
    return out

def build_tree():
    P, rad, chains = grow()
    wood, col = Geo(), Geo()
    for q, c in chains:
        pts = P[c]; r = rad[c].copy()
        if q >= 0:   # start inside the parent and flare into it (branch collar)
            pts = np.vstack([P[q], pts]); r = np.r_[min(rad[q] * 0.92, r[0] * 1.9), r]
            if len(r) > 2: r[1] = min(r[1] * 1.22, rad[q] * 0.95)
        if len(pts) < 2: continue
        r[-1] *= 0.6; r0 = r.max()
        if r0 > 0.03:
            big = r > 0.026; m = max(2, int(big.sum()) + 1)
            if len(pts[:m]) >= 2: tube(col, pts[:m], r[:m] * 1.02, 8)
        p2, r2 = resample(pts, r, lambda x: 0.013 if x > 0.05 else max(0.016, x * 0.9) if x > 0.018 else 0.035)
        seg = 72 if r0 > 0.09 else 32 if r0 > 0.04 else 16 if r0 > 0.018 else 8 if r0 > 0.007 else 6
        tube(wood, p2, r2, seg, 2 if r0 > 0.05 else 1, 0, bark_disp if r0 > 0.018 else None,
             np.column_stack([smooth(0.03, 0.004, r2), np.zeros((len(r2), 2)), np.ones(len(r2))]), rng.uniform(0, 5))
    # surface roots crawling out of the flare and diving under the grass
    for i in range(6):
        a = i * TAU / 6 + rng.uniform(-0.35, 0.35); L = rng.uniform(0.55, 0.95); k = 22; t = np.linspace(0, 1, k)
        a_ = a + np.cumsum(rng.normal(0, 0.035, k)); d = 0.08 + t * L
        x, z = np.cos(a_) * d, np.sin(a_) * d
        rr = (0.062 * (1 - t) ** 0.8 + 0.012) * rng.uniform(0.75, 1.1)
        y = ground_h(x, z) + 0.05 * np.exp(-t * 7) + 0.012 - 0.075 * t ** 1.6 - rr * 0.2
        p2, r2 = resample(np.column_stack([x, y, z]), rr, lambda _: 0.014)
        tube(wood, p2, r2, 20, 1, 0, bark_disp, None if False else np.column_stack([np.zeros((len(r2), 3)), np.ones(len(r2))]))
    save_mesh("tree_wood", wood); save_mesh("tree_collision", col)
    place_foliage(P, rad, chains)

def place_foliage(P, rad, chains):
    up = np.array([0, 1.0, 0]); L = []   # pos, dir, normal, size
    spurs = []
    for q, c in chains:
        thin = [i for i in c if rad[i] < 0.0105]
        if q >= 0 and thin and rad[c[0]] < 0.0105: thin = [q] + thin
        if len(thin) < 2: continue
        p2, r2 = resample(P[thin], rad[thin], lambda _: 0.017); t = norm(np.gradient(p2, axis=0)); a = rng.uniform(0, TAU)
        for i in range(1, len(p2)):
            last = i == len(p2) - 1
            for _ in range(7 if last else 1):
                if not last and rng.random() < 0.22: continue
                a += 2.4; s = norm(np.cross(t[i], rng.normal(0, 1, 3))); b = np.cross(t[i], s); side = s * math.cos(a) + b * math.sin(a)
                L.append((p2[i], t[i], side, last))
        spurs.append(p2[-1]); spurs.append(p2[len(p2) // 2])
    # apples first: spread out, mostly on the outside where they get sun
    spurs = np.array(spurs); rng.shuffle(spurs)
    thick = P[rad > 0.016]; tr = rad[rad > 0.016]; apples = []
    for s in spurs:
        if len(apples) >= 135: break
        u = (s - CROWN_C) / CROWN_R; e = np.linalg.norm(u)
        if e < 0.6 or s[1] < 1.12 or (s[1] > 3.1 and rng.random() < 0.6): continue
        c = s - up * 0.105
        near = 0.19 if rng.random() > 0.22 else 0.118
        if apples and np.min(np.linalg.norm(np.array(apples) - s, axis=1)) < near: continue
        if np.min(np.linalg.norm(thick - c, axis=1) - tr) < 0.075: continue
        apples.append(s)
    apples = np.array(apples); body = apples - up * 0.1
    out = []
    for p, t, side, last in L:
        o = norm((p - CROWN_C) / CROWN_R); depth = np.linalg.norm((p - CROWN_C) / CROWN_R)
        d = norm(t * rng.uniform(0.35, 0.9) + side * 0.85 + up * rng.uniform(-0.45, 0.2) + rng.normal(0, 0.15, 3))
        n = up * 0.75 + o * 0.65 + rng.normal(0, 0.36, 3); x = norm(np.cross(d, n)); n = np.cross(x, d)
        size = rng.uniform(0.108, 0.160) * (0.85 if last else 1)
        mid = p + d * size * 0.6; da = np.linalg.norm(body - mid, axis=1); k = da.argmin()
        if da[k] < 0.07: continue
        if da[k] < 0.17 and np.dot(mid - body[k], np.array([o[0], 0, o[2]])) > 0 and rng.random() < 0.62: continue
        out.append(np.r_[x[0] * size, d[0] * size, n[0] * size, p[0], x[1] * size, d[1] * size, n[1] * size, p[1],
                         x[2] * size, d[2] * size, n[2] * size, p[2], rng.random(), rng.random(), smooth(0.35, 1.0, depth), rng.random()])
    out = np.array(out, np.float32); rng.shuffle(out)   # shuffled, so far trees can use just the first few thousand
    out.tofile(os.path.join(DATA, "leaves.bin")); apples.astype(np.float32).tofile(os.path.join(DATA, "apples.bin"))
    print("STATS leaves", len(out), "apples", len(apples))

# ------------------------------------------------------------------ small things
def leaf_w(s):
    s = np.clip((np.asarray(s, float) - 0.15) / 0.85, 0, 1)
    return 0.95 * (s ** 0.55 * (1 - s) ** 0.72) / 0.4135

def build_leaf():
    for name, rows, cols in (("leaf", [0, .15, .24, .36, .5, .64, .78, .9, 1], 4), ("leaf_far", [0.1, .4, .75, 1], 2)):
        g = Geo(); V, U = [], []
        for v in rows:
            hw = max(0.045, float(leaf_w(v)) * 1.05 + 0.03)
            for j in range(cols + 1):
                x = (j / cols * 2 - 1) * hw; e = abs(x)
                z = 0.20 * e ** 1.3 - 0.26 * v * v + 0.022 * math.sin(v * 17 + (1 if x > 0 else 2.4)) * e
                V.append((x * 0.33, v - 0.05 * v * v, z)); U.append((0.5 + x / 2, v))
        w = cols + 1
        g.add(V, [(i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j) for i in range(len(rows) - 1) for j in range(cols)], U)
        save_mesh(name, g)

def build_apples():
    for k in range(3):
        r_ = np.random.default_rng(20 + k); g = Geo(); R = 0.057; nu, nv = 56, 44
        squat, lob, lean = r_.uniform(0.86, 0.97), r_.uniform(0.03, 0.06), r_.uniform(-0.05, 0.05); ph = r_.uniform(0, 1)
        top = None; V, U = [], []
        for i in range(nv + 1):
            t = math.pi * i / nv
            for j in range(nu + 1):
                a = TAU * j / nu; five = math.cos(5 * a + ph)
                rr = math.sin(t) * (1 + 0.10 * math.cos(t) - 0.03 * math.cos(2 * t))
                rr *= 1 + lob * five * smooth(1.3, 2.9, t) + 0.018 * math.cos(2 * a + ph) + 0.012 * math.cos(3 * a)
                y = squat * math.cos(t)
                y -= 0.42 * math.exp(-(rr / 0.30) ** 2) * (t < 1.57) - (0.30 + 0.05 * five * smooth(0.05, 0.4, rr)) * math.exp(-(rr / 0.30) ** 2) * (t >= 1.57)
                y += lean * rr * math.cos(a)
                V.append((R * rr * math.cos(a), R * y, R * rr * math.sin(a))); U.append((j / nu, 1 - i / nv))
        V = np.array(V); off = np.array([0, -0.105, 0]); w = nu + 1
        F = [(i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j) for i in range(nv) for j in range(nu)]
        g.add(V + off, F, U, 0)
        t = np.linspace(0, 1, 12); y0 = R * (squat - 0.44)
        sx = r_.uniform(-0.012, 0.012) * np.sin(t * math.pi) ; sz = r_.uniform(-0.008, 0.008) * np.sin(t * math.pi)
        tube(g, np.column_stack([sx, off[1] + y0 + t * (-off[1] - y0), sz]), 0.0023 + 0.0016 * (t - 0.45) ** 2 * 4 + 0.0012 * (t > 0.95), 9, 1, 1)
        yb = off[1] - R * (squat - 0.30) + 0.001   # dried blossom at the bottom
        for s in range(5):
            a = TAU * s / 5 + ph; q = lambda rr, da, yy: (R * rr * math.cos(a + da), yb - yy, R * rr * math.sin(a + da))
            g.add([q(.02, 0, 0), q(.13, .5, .002), q(.24, 0, .009), q(.13, -.5, .002)], [(0, 1, 2, 3), (3, 2, 1, 0)], [(0, 0)] * 4, 1)
        save_mesh("apple_%d" % (k + 1), g, ("skin", "stem"))
    g = Geo(); V = []; U = []
    for i in range(7):
        for j in range(9):
            t = math.pi * i / 6; a = TAU * j / 8; V.append((0.06 * math.sin(t) * math.cos(a), 0.055 * math.cos(t) - 0.1, 0.06 * math.sin(t) * math.sin(a))); U.append((j / 8, 1 - i / 6))
    g.add(V, [(i * 9 + j, i * 9 + j + 1, (i + 1) * 9 + j + 1, (i + 1) * 9 + j) for i in range(6) for j in range(8)], U); save_mesh("apple_far", g)

def build_grass():
    r_ = np.random.default_rng(5); g = Geo()
    for b in range(11):
        a = r_.uniform(0, TAU); d = r_.uniform(0, 0.075); base = np.array([math.cos(a) * d, 0, math.sin(a) * d]); az = r_.uniform(0, TAU)
        o = np.array([math.cos(az), 0, math.sin(az)]); s = np.array([-o[2], 0, o[0]]); h = r_.uniform(0.10, 0.2); bend = r_.uniform(0.25, 0.95); wd = r_.uniform(0.0035, 0.006)
        V, U = [], []; tone = r_.random()
        for t in (0, .35, .7, 1):
            p = base + o * h * bend * t * t * 0.8 + np.array([0, h * t * (1 - 0.28 * bend * t), 0]); ww = wd * (1 - t ** 1.7) + 0.0004
            V += [p - s * ww, p + s * ww]; U += [(0, t), (1, t)]
        g.add(V, [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(3)], U, 0, [(tone, 0, 0, 1)] * 8)
    n = g.n; save_mesh("grass", g, normals=np.tile([0, 1.0, 0], (n, 1)))
    # daisy: stem, petals (colour red channel 1), yellow middle (green channel 1)
    g = Geo(); t = np.linspace(0, 1, 5); tube(g, np.column_stack([0.012 * np.sin(t * 2), t * 0.17, t * 0]), np.full(5, 0.0016), 5, col=np.tile([0, 0, 0, 1.0], (5, 1)))
    c = np.array([0.012 * math.sin(2), 0.17, 0])
    for i in range(14):
        a = TAU * i / 14; o = np.array([math.cos(a), 0, math.sin(a)]); s = np.array([-o[2], 0, o[0]])
        V = [c + o * .004 - s * .0016, c + o * .004 + s * .0016, c + o * .016 + s * .0036 + [0, .003, 0], c + o * .016 - s * .0036 + [0, .003, 0], c + o * .024 + [0, .0015, 0]]
        g.add(V, [(0, 1, 2, 3), (3, 2, 4)], [(0, 0)] * 5, 0, [(1, 0, 0, 1)] * 5)
    V = [c + [0, .0055, 0]] + [c + [.0062 * math.cos(x), .001, .0062 * math.sin(x)] for x in np.linspace(0, TAU, 9)[:-1]]
    g.add(V, [(0, 1 + (i + 1) % 8, 1 + i) for i in range(8)], [(0, 0)] * 9, 0, [(0, 1, 0, 1)] * 9); save_mesh("daisy", g)
    # where it all grows
    def scatter(n, rmax, power):
        r = rmax * r_.random(n) ** power; a = r_.uniform(0, TAU, n); return r * np.cos(a), r * np.sin(a), r
    def write(fn, x, z, sc, sy, tint):
        k = len(x); a = r_.uniform(0, TAU, k); ca, sa = np.cos(a) * sc, np.sin(a) * sc; y = ground_h(x, z) - 0.008; o = np.zeros(k)
        lx, lz = r_.normal(0, .12, k) * sy, r_.normal(0, .12, k) * sy
        np.column_stack([ca, lx, sa, x, o, sy, o, y, -sa, lz, ca, z, r_.random(k), tint, o, o]).astype(np.float32).tofile(os.path.join(DATA, fn))
        print("STATS", fn, k)
    x, z, r = scatter(62000, 15, 0.62)
    patch = np.array([mn.noise(Vector((a * 0.8, b * 0.8, 3))) for a, b in zip(x, z)]); keep = (r > 0.26) & (r_.random(len(x)) < 0.25 + 0.75 * smooth(0.25, 1.0, r))
    keep &= ~((np.hypot(x, z) < 0.5) & (r_.random(len(x)) < .5))
    x, z, r, patch = x[keep], z[keep], r[keep], patch[keep]; sc = r_.uniform(0.75, 1.25, len(x)) * (1 + 0.05 * r)
    write("grass.bin", x, z, sc * 1.05, sc * (0.55 + 0.35 * smooth(0.4, 2.2, r) + 0.45 * patch), np.clip(0.5 + patch, 0, 1))
    x, z, r = scatter(2600, 11, 0.6); pa = np.array([mn.noise(Vector((a * 0.7, b * 0.7, 9))) for a, b in zip(x, z)]); k = (pa > 0.12) & (r > 0.9)
    write("daisies.bin", x[k], z[k], r_.uniform(.85, 1.3, k.sum()), r_.uniform(0.7, 1.15, k.sum()), r_.random(k.sum()))

def build_ground():
    g = Geo(); rr = np.r_[0, np.geomspace(0.12, 90, 90)]; seg = 128; V, U = [], []
    for r in rr:
        for j in range(seg + 1):
            a = TAU * j / seg; x, z = r * math.cos(a), r * math.sin(a); V.append((x, float(ground_h(x, z)), z)); U.append((x, z))
    w = seg + 1
    g.add(V, [(i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j) for i in range(len(rr) - 1) for j in range(seg)], U); save_mesh("ground", g)

def build_sign():
    """A weathered board on a stake that says Jose's Apple."""
    bpy.ops.object.select_all(action="DESELECT"); obs = []
    def box(name, size, loc, mat, rot=0.0, seed=0):
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=(0, rot, 0)); o = bpy.context.object; o.scale = size
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        b = o.modifiers.new("b", "BEVEL"); b.width = 0.006; b.segments = 3
        s = o.modifiers.new("s", "SUBSURF"); s.subdivision_type = "SIMPLE"; s.levels = s.render_levels = 3
        t = bpy.data.textures.new(name, "CLOUDS"); t.noise_scale = 0.05; d = o.modifiers.new("d", "DISPLACE"); d.texture = t; d.strength = 0.007; d.texture_coords = "GLOBAL"
        for m in ("b", "s", "d"): bpy.ops.object.modifier_apply(modifier=m)
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.cube_project(cube_size=0.5); bpy.ops.object.mode_set(mode="OBJECT")
        o.data.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat)); bpy.ops.object.shade_smooth_by_angle(angle=0.7); obs.append(o)
    box("post", (0.05, 0.035, 0.62), (0, 0.022, 0.27), "wood"); box("board1", (0.56, 0.022, 0.12), (0, -0.008, 0.50), "wood", 0.025); box("board2", (0.52, 0.022, 0.115), (0.01, -0.008, 0.375), "wood", -0.02)
    for txt, z, rot in (("JOSE'S", 0.50, 0.025), ("APPLE", 0.375, -0.02)):
        bpy.ops.object.text_add(location=(0.0, -0.0235, z), rotation=(math.pi / 2, rot, 0)); o = bpy.context.object; o.data.body = txt; o.data.size = 0.115
        o.data.align_x = "CENTER"; o.data.align_y = "CENTER"; o.data.extrude = 0.0025; o.data.offset = 0.0022; o.data.space_character = 1.12
        bpy.ops.object.convert(target="MESH"); o = bpy.context.object; o.data.materials.clear(); o.data.materials.append(bpy.data.materials.new("paint")); obs.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]; bpy.ops.object.join(); obs[0].name = "sign"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(MODELS, "sign.glb"), use_selection=True, export_format="GLB", export_yup=True, export_animations=False)
    print("STATS sign", len(obs[0].data.vertices))

# ------------------------------------------------------------------ textures (all painted with maths, all seamless)
def save_tex(name, a):
    h, w = a.shape[:2]
    if a.shape[2] == 3: a = np.dstack([a, np.ones((h, w))])
    im = bpy.data.images.new(name, w, h, alpha=True); im.colorspace_settings.name = "Non-Color"; im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(np.clip(a, 0, 1).astype(np.float32).ravel()); im.filepath_raw = os.path.join(TEX, name + ".png"); im.file_format = "PNG"; im.save(); print("STATS tex", name)

def fn(h, w, beta, seed, ax=1.0, ay=1.0, lo=1.0, hi=1e9):
    r = np.random.default_rng(seed); fy = np.fft.fftfreq(h)[:, None] * h * ay; fx = np.fft.fftfreq(w)[None] * w * ax
    f = np.hypot(fx, fy); amp = np.where((f >= lo) & (f <= hi), 1 / np.maximum(f, 1e-6) ** beta, 0)
    n = np.fft.ifft2(np.fft.fft2(r.normal(size=(h, w))) * amp).real; return (n - n.mean()) / n.std()

def worley(h, w, cy, cx, seed, wx=0, wy=0):
    r = np.random.default_rng(seed); jx, jy, idn = r.random((cy, cx)), r.random((cy, cx)), r.random((cy, cx))
    Y, X = np.mgrid[0:h, 0:w]; X = X / w * cx + wx; Y = Y / h * cy + wy; ix, iy = np.floor(X).astype(int), np.floor(Y).astype(int)
    f1 = np.full((h, w), 9.0); f2 = f1.copy(); who = np.zeros((h, w))
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            a, b = (iy + dy) % cy, (ix + dx) % cx; d = np.hypot(ix + dx + jx[a, b] - X, iy + dy + jy[a, b] - Y)
            n = d < f1; f2 = np.where(n, f1, np.minimum(f2, d)); who = np.where(n, idn[a, b], who); f1 = np.where(n, d, f1)
    return f1, f2, who

def normal_map(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    return norm(np.dstack([-dx, -dy, np.ones_like(h)])) * 0.5 + 0.5

def mix(a, b, t): return np.asarray(a) + (np.asarray(b) - np.asarray(a)) * (t[..., None] if np.ndim(t) == 2 else t)

def tex_bark():
    S = 1024; wx, wy = fn(S, S, 1.6, 1) * 0.22, fn(S, S, 1.6, 2) * 0.22
    f1, f2, i1 = worley(S, S, 5, 9, 3, wx, wy); e1 = f2 - f1
    g1, g2, i2 = worley(S, S, 13, 21, 4, wx * 2, wy * 2); e2 = g2 - g1
    fine = fn(S, S, 0.9, 5, 1, 0.55, 6); mid = fn(S, S, 1.5, 6, 1, .4, 2)
    crack = smooth(0.0, 0.20, e1 + fine * 0.015); small = smooth(0.0, 0.16, e2 + fine * 0.02)
    h = crack * (0.55 + 0.18 * i1) + small * 0.16 * crack + mid * 0.035 + fine * 0.028
    c = mix((0.34, 0.27, 0.215), (0.50, 0.435, 0.37), np.clip(i1 * 0.7 + mid * 0.15 + 0.15, 0, 1)); c = mix(c, (0.40, 0.29, 0.20), smooth(0.5, 1.6, fn(S, S, 1.8, 7)) * 0.6)
    c = mix((0.13, 0.092, 0.07), c, crack * 0.85 + 0.15); c = mix(c * 0.68, c, small); c *= (1 + fine * 0.075)[..., None]
    lich = smooth(0.95, 1.5, fn(S, S, 1.5, 8, lo=2) + fine * 0.28) * crack; c = mix(c, mix((0.52, 0.56, 0.44), (0.66, 0.68, 0.58), smooth(-1, 1, fine)), lich * 0.75)
    gold = smooth(1.75, 2.1, fn(S, S, 1.3, 9, lo=3) + fine * 0.2) * crack; c = mix(c, (0.72, 0.55, 0.20), gold * 0.6)
    h += lich * 0.05; save_tex("bark_color", c); save_tex("bark_normal", normal_map(h, 5.5)); save_tex("bark_rough", np.dstack([np.clip(0.25 + h, 0, 1), 0.92 - 0.14 * crack + lich * .05, np.zeros_like(h)]))

def tex_leaf():
    H = W = 768; Y, X = np.mgrid[0:H, 0:W]; v = (Y + .5) / H; x = (X + .5) / W * 2 - 1; ax = np.abs(x); s = np.clip((v - .15) / .85, 0, 1)
    fine = fn(H, W, 0.9, 11, lo=8); soft = fn(H, W, 1.7, 12)
    phase = s * 25 - ax * 5; saw = 1 - (phase % 1); w = leaf_w(v) * (1 - 0.075 * saw * smooth(0.02, .15, s) + 0.006 * soft)
    blade = (ax < w) & (v > .15); stalk = ax < 0.026 + 0.02 * smooth(.10, .16, v); alpha = np.where(blade | (stalk & (v < .5)), 1.0, 0.0)
    # side veins sweep up and curve towards the tip
    vs = s - 0.40 * ax ** 0.85 + 0.12 * ax ** 2 + 0.035 * (x > 0) + soft * 0.003; k = 8.5; dv = np.abs(((vs * k) % 1) - .5) / k
    wid = 0.0062 * (1 - ax * 0.75); side = np.exp(-(dv / wid) ** 2) * (vs > 0.0) * (vs < .92); midr = np.exp(-(ax / (0.030 * (1.15 - s))) ** 2)
    g1, g2, _ = worley(H, W, 46, 46, 13); net = 1 - smooth(0, .22, g2 - g1); vein = np.clip(np.maximum(midr, side * .85), 0, 1)
    puff = np.clip(np.abs(((vs * k) % 1) - .5) * 2, 0, 1)
    c = mix((0.13, 0.27, 0.055), (0.24, 0.41, 0.09), np.clip(.45 + soft * .22 + (puff - .5) * .25, 0, 1)); c = mix(c, (0.46, 0.58, 0.24), vein * .72); c = mix(c, (0.28, 0.43, 0.13), net * .22)
    c *= (1 + fine * .045)[..., None]; edge = smooth(.13, .0, w - ax) * blade; c = mix(c, (0.34, 0.40, 0.10), edge * .35)
    spots = smooth(2.45, 2.7, fn(H, W, 1.1, 14, lo=6)); c = mix(c, (0.36, 0.22, 0.08), spots * .8); c = np.where((v < .155)[..., None], np.array([.42, .46, .20]), c)
    save_tex("leaf_color", np.dstack([c, alpha])); save_tex("leaf_normal", normal_map(puff * .55 - vein * .5 - net * .07 + fine * .015, 3.2))

def tex_apple():
    H, W = 768, 1536; Y, X = np.mgrid[0:H, 0:W]; t = (1 - (Y + .5) / H) * math.pi; a = (X + .5) / W * TAU
    D = np.dstack([np.sin(t) * np.cos(a), np.cos(t), np.sin(t) * np.sin(a)]).reshape(-1, 3)
    streak = fn(H, W, 0.8, 21, 1, 9, 5); streak2 = fn(H, W, 0.45, 22, 1, 16, 14); blot = fn(H, W, 1.9, 23, 1, 1.4); fine = fn(H, W, .6, 24, lo=20)
    dots = np.zeros(H * W); r_ = np.random.default_rng(25)
    for _ in range(750):
        q = norm(r_.normal(size=3)); q[1] = q[1] * .9 - .08; q = norm(q); ti, ai = math.acos(q[1]), math.atan2(q[2], q[0]) % TAU
        rad = r_.uniform(.008, .015); m = 3 * rad; y0, y1 = int((1 - (ti + m) / math.pi) * H), int((1 - (ti - m) / math.pi) * H) + 1; sx = m / max(math.sin(ti), .05); xs = np.arange(int((ai - sx) / TAU * W), int((ai + sx) / TAU * W) + 1)
        if len(xs) > W: continue
        yy = np.clip(np.arange(y0, y1), 0, H - 1); idx = (yy[:, None] * W + (xs % W)[None]).ravel(); dots[idx] = np.maximum(dots[idx], np.exp(-((1 - D[idx] @ q) * 2 / rad ** 2) * 1.3) * r_.uniform(.4, 1))
    dots = dots.reshape(H, W); sun = np.cos(a - 1.0); cav = smooth(.62, .20, t); bot = smooth(2.75, 3.05, t)
    red = np.clip(.86 + .30 * sun + .13 * streak + .07 * streak2 + .14 * blot - cav * .85 - bot * .55, 0, 1); red = smooth(.12, .85, red)
    base = mix((0.80, 0.70, 0.22), (0.66, 0.72, 0.24), np.clip(cav + .3 * blot, 0, 1)); flesh = mix((0.80, 0.16, 0.085), (0.56, 0.022, 0.035), np.clip(.55 + .28 * streak + .2 * sun, 0, 1))
    c = mix(base, flesh, red); c = mix(c, (0.93, 0.74, 0.46), dots * .62); rus = smooth(.40, .12, t + fine * .03 + streak2 * .02); c = mix(c, (0.50, 0.36, 0.15), rus * .85); c = mix(c, (0.22, 0.14, .06), smooth(2.98, 3.1, t) * .8); c *= (1 + fine * .012)[..., None]
    save_tex("apple_color", np.dstack([c, .24 + .10 * dots + .45 * rus + .03 * np.clip(blot, -1, 1)]))

def tex_wood():
    S = 512; ring = fn(S, S, 1.7, 31, 1.0, .07, .6); fine = fn(S, S, 1.0, 32, 1, .06, 4); f = np.sin(ring * 4) * .5 + .5; h = f * .5 + fine * .12
    c = mix((.33, .235, .155), (.56, .44, .31), np.clip(f * .7 + fine * .15 + .1, 0, 1)); c = mix(c, (.50, .485, .44), smooth(-.2, 1.6, fn(S, S, 1.6, 33)) * .6); crack = smooth(1.6, 2.4, -fine); c = mix(c, (.12, .08, .05), crack * .8)
    save_tex("plank_color", c); save_tex("plank_normal", normal_map(h - crack * .6, 2.2))

bpy.ops.wm.read_factory_settings(use_empty=True)
if WHAT in ("all", "tex"): tex_bark(); tex_leaf(); tex_apple(); tex_wood()
if WHAT in ("all", "mesh"): build_tree(); build_leaf(); build_apples(); build_grass(); build_ground(); build_sign()
print("DONE")
