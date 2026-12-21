"""Earth scenery kit for Mission 1 "Earthfall": low-poly buildings, vehicles, trees, road pieces and war damage.

Run headless with Blender 5.3:
  blender -b --factory-startup -t 4 --python tools/blender/earth_props.py -- [--only House_Gable,vehicle] [--samples 16]
          [--no-render] [--no-export] [--sheets]

Conventions match the ships: Blender +Y = front (Godot -Z), +Z = up, 1 unit = 1 m. Every model stands on z = 0 and is
centred on the origin. Each model is ONE mesh (so a MultiMesh can draw it) with a few flat-colour materials from one
shared palette; the few that have a moving part keep it as a child mesh (wind turbine Rotor, radar Dish).
Outputs:
  assets/earth3d/<Name>.glb          the models
  assets/earth3d/earth_props.json    the manifest: size, triangles, materials, markers and notes for every model
  design/earth/<Name>.png            one picture each
  design/earth/sheet_<kind>.png      contact sheets by kind, and contact_sheet.png with everything
"""
import os
import sys
import random
import shutil
import subprocess
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
exec(compile(open(os.path.join(HERE, "ship_kit.py"), encoding="utf-8").read(), "ship_kit.py", "exec"))

OUT_GLB = os.path.join(GAME, "assets", "earth3d")
OUT_PNG = os.path.join(GAME, "design", "earth")
MANIFEST = os.path.join(OUT_GLB, "earth_props.json")
os.makedirs(OUT_GLB, exist_ok=True)
os.makedirs(OUT_PNG, exist_ok=True)

UP = Vector((0, 0, 1))
FACE = {"x+": Vector((1, 0, 0)), "x-": Vector((-1, 0, 0)), "y+": Vector((0, 1, 0)), "y-": Vector((0, -1, 0)),
        "z+": Vector((0, 0, 1))}


# ======================================================================= palette
def palette():
    """Every model picks a few of these, so the whole kit shares one small set of materials.
    key -> (hex, metal, rough[, glow strength, glow hex]). Glows are kept low: the game adds bloom, and in
    daylight a strong glow turns white. Paint is kept matt for the same reason (shiny flat roofs glare), and whites are a step
    darker than paper white so the Mission 1 sun does not burn them out."""
    return mm("Earth", {
        # walls and roofs
        "wall_cream": ("#d9caa8", 0.0, 0.8), "wall_white": ("#d8d5cb", 0.0, 0.8), "wall_tan": ("#c7ab82", 0.0, 0.8),
        "wall_stone": ("#b9b2a2", 0.0, 0.85), "brick": ("#a5533c", 0.0, 0.85), "barn_red": ("#9a2d22", 0.0, 0.8),
        "concrete": ("#a3a5a6", 0.0, 0.85),
        "roof_red": ("#b4472f", 0.0, 0.7), "roof_slate": ("#46505c", 0.0, 0.7), "roof_grey": ("#8b9299", 0.4, 0.5),
        "metal_light": ("#b3b8be", 0.4, 0.5), "metal_dark": ("#3c4046", 0.5, 0.5), "metal_blue": ("#5d7c98", 0.3, 0.5),
        "yellow_paint": ("#f0b81e", 0.1, 0.5), "red_paint": ("#d2352b", 0.1, 0.5), "blue_paint": ("#2c66c8", 0.1, 0.5),
        "door": ("#5a3d2a", 0.0, 0.7), "door_metal": ("#7d8790", 0.4, 0.5),
        # glass and lights
        "glass": ("#22384f", 0.5, 0.15), "glass_blue": ("#3f78b0", 0.6, 0.12),
        "win": ("#f2c060", 0.0, 0.4, 1.4, "#ffc850"), "win_cool": ("#a8d4f0", 0.0, 0.4, 1.3, "#8fd0ff"),
        "beacon": ("#ff3a2a", 0.0, 0.4, 4.0, "#ff2a1a"), "lamp": ("#ffe9a8", 0.0, 0.4, 2.5, "#ffe090"),
        # nature
        "trunk": ("#6b4a2f", 0.0, 0.9), "leaf_pine": ("#2c6638", 0.0, 0.85), "leaf": ("#4c9440", 0.0, 0.85),
        "leaf_light": ("#79b24a", 0.0, 0.85), "leaf_dark": ("#356f34", 0.0, 0.85), "straw": ("#d9bb5c", 0.0, 0.9),
        "rock": ("#8b8881", 0.0, 0.9),
        # roads
        "asphalt": ("#383b40", 0.0, 0.9), "line_white": ("#dcdcd6", 0.0, 0.7), "line_yellow": ("#f2c02e", 0.0, 0.7),
        "sign_green": ("#1d7a48", 0.1, 0.5),
        # vehicles
        "car_red": ("#d23a2e", 0.1, 0.55), "car_blue": ("#2a6fd6", 0.1, 0.55), "car_yellow": ("#f3c41c", 0.1, 0.55),
        "car_white": ("#dadad5", 0.1, 0.55), "car_green": ("#2f8f5a", 0.1, 0.55), "car_orange": ("#f07a20", 0.1, 0.55),
        "car_silver": ("#b9bec5", 0.4, 0.5), "bus_yellow": ("#f5b400", 0.1, 0.55), "car_dark": ("#18202a", 0.3, 0.35),
        "headlight": ("#fff0c8", 0.0, 0.3, 2.0, "#ffe8b0"), "taillight": ("#e02818", 0.0, 0.3, 2.0, "#ff2010"),
        "siren_blue": ("#3a7cff", 0.0, 0.3, 4.0, "#3a7cff"),
        # the war
        "scorch": ("#1f1a17", 0.0, 0.95), "dirt": ("#6b5238", 0.0, 0.95),
        "fire": ("#ff7a18", 0.0, 0.5, 4.5, "#ff5a10"),
        "brood_bone": ("#d8cfb0", 0.05, 0.55), "brood_chitin": ("#3a2f2a", 0.2, 0.35),
        "brood_flesh": ("#b4506a", 0.0, 0.6), "brood_glow": ("#9de84a", 0.0, 0.3, 4.0, "#9dff3a"),
        "grid_hull": ("#858c97", 0.3, 0.55), "grid_dark": ("#2b3038", 0.5, 0.4),
        "grid_glow": ("#73ccff", 0.0, 0.3, 2.5, "#73ccff"),
    })


