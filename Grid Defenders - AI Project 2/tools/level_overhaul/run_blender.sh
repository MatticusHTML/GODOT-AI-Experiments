#!/bin/bash
# run_blender.sh <script.py> [args...]   Blender 5.3 headless, prints only the useful lines
"/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -t 4 --python "$1" -- "${@:2}" 2>&1 | grep -E "STATS|DONE|Error|error|Traceback|File \"|line [0-9]|INFO:" | grep -v "INFO: \|addon" | tail -${TAIL:-40}
