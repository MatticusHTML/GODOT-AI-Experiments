"""The Vhorr Brood roster (exec'd by alien_ships.py, so its helpers are in scope).

Ships fly nose +Y. Land vehicles and turrets stand with their feet/base at z = 0 (the ground), nose +Y.
Boss weak points are empties named Core_1..n. Guns are Muzzle_* empties.
"""


def legs(b, pairs, z_top, z_foot, spread, key="dark", tip="bone"):
    """Bent insect legs on +X (mirror afterwards). pairs: list of y positions."""
    for y in pairs:
        knee = (spread * 0.75, y + 0.15, z_top + 0.35)
        b.cyl((spread * 0.25, y, z_top), knee, 0.09, 0.07, seg=5, key=key)
        b.cyl(knee, (spread, y + 0.3, z_foot), 0.07, 0.02, seg=5, key=tip)


def glow_eyes(b, y, z, sep, r=0.09, n=2):
    for s in (1, -1):
        b.sphere((sep * s, y, z), r, "glow", seg=8, rings=4)
        if n > 2:
            b.sphere((sep * 0.45 * s, y + 0.06, z + r * 0.9), r * 0.6, "glow", seg=6, rings=3)


def acid_jet(root, M, y, z=0.0, r=0.14, length=0.8, x=0.0):
    b = MB(M)
    b.cyl((x, y, z), (x, y - 0.05, z), r, seg=8, key="engine")
    b.obj("Engine_Glow", root)
    b = MB(M)
    b.cyl((x, y - 0.06, z), (x, y - 0.06 - length, z), r * 0.9, 0.01, seg=8, key="flame")
    b.obj("FX_Flame", root)
    empty("EngineGlow", (x, y - 0.06, z), root)


# ------------------------------------------------------------------ ships
def build_mite():
    """Tiny swarmling: comes in clouds of twenty."""
    M = brood_mats("Mite")
    root = empty("Brood_Mite", size=0.6)
    b = MB(M)
    b.sphere((0, 0, 0), 0.5, "chitin", seg=10, rings=6, scale=(0.9, 1.1, 0.65))
    b.sphere((0, 0.62, 0.02), 0.28, "dark", seg=8, rings=5, scale=(1.1, 0.9, 0.8))
    for k, y in enumerate((0.25, -0.15)):
        b.sphere((0, y, 0.28), 0.36 - k * 0.06, "bone", seg=8, rings=4, scale=(1.0, 0.45, 0.35))
    b.obj("Body", root)
    b = MB(M)
    glow_eyes(b, 0.82, 0.08, 0.13, 0.07)
    b.sphere((0, -0.55, -0.05), 0.26, "glow", seg=8, rings=4, scale=(1, 1.2, 0.8))
    b.obj("Glow", root)
    b = MB(M)
    b.strip([(0.14, 0.75, -0.06), (0.34, 1.05, -0.06), (0.16, 1.3, -0.05)], [0.12, 0.1, 0.02], 0.06, "bone")
    before = set(b.bm.verts)
    b.slab([(0.0, 0.15), (1.0, 0.0), (0.9, -0.35), (0.0, -0.25)], 0.0, 0.02, "membrane", "bone", inset=(0.8, 0.6),
           raise_=0.01, lower=0.01)
    rot_new(b, before, deg_y=-22, move=(0.3, 0.05, 0.25))
    legs(b, (0.2, -0.2), -0.1, -0.45, 0.55)
    b.mirror_x()
    b.obj("Wings_Legs", root)
    acid_jet(root, M, -0.75, 0.0, 0.1, 0.45)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.16 * s, 1.3, -0.05), root)
    return root


