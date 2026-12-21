"""Cuts the four Earth tour recordings (OLD, A, B, C) into one 1080p comparison video."""
import json, os, subprocess
HERE = os.path.dirname(os.path.abspath(__file__))
MOV = os.path.join(HERE, "movie")
OUT = os.path.join(HERE, "Grid Defenders - Mission 1 Earth, 3 Looks (1080p).mp4")
FONT = "C\\:/Windows/Fonts/segoeuib.ttf"
LOOKS = [("OLD", "NOW IN THE GAME"), ("A", "A:  BLENDER ONLY (MORE POLYGONS)"), ("B", "B:  BLENDER + OPENAI IMAGES"),
         ("C", "C:  STRATUM 512x  (PAT'S PACK)")]
SHOTS = [("takeoff", "Takeoff from the Grid base"), ("country_flight", "Countryside, chase camera"),
         ("country_high", "Countryside from above"), ("country_low", "Countryside, low pass"),
         ("town_flight", "Town, chase camera"), ("town_high", "Town from above"), ("town_low", "Town, low pass"),
         ("city_flight", "City, chase camera"), ("city_high", "City from above"), ("city_low", "City, low pass")]
FPS = 30.0
TMP = os.path.join(HERE, "tmp")
os.makedirs(TMP, exist_ok=True)
segs = {l: json.load(open(os.path.join(MOV, l + ".json"))) for l, _ in LOOKS}


def esc(t):
    return t.replace("'", "\u2019").replace(":", "\\:")


def run(args):
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y"] + args, check=True)


def card(name, title, sub, secs=3.0):
    p = os.path.join(TMP, name + ".mp4")
    run(["-f", "lavfi", "-i", f"color=c=0x05070f:s=1920x1080:r=30:d={secs}", "-f", "lavfi", "-i",
         f"anullsrc=r=48000:cl=stereo", "-t", str(secs), "-vf",
         f"drawtext=fontfile='{FONT}':text='{esc(title)}':fontcolor=white:fontsize=78:x=(w-tw)/2:y=h/2-110,"
         f"drawtext=fontfile='{FONT}':text='{esc(sub)}':fontcolor=0xb8c6ff:fontsize=38:x=(w-tw)/2:y=h/2+10",
         "-c:v", "libx264", "-crf", "18", "-pix_fmt", "yuv420p", "-c:a", "aac", "-shortest", p])
    return p


def clip(look, label, shot, caption):
    s = segs[look]
    names = [x["name"] for x in s]
    i = names.index(shot)
    a = s[i]["frame"] / FPS + 0.15
    b = s[i + 1]["frame"] / FPS - 0.1
    if shot == "takeoff":
        a = max(a, 1.0)
        b = min(b, a + 5.5)
    p = os.path.join(TMP, f"{look}_{shot}.mp4")
    vf = (f"scale=1920:1080,drawbox=x=0:y=ih-120:w=iw:h=120:color=black@0.45:t=fill,"
          f"drawtext=fontfile='{FONT}':text='{esc(label)}':fontcolor=white:fontsize=52:x=60:y=h-100,"
          f"drawtext=fontfile='{FONT}':text='{esc(caption)}':fontcolor=0xd0d8ff:fontsize=34:x=w-tw-60:y=h-90")
    run(["-ss", f"{a:.3f}", "-to", f"{b:.3f}", "-i", os.path.join(MOV, look + ".avi"), "-vf", vf, "-r", "30",
         "-c:v", "libx264", "-crf", "18", "-pix_fmt", "yuv420p", "-c:a", "aac", "-ar", "48000", "-ac", "2", p])
    return p


def grid(shot, caption, secs=6.0):
    p = os.path.join(TMP, f"grid_{shot}.mp4")
    ins = []
    for look, _ in LOOKS:
        s = segs[look]
        names = [x["name"] for x in s]
        i = names.index(shot)
        ins += ["-ss", f"{s[i]['frame'] / FPS + 0.2:.3f}", "-t", str(secs), "-i", os.path.join(MOV, look + ".avi")]
    lab = [l for _, l in LOOKS]
    f = ""
    for k in range(4):
        f += (f"[{k}:v]scale=960:540,drawbox=x=0:y=ih-56:w=iw:h=56:color=black@0.5:t=fill,"
              f"drawtext=fontfile='{FONT}':text='{esc(lab[k])}':fontcolor=white:fontsize=30:x=20:y=h-44[v{k}];")
    f += "[v0][v1]hstack[t];[v2][v3]hstack[b];[t][b]vstack[g]"
    run(ins + ["-filter_complex", f, "-map", "[g]", "-map", "0:a", "-r", "30", "-c:v", "libx264", "-crf", "18",
               "-pix_fmt", "yuv420p", "-c:a", "aac", "-ar", "48000", "-ac", "2", p])
    return p


parts = [card("intro", "MISSION 1 EARTH:  3 NEW LOOKS",
              "Now in the game  >  A: Blender only  >  B: Blender + OpenAI images  >  C: Stratum 512x", 4.5)]
for shot, caption in SHOTS:
    for look, label in LOOKS:
        parts.append(clip(look, label, shot, caption))
parts.append(card("grid", "ALL FOUR AT ONCE", "top: now and A     bottom: B and C", 2.5))
parts.append(grid("town_low", "Town, low pass"))
parts.append(grid("city_high", "City from above"))
lst = os.path.join(TMP, "list.txt")
with open(lst, "w") as f:
    for p in parts:
        f.write(f"file '{p.replace(chr(92), '/')}'\n")
run(["-f", "concat", "-safe", "0", "-i", lst, "-c:v", "libx264", "-crf", "20", "-preset", "slow", "-pix_fmt", "yuv420p",
     "-c:a", "aac", "-b:a", "160k", "-movflags", "+faststart", OUT])
print("WROTE", OUT)
