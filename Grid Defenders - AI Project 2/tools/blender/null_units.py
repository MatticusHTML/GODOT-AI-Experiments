"""The Null Concord roster (exec'd by alien_ships.py, so its helpers are in scope).

Black glass geometry, separate floating segments held by thin red light, one red eye each.
Ships fly nose +Y. Land vehicles and turrets have their base at z = 0. Boss weak points are Core_1..n empties.
"""


def eye(b, c, r, rim=None, axis="y"):
    """A red eye disc facing +Y (or +Z), with a dark rim."""
    x, y, z = c
    if axis == "y":
        b.cyl((x, y - 0.06, z), (x, y + 0.02, z), (rim or r * 1.35), seg=12, key="gun")
        b.cyl((x, y, z), (x, y + 0.08, z), r, seg=12, key="red")
    else:
        b.cyl((x, y, z - 0.06), (x, y, z + 0.02), (rim or r * 1.35), seg=12, key="gun")
        b.cyl((x, y, z), (x, y, z + 0.08), r, seg=12, key="red")


def beam(b, a, c, r=0.03):
    b.cyl(a, c, r, seg=4, key="beam")


def cube_edges(b, c, s, key="edge", t=0.035):
    """White hairline edges of a cube of size s centred at c."""
    x, y, z = c
    h = s / 2
    for dx in (-h, h):
        for dz in (-h, h):
            b.box((x + dx, y, z + dz), (t, s, t), key)
    for dy in (-h, h):
        for dz in (-h, h):
            b.box((x, y + dy, z + dz), (s, t, t), key)
        for dx in (-h, h):
            b.box((x + dx, y + dy, z), (t, t, s), key)


def null_jet(root, M, y, z=0.0, r=0.14, length=0.6, x=0.0, name=""):
    b = MB(M)
    b.cyl((x, y, z), (x, y - 0.05, z), r, seg=4, key="engine")
    b.obj("Engine_Glow" + name, root)
    b = MB(M)
    b.cyl((x, y - 0.06, z), (x, y - 0.06 - length, z), r * 0.8, 0.01, seg=4, key="flame")
    b.obj("FX_Flame" + name, root)
    empty("EngineGlow" + name, (x, y - 0.06, z), root)


# ------------------------------------------------------------------ ships
def build_bit():
    """Swarm drone: a small black cube with a red eye."""
    M = null_mats("Bit")
    root = empty("Null_Bit", size=0.6)
    b = MB(M)
    b.box((0, 0, 0), (1.1, 1.1, 1.1), "obsidian", bevel=0.04)
    b.obj("Cube", root)
    b = MB(M)
    cube_edges(b, (0, 0, 0), 1.12)
    b.obj("Edges", root)
    b = MB(M)
    eye(b, (0, 0.56, 0), 0.22)
    for s in (1, -1):
        b.box((0.75 * s, 0, 0), (0.18, 0.6, 0.6), "gun", bevel=0.02)
        beam(b, (0.56 * s, 0, 0), (0.66 * s, 0, 0), 0.05)
    b.obj("Eye_Fins", root)
    null_jet(root, M, -0.56, 0.0, 0.16, 0.35)
    empty("Muzzle_L", (-0.2, 0.7, 0), root)
    empty("Muzzle_R", (0.2, 0.7, 0), root)
    return root


def build_vector():
    """Fast dart: a long black needle with two floating tail fins."""
    M = null_mats("Vector")
    root = empty("Null_Vector", size=1.0)
    b = MB(M)
    octa(b, (0, 0.2, 0), 0.5, 2.6, 0.32, "obsidian", "gun")
    b.obj("Hull", root)
    b = MB(M)
    for s in (1, -1):
        before = set(b.bm.verts)
        b.slab([(0.0, 0.6), (0.9, -0.9), (0.0, -0.5)], -0.04, 0.08, "obsidian", "edge", bot_key="gun",
               inset=(0.6, 0.6), raise_=0.03, lower=0.03)
        if s < 0:   # the left fin is the right one mirrored
            xform_new(b, before, Matrix.Scale(-1.0, 4, Vector((1, 0, 0))))
        rot_new(b, before, deg_y=-25 * s, move=(0.75 * s, -1.6, 0.15))
    b.obj("Fins", root)
    b = MB(M)
    eye(b, (0, 1.55, 0.2), 0.12, axis="z")
    for s in (1, -1):
        beam(b, (0.25 * s, -1.5, 0.05), (0.55 * s, -1.6, 0.12))
    b.box((0, 0.2, 0.33), (0.04, 3.6, 0.03), "beam")
    b.obj("Eye_Beams", root)
    null_jet(root, M, -2.45, 0.0, 0.12, 0.6)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.12 * s, 2.85, 0), root)
    return root


