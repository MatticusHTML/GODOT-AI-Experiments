"""Measures how loud every sound really is (loudest 400 ms, LUFS) and writes assets/audio/levels.json, which sound.gd uses to
balance them.   py tools/measure_audio.py"""
import json, os, re, subprocess, glob
from concurrent.futures import ThreadPoolExecutor
D = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
def one(f):
    # padded with silence, because the meter needs 400 ms even for a very short sound
    e = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", f, "-af", "apad=pad_dur=0.6,ebur128=framelog=info:peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    m = [float(x) for x in re.findall(r" M:\s*(-?[\d.]+)", e)]; pk = re.findall(r"Peak:\s+(-?[\d.]+)", e)
    return os.path.basename(f)[:-4], round(max(m), 1), pk[-1] if pk else "?"
R = list(ThreadPoolExecutor(6).map(one, sorted(glob.glob(os.path.join(D, "*.mp3")) + glob.glob(os.path.join(D, "*.ogg")))))
json.dump({n: l for n, l, p in R}, open(os.path.join(D, "levels.json"), "w"), indent=0)
print("  ".join(f"{n} {l} ({p})" for n, l, p in R))