def build_spitter():
    """Acid artillery flyer: a swollen glowing abdomen and a long acid cannon curled forward under it."""
    M = brood_mats("Spitter")
    root = empty("Brood_Spitter", size=1.0)
    secs = [(-2.6, [(0.0, 0.1)])]
    for i, (y, w) in enumerate([(-2.4, 0.9), (-2.0, 1.7), (-1.6, 1.6), (-1.2, 2.1), (-0.8, 1.9), (-0.4, 2.0),
                                (-0.05, 1.5), (0.2, 1.1)]):
        secs.append((y, ring(w, w * 0.85, 10, 0.0, 0.2)))
    b = MB(M)
    b.loft(secs, "chitin", key_fn=lambda i, j: "glow" if i % 2 == 1 and j in (5, 6, 7) else
           ("bone" if j in (1, 2, 3) else "chitin"), cap_key="dark")
    b.sphere((0, 0.6, 0.15), 0.55, "chitin", seg=10, rings=6, scale=(1.1, 1.0, 0.9))
    b.sphere((0, 1.2, 0.2), 0.36, "dark", seg=8, rings=5)
    b.obj("Body", root)
    b = MB(M)
    glow_eyes(b, 1.45, 0.32, 0.16, 0.08, n=4)
    b.obj("Eyes", root)
    b = MB(M)
    # the acid cannon: a bone tube curling down and forward
    b.strip([(0, 0.3, -0.35), (0, 1.2, -0.85), (0, 2.3, -0.85), (0, 3.1, -0.6)], [0.5, 0.42, 0.36, 0.3], 0.4,
            "bone", edge_key="chitin")
    b.sphere((0, 3.15, -0.58), 0.2, "glow", seg=8, rings=4)
    b.obj("Cannon", root)
    b = MB(M)
    for y0, span, cant in ((0.75, 1.6, 15), (0.35, 1.3, 30)):
        before = set(b.bm.verts)
        b.slab([(0.0, 0.2), (span, -0.1), (span * 0.85, -0.5), (0.0, -0.35)], 0.0, 0.02, "membrane", "bone",
               inset=(0.8, 0.6), raise_=0.01, lower=0.01)
        rot_new(b, before, deg_y=-cant, move=(0.35, y0, 0.45))
    legs(b, (0.8, 0.45), -0.1, -0.9, 0.75)
    b.mirror_x()
    b.obj("Wings_Legs", root)
    acid_jet(root, M, -2.6, 0.1, 0.16, 0.8)
    empty("Muzzle_L", (0, 3.3, -0.58), root)
    empty("Muzzle_R", (0, 3.3, -0.58), root)
    return root


def build_needlewing():
    """Dragonfly diver: four long wings, a long thin tail and a bone lance."""
    M = brood_mats("Needlewing")
    root = empty("Brood_Needlewing", size=1.0)
    secs = [(-4.2, [(0.0, 0.1)])]
    for i in range(9):
        y = -3.9 + i * 0.45
        w = 0.28 + 0.03 * i + (0.06 if i % 2 else 0)
        secs.append(oct_sec(y, w, w * 0.9, 0.1))
    secs += [oct_sec(0.35, 0.7, 0.62, 0.1), oct_sec(0.9, 0.78, 0.7, 0.12), oct_sec(1.3, 0.55, 0.5, 0.12)]
    b = MB(M)
    b.loft(secs, "chitin", key_fn=lambda i, j: "glow" if i % 2 == 0 and j == 2 and i < 9 else
           ("bone" if j in (1, 2, 3) else "chitin"), cap_key="dark")
    b.sphere((0, 1.55, 0.14), 0.42, "dark", seg=10, rings=6, scale=(1.25, 0.8, 0.9))
    b.obj("Body", root)
    b = MB(M)
    for s in (1, -1):
        b.sphere((0.3 * s, 1.65, 0.24), 0.2, "glow", seg=8, rings=5)
    b.obj("Eyes", root)
    b = MB(M)
    b.cyl((0, 1.8, 0.05), (0, 3.6, 0.0), 0.12, 0.0, seg=6, key="bone")   # the lance
    for y0, span, sweep in ((0.95, 3.4, 0.25), (0.45, 3.0, 0.55)):
        wing = [(0.0, 0.18), (span * 0.6, 0.15 - sweep * 0.5), (span, -sweep), (span * 0.95, -sweep - 0.32),
                (span * 0.5, -0.35 - sweep * 0.4), (0.0, -0.2)]
        before = set(b.bm.verts)
        b.slab(wing, 0.0, 0.02, "membrane", "bone", inset=(0.85, 0.55), raise_=0.01, lower=0.01)
        rot_new(b, before, deg_y=-6, move=(0.32, y0, 0.3))
    legs(b, (1.0, 0.6), -0.1, -0.6, 0.6)
    b.mirror_x()
    b.obj("Wings", root)
    acid_jet(root, M, -4.2, 0.1, 0.09, 0.6)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.05 * s, 3.6, 0.0), root)
    return root


