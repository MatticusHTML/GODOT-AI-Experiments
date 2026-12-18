extends SceneTree
# Checks: NPC default, trail preview, controls screen, boost effects, Final Boss boost.

var failures := 0
var game: Node
var settings: Node
var scene: Node
var controls: GDScript


func _initialize() -> void:
	seed(12)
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


func open(path: String) -> void:
	var previous: int = current_scene.get_instance_id() if current_scene else 0
	change_scene_to_file("res://scenes/%s.tscn" % path)
	while current_scene == null or current_scene.get_instance_id() == previous:
		await process_frame
	await frames(8)
	scene = current_scene


func button(text: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if b.text == text and not b.is_queued_for_deletion() and b.is_visible_in_tree():
			return b
	return null


func send_action(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await frames(4)
	e = InputEventAction.new()
	e.action = action
	e.pressed = false
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await frames(4)


func pad(index: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = index
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frames(5)


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frames(5)


func no_text_anywhere(node: Node, fragment: String) -> bool:
	if node is Label and String(node.text).contains(fragment):
		return false
	for child in node.get_children():
		if not no_text_anywhere(child, fragment):
			return false
	return true


func find_script(node: Node, file: String) -> Node:
	for child in node.find_children("*", "", true, false):
		if child.get_script() != null and child.get_script().resource_path.ends_with(file):
			return child
	return null


func _run() -> void:
	await frames(5)
	game = root.get_node("Game")
	settings = root.get_node("Settings")
	controls = load("res://scripts/controls_screen.gd")
	game.player_car = game.cars[12]

	print("-- NPC default")
	check(settings.npc_count == 16, "a fresh game starts with 16 NPC drivers")
	for case in [[12, false, 16, "an old save still on 12 moves to 16"], [23, false, 23, "a save the player set to 23 is left alone"], [12, true, 12, "12 chosen on purpose after the update stays 12"]]:
		var cfg := ConfigFile.new()
		cfg.set_value("free_drive", "npc_count", case[0])
		if case[1]:
			cfg.set_value("free_drive", "npc_default", 16)
		cfg.save("user://settings.cfg")
		settings.load_settings()
		check(settings.npc_count == case[2], case[3])
	DirAccess.remove_absolute("user://settings.cfg")
	settings.npc_count = 16
	settings.trail_mode = 0

	print("-- trail lights preview")
	await open("settings")
	var preview: Node = scene.trail_preview
	check(preview != null and preview.is_inside_tree(), "the preview is on the settings screen")
	check(preview.mode == 0 and preview.trail == null, "Off shows no trail")
	button("LIGHT").button_pressed = true
	await frames(90)
	check(preview.mode == 1 and preview.trail != null and preview.trail.mode == 1, "Light shows the tail light streaks")
	check(preview.trail.used > 3, "  drawn by the real trail code")
	button("ON").button_pressed = true
	await frames(90)
	check(preview.mode == 2 and preview.trail.mode == 2, "On shows the ribbon, instantly")
	for b in scene.find_children("*", "Button", true, false):
		if b.text == "OFF":
			b.grab_focus()
	await frames(3)
	check(preview.mode == 0 and settings.trail_mode == 2, "moving onto an option previews it without choosing it")
	button("SAVE AND BACK").grab_focus()
	await frames(3)
	check(preview.mode == 2, "moving off goes back to the chosen one")
	await open("main_menu")
	check(not is_instance_valid(preview), "the preview is freed when you leave settings")

	print("-- controls screen")
	check(controls.keys_for(["accelerate"]) == ["W", "UP"], "accelerate: W, Up")
	check(controls.keys_for(["brake"]) == ["S", "DOWN"], "brake / reverse: S, Down")
	check(controls.keys_for(["steer_left", "steer_right"]) == ["A", "LEFT", "D", "RIGHT"], "steer: A, Left, D, Right")
	check(controls.keys_for(["nitro"]) == ["SPACE", "SHIFT"], "boost: Space, Shift")
	check(controls.keys_for(["reset_car"]) == ["R"], "reset: R")
	check(controls.keys_for(["pause"]) == ["ESC"], "pause: Esc")
	check(controls.keys_for(["ui_accept"]).has("ENTER"), "confirm: Enter")
	check(controls.pad_for(["accelerate"]) == ["RT"], "controller accelerate: RT")
	check(controls.pad_for(["brake"]) == ["LT"], "controller brake: LT")
	check(controls.pad_for(["steer_left", "steer_right"]) == ["LEFT STICK"], "controller steer: left stick")
	check(controls.pad_for(["nitro"]) == ["A"], "controller boost: A")
	check(controls.pad_for(["reset_car"]) == ["Y"], "controller reset: Y")
	check(controls.pad_for(["pause"]) == ["START"], "controller pause: Start")
	check(controls.pad_for(["ui_accept"]) == ["A"], "controller confirm: A")
	check(controls.pad_for(["ui_cancel"]) == ["B"], "controller back: B")
	for pair in [[KEY_W, "accelerate"], [KEY_S, "brake"], [KEY_A, "steer_left"], [KEY_D, "steer_right"], [KEY_SPACE, "nitro"], [KEY_R, "reset_car"]]:
		var e := InputEventKey.new()
		e.physical_keycode = pair[0]
		e.keycode = pair[0]
		e.pressed = true
		check(e.is_action(pair[1]), "  pressing %s really is %s" % [OS.get_keycode_string(pair[0]), pair[1]])

	await key(KEY_SHIFT)
	button("CONTROLS").pressed.emit()
	await frames(8)
	check(controls.is_open(), "CONTROLS on the main menu opens it")
	check(controls.current.tabs[0].button_pressed, "it opens on Keyboard after using the keyboard")
	await key(KEY_ESCAPE)
	check(not controls.is_open() and scene_is("main_menu.gd"), "Esc closes it")

	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	button("CONTROLS").grab_focus()
	await frames(3)
	await pad(JOY_BUTTON_A)
	check(controls.is_open(), "controller A presses menu buttons")
	check(controls.current.tabs[1].button_pressed, "it opens on Controller after using a controller")
	await pad(JOY_BUTTON_B)
	check(not controls.is_open(), "controller B closes it")

	button("CONTROLS").pressed.emit()
	await frames(8)
	controls.current.back_button.pressed.emit()
	await frames(5)
	check(not controls.is_open(), "the Back button closes it")

	await open("settings")
	button("CONTROLS").pressed.emit()
	await frames(8)
	check(controls.is_open(), "it opens from Settings")
	await key(KEY_ESCAPE)
	check(not controls.is_open() and scene_is("settings_menu.gd"), "closing it leaves you in Settings")

	game.boss_race = false
	game.level = 0
	await open("race")
	await send_action("pause")
	check(paused and button("CONTROLS") != null, "it is in the pause menu")
	button("CONTROLS").pressed.emit()
	await frames(8)
	check(controls.is_open(), "it opens while paused")
	await key(KEY_ESCAPE)
	check(not controls.is_open() and paused, "closing it leaves the game paused")
	paused = false

	print("-- boost effects")
	var fx_script: GDScript = load("res://scripts/boost_fx.gd")
	check(fx_script.player_layers == fx_script.SPEED, "the default is Warp")
	await open("race")
	scene.set_physics_process(false)
	var mine: Node = find_script(scene.player, "boost_fx.gd")
	var theirs: Node = find_script(scene.cars[1], "boost_fx.gd")
	check(mine != null and theirs != null, "player and rivals both have boost effects")
	check(not mine.flames.visible, "nothing shows while not boosting")
	scene.player.boosting = true
	scene.cars[1].boosting = true
	await frames(25)
	check(mine.overlay.visible and scene.player.fov_kick > 3.0, "your boost: speed lines and the zoom kick")
	check(not mine.flames.visible, "  and none of the other styles (no flames)")
	check(theirs.flames.visible and theirs.overlay == null, "a rival's boost: flames only")
	scene.player.boosting = false
	scene.cars[1].boosting = false
	await frames(70)
	check(not mine.flames.visible and not mine.overlay.visible and scene.player.fov_kick < 0.1, "it all switches off afterwards")
	check(find_script(scene, "boss_rumble.gd") == null and find_script(scene, "boss_stun.gd") == null, "no boss camera rumble or stun in a normal race")

	print("-- the effect switcher")
	await open("free_drive")
	check(find_script(scene, "boost_lab.gd") == null, "normal Free Drive has no effect switcher")
	await open("main_menu")
	await frames(30)
	check(scene_is("main_menu.gd") and not game.boost_lab, "a normal launch does not open it")
	game.boost_lab = true
	await open("free_drive")
	check(find_script(scene, "boost_lab.gd") != null, "with the flag, it is there")
	var expected := [fx_script.FLAMES, fx_script.SPEED, fx_script.SHOCK, fx_script.GHOSTS, fx_script.FLAMES | fx_script.SPEED | fx_script.SHOCK]
	for n in 5:
		await key((KEY_1 + n) as Key)
		check(fx_script.player_layers == expected[n], "  key %d switches to option %d" % [n + 1, n + 1])
	await open("main_menu")
	check(not game.boost_lab and fx_script.player_layers == fx_script.DEFAULT_LAYERS, "leaving puts everything back")

	print("-- the Final Boss's boost")
	game.boss_race = true
	await open("race")
	var boss: Node = scene.cars[1]
	var track_defs = load("res://scripts/track_defs.gd")
	check(is_equal_approx(boss.boost_share, track_defs.BOSS_BOOST_SHARE) and is_equal_approx(boss.boost_share, 1.0), "he gets the SAME boost as you (BOSS_BOOST_SHARE = 1.0)")
	check(is_equal_approx(scene.player.boost_share, 1.0), "you keep all of yours")
	check(find_script(scene, "boss_rumble.gd") != null, "his camera rumble is set up")
	check(find_script(scene, "boss_stun.gd") != null, "his stun move is set up")
	check(no_text_anywhere(scene, "BOSS BOOST"), "the BOSS BOOST! warning text is gone")
	check(ResourceLoader.exists("res://assets/audio/sfx/boss_boost.ogg"), "his roar is in the game")
	scene.autopilot = load("res://scripts/rival_driver.gd").new(scene.player, 0.99)
	var most := 0.0
	var bursts := 0
	var was := false
	var boosting_frames := 0
	var corner_frames := 0
	var n := 0
	while not boss.finished and n < 60 * 400:
		await physics_frame
		n += 1
		most = maxf(most, boss.nitro)
		if boss.boosting:
			boosting_frames += 1
			if scene.track.curvature[boss.index] > 0.001:
				corner_frames += 1
			if not was:
				bursts += 1
		was = boss.boosting
	check(boss.finished, "he finishes the race")
	check(most <= 1.001, "his tank never holds more than yours would")
	check(bursts >= 3, "he uses it in bursts (%d of them, %.1f seconds in total)" % [bursts, boosting_frames / 60.0])
	check(boosting_frames / 60.0 < 24.0, "and never more than you could use in that time")
	print("  INFO  %.0f%% of his boosting happened on straight road" % (100.0 - 100.0 * corner_frames / maxi(boosting_frames, 1)))

	print("DONE, failures: ", failures)
	quit()
