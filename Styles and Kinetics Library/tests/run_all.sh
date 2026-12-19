#!/usr/bin/env bash
# Renders every demo with scripted input (one at a time, to keep the PC calm) and prints a one-line summary each.
cd "$(dirname "$0")/.."
source tests/g.sh
OUT="C:/Users/Matthew/AppData/Local/Temp/claude/s/679508294698/scratchpad/final"
mkdir -p "$OUT"
for id in "$@"; do
  res=$(timeout 400 "$G" --rendering-driver d3d12 --audio-driver Dummy --fixed-fps 60 --position 6000,6000 --resolution 1280x720 --path "$P" -s tests/look.gd -- --demo=$id --out="$OUT" 2>&1)
  errs=$(echo "$res" | grep -E "SCRIPT ERROR|SHADER ERROR|Parse Error" | wc -l)
  shots=$(echo "$res" | grep -c "^SHOT")
  done_=$(echo "$res" | grep -c "^DONE")
  echo "$id  done=$done_ shots=$shots script_or_shader_errors=$errs"
  echo "$res" | grep -E "SCRIPT ERROR|SHADER ERROR|Parse Error" | head -3
  echo "$res" | grep -E "^STATE\[end" | head -1
done