def build_ravager():
    """Heavy fighter: an armored crab shell with two big pincers."""
    M = brood_mats("Ravager")
    root = empty("Brood_Ravager", size=1.5)
    secs = [(-1.9, [(0.0, 0.2)])]
    for y, w, h in ((-1.6, 2.6, 0.9), (-0.8, 3.6, 1.3), (0.2, 3.9, 1.4), (1.0, 3.3, 1.2), (1.5, 2.2, 0.9)):
        secs.append((y, ring(w, h, 12, 0.0, 0.2)))
    secs.append((1.8, [(0.0, 0.25)]))
    b = MB(M)
    b.loft(secs, "chitin", key_fn=lambda i, j: "bone" if j in (2, 3) else ("dark" if j in (7, 8, 9, 10) else "chitin"),
           cap_key="dark")
    b.obj("Shell", root)
    b = MB(M)
    glow_eyes(b, 1.75, 0.45, 0.35, 0.11, n=4)
    for y in (-0.9, 0.0, 0.8):
        b.sphere((0.9, y, 0.85), 0.16, "glow", seg=8, rings=4)
    b.sphere((0, -1.9, 0.2), 0.3, "glow", seg=8, rings=4)
    b.mirror_x()
    b.obj("Glow", root)
    b = MB(M)
    # pincers: an arm and two hooked jaws each
    b.cyl((1.2, 0.9, -0.1), (1.6, 2.2, -0.1), 0.3, 0.24, seg=7, key="chitin")
    b.sphere((1.6, 2.3, -0.1), 0.4, "chitin", seg=8, rings=5, scale=(1, 1.3, 0.9))
    b.strip([(1.75, 2.55, 0.05), (1.9, 3.3, 0.1), (1.6, 3.9, 0.1), (1.2, 4.1, 0.05)], [0.4, 0.3, 0.2, 0.04], 0.24, "bone")
    b.strip([(1.55, 2.55, -0.25), (1.4, 3.2, -0.3), (1.15, 3.6, -0.25)], [0.32, 0.22, 0.04], 0.2, "bone")
    for k, y in enumerate((-1.2, -0.3, 0.6)):
        b.cyl((1.5, y, 0.6), (1.7, y - 0.4, 1.3 - k * 0.1), 0.12, 0.0, seg=5, key="bone")  # shell spikes
    legs(b, (0.4, -0.4, -1.1), -0.2, -1.0, 2.2)
    b.mirror_x()
    b.obj("Pincers", root)
    acid_jet(root, M, -1.95, 0.2, 0.24, 1.0)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (1.3 * s, 4.0, 0.0), root)
    return root


def build_leech():
    """The chaser: a segmented eel with a round mouth full of teeth. It latches onto your wingmen."""
    M = brood_mats("Leech")
    root = empty("Brood_Leech", size=1.0)
    secs = [(-3.4, [(0.25, 0.0)])]
    for i in range(11):
        y = -3.1 + i * 0.5
        x = 0.35 * math.sin(y * 1.2)
        w = 0.5 + 0.06 * i + (0.1 if i % 2 else 0.0)
        secs.append((y, ring(w, w * 0.9, 10, x, 0.0)))
    secs.append((2.4, ring(1.55, 1.4, 10, 0.0, 0.0)))
    b = MB(M)
    b.loft(secs, "flesh", key_fn=lambda i, j: "bone" if i % 2 == 0 and j in (1, 2, 3) else
           ("chitin" if j in (1, 2, 3, 4, 0) else "flesh"), cap_key="dark")
    b.obj("Body", root)
    b = MB(M)
    b.cyl((0, 2.35, 0), (0, 2.45, 0), 0.55, seg=12, key="glow")       # the glowing throat
    b.obj("Throat", root)
    b = MB(M)
    for k in range(10):
        a = 2 * math.pi * k / 10
        c = Vector((0.7 * math.cos(a), 2.4, 0.62 * math.sin(a)))
        tip = Vector((0.3 * math.cos(a), 2.95, 0.27 * math.sin(a)))
        b.cyl(tuple(c), tuple(tip), 0.1, 0.0, seg=4, key="bone")
    for i in range(0, 10, 2):
        y = -2.6 + i * 0.5
        b.sphere((0.35 * math.sin(y * 1.2), y, 0.4 + 0.02 * i), 0.12, "glow", seg=6, rings=3)
    b.obj("Teeth", root)
    b = MB(M)
    for y in (-2.0, -0.8, 0.4):
        x = 0.35 * math.sin(y * 1.2)
        b.strip([(x + 0.35, y, 0.0), (x + 1.0, y - 0.5, 0.05), (x + 1.2, y - 1.1, 0.0)], [0.4, 0.3, 0.03], 0.05,
                "membrane", edge_key="bone")
        b.strip([(x - 0.35, y, 0.0), (x - 1.0, y - 0.5, 0.05), (x - 1.2, y - 1.1, 0.0)], [0.4, 0.3, 0.03], 0.05,
                "membrane", edge_key="bone")
    b.obj("Fins", root)
    acid_jet(root, M, -3.4, 0.0, 0.12, 0.6, x=0.25)
    empty("Muzzle_L", (0, 3.0, 0), root)
    empty("Muzzle_R", (0, 3.0, 0), root)
    return root


