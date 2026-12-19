extends SceneTree
## Checks the start-up sequence (INSERT COIN -> coin sound -> NEON RACERS splash -> main menu).
##   normal run:           godot -s tests/intro_test.gd                 (add a real window to also save pictures)
##   with the skip flag:   godot -s tests/intro_test.gd -- --skip-intro
## Pictures (only when there is a real window) go to the scratch folder given by the PICTURES environment variable.

var failures := 0
var pictures_dir := OS.get_environment("PICTURES")


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func picture(name: String) -> void:
	if pictures_dir == "" or DisplayServer.get_name() == "headless":
		return
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])
	print("INFO  saved ", name)


func press_key() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.pressed = true
	Input.parse_input_event(e)


func coin_playing() -> bool:
	var sfx := root.get_node("Sfx")
	for p in sfx.players:
		if p.playing and p.stream and p.stream.resource_path.ends_with("coin.wav"):
			return true
	return false


func scene_script() -> String:
	return current_scene.get_script().resource_path.get_file() if current_scene and current_scene.get_script() else "?"


func _run() -> void:
	var game := root.get_node("Game")
	var skip := "--skip-intro" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/boot.tscn")
	await create_timer(0.4).timeout

	if skip:
		await create_timer(1.5).timeout
		check(scene_script() == "main_menu.gd", "--skip-intro goes straight to the main menu (landed on %s)" % scene_script())
		print("DONE, failures: ", failures)
		quit()
		return

	var boot := current_scene
	check(scene_script() == "boot.gd", "a normal launch starts on the boot screen")
	check(boot.phase == 0, "it begins on INSERT COIN")
	check(not boot.logo.visible, "the logo is not showing yet")
	await picture("1_insert_coin")

	# Moving the mouse must not count as a key press.
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(5, 5)
	Input.parse_input_event(move)
	await create_timer(0.3).timeout
	check(boot.phase == 0, "moving the mouse does not start anything")
	check(boot.credits == 0, "CREDIT starts at 00")

	press_key()
	await create_timer(0.15).timeout
	check(boot.phase == 1, "a key press drops the coin")
	check(coin_playing(), "the coin sound is playing")
	await picture("2_coin_dropping")
	await create_timer(0.55).timeout
	check(boot.credits == 1, "CREDIT 01 once the coin has landed")
	await picture("3_credit_01")
	# A second key press while the coin moment plays must not play the coin again or skip ahead.
	press_key()
	await create_timer(0.1).timeout
	check(boot.phase == 1, "extra key presses during the coin moment are ignored")

	var waited := 0
	while boot.phase != 2 and waited < 600:
		await process_frame
		waited += 1
	check(boot.phase == 2 and boot.logo.visible, "then the splash screen with the logo")
	# Pressing right as the splash appears must not skip it.
	press_key()
	await process_frame
	await process_frame
	check(boot.phase == 2 and boot.phase_time < 0.3, "a press in the first 0.3 s of the splash is ignored (it was %.2f s in)" % boot.phase_time)
	await create_timer(0.6).timeout
	await picture("4_splash_first_letters")
	await create_timer(1.1).timeout
	await picture("5_splash_all_lit")
	await create_timer(0.5).timeout
	await picture("6_splash_light_streak")
	await create_timer(1.3).timeout
	await picture("7_splash_hold")

	# Skip by pressing a key now (any key, joypad button or click works).
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await process_frame
	await process_frame
	check(not is_instance_valid(boot) or boot.phase == 3, "a click skips the splash (fade out starts)")
	await create_timer(1.2).timeout
	check(scene_script() == "main_menu.gd", "and the main menu opens (landed on %s)" % scene_script())
	check(game.menu_music_fade == 0.0, "the menu used up the music fade-in request")
	var music := root.get_node("Music")
	check(music.player.playing and music.mode == "menu", "the menu music is playing")
	await create_timer(1.0).timeout
	await picture("8_main_menu")

	# Coming back to the menu later (from a race, say) goes straight to the menu, no intro.
	game.goto("settings")
	await create_timer(0.5).timeout
	game.goto("main_menu")
	await create_timer(0.8).timeout
	check(scene_script() == "main_menu.gd", "returning to the menu later does not replay the intro")
	print("DONE, failures: ", failures)
	quit()
