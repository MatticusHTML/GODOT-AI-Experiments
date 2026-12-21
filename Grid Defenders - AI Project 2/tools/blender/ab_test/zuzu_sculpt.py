"""Zuzu the goldfish, version 5: the sculpt (2026-12-21).

He is modelled the way a character artist would: one solid clay shape with everything part of it (heavy brows, real
eyelids around sunken eyes, a pouty mouth, fins growing out of the body), then scales carved into the skin, then a
hand-painted style coat that follows the forms (golden on the high points, deep red-orange in the folds).
The clay is a distance field (numpy) turned into a mesh by OpenVDB. zuzu_fish.py makes the game model from it.

Nose +Y, up +Z, about 1 m long.
"""
import math
import numpy as np

F = np.float32
R_EYE = 0.118
EYE = np.array([0.140, 0.205, 0.045])       # right eye (mirror x for the left)
EYE_YAW = 13.0                               # the sockets face a little outward
LID_R = 0.1193                               # the blinking lid: a shell between the eyeball and the socket
SOCKET_R = 0.1207
UPPER = (0.093, 0.155, -1.5)                  # upper lid line in the eye's own space: height, slope (grumpy), arch
LOWER = (-0.104, 0.02, 0.5)


# ------------------------------------------------------------------------------------------------ small helpers
def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def sstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def catmull(pts, per=8):
    p = [np.array(q, float) for q in pts]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for s in range(per):
            t = s / per
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t
                              + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    out.append(p[-2])
    return np.array(out)


def ellipsoid(x, y, z, c, r):
    a, b, d = (x - c[0]) / r[0], (y - c[1]) / r[1], (z - c[2]) / r[2]
    k0 = np.sqrt(a * a + b * b + d * d)
    k1 = np.sqrt((a / r[0]) ** 2 + (b / r[1]) ** 2 + (d / r[2]) ** 2)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)


def tube(x, y, z, pts, radii, per=14):
    """A smooth bent sausage through pts, with a radius at each point."""
    q = catmull([(*p, r) for p, r in zip(pts, radii)], per)
    best = None
    for a, b in zip(q[:-1], q[1:]):
        d = b[:3] - a[:3]
        L2 = float(d @ d) + 1e-12
        t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1] + (z - a[2]) * d[2]) / L2, 0, 1)
        e = np.sqrt((x - a[0] - t * d[0]) ** 2 + (y - a[1] - t * d[1]) ** 2 + (z - a[2] - t * d[2]) ** 2) - (a[3] + (b[3] - a[3]) * t)
        best = e if best is None else np.minimum(best, e)
    return best


# ------------------------------------------------------------------------------------------------ fins (leaf shapes)
class Leaf:
    """A fin drawn by its two edges, both running from the root to the tip. Everything flows from root to tip:
    `beta` runs 0..1 from one edge to the other, so rays and paint strokes follow the shape like a drawn fin."""

    def __init__(self, edge0, edge1, res=0.002, pad=0.08):
        e0, e1 = catmull(edge0, 10), catmull(edge1, 10)
        self.tip = e0[-1]
        root = 0.5 * (e0[0] + e1[0])
        poly = np.vstack([e0, e1[::-1]])
        self.lo = poly.min(0) - pad
        n = np.ceil((poly.max(0) + pad - self.lo) / res).astype(int) + 1
        self.res = res
        A, B = np.meshgrid(self.lo[0] + np.arange(n[0]) * res, self.lo[1] + np.arange(n[1]) * res, indexing="ij")
        d0, d1 = self._dist(A, B, e0), self._dist(A, B, e1)
        droot = self._dist(A, B, np.array([e0[0], e1[0]]))
        inside = np.zeros(A.shape, bool)
        for a, b in zip(poly, np.roll(poly, -1, 0)):
            c = (a[1] > B) != (b[1] > B)
            with np.errstate(divide="ignore", invalid="ignore"):
                inside ^= c & (A < (b[0] - a[0]) * (B - a[1]) / (b[1] - a[1]) + a[0])
        d = np.minimum(np.minimum(d0, d1), droot)
        self.d = np.where(inside, -d, d).astype(F)
        self.edge = np.minimum(d0, d1).astype(F)                  # distance to the free edges (not the root)
        self.beta = (d0 / np.maximum(d0 + d1, 1e-6)).astype(F)
        dt = np.hypot(A - self.tip[0], B - self.tip[1])
        self.along = (droot / np.maximum(droot + dt, 1e-6)).astype(F)          # 0 at the root, 1 at the tip

    @staticmethod
    def _dist(A, B, line):
        best = np.full(A.shape, 9.0)
        for a, b in zip(line[:-1], line[1:]):
            d = b - a
            t = np.clip(((A - a[0]) * d[0] + (B - a[1]) * d[1]) / (d @ d + 1e-12), 0, 1)
            best = np.minimum(best, np.hypot(A - a[0] - t * d[0], B - a[1] - t * d[1]))
        return best

    def sample(self, a, b, *names):
        n0, n1 = self.d.shape
        fa = np.clip((a - self.lo[0]) / self.res, 0, n0 - 1.001)
        fb = np.clip((b - self.lo[1]) / self.res, 0, n1 - 1.001)
        i, j = fa.astype(np.int32), fb.astype(np.int32)
        fa, fb = (fa - i).astype(F), (fb - j).astype(F)
        out = []
        for nm in names:
            g = getattr(self, nm)
            out.append((g[i, j] * (1 - fa) + g[i + 1, j] * fa) * (1 - fb) + (g[i, j + 1] * (1 - fa) + g[i + 1, j + 1] * fa) * fb)
        return out