# ======================================================================= mesh builder for scenery
class EB(MB):
    """MB plus cheap scenery parts: flat plates for windows, tapered boxes, side profiles, craters."""

    def __init__(self, mats):
        super().__init__(mats)
        self.plates = []    # (face, the way it must look): open faces whose normals we set by hand

    def plate(self, c, w, h, face, key):
        """A flat rectangle (2 triangles) for a window, door, light or paint mark. face = the way it looks
        (x+, x-, y+, y-, z+). w runs along the wall (along X for z+), h runs up (along Y for z+)."""
        x, y, z = c
        if face[0] == "x":
            pts = [(x, y - w / 2, z - h / 2), (x, y + w / 2, z - h / 2), (x, y + w / 2, z + h / 2), (x, y - w / 2, z + h / 2)]
        elif face[0] == "y":
            pts = [(x - w / 2, y, z - h / 2), (x + w / 2, y, z - h / 2), (x + w / 2, y, z + h / 2), (x - w / 2, y, z + h / 2)]
        else:
            pts = [(x - w / 2, y - h / 2, z), (x + w / 2, y - h / 2, z), (x + w / 2, y + h / 2, z), (x - w / 2, y + h / 2, z)]
        f = self.bm.faces.new([self.bm.verts.new(p) for p in pts])
        f.material_index = self._idx(key)
        self.plates.append((f, FACE[face].copy()))
        return f

    def win_row(self, face, at, a0, a1, n, z, w, h, key="win"):
        """n windows spread evenly along a wall. x faces: the wall is at x = at and they spread over y;
        y faces: the wall is at y = at and they spread over x."""
        for i in range(n):
            a = a0 + (a1 - a0) * (i + 0.5) / n
            self.plate((at, a, z) if face[0] == "x" else (a, at, z), w, h, face, key)

    def facade(self, face, at, a0, a1, cols, z0, floor_h, floors, w, h, rnd, lit=0.3, keys=("glass", "win")):
        """A window grid up a wall, one row per floor. Some windows are lit."""
        for fl in range(floors):
            for i in range(cols):
                a = a0 + (a1 - a0) * (i + 0.5) / cols
                z = z0 + fl * floor_h
                self.plate((at, a, z) if face[0] == "x" else (a, at, z), w, h, face,
                           keys[1] if rnd.random() < lit else keys[0])

    def frustum(self, c, bot, top, z0, z1, key, top_key=None, off=(0, 0)):
        """Tapered box: rectangle bot (w, d) at z0 up to rectangle top (w, d) at z1, centred on c = (x, y).
        off slides the top sideways."""
        def rect(w, d, z, ox, oy):
            return [self.bm.verts.new((c[0] + ox + sx * w / 2, c[1] + oy + sy * d / 2, z))
                    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        A = rect(bot[0], bot[1], z0, 0, 0)
        B = rect(top[0], top[1], z1, off[0], off[1])
        for j in range(4):
            k = (j + 1) % 4
            self.bm.faces.new((A[j], A[k], B[k], B[j])).material_index = self._idx(key)
        self.bm.faces.new(B).material_index = self._idx(top_key or key)
        self.bm.faces.new(list(reversed(A))).material_index = self._idx(key)

    def prism(self, prof, x0, x1, key, key_fn=None, cap_key=None):
        """A side profile [(y, z)] pushed across X from x0 to x1 (car bodies, roofs with the ridge along X).
        key_fn(j) colours the face on the profile edge j -> j + 1; cap_key colours the two ends."""
        A = [self.bm.verts.new((x0, y, z)) for y, z in prof]
        B = [self.bm.verts.new((x1, y, z)) for y, z in prof]
        n = len(prof)
        for j in range(n):
            k = (j + 1) % n
            self.bm.faces.new((A[j], A[k], B[k], B[j])).material_index = self._idx(key_fn(j) if key_fn else key)
        self.bm.faces.new(A).material_index = self._idx(cap_key or key)
        self.bm.faces.new(list(reversed(B))).material_index = self._idx(cap_key or key)

    def roof_y(self, w, y0, y1, z0, h, key, cap_key=None):
        """Gable roof with the ridge along Y: eaves at z0, w wide, ridge h higher."""
        tri = [(-w / 2, z0), (w / 2, z0), (0, z0 + h)]
        self.loft([(y0, tri), (y1, tri)], key, cap_key=cap_key or key)

    def revolve(self, prof, seg, key, key_fn=None, c=(0, 0), cap_key=None, rnd=None, wob=0.0):
        """Spin a profile [(radius, z)], outside to inside, around the vertical: craters and mounds.
        Every face looks up. wob makes the rings uneven."""
        rings = []
        for r, z in prof:
            ring_ = []
            for i in range(seg):
                rr = r * (1 + (rnd.uniform(-wob, wob) if rnd else 0.0))
                a = 2 * math.pi * i / seg
                ring_.append(self.bm.verts.new((c[0] + rr * math.cos(a), c[1] + rr * math.sin(a), z)))
            rings.append(ring_)
        for j in range(len(rings) - 1):
            A, B = rings[j], rings[j + 1]
            for i in range(seg):
                k = (i + 1) % seg
                f = self.bm.faces.new((A[i], A[k], B[k], B[i]))
                f.material_index = self._idx(key_fn(j) if key_fn else key)
                self.plates.append((f, UP.copy()))
        if cap_key:
            f = self.bm.faces.new(rings[-1])
            f.material_index = self._idx(cap_key)
            self.plates.append((f, UP.copy()))

    def turn(self, before, deg_x=0.0, deg_y=0.0, deg_z=0.0, move=(0, 0, 0)):
        """Rotate (X, then Y, then Z) and move everything added since `before` (a set of verts)."""
        m = (Matrix.Translation(Vector(move)) @ Matrix.Rotation(math.radians(deg_z), 4, "Z")
             @ Matrix.Rotation(math.radians(deg_y), 4, "Y") @ Matrix.Rotation(math.radians(deg_x), 4, "X"))
        r3 = m.to_3x3()
        self.plates = [(f, n if f.verts[0] in before else r3 @ n) for f, n in self.plates]
        xform_new(self, before, m)

    def obj(self, name, parent=None):
        bm = self.bm
        for v in bm.verts:          # nothing goes under the ground
            if v.co.z < 0:
                v.co.z = 0.0
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.normal_update()
        for f, n in self.plates:
            if f.is_valid and f.normal.dot(n) < 0:
                f.normal_flip()
        bm.normal_update()
        # faces lying on the ground looking down are never seen: drop them
        dead = [f for f in bm.faces if f.normal.z < -0.9 and all(v.co.z < 0.003 for v in f.verts)]
        if dead:
            bmesh.ops.delete(bm, geom=dead, context="FACES")
        for f in bm.faces:
            f.smooth = False
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new(name, me)
        scene.collection.objects.link(ob)
        for k in self.keys:
            me.materials.append(self.mats[k])
        ob.parent = parent
        return ob


def lump(b, c, r, key, rnd, scale=(1, 1, 1), jitter=0.15):
    """A rough ball of 20 triangles: tree crowns, bushes, rocks."""
    before = set(b.bm.verts)
    b.ico(c, r, key, sub=1, scale=scale)
    for v in b.bm.verts:
        if v not in before:
            v.co += Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * r * jitter


def cone(b, x, y, z0, z1, r, key, seg=6, r2=0.0):
    b.cyl((x, y, z0), (x, y, z1), r, r2, seg=seg, key=key)


# ======================================================================= the model list
MODELS = []     # {name, kind, budget, fn, notes}


def model(name, kind, budget, notes=""):
    def deco(fn):
        MODELS.append({"name": name, "kind": kind, "budget": budget, "fn": fn, "notes": notes})
        return fn
    return deco


# ----------------------------------------------------------------------- buildings
@model("House_Gable", "building", 150, "small cream house, red tile roof, ridge along X, door faces front")
def _(n, P):
    b = EB(P)
    b.box((0, 0, 1.5), (9, 7, 3), "wall_cream")
    b.prism([(-3.9, 2.95), (3.9, 2.95), (0, 5.3)], -4.75, 4.75, "roof_red", cap_key="wall_cream")
    b.box((2.6, -0.9, 4.9), (0.8, 0.8, 1.8), "wall_cream")
    b.plate((-2.0, 3.56, 1.05), 1.0, 2.1, "y+", "door")
    b.win_row("y+", 3.56, -0.5, 4.2, 2, 1.7, 1.3, 1.1)
    b.win_row("y-", -3.56, -4.2, 4.2, 3, 1.7, 1.3, 1.1)
    for s, f in ((1, "x+"), (-1, "x-")):
        b.plate((4.56 * s, 0, 1.7), 1.3, 1.1, f, "win")
    return b.obj(n)


@model("House_Hip", "building", 150, "white bungalow with a slate hip roof and a garage on its right")
def _(n, P):
    b = EB(P)
    b.box((-2.0, 0, 1.5), (10, 8, 3), "wall_white")
    b.frustum((-2.0, 0), (10.9, 8.9), (3.4, 0.2), 2.95, 5.3, "roof_slate")
    b.box((5.0, -0.5, 1.3), (4.4, 6.4, 2.6), "wall_white")
    b.frustum((5.0, -0.5), (4.9, 6.9), (1.0, 3.0), 2.55, 3.5, "roof_slate")
    b.plate((5.0, 2.76, 1.1), 3.2, 2.1, "y+", "door_metal")
    b.plate((-3.6, 4.06, 1.05), 1.0, 2.1, "y+", "door_metal")
    b.win_row("y+", 4.06, -2.4, 2.6, 2, 1.7, 1.5, 1.1)
    b.win_row("y-", -4.06, -6.5, 2.5, 3, 1.7, 1.5, 1.1)
    b.plate((-7.06, 0, 1.7), 1.5, 1.1, "x-", "win")
    return b.obj(n)


@model("Farmhouse", "building", 150, "two-floor white farmhouse, red roof, ridge along Y, porch on the front")
def _(n, P):
    b = EB(P)
    b.box((0, -0.8, 3.0), (8, 9, 6), "wall_white")
    b.roof_y(8.8, -5.6, 4.0, 5.95, 2.6, "roof_red", cap_key="wall_white")
    b.box((2.4, -2.5, 8.0), (0.9, 0.9, 2.2), "brick")
    b.box((0, 4.9, 2.9), (8.4, 2.6, 0.25), "roof_red")          # porch roof
    for s in (1, -1):
        b.box((3.9 * s, 5.9, 1.4), (0.25, 0.25, 2.8), "wall_white")
    b.plate((0, 3.76, 1.1), 1.1, 2.2, "y+", "brick")
    for z in (1.7, 4.5):
        b.win_row("y+", 3.76, -3.6, 3.6, 2, z, 1.2, 1.3)
        b.win_row("y-", -5.36, -3.6, 3.6, 2, z, 1.2, 1.3)
        b.win_row("x+", 4.06, -4.6, 3.0, 2, z, 1.2, 1.3)
        b.win_row("x-", -4.06, -4.6, 3.0, 2, z, 1.2, 1.3)
    return b.obj(n)


@model("Barn", "building", 150, "red barn, grey gambrel roof, ridge along Y, big white doors on the front")
def _(n, P):
    b = EB(P)
    sec = [(-6, 0), (6, 0), (6, 5), (4.2, 7.6), (0, 9.2), (-4.2, 7.6), (-6, 5)]
    b.loft([(-9, sec), (9, sec)], "barn_red", key_fn=lambda i, j: "roof_grey" if j in (2, 3, 4, 5) else "barn_red",
           cap_key="barn_red")
    b.plate((0, 9.06, 2.3), 4.6, 4.6, "y+", "wall_white")
    b.plate((0, 9.10, 2.2), 3.8, 4.0, "y+", "barn_red")
    b.plate((0, 9.06, 7.0), 1.6, 1.4, "y+", "wall_white")
    b.plate((0, -9.06, 2.3), 4.6, 4.6, "y-", "wall_white")
    for s, f in ((1, "x+"), (-1, "x-")):
        b.win_row(f, 6.06 * s, -7.0, 7.0, 3, 2.6, 1.2, 1.2, "wall_white")
    return b.obj(n)


@model("Silo", "building", 150, "grain silo: put one or two beside a Barn")
def _(n, P):
    b = EB(P)
    b.cyl((0, 0, 0), (0, 0, 14), 3.0, seg=10, key="metal_light")
    b.cyl((0, 0, 14), (0, 0, 16.2), 3.1, 0.6, seg=10, key="roof_grey")
    b.box((0, 3.05, 7.0), (0.6, 0.2, 14.0), "metal_dark")       # ladder
    return b.obj(n)


@model("Apartment", "building", 300, "5-floor apartment block, 26 x 12 m, long side faces front; about a third of the windows are lit")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    b.box((0, 0, 8.25), (26, 12, 16.5), "wall_tan")
    b.box((0, 0, 16.7), (26.5, 12.5, 0.5), "concrete")
    b.box((-7, 1, 18.1), (4, 4, 2.4), "concrete")
    b.box((0, 6.9, 3.0), (5, 1.8, 0.3), "concrete")              # canopy over the door
    b.plate((0, 6.06, 1.3), 2.6, 2.6, "y+", "win")
    b.facade("y+", 6.06, -12.4, 12.4, 7, 5.0, 3.1, 4, 2.4, 1.5, rnd)
    b.win_row("y+", 6.06, -12.4, -1.77, 3, 1.9, 2.4, 1.5, "glass")
    b.win_row("y+", 6.06, 1.77, 12.4, 3, 1.9, 2.4, 1.5, "glass")
    b.facade("y-", -6.06, -12.4, 12.4, 7, 1.9, 3.1, 5, 2.4, 1.5, rnd)
    for f, s in (("x+", 1), ("x-", -1)):
        b.facade(f, 13.06 * s, -4.0, 4.0, 2, 1.9, 3.1, 5, 1.6, 1.5, rnd)
    return b.obj(n)


@model("Office", "building", 300, "8-floor office block, 30 x 18 m, ribbon windows all round, lit strips")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    b.box((0, 0, 14.5), (30, 18, 29), "concrete")
    for i in range(8):
        z = 5.6 + 3.2 * i
        b.box((0, 0, z), (30.3, 18.3, 1.7), "glass")
        if i in (1, 2, 4, 6):                                    # floors where people are working late
            a = rnd.uniform(-11, 3)
            b.plate((a + 4, 9.2, z), rnd.uniform(6, 12), 1.5, "y+", "win_cool")
            b.plate((-a - 4, -9.2, z), rnd.uniform(6, 12), 1.5, "y-", "win_cool")
    b.box((0, 9.4, 1.9), (12, 1.2, 3.4), "glass")               # lobby
    b.plate((0, 10.03, 1.7), 9, 2.4, "y+", "win_cool")
    b.box((7, -3, 30.0), (6, 5, 2.0), "metal_light")            # roof plant
    b.box((-8, 2, 29.6), (4, 4, 1.2), "metal_light")
    return b.obj(n)


@model("Skyscraper_A", "building", 400, "stepped concrete tower, 102 m with its antenna and red beacon, 28 m square at the base")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    for w, z0, z1, strips in ((28, 0, 32, 4), (21, 32, 62, 3), (14, 62, 82, 2)):
        b.box((0, 0, (z0 + z1) / 2), (w, w, z1 - z0), "concrete")
        sw = w / strips * 0.6
        zc, hh = (z0 + z1) / 2 + 0.5, (z1 - z0) - 5.0
        for f, s in (("x+", 1), ("x-", -1), ("y+", 1), ("y-", -1)):
            b.win_row(f, (w / 2 + 0.15) * s, -w / 2, w / 2, strips, zc, sw, hh, "glass")
            for k in range(2):                                   # a couple of lit floors on every face
                a = (rnd.randrange(strips) + 0.5) / strips * w - w / 2
                z = rnd.uniform(z0 + 4, z1 - 4)
                b.plate(((w / 2 + 0.3) * s, a, z) if f[0] == "x" else (a, (w / 2 + 0.3) * s, z), sw, 2.4, f, "win")
    b.frustum((0, 0), (14, 14), (6, 6), 82, 88, "concrete")
    b.cyl((0, 0, 88), (0, 0, 101), 0.5, seg=4, key="metal_dark")
    b.box((0, 0, 101.5), (1.2, 1.2, 1.2), "beacon")
    return b.obj(n)


@model("Skyscraper_B", "building", 400, "blue glass tower, 118 m, slanted crown (high side at the back), 32 m podium")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    b.box((0, 0, 4), (32, 32, 8), "concrete")
    b.box((0, 0, 2.6), (32.4, 32.4, 1.8), "win_cool")
    b.box((0, 0, 52), (24, 24, 88), "glass_blue")
    for i in range(7):
        b.box((0, 0, 19 + 12 * i), (24.5, 24.5, 0.9), "metal_light")
    b.prism([(-12, 96), (12, 96), (12, 99), (-12, 110)], -12, 12, "glass_blue", cap_key="metal_light")
    b.cyl((0, -11, 110), (0, -11, 118), 0.4, seg=4, key="metal_light")
    for f, s in (("x+", 1), ("x-", -1), ("y+", 1), ("y-", -1)):
        for k in range(3):
            a = rnd.uniform(-7, 7)
            z = 13 + 12 * rnd.randrange(7) + rnd.choice((0, 3, 6))
            b.plate((12.2 * s, a, z) if f[0] == "x" else (a, 12.2 * s, z), rnd.uniform(6, 9), 1.6, f, "win_cool")
    return b.obj(n)


@model("Factory", "building", 400, "brick factory hall with a sawtooth roof (glowing skylights), two 30 m chimneys and a tank at the back")
def _(n, P):
    b = EB(P)
    b.box((0, 4, 4.5), (40, 24, 9), "brick")
    for i in range(4):
        y0 = -8 + 6 * i
        b.prism([(y0, 9), (y0 + 6, 9), (y0, 12)], -20, 20, "roof_grey",
                key_fn=lambda j: "win_cool" if j == 2 else "roof_grey", cap_key="brick")
    for x in (-15, -8.5):
        b.cyl((x, -12.5, 0), (x, -12.5, 30), 1.8, 1.3, seg=6, key="concrete")
        b.cyl((x, -12.5, 25.5), (x, -12.5, 28.5), 1.55, 1.5, seg=6, key="red_paint")
    b.box((-11.5, -12.5, 3), (13, 8, 6), "concrete")
    b.cyl((11, -13, 0), (11, -13, 7), 3.2, seg=8, key="metal_light")
    for x in (-13, 0, 13):
        b.plate((x, 16.06, 2.4), 4.5, 4.4, "y+", "metal_light")
    b.win_row("y+", 16.06, -20, 20, 6, 7.0, 4.0, 1.2, "win_cool")
    return b.obj(n)


@model("Warehouse", "building", 150, "blue metal warehouse, 36 x 20 m, loading doors on the front")
def _(n, P):
    b = EB(P)
    b.box((0, 0, 4), (36, 20, 8), "metal_blue")
    b.roof_y(36.8, -10.3, 10.3, 7.95, 2.4, "roof_grey", cap_key="metal_blue")
    b.win_row("y+", 10.06, -16, 16, 4, 2.4, 4.6, 4.4, "metal_light")
    b.win_row("y+", 10.07, -16, 16, 4, 5.4, 1.2, 0.5, "lamp")
    b.plate((0, 10.32, 8.6), 9, 1.0, "y+", "metal_light")
    return b.obj(n)


@model("WaterTower", "building", 400, "white water tank on four legs, 26 m, red light on top")
def _(n, P):
    b = EB(P)
    for sx in (1, -1):
        for sy in (1, -1):
            b.cyl((3.6 * sx, 3.6 * sy, 0), (2.7 * sx, 2.7 * sy, 17.5), 0.3, seg=4, key="metal_dark")
    b.cyl((0, 0, 0), (0, 0, 15.5), 0.7, seg=4, key="metal_dark")
    b.cyl((0, 0, 15), (0, 0, 17.5), 1.0, 4.6, seg=10, key="wall_white")
    b.cyl((0, 0, 17.5), (0, 0, 23), 4.6, seg=10, key="wall_white")
    b.cyl((0, 0, 23), (0, 0, 25.2), 4.7, 0.3, seg=10, key="metal_blue")
    b.box((0, 0, 25.5), (0.6, 0.6, 0.6), "beacon")
    return b.obj(n)


@model("RadioTower", "building", 400, "red and white lattice TV mast, 98 m, red beacons; a landmark you can see from far away")
def _(n, P):
    b = EB(P)
    lv = [0, 20, 40, 60, 80]
    hw = lambda z: 6.0 - 5.2 * z / 80
    for i in range(4):
        z0, z1 = lv[i], lv[i + 1]
        for sx in (1, -1):
            for sy in (1, -1):
                b.cyl((hw(z0) * sx, hw(z0) * sy, z0), (hw(z1) * sx, hw(z1) * sy, z1), 0.65, seg=3,
                      key="red_paint" if i % 2 == 0 else "wall_white")
    for z in (20, 40, 60):
        b.box((0, 0, z), (hw(z) * 2 + 1.4, hw(z) * 2 + 1.4, 0.6), "metal_dark")
    b.box((0, 0, 80), (3.0, 3.0, 0.6), "metal_dark")
    b.cyl((0, 0, 80), (0, 0, 97), 0.7, seg=4, key="red_paint")
    b.box((0, 0, 97.5), (1.5, 1.5, 1.5), "beacon")
    for s in (1, -1):
        b.box((3.2 * s, -3.2 * s, 60.8), (0.8, 0.8, 0.8), "beacon")
        b.cyl((1.8 * s, 0, 64), (2.6 * s, 0, 64), 1.5, seg=6, key="wall_white")    # relay drums
    return b.obj(n)


@model("Church", "building", 150, "stone church: nave ridge along Y, bell tower and 28 m spire at the front")
def _(n, P):
    b = EB(P)
    b.box((0, -2.5, 4), (10, 18, 8), "wall_stone")
    b.roof_y(10.9, -11.9, 6.6, 7.95, 4.6, "roof_slate", cap_key="wall_stone")
    b.box((0, 8.6, 9), (5, 5, 18), "wall_stone")
    b.cyl((0, 8.6, 18), (0, 8.6, 28), 3.8, 0.0, seg=4, key="roof_slate")
    b.box((0, 8.6, 29.0), (0.25, 0.25, 2.4), "metal_light")
    b.box((0, 8.6, 29.3), (1.3, 0.25, 0.25), "metal_light")
    b.plate((0, 11.16, 1.7), 2.2, 3.4, "y+", "door")
    b.plate((0, 11.16, 12.5), 1.6, 1.6, "y+", "win")
    for f, s in (("x+", 1), ("x-", -1)):
        b.win_row(f, 5.06 * s, -10.5, 5.0, 3, 4.2, 1.3, 4.0)
    return b.obj(n)


@model("Shop_Row", "building", 150, "three main-street shops with lit shopfronts and red awnings, 21 m wide; line several up along a street")
def _(n, P):
    b = EB(P)
    for x, h, key in ((-7, 5.5, "wall_cream"), (0, 7.6, "brick"), (7, 6.2, "wall_cream")):
        b.box((x, 0, h / 2), (7, 9, h), key)
        b.plate((x, 4.56, 1.6), 5.6, 2.6, "y+", "win")
        b.prism([(4.5, 3.7), (5.9, 3.05), (4.5, 3.15)], x - 3.1, x + 3.1, "roof_red")
        if h > 6:
            b.win_row("y+", 4.56, x - 3, x + 3, 2, 5.0, 1.4, 1.5, "win")
    return b.obj(n)


@model("Gas_Station", "building", 150, "fuel station: red and white canopy over two pumps at the front, shop behind")
def _(n, P):
    b = EB(P)
    b.box((0, 3.5, 5.3), (14, 9, 0.8), "wall_white")
    b.box((0, 3.5, 5.3), (14.2, 9.2, 0.3), "red_paint")
    for sx in (1, -1):
        for y in (0.5, 6.5):
            b.box((5.5 * sx, y, 2.45), (0.4, 0.4, 4.9), "wall_white")
    for x in (-2.5, 2.5):
        b.box((x, 3.5, 0.9), (0.8, 1.8, 1.8), "red_paint")
    b.box((0, -5.0, 1.9), (11, 6, 3.8), "wall_white")
    b.plate((0, -1.94, 1.7), 8, 2.4, "y+", "win")
    b.box((0, -5.0, 3.9), (11.3, 6.3, 0.3), "red_paint")
    return b.obj(n)


@model("WindTurbine", "building", 400, "70 m tower, 64 m rotor. The child mesh 'Rotor' has its origin at the hub: spin it around its local Z in Godot")
def _(n, P):
    b = EB(P)
    b.cyl((0, 0, 0), (0, 0, 70), 2.1, 1.1, seg=6, key="wall_white")
    b.box((0, 0.6, 70.6), (2.6, 7.0, 2.8), "wall_white")
    b.box((0, -2.4, 72.2), (0.5, 0.5, 0.5), "beacon")
    root = b.obj(n)
    r = EB(P)
    r.cyl((0, -0.4, 0), (0, 1.8, 0), 1.4, 0.4, seg=6, key="metal_light")
    for k in range(3):
        before = set(r.bm.verts)
        r.frustum((0, 0.4), (2.6, 0.6), (0.7, 0.2), 0.9, 32, "wall_white")
        r.turn(before, deg_y=120 * k)
    rotor = r.obj("Rotor", root)
    rotor.location = (0, 4.4, 70.6)
    return root


@model("PowerPylon", "building", 400, "34 m power pylon. Arms run along X, so the wires run along Y (front to back): hang them from the arm tips")
def _(n, P):
    b = EB(P)
    for sx in (1, -1):
        for sy in (1, -1):
            b.cyl((4.0 * sx, 4.0 * sy, 0), (0.9 * sx, 0.9 * sy, 24), 0.28, seg=3, key="metal_light")
    b.box((0, 0, 29), (1.6, 1.6, 10), "metal_light")
    b.box((0, 0, 12), (5.2, 5.2, 0.35), "metal_light")
    for z, w in ((22, 18), (27, 13), (32, 8)):
        b.box((0, 0, z), (w, 0.7, 0.5), "metal_light")
        for s in (1, -1):
            b.cyl((w / 2 * s - 0.4 * s, 0, z - 0.2), (w / 2 * s - 0.4 * s, 0, z - 2.0), 0.22, seg=3, key="glass")
    return b.obj(n)


@model("Crane", "building", 400, "yellow tower crane, 49 m, jib reaches 30 m forward; stand it beside a tall building. Centred on its mast, not on its box")
def _(n, P):
    b = EB(P)
    b.box((0, 0, 0.6), (5, 5, 1.2), "concrete")
    b.box((0, 0, 20), (1.8, 1.8, 40), "yellow_paint")
    b.box((0, 0.4, 41.2), (2.4, 2.6, 2.2), "wall_white")
    b.box((0, 9.5, 43.2), (1.3, 41, 1.3), "yellow_paint")       # jib
    b.box((0, -9.5, 42.0), (2.6, 3.6, 2.4), "concrete")         # counterweight
    b.frustum((0, 0), (1.8, 1.8), (0.4, 0.4), 43.8, 49, "yellow_paint")
    b.box((0, 20, 36), (0.12, 0.12, 13), "metal_dark")          # cable
    b.box((0, 20, 29), (1.2, 1.2, 1.0), "yellow_paint")
    return b.obj(n)


@model("Storage_Tank", "building", 150, "white fuel tank, 14 m across; put a few in a row by the Factory")
def _(n, P):
    b = EB(P)
    b.cyl((0, 0, 0), (0, 0, 9), 7.0, seg=12, key="wall_white")
    b.cyl((0, 0, 9), (0, 0, 10.4), 7.0, 0.8, seg=12, key="metal_light")
    b.box((0, 7.05, 4.5), (0.9, 0.3, 9.0), "metal_dark")
    return b.obj(n)


# ----------------------------------------------------------------------- vehicles (front toward +Y)
def lights(b, w, front, rear, z):
    for s in (1, -1):
        b.plate((s * w * 0.32, front + 0.02, z), w * 0.2, 0.16, "y+", "headlight")
        b.plate((s * w * 0.32, rear - 0.02, z), w * 0.2, 0.14, "y-", "taillight")


def wheels(b, w, r, axles):
    """One fat cylinder per axle, right through the body: cheaper than four wheels and looks the same."""
    for y in axles:
        b.cyl((-w / 2 - 0.04, y, r * 0.924), (w / 2 + 0.04, y, r * 0.924), r, seg=8, key="car_dark")   # flat side on the road


def car(b, paint, body, cabin, w=1.75, cab_w=1.5, wheel_r=0.33, axles=(1.35, -1.35), light_z=0.6, lit=True):
    """A car from two side profiles pushed across its width: the painted body, then the glass cabin with a
    painted roof (the cabin's edge 2 is the roof)."""
    b.prism(body, -w / 2, w / 2, paint)
    b.prism(cabin, -cab_w / 2, cab_w / 2, "car_dark", key_fn=lambda j: paint if j == 2 else "car_dark")
    wheels(b, w, wheel_r, axles)
    if lit:
        lights(b, w, max(p[0] for p in body), min(p[0] for p in body), light_z)


SEDAN = ([(-2.25, 0.3), (2.25, 0.3), (2.25, 0.78), (1.0, 0.9), (-1.55, 0.9), (-2.25, 0.82)],
         [(-1.5, 0.88), (0.9, 0.88), (0.25, 1.42), (-0.95, 1.42)])


@model("Car_Sedan", "vehicle", 250, "red sedan, 4.5 m")
def _(n, P):
    b = EB(P)
    car(b, "car_red", *SEDAN)
    return b.obj(n)


@model("Car_Hatch", "vehicle", 250, "blue hatchback, 3.9 m")
def _(n, P):
    b = EB(P)
    car(b, "car_blue", [(-1.95, 0.3), (1.95, 0.3), (1.95, 0.8), (1.0, 0.94), (-1.95, 0.94)],
        [(-1.9, 0.92), (0.9, 0.92), (0.25, 1.52), (-1.55, 1.52)], w=1.7, cab_w=1.5, axles=(1.2, -1.25))
    return b.obj(n)


@model("Car_SUV", "vehicle", 250, "green SUV, 4.8 m, tall")
def _(n, P):
    b = EB(P)
    car(b, "car_green", [(-2.4, 0.4), (2.4, 0.4), (2.4, 0.98), (1.2, 1.12), (-2.4, 1.12)],
        [(-2.32, 1.1), (1.1, 1.1), (0.55, 1.82), (-2.2, 1.82)], w=1.95, cab_w=1.75, wheel_r=0.42,
        axles=(1.5, -1.5), light_z=0.78)
    return b.obj(n)


@model("Car_Sport", "vehicle", 250, "yellow sports car, 4.4 m, low and wide")
def _(n, P):
    b = EB(P)
    car(b, "car_yellow", [(-2.2, 0.24), (2.2, 0.24), (2.2, 0.56), (0.7, 0.78), (-1.5, 0.86), (-2.2, 0.84)],
        [(-1.2, 0.82), (0.6, 0.76), (-0.1, 1.16), (-0.85, 1.16)], w=1.9, cab_w=1.5, wheel_r=0.34,
        axles=(1.4, -1.35), light_z=0.44)
    b.box((0, -2.05, 1.0), (1.7, 0.3, 0.06), "car_yellow")      # spoiler
    return b.obj(n)


@model("Pickup", "vehicle", 250, "orange pickup truck, 5.6 m, open bed")
def _(n, P):
    b = EB(P)
    w = 1.95
    b.prism([(-2.8, 0.45), (2.8, 0.45), (2.8, 1.05), (1.5, 1.15), (1.0, 1.85), (-0.5, 1.85), (-0.5, 1.2), (-2.8, 1.2)],
            -w / 2, w / 2, "car_orange", key_fn=lambda j: "car_dark" if j in (3, 5) else "car_orange")
    b.plate((0, -1.65, 1.215), 1.6, 1.9, "z+", "car_dark")      # the bed
    for s, f in ((1, "x+"), (-1, "x-")):
        b.plate(((w / 2 + 0.02) * s, 0.35, 1.52), 1.3, 0.5, f, "car_dark")
    wheels(b, w, 0.42, (1.75, -1.75))
    lights(b, w, 2.8, -2.8, 0.82)
    return b.obj(n)


def van(b, paint):
    w = 2.0
    b.prism([(-2.8, 0.4), (2.8, 0.4), (2.8, 1.2), (2.35, 1.3), (1.65, 2.4), (-2.8, 2.4)], -w / 2, w / 2, paint,
            key_fn=lambda j: "car_dark" if j == 3 else paint)
    for s, f in ((1, "x+"), (-1, "x-")):
        b.plate(((w / 2 + 0.02) * s, 1.0, 1.85), 1.2, 0.7, f, "car_dark")
    wheels(b, w, 0.4, (1.8, -1.8))
    lights(b, w, 2.8, -2.8, 0.85)
    return w


@model("Van", "vehicle", 250, "white delivery van, 5.6 m")
def _(n, P):
    b = EB(P)
    van(b, "car_white")
    return b.obj(n)


@model("Ambulance", "vehicle", 250, "white van with a red stripe and a glowing red light bar: park them near burning buildings")
def _(n, P):
    b = EB(P)
    w = van(b, "car_white")
    for s, f in ((1, "x+"), (-1, "x-")):
        b.plate(((w / 2 + 0.02) * s, -0.9, 1.5), 3.4, 0.35, f, "car_red")
    b.plate((0, -2.82, 1.5), 1.9, 0.35, "y-", "car_red")
    b.box((0, 1.2, 2.48), (1.4, 0.3, 0.16), "taillight")
    return b.obj(n)


@model("Car_Police", "vehicle", 250, "white police sedan, black bonnet and boot, blue light bar")
def _(n, P):
    b = EB(P)
    car(b, "car_white", *SEDAN)
    b.plate((0, 1.62, 0.915), 1.6, 1.1, "z+", "car_dark")
    b.plate((0, -1.85, 0.905), 1.6, 0.6, "z+", "car_dark")
    b.box((0, -0.35, 1.5), (1.1, 0.25, 0.14), "siren_blue")
    return b.obj(n)


@model("Truck", "vehicle", 250, "red cab with a silver box trailer, 12 m")
def _(n, P):
    b = EB(P)
    b.box((0, 0.2, 0.8), (2.2, 11.6, 0.4), "car_dark")
    b.prism([(3.8, 0.6), (6.2, 0.6), (6.2, 2.0), (5.8, 3.2), (3.8, 3.2)], -1.25, 1.25, "car_red",
            key_fn=lambda j: "car_dark" if j == 2 else "car_red")
    for s, f in ((1, "x+"), (-1, "x-")):
        b.plate((1.27 * s, 5.2, 2.5), 1.0, 0.8, f, "car_dark")
    b.box((0, -1.2, 2.65), (2.6, 9.2, 3.1), "car_silver")
    wheels(b, 2.5, 0.52, (5.2, 2.6, 1.4, -3.8, -5.0))
    for s in (1, -1):
        b.plate((s * 0.85, 6.22, 1.05), 0.45, 0.2, "y+", "headlight")
        b.plate((s * 1.0, -5.82, 1.35), 0.4, 0.2, "y-", "taillight")
    return b.obj(n)


@model("Bus", "vehicle", 250, "yellow school bus, 11.9 m")
def _(n, P):
    b = EB(P)
    b.box((0, -0.65, 1.8), (2.6, 10.5, 2.7), "bus_yellow")
    b.box((0, -0.65, 2.3), (2.66, 9.6, 0.85), "car_dark")
    b.box((0, 5.3, 1.1), (2.4, 1.4, 1.3), "bus_yellow")
    b.plate((0, 4.62, 2.3), 2.2, 0.95, "y+", "car_dark")
    b.plate((0, -5.92, 2.3), 2.0, 0.85, "y-", "car_dark")
    wheels(b, 2.6, 0.5, (4.3, -3.9))
    for s in (1, -1):
        b.plate((s * 0.85, 6.02, 1.15), 0.4, 0.22, "y+", "headlight")
        b.plate((s * 1.0, -5.92, 1.0), 0.4, 0.2, "y-", "taillight")
    return b.obj(n)


# ----------------------------------------------------------------------- nature
def pine(b, x, y, h, trunk_seg=5, seg=6, key="leaf_pine"):
    r = h * 0.24
    b.cyl((x, y, 0), (x, y, h * 0.3), h * 0.035, seg=trunk_seg, key="trunk")
    for z0, z1, k in ((0.16, 0.62, 1.0), (0.42, 0.82, 0.76), (0.66, 1.0, 0.5)):
        cone(b, x, y, h * z0, h * z1, r * k, key, seg=seg)


@model("Pine", "nature", 120, "pine tree, 11 m; scale 0.7 to 1.4 for variety")
def _(n, P):
    b = EB(P)
    pine(b, 0, 0, 11)
    return b.obj(n)


@model("Tree_Round", "nature", 120, "round leafy tree, 9 m")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    b.cyl((0, 0, 0), (0, 0, 4.0), 0.4, 0.3, seg=5, key="trunk")
    lump(b, (0, 0, 5.8), 3.1, "leaf", rnd, scale=(1, 1, 0.9))
    lump(b, (1.2, 0.6, 7.2), 1.9, "leaf_light", rnd)
    return b.obj(n)


@model("Tree_Oak", "nature", 120, "big broad oak, 12 m tall, 13 m across: for parks and field corners")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    b.cyl((0, 0, 0), (0, 0, 5.0), 0.75, 0.5, seg=5, key="trunk")
    lump(b, (-2.4, 0.5, 7.0), 3.6, "leaf_dark", rnd, scale=(1, 1, 0.8))
    lump(b, (2.6, -0.6, 7.4), 3.8, "leaf", rnd, scale=(1, 1, 0.8))
    lump(b, (0.2, 1.2, 9.4), 3.0, "leaf", rnd, scale=(1, 1, 0.85))
    return b.obj(n)


@model("Poplar", "nature", 120, "tall thin poplar, 17 m: plant in rows along roads and field edges")
def _(n, P):
    b = EB(P)
    b.cyl((0, 0, 0), (0, 0, 3.0), 0.3, seg=5, key="trunk")
    b.cyl((0, 0, 2.2), (0, 0, 8.5), 1.1, 1.8, seg=6, key="leaf_light")
    cone(b, 0, 0, 8.5, 17, 1.8, "leaf_light")
    return b.obj(n)


@model("Bush", "nature", 120, "bush, 3.5 m across, 1.8 m tall")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    lump(b, (-0.5, 0, 0.7), 1.3, "leaf_dark", rnd, scale=(1, 1, 0.8))
    lump(b, (0.8, 0.3, 0.6), 1.0, "leaf", rnd, scale=(1, 1, 0.8))
    return b.obj(n)


@model("Rock", "nature", 120, "grey boulder, 3 m; scale and turn freely")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    lump(b, (0, 0, 0.7), 1.6, "rock", rnd, scale=(1.0, 0.8, 0.75), jitter=0.22)
    return b.obj(n)


@model("Rock_Cluster", "nature", 120, "three boulders, 8 m across")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    lump(b, (-1.5, 0.3, 1.0), 2.4, "rock", rnd, scale=(1.0, 0.8, 0.8), jitter=0.22)
    lump(b, (2.0, -0.6, 0.5), 1.5, "rock", rnd, scale=(1.0, 0.9, 0.7), jitter=0.22)
    lump(b, (1.0, 2.0, 0.3), 1.0, "rock", rnd, scale=(1.0, 0.9, 0.7), jitter=0.22)
    return b.obj(n)


@model("Pine_Clump", "nature", 120, "four pines in one mesh, 13 m across: cheap forest filler, scatter hundreds")
def _(n, P):
    b = EB(P)
    for x, y, h in ((-3.5, -1.5, 10), (2.5, -3.0, 12.5), (3.6, 2.6, 9), (-1.5, 3.4, 11)):
        r = h * 0.25
        b.cyl((x, y, 0), (x, y, h * 0.3), h * 0.035, seg=3, key="trunk")
        cone(b, x, y, h * 0.16, h * 0.7, r, "leaf_pine", seg=5)
        cone(b, x, y, h * 0.5, h, r * 0.62, "leaf_pine", seg=5)
    return b.obj(n)


@model("Tree_Clump", "nature", 120, "three leafy trees in one mesh, 13 m across: cheap woodland filler")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    for x, y, r, key in ((-3.2, -1.0, 2.9, "leaf"), (3.0, -1.8, 3.3, "leaf_dark"), (0.6, 3.2, 2.6, "leaf")):
        b.cyl((x, y, 0), (x, y, r * 1.3), 0.35, seg=3, key="trunk")
        lump(b, (x, y, r * 2.0), r, key, rnd, scale=(1, 1, 0.9))
    return b.obj(n)


@model("Haybale", "nature", 120, "round hay bale, 1.8 m: scatter on fields near the Barn")
def _(n, P):
    b = EB(P)
    b.cyl((-0.75, 0, 0.9), (0.75, 0, 0.9), 0.9, seg=8, key="straw")
    return b.obj(n)


@model("Tree_Burnt", "nature", 120, "burnt dead tree, 8 m: put them round craters")
def _(n, P):
    b = EB(P)
    b.cyl((0, 0, 0), (0.3, 0.1, 5.0), 0.42, 0.22, seg=5, key="scorch")
    b.cyl((0.3, 0.1, 5.0), (-0.4, 0.3, 8.0), 0.2, 0.04, seg=4, key="scorch")
    b.cyl((0.2, 0.05, 3.4), (2.2, -0.4, 5.6), 0.16, 0.04, seg=4, key="scorch")
    b.cyl((0.25, 0.1, 4.2), (-1.6, -0.8, 6.4), 0.14, 0.04, seg=4, key="scorch")
    b.cyl((0.1, 0.0, 2.4), (-0.9, 1.5, 4.0), 0.13, 0.04, seg=4, key="scorch")
    return b.obj(n)


# ----------------------------------------------------------------------- road kit
@model("StreetLamp", "road", 300, "8 m street lamp; the arm and the glowing head reach 2 m toward +Y (Godot -Z), so turn that side to the road. Centred on its pole")
def _(n, P):
    b = EB(P)
    b.cyl((0, 0, 0), (0, 0, 8), 0.14, 0.1, seg=4, key="metal_dark")
    b.box((0, 0.9, 8.0), (0.14, 2.0, 0.14), "metal_dark")
    b.box((0, 1.75, 7.9), (0.5, 0.9, 0.2), "lamp")
    return b.obj(n)


@model("Road_Straight", "road", 300, "20 m of two-lane road, 10 m wide, 0.2 m thick, running along Y (Godot Z); tile it end to end")
def _(n, P):
    b = EB(P)
    b.box((0, 0, 0.1), (10, 20, 0.2), "asphalt")
    for y in (-5, 5):
        b.plate((0, y, 0.215), 0.3, 5.0, "z+", "line_yellow")
    for s in (1, -1):
        b.plate((4.6 * s, 0, 0.215), 0.25, 20.0, "z+", "line_white")
    return b.obj(n)


@model("Road_Cross", "road", 300, "10 x 10 m crossroads tile with zebra crossings; joins four Road_Straight pieces")
def _(n, P):
    b = EB(P)
    b.box((0, 0, 0.1), (10, 10, 0.2), "asphalt")
    for i in range(4):
        a = -3.0 + 2.0 * i
        b.plate((a, 4.2, 0.215), 1.0, 1.2, "z+", "line_white")
        b.plate((a, -4.2, 0.215), 1.0, 1.2, "z+", "line_white")
        b.plate((4.2, a, 0.215), 1.2, 1.0, "z+", "line_white")
        b.plate((-4.2, a, 0.215), 1.2, 1.0, "z+", "line_white")
    return b.obj(n)


@model("Bridge_Segment", "road", 300, "20 m of bridge along Y (Godot Z): road deck top is 6 m up, 12 m wide, one pier in the middle; tile it end to end over water")
def _(n, P):
    b = EB(P)
    b.box((0, 0, 5.5), (12, 20, 1.0), "concrete")
    b.plate((0, 0, 6.02), 10, 20, "z+", "asphalt")
    for y in (-5, 5):
        b.plate((0, y, 6.04), 0.3, 5.0, "z+", "line_yellow")
    for s in (1, -1):
        b.box((5.75 * s, 0, 6.45), (0.4, 20, 0.9), "concrete")
    b.frustum((0, 0), (8, 3.0), (10, 2.2), 0, 5.0, "concrete")
    return b.obj(n)


@model("RoadSign", "road", 300, "green highway sign on two posts, 4.4 m wide, 5.4 m tall; the sign is across X, both faces are painted")
def _(n, P):
    b = EB(P)
    for s in (1, -1):
        b.cyl((1.7 * s, 0, 0), (1.7 * s, 0, 5.2), 0.1, seg=4, key="metal_dark")
    b.box((0, 0, 4.3), (4.4, 0.14, 2.2), "sign_green")
    for f, s in (("y+", 1), ("y-", -1)):
        b.plate((-0.3, 0.09 * s, 4.75), 3.0, 0.3, f, "line_white")
        b.plate((0.2, 0.09 * s, 4.1), 2.6, 0.3, f, "line_white")
        b.plate((-1.0, 0.09 * s, 3.6), 1.4, 0.25, f, "line_white")
    return b.obj(n)


@model("Sign_Gantry", "road", 300, "highway sign bridge over a 10 m road: 15 m wide, 8.5 m tall, two green boards facing +Y (Godot -Z); the road passes under it along Y")
def _(n, P):
    b = EB(P)
    for s in (1, -1):
        b.box((7.0 * s, 0, 3.8), (0.5, 0.5, 7.6), "metal_dark")
    b.box((0, 0, 7.4), (14.5, 0.5, 0.6), "metal_dark")
    for x in (-3.4, 3.4):
        b.box((x, 0.35, 7.3), (5.6, 0.14, 2.4), "sign_green")
        b.plate((x - 0.4, 0.44, 7.8), 3.8, 0.35, "y+", "line_white")
        b.plate((x + 0.3, 0.44, 7.1), 3.2, 0.35, "y+", "line_white")
        b.plate((x + 2.0, 0.44, 6.5), 0.7, 0.5, "y+", "line_yellow")
    return b.obj(n)


@model("Billboard", "road", 300, "roadside billboard, 11 m wide, 11.5 m tall; the lit advert faces +Y (Godot -Z)")
def _(n, P):
    b = EB(P)
    for s in (1, -1):
        b.box((3.5 * s, 0, 3.5), (0.5, 0.5, 7.0), "metal_dark")
    b.box((0, 0, 9.2), (11, 0.4, 4.6), "metal_dark")
    b.plate((0, 0.22, 9.2), 10.4, 4.0, "y+", "blue_paint")
    b.plate((-2.9, 0.25, 9.8), 2.4, 2.0, "y+", "win")
    b.plate((1.6, 0.25, 9.9), 5.4, 0.8, "y+", "line_yellow")
    b.plate((1.2, 0.25, 8.6), 4.6, 0.5, "y+", "win")
    return b.obj(n)


# ----------------------------------------------------------------------- the war
@model("Brood_Pod_Crater", "other", 300, "a crashed Vhorr Brood spore pod, half buried in its crater, 24 m across; green glow. Marker Spore_Vent is where spores or smoke should rise")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    b.revolve([(12, 0.0), (8.8, 1.8), (7.0, 1.2), (5.6, 0.3)], 10, "scorch",
              key_fn=lambda j: "dirt" if j == 0 else "scorch", cap_key="scorch", rnd=rnd, wob=0.08)
    before = set(b.bm.verts)
    b.loft([(-6.0, [(0.0, 0.0)]), (-3.6, ring(5.0, 5.0, 6)), (0.2, ring(6.6, 6.6, 6)), (3.6, ring(5.6, 5.6, 6)),
            (5.8, ring(3.2, 3.2, 6))], "brood_bone",
           key_fn=lambda i, j: "brood_bone" if j % 2 == 0 else "brood_chitin", cap_key="brood_flesh")
    b.turn(before, deg_x=48, move=(0.6, -1.5, 2.6))
    lump(b, (0.6, 2.2, 6.7), 1.9, "brood_glow", rnd, jitter=0.1)        # the pod has split open at the top
    b.plate((4.0, -3.2, 0.36), 2.4, 1.8, "z+", "brood_glow")           # goo on the crater floor
    b.plate((-3.8, 2.4, 0.36), 1.8, 2.2, "z+", "brood_glow")
    for x, y, tx, ty, h in ((8.0, 3.0, 9.6, 3.8, 5.4), (-7.4, -5.2, -8.8, -6.4, 4.4), (-4.4, 7.8, -5.0, 9.4, 3.6)):
        b.cyl((x, y, 1.0), (tx, ty, 1.0 + h), 0.7, 0.0, seg=4, key="brood_bone")
    root = b.obj(n)
    empty("Spore_Vent", (0.6, 2.4, 8.4), root)
    return root


@model("Crater", "other", 300, "blast crater, 13 m across, still glowing in the middle. Marker Smoke_1 is where smoke should rise")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    b.revolve([(6.5, 0.0), (4.6, 1.0), (3.4, 0.6), (2.4, 0.15)], 9, "scorch",
              key_fn=lambda j: "dirt" if j == 0 else "scorch", cap_key="scorch", rnd=rnd, wob=0.1)
    b.plate((0.2, -0.1, 0.2), 1.6, 1.3, "z+", "fire")
    lump(b, (5.2, 3.2, 0.2), 0.7, "rock", rnd, jitter=0.2)
    lump(b, (-5.6, -2.0, 0.15), 0.5, "rock", rnd, jitter=0.2)
    root = b.obj(n)
    empty("Smoke_1", (0, 0, 0.6), root)
    return root


@model("Building_Ruin", "other", 300, "a bombed apartment block on fire, 22 x 12 m. Markers Smoke_1..3 sit on the flames: add smoke there")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    b.box((0, 0, 4.8), (22, 12, 9.6), "wall_tan")
    b.box((-6.5, 0, 12.4), (9, 12, 5.6), "wall_tan")
    b.prism([(-6, 9.6), (6, 9.6), (6, 14.2), (-6, 10.8)], -2.0, 3.2, "wall_tan")
    b.box((10.7, 1.5, 11.6), (0.6, 6, 4.0), "wall_tan")
    b.plate((7.0, 0, 9.63), 7.0, 11.4, "z+", "scorch")
    b.plate((5.5, 6.06, 7.6), 8.0, 3.6, "y+", "scorch")
    b.plate((6.5, -6.06, 7.2), 7.0, 4.2, "y-", "scorch")
    b.plate((11.06, 0, 7.6), 8.0, 3.6, "x+", "scorch")
    b.facade("y+", 6.1, -10.4, 10.4, 5, 2.0, 3.1, 3, 2.4, 1.5, rnd, lit=0.25, keys=("glass", "fire"))
    b.facade("y-", -6.1, -10.4, 10.4, 5, 2.0, 3.1, 3, 2.4, 1.5, rnd, lit=0.25, keys=("glass", "fire"))
    b.win_row("y+", 6.1, -10.4, -2.6, 2, 12.6, 2.4, 1.5, "glass")
    fires = ((7.2, 0.5, 9.6, 7.8, 0.5, 15.5, 2.3), (4.6, -3.2, 9.6, 4.2, -3.2, 13.2, 1.5), (-6.5, 2, 15.2, -6.2, 2, 18.6, 1.4))
    for x, y, z, tx, ty, tz, r in fires:
        b.cyl((x, y, z), (tx, ty, tz), r, 0.0, seg=4, key="fire")
    lump(b, (8.5, 7.4, 0.5), 1.2, "wall_tan", rnd, jitter=0.25)
    lump(b, (4.5, 7.2, 0.3), 0.9, "wall_tan", rnd, jitter=0.25)
    root = b.obj(n)
    for i, f in enumerate(fires):
        empty(f"Smoke_{i + 1}", (f[3], f[4], f[5]), root)
    return root


@model("House_Burning", "other", 300, "House_Gable with half its roof gone and fire inside. Marker Smoke_1 is on the flames")
def _(n, P):
    b = EB(P)
    b.box((0, 0, 1.5), (9, 7, 3), "wall_cream")
    b.prism([(-3.9, 2.95), (3.9, 2.95), (0, 5.3)], -4.75, 0.2, "roof_red", cap_key="wall_cream")
    b.prism([(-3.5, 3.0), (-1.2, 3.0), (-3.5, 4.4)], 0.2, 4.5, "wall_cream")         # what is left of the back wall
    b.plate((2.35, 0, 3.03), 4.2, 6.8, "z+", "scorch")
    b.plate((2.4, 3.56, 2.2), 3.6, 1.5, "y+", "scorch")
    b.plate((4.56, 0, 2.2), 5.0, 1.5, "x+", "scorch")
    b.plate((-2.0, 3.57, 1.05), 1.0, 2.1, "y+", "door")
    b.win_row("y+", 3.58, -0.5, 4.2, 2, 1.7, 1.3, 1.1, "fire")
    b.win_row("y-", -3.56, -4.2, 4.2, 3, 1.7, 1.3, 1.1, "glass")
    b.plate((4.58, 0, 1.7), 1.3, 1.1, "x+", "fire")
    b.cyl((2.6, 0.4, 3.0), (2.9, 0.4, 7.4), 1.6, 0.0, seg=4, key="fire")
    b.cyl((1.2, -1.6, 3.0), (1.0, -1.6, 5.6), 0.9, 0.0, seg=4, key="fire")
    root = b.obj(n)
    empty("Smoke_1", (2.9, 0.4, 7.4), root)
    return root


@model("Car_Wreck", "other", 300, "burnt-out sedan with a small fire on the bonnet. Marker Smoke_1")
def _(n, P):
    b = EB(P)
    car(b, "scorch", *SEDAN, lit=False)
    b.cyl((0.2, 1.5, 0.85), (0.3, 1.5, 2.2), 0.5, 0.0, seg=4, key="fire")
    root = b.obj(n)
    empty("Smoke_1", (0.3, 1.5, 2.2), root)
    return root


@model("Grid_Radar", "other", 300, "Grid Defenders radar post, 15 m. The child mesh 'Dish' has its origin on the mast: spin it around Godot Y")
def _(n, P):
    b = EB(P)
    b.cyl((0, 0, 0), (0, 0, 4), 5.2, 4.6, seg=8, key="grid_hull")
    b.cyl((0, 0, 2.6), (0, 0, 3.2), 5.0, 4.9, seg=8, key="grid_glow")
    b.cyl((0, 0, 4), (0, 0, 9.4), 1.0, 0.7, seg=6, key="grid_dark")
    b.plate((0, 4.6, 1.3), 2.0, 2.4, "y+", "grid_dark")
    root = b.obj(n)
    d = EB(P)
    k = 0.7071
    d.box((0, 0, 0.3), (1.6, 1.6, 0.9), "grid_dark")
    faces = d.cyl((0, 0.7 * k, 0.9 + 0.7 * k), (0, 2.6 * k, 0.9 + 2.6 * k), 0.8, 5.2, seg=10, key="grid_dark")
    big = max(faces, key=lambda f: f.calc_area() if len(f.verts) > 4 else 0)       # the open face of the dish
    big.material_index = d._idx("grid_hull")
    d.cyl((0, 2.6 * k, 0.9 + 2.6 * k), (0, 5.0 * k, 0.9 + 5.0 * k), 0.14, seg=3, key="grid_hull")
    d.box((0, 5.0 * k, 0.9 + 5.0 * k), (0.5, 0.5, 0.5), "grid_glow")
    dish = d.obj("Dish", root)
    dish.location = (0, 0, 9.4)
    return root


@model("Grid_FlakGun", "other", 300, "Grid Defenders anti-air gun, twin barrels aimed up and forward. Markers Muzzle_L and Muzzle_R are the barrel tips: fire tracers from them")
def _(n, P):
    b = EB(P)
    b.cyl((0, 0, 0), (0, 0, 1.2), 3.4, 3.0, seg=8, key="grid_hull")
    b.box((0, -0.2, 2.3), (3.4, 3.8, 2.2), "grid_hull")
    b.box((0, 1.72, 2.5), (3.0, 0.1, 0.35), "grid_glow")
    b.box((0, -1.2, 3.7), (2.4, 1.6, 0.8), "grid_dark")
    for s in (1, -1):
        b.cyl((0.85 * s, 0.2, 3.0), (0.85 * s, 3.8, 7.0), 0.3, 0.24, seg=6, key="grid_dark")
    root = b.obj(n)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.85 * s, 3.8, 7.0), root)
    return root


