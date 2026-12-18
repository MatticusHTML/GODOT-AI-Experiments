extends SceneTree
# Checks trail lights, the NPC slider and Free Drive.

var failures := 0
var settings: Node
var game: Node
var scene: Node


func _initialize() -> void:
	seed(3)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame
		await physics_frame


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func scene_is(script_file: String) -> bool:
	return current_scene != null and current_scene.get_script().resource_path.ends_with(script_file)


func press(text: String) -> bool:
	for b in current_scene.find_children("*", "Button", true, false):
		if b.text == text and not b.is_queued_for_deletion():
			if b.toggle_mode:
				b.button_pressed = true
			else:
				b.pressed.emit()
			await frames(20)
			return true
	return false


func open(path: String) -> void:
	var previous: int = current_scene.get_instance_id() if current_scene else 0
	change_scene_to_file("res://scenes/%s.tscn" % path)
	while current_scene == null or current_scene.get_instance_id() == previous:
		await process_frame
	await frames(5)
	scene = current_scene


func trails_of(car: Node) -> Array:
	return car.get_children().filter(func(n): return n is MeshInstance3D and n.get_script() != null and n.get_script().resource_path.ends_with("trail.gd"))


func hold(action: String, n: int) -> void:
	Input.action_press(action)
	await frames(n)
	Input.action_release(action)