# side-view drawings, (y, z)
DORSAL = Leaf([(0.115, 0.17), (0.108, 0.285), (0.07, 0.385), (-0.005, 0.462), (-0.10, 0.50), (-0.185, 0.512)],
              [(-0.215, 0.13), (-0.180, 0.25), (-0.150, 0.33), (-0.140, 0.41), (-0.158, 0.47), (-0.185, 0.512)])
TAIL_UP = Leaf([(-0.30, 0.05), (-0.385, 0.085), (-0.435, 0.175), (-0.480, 0.275), (-0.565, 0.345), (-0.700, 0.375)],
               [(-0.33, 0.0), (-0.445, 0.012), (-0.545, 0.055), (-0.635, 0.135), (-0.685, 0.245), (-0.700, 0.375)])
TAIL_LO = Leaf([(-0.30, -0.02), (-0.385, -0.035), (-0.418, -0.105), (-0.440, -0.185), (-0.490, -0.255), (-0.575, -0.305)],
               [(-0.33, 0.03), (-0.445, 0.012), (-0.520, -0.035), (-0.570, -0.115), (-0.590, -0.21), (-0.575, -0.305)])
# the side fin in its own plane: (out from the body, across)
PEC = Leaf([(-0.03, 0.030), (0.045, 0.046), (0.115, 0.050), (0.165, 0.030), (0.205, -0.022)],
           [(-0.03, -0.030), (0.045, -0.038), (0.105, -0.050), (0.160, -0.046), (0.205, -0.022)])
_A = np.array([0.84, -0.36, -0.46])
PEC_O = np.array([0.182, 0.085, -0.118])
PEC_A = _A / np.linalg.norm(_A)                                 # out along the fin
_N = np.array([0.45, 0.80, 0.0]) - (np.array([0.45, 0.80, 0.0]) @ PEC_A) * PEC_A
PEC_N = _N / np.linalg.norm(_N)                                 # the fin's face
PEC_B = np.cross(PEC_N, PEC_A)


def wave_dorsal(y, z):
    h = np.clip(z - 0.25, 0, 1)
    return 0.10 * h * np.sin(14 * y + 5 * z) * 0.5


def wave_up(y, z):
    r = np.clip(-0.36 - y, 0, 1)
    return 0.16 * r * r * 1.3 + 0.020 * np.sin(11 * (z - 0.6 * y)) * np.clip(r * 5, 0, 1)


def wave_lo(y, z):
    r = np.clip(-0.36 - y, 0, 1)
    return -0.10 * r * r + 0.016 * np.sin(13 * (z + 0.8 * y) + 1.0) * np.clip(r * 5, 0, 1)


