extends SceneTree
## Saves still pictures from a few cameras:  godot -s tests/stills.gd -- <output folder> [names...]
const VIEWS := {
	"wide": [Vector3(2.2, 1.7, 6.4), Vector3(0, 1.85, 0), 42.0],
	"low": [Vector3(-1.9, 0.35, 3.1), Vector3(0.25, 0.75, 0), 50.0],
	"crown": [Vector3(1.6, 1.9, 3.4), Vector3(0.5, 2.3, 0), 34.0],
	"trunk": [Vector3(0.7, 0.9, 1.9), Vector3(0.0, 0.7, 0), 45.0],
	"far": [Vector3(14, 7, 30), Vector3(0, 1.0, 0), 50.0],
	"sign": [Vector3(1.6, 0.6, 2.9), Vector3(1.1, 0.35, 1.3), 40.0],
}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var main: Node3D = load("res://scenes/%s.tscn" % OS.get_environment("SCENE") if OS.has_environment("SCENE") else "res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var cam: Camera3D = main.get_node("Camera")
	cam.film = true
	await create_timer(4.0).timeout
	for v: String in VIEWS:
		if args.size() > 1 and not v in args:
			continue
		cam.fov = VIEWS[v][2]
		cam.look_at_from_position(VIEWS[v][0], VIEWS[v][1])
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_jpg(args[0].path_join(v + ".jpg"), 0.92)
	# apple close-up, looking for a well lit apple at the front
	if args.size() < 2 or "apple" in args:
		var best := 0
		for i in main.apples.size():
			var h: Vector3 = main.apples[i].home
			if main.apples[i].on and h.z + h.x * 0.4 - absf(h.y - 2.0) > main.apples[best].home.z + main.apples[best].home.x * 0.4 - absf(main.apples[best].home.y - 2.0):
				best = i
		var p: Vector3 = main.apples[best].home + Vector3(0, -0.1, 0)
		cam.fov = 30.0
		cam.look_at_from_position(p + Vector3(0.35, 0.05, 0.95), p)
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_jpg(args[0].path_join("apple.jpg"), 0.92)
	print("fps ", Engine.get_frames_per_second())
	quit()