def build_sporecaster():
    """A floating jellyfish with a ribbed bell on top and glowing spore pods (mines) hanging from its tendrils."""
    M = brood_mats("Sporecaster")
    root = empty("Brood_Sporecaster", size=1.2)
    b = MB(M)
    secs = [(2.2, [(0.0, 0.0)])]
    for y, r in ((2.0, 0.8), (1.6, 1.45), (1.0, 1.85), (0.4, 2.0), (0.0, 1.95), (-0.2, 1.7)):
        secs.append((y, ring(r * 2, r * 2, 16, 0.0, 0.0)))
    b.loft(secs, "membrane", key_fn=lambda i, j: "chitin" if j % 4 == 0 else ("bone" if i == 5 else "membrane"),
           cap_key="flesh")
    for v in b.bm.verts:          # built along Y: turn the dome to face up
        x, y, z = v.co
        v.co = Vector((x, z, y + 1.0))
    b.obj("Bell", root)
    b = MB(M)
    b.sweep_ring(1.75, [(-0.12, -0.1), (0.12, -0.1), (0.12, 0.1), (-0.12, 0.1)], "glow", seg=24, center=(0, 0, 0.85))
    for k in range(6):
        a = 2 * math.pi * k / 6
        b.sphere((1.2 * math.cos(a), 1.2 * math.sin(a), 2.55), 0.2, "glow", seg=8, rings=4)
    b.sphere((0, 0, 0.9), 1.0, "glow", seg=12, rings=6, scale=(1, 1, 0.45))
    b.obj("Glow", root)
    b = MB(M)
    for k in range(8):
        a = 2 * math.pi * (k + 0.5) / 8
        x, y = 1.45 * math.cos(a), 1.45 * math.sin(a)
        path = [(x, y, 0.8), (x * 0.9, y * 0.9 - 0.4, -0.6), (x * 1.0, y - 1.0, -1.9), (x * 0.8, y * 0.8 - 1.8, -3.0)]
        b.strip(path, [0.3, 0.24, 0.16, 0.04], 0.12, "flesh", edge_key="chitin")
        b.sphere((x * 0.8, y * 0.8 - 1.85, -3.1), 0.24, "glow", seg=8, rings=4)
    b.obj("Tendrils", root)
    acid_jet(root, M, -1.9, 0.9, 0.3, 0.6)
    empty("Muzzle_L", (0, 2.0, 0.9), root)
    empty("Muzzle_R", (0, 2.0, 0.9), root)
    return root


def build_gloomray():
    """Manta-ray bomber: wide drooping wings, two horns, a whip tail, acid bombs slung underneath."""
    M = brood_mats("Gloomray")
    root = empty("Brood_Gloomray", size=2.0)
    secs = [(3.0, [(0.0, 0.1)])]
    for y, w, h in ((2.6, 1.6, 0.6), (1.8, 4.6, 0.9), (0.8, 8.4, 1.0), (0.0, 9.2, 0.95), (-0.8, 7.0, 0.8),
                    (-1.6, 3.4, 0.6), (-2.2, 1.2, 0.4)):
        secs.append((y, ring(w, h, 10, 0.0, 0.0)))
    secs.append((-2.5, [(0.0, 0.0)]))
    b = MB(M)
    b.loft(secs, "chitin", key_fn=lambda i, j: ("bone" if i % 2 else "chitin") if j in (1, 2, 3) else "flesh",
           cap_key="dark")
    for v in b.bm.verts:          # wingtips droop and sweep back like a ray
        x, y, z = v.co
        v.co = Vector((x, y - 0.12 * x * x, z - 0.04 * x * x + 0.05 * abs(x)))
    b.obj("Body", root)
    b = MB(M)
    for s in (1, -1):
        b.strip([(0.55 * s, 2.6, 0.0), (0.95 * s, 3.4, -0.05), (0.65 * s, 4.0, -0.15)], [0.35, 0.25, 0.04], 0.2, "bone")
    b.strip([(0, -2.4, 0.0), (0, -3.8, 0.1), (0.25, -5.2, 0.2), (0.0, -6.6, 0.1)], [0.4, 0.25, 0.14, 0.02], 0.14, "chitin",
            edge_key="bone")
    b.obj("Horns_Tail", root)
    b = MB(M)
    glow_eyes(b, 2.4, 0.3, 0.45, 0.12)
    for k in range(4):
        b.sphere((-0.9 + k * 0.6, -0.1, -0.6), 0.24, "glow", seg=8, rings=5, scale=(1, 1.3, 1))
    for s in (1, -1):
        for k in range(3):
            x = 1.4 + k * 0.7
            b.box((x * s, 0.5 - 0.12 * x * x, 0.5 - 0.04 * x * x), (0.35, 0.12, 0.05), "glow")
    b.obj("Glow", root)
    acid_jet(root, M, -2.45, 0.0, 0.2, 0.7)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.65 * s, 4.0, -0.15), root)
    for k in range(4):
        empty(f"Bomb_{k + 1}", (-0.9 + k * 0.6, -0.1, -0.8), root)
    return root