def leaf_field(leaf, a, b, c, thick, rays, ridge, edge_t=0.0032, lam=0.045, root_t=0.0):
    d2, beta, along, edge = leaf.sample(a, b, "d", "beta", "along", "edge")
    inn = np.clip(edge, 0, 1) * (d2 < 0)
    # rays: soft rounded folds that fade out at the tip and at the rim
    fold = np.cos(2 * math.pi * rays * beta)
    fold = np.sign(fold) * np.abs(fold) ** 0.8
    amp = ridge * sstep(0.0, 0.03, inn) * sstep(0.02, 0.2, along) * (1 - 0.55 * sstep(0.55, 1.0, along))
    t = edge_t + thick * (1 - np.exp(-inn / lam)) * (1 - 0.45 * along) + root_t * np.exp(-along / 0.12)
    t = t + amp * fold
    return smax(np.abs(c) - t, d2, 0.006), beta, along, inn, fold


def fin_fields(x, y, z, extra=False):
    """The four kinds of fin; each returns distance (and the drawing coordinates for the paint)."""
    out = {}
    out["dorsal"] = leaf_field(DORSAL, y, z, x - wave_dorsal(y, z), 0.018, 4.5, 0.0066, root_t=0.012)
    out["tail_up"] = leaf_field(TAIL_UP, y, z, x - wave_up(y, z), 0.022, 2.5, 0.0078, root_t=0.022)
    out["tail_lo"] = leaf_field(TAIL_LO, y, z, x - wave_lo(y, z), 0.019, 2.5, 0.0062, root_t=0.022)
    ax = np.abs(x)
    q = (ax - PEC_O[0], y - PEC_O[1], z - PEC_O[2])
    a = q[0] * PEC_A[0] + q[1] * PEC_A[1] + q[2] * PEC_A[2]
    b = q[0] * PEC_B[0] + q[1] * PEC_B[1] + q[2] * PEC_B[2]
    c = q[0] * PEC_N[0] + q[1] * PEC_N[1] + q[2] * PEC_N[2]
    c = c + 0.45 * np.clip(a, 0, 1) ** 2 - 0.006 * np.sin(b * 60) * np.clip(a * 8, 0, 1)
    out["pec"] = leaf_field(PEC, a, b, c, 0.015, 2.5, 0.0040, lam=0.03, root_t=0.012)
    return out if extra else {k: v[0] for k, v in out.items()}


# ------------------------------------------------------------------------------------------------ the clay
def eye_space(ax, y, z):
    t = math.radians(EYE_YAW)
    qx, qy, qu = ax - EYE[0], y - EYE[1], z - EYE[2]
    qr = qx * math.cos(t) - qy * math.sin(t)                    # outward
    qf = qx * math.sin(t) + qy * math.cos(t)                    # forward
    return qr, qf, qu


def lid_lines(qr):
    qr = np.clip(qr, -0.12, 0.12)
    return UPPER[0] + UPPER[1] * qr + UPPER[2] * qr * qr, LOWER[0] + LOWER[1] * qr + LOWER[2] * qr * qr


def body_field(x, y, z):
    ax = np.abs(x)
    d = ellipsoid(ax, y, z, (0, -0.02, -0.005), (0.215, 0.285, 0.262))
    d = smin(d, ellipsoid(ax, y, z, (0, 0.105, 0.03), (0.205, 0.175, 0.205)), 0.08)            # head
    # the back end narrows into the tail stalk
    d = smin(d, tube(ax, y, z, [(0, -0.17, 0.0), (0, -0.25, 0.006), (0, -0.325, 0.012), (0, -0.395, 0.014)], [0.165, 0.108, 0.054, 0.029]), 0.05)
    return d