@model("Brood_Growth", "other", 300, "Vhorr Brood infestation: bone spikes and glowing sacs on a flesh mound, 9 m across. Scatter round pods and on rooftops")
def _(n, P):
    rnd = random.Random(n)
    b = EB(P)
    lump(b, (0, 0, 0.2), 3.2, "brood_flesh", rnd, scale=(1.2, 1.0, 0.45))
    for x, y, tx, ty, h, r in ((1.6, 0.6, 3.4, 1.4, 7.0, 0.8), (-1.8, 1.0, -3.6, 2.4, 5.2, 0.65),
                               (-0.6, -1.8, -1.2, -3.8, 4.4, 0.6), (2.2, -1.8, 3.6, -3.2, 3.0, 0.5)):
        b.cyl((x, y, 0.4), (tx, ty, h), r, 0.0, seg=5, key="brood_bone")
    lump(b, (0.2, 0.2, 1.9), 1.2, "brood_glow", rnd, jitter=0.08)
    lump(b, (-2.6, -1.0, 1.0), 0.8, "brood_glow", rnd, jitter=0.08)
    lump(b, (2.6, 1.6, 0.9), 0.7, "brood_glow", rnd, jitter=0.08)
    return b.obj(n)


@model("Sailboat", "other", 300, "white sailboat with a red jib, 7.5 m long, 9.6 m mast, for the lakes; z = 0 is the waterline (sink it 0.3 m)")
def _(n, P):
    b = EB(P)
    sec = lambda w: [(-w, 1.0), (w, 1.0), (w * 0.55, 0.0), (-w * 0.55, 0.0)]
    b.loft([(-3.5, sec(1.1)), (1.2, sec(1.35)), (4.0, [(0.0, 1.0)])], "wall_white",
           key_fn=lambda i, j: "trunk" if j == 0 else "wall_white", cap_key="wall_white")
    b.box((0, -0.9, 1.35), (1.5, 2.0, 0.7), "wall_white")
    b.cyl((0, 0.6, 1.0), (0, 0.6, 9.6), 0.08, seg=3, key="trunk")
    b.prism([(0.45, 1.9), (-3.2, 1.9), (0.45, 9.2)], -0.04, 0.04, "wall_white")
    b.prism([(0.75, 1.5), (3.8, 1.2), (0.75, 8.6)], -0.04, 0.04, "red_paint")
    return b.obj(n)


