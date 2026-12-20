"""Sample enemy ships for the four proposed alien factions (design/alien_factions/factions.json), 2 per faction.

Run headless with Blender 5.3 (BelowNormal priority is set by the caller):
  blender -b --factory-startup -t 4 --python tools/blender/alien_ships.py -- [--ship gnasher,cipher] [--samples 32]
          [--no-render] [--lineups]

Conventions match the pilot ships: Blender +Y = nose (Godot -Z), +Z = up, 1 unit = 1 m, markers Muzzle_L/R,
EngineGlow*, FX_* flames. Outputs:
  assets/enemies3d/<faction>_<ship>.glb   design/alien_factions/ships/<ship>_*.png
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
exec(compile(open(os.path.join(HERE, "ship_kit.py"), encoding="utf-8").read(), "ship_kit.py", "exec"))

OUT_GLB = os.path.join(GAME, "assets", "enemies3d")
OUT_PNG = os.path.join(GAME, "design", "alien_factions", "ships")
os.makedirs(OUT_GLB, exist_ok=True)
os.makedirs(OUT_PNG, exist_ok=True)


def rot_new(b, before, deg_x=0.0, deg_y=0.0, deg_z=0.0, move=(0, 0, 0)):
    """Rotate (X then Y then Z) and move the verts added to b since `before`."""
    m = (Matrix.Translation(Vector(move)) @ Matrix.Rotation(math.radians(deg_z), 4, "Z")
         @ Matrix.Rotation(math.radians(deg_y), 4, "Y") @ Matrix.Rotation(math.radians(deg_x), 4, "X"))
    xform_new(b, before, m)


def oct_sec(y, w, h, cz=0.0):
    return (y, ring(w, h, 8, 0.0, cz))


# ======================================================================= THE VHORR BROOD (living ships)
def brood_mats(p):
    return mm(p, {
        "bone": ("#d8cfb0", 0.05, 0.55), "chitin": ("#3a2f2a", 0.2, 0.35), "dark": ("#1d1714", 0.2, 0.5),
        "flesh": ("#b4506a", 0.0, 0.6), "membrane": ("#c98aa0", 0.0, 0.4, 0.4, "#9dff3a", 0.6),
        "glow": ("#c8ff7a", 0.0, 0.3, 9.0, "#9dff3a"), "engine": ("#d8ffb0", 0.0, 0.3, 10.0, "#9dff3a"),
        "flame": ("#b8ff6a", 0.0, 0.5, 7.0, "#7dff2a"),
    })


def build_gnasher():
    M = brood_mats("Gnasher")
    root = empty("Brood_Gnasher", size=1.0)
    # segmented carapace: wide and narrow rings alternate so it reads as plates
    secs = [(-2.2, [(0.0, 0.05)])]
    for i, y in enumerate([-1.9, -1.55, -1.3, -0.95, -0.7, -0.3, -0.05, 0.4, 0.65, 1.0]):
        k = 1.0 - abs(y + 0.3) * 0.22
        wide = i % 2 == 1
        secs.append(oct_sec(y, (1.35 if wide else 1.1) * k, (0.8 if wide else 0.62) * k, 0.05))
    b = MB(M)
    b.loft(secs, "chitin", key_fn=lambda i, j: ("bone" if j in (1, 2) else "chitin") if i % 2 == 0 else
           ("chitin" if j in (1, 2) else "dark"), cap_key="dark")
    # head with eyes
    b.sphere((0, 1.25, 0.05), 0.45, "chitin", seg=10, rings=6, scale=(1.2, 0.9, 0.8))
    b.obj("Carapace", root)
    b = MB(M)
    for s in (1, -1):
        b.sphere((0.26 * s, 1.55, 0.2), 0.1, "glow", seg=8, rings=4)
        b.sphere((0.12 * s, 1.62, 0.28), 0.06, "glow", seg=6, rings=3)
    # belly acid sac and glowing veins along the sides
    b.sphere((0, -0.4, -0.35), 0.42, "glow", seg=10, rings=6, scale=(1.1, 1.7, 0.7))
    b.obj("Glow_Sac", root)
    # mandibles: hooked bone blades curling forward and in
    b = MB(M)
    b.strip([(0.38, 1.35, -0.05), (0.78, 1.9, -0.05), (0.72, 2.5, -0.04), (0.42, 2.95, -0.02), (0.14, 3.1, 0.0)],
            [0.32, 0.3, 0.24, 0.15, 0.04], 0.12, "bone", edge_key="chitin")
    # legs: three bent spikes on each side underneath
    for k, y in enumerate((0.55, -0.15, -0.85)):
        b.cyl((0.42, y, -0.2), (0.95, y + 0.15, -0.55), 0.06, 0.04, seg=5, key="dark")
        b.cyl((0.95, y + 0.15, -0.55), (1.05, y + 0.35, -0.95), 0.04, 0.01, seg=5, key="bone")
    # back spines
    for k, y in enumerate((0.55, 0.0, -0.6, -1.2)):
        b.cyl((0.18, y, 0.35), (0.3, y - 0.35, 0.85 - k * 0.1), 0.06, 0.0, seg=5, key="bone")
    b.mirror_x()
    b.obj("Mandibles_Legs", root)
    # four membrane wings, canted up, veined edge in bone
    b = MB(M)
    for y0, span, cant in ((0.35, 2.1, 6), (-0.75, 1.7, 12)):
        before = set(b.bm.verts)
        wing = [(0.0, 0.25), (span, -0.25), (span * 0.92, -0.75), (0.0, -0.55)]
        b.slab(wing, 0.0, 0.03, "membrane", "bone", bot_key="membrane", inset=(0.8, 0.6), raise_=0.01, lower=0.01)
        b.strip([(0.0, 0.25, 0.02), (span * 0.5, 0.05, 0.03), (span, -0.25, 0.02)], 0.07, 0.06, "bone")
        rot_new(b, before, deg_y=-cant, move=(0.45, y0, 0.25))
    b.mirror_x()
    b.obj("Wings", root)
    # tail vent glow
    b = MB(M)
    b.cyl((0, -2.05, 0.05), (0, -2.12, 0.05), 0.2, seg=8, key="engine")
    b.obj("Engine_Glow", root)
    b = MB(M)
    b.cyl((0, -2.13, 0.05), (0, -3.1, 0.05), 0.18, 0.01, seg=8, key="flame")
    b.obj("FX_Flame", root)
    empty("EngineGlow", (0, -2.13, 0.05), root)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.16 * s, 3.1, 0.0), root)
    return root


def build_broodmaw():
    M = brood_mats("Broodmaw")
    root = empty("Brood_Broodmaw", size=2.0)
    # the swollen body: a lumpy egg, flesh underneath, chitin on top
    secs = [(-6.0, [(0.0, 0.6)])]
    prof = [(-5.6, 1.4, 1.2), (-4.8, 2.6, 2.2), (-3.6, 3.6, 3.0), (-2.2, 4.2, 3.5), (-0.6, 4.4, 3.6), (1.0, 4.1, 3.3),
            (2.4, 3.4, 2.7), (3.5, 2.5, 2.0), (4.3, 1.9, 1.6)]
    for y, w, h in prof:
        secs.append((y, ring(w, h, 12, 0.0, 0.3)))
    b = MB(M)
    b.loft(secs, "flesh", key_fn=lambda i, j: "chitin" if j in (2, 3) else ("dark" if j in (0, 5, 6, 11) else "flesh"),
           cap_key="dark")
    # head with a round maw and four big mandibles
    b.loft([(4.2, ring(1.9, 1.6, 12, 0, 0.3)), (5.0, ring(2.1, 1.8, 12, 0, 0.3)), (5.3, ring(1.2, 1.0, 12, 0, 0.3)),
            (5.1, ring(0.8, 0.7, 12, 0, 0.3))], "chitin", cap_key="dark")
    b.obj("Body", root)
    b = MB(M)
    b.cyl((0, 5.0, 0.3), (0, 5.12, 0.3), 0.55, seg=12, key="glow")   # throat glow
    # egg pods along the back, two rows
    for k in range(5):
        y = 2.0 - k * 1.45
        for s in (1, -1):
            b.sphere((0.95 * s, y, 2.15 - abs(y + 0.6) * 0.18), 0.42, "glow", seg=10, rings=6, scale=(1, 1.25, 0.9))
    b.obj("Glow_Pods", root)
    b = MB(M)
    # bone ribs arching over the body
    for y in (2.8, 1.5, 0.2, -1.1, -2.4, -3.6):
        w = next(pw for py, pw, _ in reversed(prof) if py <= y + 0.7) if y > -5 else 2.0
        r = w / 2 + 0.15
        path = [(r * math.cos(a), y, 0.3 + r * 0.85 * math.sin(a)) for a in [math.radians(d) for d in range(-30, 211, 30)]]
        b.strip(path, 0.34, 0.22, "bone", edge_key="chitin")
    b.obj("Ribs", root)
    b = MB(M)
    for s in (1,):
        for zs in (1, -1):
            b.strip([(0.55, 5.0, 0.3 + 0.55 * zs), (1.4, 5.9, 0.3 + 0.9 * zs), (1.2, 6.9, 0.3 + 0.7 * zs),
                     (0.5, 7.4, 0.3 + 0.25 * zs)], [0.5, 0.45, 0.32, 0.06], 0.2, "bone", edge_key="chitin")
    # trailing tentacles
    for x0, z0 in ((0.9, -0.3), (0.4, 0.9)):
        b.strip([(x0, -5.4, z0), (x0 + 0.4, -6.6, z0 - 0.3), (x0 + 0.1, -7.8, z0 - 0.1), (x0 + 0.6, -9.0, z0 + 0.2)],
                [0.45, 0.36, 0.24, 0.05], 0.3, "chitin", edge_key="flesh")
    # small membrane fins along the belly
    for y in (1.0, -1.0, -3.0):
        b.cyl((1.9, y, -0.6), (2.6, y - 0.6, -1.4), 0.12, 0.0, seg=5, key="bone")
    b.mirror_x()
    b.obj("Mandibles_Tentacles", root)
    b = MB(M)
    b.cyl((0, -5.95, 0.6), (0, -6.05, 0.6), 0.35, seg=8, key="engine")
    b.obj("Engine_Glow", root)
    empty("EngineGlow", (0, -6.05, 0.6), root)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.5 * s, 7.4, 0.3), root)
    for k in range(5):
        empty(f"Spawn_{k}", (0, 2.0 - k * 1.45, 2.6), root)
    return root


# ======================================================================= THE NULL CONCORD (machines)
def null_mats(p):
    return mm(p, {
        "obsidian": ("#101114", 0.6, 0.12), "gun": ("#3c4048", 0.8, 0.3), "edge": ("#e8e8e8", 0.3, 0.3, 1.5, "#ffffff"),
        "red": ("#ff4a4a", 0.0, 0.3, 14.0, "#ff2a2a"), "beam": ("#ff6a6a", 0.0, 0.3, 9.0, "#ff2a2a"),
        "engine": ("#ffb0b0", 0.0, 0.3, 10.0, "#ff2a2a"), "flame": ("#ff8080", 0.0, 0.5, 5.0, "#ff2a2a"),
    })


def octa(b, c, rx, ry, rz, key, edge_key=None):
    """Octahedron centred at c (radii rx, ry, rz), faces alternating key / edge_key."""
    x, y, z = c
    secs = [(y + ry, [(x, z)]), (y, [(x + rx, z), (x, z + rz), (x - rx, z), (x, z - rz)]), (y - ry, [(x, z)])]
    b.loft(secs, key, key_fn=(lambda i, j: edge_key if j % 2 == 0 else key) if edge_key else None)


def build_cipher():
    M = null_mats("Cipher")
    root = empty("Null_Cipher", size=1.0)
    b = MB(M)
    octa(b, (0, 0.1, 0), 0.75, 1.25, 0.75, "obsidian", "gun")
    b.obj("Core", root)
    b = MB(M)
    b.sphere((0, 1.0, 0), 0.24, "red", seg=10, rings=6, scale=(1, 0.6, 1))   # the eye on the nose
    # red light seams holding the blades to the core
    for a in (45, 135, 225, 315):
        r = math.radians(a)
        d = Vector((math.cos(r), 0, math.sin(r)))
        b.cyl(tuple(d * 0.55 + Vector((0, 0.1, 0))), tuple(d * 1.45 + Vector((0, 0.1, 0))), 0.025, seg=4, key="beam")
    b.obj("Eye_Beams", root)
    # four blade segments floating around it, each a thin black kite with a white edge
    b = MB(M)
    for a in (45, 135, 225, 315):
        before = set(b.bm.verts)
        blade = [(0.0, 1.5), (0.22, 0.2), (0.0, -1.3), (-0.22, 0.2)]
        b.slab(blade, -0.06, 0.12, "obsidian", "edge", bot_key="gun", inset=(0.5, 0.85), raise_=0.05, lower=0.05)
        rot_new(b, before, deg_y=a + 90, move=(1.65 * math.cos(math.radians(a)), 0.1, 1.65 * math.sin(math.radians(a))))
    b.obj("Blades", root)
    b = MB(M)
    b.cyl((0, -1.2, 0), (0, -1.26, 0), 0.22, seg=4, key="engine")
    b.obj("Engine_Glow", root)
    b = MB(M)
    b.cyl((0, -1.27, 0), (0, -2.0, 0), 0.16, 0.01, seg=4, key="flame")
    b.obj("FX_Flame", root)
    empty("EngineGlow", (0, -1.27, 0), root)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (1.17 * s, 1.6, 1.17), root)
    return root


def build_monolith():
    M = null_mats("Monolith")
    root = empty("Null_Monolith", size=2.0)
    b = MB(M)
    b.box((0, 0, 0), (2.6, 1.4, 8.0), "obsidian", bevel=0.05)
    b.obj("Slab", root)
    b = MB(M)
    # hairline white edges down the front corners
    for s in (1, -1):
        b.box((1.31 * s, 0.71, 0), (0.05, 0.05, 7.9), "edge")
        b.box((1.31 * s, -0.71, 0), (0.05, 0.05, 7.9), "edge")
    b.box((0, 0.71, 3.98), (2.6, 0.05, 0.05), "edge")
    b.box((0, 0.71, -3.98), (2.6, 0.05, 0.05), "edge")
    b.obj("Edges", root)
    b = MB(M)
    b.cyl((0, 0.7, 1.6), (0, 0.95, 1.6), 0.85, 0.7, seg=16, key="gun")
    b.cyl((0, 0.95, 1.6), (0, 1.02, 1.6), 0.55, seg=16, key="red")
    # thin red slots down the face
    for k in range(5):
        b.box((0, 0.72, 0.2 - k * 0.7), (1.4 - k * 0.2, 0.04, 0.08), "beam")
    b.obj("Eye", root)
    # a ring of floating shards (in the XZ plane, facing forward), each tied to the slab by a red beam
    b = MB(M)
    n = 14
    for k in range(n):
        a = 2 * math.pi * k / n
        if k in (0, 7):
            continue
        c = Vector((5.0 * math.cos(a), -0.2, 5.0 * math.sin(a)))
        before = set(b.bm.verts)
        octa(b, (0, 0, 0), 0.32, 0.55, 0.9, "obsidian", "gun")
        rot_new(b, before, deg_y=-math.degrees(a) + 90, move=tuple(c))
    b.obj("Shards", root)
    b = MB(M)
    for k in (2, 5, 9, 12):
        a = 2 * math.pi * k / n
        c = Vector((4.6 * math.cos(a), -0.2, 4.6 * math.sin(a)))
        d = c.normalized()
        b.cyl(tuple(Vector((d.x * 1.3, -0.2, d.z * 3.0))), tuple(c), 0.04, seg=4, key="beam")
    b.obj("Beams", root)
    b = MB(M)
    for s in (1, -1):
        b.cyl((0.7 * s, -0.7, -3.0), (0.7 * s, -0.78, -3.0), 0.35, seg=4, key="engine")
    b.obj("Engine_Glow", root)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"EngineGlow_{side}", (0.7 * s, -0.78, -3.0), root)
        empty(f"Muzzle_{side}", (0.3 * s, 1.05, 1.6), root)
    return root


# ======================================================================= THE RUSTMAW CLANS (scrap raiders)
def rust_mats(p):
    return mm(p, {
        "rust": ("#8a4b2a", 0.4, 0.75), "rust2": ("#6e3b22", 0.4, 0.8), "steel": ("#6b6f74", 0.85, 0.45),
        "dark": ("#24221f", 0.6, 0.6), "yellow": ("#f2b91f", 0.2, 0.6), "red": ("#b3202a", 0.2, 0.6),
        "teeth": ("#efe6d2", 0.1, 0.5), "engine": ("#ffd29a", 0.0, 0.3, 12.0, "#ff8a1f"),
        "flame": ("#ffb060", 0.0, 0.5, 8.0, "#ff6a1a"),
    })


def hazard(b, c, size, n, axis="x"):
    """A strip of yellow/black hazard blocks."""
    x, y, z = c
    sx, sy, sz = size
    for k in range(n):
        f = (k + 0.5) / n - 0.5
        pos = (x + f * sx, y, z) if axis == "x" else (x, y + f * sy, z)
        sz_ = (sx / n * 0.98, sy, sz) if axis == "x" else (sx, sy / n * 0.98, sz)
        b.box(pos, sz_, "yellow" if k % 2 == 0 else "dark")


def shark_mouth(b, y0, y1, x, z, n):
    """Painted jaw: a red band with white teeth triangles, on the +X side."""
    b.box((x, (y0 + y1) / 2, z), (0.03, y1 - y0, 0.22), "red")
    for k in range(n):
        y = y0 + (y1 - y0) * (k + 0.5) / n
        zt = 0.11 if k % 2 == 0 else -0.11
        b.cyl((x + 0.03, y, z + zt), (x + 0.03, y, z), 0.07, 0.0, seg=4, key="teeth")


def build_gutter():
    M = rust_mats("Gutter")
    root = empty("Rustmaw_Gutter", size=1.0)
    b = MB(M)
    hull = [(0.0, 2.4), (0.55, 1.3), (0.95, -0.2), (0.85, -1.4), (-0.85, -1.4), (-0.95, -0.2), (-0.55, 1.3)]
    b.slab(hull, -0.25, 0.42, "rust", "rust2", bot_key="dark", inset=(0.6, 0.7), raise_=0.12, lower=0.06)
    b.box((0.25, 0.2, 0.32), (0.5, 0.9, 0.12), "steel", rot=(0, 0, 8))            # bolted-on plates
    b.box((-0.3, -0.6, 0.3), (0.55, 0.6, 0.1), "rust2", rot=(0, 0, -11))
    b.box((0.0, 1.1, 0.24), (0.42, 0.5, 0.18), "dark")                             # cockpit cage
    b.obj("Hull", root)
    b = MB(M)
    hazard(b, (0, -1.0, 0.31), (1.2, 0.18, 0.06), 6)
    shark_mouth(b, 1.0, 2.1, 0.62, -0.02, 6)
    before = set(b.bm.verts)
    shark_mouth(b, 1.0, 2.1, 0.62, -0.02, 6)
    xform_new(b, before, Matrix.Scale(-1.0, 4, Vector((1, 0, 0))))   # the same mouth on the left side
    b.obj("Paint", root)
    b = MB(M)
    # the too-big engine
    b.cyl((0, -1.3, 0.05), (0, -2.6, 0.05), 0.62, 0.7, seg=10, key="steel")
    b.cyl((0, -1.6, 0.05), (0, -1.8, 0.05), 0.74, seg=10, key="rust")
    b.cyl((0, -2.6, 0.05), (0, -2.75, 0.05), 0.72, 0.6, seg=10, key="dark")
    # saw blade on the right
    b.cyl((1.05, 0.6, 0.0), (1.13, 0.6, 0.0), 0.62, seg=16, key="steel")
    for k in range(12):
        a = 2 * math.pi * k / 12
        b.box((1.09, 0.6 + 0.66 * math.cos(a), 0.66 * math.sin(a)), (0.05, 0.14, 0.14), "steel",
              rot=(math.degrees(a) + 45, 0, 0))
    b.cyl((0.85, 0.6, 0.0), (1.12, 0.6, 0.0), 0.1, seg=6, key="dark")
    # harpoon on the left
    b.cyl((-1.0, -0.6, 0.0), (-1.0, 1.6, 0.0), 0.09, seg=6, key="dark")
    b.cyl((-1.0, 1.6, 0.0), (-1.0, 2.15, 0.0), 0.16, 0.0, seg=6, key="steel")
    b.cyl((-0.8, -0.4, 0.0), (-1.0, -0.4, 0.0), 0.2, seg=6, key="yellow")
    # spikes
    for y in (0.6, -0.2):
        b.cyl((-0.6, y, 0.25), (-0.95, y - 0.2, 0.75), 0.07, 0.0, seg=5, key="steel")
    b.obj("Weapons_Engine", root)
    b = MB(M)
    b.cyl((0, -2.7, 0.05), (0, -2.76, 0.05), 0.52, seg=10, key="engine")
    b.obj("Engine_Glow", root)
    b = MB(M)
    b.cyl((0, -2.77, 0.05), (0, -4.4, 0.05), 0.5, 0.02, seg=10, key="flame")
    b.obj("FX_Flame", root)
    empty("EngineGlow", (0, -2.77, 0.05), root)
    empty("Muzzle_L", (-1.0, 2.2, 0.0), root)
    empty("Muzzle_R", (0.6, 2.2, -0.1), root)
    return root


def build_scrapjaw():
    M = rust_mats("Scrapjaw")
    root = empty("Rustmaw_Scrapjaw", size=2.0)
    b = MB(M)
    b.box((0, -1.0, 0), (3.6, 6.0, 2.6), "rust", bevel=0.12)
    b.box((0.6, -0.4, 1.4), (1.6, 2.4, 0.4), "steel", rot=(0, 4, 3))
    b.box((-0.9, -2.6, 1.35), (1.2, 1.8, 0.35), "rust2", rot=(0, -6, -5))
    b.box((0, 0.6, 1.55), (1.2, 1.1, 0.6), "dark")                                   # bridge
    for s in (1, -1):
        b.box((1.85 * s, -1.5, 0), (0.25, 3.0, 1.8), "rust2", rot=(0, 0, 3 * s))     # side armor slabs
    b.obj("Hull", root)
    b = MB(M)
    # the jaws: an upper and lower wedge with teeth, opened a little
    for zs in (1, -1):
        before = set(b.bm.verts)
        jaw = [(-1.7, 0.0), (1.7, 0.0), (1.4, 3.6), (0.5, 4.3), (-0.5, 4.3), (-1.4, 3.6)]
        b.slab(jaw, -0.3, 0.6, "steel", "rust2", bot_key="dark", inset=(0.75, 0.75), raise_=0.1, lower=0.05)
        for k in range(7):
            x = -1.35 + k * 0.45
            yt = 3.4 + (0.6 if abs(x) < 0.7 else 0.0)
            b.cyl((x, yt - 0.4, -0.3), (x, yt, -0.85), 0.16, 0.0, seg=5, key="teeth")
        if zs < 0:   # the lower jaw is the upper one flipped upside down, teeth pointing up
            xform_new(b, before, Matrix.Scale(-1.0, 4, Vector((0, 0, 1))))
        rot_new(b, before, deg_x=16 * zs, move=(0, 1.6, 0.75 * zs))
    b.obj("Jaws", root)
    b = MB(M)
    b.box((0, 2.2, 0), (2.4, 0.3, 1.0), "engine")   # the furnace glowing in its throat
    b.obj("Throat_Glow", root)
    b = MB(M)
    hazard(b, (0, 1.95, 1.45), (3.0, 0.2, 0.12), 8)
    hazard(b, (0, 1.95, -1.45), (3.0, 0.2, 0.12), 8)
    for s in (1, -1):
        # harpoon guns
        b.cyl((2.05 * s, -0.5, 0.9), (2.05 * s, 2.8, 0.9), 0.14, seg=6, key="dark")
        b.cyl((2.05 * s, 2.8, 0.9), (2.05 * s, 3.4, 0.9), 0.24, 0.0, seg=6, key="steel")
        # hanging chain links
        for k in range(6):
            b.box((2.0 * s, -0.4 - k * 0.32, -1.0 - k * 0.12), (0.06, 0.3, 0.16), "steel", rot=(0, 90 * (k % 2), 0))
    b.obj("Harpoons_Chains", root)
    b = MB(M)
    for x, z in ((-1.1, 0.5), (1.1, 0.5), (0.0, -0.6)):
        b.cyl((x, -4.0, z), (x, -5.0, z), 0.62, 0.7, seg=10, key="steel")
        b.cyl((x, -5.0, z), (x, -5.15, z), 0.72, 0.6, seg=10, key="dark")
    b.obj("Engines", root)
    b = MB(M)
    for x, z in ((-1.1, 0.5), (1.1, 0.5), (0.0, -0.6)):
        b.cyl((x, -5.1, z), (x, -5.16, z), 0.52, seg=10, key="engine")
    b.obj("Engine_Glow", root)
    b = MB(M)
    for x, z in ((-1.1, 0.5), (1.1, 0.5), (0.0, -0.6)):
        b.cyl((x, -5.17, z), (x, -6.9, z), 0.48, 0.02, seg=10, key="flame")
    b.obj("FX_Flames", root)
    for (x, z), side in (((-1.1, 0.5), "L"), ((1.1, 0.5), "R"), ((0.0, -0.6), "C")):
        empty(f"EngineGlow_{side}", (x, -5.17, z), root)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (2.05 * s, 3.45, 0.9), root)
    return root


# ======================================================================= THE ECLIPSE CHOIR (void cult)
def eclipse_mats(p):
    return mm(p, {
        "void": ("#0b0a12", 0.5, 0.18), "violet": ("#3b1f5e", 0.4, 0.3), "silver": ("#8c86a3", 0.9, 0.25),
        "halo": ("#f3ecff", 0.0, 0.3, 9.0, "#f3ecff"), "disc": ("#000000", 0.0, 1.0), "glow": ("#d6b4ff", 0.0, 0.3, 8.0, "#b77bff"),
        "engine": ("#e8d8ff", 0.0, 0.3, 10.0, "#b77bff"), "flame": ("#c9a2ff", 0.0, 0.5, 6.0, "#9a5cff"),
    })


def halo_ring(b, R, thick, center, key, face_forward=False, seg=32):
    before = set(b.bm.verts)
    sec = [(-thick, 0.0), (0.0, thick * 0.6), (thick, 0.0), (0.0, -thick * 0.6)]
    b.sweep_ring(R, sec, key, seg=seg)
    rot_new(b, before, deg_x=90 if face_forward else 0, move=center)


def build_mourner():
    M = eclipse_mats("Mourner")
    root = empty("Eclipse_Mourner", size=1.0)
    b = MB(M)
    secs = [(3.0, [(0.0, 0.0)]), oct_sec(1.6, 0.34, 0.4), oct_sec(0.2, 0.5, 0.6), oct_sec(-1.0, 0.44, 0.5),
            oct_sec(-1.9, 0.3, 0.34), (-2.6, [(0.0, 0.0)])]
    b.loft(secs, "void", key_fn=lambda i, j: "violet" if j in (1, 2) else "void")
    b.obj("Spire", root)
    b = MB(M)
    # a thin glowing seam along the spine, and a violet eye slit
    b.box((0, 0.3, 0.3), (0.05, 2.4, 0.04), "glow")
    b.box((0, 1.7, 0.1), (0.22, 0.05, 0.05), "glow")
    b.obj("Seams", root)
    # scythe sails, curving out and back, silver leading edge
    b = MB(M)
    b.strip([(0.25, 0.6, 0.1), (1.1, 0.5, 0.35), (2.0, -0.2, 0.5), (2.5, -1.3, 0.35), (2.45, -2.4, 0.0),
             (2.0, -3.2, -0.35)], [0.5, 0.9, 1.0, 0.85, 0.55, 0.06], 0.06, "void", edge_key="silver", bot_key="violet")
    b.strip([(0.2, -0.6, -0.1), (0.8, -1.0, -0.35), (1.1, -1.7, -0.45), (1.0, -2.3, -0.4)],
             [0.35, 0.45, 0.3, 0.04], 0.05, "void", edge_key="silver", bot_key="violet")
    b.mirror_x()
    b.obj("Sails", root)
    b = MB(M)
    halo_ring(b, 0.75, 0.05, (0, -0.3, 1.05), "halo", seg=28)
    b.obj("Halo", root)
    b = MB(M)
    b.cyl((0, -2.45, 0), (0, -2.52, 0), 0.16, seg=8, key="engine")
    b.obj("Engine_Glow", root)
    b = MB(M)
    b.cyl((0, -2.53, 0), (0, -3.6, 0), 0.14, 0.01, seg=8, key="flame")
    b.obj("FX_Flame", root)
    empty("EngineGlow", (0, -2.53, 0), root)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.3 * s, 1.8, 0.0), root)
    return root


def build_cantor():
    M = eclipse_mats("Cantor")
    root = empty("Eclipse_Cantor", size=2.0)
    b = MB(M)
    # the nave: a long pointed-arch hull
    arch = [(-1.3, -0.9), (1.3, -0.9), (1.3, 0.6), (0.8, 1.3), (0.0, 1.8), (-0.8, 1.3), (-1.3, 0.6)]
    b.loft([(5.2, [(0.0, 0.3)]), (3.8, arch), (-3.8, arch), (-4.4, [(0.0, 0.3)])], "void",
           key_fn=lambda i, j: "violet" if j in (3, 4, 5) and i == 1 else "void", cap_key="violet")
    # spires: tallest at the back, a forest of thin cones
    for x, y, h, r in ((0, -2.6, 5.5, 0.55), (0.9, -2.0, 3.2, 0.3), (-0.9, -2.0, 3.2, 0.3), (0, 0.4, 3.4, 0.38),
                       (0.8, 1.4, 2.1, 0.22), (-0.8, 1.4, 2.1, 0.22), (0, 2.8, 2.4, 0.28)):
        b.cyl((x, y, 1.2), (x, y, 1.2 + h), r, 0.0, seg=6, key="void")
        b.cyl((x, y, 1.1), (x, y, 1.5), r * 1.35, r * 1.1, seg=6, key="silver")
    b.obj("Cathedral", root)
    b = MB(M)
    # stained-glass windows down both sides
    for k in range(7):
        y = 3.0 - k * 0.95
        for s in (1, -1):
            b.box((1.31 * s, y, 0.15), (0.04, 0.4, 0.9), "glow")
    b.obj("Windows", root)
    b = MB(M)
    # flying buttresses
    for y in (2.4, 0.6, -1.2, -3.0):
        b.strip([(1.3, y, -0.6), (2.1, y, 0.1), (2.05, y, 1.2), (1.1, y, 1.5)], [0.3, 0.35, 0.3, 0.2], 0.2,
                "void", edge_key="silver")
    b.mirror_x()
    b.obj("Buttresses", root)
    # the halo: a huge ring standing up behind the main spire, framing a black eclipse disc
    b = MB(M)
    halo_ring(b, 3.2, 0.14, (0, -4.6, 3.4), "halo", face_forward=True, seg=40)
    halo_ring(b, 2.75, 0.05, (0, -4.55, 3.4), "glow", face_forward=True, seg=40)
    b.obj("Halo", root)
    b = MB(M)
    b.cyl((0, -4.5, 3.4), (0, -4.7, 3.4), 2.6, seg=32, key="disc")
    b.obj("Eclipse_Disc", root)
    b = MB(M)
    for s in (1, -1):
        b.cyl((0.7 * s, -4.35, -0.3), (0.7 * s, -4.45, -0.3), 0.35, seg=8, key="engine")
    b.obj("Engine_Glow", root)
    b = MB(M)
    for s in (1, -1):
        b.cyl((0.7 * s, -4.46, -0.3), (0.7 * s, -6.0, -0.3), 0.3, 0.01, seg=8, key="flame")
    b.obj("FX_Flames", root)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"EngineGlow_{side}", (0.7 * s, -4.46, -0.3), root)
        empty(f"Muzzle_{side}", (0.9 * s, 5.0, 0.2), root)
    return root


SHIPS = {
    "gnasher": ("brood", "Brood_Gnasher", build_gnasher), "broodmaw": ("brood", "Brood_Broodmaw", build_broodmaw),
    "cipher": ("null", "Null_Cipher", build_cipher), "monolith": ("null", "Null_Monolith", build_monolith),
    "gutter": ("rustmaw", "Rustmaw_Gutter", build_gutter), "scrapjaw": ("rustmaw", "Rustmaw_Scrapjaw", build_scrapjaw),
    "mourner": ("eclipse", "Eclipse_Mourner", build_mourner), "cantor": ("eclipse", "Eclipse_Cantor", build_cantor),
}

# the full Vhorr Brood and Null Concord rosters (ships, land vehicles, turrets) add themselves to SHIPS
for _f in ("brood_units.py", "null_units.py"):
    exec(compile(open(os.path.join(HERE, _f), encoding="utf-8").read(), _f, "exec"))


def render(key, root, views):
    lo, hi = bounds(ship_meshes(root))
    radius = (hi - lo).length / 2
    cam = make_camera(50)
    r = scene.render
    for name, view_deg, elev, dist_k, res in views:
        root.rotation_euler = (0, 0, math.radians(180 - view_deg))
        bpy.context.view_layer.update()
        lo2, hi2 = bounds(ship_meshes(root))
        c = (lo2 + hi2) / 2
        # fit the whole ship in the frame's height (the 50 mm lens fits the width, so height is the tight side)
        vfov = 2 * math.atan(math.tan(math.radians(19.8)) * res[1] / res[0])
        d = radius / math.sin(vfov / 2) * dist_k / 2.6 * 1.0
        el = math.radians(elev)
        aim(cam, (c.x, c.y - d * math.cos(el), c.z + d * math.sin(el)), c)
        r.resolution_x, r.resolution_y = res
        r.filepath = os.path.join(OUT_PNG, f"{key}_{name}.png")
        bpy.ops.render.render(write_still=True)
        print("RENDERED", r.filepath)
    root.rotation_euler = (0, 0, 0)


def export(path, root):
    bpy.ops.object.select_all(action="DESELECT")
    for o in [root] + list(root.children_recursive):
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=False,
                              export_cameras=False, export_lights=False, export_yup=True)
    print("EXPORTED", path)


VIEWS = [("hero", 32, 15, 2.6, (1600, 900)), ("front", 0, 10, 2.8, (900, 600)),
         ("side", 90, 8, 2.8, (900, 600)), ("top", 270, 89, 2.8, (900, 600)), ("back", 200, 22, 2.8, (900, 600))]

_want = arg("--views", "")
if _want:
    VIEWS = [v for v in VIEWS if v[0] in _want.split(",")]
pick = arg("--ship", "all")
keys = [k for k in SHIPS if pick == "all" or k in pick.split(",") or SHIPS[k][0] in pick.split(",")]
info = {}
for key in keys:
    reset()
    setup_world(); setup_lights(); setup_render(); setup_bloom()
    faction, fname, fn = SHIPS[key]
    root = fn()
    bpy.context.view_layer.update()
    meshes = ship_meshes(root)
    lo, hi = bounds([o for o in meshes if not o.name.startswith("FX_")])
    size = hi - lo
    info[key] = {"tris": sum(tris(o) for o in meshes), "size_m": [round(size.x, 1), round(size.z, 1), round(size.y, 1)]}
    print("STATS", key, info[key])
    if "--no-export" not in argv:
        export(os.path.join(OUT_GLB, f"{fname}.glb"), root)
    if "--no-render" not in argv:
        render(key, root, VIEWS)

if "--lineups" in argv:
    pairs = [("gnasher", "broodmaw"), ("cipher", "monolith"), ("gutter", "scrapjaw"), ("mourner", "cantor")]
    for small, big in pairs:
        reset()
        setup_world(); setup_lights(); setup_render(); setup_bloom()
        rb = SHIPS[big][2]()
        rs = SHIPS[small][2]()
        bpy.context.view_layer.update()
        lo, hi = bounds(ship_meshes(rb))
        w = hi.x - lo.x
        rs.location = (-(w / 2 + 3.5), -2.0, 1.0)
        for rt in (rb, rs):
            rt.rotation_euler = (0, 0, math.radians(150))
        bpy.context.view_layer.update()
        lo, hi = bounds(ship_meshes(rb) + ship_meshes(rs))
        c = (lo + hi) / 2
        d = (hi - lo).length * 1.05
        cam = make_camera(45)
        aim(cam, (c.x + d * 0.25, c.y - d, c.z + d * 0.35), c)
        scene.render.resolution_x, scene.render.resolution_y = 1600, 900
        scene.render.filepath = os.path.join(OUT_PNG, f"lineup_{SHIPS[big][0]}.png")
        bpy.ops.render.render(write_still=True)
        print("RENDERED lineup", SHIPS[big][0])
print("DONE", info)
