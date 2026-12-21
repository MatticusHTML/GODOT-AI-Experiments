"""Shared helpers for the A/B test: smooth high-poly mesh building, materials, keyframed idle loops,
atlas baking (Cycles) and glTF export. Imported by build_ab.py (Blender 5.3, run headless).

Conventions (same as the game's other models): nose +Y, up +Z, glow parts keep their own materials,
FX_* meshes are engine flames, Engine_Glow* are engine discs, Muzzle_* / Core_* / EngineGlow* are empties.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix, Euler, Quaternion

scene = bpy.context.scene
TAU = math.tau


# ----------------------------------------------------------------------------------------------- basics
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import addon_utils
    addon_utils.enable("cycles", default_set=True)
    global scene
    scene = bpy.context.scene
    return scene


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hexcol(h, a=1.0):
    h = h.lstrip("#")
    return tuple(srgb_to_lin(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4)) + (a,)


def principled(m):
    return next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)


def make_mat(name, role, hex_, metal=0.1, rough=0.5, emit=0.0, emit_hex=None, alpha=1.0, double=False):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    b = principled(m)
    b.inputs["Base Color"].default_value = hexcol(hex_)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit > 0:
        b.inputs["Emission Color"].default_value = hexcol(emit_hex or hex_)
        b.inputs["Emission Strength"].default_value = emit
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
            try:
                setattr(m, attr, val)
            except Exception:
                pass
    m.use_backface_culling = not double
    m.diffuse_color = hexcol(hex_)
    m["role"] = role
    m["hex"] = hex_
    return m


def mats(prefix, table):
    """table: role -> (hex, metal, rough[, emit, emit_hex[, alpha[, double]]])"""
    out = {}
    for role, v in table.items():
        hex_, metal, rough = v[:3]
        emit = v[3] if len(v) > 3 else 0.0
        emit_hex = v[4] if len(v) > 4 else None
        alpha = v[5] if len(v) > 5 else 1.0
        double = v[6] if len(v) > 6 else False
        out[role] = make_mat(f"{prefix}_{role}", role, hex_, metal, rough, emit, emit_hex, alpha, double)
    return out


# ----------------------------------------------------------------------------------------------- curves
def catmull(pts, per=6):
    """Smooth a polyline through pts (Catmull-Rom), per = samples per span."""
    P = [Vector(p) for p in pts]
    if len(P) < 3:
        return P
    P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for k in range(per):
            t = k / per
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(P[-2])
    return out


def frames(path, up_hint=(0, 0, 1)):
    """Parallel-transport frames along a path: list of (tangent, normal, binormal)."""
    T = []
    for i in range(len(path)):
        a = path[max(0, i - 1)]
        b = path[min(len(path) - 1, i + 1)]
        T.append((b - a).normalized())
    up = Vector(up_hint)
    n = T[0].cross(up)
    if n.length < 1e-4:
        n = T[0].cross(Vector((1, 0, 0)))
    n = n.normalized()
    out = []
    for i, t in enumerate(T):
        if i > 0:
            n = (n - t * n.dot(t))
            if n.length < 1e-6:
                n = t.orthogonal()
            n = n.normalized()
        out.append((t, n, t.cross(n).normalized()))
    return out


def lerp(a, b, t):
    return a + (b - a) * t


def interp(stops, t):
    """stops: list of (t, value) sorted by t; linear interpolation."""
    if t <= stops[0][0]:
        return stops[0][1]
    for (t0, v0), (t1, v1) in zip(stops, stops[1:]):
        if t <= t1:
            k = (t - t0) / max(1e-9, t1 - t0)
            return v0 + (v1 - v0) * k
    return stops[-1][1]


# ----------------------------------------------------------------------------------------------- mesh builder
class MB:
    """Collects geometry in one bmesh; every face gets a material by role key."""

    def __init__(self, mat_dict):
        self.bm = bmesh.new()
        self.keys = list(mat_dict.keys())
        self.mats = list(mat_dict.values())

    def mi(self, key):
        return self.keys.index(key)

    def _faces_of(self, verts):
        fs = set()
        for v in verts:
            fs.update(v.link_faces)
        return fs

    def mark(self, verts, key, smooth=True):
        for f in self._faces_of(verts):
            f.material_index = self.mi(key)
            f.smooth = smooth

    def new_verts_since(self, before):
        return [v for v in self.bm.verts if v not in before]

    def snapshot(self):
        return set(self.bm.verts)

    def transform_since(self, before, matrix):
        for v in self.new_verts_since(before):
            v.co = matrix @ v.co

    # rings: list of lists of Vector (same count). key_fn(i) -> key for the band between ring i and i+1.
    def loft(self, rings, key, key_fn=None, cap0=True, cap1=True, cap_key=None, closed=True, smooth=True):
        bm = self.bm
        R = [[bm.verts.new(p) for p in ring] for ring in rings]
        n = len(rings[0])
        faces = []
        span = n if closed else n - 1
        two = bool(key_fn) and key_fn.__code__.co_argcount >= 2
        for i in range(len(R) - 1):
            k = key_fn(i) if (key_fn and not two) else key
            for j in range(span):
                a, b = R[i][j], R[i][(j + 1) % n]
                c, d = R[i + 1][(j + 1) % n], R[i + 1][j]
                kk = key_fn(i, j) if two else k
                f = bm.faces.new((a, b, c, d))
                f.material_index = self.mi(kk)
                f.smooth = smooth
                faces.append(f)
        ck = cap_key or key
        for ring, do in ((R[0], cap0), (R[-1], cap1)):
            if not do:
                continue
            c = sum((v.co for v in ring), Vector()) / len(ring)
            cv = bm.verts.new(c)
            for j in range(len(ring)):
                f = bm.faces.new((ring[j], ring[(j + 1) % len(ring)], cv))
                f.material_index = self.mi(ck)
                f.smooth = smooth
        return R

    def tube(self, pts, radii, key, n=12, per=6, cap0=True, cap1=True, key_fn=None, squash=(1.0, 1.0),
             tip=False, up=(0, 0, 1), ring_mod=None, smooth=True):
        """Sweep a circle along a smooth path through pts. radii: list of (t, r) stops or a number.
        tip=True ends in a point (horns, claws). ring_mod(t, angle) -> radius multiplier (ridges)."""
        path = catmull(pts, per) if len(pts) > 2 else [Vector(p) for p in pts]
        if len(path) == 2:
            path = [lerp(Vector(path[0]), Vector(path[1]), k / 6) for k in range(7)]
        L = [0.0]
        for a, b in zip(path, path[1:]):
            L.append(L[-1] + (b - a).length)
        total = L[-1] or 1.0
        fr = frames(path, up)
        rings = []
        for i, (p, (t, nn, bb)) in enumerate(zip(path, fr)):
            u = L[i] / total
            r = radii if isinstance(radii, (int, float)) else interp(radii, u)
            if tip and i == len(path) - 1:
                r = 0.0
            ring = []
            for j in range(n):
                a = TAU * j / n
                rm = ring_mod(u, a) if ring_mod else 1.0
                ring.append(p + nn * (math.cos(a) * r * squash[0] * rm) + bb * (math.sin(a) * r * squash[1] * rm))
            rings.append(ring)
        if tip:
            R = self.loft(rings[:-1], key, key_fn=key_fn, cap0=cap0, cap1=False, smooth=smooth)
            tv = self.bm.verts.new(path[-1])
            last = R[-1]
            kk = key
            for j in range(n):
                f = self.bm.faces.new((last[j], last[(j + 1) % n], tv))
                f.material_index = self.mi(kk)
                f.smooth = smooth
            return R
        return self.loft(rings, key, key_fn=key_fn, cap0=cap0, cap1=cap1, smooth=smooth)

    def sphere(self, c, r, key, seg=24, rings=12, rot=None, smooth=True):
        """Ellipsoid: r is a number or (rx, ry, rz)."""
        rr = (r, r, r) if isinstance(r, (int, float)) else r
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=rings, radius=1.0)
        vs = res["verts"]
        M = Matrix.Translation(c)
        if rot:
            M = M @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
        M = M @ Matrix.Diagonal((rr[0], rr[1], rr[2], 1.0))
        for v in vs:
            v.co = M @ v.co
        self.mark(vs, key, smooth)
        return vs

    def torus(self, c, R, r, key, seg=48, sides=12, axis="Y", sec=None, key_fn=None, smooth=True, arc=(0.0, 360.0)):
        """Ring around an axis. sec(u, a) -> (dr, dz) offsets for a custom section (optional)."""
        rings = []
        full = abs(arc[1] - arc[0]) >= 359.9
        cnt = seg if full else seg + 1
        for i in range(cnt):
            u = math.radians(arc[0] + (arc[1] - arc[0]) * i / seg)
            ring = []
            for j in range(sides):
                a = TAU * j / sides
                rad = R + r * math.cos(a)
                z = r * math.sin(a)
                if sec:
                    rad, z = sec(u, a, R, r)
                ring.append(Vector((math.cos(u) * rad, math.sin(u) * rad, z)))
            rings.append(ring)
        if full:
            rings.append(rings[0])
        before = self.snapshot()
        bm = self.bm
        V = [[bm.verts.new(p) for p in ring] for ring in (rings[:-1] if full else rings)]
        nR = len(V)
        for i in range(nR if full else nR - 1):
            A, B = V[i], V[(i + 1) % nR]
            for j in range(sides):
                f = bm.faces.new((A[j], A[(j + 1) % sides], B[(j + 1) % sides], B[j]))
                f.material_index = self.mi(key_fn(i, j) if key_fn else key)
                f.smooth = smooth
        rotm = {"Z": Matrix(), "Y": Matrix.Rotation(math.radians(90), 4, "X"), "X": Matrix.Rotation(math.radians(90), 4, "Y")}[axis]
        self.transform_since(before, Matrix.Translation(c) @ rotm)

    def cyl(self, a, b, r1, r2=None, key="mech", seg=16, cap=True, smooth=False):
        a, b = Vector(a), Vector(b)
        r2 = r1 if r2 is None else r2
        return self.tube([a, b], [(0, r1), (1, r2)], key, n=seg, per=1, cap0=cap, cap1=cap, smooth=smooth)

    def box(self, c, size, key, rot=(0, 0, 0), bevel=0.0, smooth=False):
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        bmesh.ops.scale(tmp, vec=size, verts=tmp.verts)
        if bevel > 0:
            bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=bevel, segments=2, profile=0.5, affect="EDGES")
        M = Matrix.Translation(c) @ Euler([math.radians(x) for x in rot]).to_matrix().to_4x4()
        vmap = {}
        for v in tmp.verts:
            vmap[v] = self.bm.verts.new(M @ v.co)
        for f in tmp.faces:
            nf = self.bm.faces.new([vmap[v] for v in f.verts])
            nf.material_index = self.mi(key)
            nf.smooth = smooth
        tmp.free()
        return list(vmap.values())

    def grid(self, nu, nv, fn, key, smooth=True, uv=True):
        """A grid surface: fn(u, v) -> Vector, u,v in [0,1]. Planar UVs (u, v) are stored for wings."""
        bm = self.bm
        V = [[bm.verts.new(fn(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
        faces = []
        for i in range(nu):
            for j in range(nv):
                f = bm.faces.new((V[i][j], V[i + 1][j], V[i + 1][j + 1], V[i][j + 1]))
                f.material_index = self.mi(key)
                f.smooth = smooth
                faces.append((f, (i, j)))
        if uv:
            lay = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
            for f, (i, j) in faces:
                for loop in f.loops:
                    for (ii, jj) in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                        if loop.vert is V[ii][jj]:
                            loop[lay].uv = (ii / nu, jj / nv)
        return V

    def mirror_x(self, since=None):
        """Mirror geometry (all, or added since a snapshot) across X and flip the copies' faces."""
        verts = list(self.bm.verts) if since is None else self.new_verts_since(since)
        faces = list(self._faces_of(verts))
        res = bmesh.ops.duplicate(self.bm, geom=verts + faces + list({e for f in faces for e in f.edges}))
        nv = [g for g in res["geom"] if isinstance(g, bmesh.types.BMVert)]
        nf = [g for g in res["geom"] if isinstance(g, bmesh.types.BMFace)]
        for v in nv:
            v.co.x = -v.co.x
        bmesh.ops.reverse_faces(self.bm, faces=nf, flip_multires=False)
        uv = self.bm.loops.layers.uv.get("UVMap")
        if uv:   # keep planar UVs readable: they are mirrored with the geometry
            pass

    def obj(self, name, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), subsurf=0, sharp=None, keep_normals=False):
        bm = self.bm
        if not keep_normals:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        scene.collection.objects.link(ob)
        if parent:
            ob.parent = parent
        ob.location = loc
        ob.rotation_euler = [math.radians(a) for a in rot]
        if subsurf:
            mod = ob.modifiers.new("Sub", "SUBSURF")
            mod.levels = subsurf
            mod.render_levels = subsurf
            dg = bpy.context.evaluated_depsgraph_get()
            me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
            ob.modifiers.clear()
            old = ob.data
            ob.data = me2
            me2.name = name
            bpy.data.meshes.remove(old)
        if sharp is not None:
            try:
                ob.data.set_sharp_from_angle(angle=math.radians(sharp))
            except Exception:
                pass
        # drop material slots nothing uses (keeps the export clean)
        used = {p.material_index for p in ob.data.polygons}
        for i in range(len(ob.data.materials) - 1, -1, -1):
            if i not in used:
                ob.data.materials.pop(index=i)      # Blender shifts the face indices above i itself
        return ob


