"""Shared colour helpers for the Lambda checks (Lab maths, skin / silver / cyan / pink masks)."""
import numpy as np
from PIL import Image


def rgb_to_hsv(arr):
    a = arr.astype(np.float32) / 255.0
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx, mn = a.max(-1), a.min(-1)
    d = mx - mn + 1e-6
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60.0
    s = np.where(mx > 0, (mx - mn) / (mx + 1e-6), 0)
    return h, s, mx


def rgb_to_lab(arr):
    a = arr.astype(np.float32) / 255.0
    lin = np.where(a > 0.04045, ((a + 0.055) / 1.055) ** 2.4, a / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]], dtype=np.float32)
    xyz = lin @ m.T / np.array([0.95047, 1.0, 1.08883], dtype=np.float32)
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    L = 116 * f[..., 1] - 16
    return np.stack([L, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def lab_to_rgb(lab):
    L, a, b = lab[..., 0], lab[..., 1], lab[..., 2]
    fy = (L + 16) / 116
    fx, fz = fy + a / 500, fy - b / 200
    def inv(t): return np.where(t ** 3 > 0.008856, t ** 3, (t - 16 / 116) / 7.787)
    xyz = np.stack([inv(fx) * 0.95047, inv(fy), inv(fz) * 1.08883], -1)
    m = np.array([[3.2406, -1.5372, -0.4986], [-0.9689, 1.8758, 0.0415], [0.0557, -0.2040, 1.0570]], dtype=np.float32)
    lin = np.clip(xyz @ m.T, 0, 1)
    out = np.where(lin > 0.0031308, 1.055 * lin ** (1 / 2.4) - 0.055, 12.92 * lin)
    return (np.clip(out, 0, 1) * 255).astype(np.uint8)


def masks(rgb, alpha=None):
    """Boolean masks on an RGB array: skin, silver (suit+hair), cyan glow, pink tint."""
    h, s, v = rgb_to_hsv(rgb)
    solid = np.ones(h.shape, bool) if alpha is None else alpha > 200
    skin = solid & (h >= 8) & (h <= 40) & (s >= 0.10) & (s <= 0.60) & (v >= 0.40)
    cyan = solid & (h >= 165) & (h <= 200) & (s >= 0.35) & (v >= 0.55)
    pink = solid & (h >= 285) & (h <= 345) & (s >= 0.08) & (v >= 0.45)
    silver = solid & (s <= 0.12) & (v >= 0.35) & ~cyan
    return dict(skin=skin, cyan=cyan, pink=pink, silver=silver)