def build_tessera():
    """Shield ship: a cube split into six floating faces around a red core."""
    M = null_mats("Tessera")
    root = empty("Null_Tessera", size=1.0)
    b = MB(M)
    g, s, t = 0.25, 2.2, 0.22     # gap, face size, face thickness
    off = s / 2 + g
    for ax in range(3):
        for sign in (1, -1):
            c = [0.0, 0.0, 0.0]
            c[ax] = off * sign
            size = [s, s, s]
            size[ax] = t
            b.box(tuple(c), tuple(size), "obsidian", bevel=0.03)
    b.obj("Faces", root)
    b = MB(M)
    for ax in range(3):
        for sign in (1, -1):
            c = [0.0, 0.0, 0.0]
            c[ax] = (off + t / 2 + 0.01) * sign
            size = [s * 0.7, s * 0.7, s * 0.7]
            size[ax] = 0.02
            size2 = list(size)
            b.box(tuple(c), tuple(size), "edge")
            c[ax] = (off + t / 2 + 0.02) * sign
            size2 = [s * 0.62, s * 0.62, s * 0.62]
            size2[ax] = 0.02
            b.box(tuple(c), tuple(size2), "obsidian")
    b.obj("Face_Trim", root)
    b = MB(M)
    b.sphere((0, 0, 0), 0.55, "red", seg=12, rings=8)
    for ax in range(3):
        for sign in (1, -1):
            c = [0.0, 0.0, 0.0]
            c[ax] = 0.55 * sign
            d = list(c)
            d[ax] = (off - t / 2) * sign
            beam(b, tuple(c), tuple(d), 0.04)
    eye(b, (0, off + t / 2, 0), 0.3)
    b.obj("Core", root)
    null_jet(root, M, -off - t / 2, 0.0, 0.25, 0.5)
    for s_, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.5 * s_, off + 0.4, 0), root)
    return root


def build_lattice():
    """Gunship: a flat square grid of black bars with red nodes; it fires a grid of lasers."""
    M = null_mats("Lattice")
    root = empty("Null_Lattice", size=1.5)
    n, step = 4, 1.5
    half = (n - 1) * step / 2
    b = MB(M)
    for k in range(n):
        p = -half + k * step
        b.box((p, 0, 0), (0.18, 0.5, (n - 1) * step + 0.3), "obsidian")
        b.box((0, 0, p), ((n - 1) * step + 0.3, 0.5, 0.18), "obsidian")
    b.box((0, 0.15, 0), ((n - 1) * step + 0.7, 0.2, 0.3), "gun")
    b.obj("Grid", root)
    b = MB(M)
    for i in range(n):
        for j in range(n):
            b.sphere((-half + i * step, 0.3, -half + j * step), 0.17, "red", seg=8, rings=4)
    b.box((half + 0.4, 0, 0), (0.06, 0.06, (n - 1) * step), "edge")
    b.box((-half - 0.4, 0, 0), (0.06, 0.06, (n - 1) * step), "edge")
    b.obj("Nodes", root)
    b = MB(M)
    octa(b, (0, -0.4, 0), 0.6, 0.6, 0.6, "obsidian", "gun")
    eye(b, (0, 0.28, 0), 0.32)
    b.obj("Core", root)
    for s in (1, -1):
        null_jet(root, M, -0.3, half * 0.66 * s, 0.14, 0.4, x=0.0, name="_T" if s > 0 else "_B")
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (half * s, 0.4, 0), root)
    return root


def build_orbital():
    """Ring ship: a black sphere with a red eye inside two broken rings that spin around it."""
    M = null_mats("Orbital")
    root = empty("Null_Orbital", size=1.0)
    b = MB(M)
    b.sphere((0, 0, 0), 0.9, "obsidian", seg=16, rings=10)
    b.obj("Core", root)
    b = MB(M)
    eye(b, (0, 0.86, 0), 0.38)
    b.obj("Eye", root)
    b = MB(M)
    sec = [(-0.12, -0.12), (0.12, -0.12), (0.12, 0.12), (-0.12, 0.12)]
    for k in range(6):
        b.sweep_ring(1.9, sec, "obsidian", seg=6, arc=(k * 60 + 8, k * 60 + 52), closed=False)
    before = set(b.bm.verts)
    for k in range(5):
        b.sweep_ring(2.4, sec, "gun", seg=6, arc=(k * 72 + 10, k * 72 + 62), closed=False)
    rot_new(b, before, deg_y=90)
    b.obj("Rings", root)
    b = MB(M)
    for k in range(6):
        a = math.radians(k * 60 + 30)
        beam(b, (0.88 * math.cos(a), 0.88 * math.sin(a), 0), (1.78 * math.cos(a), 1.78 * math.sin(a), 0), 0.03)
    b.obj("Beams", root)
    null_jet(root, M, -0.9, 0.0, 0.25, 0.5)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.25 * s, 1.0, 0), root)
    return root


