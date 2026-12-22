extends SceneTree
## Finds apples that can fall straight to the grass, and takes a picture of each one.
func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.auto_drop = false
	root.add_child(main)
	var cam: Camera3D = main.get_node("Camera")
	cam.film = true
	cam.fov = 34.0
	await create_timer(1.0).timeout
	var good: Array = []
	for i in main.apples.size():
		var h: Vector3 = main.apples[i].home + Vector3(0, -0.13, 0)
		var clear := h.y > 1.5 and h.y < 2.7 and h.z > 0.3
		for o: Vector3 in [Vector3.ZERO, Vector3(0.09, 0, 0), Vector3(-0.09, 0, 0), Vector3(0, 0, 0.09), Vector3(0, 0, -0.09)]:
			var q := PhysicsRayQueryParameters3D.create(h + o, h + o + Vector3(0, -5, 0))
			var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
			if hit and hit.position.y > 0.5:
				clear = false
		for j in main.apples.size():
			var d: Vector3 = main.apples[j].home - main.apples[i].home
			if j != i and d.y < 0 and Vector2(d.x, d.z).length() < 0.17:
				clear = false
		if clear:
			good.append([Vector2(h.x, h.z).length(), i])
	good.sort()
	good.reverse()
	for g in good.slice(0, 9):
		var p: Vector3 = main.apples[g[1]].home + Vector3(0, -0.13, 0)
		var o := Vector3(p.x, 0, p.z).normalized() * 1.25 + Vector3(0, 0.12, 0)
		cam.look_at_from_position(p + o, p)
		for k in 8:
			await process_frame
		root.get_texture().get_image().save_jpg(out.path_join("pick_%02d.jpg" % good.find(g)), 0.9)
		print("pick ", good.find(g), " apple ", g[1], " at ", main.apples[g[1]].home)
	quit()