func _run() -> void:
	await frames(5)
	settings = root.get_node("Settings")
	game = root.get_node("Game")
	game.player_car = game.cars[12]

	print("-- settings screen")
	check(settings.trail_mode == 0, "trail lights default to Off")
	check(settings.npc_count == 16, "NPC drivers default to 16")
	await open("settings")
	var slider: HSlider = scene.find_child("NpcSlider", true, false)
	check(slider != null, "NPC slider is on the settings screen")
	check(slider.min_value == 0 and slider.max_value == 23 and slider.step == 1, "slider goes 0 to 23 in whole numbers")
	check(slider.value == 16, "slider starts at 16")
	slider.value = 23
	check(settings.npc_count == 23, "dragging the slider changes the setting")
	check(scene.find_children("*", "Label", true, false).any(func(l): return l.text == "23"), "the number is shown next to the slider")
	check(await press("LIGHT"), "LIGHT trail button")
	check(settings.trail_mode == 1, "choosing LIGHT changes the setting")
	check(await press("ON"), "ON trail button")
	check(settings.trail_mode == 2, "choosing ON changes the setting")
	check(await press("SAVE AND BACK"), "SAVE AND BACK")
	settings.trail_mode = 0
	settings.npc_count = 5
	settings.load_settings()
	check(settings.trail_mode == 2, "trail choice survives a save and reload")
	check(settings.npc_count == 23, "NPC count survives a save and reload")

	print("-- trail lights in a race")
	for mode in [0, 1, 2]:
		settings.trail_mode = mode
		game.level = 0
		await open("race")
		var with_trail: int = scene.cars.filter(func(c): return trails_of(c).size() == 1).size()
		if mode == 0:
			check(with_trail == 0, "Off: no car has a trail")
		else:
			check(with_trail == 4, "%s: all four cars have a trail" % ["", "Light", "On"][mode])
			var t: Node = trails_of(scene.player)[0]
			check(t.mode == mode, "  and it is the right kind")
			if mode == 2:
				check(t.color.is_equal_approx(Color(String(scene.player.data.neon))), "  in the car's own neon color")
			scene.autopilot = load("res://scripts/rival_driver.gd").new(scene.player, 0.9)
			await frames(420)
			check(t.used > 3 and t.ribbon.get_surface_count() > 0, "  it draws while driving")
			check(t.used <= 48, "  and stays capped (%d points)" % t.used)

	print("-- free drive from the menu")
	settings.trail_mode = 2
	for count in [0, 16, 23]:
		settings.npc_count = count
		await open("main_menu")
		check(await press("FREE DRIVE"), "FREE DRIVE button (%d NPCs)" % count)
		check(scene_is("car_select.gd"), "  opens car select")
		game.player_car = game.cars[12]
		check(await press("START ENGINE"), "  START ENGINE")
		check(scene_is("free_drive.gd"), "  lands in Free Drive")
		scene = current_scene
		check(scene.cars.size() == count + 1 and scene.drivers.size() == count, "  with exactly %d NPC drivers" % count)
		var ids := {}
		for car in scene.cars:
			ids[car.data.id] = true
		check(ids.size() == count + 1, "  no duplicates, and nobody took the player's car")
		await frames(240)
		check(scene_is("free_drive.gd") and not scene.has_method("standings"), "  no race, no timer, no results screen")

	print("-- driving and walls")
	settings.npc_count = 0
	await open("free_drive")
	var p: Node = scene.player
	var world: Node = scene.world
	var start: Vector3 = p.position
	await hold("accelerate", 90)
	check(p.position.distance_to(start) > 15.0, "the car drives")
	p.place_at(Vector3(336, 0, -100), PI / 2)
	p.speed = 70.0
	await hold("accelerate", 180)
	check(world.oval_distance(p.position) <= world.OUTER, "can't get through the outer wall")
	p.place_at(Vector3(285, 0, -200), PI / 2)
	p.speed = 70.0
	await hold("accelerate", 180)
	check(world.oval_distance(p.position) < world.INNER, "can't get through the inner wall from the infield")
	p.place_at(Vector3(280, 0, 40), PI / 2)
	p.speed = 30.0
	var furthest := 0.0
	Input.action_press("accelerate")
	for i in 90:
		await frames(1)
		furthest = maxf(furthest, world.oval_distance(p.position))
	Input.action_release("accelerate")
	check(furthest > world.INNER + 4.0, "can drive from the village road onto the oval")
	var house: Rect2 = world.houses[0]
	p.place_at(Vector3(house.position.x - 9.0, 0, house.get_center().y), PI / 2)
	p.speed = 40.0
	var inside := false
	Input.action_press("accelerate")
	for i in 150:
		await frames(1)
		inside = inside or house.has_point(Vector2(p.position.x, p.position.z))
	Input.action_release("accelerate")
	check(not inside, "can't drive through a house")
	p.place_at(Vector3(0, 0, -30), 0.0)
	p.speed = 40.0
	Input.action_press("accelerate")
	await frames(120)
	Input.action_release("accelerate")
	check(Vector2(p.position.x, p.position.z).length() >= world.FOUNTAIN_RADIUS, "can't drive through the frog statue")

	print("-- reset and pause")
	p.place_at(Vector3(250, 0, -150), 1.0)
	Input.action_press("reset_car")
	await frames(4)
	Input.action_release("reset_car")
	var node_at: Vector3 = world.nodes[world.nearest_node(p.position)]
	check(p.position.distance_to(node_at) < 3.0, "R puts the car back on a road")
	var ev := InputEventAction.new()
	ev.action = "pause"
	ev.pressed = true
	Input.parse_input_event(ev)
	await create_timer(0.5, true).timeout
	check(paused, "Esc pauses Free Drive")
	var texts: Array = scene.menu.find_children("*", "Button", true, false).map(func(b): return b.text)
	check(texts == ["RESUME", "RESET CAR", "CONTROLS", "MAIN MENU"], "pause menu has Resume / Reset car / Controls / Main menu")
	check(await press("RESET CAR"), "RESET CAR button")
	check(not paused, "  resets and unpauses")
	Input.parse_input_event(ev)
	await create_timer(0.5, true).timeout
	check(await press("MAIN MENU"), "MAIN MENU button")
	check(scene_is("main_menu.gd") and not paused, "  back at the main menu")

	print("-- races are still races")
	check(await press("START"), "START button")
	check(await press("START ENGINE"), "START ENGINE")
	check(scene_is("race.gd"), "START still goes to race 1 after playing Free Drive")

	print("DONE, failures: ", failures)
	quit()