def clay(P):
    """Signed distance of the whole sculpt at points P (n, 3)."""
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    ax = np.sqrt(x * x + 0.0001)                                # mirrored left/right, rounded where the halves meet
    d = body_field(x, y, z)
    front = y.max() > -0.13
    if front:
        d = smin(d, ellipsoid(ax, y, z, (0, 0.222, -0.092), (0.138, 0.090, 0.080)), 0.06)        # muzzle
        d = smin(d, ellipsoid(ax, y, z, (0.105, 0.165, -0.085), (0.080, 0.085, 0.065)), 0.05)      # cheeks
        qr, qf, qu = eye_space(ax, y, z)
        rb = np.sqrt(qr * qr + qf * qf + qu * qu)
        d = smin(d, rb - 0.1385, 0.035)                                                              # the lids' outer skin
        # nose bridge, running down from the forehead between the eyes to the mouth
        d = smin(d, tube(ax, y, z, [(0, 0.20, 0.155), (0, 0.262, 0.105), (0, 0.280, 0.04), (0, 0.272, -0.03)], [0.060, 0.050, 0.043, 0.038]), 0.04)
        up, lo = lid_lines(qr)
        o = smax(smax(qu - up, lo - qu, 0.03), -0.038 - qf, 0.02)
        o = smax(o, np.sqrt(qr * qr + qu * qu) - 0.1190, 0.02)                                        # a round opening
        o = smax(o, rb - 0.160, 0.01)
        d = smax(d, -o, 0.011)
        # brow: a heavy fold of skin over each eye, low at the nose, high outside
        brow = tube(ax, y, z, [(0.016, 0.296, 0.113), (0.066, 0.313, 0.142), (0.132, 0.299, 0.170), (0.198, 0.236, 0.168), (0.236, 0.140, 0.112)],
                    [0.024, 0.0265, 0.0275, 0.0230, 0.008])
        d = smin(d, brow, 0.036)
        # a soft bag under the eye
        bag = tube(ax, y, z, [(0.058, 0.285, -0.055), (0.115, 0.285, -0.084), (0.182, 0.250, -0.078), (0.232, 0.180, -0.035)], [0.006, 0.010, 0.010, 0.005])
        d = smin(d, bag, 0.022)
        d = smax(d, -(rb - SOCKET_R), 0.004)
        # mouth: a pouting upper lip that droops at the corners, over a smaller lower lip
        d = smin(d, tube(ax, y, z, [(0, 0.309, -0.094), (0.030, 0.307, -0.094), (0.064, 0.288, -0.111), (0.094, 0.248, -0.142)], [0.0230, 0.0235, 0.0190, 0.008]), 0.034)
        d = smin(d, tube(ax, y, z, [(0, 0.294, -0.140), (0.032, 0.287, -0.141), (0.062, 0.262, -0.151)], [0.0185, 0.0175, 0.008]), 0.030)
        slit = tube(ax, y, z, [(0, 0.330, -0.1200), (0.034, 0.322, -0.1205), (0.070, 0.290, -0.136), (0.100, 0.244, -0.160)], [0.0050, 0.0050, 0.0045, 0.002])
        d = smax(d, -slit, 0.010)
    f = fin_fields(x, y, z)
    d = smin(d, f["dorsal"], 0.030)
    tail = smin(f["tail_up"], f["tail_lo"], 0.016)
    d = smin(d, tail, 0.030)
    d = smin(d, f["pec"], 0.022)
    return d


BOUNDS = (np.array([-0.40, -0.75, -0.36]), np.array([0.40, 0.40, 0.56]))


def field_grid(vox):
    """The clay sampled on a grid: a coarse pass everywhere, then an exact pass only near the surface."""
    from concurrent.futures import ThreadPoolExecutor
    lo, hi = BOUNDS

    def full(v, n):
        axs = [lo[i] + np.arange(n[i]) * v for i in range(3)]
        out = np.empty(tuple(n), F)

        def slab(j):
            X, Y, Z = np.meshgrid(axs[0], axs[1][j:j + 6], axs[2], indexing="ij")
            out[:, j:j + 6] = clay(np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)).reshape(X.shape)
        with ThreadPoolExecutor(6) as ex:
            list(ex.map(slab, range(0, n[1], 6)))
        return out
    k = 4
    nc = np.ceil((hi - lo) / (vox * k)).astype(int) + 1
    coarse = Field(full(vox * k, nc), vox * k)
    n = (nc - 1) * k + 1
    axs = [lo[i] + np.arange(n[i]) * vox for i in range(3)]
    G = np.empty(tuple(n), F)

    def slab(j):
        X, Y, Z = np.meshgrid(axs[0], axs[1][j:j + 6], axs[2], indexing="ij")
        P = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)
        d = coarse(P)
        near = np.abs(d) < 7 * vox
        if near.any():
            d[near] = clay(P[near])
        G[:, j:j + 6] = d.reshape(X.shape)
    with ThreadPoolExecutor(6) as ex:
        list(ex.map(slab, range(0, n[1], 6)))
    return G


