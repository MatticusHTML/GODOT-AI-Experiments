#!/usr/bin/env bash
# usage: tests/look.sh <demo id> [--noshots]   pictures go to $OUT (default: scratchpad/look)
source "$(dirname "$0")/g.sh"
OUT="${OUT:-C:/Users/Matthew/AppData/Local/Temp/claude/s/679508294698/scratchpad/look}"
id="$1"; shift
if [ "$1" = "--noshots" ]; then
  timeout 120 "$G" --headless --audio-driver Dummy --fixed-fps 60 --path "$P" -s tests/look.gd -- --demo=$id --noshots 2>&1 | grep -v "^Godot Engine" 
else
  timeout 60 "$G" --rendering-driver d3d12 --audio-driver Dummy --fixed-fps 60 --position 6000,6000 --resolution 1280x720 --path "$P" -s tests/look.gd -- --demo=$id --out="$OUT" 2>&1 | grep -v "^Godot Engine\|^Vulkan\|^OpenGL\|Intel\|^D3D12"
fi