# ======================================================================= render, export, sheets
def model_meshes(root):
    return [root] + [o for o in root.children_recursive if o.type == "MESH"]


def day_world():
    """Daylight backdrop for the pictures (the kit's own world is a space sky)."""
    setup_world()
    for nd in scene.world.node_tree.nodes:
        if nd.type == "VALTORGB":
            e = nd.color_ramp.elements
            e[0].position, e[0].color = 0.3, hexcol("#a9c3d8")
            e[1].position, e[1].color = 0.8, hexcol("#4f7fb8")
        elif nd.type == "BACKGROUND" and abs(nd.inputs["Strength"].default_value - 0.55) < 0.01:
            nd.inputs["Strength"].default_value = 0.9


def render(name, root, res=(480, 360)):
    ground = bpy.data.meshes.new("Ground")
    gb = bmesh.new()
    bmesh.ops.create_grid(gb, x_segments=1, y_segments=1, size=2000)
    gb.to_mesh(ground)
    gb.free()
    gob = bpy.data.objects.new("Ground", ground)
    gob.location = (0, 0, -0.01)
    ground.materials.append(make_mat("Ground", "#6f9450", 0.0, 0.95))
    scene.collection.objects.link(gob)
    root.rotation_euler = (0, 0, math.radians(180 - 38))
    bpy.context.view_layer.update()
    lo, hi = bounds(model_meshes(root))
    c = (lo + hi) / 2
    radius = (hi - lo).length / 2
    cam = make_camera(50)
    cam.data.clip_start = max(0.05, radius * 0.02)
    cam.data.clip_end = 5000
    vfov = 2 * math.atan(math.tan(math.radians(19.8)) * res[1] / res[0])
    d = radius / math.sin(vfov / 2) * 1.08
    el = math.radians(24)
    aim(cam, (c.x, c.y - d * math.cos(el), c.z + d * math.sin(el)), c)
    r = scene.render
    r.resolution_x, r.resolution_y = res
    r.filepath = os.path.join(OUT_PNG, f"{name}.png")
    bpy.ops.render.render(write_still=True)
    root.rotation_euler = (0, 0, 0)
    bpy.data.objects.remove(gob, do_unlink=True)


