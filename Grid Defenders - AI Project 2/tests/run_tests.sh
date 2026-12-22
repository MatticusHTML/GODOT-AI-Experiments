#!/usr/bin/env bash
# Runs the checks on a COPY of the project, so your real save file is never touched.
#   tests/run_tests.sh sync          copy the project to a scratch folder and import it
#   tests/run_tests.sh flow          headless play-through: menus, both missions, free fly
#   tests/run_tests.sh look          rendered screenshots in an off-screen window (PICTURES=folder)
G="${GODOT:-$HOME/Desktop/Matthew HQ/GODOT/4.8/Godot_v4.8-stable_win64_console.exe}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
P="${SCRATCH:-${TMPDIR:-/tmp}/grid_defenders_test_copy}"
sync_copy() {
  rm -rf "$P" && mkdir -p "$P" && cp -r "$HERE/." "$P/"
  rm -rf "$P/design" "$P/tools"
  "${PYTHON:-python}" -I -c "
import sys
p = sys.argv[1] + '/project.godot'
t = open(p, encoding='utf-8').read()
t = t.replace('config/name=\"Grid Defenders\"', 'config/name=\"Grid Defenders Test Copy\"')
t = t.replace('[display]\n', '[display]\n\nwindow/size/no_focus=true\nwindow/size/initial_position_type=0\nwindow/size/initial_position=Vector2i(6000, 6000)\n', 1)
open(p, 'w', encoding='utf-8', newline='\n').write(t)" "$P"
  nice -n 15 "$G" --headless --path "$P" --import 2>&1 | grep -E -A3 "SCRIPT ERROR|Parse Error|SHADER ERROR|ERROR"
  echo "synced to $P"
}
case "$1" in
  sync) sync_copy ;;
  flow) timeout "${TIMEOUT:-400}" nice -n 15 "$G" --headless --audio-driver Dummy --fixed-fps 60 --path "$P" -s "$P/tests/flow_test.gd" 2>&1 | grep -E "PASS|FAIL|DONE|INFO|ERROR|Error|error" ;;
  look) timeout "${TIMEOUT:-300}" nice -n 15 "$G" --rendering-driver d3d12 --audio-driver Dummy --position 6000,6000 --path "$P" -s "$P/tests/look.gd" 2>&1 | grep -E "PASS|FAIL|DONE|INFO|ERROR|Error" ;;
  *) echo "usage: tests/run_tests.sh sync | flow | look" ;;
esac