def build_apex():
    """Bomber: a black pyramid with its capstone floating above it on a pillar of red light."""
    M = null_mats("Apex")
    root = empty("Null_Apex", size=1.5)
    b = MB(M)
    sq = [(1.8, -1.8), (1.8, 1.8), (-1.8, 1.8), (-1.8, -1.8)]
    b.loft([(-0.8, [(x, y) for x, y in sq]), (1.6, [(x * 0.32, y * 0.32) for x, y in sq])], "obsidian",
           key_fn=lambda i, j: "gun" if j == 0 else "obsidian", cap_key="gun")
    for v in b.bm.verts:            # built along Y: stand it up so the point is on top
        x, y, z = v.co
        v.co = Vector((x, -z, y))
    b.obj("Pyramid", root)
    b = MB(M)
    b.loft([(2.4, [(x * 0.3, y * 0.3) for x, y in sq]), (3.4, [(0.0, 0.0)])], "obsidian", cap_key="gun")
    for v in b.bm.verts:
        x, y, z = v.co
        v.co = Vector((x, -z, y))
    b.obj("Capstone", root)
    b = MB(M)
    beam(b, (0, 0, 1.6), (0, 0, 2.4), 0.1)
    eye(b, (0, 1.25, 0.25), 0.32)
    for x in (-1.8, 1.8):
        b.box((x, 0, -0.8), (0.05, 3.6, 0.05), "edge")
    b.obj("Eye_Beam", root)
    null_jet(root, M, -1.3, 0.2, 0.3, 0.5)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.4 * s, 1.4, 0.25), root)
    for k in range(3):
        empty(f"Bomb_{k + 1}", (-0.8 + k * 0.8, 0, -0.9), root)
    return root


def build_splitter():
    """Sniper: three long black prisms flying as one, joined by red light. It splits apart to fire."""
    M = null_mats("Splitter")
    root = empty("Null_Splitter", size=1.5)
    b = MB(M)
    for k in range(3):
        a = math.radians(90 + k * 120)
        cx, cz = 0.75 * math.cos(a), 0.75 * math.sin(a)
        tri = [(cx + 0.45 * math.cos(a + math.radians(d)), cz + 0.45 * math.sin(a + math.radians(d))) for d in (0, 120, 240)]
        b.loft([(-3.2, [(cx, cz)]), (-2.6, tri), (2.4, tri), (3.6, [(cx, cz)])], "obsidian",
               key_fn=lambda i, j: "gun" if j == 1 else "obsidian")
    b.obj("Prisms", root)
    b = MB(M)
    for k in range(3):
        a = math.radians(90 + k * 120)
        a2 = math.radians(90 + (k + 1) * 120)
        for y in (-1.5, 0.5, 2.0):
            beam(b, (0.75 * math.cos(a), y, 0.75 * math.sin(a)), (0.75 * math.cos(a2), y, 0.75 * math.sin(a2)), 0.03)
    b.sphere((0, 2.6, 0), 0.25, "red", seg=10, rings=6)
    b.obj("Beams_Eye", root)
    null_jet(root, M, -2.6, 0.0, 0.2, 0.6)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.1 * s, 3.0, 0), root)
    return root


