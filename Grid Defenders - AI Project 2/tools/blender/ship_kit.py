"""Shared Blender helpers for Grid Defenders ships (copied from the Grid Defenders Ships pipeline on D:,
scripts/grid_ships.py + roster_builders.py, so this folder works on its own). exec() this file from a ship script.
Blender +Y = nose (Godot -Z), +Z = up, +X = right. 1 unit = 1 m."""
import bpy, bmesh, math, sys, os, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def arg(flag, default=None):
    return argv[argv.index(flag) + 1] if flag in argv else default
SAMPLES = int(arg("--samples", "32"))

scene = bpy.context.scene

# ------------------------------------------------------------------ colors / materials
def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def hexcol(h, a=1.0):
    h = h.lstrip("#")
    return tuple(srgb_to_lin(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (a,)

def principled(m):
    if m.node_tree is None:
        m.use_nodes = True
    return next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")

def make_mat(name, hex_, metal=0.15, rough=0.5, emit=0.0, emit_hex=None, alpha=1.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    b = principled(m)
    if alpha < 1.0:   # see-through (glass, water): exports as glTF alphaMode BLEND
        b.inputs["Alpha"].default_value = alpha
        for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
            try:
                setattr(m, attr, val)
            except Exception:
                pass
    b.inputs["Base Color"].default_value = hexcol(hex_)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit > 0:
        b.inputs["Emission Color"].default_value = hexcol(emit_hex or hex_)
        b.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = hexcol(hex_)
    m["hex"] = hex_
    return m

# ------------------------------------------------------------------ mesh builder
class MB:
    """Collects primitives into one bmesh; each primitive gets a material key."""

    def __init__(self, mats):
        self.bm = bmesh.new()
        self.keys = []          # material keys in slot order
        self.mats = mats        # key -> material

    def _idx(self, key):
        if key not in self.keys:
            self.keys.append(key)
        return self.keys.index(key)

    def _tag(self, before, key):
        new = [f for f in self.bm.faces if f not in before]
        for f in new:
            f.material_index = self._idx(key)
        return new

    def box(self, c, size, key, rot=(0, 0, 0), bevel=0.0):
        before = set(self.bm.faces)
        m = (Matrix.Translation(Vector(c)) @ Matrix.Rotation(math.radians(rot[2]), 4, "Z")
             @ Matrix.Rotation(math.radians(rot[1]), 4, "Y") @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
             @ Matrix.Diagonal(Vector(size)).to_4x4())
        r = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m)
        if bevel > 0:
            vs = set(r["verts"])
            edges = [e for e in self.bm.edges if e.verts[0] in vs and e.verts[1] in vs]
            bmesh.ops.bevel(self.bm, geom=list(vs) + edges, offset=bevel, offset_type="OFFSET",
                            segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
        return self._tag(before, key)

    def cyl(self, a, b, r1, r2=None, seg=8, key="hull", twist=True):
        """Cylinder / cone from point a to point b (flat side up when twist)."""
        before = set(self.bm.faces)
        a, b = Vector(a), Vector(b)
        d = b - a
        rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        tw = Matrix.Rotation(math.pi / seg if twist else 0.0, 4, "Z")
        m = Matrix.Translation((a + b) / 2) @ rot @ tw
        bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=seg,
                              radius1=r1, radius2=r1 if r2 is None else r2, depth=d.length, matrix=m)
        return self._tag(before, key)

    def loft(self, secs, key, key_fn=None, cap_key=None):
        """secs: [(y, [(x, z), ...])]; a 1-point section is a tip. All multi-point sections need equal counts."""
        before = set(self.bm.faces)
        rings = [[self.bm.verts.new((x, y, z)) for x, z in pts] for y, pts in secs]
        tagged = []
        for i in range(len(rings) - 1):
            A, B = rings[i], rings[i + 1]
            if len(A) == 1 or len(B) == 1:
                P, R = (A, B) if len(A) == 1 else (B, A)
                n = len(R)
                for j in range(n):
                    tagged.append((self.bm.faces.new((P[0], R[j], R[(j + 1) % n])), i, j))
            else:
                n = len(A)
                for j in range(n):
                    tagged.append((self.bm.faces.new((A[j], A[(j + 1) % n], B[(j + 1) % n], B[j])), i, j))
        for ring in (rings[0], rings[-1]):
            if len(ring) > 2:
                tagged.append((self.bm.faces.new(ring), -1, -1))
        for f, i, j in tagged:
            k = (cap_key or key) if i < 0 else (key_fn(i, j) if key_fn else key)
            f.material_index = self._idx(k)
        return [t[0] for t in tagged]

    def slab(self, outline, z, thick, top_key, side_key, bot_key=None, rim_fn=None, inset=(0.5, 0.5),
             raise_=0.08, lower=0.04, center=None, slope_key=None, slope_fn=None):
        """Faceted plate: outline (x, y) extruded by thick, with a raised inset top and lowered inset bottom."""
        bot_key = bot_key or side_key
        slope_key = slope_key or side_key
        n = len(outline)
        cx = center[0] if center else sum(p[0] for p in outline) / n
        cy = center[1] if center else sum(p[1] for p in outline) / n
        ins = [(cx + (x - cx) * inset[0], cy + (y - cy) * inset[1]) for x, y in outline]
        bi = [self.bm.verts.new((x, y, z - lower)) for x, y in ins]
        bo = [self.bm.verts.new((x, y, z)) for x, y in outline]
        to = [self.bm.verts.new((x, y, z + thick)) for x, y in outline]
        ti = [self.bm.verts.new((x, y, z + thick + raise_)) for x, y in ins]
        def f(vs, key):
            self.bm.faces.new(vs).material_index = self._idx(key)
        f(list(reversed(bi)), bot_key)
        for j in range(n):
            k = (j + 1) % n
            f((bi[j], bi[k], bo[k], bo[j]), bot_key)
            f((bo[j], bo[k], to[k], to[j]), rim_fn(j) if rim_fn else side_key)
            f((to[j], to[k], ti[k], ti[j]), slope_fn(j) if slope_fn else slope_key)
        f(ti, top_key)

    def slab_side(self, outline_yz, x, thick, *a, **kw):
        """A slab standing upright in the YZ plane (fins): outline is (y, z), thickness along X from x."""
        before = set(self.bm.verts)
        self.slab(outline_yz, x, thick, *a, **kw)
        for v in self.bm.verts:
            if v not in before:
                u, w, t = v.co
                v.co = Vector((t, u, w))

    def sphere(self, c, r, key, seg=10, rings=6, scale=(1, 1, 1)):
        before = set(self.bm.faces)
        m = Matrix.Translation(Vector(c)) @ Matrix.Diagonal(Vector(scale)).to_4x4()
        bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=rings, radius=r, matrix=m)
        return self._tag(before, key)

    def ico(self, c, r, key, sub=1, scale=(1, 1, 1)):
        before = set(self.bm.faces)
        m = Matrix.Translation(Vector(c)) @ Matrix.Diagonal(Vector(scale)).to_4x4()
        bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=r, matrix=m)
        return self._tag(before, key)

    def strip(self, path, widths, thick, key, edge_key=None, bot_key=None, edge=0.12):
        """Blade / ribbon along a path of (x, y, z) points: 8-sided lens section, gold-able edges.
        widths and thick are per point (or one value). Ends are closed."""
        n = len(path)
        widths = widths if isinstance(widths, (list, tuple)) else [widths] * n
        thick = thick if isinstance(thick, (list, tuple)) else [thick] * n
        edge_key = edge_key or key
        bot_key = bot_key or key
        secs = []
        for i, p in enumerate(path):
            p = Vector(p)
            a = Vector(path[max(i - 1, 0)]); b = Vector(path[min(i + 1, n - 1)])
            t = (b - a).normalized()
            side = t.cross(Vector((0, 0, 1))).normalized()
            up = side.cross(t).normalized()
            w, h = widths[i] / 2, thick[i] / 2
            e = min(edge, w * 0.45)
            pts = [p - side * w, p - side * (w - e) + up * h * 0.6, p + up * h, p + side * (w - e) + up * h * 0.6,
                   p + side * w, p + side * (w - e) - up * h * 0.6, p - up * h, p - side * (w - e) - up * h * 0.6]
            secs.append([self.bm.verts.new(v) for v in pts])
        keys = [edge_key, key, key, edge_key, edge_key, bot_key, bot_key, edge_key]
        for i in range(n - 1):
            A, B = secs[i], secs[i + 1]
            for j in range(8):
                k = (j + 1) % 8
                self.bm.faces.new((A[j], A[k], B[k], B[j])).material_index = self._idx(keys[j])
        for ringv in (secs[0], secs[-1]):
            self.bm.faces.new(ringv).material_index = self._idx(edge_key)

    def sweep_ring(self, R, sec, key, seg=24, key_fn=None, center=(0, 0, 0), arc=(0.0, 360.0), closed=True):
        """Sweep a cross-section [(radial, z)] around a circle of radius R in the XY plane."""
        c = Vector(center)
        steps = seg if closed else seg + 1
        rings = []
        for i in range(steps):
            a = math.radians(arc[0] + (arc[1] - arc[0]) * i / seg)
            d = Vector((math.cos(a), math.sin(a), 0))
            rings.append([self.bm.verts.new(c + d * (R + r) + Vector((0, 0, z))) for r, z in sec])
        m = len(sec)
        for i in range(seg if closed else seg):
            A, B = rings[i], rings[(i + 1) % len(rings)]
            for j in range(m):
                k = (j + 1) % m
                f = self.bm.faces.new((A[j], A[k], B[k], B[j]))
                f.material_index = self._idx(key_fn(i, j) if key_fn else key)
        if not closed:
            for ringv in (rings[0], rings[-1]):
                self.bm.faces.new(ringv).material_index = self._idx(key)

    def mirror_x(self):
        """Duplicate everything mirrored across X (for symmetric parts built on the +X side)."""
        geom = list(self.bm.verts) + list(self.bm.edges) + list(self.bm.faces)
        bmesh.ops.mirror(self.bm, geom=geom, axis="X", merge_dist=-1.0)

    def obj(self, name, parent):
        bmesh.ops.recalc_face_normals(self.bm, faces=list(self.bm.faces))
        for f in self.bm.faces:
            f.smooth = False
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(name, me)
        scene.collection.objects.link(ob)
        for k in self.keys:
            me.materials.append(self.mats[k])
        ob.parent = parent
        return ob