def build_hive_tyrant():
    """Mission 1 boss: the Brood's flying queen. Four glowing sacs on its body are the weak points (Core_1..4)."""
    M = brood_mats("Tyrant")
    root = empty("Brood_HiveTyrant", size=3.0)
    secs = [(-8.5, [(0.0, 0.4)])]
    prof = [(-8.0, 0.8, 0.7), (-6.8, 1.4, 1.2), (-5.4, 2.4, 1.9), (-3.8, 3.6, 2.6), (-2.0, 4.4, 3.0), (0.0, 4.6, 3.1),
            (2.0, 4.0, 2.8), (3.6, 3.0, 2.3), (4.8, 2.2, 1.8)]
    for y, w, h in prof:
        secs.append((y, ring(w, h, 12, 0.0, 0.3)))
    b = MB(M)
    b.loft(secs, "chitin", key_fn=lambda i, j: "bone" if j in (2, 3) else ("flesh" if j in (8, 9) else "chitin"),
           cap_key="dark")
    # head and crown
    b.loft([(4.7, ring(2.3, 1.9, 12, 0, 0.5)), (6.0, ring(2.6, 2.0, 12, 0, 0.6)), (7.0, ring(1.6, 1.3, 12, 0, 0.5)),
            (7.5, ring(0.6, 0.5, 12, 0, 0.4))], "chitin", key_fn=lambda i, j: "bone" if j in (2, 3) else "chitin",
           cap_key="dark")
    b.obj("Body", root)
    b = MB(M)
    for k, (x, y, h) in enumerate(((0.0, 6.0, 2.4), (0.7, 5.7, 2.0), (1.2, 5.2, 1.7), (1.5, 4.5, 1.4))):
        for s in ((1, -1) if x else (1,)):
            b.cyl((x * s, y, 1.4), (x * 1.5 * s, y - 1.2, 1.4 + h), 0.22, 0.0, seg=6, key="bone")
    for y in (2.6, 0.6, -1.4, -3.4, -5.2):
        b.cyl((0, y, 1.9 - abs(y + 0.6) * 0.12), (0, y - 0.8, 3.0 - abs(y + 0.6) * 0.15), 0.25, 0.0, seg=6, key="bone")
    b.obj("Crown_Spines", root)
    b = MB(M)
    for s in (1, -1):
        b.strip([(0.8 * s, 7.0, 0.0), (1.9 * s, 8.4, -0.2), (1.6 * s, 9.8, -0.3), (0.6 * s, 10.5, -0.2)],
                [0.8, 0.6, 0.4, 0.05], 0.4, "bone", edge_key="chitin")
    b.obj("Mandibles", root)
    b = MB(M)
    glow_eyes(b, 7.0, 0.95, 0.65, 0.2, n=4)
    b.cyl((0, 7.45, 0.4), (0, 7.55, 0.4), 0.42, seg=10, key="glow")   # throat
    b.obj("Eyes", root)
    # the weak points: four big glowing sacs
    cores = [(2.0, 0.5, 0.9), (-2.0, 0.5, 0.9), (1.6, -3.0, 0.8), (-1.6, -3.0, 0.8)]
    b = MB(M)
    for x, y, z in cores:
        b.sphere((x, y, z), 1.0, "glow", seg=12, rings=8, scale=(0.8, 1.2, 1.0))
    b.obj("Glow_Cores", root)
    b = MB(M)
    # great wings with bone struts
    wing = [(1.8, 1.6), (7.5, 3.0), (12.0, 0.6), (11.2, -1.2), (8.5, -2.4), (5.0, -3.2), (2.2, -3.6)]
    before = set(b.bm.verts)
    b.slab(wing, 0.0, 0.06, "membrane", "bone", bot_key="flesh", inset=(0.85, 0.75), raise_=0.02, lower=0.02)
    for tip in ((7.5, 3.0), (12.0, 0.6), (8.5, -2.4)):
        b.strip([(1.9, 0.6, 0.08), (tip[0] * 0.55, (tip[1] + 0.6) * 0.55, 0.1), (tip[0], tip[1], 0.08)],
                [0.5, 0.35, 0.08], 0.22, "bone")
    rot_new(b, before, deg_y=-14, move=(0.0, 0.2, 1.6))
    b.mirror_x()
    b.obj("Wings", root)
    b = MB(M)
    b.strip([(0, -8.3, 0.4), (0.6, -10.2, 0.2), (-0.4, -12.0, 0.4), (0.2, -13.6, 0.6)], [1.0, 0.7, 0.4, 0.05], 0.6,
            "chitin", edge_key="bone")
    legs(b, (2.5, 0.5, -1.5), -0.6, -2.6, 2.8)
    b.obj("Tail", root)
    acid_jet(root, M, -8.5, 0.4, 0.5, 1.6)
    for i, c in enumerate(cores):
        empty(f"Core_{i + 1}", c, root)
    for s, side in ((1, "R"), (-1, "L")):
        empty(f"Muzzle_{side}", (0.6 * s, 10.5, -0.2), root)
    return root


