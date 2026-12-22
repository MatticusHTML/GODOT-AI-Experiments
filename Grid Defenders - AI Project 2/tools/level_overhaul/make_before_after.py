"""Cuts the two recordings of a level (tests/overhaul_tour.gd on the old and the new game) into one before-and-after video.
Run: py make_before_after.py <film folder> <mission 1|2> <out folder>
Makes "... (1080p).mp4" and a smaller "... (phone).mp4" under 20 MB."""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
FILM, M, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
FONT = "C\\:/Windows/Fonts/segoeuib.ttf"
TMP = os.path.join(FILM, "tmp" + M)
os.makedirs(TMP, exist_ok=True)
FPS = 60.0
# shot, caption, seconds of before, seconds of after, (start offset before, start offset after)
S = {"1": [("takeoff", "Takeoff", 6.0, 12.6, 1.5, 0.2), ("avenue", "Down the avenue", 3.5, 6.6, 1, 0.2), ("city_high", "Over the city", 3.5, 5.8, 1, 0.1),
           ("city_low", "Street level", 3.5, 5.8, 1, 0.1), ("shoot_buildings", "Shooting the buildings", 3.5, 7.8, 1, 0.1), ("battle", "The fight in the city", 3.5, 7.8, 1, 0.1),
           ("homes", "Houses", 3.5, 5.8, 1, 0.1), ("homes_high", "Houses from above", 3.0, 5.8, 1, 0.1), ("country", "Countryside", 3.0, 5.8, 1, 0.1),
           ("last_city", "The last city", 3.5, 7.8, 1, 0.1)],
     "2": [("takeoff", "Takeoff", 6.0, 10.8, 1.5, 0.2), ("plains", "The plains", 3.5, 6.6, 1, 0.2), ("moon_high", "From above", 3.5, 6.3, 1, 0.1),
           ("moon_low", "Low over the ground", 3.5, 6.3, 1, 0.1), ("base", "The science bases", 3.5, 6.8, 1, 0.1), ("shoot_base", "Shooting the bases", 3.5, 6.8, 1, 0.1),
           ("battle", "The fight", 3.5, 8.8, 1, 0.1), ("big_crater", "The giant crater", 3.5, 7.8, 1, 0.1)]}[M]
NAME = {"1": "Mission 1 Earth", "2": "Mission 2 Moon"}[M]
seg = {w: json.load(open(os.path.join(FILM, f"{w}_m{M}.json"))) for w in ("before", "work")}


def esc(t):
    return t.replace("'", "\u2019").replace(":", "\\:").replace(",", "\\,")


def run(a):
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y"] + a, check=True)


ENC = ["-r", "60", "-c:v", "libx264", "-preset", "fast", "-crf", "15", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2"]


def card(name, title, sub, secs):
    p = os.path.join(TMP, name + ".mp4")
    run(["-f", "lavfi", "-i", f"color=c=0x05070f:s=1920x1080:r=60:d={secs}", "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo", "-t", str(secs), "-vf",
         f"drawtext=fontfile='{FONT}':text='{esc(title)}':fontcolor=white:fontsize=84:x=(w-tw)/2:y=h/2-110,"
         f"drawtext=fontfile='{FONT}':text='{esc(sub)}':fontcolor=0xb8c6ff:fontsize=42:x=(w-tw)/2:y=h/2+20"] + ENC + [p])
    return p


def clip(which, shot, caption, secs, off):
    s = seg[which]
    i = [x["name"] for x in s].index(shot)
    a = s[i]["frame"] / FPS + off
    secs = min(secs, s[i + 1]["frame"] / FPS - a - 0.05)
    new = which == "work"
    p = os.path.join(TMP, f"{which}_{shot}.mp4")
    vf = (f"drawbox=x=0:y=0:w=iw:h=76:color=black@0.55:t=fill,"
          f"drawtext=fontfile='{FONT}':text='{'AFTER' if new else 'BEFORE'}':fontcolor={'0x7dffb0' if new else '0xffb37d'}:fontsize=48:x=48:y=12,"
          f"drawtext=fontfile='{FONT}':text='{esc(caption)}':fontcolor=white:fontsize=34:x=w-tw-48:y=20")
    run(["-ss", f"{a:.3f}", "-t", f"{secs:.3f}", "-i", os.path.join(FILM, f"{which}_m{M}.avi"), "-vf", vf,
         "-af", f"afade=t=in:d=0.06,afade=t=out:st={secs - 0.1:.2f}:d=0.1"] + ENC + [p])
    return p


jobs = [("card", "intro", f"GRID DEFENDERS: {NAME.upper()}", "before and after", 2.0)]
for n, c, b, a, ob, oa in S:
    jobs += [("clip", "before", n, c, b, ob), ("clip", "work", n, c, a, oa)]
with ThreadPoolExecutor(4) as ex:
    parts = list(ex.map(lambda j: card(*j[1:]) if j[0] == "card" else clip(*j[1:]), jobs))
lst = os.path.join(TMP, "list.txt")
open(lst, "w").write("".join(f"file '{p.replace(os.sep, '/')}'\n" for p in parts))
joined = os.path.join(TMP, "joined.mp4")
run(["-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", joined])
dur = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", joined]))
big = os.path.join(OUT, f"Grid Defenders - {NAME}, before and after (1080p).mp4")
small = os.path.join(OUT, f"Grid Defenders - {NAME}, before and after (phone).mp4")


def make_big():
    run(["-i", joined, "-af", "loudnorm=I=-16:TP=-1.5", "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-maxrate", "22M", "-bufsize", "44M", "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart", big])


def make_small():
    rate = int(18.3 * 8 * 1000 * 1000 / dur - 80000)
    log = os.path.join(TMP, "pass")
    v = ["-i", joined, "-vf", "fps=30,scale=1280:720:flags=lanczos", "-c:v", "libx264", "-preset", "slow", "-b:v", str(rate), "-passlogfile", log]
    run(v + ["-pass", "1", "-an", "-f", "null", "NUL"])
    run(v + ["-pass", "2", "-af", "loudnorm=I=-16:TP=-1.5", "-c:a", "aac", "-b:a", "80k", "-ar", "48000", "-movflags", "+faststart", small])


with ThreadPoolExecutor(2) as ex:
    list(ex.map(lambda f: f(), (make_big, make_small)))
for p in (big, small):
    print("%6.1f MB  %5.1f s  %s" % (os.path.getsize(p) / 1e6, dur, p))