def build_arbiter():
    """Mission 2 boss: a huge black octahedron inside three broken rings. Four red cores are its weak points."""
    M = null_mats("Arbiter")
    root = empty("Null_Arbiter", size=4.0)
    b = MB(M)
    octa(b, (0, 0, 0), 4.0, 5.0, 4.0, "obsidian", "gun")
    b.obj("Octa_Body", root)
    b = MB(M)
    eye(b, (0, 2.6, 0.0), 1.1, axis="y")
    for k in range(4):
        a = math.radians(45 + k * 90)
        b.box((2.05 * math.cos(a), 2.5, 2.05 * math.sin(a)), (0.08, 0.08, 1.6), "beam", rot=(0, math.degrees(a), 0))
    b.obj("Eye", root)
    cores = [(2.6, 0.9, 1.3), (-2.6, 0.9, 1.3), (2.6, 0.9, -1.3), (-2.6, 0.9, -1.3)]
    b = MB(M)
    for c in cores:
        b.sphere(c, 0.95, "red", seg=12, rings=8)
    b.obj("Red_Cores", root)
    b = MB(M)
    sec = [(-0.3, -0.3), (0.3, -0.3), (0.3, 0.3), (-0.3, 0.3)]
    for tilt, R, n in ((0, 7.0, 8), (60, 8.2, 7), (-60, 9.4, 9)):
        before = set(b.bm.verts)
        for k in range(n):
            span = 360.0 / n
            b.sweep_ring(R, sec, "obsidian" if tilt == 0 else "gun", seg=5,
                         arc=(k * span + span * 0.15, k * span + span * 0.85), closed=False)
        rot_new(b, before, deg_x=90, deg_y=tilt)
    b.obj("Rings", root)
    b = MB(M)
    for k in range(10):
        a = 2 * math.pi * k / 10
        c = (11.0 * math.cos(a), -1.0, 11.0 * math.sin(a) * 0.55)
        before = set(b.bm.verts)
        octa(b, (0, 0, 0), 0.5, 0.9, 1.4, "obsidian", "gun")
        rot_new(b, before, deg_y=-math.degrees(a), move=c)
    b.obj("Shards", root)
    b = MB(M)
    for c in cores:
        beam(b, (c[0] * 0.5, c[1], c[2] * 0.5), c, 0.08)
    b.obj("Beams", root)
    for s, side in ((1, "R"), (-1, "L")):
        null_jet(root, M, -4.8, 0.0, 0.6, 1.4, x=1.2 * s, name="_" + side)
    for i, c in enumerate(cores):
        empty(f"Core_{i + 1}", c, root)
    empty("Muzzle_L", (-0.5, 3.0, 0), root)
    empty("Muzzle_R", (0.5, 3.0, 0), root)
    return root


# ------------------------------------------------------------------ land vehicles (base at z = 0)
def build_sentinel():
    """Hover tank: a flat black hull riding on red light, with a floating turret cube and a long gun."""
    M = null_mats("Sentinel")
    root = empty("Null_Sentinel", size=1.5)
    b = MB(M)
    hull = [(0.0, 3.0), (1.6, 2.0), (1.9, -1.6), (1.2, -2.4), (-1.2, -2.4), (-1.9, -1.6), (-1.6, 2.0)]
    b.slab(hull, 0.7, 0.7, "obsidian", "gun", bot_key="gun", inset=(0.7, 0.7), raise_=0.2, lower=0.05)
    b.obj("Hull", root)
    b = MB(M)
    b.slab([(x * 1.02, y * 1.02) for x, y in hull], 0.55, 0.06, "beam", "beam", inset=(0.92, 0.92), raise_=0.0, lower=0.0)
    b.obj("Hover_Glow", root)
    b = MB(M)
    b.box((0, -0.2, 2.55), (1.5, 1.5, 1.1), "obsidian", bevel=0.04)
    cube_edges(b, (0, -0.2, 2.55), 1.52)
    b.box((0, 1.6, 2.55), (0.22, 2.4, 0.22), "gun")
    b.obj("Turret", root)
    b = MB(M)
    eye(b, (0.0, 0.56, 2.75), 0.24)
    beam(b, (0, -0.2, 1.62), (0, -0.2, 1.98), 0.12)
    for s in (1, -1):
        b.box((1.0 * s, 0.6, 1.45), (0.05, 2.4, 0.05), "edge")
    b.obj("Eye_Beam", root)
    empty("Muzzle_L", (0, 2.85, 2.55), root)
    empty("Muzzle_R", (0, 2.85, 2.55), root)
    return root


