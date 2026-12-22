#!/bin/bash
# run.sh <ship> [stages]   builds the damaged versions of one ship and a picture sheet of them
B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"; R="D:/GODOT - Blender AI Assetts/Grid Defenders Ships/Damage"
G="${GAME_DIR:-C:/Users/matti/OneDrive/Documents/GodotProjects - AI/Grid Defenders - AI Project 2}"
cd "$R/scripts"; L=()
for s in ${2:-1 2 3}; do
  "$B" -b --factory-startup -t 6 --python damage_ships.py -- --ship $1 --stage $s --game "$G" --out "$R/glb" --look "$R/renders/$1_$s.glb" ${SIZE:+--size $SIZE} > "$R/renders/log_$1_$s.txt" 2>&1
  grep -E "EXPORTED|Error|error|Traceback|line [0-9]+|DONE|STATS [A-Z]" "$R/renders/log_$1_$s.txt" | grep -v "^Read" | tail -12
  L+=("$R/renders/$1_$s.glb")
done
"$B" -b --factory-startup -t 6 --python look.py -- "$R/renders/$1.png" "${L[@]}" 2>&1 | grep -E "DONE|Error"