def empty(name, loc=(0, 0, 0), parent=None, kind="PLAIN_AXES", size=0.2):
    e = bpy.data.objects.new(name, None)
    e.empty_display_type = kind
    e.empty_display_size = size
    e.location = loc
    scene.collection.objects.link(e)
    e.parent = parent
    return e

def ring(w, h, n=8, cx=0.0, cz=0.0):
    """n-gon cross-section in the XZ plane, flat edge on top (for n = 4k)."""
    return [(cx + w / 2 * math.cos((k + 0.5) * 2 * math.pi / n), cz + h / 2 * math.sin((k + 0.5) * 2 * math.pi / n))
            for k in range(n)]

def mirror_pts(pts):
    return [(-x, y) for x, y in reversed(pts)]

def reset():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras, bpy.data.lights, bpy.data.images):
        for blk in list(coll):
            coll.remove(blk)

def setup_world():
    w = bpy.data.worlds[0] if bpy.data.worlds else bpy.data.worlds.new("Space")
    scene.world = w
    if w.node_tree is None:
        w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.35, hexcol("#060914")
    e[1].position, e[1].color = 0.62, hexcol("#1c2c55")
    sky = nt.nodes.new("ShaderNodeBackground")
    amb = nt.nodes.new("ShaderNodeBackground")
    amb.inputs["Color"].default_value = hexcol("#9fb2d9")
    amb.inputs["Strength"].default_value = 0.55
    lp = nt.nodes.new("ShaderNodeLightPath")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(tc.outputs["Window"], sep.inputs[0])
    nt.links.new(sep.outputs["Y"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], sky.inputs["Color"])
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs["Fac"])
    nt.links.new(amb.outputs[0], mix.inputs[1])
    nt.links.new(sky.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])

