extends SceneTree
# Checks the whole Final Boss feature, headless.

var failures := 0
var game: Node
var scene: Node


func _initialize() -> void:
	seed(8)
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


func wait_for_new(previous: int) -> void:
	while current_scene == null or current_scene.get_instance_id() == previous:
		await process_frame
	await frames(5)
	scene = current_scene


func open(path: String) -> void:
	var previous: int = current_scene.get_instance_id() if current_scene else 0
	change_scene_to_file("res://scenes/%s.tscn" % path)
	await wait_for_new(previous)


# Presses a button and waits for the scene it leads to.
func press_to_scene(text: String) -> bool:
	for b in current_scene.find_children("*", "Button", true, false):
		if b.text == text and not b.is_queued_for_deletion():
			var previous: int = current_scene.get_instance_id()
			b.pressed.emit()
			await wait_for_new(previous)
			return true
	return false


func challenger() -> Node:
	for b in current_scene.find_children("*", "Button", true, false):
		if b.text == "FINAL CHALLENGER!":
			return b
	return null


func accept() -> void:
	var e := InputEventAction.new()
	e.action = "ui_accept"
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()


# Finish the current race quickly: put the player just short of the line.
func finish_race(win: bool) -> void:
	while scene.state == 0:
		await physics_frame
	if win:
		scene.player.place(scene.track, scene.track.finish_index - 12, 0.0)
		scene.player.speed = 60.0
	else:
		for i in range(1, scene.cars.size()):
			scene.cars[i].place(scene.track, scene.track.finish_index - 12, -3.0)
			scene.cars[i].speed = 60.0
		scene.player.place(scene.track, scene.track.finish_index - 400, 0.0)
	scene.autopilot = load("res://scripts/rival_driver.gd").new(scene.player, 0.9 if win else 0.2)
	var n := 0
	while scene.state != 2 and n < 60 * 120:
		await physics_frame
		n += 1
	await frames(3)


func race_boss_with(car_index: int, skill: float) -> void:
	game.player_car = game.cars[car_index]
	game.boss_race = true
	await open("race")
	scene.autopilot = load("res://scripts/rival_driver.gd").new(scene.player, skill)
	var n := 0
	while not scene.cars.all(func(c): return c.finished) and n < 60 * 400:
		await physics_frame
		n += 1
	var p: Node = scene.cars[0]
	var b: Node = scene.cars[1]
	print("  INFO  %-14s driven at %.2f: %6.1fs   |   Final Boss: %6.1fs   -> %s" % [p.data.driver, skill, p.finish_time, b.finish_time, "player wins" if p.finish_time < b.finish_time else "boss wins"])
	check(p.finished and b.finished, "both cars make it to the finish (nobody gets stuck or falls out)")