def clay_mesh(vox=0.003):
    """The clay as (points, quads, field grid)."""
    import openvdb
    G = field_grid(vox)
    g = openvdb.FloatGrid(background=1.0)
    g.copyFromArray(np.clip(G, -4 * vox, 4 * vox))
    pts, quads = g.convertToQuads(isovalue=0.0)
    return pts.astype(np.float64) * vox + BOUNDS[0], quads, G


class Field:
    """Looks up the clay's distance field anywhere (for normals, soft shadows in the folds, high points)."""

    def __init__(self, G, vox):
        self.G, self.vox = G, vox

    def __call__(self, P):
        q = (P - BOUNDS[0]) / self.vox
        n = np.array(self.G.shape)
        q = np.clip(q, 0, n - 1.001)
        i = q.astype(np.int64)
        f = (q - i).astype(F)
        G = self.G
        out = 0
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    w = (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if c else 1 - f[:, 2])
                    out = out + w * G[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c]
        return out

    def normal(self, P, h=0.006):
        n = np.stack([self(P + h * e) - self(P - h * e) for e in np.eye(3)], 1)
        return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)

    def hollow(self, P, N, dist):
        """0 on open skin, up to 1 deep in a fold (how much clay stands within `dist` of the surface)."""
        o = 0
        for k, w in ((0.35, 0.4), (0.7, 0.35), (1.0, 0.25)):
            o = o + w * np.clip(1 - self(P + N * dist * k) / (dist * k), 0, 1)
        return o

    def bulge(self, P, h):
        """Positive on ridges and high points, negative in creases (the field's curvature at size h)."""
        c = self(P)
        s = 0
        for e in np.eye(3):
            s = s + self(P + h * e) + self(P - h * e)
        return np.clip((s - 6 * c) / h, -1, 1)


# ------------------------------------------------------------------------------------------------ scales
N_AROUND = 40          # scales around the body


def _scale_map():
    """Unrolls the body so the scales keep their shape: they get smaller toward the tail, like on a real fish."""
    ys = np.linspace(0.34, -0.42, 400)
    t = np.linspace(0.004, 0.36, 180)
    rad = np.zeros(len(ys))
    for k, (dx, dz) in enumerate(((1, 0), (0, 1), (0, -1), (0.7071, 0.7071), (0.7071, -0.7071))):
        Y, T = np.meshgrid(ys, t, indexing="ij")
        f = body_field((T * dx).ravel(), Y.ravel(), (T * dz).ravel()).reshape(Y.shape)
        rad += np.array([np.interp(0, f[i], t) if f[i, 0] < 0 else 0.004 for i in range(len(ys))])
    rad = np.maximum(rad / 5, 0.012)
    ds = np.hypot(np.gradient(ys), np.gradient(rad))
    v = np.cumsum(ds / rad) * N_AROUND / (2 * math.pi)
    return ys[::-1], v[::-1]


_YS, _VS = _scale_map()


def scales(x, y, z):
    """(height 0..1, crease 0..1 in the shadow under a scale's free edge, one random number per scale)."""
    u = np.arctan2(z, x) / (2 * math.pi) * N_AROUND
    v = np.interp(y, _YS, _VS)
    R, dv = 0.60, 0.46
    j0 = np.ceil((v - R) / dv)
    h = np.zeros(len(x)); got = np.zeros(len(x), bool); gap = np.full(len(x), 9.0); rnd = np.zeros(len(x))
    for k in range(4):
        j = j0 + k - 1
        off = 0.5 * (np.mod(j, 2))
        i = np.round(u - off)
        du, d = u - off - i, v - j * dv
        # a rounded shield: a circle, slightly pointed at the free edge
        dist = np.sqrt(du * du * (1.0 + 0.25 * np.clip(d, 0, 1)) + d * d)
        cov = (dist < R) & ~got
        e = np.clip((R - dist) / R, 0, 1)
        hh = (0.40 + 0.60 * np.clip(d / R * 0.5 + 0.5, 0, 1)) * (1 - 0.55 * np.exp(-e / 0.07)) + 0.03 * np.cos(du * 38) * np.clip(d + 0.2, 0, 1)
        h = np.where(cov, hh, h)
        rnd = np.where(cov, np.mod(np.sin(np.mod(i, N_AROUND) * 12.9898 + j * 78.233) * 43758.5453, 1.0), rnd)
        gap = np.where(~got & ~cov & (dist >= R), np.minimum(gap, dist - R), gap)
        got |= cov
    return h, np.exp(-gap / 0.075), rnd