def export(path, root):
    bpy.ops.object.select_all(action="DESELECT")
    for o in [root] + list(root.children_recursive):
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=False,
                              export_cameras=False, export_lights=False, export_yup=True)


def godot(v):
    """Blender (x, y, z) -> Godot (x, y, z): Y up, front is -Z."""
    return [round(v[0], 2), round(v[2], 2), round(-v[1], 2)]


def describe(m, root):
    meshes = model_meshes(root)
    lo, hi = bounds(meshes)
    size = hi - lo
    mats = sorted({s.material.name for o in meshes for s in o.material_slots})
    d = {"name": m["name"], "file": f"assets/earth3d/{m['name']}.glb", "kind": m["kind"],
         "size_m": [round(size.x, 1), round(size.z, 1), round(size.y, 1)],
         "meshes": len(meshes), "materials": len(mats), "material_names": mats,
         "tris": sum(tris(o) for o in meshes), "budget": m["budget"], "notes": m["notes"]}
    parts = {o.name: godot(o.location) for o in meshes[1:]}
    marks = {o.name: godot(o.location) for o in root.children_recursive if o.type == "EMPTY"}
    if parts:
        d["parts"] = parts          # child meshes and where their pivot is (Godot axes)
    if marks:
        d["markers"] = marks        # empty nodes inside the .glb (Godot axes)
    d["min_z"] = round(lo.z, 3)
    d["center_off"] = [round((lo.x + hi.x) / 2, 2), round((lo.y + hi.y) / 2, 2)]
    return d


