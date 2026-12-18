"""Films the commercial with Godot's movie maker, off-screen, at low priority.

  python commercial/render.py preview     640x360, quick, to check the shots
  python commercial/render.py full        1920x1080, 30 fps (the real one)

The window is placed far off-screen and never takes focus. Output: the work folder, as an .avi.
Run `rungodot.sh sync` (or copy the project) first: it films a COPY of the project, so the
game's own save data is never touched.
"""
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
GODOT = Path.home() / "Desktop" / "Matthew HQ" / "GODOT" / "4.8" / "Godot_v4.8-stable_win64_console.exe"
WORK = Path.home() / "AppData" / "Local" / "Temp" / "claude" / "s" / "516599926442" / "scratchpad" / "commercial_work"
COPY = Path.home() / "AppData" / "Local" / "Temp" / "claude" / "s" / "516599926442" / "scratchpad" / "testproj"

mode = sys.argv[1] if len(sys.argv) > 1 else "preview"
size = "960x540" if mode == "preview" else "1920x1080"

# Godot ignores --resolution when filming, so the size is set in the filming copy's project settings.
settings_file = COPY / "project.godot"
text = settings_file.read_text(encoding="utf-8")
width, height = size.split("x")
text = "\n".join(l for l in text.split("\n") if "window_width_override" not in l and "window_height_override" not in l)
text = text.replace("[display]\n", f"[display]\n\nwindow/size/window_width_override={width}\nwindow/size/window_height_override={height}\n", 1)
settings_file.write_text(text, encoding="utf-8", newline="\n")
out = WORK / f"{mode}.avi"
out.unlink(missing_ok=True)
cmd = [str(GODOT), "--path", str(COPY), "--write-movie", str(out), "--fixed-fps", "30",
       "--resolution", size, "--position", "6000,6000", "--audio-driver", "Dummy",
       "-s", str(COPY / "commercial" / "director.gd"), "--",
       f"--timeline={COPY / 'commercial' / 'timeline.json'}", f"--frames={WORK}"]
log = WORK / f"{mode}.log"
with open(log, "w") as f:
    code = subprocess.run(cmd, stdout=f, stderr=subprocess.STDOUT).returncode
print("exit code", code, "| movie:", out, out.stat().st_size // 1024 // 1024 if out.exists() else "missing", "MB")