# ------------------------------------------------------------------ land vehicles (feet at z = 0)
def build_crawler():
    """Centipede tank: five armored segments, twenty legs, an acid cannon sac on its back."""
    M = brood_mats("Crawler")
    root = empty("Brood_Crawler", size=1.5)
    b = MB(M)
    for k in range(5):
        y = 2.4 - k * 1.25
        r = 0.95 - abs(k - 1.5) * 0.08
        b.sphere((0, y, 1.35), r, "chitin", seg=12, rings=7, scale=(1.25, 0.85, 0.8))
        b.sphere((0, y + 0.1, 1.75), r * 0.85, "bone", seg=10, rings=5, scale=(1.2, 0.6, 0.35))
    b.sphere((0, 3.6, 1.2), 0.7, "dark", seg=10, rings=6, scale=(1.1, 0.9, 0.8))
    b.obj("Segments", root)
    b = MB(M)
    glow_eyes(b, 4.15, 1.35, 0.3, 0.1, n=4)
    b.sphere((0, 0.2, 2.6), 0.75, "glow", seg=12, rings=7)        # the acid mortar sac
    b.obj("Glow", root)
    b = MB(M)
    b.cyl((0, 0.4, 2.7), (0, 2.0, 3.6), 0.28, 0.22, seg=8, key="bone")  # mortar tube
    b.strip([(0.4, 3.9, 1.0), (0.85, 4.6, 0.9), (0.55, 5.1, 0.8)], [0.3, 0.2, 0.03], 0.18, "bone")
    for k in range(5):
        y = 2.4 - k * 1.25
        knee = (1.6, y + 0.1, 1.5)
        b.cyl((0.8, y, 1.2), knee, 0.12, 0.1, seg=5, key="dark")
        b.cyl(knee, (1.9, y + 0.35, 0.0), 0.1, 0.03, seg=5, key="bone")
    b.mirror_x()
    b.obj("Legs", root)
    empty("Muzzle_L", (0, 2.05, 3.65), root)
    empty("Muzzle_R", (0, 2.05, 3.65), root)
    return root


def build_burrower():
    """Wide armored tick with two drill mandibles. Digs up out of the ground and charges."""
    M = brood_mats("Burrower")
    root = empty("Brood_Burrower", size=1.5)
    b = MB(M)
    b.sphere((0, 0, 1.1), 1.0, "chitin", seg=14, rings=8, scale=(2.0, 2.2, 0.9))
    for k, y in enumerate((1.1, 0.0, -1.1)):
        b.sphere((0, y, 1.75), 1.0, "bone", seg=12, rings=6, scale=(1.7 - abs(y) * 0.2, 0.55, 0.3))
    b.sphere((0, 2.1, 0.9), 0.75, "dark", seg=10, rings=6, scale=(1.3, 0.8, 0.8))
    b.obj("Shell", root)
    b = MB(M)
    glow_eyes(b, 2.65, 1.1, 0.45, 0.13, n=4)
    b.obj("Eyes", root)
    b = MB(M)
    # drills: stacked cones that read as spirals
    for k in range(4):
        y = 2.5 + k * 0.45
        b.cyl((0.7, y, 0.7), (0.7, y + 0.6, 0.7), 0.42 - k * 0.1, 0.12 - k * 0.025, seg=6, key="bone")
    for k in range(3):
        b.cyl((1.4 - k * 0.15, 1.0 - k * 1.0, 1.4), (1.9 - k * 0.15, 0.6 - k * 1.0, 1.9), 0.13, 0.0, seg=5, key="bone")
    legs(b, (1.2, 0.0, -1.2), 0.8, 0.0, 2.8)
    b.mirror_x()
    b.obj("Drills_Legs", root)
    empty("Muzzle_L", (-0.7, 4.3, 0.7), root)
    empty("Muzzle_R", (0.7, 4.3, 0.7), root)
    return root