FONT = "C\\:/Windows/Fonts/consola.ttf"


def sheet(names, info, out, cols):
    """Label every picture (name, triangles, size) and tile them into one contact sheet with ffmpeg."""
    names = [n for n in names if os.path.exists(os.path.join(OUT_PNG, f"{n}.png"))]
    if not names:
        return
    tmp = tempfile.mkdtemp(prefix="earth_sheet_")
    for i, n in enumerate(names):
        d = info.get(n, {})
        s = d.get("size_m", [0, 0, 0])
        low = f"{d.get('tris', 0)} tris  {s[0]}x{s[1]}x{s[2]} m  {d.get('materials', 0)} mats"
        box = "fontcolor=white:box=1:boxcolor=black@0.55:boxborderw=4"
        vf = (f"drawtext=fontfile='{FONT}':text='{n}':x=8:y=8:fontsize=20:{box},"
              f"drawtext=fontfile='{FONT}':text='{low}':x=8:y=h-24:fontsize=15:{box}")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", os.path.join(OUT_PNG, f"{n}.png"), "-vf", vf,
                        os.path.join(tmp, f"t_{i:03d}.png")], check=True)
    rows = (len(names) + cols - 1) // cols
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "1", "-i", os.path.join(tmp, "t_%03d.png"),
                    "-vf", f"tile={cols}x{rows}:padding=4:color=0x101418", "-frames:v", "1", "-update", "1", out],
                   check=True)
    shutil.rmtree(tmp, ignore_errors=True)
    print("SHEET", out)