func _run() -> void:
	await frames(5)
	game = root.get_node("Game")
	var music := root.get_node("Music")
	var settings := root.get_node("Settings")
	game.player_car = game.cars[12]

	print("-- the button only appears after race 3")
	for level in [0, 1]:
		game.level = level
		game.boss_race = false
		await open("race")
		await finish_race(true)
		await create_timer(4.0).timeout
		check(challenger() == null, "no FINAL CHALLENGER after winning race %d" % (level + 1))
	game.level = 2
	await open("race")
	await finish_race(false)
	await create_timer(4.0).timeout
	check(challenger() == null, "no FINAL CHALLENGER after losing race 3")

	game.level = 2
	await open("race")
	await finish_race(true)
	var b := challenger()
	check(b != null, "winning race 3 sets up the button")
	await create_timer(1.5).timeout
	check(b != null and not b.visible, "it is hidden at first")
	await create_timer(2.0).timeout
	check(b != null and b.visible, "it appears after about 3 seconds")
	check(ResourceLoader.exists("res://assets/audio/sfx/challenger.mp3"), "the sting is the supplied sound effect")
	var texts: Array = scene.menu.find_children("*", "Button", true, false).map(func(x): return x.text)
	check(texts.has("CLAIM YOUR TROPHY") and texts.has("MAIN MENU"), "the normal buttons are still there")

	print("-- it is optional")
	check(await press_to_scene("CLAIM YOUR TROPHY"), "CLAIM YOUR TROPHY still works")
	check(scene_is("win_screen.gd"), "trophy screen shows as before")
	await create_timer(3.6).timeout
	check(challenger() != null and challenger().visible, "the button is offered on the trophy screen too")
	check(await press_to_scene("MAIN MENU"), "you can ignore it and go to the main menu")
	check(scene_is("main_menu.gd"), "back at the main menu")

	print("-- the monologue")
	await open("win_screen")
	await create_timer(3.6).timeout
	check(await press_to_scene("FINAL CHALLENGER!"), "clicking it")
	check(scene_is("boss_intro.gd"), "opens the monologue")
	check(game.boss_race, "boss mode is on")
	check(scene.lines.size() == 6 and scene.streams.size() == 6, "six lines, each with its voice recording")
	check(scene.total > 25.0 and scene.total < 50.0, "it runs %.0f seconds" % scene.total)
	await create_timer(3.0).timeout
	check(scene.current_line == 0 and scene.subtitle.text == scene.lines[0], "subtitles follow the voice")
	check(scene.subtitle.visible_ratio > 0.05 and scene.subtitle.visible_ratio < 1.0, "and type out gradually")
	var cam_a: Vector3 = scene.camera.position
	await create_timer(5.0).timeout
	check(scene.camera.position.distance_to(cam_a) > 100.0, "the camera flies over the track")
	accept()
	await frames(5)
	check(scene.done and scene.race_button.visible and not scene.voice.playing, "Enter skips to PRESS START TO RACE")
	settings.race_song = 1
	var previous: int = current_scene.get_instance_id()
	accept()
	await wait_for_new(previous)
	check(scene_is("race.gd"), "Enter again starts the race")

	print("-- the race")
	check(scene.cars.size() == 2, "it is 1 v 1")
	check(scene.cars[0].is_player and scene.cars[0].data.id == game.player_car.id, "you keep the car you chose")
	check(scene.cars[1].data.driver == "Final Boss", "against the Final Boss")
	var plates: Array = scene.cars[1].find_children("*", "Label3D", true, false).map(func(l): return l.text)
	check(plates.has("FINAL BOSS"), "his license plate says FINAL BOSS")
	check(scene.track.def.theme == "citadel" and scene.track.find_child("Throne", true, false) != null, "on the Citadel, throne and all")
	check(music.mode == "boss" and music.player.stream.resource_path.ends_with("boss_race.mp3"), "Grid Sector plays, even with a different favorite song set")
	settings.race_song = -1
	var t: Node = scene.track
	var worst := INF
	for i in range(0, t.count(), 3):
		for j in range(i + 90, t.count(), 3):
			worst = minf(worst, Vector2(t.points[i].x - t.points[j].x, t.points[i].z - t.points[j].z).length())
	check(t.race_length() > 6500.0, "it is the longest track (%.0f m)" % t.race_length())
	check(worst > t.half_width * 2 + 8.0, "the road never crosses itself (closest %.0f m)" % worst)

	print("-- losing")
	await finish_race(false)
	texts = scene.menu.find_children("*", "Button", true, false).map(func(x): return x.text)
	check(texts.has("RETRY RACE") and texts.has("MAIN MENU"), "Retry and Main Menu are offered")
	check(challenger() == null, "no challenger button inside the boss race")
	check(await press_to_scene("RETRY RACE"), "RETRY RACE")
	check(scene_is("race.gd") and scene.cars.size() == 2 and game.boss_race, "goes straight back to the 1 v 1, no monologue")

	print("-- winning")
	await finish_race(true)
	check(game.boss_time > 0.0, "your time is recorded")
	check(await press_to_scene("CLAIM YOUR GLORY"), "CLAIM YOUR GLORY")
	check(scene_is("boss_victory.gd"), "opens the big ending")
	await create_timer(6.2).timeout
	check(scene.menu_button.modulate.a > 0.9, "everything has faded in after six seconds")
	check(scene._stats_text().contains("FINAL BOSS"), "your times are on it")
	check(await press_to_scene("MAIN MENU"), "MAIN MENU")
	check(scene_is("main_menu.gd") and not game.boss_race, "back at the menu, boss mode off")

	print("-- he stays out of the normal game")
	check(game.cars.size() == 24 and not game.cars.any(func(c): return c.id == "final_boss"), "not in car select or the roster")
	settings.npc_count = 23
	await open("free_drive")
	check(not scene.cars.any(func(c): return c.data.id == "final_boss"), "not in Free Drive")
	settings.npc_count = 12

	print("-- The Pallbearer loads and drives")
	game.boss_race = true
	await open("race")
	var car: Node = scene.cars[1]
	check(game.boss().car.car == "The Pallbearer", "his car is The Pallbearer")
	check(not ResourceLoader.exists("res://scripts/spinner.gd") and not ResourceLoader.exists("res://assets/shaders/tentacle.gdshader"), "the other three designs are out of the game")
	var driver = load("res://scripts/rival_driver.gd").new(car, 0.9)
	scene.set_physics_process(false)
	for n in 480:
		await physics_frame
		driver.drive(1.0 / 60.0, scene.track)
		car.step(1.0 / 60.0, scene.track)
	check(car.distance > 250.0, "it drives (%.0f m in 8 seconds)" % car.distance)

	print("-- which lines he says")
	for who in [12, 0, 5, 20]:
		game.player_car = game.cars[who]
		var dan: bool = game.player_car.id == "kaeru"
		var tail := "" if dan else "_other"
		var label: String = "%s gets the %s version" % [game.player_car.driver, "Dan" if dan else "general"]
		game.boss_race = true
		await open("boss_intro")
		var files: Array = scene.streams.map(func(s): return s.resource_path.get_file())
		check(files == ["line_1.ogg", "line_2.ogg", "line_3.ogg", "line_4.ogg", "line_5%s.ogg" % tail, "line_6%s.ogg" % tail], label + ": monologue voice")
		check(scene.lines[4] == game.boss().voice["line_5" + tail] and scene.lines[5] == game.boss().voice["line_6" + tail], label + ": subtitles match the voice")
		await open("race")
		await finish_race(false)
		var taunts: Array = scene.menu.root.get_children().filter(func(n): return n is AudioStreamPlayer)
		check(taunts.size() == 1 and taunts[0].stream.resource_path.get_file() == "lose%s.ogg" % tail, label + ": losing line")
		check(await press_to_scene("RETRY RACE") and scene_is("race.gd"), label + ": retry skips the speech")
		await finish_race(true)
		check(await press_to_scene("CLAIM YOUR GLORY") and scene_is("boss_victory.gd"), label + ": winning")
		check(scene.voice.stream.resource_path.get_file() == "defeat%s.ogg" % tail, label + ": defeated line")
		var words: Array = scene.find_children("*", "Label", true, false).filter(func(l): return l.text.begins_with("THREE WORLDS"))
		check(words.size() == 1 and words[0].text.contains("FROGS") == dan, label + ": ending text")

	print("-- how fast he is (average of 3 races each, a very good driver in each car)")
	var boss_times: Array[float] = []
	for entry in [[12, "fast car"], [0, "mid car "], [7, "slow car"]]:
		var mine := 0.0
		var his := 0.0
		var wins := 0
		var everyone_finished := true
		for n in 3:
			seed(200 + n)
			game.player_car = game.cars[entry[0]]
			game.boss_race = true
			await open("race")
			scene.autopilot = load("res://scripts/rival_driver.gd").new(scene.player, 0.99)
			scene.autopilot.skill = 0.99
			var frames_run := 0
			while not scene.cars.all(func(c): return c.finished) and frames_run < 60 * 400:
				await physics_frame
				frames_run += 1
			everyone_finished = everyone_finished and scene.cars.all(func(c): return c.finished)
			mine += scene.cars[0].finish_time / 3.0
			his += scene.cars[1].finish_time / 3.0
			wins += 1 if scene.cars[0].finish_time < scene.cars[1].finish_time else 0
		boss_times.append(his)
		print("  INFO  %s (%-13s)  driver %6.1fs  |  Final Boss %6.1fs  |  driver won %d of 3" % [entry[1], game.player_car.driver, mine, his, wins])
		check(everyone_finished, entry[1].strip_edges() + ": both cars always finish")

	print("DONE, failures: ", failures)
	quit()