def empty(name, loc=(0, 0, 0), parent=None, size=0.2, rot=(0, 0, 0)):
    ob = bpy.data.objects.new(name, None)
    ob.empty_display_size = size
    scene.collection.objects.link(ob)
    if parent:
        ob.parent = parent
    ob.location = loc
    ob.rotation_euler = [math.radians(a) for a in rot]
    return ob


def ring_pts(c, rx, rz, n=32, mod=None):
    """Ellipse ring in the XZ plane at y = c[1], centered on (c[0], c[2]). mod(a) -> radius multiplier."""
    out = []
    for j in range(n):
        a = TAU * j / n
        m = mod(a) if mod else 1.0
        out.append(Vector((c[0] + math.cos(a) * rx * m, c[1], c[2] + math.sin(a) * rz * m)))
    return out


# ----------------------------------------------------------------------------------------------- animation
class Anim:
    """Keyframed idle loop. Each track: obj, fn(phase 0..1) -> dict(loc=, rot=(deg xyz), scale=)."""

    def __init__(self, frames=96, fps=24):
        self.frames = frames
        self.fps = fps
        self.tracks = []

    def add(self, obj, fn):
        base = {"loc": Vector(obj.location), "rot": Vector(obj.rotation_euler), "scale": Vector(obj.scale)}
        self.tracks.append((obj, fn, base))

    def bake(self, step=1):
        scene.render.fps = self.fps
        scene.frame_start = 0
        scene.frame_end = self.frames
        for obj, fn, base in self.tracks:
            for f in range(0, self.frames + 1, step):
                p = (f % self.frames) / self.frames
                d = fn(p)
                if "loc" in d:
                    obj.location = base["loc"] + Vector(d["loc"])
                    obj.keyframe_insert("location", frame=f)
                if "rot" in d:
                    obj.rotation_euler = base["rot"] + Vector([math.radians(a) for a in d["rot"]])
                    obj.keyframe_insert("rotation_euler", frame=f)
                if "quat" in d:
                    obj.rotation_mode = "QUATERNION"
                    obj.rotation_quaternion = d["quat"]
                    obj.keyframe_insert("rotation_quaternion", frame=f)
                if "scale" in d:
                    s = d["scale"]
                    s = Vector((s, s, s)) if isinstance(s, (int, float)) else Vector(s)
                    obj.scale = Vector((base["scale"].x * s.x, base["scale"].y * s.y, base["scale"].z * s.z))
                    obj.keyframe_insert("scale", frame=f)
        scene.frame_set(0)


