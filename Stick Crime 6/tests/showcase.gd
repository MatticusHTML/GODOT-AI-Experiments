extends SceneTree
## Plays one short, scripted scene of the game for the progress report ("The Project So Far.bat").
## Run with Godot's movie writer to get a video of it:
##   godot --path <copy> --write-movie out.avi --fixed-fps 30 -s tests/showcase.gd -- --clip=carhit
## Add --shots=<folder> to also save a picture every half second (and one called <clip>.png at the money shot).
## Clips: menu explore melee guns carhit carhit_slowmo crowd explosion driving cops life talk critters map

const CLIPS := ["menu", "explore", "melee", "guns", "carhit", "carhit_slowmo", "crowd", "explosion", "driving",
	"cops", "life", "talk", "critters", "map"]

var clip := "carhit"
var shots_dir := ""
var w: Node
var p: Node
var cine: Camera3D
var caption: Label
var stat: Label
var _shot_clock := 0.0
var _n := 0
var _watch_car: Node = null


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clip="):
			clip = a.trim_prefix("--clip=")
		elif a.begins_with("--shots="):
			shots_dir = a.trim_prefix("--shots=")
	_run.call_deferred()


func wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _process(delta: float) -> bool:
	if shots_dir != "" and w != null:
		_shot_clock += delta
		if _shot_clock >= 0.5:
			_shot_clock = 0.0
			_n += 1
			_save("%s_%02d" % [clip, _n])
	if stat and is_instance_valid(_watch_car):
		stat.text = "car health  %d / %d" % [int(_watch_car.health), int(_watch_car.max_health)]
	return false


func _save(name: String) -> void:
	if shots_dir == "":
		return
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])


func money_shot() -> void:
	await RenderingServer.frame_post_draw
	_save(clip)


func _overlay(text: String) -> void:
	# the clip starts here: tell the report builder, so it can cut the loading seconds off the front
	if shots_dir != "":
		var f := FileAccess.open("%s/%s.start" % [shots_dir, clip], FileAccess.WRITE)
		f.store_string("%.2f" % (Engine.get_frames_drawn() / 30.0 + 0.15))
		f.close()
	# the partner only gets in the way of the camera, except where she's part of the scene
	if w.get("partner") and not clip in ["explore", "driving"]:
		w.partner.process_mode = Node.PROCESS_MODE_DISABLED
		w.partner.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 50
	w.add_child(layer)
	caption = Label.new()
	caption.text = text
	caption.add_theme_font_size_override("font_size", 26)
	caption.add_theme_color_override("font_color", Color(1, 0.95, 0.7))
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	caption.add_theme_constant_override("outline_size", 8)
	caption.set_anchors_preset(Control.PRESET_TOP_WIDE)
	caption.offset_top = 196
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(caption)
	stat = Label.new()
	stat.add_theme_font_size_override("font_size", 24)
	stat.add_theme_color_override("font_color", Color(0.75, 1.0, 0.75))
	stat.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	stat.add_theme_constant_override("outline_size", 8)
	stat.set_anchors_preset(Control.PRESET_TOP_WIDE)
	stat.offset_top = 232
	stat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(stat)


func track(nodes: Array, secs: float, offset: Vector3, fov := 55.0) -> void:
	## Keep the camera on a group of people (their hips, if they're ragdolls) for `secs` seconds.
	var t := 0.0
	var at := Vector3.ZERO
	var first := true
	while t < secs:
		var sum := Vector3.ZERO
		var cnt := 0
		for n in nodes:
			if is_instance_valid(n):
				sum += n.body.ragdoll_center() if n.body.ragdolling else n.global_position
				cnt += 1
		if cnt > 0:
			var want := sum / cnt + Vector3.UP * 0.5
			at = want if first else at.lerp(want, 0.08)
			first = false
			if cine == null or not cine.current:
				camera(at + offset, at, fov)
			cine.global_position = cine.global_position.lerp(at + offset, 0.06)
			cine.look_at(at)
		await process_frame
		t += 1.0 / 30.0          # the recordings run at a fixed 30 fps


func camera(from: Vector3, at: Vector3, fov := 55.0) -> void:
	if cine == null:
		cine = Camera3D.new()
		cine.far = 1400.0
		w.add_child(cine)
	cine.fov = fov
	cine.global_position = from
	cine.look_at(at)
	cine.current = true