# ------------------------------------------------------------------------------------------------ paint
def hx(c):
    return np.array([int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def lay(col, c, m):
    """Paint color c over col where m is 1."""
    c = hx(c) if isinstance(c, str) else c
    return col + (c - col) * np.clip(m, 0, 1)[:, None]


def wob(x, y, z, f, s=0.0):
    """Soft brushy unevenness, about -1..1."""
    return (np.sin(f * (x + 0.6 * y) + s) * np.sin(f * 1.3 * (y - 0.4 * z) + 2.1 * s + 1) + np.sin(f * 0.8 * (z + 0.5 * x) + 3.3 * s + 2) * np.sin(f * 1.7 * (x - z) + s)) * 0.5


def _finish(P, field):
    """Carves the scales and paints the skin. Returns (new points, colors sRGB, roughness)."""
    N = field.normal(P)
    x, y, z = P.T
    ax = np.abs(x)
    fins = fin_fields(x, y, z, extra=True)
    fd = {k: v[0] for k, v in fins.items()}
    dfin = np.minimum.reduce(list(fd.values()))
    dbody = body_field(x, y, z)
    qr, qf, qu = eye_space(ax, y, z)
    rb = np.sqrt(qr * qr + qf * qf + qu * qu)

    # ---- scales: behind the face, not on the fins, softer under the belly
    face_line = 0.105 - 0.10 * sstep(0.05, 0.26, z) - 0.05 * sstep(-0.05, -0.25, z) + 0.012 * wob(x, y, z, 30)
    m = sstep(face_line + 0.035, face_line - 0.055, y) * sstep(0.150, 0.185, rb)
    m = m * sstep(0.004, 0.030, dfin) * sstep(-0.385, -0.33, y) * (1 - 0.75 * sstep(0.35, 0.95, -N[:, 2]) * sstep(-0.12, 0.05, y))
    h, crease, rnd = scales(x, y, z)
    size = np.clip(np.hypot(x, z) / 0.22, 0.25, 1.1)
    P2 = P + N * ((h - 0.55) * 0.0062 * m * size)[:, None]
    # fine rays carved into the fins
    fin_m = {k: sstep(0.012, -0.002, fd[k]) * sstep(-0.004, 0.012, dbody) for k in fd}
    for k, n in (("dorsal", 19), ("tail_up", 15), ("tail_lo", 12), ("pec", 9)):
        _, beta, along, inn, fold = fins[k]
        P2 = P2 + N * (0.0007 * np.cos(2 * math.pi * n * beta) * fin_m[k] * sstep(0.0, 0.02, inn) * sstep(0.1, 0.4, along))[:, None]

    # ---- the forms: folds go dark and red, high points go golden
    deep = field.hollow(P, N, 0.085)
    fold_ = field.hollow(P, N, 0.022)
    high = np.clip(field.bulge(P, 0.012) * 1.6, 0, 1)
    face = sstep(face_line - 0.05, face_line + 0.075, y)

    col = np.tile(hx("#fb741f"), (len(P), 1))
    col = lay(col, "#f65a18", sstep(0.05, 0.27, z) * 0.75)                                 # back
    col = lay(col, "#fc4a14", sstep(-0.02, -0.33, y) * 0.80)                                # redder toward the tail
    col = lay(col, "#ff9a36", sstep(-0.02, -0.24, z) * sstep(-0.22, 0.02, y) * 0.55)         # belly
    col = lay(col, "#ffa02c", face * 0.95)                                                  # face: golden orange
    col = lay(col, "#ffb430", face * sstep(0.05, 0.19, z) * 0.75)                           # forehead and brows
    col = lay(col, "#f07a20", face * sstep(-0.03, -0.17, z) * 0.75)                         # jaw
    lip = np.minimum(np.hypot((ax) * 0.62, (z + 0.118) * 1.25) / 0.058, 9) * 1.0
    col = lay(col, "#dd6420", face * sstep(1.5, 0.7, lip) * sstep(0.19, 0.26, y) * 0.75)   # mouth
    col = lay(col, "#ff8f6a", face * np.exp(-(((ax - 0.165) / 0.045) ** 2 + ((z + 0.115) / 0.032) ** 2)) * 0.45)   # a little blush
    # scales: each one a touch different, dark in the crease, lit along the free edge
    col = lay(col, col * np.array([1.0, 0.90, 0.80]), m * (rnd > 0.6) * (rnd - 0.6) * 1.6)
    col = lay(col, np.minimum(col * np.array([1.06, 1.18, 1.35]), 1), m * sstep(0.66, 0.98, h) * 0.55)
    col = lay(col, "#c02c0c", m * crease * 0.62)
    # fins: dusky red at the root and down the middle, glowing yellow toward the rim, streaked along the rays
    for k, root_c, mid_c, tip_c, reach in (("dorsal", "#e0451c", "#f0692a", "#ffa534", 0.62), ("tail_up", "#d8421f", "#f27a2a", "#ffb42a", 1.0),
                                           ("tail_lo", "#d8421f", "#f27a2a", "#ffb42a", 1.0), ("pec", "#ee6d24", "#fb9430", "#ffb22c", 1.0)):
        _, beta, along, inn, fold = fins[k]
        edge = 1 - np.clip(inn / 0.062, 0, 1)
        streak = 0.5 + 0.20 * np.sin(beta * 41 + 2 * np.sin(beta * 17)) + 0.12 * np.sin(beta * 97 + 1.3)
        g = sstep(0.12, 0.95, along * 0.86 + edge * 0.40 + (streak - 0.5) * 0.34)
        c = lay(np.tile(hx(root_c), (len(P), 1)), mid_c, sstep(0.0, 0.5, g))
        c = lay(c, tip_c, sstep(0.38, 1.0, g) * reach)
        c = lay(c, c * np.array([0.86, 0.66, 0.60]), sstep(0.2, -0.9, fold) * sstep(0.004, 0.03, inn) * 0.62)
        c = lay(c, np.minimum(c * np.array([1.04, 1.14, 1.25]), 1), sstep(0.45, 1.0, fold) * 0.45)
        w = sstep(0.026, -0.004, fd[k]) * sstep(-0.012, 0.022, dbody)
        col = col + (c - col) * w[:, None]
    skin = 1 - np.clip(sum(fin_m.values()), 0, 1)
    mouth = sstep(1.7, 0.9, lip) * sstep(0.18, 0.25, y)
    col = lay(col, "#ffcd56", high * skin * (0.22 + 0.42 * face) * (1 - 0.8 * mouth))
    # the wet inner edge of the eyelids
    rim = sstep(0.1365, 0.1285, rb) * sstep(-0.05, 0.0, qf)
    col = lay(col, "#9c3420", rim * 0.92)
    # shadow color settles in the folds
    dark = np.clip(0.75 * sstep(0.12, 0.75, deep) + 0.65 * sstep(0.10, 0.7, fold_), 0, 1)
    col = lay(col, col * np.array([0.72, 0.42, 0.34]), dark * (1 - rim * 0.6))
    col = col * (1 + 0.035 * wob(x, y, z, 26, 0.7) + 0.02 * wob(x, y, z, 70, 2.0))[:, None]
    rough = 0.44 + 0.04 * m + 0.02 * face + 0.05 * crease * m - 0.08 * mouth
    return P2, np.clip(col, 0, 1), np.clip(rough, 0.1, 0.9)


def _chunks(fn, P, size=60000):
    """Runs fn over the points in pieces on several threads."""
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(6) as ex:
        return list(ex.map(fn, [P[i:i + size] for i in range(0, len(P), size)]))


def finish(P, field):
    parts = _chunks(lambda q: _finish(q, field), P)
    return tuple(np.concatenate([p[k] for p in parts]) for k in range(3))


def settle(P, field, times=2):
    """Moves mesh points onto the exact surface (the mesher leaves faint terraces, which show up in highlights)."""
    def one(q):
        for _ in range(times):
            q = q - field.normal(q) * np.clip(clay(q), -0.003, 0.003)[:, None]
        return q
    order = np.argsort(P[:, 1], kind="stable")          # front-to-back pieces, so far parts are skipped
    out = np.empty_like(P)
    out[order] = np.concatenate(_chunks(one, P[order]))
    return out
