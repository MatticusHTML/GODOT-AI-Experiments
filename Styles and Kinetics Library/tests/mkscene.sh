#!/usr/bin/env bash
# usage: mkscene.sh <demo script path relative to project> <root node type>
# writes the .tscn next to the script
p="$1"; t="${2:-Node2D}"
n=$(basename "$p" .gd)
cat > "${p%.gd}.tscn" <<EOT
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://$p" id="1"]

[node name="$n" type="$t"]
script = ExtResource("1")
EOT
