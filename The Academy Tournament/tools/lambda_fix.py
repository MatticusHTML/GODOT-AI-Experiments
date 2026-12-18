"""Colour correction, hit anchors and FX centres for Lambda frames (all free, offline)."""
import numpy as np
from PIL import Image
from scipy import ndimage

from lambda_color import lab_to_rgb, masks, rgb_to_lab

# Reference skin chroma, taken from the character card (face) and the approved idle sheet.
REF_SKIN_AB = np.array([4.2, 4.6], dtype=np.float32)
FIX_MAX_DE = 10.0      # chroma drift up to this is corrected automatically
FLAG_DE = 6.0          # above this a frame is flagged in the checks
PINK_KEEP = 0.15       # pink tint is reduced to this fraction of its chroma


def skin_stats(arr):
    rgb, al = arr[..., :3], arr[..., 3]
    m = masks(rgb, al)["skin"]
    if m.sum() < 30:
        return None, m
    lab = rgb_to_lab(rgb)
    return lab[m].mean(0), m


def correct_colors(img: Image.Image):
    """Pulls skin chroma back to the reference and removes pink tints. Returns (image, info)."""
    arr = np.array(img.convert("RGBA"))
    rgb, al = arr[..., :3], arr[..., 3]
    info = {"skin_before": None, "skin_after": None, "skin_de_before": None, "skin_fixed": False, "pink_px": 0}
    mean, m = skin_stats(arr)
    lab = rgb_to_lab(rgb)
    changed = False
    if mean is not None:
        de = float(np.linalg.norm(mean[1:] - REF_SKIN_AB))
        info["skin_before"] = [round(float(x), 1) for x in mean]
        info["skin_de_before"] = round(de, 1)
        if FLAG_DE * 0.5 < de <= FIX_MAX_DE:
            soft = ndimage.gaussian_filter(ndimage.binary_dilation(m, iterations=1).astype(np.float32), 0.8)
            soft = np.clip(soft, 0, 1)[..., None]
            shift = (REF_SKIN_AB - mean[1:]).astype(np.float32)
            lab2 = lab.copy()
            lab2[..., 1:] = lab[..., 1:] + shift * soft
            lab = lab2
            changed = True
            info["skin_fixed"] = True
    pink = masks(rgb, al)["pink"]
    if pink.sum():
        soft = np.clip(ndimage.gaussian_filter(ndimage.binary_dilation(pink, iterations=2).astype(np.float32), 1.0), 0, 1)[..., None]
        lab[..., 1:] = lab[..., 1:] * (1 - soft * (1 - PINK_KEEP))
        info["pink_px"] = int(pink.sum())
        changed = True
    if changed:
        out_rgb = lab_to_rgb(lab)
        arr[..., :3] = np.where(al[..., None] > 0, out_rgb, rgb)
        mean2, _ = skin_stats(arr)
        if mean2 is not None:
            info["skin_after"] = [round(float(x), 1) for x in mean2]
    else:
        info["skin_after"] = info["skin_before"]
    return Image.fromarray(arr, "RGBA"), info


def _components(mask, min_area):
    lab, n = ndimage.label(mask, structure=np.ones((3, 3)))
    out = []
    for i in range(1, n + 1):
        ys, xs = np.where(lab == i)
        if len(xs) >= min_area:
            out.append((len(xs), xs.mean(), ys.mean(), xs, ys))
    return out


def find_anchor(img: Image.Image, mode: str):
    """Impact anchor in canvas pixels (x, y), or None when the mode finds nothing."""
    arr = np.array(img.convert("RGBA"))
    rgb, al = arr[..., :3], arr[..., 3]
    if mode == "top":               # raised fist at the top of the frame (uppercut peak)
        solid = al > 160
        ys, xs = np.where(solid)
        if len(xs) == 0:
            return None
        y0 = ys.min()
        x0 = xs[ys == y0].mean()
        sel = (ys <= y0 + 26) & (np.abs(xs - x0) <= 34)
        return float(xs[sel].mean()), float(ys[sel].mean())
    if mode == "cyan_top":          # leading glowing fist held high (uppercut)
        m = masks(rgb, np.where(al > 120, 255, 0))["cyan"]
        comps = _components(m, 35)
        if not comps:
            return None

        def fill(k):                          # blobby fists fill their bounding box, neck veins do not
            w = k[3].max() - k[3].min() + 1
            h = k[4].max() - k[4].min() + 1
            return k[0] / float(w * h)
        hands = [k for k in comps if fill(k) >= 0.40 and k[0] >= 50]
        if hands:
            comps = hands
        c = min(comps, key=lambda k: k[2])      # smallest centroid y = highest hand
        return float(c[1]), float(c[2])
    if mode in ("fist_right", "foot_right"):
        solid = al > 160
        if mode == "fist_right":
            solid = solid.copy()
            solid[262:, :] = False     # ignore knees and boots: guard fists are above canvas y 262
        ys, xs = np.where(solid)
        if len(xs) == 0:
            return None
        strip = 16 if mode == "fist_right" else 26
        sel = xs >= xs.max() - strip
        return float(xs[sel].mean()), float(ys[sel].mean())
    if mode == "glow":              # brightest cyan-white blob (psi energy)
        lum = rgb.astype(np.float32).min(-1)
        m = (lum > 205) & (rgb[..., 2] > 235) & (al > 200)
        comps = _components(m, 25)
        if not comps:
            return None
        c = max(comps, key=lambda k: k[0])
        return float(c[1]), float(c[2])
    if mode == "cyan_right":        # right-most cyan thing (drone streak / orb)
        m = masks(rgb, np.where(al > 120, 255, 0))["cyan"] | ((rgb[..., 2] > 225) & (rgb[..., 1] > 200) & (al > 150))
        comps = _components(m, 12)
        if not comps:
            return None
        c = max(comps, key=lambda k: k[1])
        return float(c[1]), float(c[2])
    return None


def fx_center(img: Image.Image):
    """Luminance-weighted centre of an effect frame plus whether bright light touches the border."""
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    lum = a.max(-1)
    w = (lum / 255.0) ** 2
    ys, xs = np.mgrid[0:lum.shape[0], 0:lum.shape[1]]
    cx, cy = float((w * xs).sum() / w.sum()), float((w * ys).sum() / w.sum())
    edge = np.zeros_like(lum, bool)
    edge[:3, :] = edge[-3:, :] = edge[:, :3] = edge[:, -3:] = True
    touches = bool(((lum > 70) & edge).sum() > 12)
    ys2, xs2 = np.where(lum > 120)
    head = float(xs2.max()) if len(xs2) else cx
    return (cx, cy), touches, head