def build_siege_grub():
    """Huge slug artillery: lobs glowing acid shells into the sky from the mortar sac on its back."""
    M = brood_mats("SiegeGrub")
    root = empty("Brood_SiegeGrub", size=2.0)
    secs = [(-4.6, [(0.0, 0.5)])]
    for y, w, h in ((-4.2, 1.6, 1.1), (-3.2, 2.8, 2.0), (-1.8, 3.5, 2.6), (-0.2, 3.7, 2.8), (1.4, 3.3, 2.5),
                    (2.6, 2.6, 2.0), (3.4, 1.8, 1.5)):
        secs.append((y, ring(w, h, 12, 0.0, h / 2)))
    secs.append((3.8, [(0.0, 0.7)]))
    b = MB(M)
    b.loft(secs, "flesh", key_fn=lambda i, j: "chitin" if j in (1, 2, 3, 4) else ("dark" if j in (8, 9) else "flesh"),
           cap_key="dark")
    for y in (2.0, 0.6, -0.8, -2.2, -3.4):
        b.sphere((0, y, 2.4 - abs(y + 0.6) * 0.15), 1.0, "bone", seg=10, rings=5, scale=(1.5, 0.45, 0.3))
    b.obj("Body", root)
    b = MB(M)
    b.sphere((0, -0.9, 3.1), 1.15, "glow", seg=12, rings=8, scale=(1, 1.1, 0.95))
    glow_eyes(b, 3.6, 1.3, 0.35, 0.12)
    b.obj("Glow", root)
    b = MB(M)
    b.cyl((0, -0.6, 3.6), (0, 1.6, 5.6), 0.5, 0.38, seg=10, key="bone")
    b.cyl((0, 1.5, 5.5), (0, 1.75, 5.75), 0.48, 0.5, seg=10, key="chitin")
    for s in (1, -1):
        b.strip([(0.4 * s, 3.5, 1.4), (0.9 * s, 4.4, 1.9), (1.2 * s, 5.0, 1.7)], [0.18, 0.12, 0.02], 0.1, "bone")
        for k in range(5):
            b.cyl((1.5 * s, 2.0 - k * 1.3, 0.4), (1.9 * s, 2.2 - k * 1.3, 0.0), 0.25, 0.1, seg=5, key="chitin")
    b.obj("Mortar", root)
    empty("Muzzle_L", (0, 1.8, 5.8), root)
    empty("Muzzle_R", (0, 1.8, 5.8), root)
    return root


# ------------------------------------------------------------------ turrets (base at z = 0)
def roots(b, n, r0, r1, key="chitin"):
    for k in range(n):
        a = 2 * math.pi * (k + 0.3) / n
        b.strip([(r0 * math.cos(a), r0 * math.sin(a), 0.9), (r1 * 0.7 * math.cos(a), r1 * 0.7 * math.sin(a), 0.4),
                 (r1 * math.cos(a + 0.2), r1 * math.sin(a + 0.2), 0.05)], [0.45, 0.35, 0.05], 0.3, key, edge_key="bone")


def build_spore_tower():
    """Anti-air stalk: a glowing spore bulb in a cage of bone petals."""
    M = brood_mats("SporeTower")
    root = empty("Brood_SporeTower", size=1.5)
    b = MB(M)
    b.cyl((0, 0, 0), (0, 0, 5.2), 0.7, 0.4, seg=8, key="chitin")
    for z in (1.0, 2.2, 3.4, 4.5):
        b.cyl((0, 0, z), (0, 0, z + 0.3), 0.75 - z * 0.06, 0.7 - z * 0.06, seg=8, key="bone")
    roots(b, 5, 0.6, 2.2)
    b.obj("Stalk", root)
    b = MB(M)
    b.sphere((0, 0, 6.2), 1.05, "glow", seg=12, rings=8)
    b.obj("Bulb", root)
    b = MB(M)
    for k in range(6):
        a = 2 * math.pi * k / 6
        c, s = math.cos(a), math.sin(a)
        b.strip([(0.4 * c, 0.4 * s, 5.0), (1.4 * c, 1.4 * s, 5.8), (1.3 * c, 1.3 * s, 6.9), (0.5 * c, 0.5 * s, 7.6)],
                [0.5, 0.6, 0.4, 0.05], 0.12, "bone", edge_key="chitin")
    b.obj("Petals", root)
    empty("Muzzle_L", (0, 0, 7.4), root)
    empty("Muzzle_R", (0, 0, 7.4), root)
    return root


