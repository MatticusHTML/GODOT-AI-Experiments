#!/bin/bash
# cycle.sh [make|film]  : (rebuild Zuzu), put him in the ship, import in the off-screen test copy, film him there
cd "$(dirname "$0")"
P="/c/Users/matti/OneDrive/Documents/GodotProjects - AI/Grid Defenders - AI Project 2"; X="/d/GODOT - Hard Drive Assetts/Grid Defenders AB scratch"; GL="../glb"
GD="/c/Users/matti/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe"; O="/d/GODOT - Hard Drive Assetts/Grid Defenders AB shots/v5"; V="../../Zuzu/v5"
[ "$1" = make ] && ./run.sh zuzu_make.py | grep -E "exit|Error|DONE"
[ "$1" != film ] && ./run.sh zuzu_into_ship.py B | grep -E "exit|Error|EXPORTED"
cp "$GL/zuzu_B_v5.glb" "$X/assets/ships3d/zuzu.glb"; cp "$GL/zuzu_B_v5.glb" "$X/assets/ships3d/zuzu_B.glb"; cp "$P/scripts/ship_builder.gd" "$P/scripts/zuzu_skin.gdshader" "$X/scripts/"; cp "$P/tests/zuzu_gif.gd" "$X/tests/"
timeout 100 "$GD" --headless --path "$X" --import 2>&1 | grep -E "SCRIPT ERROR|Parse Error"
for S in close ship; do (SHOT=$S timeout 100 "$GD" --audio-driver Dummy --write-movie "$O/$S.avi" --resolution 800x600 --fixed-fps 24 --path "$X" -s tests/zuzu_gif.gd > "$O/$S.log" 2>&1) & done; wait
ffmpeg -v error -y -i "$O/close.avi" -vf "fps=2,scale=460:-1,tile=4x4" -frames:v 1 -q:v 3 "$V/game_close.jpg"
ffmpeg -v error -y -i "$O/ship.avi" -vf "fps=1,scale=620:-1,tile=3x3" -frames:v 1 -q:v 3 "$V/game_ship.jpg"
