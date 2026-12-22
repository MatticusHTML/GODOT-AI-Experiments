"""Plays matches without a visible window, records their sound and says how loud every moment is.   py tools/measure_match.py <godot.exe>"""
import os, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); T = os.environ.get("FILM_DIR", tempfile.gettempdir()); G = sys.argv[1]
def run(c):
    name, start, scream, seed, mp = c; f = os.path.abspath(os.path.join(T, "loud_%s.avi" % name))
    e = dict(os.environ, LOUD_START=str(start), LOUD_SCREAM=str(scream), LOUD_SEED=str(seed), LOUD_MAP=mp)
    log = subprocess.run([G, "--path", R, "--rendering-driver", "vulkan", "--fixed-fps", "15", "--write-movie", f, "-s", "tests/loud.gd"], env=e, capture_output=True, text=True, timeout=400).stdout
    x = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", f, "-vn", "-af", "ebur128=framelog=info:peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    m = [(float(a), float(b)) for a, b in re.findall(r"t:\s*([\d.]+)\s.*? M:\s*(-?[\d.]+)", x)]
    pk = lambda a, b: max([v for t, v in m if a <= t < b] or [-99]); import statistics as s
    med = lambda a, b: s.median([v for t, v in m if a <= t < b] or [-99])
    play = re.search(r"PLAYED (.*)", log)
    print(f"{name}: menu {med(3, 9.6):.1f} typical, {pk(1, 9.6):.1f} loudest | opening scream {pk(10, 13.5):.1f} | play {med(16, 60):.1f} typical, {pk(14.5, 60):.1f} loudest | peak {re.findall(r'Peak:\s+(-?[\d.]+)', x)[-1:]}")
    top = sorted(((v, t) for t, v in m if t > 14.5), reverse=True)[:3]; print("   loudest moments:", top, "\n  ", play.group(1)[:600] if play else log[-300:])
list(ThreadPoolExecutor(3).map(run, [("full", 0, 0, 1, "town"), ("half", 59, 1, 2, "town"), ("off", 119, 2, 3, "beta")]))
