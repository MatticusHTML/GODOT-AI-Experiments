extends SceneTree
## Saves previews/viewer_*.png from a real (non-headless) run:
##   Godot --path . -s tests/screenshot.gd
var viewer
var step := 0


func _initialize() -> void:
	viewer = (load("res://scenes/viewer.tscn") as PackedScene).instantiate()
	root.add_child(viewer)


func _process(_d: float) -> bool:
	step += 1
	if step == 5:
		viewer.play_anim("uppercut")
	if step == 14:
		root.get_texture().get_image().save_png("res://previews/viewer_uppercut_v2.png")
	if step == 30:
		viewer.play_anim("psi_bolt")
	if step == 44:
		root.get_texture().get_image().save_png("res://previews/viewer_psi_v2.png")
		quit()
	return false