pick = arg("--only", "all").split(",")
info = {}
if os.path.exists(MANIFEST):
    try:
        info = {d["name"]: d for d in json.load(open(MANIFEST, encoding="utf-8"))["models"]}
    except Exception:
        info = {}
bad = []
for m in MODELS:
    if "all" not in pick and m["name"] not in pick and m["kind"] not in pick:
        continue
    reset()
    day_world(); setup_lights(); setup_render(); setup_bloom()
    root = m["fn"](m["name"], palette())
    bpy.context.view_layer.update()
    d = describe(m, root)
    info[m["name"]] = d
    flag = ""
    if d["tris"] > m["budget"]:
        flag += " OVER-BUDGET"
    if d["min_z"] < -0.001:
        flag += " UNDERGROUND"
    if abs(d["center_off"][0]) > 0.6 or abs(d["center_off"][1]) > 0.6:
        flag += " off-centre"
    if "OVER" in flag or "UNDER" in flag:
        bad.append(m["name"] + flag)
    print("STATS", m["name"], d["tris"], "tris", d["size_m"], d["meshes"], "mesh", d["materials"], "mats",
          "centre", d["center_off"], flag)
    if "--no-export" not in argv:
        export(os.path.join(OUT_GLB, f"{m['name']}.glb"), root)
    if "--no-render" not in argv:
        render(m["name"], root)

order = [m["name"] for m in MODELS]
info = {n: info[n] for n in order if n in info}
if "--no-export" not in argv:
    out = {"about": "Earth scenery kit, made by tools/blender/earth_props.py. Sizes and positions are in Godot axes "
                    "(x width, y height, z depth; front is -Z), in metres. Every model stands on y = 0.",
           "models": [{k: v for k, v in d.items() if k not in ("min_z", "center_off")} for d in info.values()]}
    with open(MANIFEST, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1)
    print("MANIFEST", MANIFEST)
if "--no-render" not in argv or "--sheets" in argv:
    for kind in ("building", "vehicle", "nature", "road", "other"):
        sheet([m["name"] for m in MODELS if m["kind"] == kind], info, os.path.join(OUT_PNG, f"sheet_{kind}.png"), 5)
    sheet(order, info, os.path.join(OUT_PNG, "contact_sheet.png"), 8)
print("DONE", len(info), "models;", "problems:", bad or "none")
