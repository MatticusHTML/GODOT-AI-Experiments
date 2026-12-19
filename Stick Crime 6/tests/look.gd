extends SceneTree
## Rendered screenshots (needs a real window, so run it off-screen with d3d12).
## Saves PNGs to the PICTURES folder.  tests/run_tests.sh look

var pictures_dir := OS.get_environment("PICTURES")


func _initialize() -> void:
	_run.call_deferred()


func wait(s: float) -> void:
	await create_timer(s).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])
	print("INFO  saved ", name)


func place(p, at: Vector3, yaw: float, pitch := -0.22) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.facing = yaw
	p.cam_yaw = yaw
	p.cam_pitch = pitch


func _run() -> void:
	await wait(0.4)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await wait(1.5)
	await shot("1_main_menu")

	change_scene_to_file("res://scenes/world.tscn")
	await wait(3.0)
	var w = current_scene
	var p = w.player
	p.controls_locked = true
	w.hud.set_process(true)

	# 2. Dusty and Sol on the beach by Brandi
	place(p, Vector3(-14, 1.7, 94), PI, -0.18)
	w.partner.global_position = Vector3(-12, 1.7, 92.5)
	await wait(2.5)
	await shot("2_beach")

	# 2b. their faces: a second camera in front of the two of them
	w.hud.visible = false
	var front := Camera3D.new()
	w.add_child(front)
	front.fov = 34.0
	var mid: Vector3 = (p.global_position + w.partner.global_position) * 0.5
	front.global_position = mid + Vector3(1.6, 1.5, 4.6)
	front.look_at(mid + Vector3(0, 1.15, 0))
	front.current = true
	w.partner.facing = PI
	await wait(0.4)
	await shot("2b_faces")

	# 2c. the whole cast in a row on the beach
	var Stick = load("res://scripts/stickman.gd")
	var looks := [p.look, w._partner_look("sol"), w._partner_look("kay")]
	for c in load("res://scripts/map_data.gd").CAST:
		looks.append(c["look"])
	var row := []
	for k in looks.size():
		var m = Stick.new()
		w.add_child(m)
		m.build(looks[k])
		m.global_position = Vector3(-30.0 + (k - looks.size() * 0.5) * 1.0, 1.5, 96.0)
		m.rotation.y = PI + (0.25 if k % 2 == 0 else -0.25)
		row.append(m)
	row[0].set_weapon("staff")
	row[1].set_weapon("pistol")
	row[1].aiming = true
	row[looks.size() - 1].set_weapon("pistol")
	front.fov = 30.0
	front.global_position = Vector3(-30.5, 2.25, 96.0 + 12.5)
	front.look_at(Vector3(-30.5, 2.1, 96.0))
	await wait(0.8)
	await shot("2c_cast")
	for m in row:
		m.queue_free()
	front.queue_free()
	p.cam.current = true
	w.hud.visible = true

	# 3. the gym
	w.hud.bigmap.visible = false
	place(p, Vector3(-80, 1.7, 52.5), PI * 0.85, -0.25)
	await wait(0.5)
	p.start_workout()
	await wait(1.5)
	await shot("3_gym")
	p.stop_activity()

	# 4. a fight in town with the bamboo staff
	place(p, Vector3(-63, 1.7, -30), 0.0, -0.2)
	p.equip("staff")
	await wait(0.5)
	var civ = null
	for n in get_nodes_in_group("actors"):
		if n.get("role") == "civ" and not n.dead:
			civ = n
			break
	civ.process_mode = Node.PROCESS_MODE_INHERIT
	civ.global_position = p.global_position + Vector3(0, 0.2, -1.6)
	p.attack()
	await wait(0.3)
	civ.global_position = p.global_position + Vector3(0.2, 0.2, -1.7)
	p.attack_cool = 0.0
	p.attack()
	await wait(0.32)
	await shot("4_staff_fight")

	# 5. driving over the bridge with the partner riding along
	w.heat = 0
	await wait(0.5)
	var car = null
	for c in get_nodes_in_group("cars"):
		if c.driver == null and not c.wrecked and c.model == "convertible":
			car = c
			break
	if car == null:
		for c in get_nodes_in_group("cars"):
			if c.driver == null and not c.wrecked:
				car = c
				break
	car.global_position = Vector3(175, 1.9, -20)
	car.rotation = Vector3(0, -PI * 0.5, 0)
	car.linear_velocity = Vector3.ZERO
	await wait(0.2)
	p.global_position = car.global_position + Vector3(0, 0.5, 2.5)
	await wait(0.1)
	p.controls_locked = false
	w.player_vehicle_key()
	w.partner.global_position = car.global_position + Vector3(0, 0.5, -2.5)
	await wait(1.0)
	p.cam_yaw = -PI * 0.5 + 0.5
	p.cam_pitch = -0.2
	Input.action_press("move_forward")
	await wait(3.0)
	await shot("5_bridge_drive")
	# 5b. the two of them through the windscreen
	var hood := Camera3D.new()
	p.in_car.add_child(hood)
	hood.fov = 40.0
	hood.position = Vector3(1.3, 1.9, -4.2)
	hood.look_at(p.in_car.global_position + Vector3.UP * 1.2)
	hood.current = true
	w.hud.visible = false
	await wait(0.3)
	await shot("5b_drivers")
	hood.queue_free()
	p.cam.current = true
	w.hud.visible = true
	Input.action_release("move_forward")
	p.controls_locked = true

	# 6. the map
	Input.action_press("map")
	await wait(0.3)
	await shot("6_map")
	Input.action_release("map")

	# 7. a car on fire after a crash
	p.controls_locked = false
	w.player_vehicle_key()
	p.controls_locked = true
	await wait(0.6)
	var wreck = null
	for c in get_nodes_in_group("cars"):
		if c.driver == null and not c.wrecked and c != car and c.global_position.distance_to(Vector3(0, 0, 0)) < 120.0:
			wreck = c
			break
	place(p, wreck.global_position + Vector3(0, 0.3, 9), 0.0, -0.18)
	await wait(0.3)
	wreck.take_hit(wreck.health + 5.0, wreck.global_position, null)
	await wait(1.6)
	await shot("7_car_fire")

	# 8. the shop counter at the Kwik Stick
	w.heat = 0
	place(p, Vector3(-62, 1.7, -39), 0.0, -0.15)
	await wait(1.0)
	w.hud.open_shop("kwik", false)
	await wait(0.4)
	await shot("8_shop")
	w.hud.close_shop()
	print("DONE")
	quit()