def build_tripod():
    """Walker: a black sphere with a red eye on three long legs made of floating segments."""
    M = null_mats("Tripod")
    root = empty("Null_Tripod", size=1.5)
    body = Vector((0, 0, 6.2))
    b = MB(M)
    b.sphere(tuple(body), 1.5, "obsidian", seg=16, rings=10)
    b.obj("Body", root)
    b = MB(M)
    eye(b, (0, 1.42, 6.3), 0.6)
    b.sweep_ring(1.7, [(-0.08, -0.12), (0.08, -0.12), (0.08, 0.12), (-0.08, 0.12)], "edge", seg=24, center=(0, 0, 6.2))
    b.obj("Eye_Ring", root)
    b = MB(M)
    for k in range(3):
        a = math.radians(90 + k * 120)
        hip = body + Vector((1.2 * math.cos(a), 1.2 * math.sin(a), -0.6))
        knee = Vector((3.2 * math.cos(a), 3.2 * math.sin(a), 4.4))
        foot = Vector((4.0 * math.cos(a), 4.0 * math.sin(a), 0.25))
        for p, q in ((hip, knee), (knee, foot)):
            d = q - p
            a1 = p + d * 0.08
            b1 = p + d * 0.92
            b.cyl(tuple(a1), tuple(b1), 0.22, 0.14, seg=4, key="obsidian")
        b.cyl(tuple(foot - Vector((0, 0, 0.25))), tuple(foot), 0.7, 0.5, seg=6, key="gun")
    b.obj("Legs", root)
    b = MB(M)
    for k in range(3):
        a = math.radians(90 + k * 120)
        hip = body + Vector((1.2 * math.cos(a), 1.2 * math.sin(a), -0.6))
        knee = Vector((3.2 * math.cos(a), 3.2 * math.sin(a), 4.4))
        foot = Vector((4.0 * math.cos(a), 4.0 * math.sin(a), 0.25))
        b.sphere(tuple(knee), 0.2, "red", seg=8, rings=4)
        beam(b, tuple(hip), tuple(hip + (knee - hip) * 0.08), 0.06)
        beam(b, tuple(foot + (knee - foot) * 0.08), tuple(foot), 0.06)
    b.obj("Joints", root)
    empty("Muzzle_L", (-0.3, 1.6, 6.3), root)
    empty("Muzzle_R", (0.3, 1.6, 6.3), root)
    return root


def build_plough():
    """Fast hover sled: a black wedge with a sweeping red scanner bar."""
    M = null_mats("Plough")
    root = empty("Null_Plough", size=1.0)
    b = MB(M)
    b.loft([(3.2, [(0.0, 0.5)]), (1.4, [(1.5, 0.45), (0.0, 1.2), (-1.5, 0.45), (0.0, 0.35)]),
            (-1.8, [(1.7, 0.45), (0.0, 1.5), (-1.7, 0.45), (0.0, 0.35)])], "obsidian",
           key_fn=lambda i, j: "gun" if j in (2, 3) else "obsidian", cap_key="gun")
    b.obj("Hull", root)
    b = MB(M)
    b.box((0, 1.3, 0.75), (2.6, 0.08, 0.1), "beam")
    b.box((0, -1.82, 0.9), (2.8, 0.05, 0.6), "edge")
    for s in (1, -1):
        before = set(b.bm.verts)
        b.slab_side([(-1.3, 1.5), (-2.4, 2.4), (-2.6, 2.4), (-2.1, 1.5)], -0.04, 0.08, "obsidian", "edge",
                    inset=(0.6, 0.6), raise_=0.02, lower=0.02)
        rot_new(b, before, deg_y=-12 * s, move=(1.0 * s, 0, 0.15))
    b.obj("Scanner_Fins", root)
    b = MB(M)
    b.slab([(1.6, 1.2), (1.6, -1.7), (-1.6, -1.7), (-1.6, 1.2)], 0.22, 0.05, "beam", "beam", inset=(0.9, 0.9),
           raise_=0.0, lower=0.0)
    b.obj("Hover_Glow", root)
    empty("Muzzle_L", (-0.6, 1.5, 0.75), root)
    empty("Muzzle_R", (0.6, 1.5, 0.75), root)
    return root


