# How the demos were checked

None of this is needed to play or to reuse the demos. It is here so you can re-run the checks after changing something.

All commands run from the project folder. `GODOT` is `Godot_v4.8-stable_win64_console.exe`.

| What | Command |
| --- | --- |
| Let Godot index new scripts (needed after adding a `class_name`) | `GODOT --headless --path . --import` |
| Menu walk-through (launch, back, tabs, every scene exists) | `GODOT --headless --audio-driver Dummy --path . -s tests/menu_flow.gd` |
| One demo, scripted input, no picture (fast smoke check) | `GODOT --headless --audio-driver Dummy --fixed-fps 60 --path . -s tests/look.gd -- --demo=platformer --noshots` |
| One demo with real pictures | `GODOT --rendering-driver d3d12 --audio-driver Dummy --fixed-fps 60 --position 6000,6000 --resolution 1280x720 --path . -s tests/look.gd -- --demo=platformer --out=SOME_FOLDER` |
| Every demo with pictures, one after another | `bash tests/run_all.sh menu ragdoll_2d platformer ...` |

- `tests/plans.gd` holds the scripted input (key presses, mouse, `call` a method) and when to take pictures for each demo.
- `tests/look.gd` prints `STATE[...]` lines from each demo's `debug_state()` so numbers can be checked, not just pictures.
- Pictures are taken in a window parked off-screen (`--position 6000,6000`) so nothing flashes on the desktop.
- Rendering is only switched on a few frames around each picture, which keeps checks quick even on a computer without a GPU.
- `tests/montage.py` stitches pictures into a contact sheet.

Notes:
- Screen recorders (Bandicam, OBS) hook the Vulkan driver and crashed test runs on this PC, so tests use `--rendering-driver d3d12`.
- Test scripts set `Kit.test_mouse` so scripted runs can aim without touching the real mouse pointer.
- The "BUG: Unreferenced static string" lines Godot prints when a 3D run exits are harmless engine shutdown noise.

More notes for the 4.8 built-ins tiles:
- `tests/apidump.gd` lists the real properties, methods, signals and enums of any Godot class on this machine
  (`godot --headless --path . -s tests/apidump.gd -- Trail3D TwoBoneIK3D`). The demos use only names it confirmed.
- The numbers some demos print (`debug_state`) for skeleton tiles are read from the skeleton and can lag behind what
  the modifier nodes draw. Those tiles were judged by their rendered frames.
