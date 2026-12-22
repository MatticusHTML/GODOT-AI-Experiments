# Jose's Apple

A small Godot 4.8 test: one very detailed apple tree with its apples falling into the grass.

There are two scenes:

- `scenes/land.tscn` is a big flat land with the tree in the middle, made for sculpting with Terrain3D. Double-click `Sculpt.bat` to edit it, and `Play.bat` to see the result.
- `scenes/main.tscn` is the original orchard from the GIF.

While it plays:

- **Space or a click** shakes the tree, and apples rain down
- **Drag** to look around, **mouse wheel** to zoom

Apples drop by themselves, bounce off the branches, roll away, and slowly grow back. The tree, sign and apples stand on the land at whatever height it is sculpted to.

## Changing it

Click the top node of a scene (`Land` or `Main`) and look in the Inspector: seconds between drops, apples on the grass, and wind.

## How it is made

Everything here is home-made, with no asset packs, except the Terrain3D addon in `addons/terrain_3d` (version 1.1.0, MIT license, Windows files only).

- `tools/build_tree.py` grows the tree, leaves, apples, grass, sign and textures in Blender:
  `blender -b --factory-startup --python tools/build_tree.py -- all`
- `scripts/orchard.gd` puts it together and lets the apples fall. `shaders/` has the leaves, bark, apples, grass and sky.
- `tests/film.gd` records the preview film:
  `godot --path . --resolution 1280x720 --fixed-fps 20 --write-movie film.avi -s tests/film.gd` (the first 2 seconds are warm-up, cut them off)
- `tools/build_ground_textures.py` paints the grass, dirt, rock and sand. `tests/make_land.gd` makes the flat land again from zero and overwrites whatever was sculpted.
