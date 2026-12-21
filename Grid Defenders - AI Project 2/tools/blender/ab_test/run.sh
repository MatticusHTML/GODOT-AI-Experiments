#!/bin/bash
# run.sh <script> [args...]  : Blender headless, low priority, log to ../blend/<log>
EXE="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"
LOG="D:/GODOT - Blender AI Assetts/Grid Defenders Ships/AB Test/blend/log_$(echo "$@" | tr -c 'a-zA-Z0-9' '_' | cut -c1-60).txt"
cd "$(dirname "$0")"
"$EXE" -b --factory-startup -t 6 --python "$1" -- "${@:2}" > "$LOG" 2>&1
echo "exit $? log: $LOG"
grep -E "STATS|EXPORTED|RENDERED|BAKE|TILEABLE|Error|error|Traceback|File \"|line [0-9]|DONE" "$LOG" | grep -v "^Read\|addon" | tail -40
