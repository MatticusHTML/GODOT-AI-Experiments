#!/usr/bin/env bash
source "$(dirname "$0")/g.sh"
timeout 180 "$G" --headless --path "$P" --import 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR|SHADER" | head -20