def sun(name, direction, energy, hex_="#ffffff", shadow=True):
    ld = bpy.data.lights.new(name, "SUN")
    ld.energy = energy
    ld.color = hexcol(hex_)[:3]
    ld.angle = math.radians(3)
    ld.use_shadow = shadow
    ob = bpy.data.objects.new(name, ld)
    scene.collection.objects.link(ob)
    ob.rotation_euler = Vector(direction).normalized().to_track_quat("-Z", "Y").to_euler()

def setup_lights():
    # camera sits on -Y looking +Y; key from upper front-right of the camera, cool rim from behind
    sun("Key", (-0.55, 0.75, -0.75), 3.2, "#fff4e6")
    sun("Rim", (0.6, -0.9, -0.25), 2.6, "#8fb4ff", shadow=False)
    sun("Fill", (0.8, 0.4, 0.2), 0.6, "#c9d6ff", shadow=False)

def setup_bloom():
    try:
        ng = bpy.data.node_groups.new("Bloom", "CompositorNodeTree")
        ng.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        rl = ng.nodes.new("CompositorNodeRLayers")
        gl = ng.nodes.new("CompositorNodeGlare")
        out = ng.nodes.new("NodeGroupOutput")
        if hasattr(gl, "glare_type"):
            gl.glare_type = "BLOOM"
        for name, vals in (("Type", ("Bloom", "BLOOM")), ("Quality", ("High", "HIGH")), ("Threshold", (1.0,)),
                           ("Strength", (0.55,)), ("Size", (0.55,)), ("Saturation", (1.0,))):
            s = gl.inputs.get(name)
            if s is None:
                continue
            for v in vals:
                try:
                    s.default_value = v
                    break
                except Exception:
                    pass
        ng.links.new(rl.outputs["Image"], gl.inputs["Image"])
        ng.links.new(gl.outputs["Image"], out.inputs[0])
        scene.compositing_node_group = ng
        print("BLOOM ok; glare inputs:", [i.name for i in gl.inputs])
    except Exception as ex:
        print("BLOOM skipped:", ex)