def rest_pose(anim):
    """Put every animated object back at its base transform (for baking)."""
    scene.frame_set(0)


# ----------------------------------------------------------------------------------------------- baking
def setup_cycles(samples=12):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = samples
    dev = "CPU"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        for kind in ("OPTIX", "CUDA"):
            try:
                prefs.compute_device_type = kind
                prefs.get_devices()
                gpus = [d for d in prefs.devices if d.type == kind]
                if gpus:
                    for d in prefs.devices:
                        d.use = d.type == kind
                    dev = "GPU"
                    break
            except Exception:
                continue
    except Exception:
        pass
    sc.cycles.device = dev
    print("BAKE DEVICE", dev)


def unwrap(objs, roles, margin=0.004):
    """Smart-UV the faces whose material role is in roles, packing every object into one atlas."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    for o in objs:
        bm = bmesh.from_edit_mesh(o.data)
        if not bm.loops.layers.uv:
            bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            m = o.material_slots[f.material_index].material
            f.select = bool(m) and m.get("role") in roles
        bmesh.update_edit_mesh(o.data)
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=margin, area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=True)
    bpy.ops.object.mode_set(mode="OBJECT")


def bake_maps(objs, roles, tag, size, style_fn, outdir, want_emit=True, samples=12):
    """style_fn(material, role) -> dict(color, rough, metal, normal, emit) node sockets (emit may be None).
    Bakes every face with a role in `roles` into one atlas, returns {name: image path}."""
    setup_cycles(samples)
    used = []
    for o in objs:
        for s in o.material_slots:
            if s.material and s.material not in used:
                used.append(s.material)
    outs = {}
    for m in used:
        if m.get("role") in roles:
            outs[m.name] = style_fn(m, m["role"])
    dummy = bpy.data.images.new(f"{tag}_dummy", 16, 16)
    imgs = {
        "color": bpy.data.images.new(f"{tag}_color", size, size, alpha=False),
        "rough": bpy.data.images.new(f"{tag}_rough", size, size, alpha=False, is_data=True),
        "metal": bpy.data.images.new(f"{tag}_metal", size, size, alpha=False, is_data=True),
        "normal": bpy.data.images.new(f"{tag}_normal", size, size, alpha=False, is_data=True),
    }
    has_emit = want_emit and any(o.get("emit") is not None for o in outs.values())
    if has_emit:
        imgs["emit"] = bpy.data.images.new(f"{tag}_emit", size, size, alpha=False)

    def wire(field):
        for m in used:
            nt = m.node_tree
            node = nt.nodes.get("BAKE_TARGET") or nt.nodes.new("ShaderNodeTexImage")
            node.name = "BAKE_TARGET"
            node.image = imgs[field] if m.name in outs else dummy
            nt.nodes.active = node
            if m.name not in outs:
                continue
            b = principled(m)
            o = outs[m.name]
            for key in ("Base Color", "Roughness", "Normal", "Emission Color", "Metallic"):
                for l in list(b.inputs[key].links):
                    nt.links.remove(l)
            b.inputs["Emission Strength"].default_value = 0.0
            if field == "color":
                nt.links.new(o["color"], b.inputs["Base Color"])
            elif field == "rough":
                nt.links.new(o["rough"], b.inputs["Roughness"])
            elif field == "metal":
                nt.links.new(o["metal"], b.inputs["Emission Color"])
                b.inputs["Emission Strength"].default_value = 1.0
            elif field == "normal":
                nt.links.new(o["normal"], b.inputs["Normal"])
            elif field == "emit":
                if o.get("emit") is not None:
                    nt.links.new(o["emit"], b.inputs["Emission Color"])
                    b.inputs["Emission Strength"].default_value = 1.0
                else:
                    b.inputs["Emission Color"].default_value = (0, 0, 0, 1)
                    b.inputs["Emission Strength"].default_value = 1.0

    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    sc = bpy.context.scene
    sc.render.bake.margin = 8
    sc.render.bake.target = "IMAGE_TEXTURES"
    for field, kind in (("color", "DIFFUSE"), ("rough", "ROUGHNESS"), ("metal", "EMIT"), ("normal", "NORMAL"),
                        ("emit", "EMIT")):
        if field not in imgs:
            continue
        wire(field)
        if kind == "DIFFUSE":
            sc.render.bake.use_pass_direct = False
            sc.render.bake.use_pass_indirect = False
            sc.render.bake.use_pass_color = True
        print("BAKING", tag, field)
        bpy.ops.object.bake(type=kind)
    paths = {}
    os.makedirs(outdir, exist_ok=True)
    for k, img in imgs.items():
        p = os.path.join(outdir, f"{tag}_{k}.png")
        img.filepath_raw = p
        img.file_format = "PNG"
        img.save()
        img.source = "FILE"
        img.reload()
        paths[k] = p
    return imgs, paths


def textured_material(name, imgs, emit_strength=3.0, alpha_img=None, double=False):
    pm = bpy.data.materials.new(name)
    try:
        pm.use_nodes = True
    except Exception:
        pass
    nt = pm.node_tree
    b = principled(pm)

    def tex(img, cs):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        img.colorspace_settings.name = cs
        return n

    c = tex(imgs["color"], "sRGB")
    nt.links.new(c.outputs["Color"], b.inputs["Base Color"])
    if alpha_img is not None:
        nt.links.new(c.outputs["Alpha"], b.inputs["Alpha"])
        for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
            try:
                setattr(pm, attr, val)
            except Exception:
                pass
    if "rough" in imgs:
        nt.links.new(tex(imgs["rough"], "Non-Color").outputs["Color"], b.inputs["Roughness"])
    if "metal" in imgs:
        nt.links.new(tex(imgs["metal"], "Non-Color").outputs["Color"], b.inputs["Metallic"])
    if "normal" in imgs:
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tex(imgs["normal"], "Non-Color").outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    if "emit" in imgs:
        nt.links.new(tex(imgs["emit"], "sRGB").outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = emit_strength
    pm.use_backface_culling = not double
    return pm


def swap_materials(objs, mapping):
    """mapping: role -> final material. Slots whose role is mapped get the final material."""
    for o in objs:
        for s in o.material_slots:
            m = s.material
            if m and m.get("role") in mapping:
                s.material = mapping[m["role"]]


def export_glb(path, root, image_format="WEBP", animations=True):
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for o in root.children_recursive:
        o.select_set(True)
    kw = dict(filepath=path, export_format="GLB", use_selection=True, export_apply=False, export_cameras=False,
              export_lights=False, export_yup=True, export_tangents=True, export_image_format=image_format,
              export_animations=animations)
    if animations:
        kw.update(export_animation_mode="SCENE", export_force_sampling=True, export_frame_range=True,
                  export_anim_single_armature=False, export_anim_scene_split_object=False)
    try:
        kw["export_image_quality"] = 88
        bpy.ops.export_scene.gltf(**kw)
    except TypeError:
        kw.pop("export_image_quality", None)
        bpy.ops.export_scene.gltf(**kw)
    print("EXPORTED", path, os.path.getsize(path))


def count_tris(objs):
    t = 0
    for o in objs:
        if o.type == "MESH":
            for p in o.data.polygons:
                t += len(p.vertices) - 2
    return t


# ----------------------------------------------------------------------------------------------- shader nodes
class G:
    """Builds shader nodes in one material with short calls (shared by the A and B paints)."""

    def __init__(self, m, coord="Object"):
        self.nt = m.node_tree
        self.N = self.nt.nodes
        self.tc = self.N.new("ShaderNodeTexCoord")
        self.pos = self.tc.outputs[coord]
        self.uv = self.tc.outputs["UV"]
        self.nrm = self.tc.outputs["Normal"]

    def link(self, a, b):
        self.nt.links.new(a, b)

    def val(self, v):
        n = self.N.new("ShaderNodeValue")
        n.outputs[0].default_value = v
        return n.outputs[0]

    def rgb(self, c):
        n = self.N.new("ShaderNodeRGB")
        n.outputs[0].default_value = c if len(c) == 4 else (*c, 1.0)
        return n.outputs[0]

    def math(self, op, a, b=None, c=None, clamp=False):
        n = self.N.new("ShaderNodeMath")
        n.operation = op
        n.use_clamp = clamp
        for i, x in enumerate((a, b, c)):
            if x is None:
                continue
            if isinstance(x, (int, float)):
                n.inputs[i].default_value = x
            else:
                self.link(x, n.inputs[i])
        return n.outputs[0]

    def vmath(self, op, a, b=None, scale=None):
        n = self.N.new("ShaderNodeVectorMath")
        n.operation = op
        for i, x in enumerate((a, b)):
            if x is None:
                continue
            if isinstance(x, (tuple, list)):
                n.inputs[i].default_value = x
            else:
                self.link(x, n.inputs[i])
        if scale is not None:
            if isinstance(scale, (int, float)):
                n.inputs[3].default_value = scale
            else:
                self.link(scale, n.inputs[3])
        return n.outputs[1] if op in ("DOT_PRODUCT", "DISTANCE", "LENGTH") else n.outputs[0]

    def mix(self, fac, a, b, blend="MIX", clamp=True):
        n = self.N.new("ShaderNodeMix")
        n.data_type = "RGBA"
        n.blend_type = blend
        n.clamp_result = clamp
        for key, x in (("Factor", fac), ("A", a), ("B", b)):
            if isinstance(x, (int, float)):
                n.inputs[key].default_value = x
            elif isinstance(x, tuple):
                n.inputs[key].default_value = x if len(x) == 4 else (x[0], x[1], x[2], 1.0)
            else:
                self.link(x, n.inputs[key])
        return n.outputs["Result"]

    def ramp(self, fac, stops, interp="LINEAR"):
        n = self.N.new("ShaderNodeValToRGB")
        n.color_ramp.interpolation = interp
        el = n.color_ramp.elements
        while len(el) < len(stops):
            el.new(0.5)
        for e, (p, c) in zip(el, stops):
            e.position = p
            e.color = c if isinstance(c, tuple) and len(c) == 4 else ((*c, 1.0) if isinstance(c, tuple) else (c, c, c, 1.0))
        self.link(fac, n.inputs[0])
        return n.outputs["Color"]

    def bw(self, col):
        n = self.N.new("ShaderNodeRGBToBW")
        self.link(col, n.inputs[0])
        return n.outputs[0]

    def noise(self, scale, detail=6.0, rough=0.6, seed=0.0, vec=None, dist=0.0):
        n = self.N.new("ShaderNodeTexNoise")
        try:
            n.noise_dimensions = "4D"
        except Exception:
            pass
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        if "Distortion" in n.inputs:
            n.inputs["Distortion"].default_value = dist
        if "W" in n.inputs:
            n.inputs["W"].default_value = seed
        self.link(vec or self.pos, n.inputs["Vector"])
        return n.outputs["Fac"]

    def voronoi(self, scale, feature="DISTANCE_TO_EDGE", randomness=1.0, vec=None, dims="3D"):
        n = self.N.new("ShaderNodeTexVoronoi")
        n.voronoi_dimensions = dims
        n.feature = feature
        n.inputs["Scale"].default_value = scale
        n.inputs["Randomness"].default_value = randomness
        self.link(vec or self.pos, n.inputs["Vector"])
        return n

    def wave(self, scale, kind="RINGS", direction="Z", distortion=0.0, vec=None, profile="SIN"):
        n = self.N.new("ShaderNodeTexWave")
        n.wave_type = kind
        if kind == "RINGS":
            n.rings_direction = direction
        else:
            n.bands_direction = direction
        n.wave_profile = profile
        n.inputs["Scale"].default_value = scale
        n.inputs["Distortion"].default_value = distortion
        self.link(vec or self.pos, n.inputs["Vector"])
        return n.outputs["Fac"]

    def ao(self, distance=0.35, dark=0.45, samples=16):
        n = self.N.new("ShaderNodeAmbientOcclusion")
        n.inputs["Distance"].default_value = distance
        n.samples = samples
        return self.ramp(n.outputs["AO"], [(0.0, dark), (0.9, 1.0)])

    def bump(self, height, strength, distance, normal=None):
        n = self.N.new("ShaderNodeBump")
        n.inputs["Strength"].default_value = strength
        n.inputs["Distance"].default_value = distance
        self.link(height, n.inputs["Height"])
        if normal is not None:
            self.link(normal, n.inputs["Normal"])
        return n.outputs["Normal"]

    def image(self, path, scale=1.0, cs="sRGB", box=True, blend=0.25, vec=None):
        """An image projected on all three axes (box mapping) at `scale` repeats per meter."""
        img = bpy.data.images.load(path, check_existing=True)
        img.colorspace_settings.name = cs
        n = self.N.new("ShaderNodeTexImage")
        n.image = img
        n.extension = "REPEAT"
        if box:
            n.projection = "BOX"
            n.projection_blend = blend
        v = self.vmath("SCALE", vec or self.pos, scale=scale)
        self.link(v, n.inputs["Vector"])
        return n

    def triplanar_brick(self, width, height, mortar, tint):
        """Brick panels projected along each axis and blended by the surface direction (from paint_ships.py).
        Returns (panel tint color ~1 on panels, seam mask 1 in seams)."""
        sep = self.N.new("ShaderNodeSeparateXYZ")
        self.link(self.pos, sep.inputs[0])
        an = self.N.new("ShaderNodeVectorMath")
        an.operation = "ABSOLUTE"
        self.link(self.nrm, an.inputs[0])
        sn = self.N.new("ShaderNodeSeparateXYZ")
        self.link(an.outputs[0], sn.inputs[0])
        px, py, pz = sep.outputs
        w = [self.math("POWER", sn.outputs[i], 4.0) for i in range(3)]
        total = self.math("ADD", self.math("ADD", w[0], w[1]), w[2])
        cols, facs = [], []
        for u, v in ((py, pz), (px, pz), (px, py)):
            comb = self.N.new("ShaderNodeCombineXYZ")
            self.link(u, comb.inputs[0])
            self.link(v, comb.inputs[1])
            br = self.N.new("ShaderNodeTexBrick")
            br.inputs["Scale"].default_value = 1.0
            br.inputs["Mortar Size"].default_value = mortar
            br.inputs["Mortar Smooth"].default_value = 0.35
            br.inputs["Brick Width"].default_value = width
            br.inputs["Row Height"].default_value = height
            br.inputs["Color1"].default_value = (1, 1, 1, 1)
            c2 = 1.0 - 0.3 * tint
            br.inputs["Color2"].default_value = (c2, c2, c2 + 0.02, 1)
            br.inputs["Mortar"].default_value = (0, 0, 0, 1)
            br.offset = 0.37
            br.offset_frequency = 3
            br.squash = 0.55
            br.squash_frequency = 2
            self.link(comb.outputs[0], br.inputs["Vector"])
            cols.append(br.outputs["Color"])
            facs.append(br.outputs["Fac"])
        color = None
        for cs, ws in zip(cols, w):
            sc = self.N.new("ShaderNodeVectorMath")
            sc.operation = "SCALE"
            self.link(cs, sc.inputs[0])
            self.link(ws, sc.inputs[3])
            if color is None:
                color = sc.outputs[0]
            else:
                ad = self.N.new("ShaderNodeVectorMath")
                ad.operation = "ADD"
                self.link(color, ad.inputs[0])
                self.link(sc.outputs[0], ad.inputs[1])
                color = ad.outputs[0]
        norm = self.N.new("ShaderNodeVectorMath")
        norm.operation = "SCALE"
        self.link(color, norm.inputs[0])
        self.link(self.math("DIVIDE", 1.0, total), norm.inputs[3])
        seam = None
        for fs, ws in zip(facs, w):
            t = self.math("MULTIPLY", fs, ws)
            seam = t if seam is None else self.math("ADD", seam, t)
        seam = self.math("DIVIDE", seam, total)
        return norm.outputs[0], seam
