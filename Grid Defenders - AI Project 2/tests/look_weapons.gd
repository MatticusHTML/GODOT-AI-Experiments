extends SceneTree
## Screenshots of the 16 pilot weapons (needs a window; run it off-screen). Saves to the PICTURES folder.
##   weapons_sheet_sky / weapons_sheet_dark   every shot model side by side: seen from behind (as in the game) and
##                                            from the side, on a bright sky and on black
##   m1_<pilot>_a / m2_<pilot>_a              each pilot as LEAD over Earth and over the Moon, flying straight and firing
##   m1_<pilot>_b / m2_<pilot>_b              the same pilot fighting a swarm, with three other pilots firing as wingmen
##   free_fly_<pilot>                         a few of them in free fly
## Set ONLY=juno,ozzo to take just those pilots, and SHEET=0 to skip the sheets.

var pictures_dir := OS.get_environment("PICTURES")


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	if DisplayServer.window_get_size() != Vector2i(1280, 720):
		# something resized the off-screen window: put it back so every picture is the same size
		DisplayServer.window_set_size(Vector2i(1280, 720))
		await process_frame
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])
	print("INFO  saved ", name)


func jump(ms: Node, to: float) -> void:
	# skip ahead in a mission without spawning everything we skipped
	while ms.ev_i < ms.events.size() and ms.events[ms.ev_i].at < to:
		ms.ev_i += 1
	ms.rail.position.z -= to - ms.dist     # the world moves with it, so scenery and path stay lined up
	ms.dist = to


## All 16 shot models in a grid. Each one is shown twice: from behind and turned to the side.
func sheet(name: String, sky: Color, ids: Array) -> void:
	var weapons = load("res://scripts/weapons.gd")
	var game := root.get_node("Game")
	var scene := Node3D.new()
	root.add_child(scene)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.85, 1.0)
	e.ambient_light_energy = 0.7
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	scene.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	scene.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 21.0
	cam.position = Vector3(0, 0, 30)
	scene.add_child(cam)
	cam.make_current()
	var dark := sky.get_luminance() < 0.3
	for i in ids.size():
		var w: Dictionary = weapons.of(ids[i])
		var x := (i % 4 - 1.5) * 9.0
		var y := 8.4 - (i / 4) * 4.9
		var behind: Node3D = weapons.build_shot(w, 1)
		scene.add_child(behind)
		behind.position = Vector3(x - 2.6, y, 0)
		var side: Node3D = weapons.build_shot(w, 1)
		scene.add_child(side)
		side.position = Vector3(x + 1.0, y, 0)
		side.rotation_degrees = Vector3(-12, -68, 0)
		var label := Label3D.new()
		label.text = "%s\n%s" % [str(game.character(ids[i]).callsign).to_upper(), w.name]
		label.font_size = 56
		label.pixel_size = 0.0105
		label.modulate = Color.WHITE if dark else Color(0.05, 0.08, 0.15)
		label.outline_size = 0
		label.position = Vector3(x - 0.6, y - 2.2, 0)
		scene.add_child(label)
	await create_timer(0.4).timeout
	await shot(name)
	scene.queue_free()
	await create_timer(0.2).timeout


func _run() -> void:
	await create_timer(0.5).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	var ids: Array = []
	for c in game.characters:
		ids.append(c.id)
	if OS.get_environment("SHEET") != "0":
		await sheet("weapons_sheet_sky", Color(0.62, 0.78, 0.95), ids)
		await sheet("weapons_sheet_dark", Color(0.01, 0.01, 0.03), ids)
	var only := OS.get_environment("ONLY")
	for m in [1, 2]:
		for i in ids.size():
			if only != "" and not only.split(",").has(ids[i]):
				continue
			# the lead and the next three pilots in the list as wingmen, so every weapon is seen from both seats
			game.mission_id = m
			game.set_squad(ids[i], [ids[(i + 1) % 16], ids[(i + 2) % 16], ids[(i + 3) % 16]])
			change_scene_to_file("res://scenes/mission.tscn")
			await create_timer(0.3).timeout
			var ms := current_scene
			ms.god = true
			ms.intro.skip()
			while ms.in_intro:
				await create_timer(0.1).timeout
			# first flying straight with the trigger held, then the autopilot fights a swarm
			await create_timer(1.2).timeout
			jump(ms, 400.0)
			Input.action_press("fire")
			await create_timer(1.8).timeout
			await shot("m%d_%s_a" % [m, ids[i]])
			Input.action_release("fire")
			ms.autopilot = true
			await create_timer(3.4).timeout
			await shot("m%d_%s_b" % [m, ids[i]])
	# free fly: a few pilots, with their wingmen shooting too
	for id in ["zuzu", "ylva", "priya"]:
		if only != "" and not only.split(",").has(id):
			continue
		var i := ids.find(id)
		game.mission_id = 0
		game.set_squad(id, [ids[(i + 5) % 16], ids[(i + 9) % 16], ids[(i + 13) % 16]])
		change_scene_to_file("res://scenes/free_fly.tscn")
		await create_timer(0.3).timeout
		current_scene.autopilot = true
		await create_timer(5.0).timeout
		await shot("free_fly_%s" % id)
	print("DONE")
	quit()
