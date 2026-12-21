#!/bin/bash
# Generates the B-route images. Usage: gen_images.sh name:size[:transparent] ...
# Logs every call (with token usage) to ../ai_images/spend_log.txt
PY="/c/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"
HELP="D:/GODOT - Blender AI Assetts/scripts/openai_images.py"
DIR="D:/GODOT - Blender AI Assetts/Grid Defenders Ships/Earth Test/ai_images"
MODEL=gpt-image-2.6-sunburst
for spec in "$@"; do
  name="${spec%%:*}"; rest="${spec#*:}"; size="${rest%%:*}"; tr=""
  [[ "$rest" == *:transparent ]] && tr=transparent
  ( out=$(IMG_BACKGROUND=$tr "$PY" -I "$HELP" gen $MODEL "$DIR/$name.png" "$size" high "$DIR/prompts/$name.txt" 1 2>&1)
    usage=$(echo "$out" | grep USAGE | sed 's/USAGE //')
    ok=$(echo "$out" | grep -q SAVED && echo ok || echo FAIL)
    echo "$(date '+%Y-%m-%d %H:%M:%S') | $ok | $MODEL $size high ${tr:-opaque} | $name | $usage" >> "$DIR/spend_log.txt"
    [ "$ok" = FAIL ] && echo "$out" | tail -3 >> "$DIR/spend_log.txt"
    echo "$name $ok" ) &
done
wait