def setup_render():
    r = scene.render
    r.engine = "BLENDER_EEVEE"
    r.resolution_percentage = 100
    r.film_transparent = False
    r.image_settings.file_format = "PNG"
    scene.eevee.taa_render_samples = SAMPLES
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

def make_camera(lens=50):
    cd = bpy.data.cameras.new("Cam")
    cd.lens = lens
    cd.clip_start = 0.05
    cd.clip_end = 500
    cam = bpy.data.objects.new("Cam", cd)
    scene.collection.objects.link(cam)
    scene.camera = cam
    return cam

def aim(cam, loc, target):
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

def ship_meshes(root):
    return [o for o in root.children_recursive if o.type == "MESH"]

def bounds(objs):
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    return lo, hi

def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)

def stats(key, root):
    meshes = ship_meshes(root)
    body = [o for o in meshes if not o.name.startswith("FX_")]
    lo, hi = bounds(body)
    size = hi - lo
    mats = sorted({s.material.name: s.material.get("hex") for o in meshes for s in o.material_slots}.items())
    return {
        "key": key, "file": SHIP_FILE[key] + ".glb", "root": root.name,
        "tris_total": sum(tris(o) for o in meshes),
        "tris_body": sum(tris(o) for o in body),
        "verts_total": sum(len(o.data.vertices) for o in meshes),
        "parts": [{"name": o.name, "tris": tris(o)} for o in meshes],
        "markers": [o.name for o in root.children_recursive if o.type == "EMPTY"],
        # Godot axes: X width, Y height, Z length
        "size_godot_m": [round(size.x, 2), round(size.z, 2), round(size.y, 2)],
        "materials": [{"name": n, "hex": h} for n, h in mats],
    }


# ---- from roster_builders.py
def mm(prefix, table):
    """table: key -> (hex, metal, rough[, emit, emit_hex[, alpha]])"""
    out = {}
    for k, v in table.items():
        hex_, metal, rough = v[:3]
        emit = v[3] if len(v) > 3 else 0.0
        emit_hex = v[4] if len(v) > 4 else None
        alpha = v[5] if len(v) > 5 else 1.0
        out[k] = make_mat(f"{prefix}_{k.capitalize()}", hex_, metal, rough, emit, emit_hex, alpha)
    return out

def xform_new(b, before, matrix):
    """Transform the verts added to builder b since `before` (a set of verts)."""
    for v in b.bm.verts:
        if v not in before:
            v.co = matrix @ v.co

def canted(b, fn, x, deg, *args, **kw):
    """Build a part with fn(*args) at the origin, then cant it deg around Y and move it to x."""
    before = set(b.bm.verts)
    fn(*args, **kw)
    xform_new(b, before, Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.radians(deg), 4, "Y"))

def engine(b, x, z, y0, y1, r, house, ring_key, seg=10):
    """Engine can from y0 back to y1 with a ring at the nozzle."""
    b.cyl((x, y0, z), (x, y1, z), r, seg=seg, key=house)
    b.cyl((x, y1 + 0.12, z), (x, y1 - 0.02, z), r * 1.08, seg=seg, key=ring_key)

def glow_disc(b, x, z, y, r, seg=10):
    b.cyl((x, y, z), (x, y - 0.03, z), r, seg=seg, key="engine")

def flame(b, x, z, y, r, length, seg=8):
    b.cyl((x, y, z), (x, y - length, z), r, 0.015, seg=seg, key="flame")
