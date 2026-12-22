"""Sets how Godot imports the pictures (mipmaps, compression). Run it after adding new pictures, then let Godot import again.
   py tools/import_settings.py"""
import glob, os, re
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def put(pattern, **kw):
    for f in glob.glob(os.path.join(R, "assets", pattern + ".import")):
        s = open(f, encoding="utf8").read(); o = s
        for k, v in dict(detect_3d__compress_to=0, **kw).items(): s = re.sub(r"(?m)^%s=.*$" % re.escape(k.replace("__", "/")), "%s=%s" % (k.replace("__", "/"), v), s)
        if s != o: open(f, "w", encoding="utf8", newline="\n").write(s); print("set", os.path.relpath(f, R))
G = dict(compress__mode=2, mipmaps__generate="true")
for f in ("webp", "png"): put("town/tex/*." + f, **G)
put("town/tex/*_n.webp", **G, compress__normal_map=1)
put("town/tex/leaves.png", compress__mode=0, mipmaps__generate="true", mipmaps__preserve_alpha_test_coverage="true", mipmaps__alpha_test_threshold=0.42)
put("town/maps.png", compress__mode=0, mipmaps__generate="false")
put("babies/*.webp", **G); put("babies/*_normal.webp", **G, compress__normal_map=1)
put("marbles/*.webp", compress__mode=0, mipmaps__generate="true")
put("ui/*.webp", compress__mode=0, mipmaps__generate="true"); put("ui/puffs.png", compress__mode=0, mipmaps__generate="true")