func player_cam() -> void:
	if cine:
		cine.current = false
	p.cam.current = true


func place(at: Vector3, yaw: float, pitch := -0.22) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.facing = yaw
	p.cam_yaw = yaw
	p.cam_pitch = pitch


func civ(at: Vector3, face := 0.0) -> Node:
	## A fresh local who stands still until something happens to them.
	var n = w._make_npc(w._random_look(), "Local", at, "civ")
	n.speaker = "scared_f" if n.look.get("female", false) else "scared_m"
	n.mode = "idle"
	n.timer = 9999.0
	n.facing = face
	return n


func free_car(model := "") -> Node:
	for c in get_nodes_in_group("cars"):
		if c.driver == null and not c.wrecked and (model == "" or c.model == model):
			return c
	return null


func drive(car: Node, at: Vector3, yaw: float, speed: float) -> void:
	## Put Dusty behind the wheel of `car`, rolling at `speed` m/s toward `yaw`.
	car.global_position = at
	car.rotation = Vector3(0, yaw, 0)
	car.linear_velocity = Vector3.ZERO
	await frames(2)
	p.global_position = at + Vector3(0, 0.5, 0)
	p.controls_locked = false
	w.player_vehicle_key()
	car.linear_velocity = -car.global_basis.z * speed
	car._prev_vel = car.linear_velocity
	p.cam_yaw = yaw
	p.cam_pitch = -0.2


func clear_area(center: Vector3, r: float) -> void:
	## Move the random locals and parked cars out of the shot.
	for n in get_nodes_in_group("actors"):
		if n == p or n == w.partner or n.get("role") == "cast":
			continue
		if n.global_position.distance_to(center) < r:
			n.global_position += Vector3(0, 0, 60)
	for c in get_nodes_in_group("cars"):
		if c.driver == null and c.global_position.distance_to(center) < r:
			c.global_position += Vector3(0, 0, 70)


func _run() -> void:
	if clip == "menu":
		change_scene_to_file("res://scenes/main_menu.tscn")
		await wait(1.0)
		w = current_scene
		await wait(1.5)
		await money_shot()
		await wait(2.5)
		quit()
		return
	change_scene_to_file("res://scenes/world.tscn")
	await wait(0.2)
	w = current_scene
	p = w.player
	p.controls_locked = true
	w.hud.set_process(true)
	w.hud.queue_hints([] as Array[String])
	await wait(1.6)
	if not has_method("_clip_" + clip):
		print("FAIL  no clip ", clip)
		quit(1)
		return
	await call("_clip_" + clip)
	print("DONE ", clip)
	quit()


# ------------------------------------------------------------------ the clips

func _clip_explore() -> void:
	_overlay("Exploring Mango Key: run, jump, your partner tags along")
	place(Vector3(-60, 1.7, 98), -PI * 0.5, -0.15)
	w.partner.global_position = Vector3(-62, 1.7, 100)
	await wait(0.5)
	p.controls_locked = false
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for k in 70:
		p.cam_yaw = lerp_angle(p.cam_yaw, -PI * 0.5 + sin(k * 0.05) * 0.5, 0.05)
		if k == 30 or k == 52:
			Input.action_press("jump")
		if k == 31 or k == 53:
			Input.action_release("jump")
		await wait(1.0 / 15.0)
		if k == 45:
			await money_shot()
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await wait(1.0)


func _clip_melee() -> void:
	_overlay("Melee: fists, bamboo staff, sword (with motion-captured swings)")
	place(Vector3(-63, 1.7, -28), 0.0, -0.2)
	clear_area(p.global_position, 14.0)
	await wait(0.3)
	var foe = civ(p.global_position + Vector3(0, 0.2, -1.7), PI)
	foe.brave = true
	camera(p.global_position + Vector3(4.2, 1.8, -1.0), p.global_position + Vector3(0, 1.0, -0.9), 50.0)
	for weapon in ["fists", "staff", "sword"]:
		p.give_weapon(weapon)
		p.equip(weapon)
		for k in 3:
			if foe.dead:
				break
			if not foe.body.ragdolling:
				foe.global_position = p.global_position + Vector3(0.1, 0.0, -1.6)
			p.facing = 0.0
			p.attack_cool = 0.0
			p.attack()
			await wait(0.55)
			if weapon == "staff" and k == 1:
				await money_shot()
	await wait(2.0)


