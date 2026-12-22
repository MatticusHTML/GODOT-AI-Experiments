# Jose's Apple

A small Godot 4.8 test: one very detailed apple tree with its apples falling into the grass.

Double-click `Play.bat`, or open the folder in Godot and press F5.

- **Space or a click** shakes the tree, and apples rain down
- **Drag** to look around, **mouse wheel** to zoom

Apples drop by themselves, bounce off the branches, roll away, and slowly grow back.

## Changing it

Click the `Main` node in `scenes/main.tscn` and look in the Inspector: seconds between drops, apples on the grass, and wind.

## How it is made

Everything here is home-made, with no asset packs.

- `tools/build_tree.py` grows the tree, leaves, apples, grass, sign and textures in Blender:
  `blender -b --factory-startup --python tools/build_tree.py -- all`
- `scripts/orchard.gd` puts it together and lets the apples fall. `shaders/` has the leaves, bark, apples, grass and sky.
- `tests/film.gd` records the preview film:
  `godot --path . --resolution 1280x720 --fixed-fps 20 --write-movie film.avi -s tests/film.gd` (the first 2 seconds are warm-up, cut them off)
