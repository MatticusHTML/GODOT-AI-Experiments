#!/bin/bash
# montage.sh <out.jpg> <columns> <width> <images...>
o="$1"; c=$2; w=$3; shift 3; n=$#; a=(); f=""; i=0
for p in "$@"; do a+=(-i "$p"); f="$f[$i]scale=$w:-2,setsar=1[v$i];"; i=$((i+1)); done
l=""; for ((k=0;k<n;k++)); do l="$l[v$k]"; done
if [ $n = 1 ]; then ffmpeg -v error -y "${a[@]}" -vf "scale=$w:-2" -q:v 2 "$o"; else
g=$(( (n+c-1)/c )); lay=""; for ((k=0;k<n;k++)); do x=$((k%c)); y=$((k/c)); X=0; Y=0; [ $x -gt 0 ] && X=$(printf 'w0+%.0s' $(seq 1 $x) | sed 's/+$//'); [ $y -gt 0 ] && Y=$(printf 'h0+%.0s' $(seq 1 $y) | sed 's/+$//'); lay="$lay|${X}_${Y}"; done
ffmpeg -v error -y "${a[@]}" -filter_complex "${f}${l}xstack=inputs=$n:layout=${lay:1}" -frames:v 1 -q:v 2 "$o"; fi