func _clip_guns() -> void:
	_overlay("Guns: pistol, SMG, shotgun. Shoot a car and it sparks, dents and smokes")
	place(Vector3(-40, 1.7, -28), 0.0, -0.12)
	clear_area(p.global_position, 20.0)
	var car = free_car()
	car.global_position = p.global_position + Vector3(0, 0.3, -9)
	car.rotation = Vector3(0, PI * 0.5, 0)
	_watch_car = car
	await wait(0.5)
	camera(p.global_position + Vector3(3.5, 2.0, 3.0), p.global_position + Vector3(-0.5, 1.0, -6), 55.0)
	for g in ["pistol", "smg", "shotgun"]:
		p.give_weapon(g, 60)
		p.equip(g)
		p.aiming = true
		p.aim_point = car.global_position + Vector3(randf_range(-1, 1), 0.9, 0)
		for k in (4 if g != "smg" else 9):
			p.aiming = true
			p.aim_point = car.global_position + Vector3(randf_range(-1.5, 1.5), 0.9, 0)
			p.attack_cool = 0.0
			p.attack()
			await wait(0.18 if g == "smg" else 0.35)
			p.body.aiming = true
		if g == "smg":
			await money_shot()
	p.aiming = false
	await wait(1.5)


func _carhit(slow: bool) -> void:
	# Three locals standing on the highway, Dusty coming at them at about 75 km/h.
	var spot := Vector3(-20, 1.7, -20.5)
	clear_area(spot, 60.0)
	place(Vector3(-80, 1.7, -14), -PI * 0.5)
	var people := []
	for k in 3:
		people.append(civ(spot + Vector3(k * 0.9 - 0.9, 0.2, (k - 1) * 1.3), -PI * 0.5 + randf_range(-0.6, 0.6)))
	var car = free_car("sedan")
	if car == null:
		car = free_car()
	_watch_car = car
	await drive(car, Vector3(-68, 1.9, -20.5), -PI * 0.5, 21.0)
	Input.action_press("move_forward")
	if slow:
		camera(spot + Vector3(3.5, 1.4, 6.0), spot + Vector3(-1.0, 1.1, 0), 50.0)
	else:
		camera(spot + Vector3(6.0, 2.2, 10.0), spot + Vector3(-6.0, 0.8, 0), 55.0)
	for k in 300:
		await physics_frame
		for n in people:
			if not n.body.ragdolling:
				n.move_wish = Vector3.ZERO
		if car.global_position.x > spot.x - (7.0 if slow else 3.0):
			break
	if slow:
		Engine.time_scale = 0.2
	# follow the bodies through the air and as they land; whoever lives gets back up
	await track(people, 0.25, Vector3(2.5, 1.2, 5.0) if slow else Vector3(4.0, 2.0, 8.0), 50.0)
	await money_shot()
	await track(people, 3.5 if slow else 0.6, Vector3(2.5, 1.2, 5.0) if slow else Vector3(4.0, 2.0, 8.0), 50.0)
	Engine.time_scale = 1.0
	Input.action_release("move_forward")
	p.in_car.handbrake = true
	await track(people, 4.5, Vector3(4.5, 2.4, 7.5), 50.0)


func _clip_carhit() -> void:
	_overlay("Hit someone and they go full ragdoll. The car keeps going and barely gets a scratch")
	await _carhit(false)


func _clip_carhit_slowmo() -> void:
	_overlay("Same hit in slow motion: every limb is its own physics body")
	await _carhit(true)


func _clip_crowd() -> void:
	_overlay("Through a crowd of eight. Watch the car health: it doesn't blow up any more")
	var spot := Vector3(10, 1.7, -20)
	clear_area(spot, 60.0)
	place(Vector3(-60, 1.7, -14), -PI * 0.5)
	var people := []
	for k in 8:
		people.append(civ(spot + Vector3(k * 3.5 - 6.0, 0.2, randf_range(-2.5, 2.5)), randf() * TAU))
	var car = free_car("pickup")
	if car == null:
		car = free_car()
	_watch_car = car
	await drive(car, Vector3(-45, 1.9, -20), -PI * 0.5, 19.0)
	Input.action_press("move_forward")
	for k in 330:
		await physics_frame
		for n in people:
			if not n.body.ragdolling and not n.dead:
				n.mode = "cower"
				n.timer = 99.0
		if k == 120:
			await money_shot()
	Input.action_release("move_forward")
	await wait(0.6)


