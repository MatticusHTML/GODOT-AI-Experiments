"""Films Commercial 2 with Godot's movie maker, off-screen, at low priority, on a SCRATCH COPY of the project.

  python commercial/v2/render_v2.py preview     960x540, to check the shots
  python commercial/v2/render_v2.py full        1920x1080, 30 fps

The copy has its own save folder (so the game's real saves are never touched) and renders with Direct3D 12
(Vulkan crashes here when screen-capture programs are installed). The window sits far off-screen and never takes focus.
"""
import shutil, subprocess, sys, tarfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GODOT = Path.home() / "Desktop" / "Matthew HQ" / "GODOT" / "4.8" / "Godot_v4.8-stable_win64_console.exe"
SCRATCH = Path.home() / "AppData" / "Local" / "Temp" / "claude" / "s" / "516599926442" / "scratchpad"
COPY = SCRATCH / "commercial2_proj"
WORK = SCRATCH / "commercial2_work"
HOST = ROOT.parent / "Commercial" / "v2" / "host" / "host.webp"
mode = sys.argv[1] if len(sys.argv) > 1 else "preview"
size = "960x540" if mode == "preview" else "1920x1080"

if "--nosync" not in sys.argv:
    shutil.rmtree(COPY, ignore_errors=True)
    COPY.mkdir(parents=True)
    skip = {"banter", "design_review", "tools", "notes", "tests"}
    for item in ROOT.iterdir():
        if item.name in skip or item.name.startswith(".git") or item.suffix == ".bat":
            continue
        if item.is_dir():
            shutil.copytree(item, COPY / item.name, ignore=shutil.ignore_patterns("__pycache__"))
        else:
            shutil.copy2(item, COPY / item.name)
    # the real thing's .godot import cache is copied too; the scratch copy needs its own save folder and a tucked-away window
    text = (COPY / "project.godot").read_text(encoding="utf-8")
    text = text.replace('custom_user_dir_name="The Neon Frog Racer"', 'custom_user_dir_name="Commercial2 Film Copy"')
    assert "Commercial2 Film Copy" in text
    text = text.replace("[display]\n", "[display]\n\nwindow/size/no_focus=true\nwindow/size/initial_position_type=0\nwindow/size/initial_position=Vector2i(6000, 6000)\n", 1)
    (COPY / "project.godot").write_text(text, encoding="utf-8", newline="\n")
TIMELINE = COPY / "commercial" / "v2" / "timeline_v2.json"
if "--tail" in sys.argv:   # a quick test film of just the teaser and the end card (the last shots), as "tail"
    import json
    full = json.loads(TIMELINE.read_text(encoding="utf-8"))
    last = [s for s in full["shots"] if s["kind"] in ("tease", "card")]
    t0 = last[0]["t"]
    for s in last:
        s["t"] = round(s["t"] - t0, 3)
    keep = [dict(l, start=round(l["start"] - t0, 3)) for l in full["lines"] if l["start"] >= t0 - 1.0]
    tail = dict(full, shots=last, lines=keep, total=round(full["total"] - t0, 2), end_card=999.0)
    TIMELINE = COPY / "commercial" / "v2" / "timeline_tail.json"
    TIMELINE.write_text(json.dumps(tail), encoding="utf-8")
    mode = "tail"
settings = COPY / "project.godot"
text = "\n".join(l for l in settings.read_text(encoding="utf-8").split("\n") if "window_width_override" not in l and "window_height_override" not in l)
w, h = size.split("x")
text = text.replace("[display]\n", f"[display]\n\nwindow/size/window_width_override={w}\nwindow/size/window_height_override={h}\n", 1)
settings.write_text(text, encoding="utf-8", newline="\n")
WORK.mkdir(exist_ok=True)
out = WORK / f"{mode}.avi"
out.unlink(missing_ok=True)
import os
env = dict(os.environ, HOST_PORTRAIT=str(HOST))
cmd = [str(GODOT), "--rendering-driver", "d3d12", "--path", str(COPY), "--write-movie", str(out), "--fixed-fps", "30", "--resolution", size,
       "--position", "6000,6000", "--audio-driver", "Dummy", "-s", str(COPY / "commercial" / "v2" / "director_v2.gd"), "--",
       f"--timeline={TIMELINE}", f"--frames={WORK}"]
log = WORK / f"{mode}.log"
with open(log, "w") as f:
    code = subprocess.run(["nice", "-n", "15"] + cmd, stdout=f, stderr=subprocess.STDOUT, env=env).returncode
print("exit code", code, "| movie:", out, out.stat().st_size // 1024 // 1024 if out.exists() else "missing", "MB")
