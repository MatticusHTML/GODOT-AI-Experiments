extends SceneTree
## A short close-up of Zuzu swimming in his fishbowl ship (for the preview GIF). Drives scenes/ab_compare.tscn.
## Record:  Godot --write-movie zuzu.avi --resolution 960x720 --fixed-fps 30 --path <project> -s tests/zuzu_gif.gd
## SHOT=wide (the whole ship turning) or close (Zuzu up close, the default).

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var v: Node = load("res://scenes/ab_compare.tscn").instantiate()
	root.add_child(v)
	await process_frame
	for c in v.get_children():
		if c is CanvasLayer:
			c.visible = false
	v.model_id = "wobble"
	v.sky_mode = "space"
	v._apply_sky()
	await v._load_models()
	v.view = "B"
	v._layout()
	v.rig = true
	var wide := OS.get_environment("SHOT") == "wide"
	v.rig_focus = "" if wide else "Zuzu_Fishbowl"
	v.rig_dist = 0.95 if wide else 0.6
	v.rig_elev = 18.0 if wide else 40.0
	v.spin_speed = 0.785 if wide else 0.3      # wide: one full turn in 8 s
	v.spin_angle = PI * 0.85
	await create_timer(8.0).timeout
	print("DONE")
	quit()
