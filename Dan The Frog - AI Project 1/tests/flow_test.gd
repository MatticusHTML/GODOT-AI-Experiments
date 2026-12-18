extends SceneTree
# End-to-end test: clicks through the real game and saves screenshots.

var out := "C:/Users/Matthew/AppData/Local/Temp/claude/s/516599926442/scratchpad/shots/"
var failures := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out + shot_name + ".png")


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func scene_is(script_file: String) -> bool:
	return current_scene != null and current_scene.get_script().resource_path.ends_with(script_file)


func press(text: String) -> bool:
	for b in current_scene.find_children("*", "Button", true, false):
		if b.text == text and not b.is_queued_for_deletion():
			b.pressed.emit()
			await frames(20)
			return true
	return false


func race_until_over(skill: float, shot_name := "") -> void:
	var race := current_scene
	race.autopilot = load("res://scripts/rival_driver.gd").new(race.player, skill)
	var n := 0
	while race.state != 2 and n < 60 * 400:
		await physics_frame
		n += 1
		if shot_name != "" and n == 60 * 16:
			await shot(shot_name)
	check(race.state == 2, "race %d reached the results screen" % (root.get_node("Game").level + 1))
	await frames(10)


func _run() -> void:
	await frames(5)
	var game := root.get_node("Game")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await frames(150)
	check(scene_is("main_menu.gd"), "main menu loads")
	check(root.get_node("Music").mode == "menu", "menu music is selected")
	await shot("01_menu")

	check(await press("START"), "START button")
	check(scene_is("car_select.gd"), "car select opens")
	game.player_car = game.cars[12]
	change_scene_to_file("res://scenes/car_select.tscn")
	await frames(40)
	await shot("02_car_select")

	check(await press("START ENGINE"), "START ENGINE button")
	check(scene_is("race.gd"), "race 1 starts")
	check(current_scene.cars.size() == 4, "4 cars in the race")
	var ids: Array = current_scene.cars.map(func(c): return c.data.id)
	check(ids.count(game.player_car.id) == 1, "no rival uses the player's car")
	check(root.get_node("Music").mode == "race", "race music is selected")
	await frames(75)
	await shot("03_countdown")

	# Pause and resume with the real input action.
	var ev := InputEventAction.new()
	ev.action = "pause"
	ev.pressed = true
	Input.parse_input_event(ev)
	await create_timer(0.5, true).timeout
	check(paused, "Esc pauses the game")
	await shot("04_pause")
	for b in current_scene.find_children("*", "Button", true, false):
		if b.text == "RESUME":
			b.pressed.emit()
	await frames(10)
	check(not paused, "Resume unpauses")

	# Lose on purpose by driving very slowly.
	await race_until_over(0.5)
	check(game.level == 0, "losing keeps you on race 1")
	await shot("05_lost")
	check(await press("RETRY RACE"), "RETRY RACE button after a loss")
	check(scene_is("race.gd") and game.level == 0, "retry reloads race 1")

	for lvl in 3:
		await race_until_over(0.99, "06_race%d" % (lvl + 1))
		check(current_scene.standings()[0].is_player, "won race %d" % (lvl + 1))
		if lvl == 0:
			await shot("07_won")
		if lvl < 2:
			check(await press("NEXT RACE"), "NEXT RACE button")
			check(game.level == lvl + 1, "advanced to race %d" % (lvl + 2))
		else:
			check(await press("CLAIM YOUR TROPHY"), "CLAIM YOUR TROPHY button")

	check(scene_is("win_screen.gd"), "win-the-game screen shows")
	await frames(60)
	await shot("08_trophy")
	check(await press("MAIN MENU"), "MAIN MENU button")
	check(scene_is("main_menu.gd"), "back at main menu")

	check(await press("SETTINGS"), "SETTINGS button")
	check(scene_is("settings_menu.gd"), "settings opens")
	await shot("09_settings")
	var music := root.get_node("Music")
	check(await press("PREVIEW"), "PREVIEW button")
	check(music.mode == "preview" and music.player.playing, "preview plays a song")
	check(await press("STOP"), "STOP button")
	check(music.mode == "menu", "stopping the preview brings menu music back")
	check(await press("New Jack Neon"), "choose a favorite race song (signal)")
	var settings := root.get_node("Settings")
	for b in current_scene.find_children("*", "Button", true, false):
		if b.text == "New Jack Neon":
			b.button_pressed = true
	await frames(5)
	check(settings.race_song == 1, "favorite race song is stored")
	var cfg := ConfigFile.new()
	check(cfg.load("user://settings.cfg") == OK and cfg.get_value("music", "race_song") == 1, "favorite is saved to user://settings.cfg")
	music.play_race()
	check(music.player.stream.resource_path.ends_with("race_2.ogg"), "race music uses the favorite")

	print("DONE, failures: ", failures)
	quit()
