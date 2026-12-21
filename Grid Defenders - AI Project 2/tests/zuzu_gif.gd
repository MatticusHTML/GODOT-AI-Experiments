extends SceneTree
## A short close-up of Zuzu swimming in his fishbowl ship (for the preview GIF). Drives scenes/ab_compare.tscn.
## Record:  Godot --write-movie zuzu.avi --resolution 960x720 --fixed-fps 30 --path <project> -s tests/zuzu_gif.gd
## SHOT=wide (the whole ship turning), ship (looking into the bowl) or close (following Zuzu, the default).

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
	var shot := OS.get_environment("SHOT")
	if shot == "wide":            # the whole ship, one full turn
		v.rig_focus = ""
		v.rig_dist = 0.95
		v.rig_elev = 18.0
		v.spin_speed = 0.785
		v.spin_angle = PI * 0.85
	elif shot == "ship":          # looking into the bowl from outside
		v.rig_focus = "Zuzu_Fishbowl"
		v.rig_dist = 0.6
		v.rig_elev = 40.0
		v.spin_speed = 0.3
		v.spin_angle = PI * 0.85
	else:                         # right up close: the camera follows Zuzu from inside the bowl
		v.rig_focus = "Zuzu"
		v.rig_dist = 0.215
		v.rig_elev = 15.0
		v.spin_speed = 0.0
		v.spin_angle = PI
	await create_timer(8.0).timeout
	print("DONE")
	quit()