# ------------------------------------------------------------------ turrets (base at z = 0)
def build_pylon():
    """Beam tower: a tall black obelisk with three floating rings and a red eye near the top."""
    M = null_mats("Pylon")
    root = empty("Null_Pylon", size=2.0)
    sq = [(1.1, -1.1), (1.1, 1.1), (-1.1, 1.1), (-1.1, -1.1)]
    b = MB(M)
    b.loft([(0.0, sq), (8.0, [(x * 0.55, y * 0.55) for x, y in sq]), (10.0, [(0.0, 0.0)])], "obsidian",
           key_fn=lambda i, j: "gun" if j % 2 == 0 else "obsidian", cap_key="gun")
    for v in b.bm.verts:
        x, y, z = v.co
        v.co = Vector((x, -z, y))
    b.box((0, 0, 0.15), (3.2, 3.2, 0.3), "gun", bevel=0.05)
    b.obj("Obelisk", root)
    b = MB(M)
    for z, R in ((2.6, 1.9), (4.6, 1.6), (6.6, 1.3)):
        halo_ring(b, R, 0.13, (0, 0, z), "gun", seg=24)
    b.obj("Rings", root)
    b = MB(M)
    eye(b, (0, 0.72, 7.4), 0.32)
    for z in (2.6, 4.6, 6.6):
        b.box((0, 0, z), (0.05, 0.05, 0.05), "beam")
    b.box((0, 0.97, 3.5), (0.08, 0.05, 6.0), "beam")
    for s in (1, -1):
        b.box((1.12 * s, 1.12, 2.0), (0.04, 0.04, 4.0), "edge")
    b.obj("Eye_Seams", root)
    empty("Muzzle_L", (0, 1.0, 7.4), root)
    empty("Muzzle_R", (0, 1.0, 7.4), root)
    return root


def build_eye_turret():
    """A stack of three floating black cubes with a big red eye on top."""
    M = null_mats("EyeTurret")
    root = empty("Null_EyeTurret", size=1.5)
    b = MB(M)
    z = 0.0
    for k, s in enumerate((2.6, 2.0, 1.4)):
        b.box((0, 0, z + s / 2), (s, s, s), "obsidian", rot=(0, 0, 45 * k), bevel=0.04)
        z += s + 0.35
    b.obj("Stack", root)
    b = MB(M)
    z = 0.0
    for k, s in enumerate((2.6, 2.0, 1.4)):
        if k:
            beam(b, (0, 0, z - 0.35), (0, 0, z), 0.12)
        b.box((0, 0, z + s), (s * 0.8, 0.05, 0.05), "edge", rot=(0, 0, 45 * k))
        z += s + 0.35
    b.obj("Beams", root)
    b = MB(M)
    b.sphere((0, 0, z + 0.9), 1.0, "gun", seg=14, rings=8)
    b.obj("Head", root)
    b = MB(M)
    eye(b, (0, 0.85, z + 1.0), 0.48)
    b.obj("Eye", root)
    empty("Muzzle_L", (0, 1.1, z + 1.0), root)
    empty("Muzzle_R", (0, 1.1, z + 1.0), root)
    return root


def build_grid_gate():
    """Laser gate: two posts with red laser bars between them. Fly through the gaps, not the lasers."""
    M = null_mats("GridGate")
    root = empty("Null_GridGate", size=2.0)
    b = MB(M)
    for s in (1, -1):
        b.box((6.0 * s, 0, 4.0), (1.0, 1.0, 8.0), "obsidian", bevel=0.05)
        b.box((6.0 * s, 0, 8.4), (1.3, 1.3, 0.4), "gun")
    b.obj("Posts", root)
    b = MB(M)
    for z in (1.4, 4.2, 7.0):
        b.box((0, 0, z), (11.0, 0.12, 0.12), "beam")
    for s in (1, -1):
        b.box((6.0 * s, 0.52, 4.0), (0.05, 0.05, 7.8), "edge")
        for z in (1.4, 4.2, 7.0):
            b.sphere((5.45 * s, 0, z), 0.2, "red", seg=8, rings=4)
    b.obj("Lasers", root)
    empty("Muzzle_L", (-6.0, 0.6, 7.0), root)
    empty("Muzzle_R", (6.0, 0.6, 7.0), root)
    return root


SHIPS.update({
    "bit": ("null", "Null_Bit", build_bit),
    "vector": ("null", "Null_Vector", build_vector),
    "tessera": ("null", "Null_Tessera", build_tessera),
    "lattice": ("null", "Null_Lattice", build_lattice),
    "orbital": ("null", "Null_Orbital", build_orbital),
    "apex": ("null", "Null_Apex", build_apex),
    "splitter": ("null", "Null_Splitter", build_splitter),
    "arbiter": ("null", "Null_Arbiter", build_arbiter),
    "sentinel": ("null", "Null_Sentinel", build_sentinel),
    "tripod": ("null", "Null_Tripod", build_tripod),
    "plough": ("null", "Null_Plough", build_plough),
    "pylon": ("null", "Null_Pylon", build_pylon),
    "eye_turret": ("null", "Null_EyeTurret", build_eye_turret),
    "grid_gate": ("null", "Null_GridGate", build_grid_gate),
})