func _clip_explosion() -> void:
	_overlay("Blow up a car and anyone close gets thrown")
	var spot := Vector3(-30, 1.7, 10)
	clear_area(spot, 40.0)
	place(spot + Vector3(0, 0, 16), PI)
	var car = free_car()
	car.global_position = spot + Vector3(0, 0.3, 0)
	car.rotation = Vector3(0, 0.4, 0)
	_watch_car = car
	for k in 4:
		var a := k * TAU / 4.0 + 0.3
		civ(spot + Vector3(cos(a) * 3.2, 0.2, sin(a) * 3.2), randf() * TAU)
	camera(spot + Vector3(10.0, 3.5, 12.0), spot + Vector3(0, 1.5, 0), 60.0)
	await wait(1.2)
	car.take_hit(car.health + 5.0, car.global_position, null)
	await wait(0.35)
	await money_shot()
	await wait(4.5)


func _clip_driving() -> void:
	_overlay("Driving: five cars, crash damage, your partner rides shotgun")
	var car = free_car("convertible")
	if car == null:
		car = free_car()
	_watch_car = car
	await drive(car, Vector3(175, 1.9, -20), -PI * 0.5, 14.0)
	w.partner.global_position = car.global_position + Vector3(0, 0.5, -2.5)
	Input.action_press("move_forward")
	await wait(3.5)
	await money_shot()
	await wait(2.0)
	Input.action_press("move_left")
	await wait(0.5)
	Input.action_release("move_left")
	await wait(1.5)
	Input.action_release("move_forward")


func _clip_cops() -> void:
	_overlay("Heat: cause trouble and the Sheriff's deputies come for you")
	place(Vector3(-63, 1.7, -28), 0.0, -0.3)
	await wait(0.3)
	w.add_heat(4, "showcase")
	camera(p.global_position + Vector3(6, 4, 9), p.global_position + Vector3(0, 1, -4), 60.0)
	await wait(4.0)
	await money_shot()
	player_cam()
	p.cam_yaw = PI * 0.75
	await wait(4.0)


func _clip_life() -> void:
	_overlay("Gym (get stronger), shops, beach towels (heal), food and drink bars")
	place(Vector3(-80, 1.7, 52.5), PI * 0.85, -0.25)
	await wait(0.5)
	p.start_workout()
	await wait(3.0)
	p.stop_activity()
	place(Vector3(-62, 1.7, -39), 0.0, -0.15)
	await wait(0.6)
	w.hud.open_shop("kwik", false)
	await wait(1.6)
	await money_shot()
	w.hud.close_shop()
	place(Vector3(-40, 1.7, 104), PI, -0.3)
	await wait(0.4)
	p.lie_down()
	camera(p.global_position + Vector3(2.5, 1.8, 3.0), p.global_position + Vector3(0, 0.3, 0), 50.0)
	await wait(3.0)


func _clip_talk() -> void:
	_overlay("Talking: 84 voiced lines across 16 voices, with subtitles")
	var deb = w.cast_node("deb")
	place(deb.global_position + Vector3(0, 0, 2.4), 0.0, -0.1)
	await wait(0.4)
	camera(deb.global_position + Vector3(3.4, 1.6, 1.3), deb.global_position + Vector3(0, 1.3, 1.2), 50.0)
	root.get_node("Talk").say("deb", "chat", deb, true)
	deb.body.talking = true
	await wait(2.5)
	await money_shot()
	await wait(1.5)
	deb.body.talking = false
	root.get_node("Talk").say("dusty", "broke", null, true)
	await wait(3.0)


func _clip_critters() -> void:
	_overlay("Wildlife: crabs, flamingos, iguanas, pelicans, dolphins and a very territorial gator")
	place(Vector3(470, 1.7, 0), PI * 0.5)
	camera(Vector3(512, 7.0, 17), Vector3(505, 0.5, 0), 50.0)
	await wait(3.0)
	await money_shot()
	camera(Vector3(-345, 4.0, 52), Vector3(-360, 1.5, 40), 55.0)
	await wait(3.0)


func _clip_map() -> void:
	_overlay("Four islands joined by the Overseas Highway. M opens the map")
	place(Vector3(62, 1.7, 40), PI)
	await wait(0.5)
	Input.action_press("map")
	await wait(1.5)
	await money_shot()
	await wait(1.5)
	Input.action_release("map")