def build_acid_geyser():
    """A vent mound with a glowing acid pit that bursts upward."""
    M = brood_mats("AcidGeyser")
    root = empty("Brood_AcidGeyser", size=1.5)
    b = MB(M)
    b.cyl((0, 0, 0), (0, 0, 1.9), 2.8, 1.0, seg=10, key="chitin")
    b.cyl((0, 0, 1.9), (0, 0, 2.2), 1.05, 1.15, seg=10, key="bone")
    for k in range(7):
        a = 2 * math.pi * k / 7
        b.cyl((1.0 * math.cos(a), 1.0 * math.sin(a), 2.0), (1.5 * math.cos(a), 1.5 * math.sin(a), 3.2), 0.18, 0.0,
              seg=5, key="bone")
        b.cyl((2.3 * math.cos(a + 0.4), 2.3 * math.sin(a + 0.4), 0.3), (2.6 * math.cos(a + 0.4), 2.6 * math.sin(a + 0.4), 1.1),
              0.15, 0.0, seg=5, key="bone")
    b.obj("Mound", root)
    b = MB(M)
    b.cyl((0, 0, 2.15), (0, 0, 2.25), 0.85, seg=10, key="glow")
    for k in range(5):
        a = 2 * math.pi * (k + 0.5) / 5
        b.box((1.6 * math.cos(a), 1.6 * math.sin(a), 1.05), (0.15, 0.6, 0.1), "glow", rot=(0, 0, math.degrees(a)))
    b.obj("Glow", root)
    empty("Muzzle_L", (0, 0, 2.6), root)
    empty("Muzzle_R", (0, 0, 2.6), root)
    return root


def build_hive_spire():
    """A tall twisted bone spire studded with eyes. Watches, fires, and marks Brood ground."""
    M = brood_mats("HiveSpire")
    root = empty("Brood_HiveSpire", size=2.0)
    secs = []
    for k in range(12):
        z = k * 1.1
        w = 2.4 * (1.0 - k / 13.0) + 0.2
        cx = 0.4 * math.sin(k * 0.6)
        secs.append((z, ring(w, w, 8, cx, 0.4 * math.cos(k * 0.6))))
    secs.append((13.2, [(0.3, 0.2)]))
    b = MB(M)
    b.loft(secs, "bone", key_fn=lambda i, j: "chitin" if (i + j) % 3 == 0 else "bone", cap_key="dark")
    # the loft runs along Y: stand it up
    for v in b.bm.verts:
        x, y, z = v.co
        v.co = Vector((x, -z, y))
    roots(b, 6, 1.0, 3.2)
    b.obj("Spire", root)
    b = MB(M)
    for k in (2, 4, 6, 8, 10):
        z = k * 1.1
        w = 2.4 * (1.0 - k / 13.0) + 0.2
        cx, cz = 0.4 * math.sin(k * 0.6), 0.4 * math.cos(k * 0.6)
        a = k * 1.7
        b.sphere((cx + w * 0.5 * math.cos(a), -cz + w * 0.5 * math.sin(a), z), 0.22 + 0.02 * (10 - k), "glow",
                 seg=8, rings=5)
    b.obj("Eyes", root)
    empty("Muzzle_L", (0.3, -0.2, 13.0), root)
    empty("Muzzle_R", (0.3, -0.2, 13.0), root)
    return root


SHIPS.update({
    "mite": ("brood", "Brood_Mite", build_mite),
    "spitter": ("brood", "Brood_Spitter", build_spitter),
    "needlewing": ("brood", "Brood_Needlewing", build_needlewing),
    "ravager": ("brood", "Brood_Ravager", build_ravager),
    "leech": ("brood", "Brood_Leech", build_leech),
    "sporecaster": ("brood", "Brood_Sporecaster", build_sporecaster),
    "gloomray": ("brood", "Brood_Gloomray", build_gloomray),
    "hive_tyrant": ("brood", "Brood_HiveTyrant", build_hive_tyrant),
    "crawler": ("brood", "Brood_Crawler", build_crawler),
    "burrower": ("brood", "Brood_Burrower", build_burrower),
    "siege_grub": ("brood", "Brood_SiegeGrub", build_siege_grub),
    "spore_tower": ("brood", "Brood_SporeTower", build_spore_tower),
    "acid_geyser": ("brood", "Brood_AcidGeyser", build_acid_geyser),
    "hive_spire": ("brood", "Brood_HiveSpire", build_hive_spire),
})
