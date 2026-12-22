"""Mesh kit for the level overhaul: collects quads in Godot space (y up, -z ahead, meters), sorted by material and by chunk,
and writes a .glb through Blender. Each vertex can carry UV (meters), UV2 (room size for windows) and a color.

A breakable building is exported as one mesh called "Whole" plus one mesh per chunk ("C_x_y_z"). Chunks also carry "core"
pieces (floor slabs, columns, inner walls) that only show once the building breaks open.
"""
import bpy, math, os, random
import numpy as np
from mathutils import Vector

MATS = {}


def mat(name):
    if name not in MATS:
        m = bpy.data.materials.new(name)
        MATS[name] = m
    return MATS[name]


class Kit:
    def __init__(self, seed=1):
        self.q = []            # (4 or 3 points, material, uvs, uv2, color, chunk or None, core)
        self.r = random.Random(seed)
        self.cell = None       # function(point) -> chunk key
        self.warp = None       # function(point) -> point
        self.core = False

    # ---------------------------------------------------------------- primitives
    def quad(self, a, b, c, d, m, uv=None, uv2=(0, 0), col=(1, 1, 1, 1), at=None):
        """a b c d go round counter-clockwise seen from outside. Without uv, meters along the edges are used."""
        if uv is None:
            w = math.dist(a, b); h = math.dist(b, c)
            uv = ((0, 0), (w, 0), (w, h), (0, h))
        cen = at or tuple(sum(p[i] for p in (a, b, c, d)) / 4 for i in range(3))
        key = self.cell(cen) if self.cell else None
        pts = (a, b, c, d)
        if self.warp:
            pts = tuple(self.warp(p) for p in pts)
        self.q.append((pts, m, uv, uv2, col, key, self.core))

    def box(self, x0, y0, z0, x1, y1, z1, m, top=None, col=(1, 1, 1, 1), bottom=True, at=None):
        t = top or m
        if at is None and self.cell:
            at = None
        self.quad((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), m, ((x0, y0), (x1, y0), (x1, y1), (x0, y1)), col=col, at=at)
        self.quad((x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0), m, ((x1, y0), (x0, y0), (x0, y1), (x1, y1)), col=col, at=at)
        self.quad((x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1), m, ((z1, y0), (z0, y0), (z0, y1), (z1, y1)), col=col, at=at)
        self.quad((x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0), m, ((z0, y0), (z1, y0), (z1, y1), (z0, y1)), col=col, at=at)
        self.quad((x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0), t, ((x0, z1), (x1, z1), (x1, z0), (x0, z0)), col=col, at=at)
        if bottom:
            self.quad((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), m, ((x0, z0), (x1, z0), (x1, z1), (x0, z1)), col=col, at=at)

    def cyl(self, x, y0, z, y1, r0, r1, m, seg=16, cap=True, col=(1, 1, 1, 1), at=None):
        P = [(math.cos(2 * math.pi * i / seg), math.sin(2 * math.pi * i / seg)) for i in range(seg + 1)]
        for i in range(seg):
            a, b = P[i + 1], P[i]
            self.quad((x + a[0] * r0, y0, z + a[1] * r0), (x + b[0] * r0, y0, z + b[1] * r0), (x + b[0] * r1, y1, z + b[1] * r1),
                      (x + a[0] * r1, y1, z + a[1] * r1), m, ((i * r0 * .4, y0), ((i + 1) * r0 * .4, y0), ((i + 1) * r0 * .4, y1), (i * r0 * .4, y1)), col=col, at=at)
            if cap and r1 > 0.01:
                self.quad((x, y1, z), (x + a[0] * r1, y1, z + a[1] * r1), (x + b[0] * r1, y1, z + b[1] * r1), (x, y1, z), m, col=col, at=at,
                          uv=((0, 0), (a[0] * r1, a[1] * r1), (b[0] * r1, b[1] * r1), (0, 0)))

    def tube(self, p0, p1, r, m, seg=8, r2=None, col=(1, 1, 1, 1), cap=False, at=None):
        """A pipe between any two points."""
        a, b = Vector(p0), Vector(p1)
        d = (b - a)
        L = d.length
        if L < 1e-5:
            return
        d /= L
        s = d.cross(Vector((0, 1, 0)) if abs(d.y) < 0.95 else Vector((1, 0, 0))).normalized()
        t = s.cross(d)
        r2 = r if r2 is None else r2
        for i in range(seg):
            q0, q1 = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
            v0 = s * math.cos(q0) + t * math.sin(q0)
            v1 = s * math.cos(q1) + t * math.sin(q1)
            self.quad(tuple(a + v1 * r), tuple(a + v0 * r), tuple(b + v0 * r2), tuple(b + v1 * r2), m,
                      ((q1 * r, 0), (q0 * r, 0), (q0 * r, L), (q1 * r, L)), col=col, at=at)
            if cap:
                self.quad(tuple(b), tuple(b + v1 * r2), tuple(b + v0 * r2), tuple(b), m, col=col, at=at)
                self.quad(tuple(a), tuple(a + v0 * r), tuple(a + v1 * r), tuple(a), m, col=col, at=at)

    def poly(self, pts, m, up=True, scale=1.0, col=(1, 1, 1, 1), at=None):
        """A flat convex polygon (roofs, floors), fanned from its middle. pts run counter-clockwise seen from above."""
        n = len(pts)
        cx, cy, cz = (sum(p[i] for p in pts) / n for i in range(3))
        for i in range(n):
            a, b = pts[i], pts[(i + 1) % n]
            if not up:
                a, b = b, a
            self.quad((cx, cy, cz), a, b, (cx, cy, cz), m, ((cx, cz), (a[0], a[2]), (b[0], b[2]), (cx, cz)), col=col, at=at)

    def lathe(self, x, z, prof, m, seg=24, col=(1, 1, 1, 1), a0=0.0, a1=2 * math.pi, flip=False):
        """Spin a profile [(radius, height)...] around the vertical axis. A point may carry its own material: (r, y, material)."""
        for k in range(len(prof) - 1):
            r0, y0 = prof[k][:2]; r1, y1 = prof[k + 1][:2]
            mm = prof[k][2] if len(prof[k]) > 2 else m
            for i in range(seg):
                p, q = a0 + (a1 - a0) * i / seg, a0 + (a1 - a0) * (i + 1) / seg
                f = lambda r, y, t: (x + math.cos(t) * r, y, z - math.sin(t) * r)
                A, B, C, D = f(r0, y0, p), f(r0, y0, q), f(r1, y1, q), f(r1, y1, p)
                if flip:
                    A, B, C, D = B, A, D, C
                self.quad(A, B, C, D, mm, ((p * r0, y0), (q * r0, y0), (q * r1, y1), (p * r1, y1)), col=col)

    # ---------------------------------------------------------------- output
    def _mesh(self, name, quads, origin=(0, 0, 0), smooth=False):
        me = bpy.data.meshes.new(name)
        verts, faces, uvs, uv2, cols, mi, names = [], [], [], [], [], [], []
        for pts, m, uv, u2, col, key, core in quads:
            i = len(verts)
            # drop a repeated corner, so triangles stay triangles
            keep = [k for k in range(4) if not any(math.dist(pts[k], pts[j]) < 1e-4 for j in range(k))]
            if len(keep) < 3:
                continue
            for k in keep:
                p = pts[k]
                verts.append((p[0] - origin[0], -(p[2] - origin[2]), p[1] - origin[1]))
                uvs.append((uv[k][0], uv[k][1]))
                uv2.append(u2[k] if isinstance(u2[0], (tuple, list)) else u2)
                cols.append(col[k] if isinstance(col[0], (tuple, list)) else col)
            faces.append(tuple(range(i, i + len(keep))))
            if m not in names:
                names.append(m)
            mi.append(names.index(m))
        me.from_pydata(verts, [], faces)
        for n in names:
            me.materials.append(mat(n))
        me.polygons.foreach_set("material_index", mi)
        l1 = me.uv_layers.new(name="UVMap"); l1.data.foreach_set("uv", np.array(uvs, np.float32).ravel())
        l2 = me.uv_layers.new(name="UV2"); l2.data.foreach_set("uv", np.array(uv2, np.float32).ravel())
        ca = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER"); ca.data.foreach_set("color", np.array(cols, np.float32).ravel())
        me.color_attributes.active_color = ca
        me.update()
        if smooth:
            import bmesh
            bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.002); bm.to_mesh(me); bm.free()
            me.shade_smooth()
            me.set_sharp_from_angle(angle=math.radians(38))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob

    def export(self, path, chunks=True, smooth=False):
        clear()
        whole = [q for q in self.q if not q[6]]
        o = self._mesh("Whole", whole, smooth=smooth)
        n = len(o.data.polygons)
        keys = sorted({q[5] for q in self.q if q[5] is not None}) if chunks else []
        for k in keys:
            self._mesh("C_%d_%d_%d" % k, [q for q in self.q if q[5] == k], smooth=False)
        save_glb(path)
        print("STATS %s quads %d chunks %d  %.1f MB" % (os.path.basename(path), n, len(keys), os.path.getsize(path) / 1e6))


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)


def save_glb(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_materials="EXPORT", export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False, export_yup=True, export_animations=False, export_image_format="NONE",
                              export_tangents=False, export_apply=False)
