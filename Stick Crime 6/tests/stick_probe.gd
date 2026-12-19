extends SceneTree
## Renders a sheet of the new stickmen in different looks and moves, to check them by eye.
## Run on the scratch copy:  godot --rendering-driver d3d12 --path <copy> -s tests/stick_probe.gd   (PICTURES = output folder)

const SHEET := [
	# look, weapon, state, extra
	[{"shirt": Color(0.2, 0.55, 0.95), "pants": Color(0.2, 0.26, 0.45), "hat": "cap_back", "hat_color": Color(0.1, 0.1, 0.12), "stripes": true}, "", "idle", ""],
	[{"shirt": Color(0.85, 0.1, 0.2), "pants": Color(0.1, 0.1, 0.14), "hair": "ponytail", "hair_color": Color(0.08, 0.05, 0.04), "hoops": true, "female": true}, "", "walk", ""],
	[{"shirt": Color(1.0, 0.45, 0.75), "pants": Color(0.35, 0.75, 0.95), "hair": "high_pony", "hair_color": Color(0.98, 0.9, 0.55), "glasses": true, "glasses_color": Color(1, 0.85, 0.2), "female": true, "extra": "phone"}, "", "run", ""],
	[{"shirt": Color(0.3, 0.42, 0.3), "pants": Color(0.25, 0.3, 0.25), "hat": "cop", "hat_color": Color(0.2, 0.25, 0.2), "extra": "badge", "mustache": true}, "pistol", "idle", "aim"],
	[{"shirt": Color(0.95, 0.75, 0.2), "pants": Color(0.3, 0.3, 0.5), "hat": "cowboy", "hat_color": Color(0.5, 0.3, 0.15), "belly": true, "beard": true, "hair_color": Color(0.5, 0.3, 0.2)}, "sword", "idle", "attack"],
	[{"shirt": Color(0.3, 0.8, 0.5), "pants": Color(0.9, 0.9, 0.9), "hair": "mohawk", "hair_color": Color(0.9, 0.2, 0.5)}, "staff", "idle", "attack"],
	[{"shirt": Color(0.6, 0.4, 0.85), "pants": Color(0.2, 0.2, 0.25), "hair": "bun", "hair_color": Color(0.45, 0.3, 0.15), "female": true, "hat": "visor", "hat_color": Color(1, 1, 1)}, "", "idle", "punch"],
	[{"shirt": Color(0.95, 0.5, 0.2), "pants": Color(0.2, 0.4, 0.7), "hat": "straw", "hat_color": Color(0.8, 0.2, 0.2), "glasses": true}, "", "talk", ""],
	[{"shirt": Color(0.2, 0.55, 0.95), "pants": Color(0.2, 0.26, 0.45), "hat": "cap_back", "hat_color": Color(0.1, 0.1, 0.12), "stripes": true}, "", "drive", ""],
	[{"shirt": Color(0.85, 0.1, 0.2), "pants": Color(0.1, 0.1, 0.14), "hair": "long", "hair_color": Color(0.08, 0.05, 0.04), "female": true}, "", "sit", ""],
	[{"shirt": Color(0.9, 0.9, 0.3), "pants": Color(0.4, 0.2, 0.2), "hat": "bucket", "hat_color": Color(0.3, 0.6, 0.9)}, "", "dead", "wounds"],
	[{"shirt": Color(0.4, 0.7, 0.9), "pants": Color(0.3, 0.3, 0.3), "hair": "buzz", "hair_color": Color(0.15, 0.1, 0.06)}, "", "lie", ""],
	[{"shirt": Color(0.9, 0.3, 0.3), "pants": Color(0.2, 0.2, 0.2), "hat": "headband", "hat_color": Color(1, 1, 1), "extra": "towel"}, "", "workout", ""],
	[{"shirt": Color(0.5, 0.9, 0.9), "pants": Color(0.9, 0.5, 0.7), "hat": "cap", "hat_color": Color(0.9, 0.2, 0.2), "extra": "chain"}, "", "flail", ""],
	[{"shirt": Color(0.95, 0.95, 0.95), "pants": Color(0.2, 0.2, 0.3), "extra": "apron", "mustache": true, "hair": "buzz", "hair_color": Color(0.3, 0.3, 0.3)}, "smg", "idle", "scared"],
	[{"shirt": Color(0.75, 0.3, 0.8), "pants": Color(0.2, 0.2, 0.2), "hair": "ponytail", "hair_color": Color(0.8, 0.35, 0.2), "female": true, "size": 0.9}, "shotgun", "walk", "angry"],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var Stick: GDScript = load("res://scripts/stickman.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(2400, 1240)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45, 0.72, 0.95)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.95)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.light_energy = 1.25
	sun.rotation_degrees = Vector3(-38, 150, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 6.2
	vp.add_child(cam)
	cam.position = Vector3(0, 0.55, -20)
	cam.look_at(Vector3(0, 0.55, 0))
	var men := []
	for k in SHEET.size():
		var spec: Array = SHEET[k]
		var m: Node3D = Stick.new()
		vp.add_child(m)
		m.build(spec[0])
		m.set_weapon(spec[1])
		m.state = spec[2]
		m.speed = {"walk": 2.6, "run": 6.5}.get(spec[2], 0.0)
		m.position = Vector3(5.1 - (k % 8) * 1.46, 0.75 if k < 8 else -2.35, 0)
		m.rotation.y = 0.55 if k % 2 == 0 else -0.45
		match spec[3]:
			"aim":
				m.aiming = true
			"scared":
				m.face_mood = 2
			"angry":
				m.face_mood = 1
			"wounds":
				for w in 5:
					m.add_wound()
		if spec[2] == "talk":
			m.talking = true
		men.append(m)
	for f in 50:
		await process_frame
	# start the attacks, and catch them part way through
	for k in SHEET.size():
		var x: String = SHEET[k][3]
		if x == "attack" or x == "punch":
			men[k].attack_kind = {"sword": "swing", "staff": "staff", "": "punch"}[SHEET[k][1]]
			men[k].attack_len = 0.55
			men[k].attack_t = 0.0
	for f in 15:
		await process_frame
	for f in 130:
		await process_frame
		if f == 0:
			for m in men:
				m.attack_t = 0.3
	var out := OS.get_environment("PICTURES")
	var img := vp.get_texture().get_image()
	img.save_png(out + "/stick_probe.png")
	# a second shot right after a fresh attack, to see the swings
	for k in SHEET.size():
		if SHEET[k][3] == "attack" or SHEET[k][3] == "punch":
			men[k].attack_t = -1.0
	await process_frame
	for k in SHEET.size():
		if SHEET[k][3] == "attack" or SHEET[k][3] == "punch":
			men[k].attack_t = 0.0
	for f in 14:
		await process_frame
	vp.get_texture().get_image().save_png(out + "/stick_probe_swing.png")
	print("PASS  saved stick_probe.png and stick_probe_swing.png")
	print("DONE")
	quit()
