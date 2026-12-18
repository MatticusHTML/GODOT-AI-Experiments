#!/usr/bin/env bash
# Runs the scripted checks headless, on a COPY of the project (never your real save folder).
#   tests/run_tests.sh sync              copy the project to a scratch folder and import it
#   tests/run_tests.sh all               run every check and print one line each
#   tests/run_tests.sh one <name>        run one check, e.g.  one stun_test
# Needs Godot 4.8 at the path below; the scratch copy lives next to this repo's temp folder.
G="${GODOT:-$HOME/Desktop/Matthew HQ/GODOT/4.8/Godot_v4.8-stable_win64_console.exe}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
P="${SCRATCH:-${TMPDIR:-/tmp}/neon_frog_test_copy}"
UD="$APPDATA/Godot/app_userdata/Neon Frog Test Copy"
sync_copy() {
  mkdir -p "$P" && cp -r "$HERE/." "$P/"
  python -I -c "
import sys
p = sys.argv[1] + '/project.godot'
t = open(p, encoding='utf-8').read()
t = t.replace('config/name=\"The Neon Frog Racer\"', 'config/name=\"Neon Frog Test Copy\"')
t = t.replace('[display]\n', '[display]\n\nwindow/size/no_focus=true\nwindow/size/initial_position_type=0\nwindow/size/initial_position=Vector2i(6000, 6000)\n', 1)
open(p, 'w', encoding='utf-8', newline='\n').write(t)" "$P"
  nice -n 15 "$G" --headless --path "$P" --import 2>&1 | grep -E -A3 "SCRIPT ERROR|Parse Error|SHADER ERROR"
}
run_one() {
  rm -f "$UD/settings.cfg"
  out=$(timeout "${TIMEOUT:-280}" nice -n 15 "$G" --headless --audio-driver Dummy --fixed-fps 60 --path "$P" -s "$HERE/tests/$1.gd" 2>&1)
  printf '%-14s pass=%-3s fail=%-2s errors=%-2s %s\n' "$1" "$(echo "$out" | grep -c -E '^\s*PASS')" "$(echo "$out" | grep -c -E '^\s*FAIL')" "$(echo "$out" | grep -c -E 'SCRIPT ERROR|Parse Error')" "$(echo "$out" | grep -E '^DONE' | tail -1)"
  echo "$out" | grep -E '^\s*FAIL|SCRIPT ERROR|Parse Error' | head -8
}
case "$1" in
  sync) sync_copy ;;
  look) rm -f "$UD/settings.cfg"   # a rendered run in an off-screen window that does not take focus
        timeout "${TIMEOUT:-120}" nice -n 15 "$G" --audio-driver Dummy --position 6000,6000 --path "$P" -s "$HERE/tests/$2.gd" 2>&1 | grep -E "PASS|FAIL|DONE|INFO|SCRIPT ERROR|Parse Error" ;;
  one) run_one "$2" ;;
  all) for t in flow_test features_test input_test polish_test results_test boss_test themes_test camera_test stun_test boost_ai_test boost_audio_test; do [ -f "$HERE/tests/$t.gd" ] && run_one "$t"; done
       echo "(race_test and soak_test are long: tests/run_tests.sh one race_test)" ;;
  *) echo "usage: tests/run_tests.sh sync | all | one <name> | look <name>" ;;
esac
