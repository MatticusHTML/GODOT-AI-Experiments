"""Shared helpers for building the baked landscapes of Mission 1 (Earth) and Mission 2 (the Moon).

A landscape is a long strip in "path space": u = side offset from the flight path, d = distance flown (d = -z).
Everything is baked once with numpy + numba and streamed by scripts/land.gd:
  <name>_height.exr   half-float height in meters above the valley floor
  <name>_aux.png      R,G = surface normal (x, z), B = how much sun reaches the spot, A = shade/brightness variation
"""
import subprocess, os, tempfile
import numpy as np
from numba import njit, prange
from scipy import ndimage as ndi
from PIL import Image

BPY = r"C:\Program Files\Blender Foundation\Blender 5.3\5.3\python\bin\python.exe"


@njit(cache=True)
def _hash(ix, iy, seed):
    h = (ix * 374761393 + iy * 668265263 + seed * 974634777) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFFFFFFFF


@njit(cache=True)
def _grad(ix, iy, fx, fy, seed):
    a = _hash(ix, iy, seed) / 4294967296.0 * 6.283185307
    return np.cos(a) * fx + np.sin(a) * fy


@njit(cache=True)
def pnoise(x, y, seed):
    ix, iy = int(np.floor(x)), int(np.floor(y))
    fx, fy = x - ix, y - iy
    sx = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
    sy = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a = _grad(ix, iy, fx, fy, seed) * (1 - sx) + _grad(ix + 1, iy, fx - 1, fy, seed) * sx
    b = _grad(ix, iy + 1, fx, fy - 1, seed) * (1 - sx) + _grad(ix + 1, iy + 1, fx - 1, fy - 1, seed) * sx
    return (a * (1 - sy) + b * sy) * 1.5


@njit(parallel=True, cache=True)
def fbm(h, w, m, u0, d0, freq, octaves, seed, gain=0.5, ridged=False):
    out = np.zeros((h, w), np.float32)
    for j in prange(h):
        for i in range(w):
            x, y = (u0 + i * m) * freq, (d0 + j * m) * freq
            amp, s, tot = 1.0, 0.0, 0.0
            for o in range(octaves):
                n = pnoise(x, y, seed + o * 17)
                if ridged:
                    n = 1.0 - 2.0 * abs(n)
                s += n * amp
                tot += amp
                amp *= gain
                x, y = x * 1.98 + 13.7, y * 2.03 - 7.1
            out[j, i] = s / tot
    return out


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normals(h, m):
    dy, dx = np.gradient(h, m)
    n = np.sqrt(dx * dx + dy * dy + 1)
    return -dx / n, dy / n          # world z = -d, so the z slope flips


@njit(parallel=True, cache=True)
def sun_visibility(h, m, su, sd, tan_el, soft, reach):
    """March from every spot toward the sun. su, sd: unit direction to the sun on the map (u, d). Soft edges widen with distance."""
    H, W = h.shape
    out = np.ones((H, W), np.float32)
    n = int(reach / m)
    for j in prange(H):
        for i in range(W):
            h0 = h[j, i] + 0.05
            vis = 1.0
            k = 1.5
            while k < n:
                x, y = i + su * k, j + sd * k
                if x < 0 or y < 0 or x >= W - 1 or y >= H - 1:
                    break
                ix, iy = int(x), int(y)
                fx, fy = x - ix, y - iy
                hh = (h[iy, ix] * (1 - fx) + h[iy, ix + 1] * fx) * (1 - fy) + (h[iy + 1, ix] * (1 - fx) + h[iy + 1, ix + 1] * fx) * fy
                dist = k * m
                gap = (h0 + dist * tan_el - hh) / (dist * soft + 0.25)
                v = 0.5 + gap * 0.5
                if v < vis:
                    vis = v
                    if vis <= 0:
                        vis = 0.0
                        break
                k += 1.0 + k * 0.012
            out[j, i] = vis
    return out


def cavity(h, m, radius):
    """Bright on crests, dark in hollows (a cheap ambient occlusion)."""
    return h - ndi.gaussian_filter(h, radius / m, mode="nearest")


def save(folder, name, h, nx, nz, sun, shade):
    os.makedirs(folder, exist_ok=True)
    f = os.path.join(tempfile.gettempdir(), name + "_h.npy")
    np.save(f, h.astype(np.float16))
    out = os.path.join(folder, name + "_height.exr")
    code = ("import sys,numpy as np,OpenImageIO as o\n"
            "a=np.load(sys.argv[1]);s=o.ImageSpec(a.shape[1],a.shape[0],1,'half');s.attribute('compression','zip');s.channelnames=('R',)\n"
            "f=o.ImageOutput.create(sys.argv[2]);assert f.open(sys.argv[2],s),o.geterror();f.write_image(a.reshape(a.shape[0],a.shape[1],1));f.close()\n")
    subprocess.run([BPY, "-c", code, f, out], check=True)
    os.remove(f)
    b = lambda a: np.clip(np.rint(a * 255), 0, 255).astype(np.uint8)
    Image.fromarray(np.dstack([b(nx * 0.5 + 0.5), b(nz * 0.5 + 0.5), b(sun), b(shade)]), "RGBA").save(
        os.path.join(folder, name + "_aux.png"), compress_level=6)
    print(name, h.shape, "height %.1f..%.1f" % (h.min(), h.max()), "exr %.1f MB" % (os.path.getsize(out) / 1e6),
          "aux %.1f MB" % (os.path.getsize(os.path.join(folder, name + "_aux.png")) / 1e6))


def preview(path, h, m, sun, albedo=None, shrink=4):
    nx, nz = normals(h, m)
    ny = np.sqrt(np.clip(1 - nx * nx - nz * nz, 0, 1))
    s = np.array([0.72, 0.42, 0.35])
    l = np.clip(nx * s[0] + ny * s[1] - nz * s[2], 0, 1) * sun
    a = (l * 1.5 if albedo is None else l * 1.5 * albedo) + 0.03
    im = Image.fromarray((np.clip(a, 0, 1) ** 0.6 * 255).astype(np.uint8))
    im.resize((im.width // shrink, im.height // shrink), Image.LANCZOS).save(path)
