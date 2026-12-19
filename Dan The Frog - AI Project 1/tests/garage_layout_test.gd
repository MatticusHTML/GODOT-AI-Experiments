extends SceneTree
## Proves the Garage screens never move or resize, and that the car-pick -> editor -> back flow works with keyboard and pad.
##   godot --rendering-driver d3d12 --path <project> -s tests/garage_layout_test.gd      (needs a window; pictures go to PICTURES)
## It measures the exact rectangle of every box on both screens, then changes every option, tab and car and measures again.

var failures := 0
var pictures_dir := OS.get_environment("PICTURES")
var window_size: Vector2i
var measured := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func shot(name: String) -> void:
	if pictures_dir == "":
		return
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])


func key(code: int) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
	await process_frame
	await process_frame


func scene_name() -> String:
	return current_scene.get_script().resource_path.get_file() if current_scene and current_scene.get_script() else "?"


func same_rects(a: Dictionary, b: Dictionary) -> String:
	for k in a:
		if not b.has(k) or not a[k].is_equal_approx(b[k]):
			return "%s moved from %s to %s" % [k, str(a[k]), str(b.get(k))]
	return ""


func window_unchanged() -> bool:
	return DisplayServer.window_get_size() == window_size


func _run() -> void:
	await create_timer(0.6).timeout
	var game := root.get_node("Game")
	var garage := root.get_node("Garage")
	garage.persist = false
	garage.setups = {}
	garage.race_wins = [false, false, false]
	garage.bosses_beaten = []
	garage.unlock_all = false
	window_size = DisplayServer.window_get_size()
	var content_size := root.content_scale_size
	game.player_car = game.cars[12]

	print("-- the car pick screen")
	change_scene_to_file("res://scenes/garage_select.tscn")
	await create_timer(1.0).timeout
	check(scene_name() == "garage_select.gd", "GARAGE opens the car pick first")
	var pick := current_scene
	window_size = DisplayServer.window_get_size()   # (measured once the first screen has settled)
	check(pick.tiles.size() == game.cars.size(), "every driver of the roster has a tile (%d)" % pick.tiles.size())
	var pick_rects := func() -> Dictionary:
		return {"title": pick.title_label.get_global_rect(), "car_frame": pick.car_frame.get_global_rect(), "view": pick.view_container.get_global_rect(),
				"viewport": Rect2(Vector2.ZERO, Vector2((pick.view_container.get_child(0) as SubViewport).size)), "info": pick.info_panel.get_global_rect(),
				"portrait": pick.portrait.get_global_rect(), "driver": pick.driver_label.get_global_rect(), "car": pick.car_label.get_global_rect(),
				"note": pick.note_label.get_global_rect(), "open": pick.open_button.get_global_rect(), "back": pick.back_button.get_global_rect(),
				"tile0": pick.tiles[0].get_global_rect(), "tile23": pick.tiles[23].get_global_rect()}
	var base: Dictionary = pick_rects.call()
	check(pick.back_button.size == pick.BACK_BUTTON.size and pick.open_button.size == pick.OPEN_BUTTON.size and pick.back_button.get_global_rect().end.x < pick.open_button.get_global_rect().position.x,
			"on the pick screen BACK and OPEN are their designed sizes and do not overlap")
	await shot("pick_1_start")
	var worst := ""
	for i in game.cars.size():
		pick._show(game.cars[i])
		await process_frame
		measured += 1
		var diff := same_rects(base, pick_rects.call())
		if diff != "" and worst == "":
			worst = "car %d: %s" % [i, diff]
	check(worst == "", "showing all %d cars (long and short names): no box moved or resized %s" % [game.cars.size(), worst])
	check(window_unchanged() and root.content_scale_size == content_size, "the window and screen size never changed on the pick screen")
	# keyboard: arrow keys move between tiles, Enter opens the car. (The editor opens on Dan's tile, number 12, second row.)
	pick._show(game.cars[12])
	pick.tiles[12].grab_focus()
	await process_frame
	await key(KEY_RIGHT)
	check(pick.current.id == game.cars[13].id, "the right arrow moves to the next driver (%s)" % pick.current.driver)
	await key(KEY_UP)
	check(pick.current.id == game.cars[1].id, "the up arrow moves to the row above (%s)" % pick.current.driver)
	await key(KEY_LEFT)
	check(pick.current.id == game.cars[0].id, "the left arrow moves back (%s)" % pick.current.driver)
	await key(KEY_RIGHT)
	await key(KEY_RIGHT)
	await shot("pick_2_after_keys")
	var chosen: Dictionary = pick.current
	await key(KEY_ENTER)
	await create_timer(0.8).timeout
	check(scene_name() == "garage_screen.gd", "Enter opens the editor")
	check(game.player_car.id == chosen.id, "for THAT car (%s)" % chosen.driver)

	print("-- the editor: nothing moves whatever is chosen")
	var editor := current_scene
	check(editor.car.id == chosen.id and String(editor.name_label.text).begins_with(String(chosen.driver).to_upper()), "the header names the car (%s)" % editor.name_label.text)
	await shot("editor_0_paint")
	var base_rects: Dictionary = editor.layout_rects()
	check(base_rects.tab0.size == editor.TAB_SIZE and base_rects.tab2.end.x <= base_rects.panel.end.x - 8.0,
			"the tab buttons are exactly their designed size (%s) and sit inside the panel (tabs: %s %s %s, panel end %s)" % [str(editor.TAB_SIZE), str(base_rects.tab0), str(base_rects.tab1), str(base_rects.tab2), str(base_rects.panel.end)])
	check(base_rects.bottom0.size == editor.BOTTOM_SIZE and base_rects.bottom1.size == editor.BOTTOM_SIZE, "the bottom buttons are exactly their designed size")
	var moved := ""
	var compare := func(what: String) -> void:
		await process_frame
		measured += 1
		var d := same_rects(base_rects, editor.layout_rects())
		if d != "" and moved == "":
			moved = "after %s: %s" % [what, d]
	# every tab's controls fit inside the content box (nothing is cut off), and tab buttons show exactly one as selected
	for t in 3:
		editor._select_tab(t)
		await process_frame
		var h: float = editor.content.get_combined_minimum_size().y
		var w: float = editor.content.get_combined_minimum_size().x
		check(h <= base_rects.content.size.y and w <= base_rects.content.size.x + 0.5,
				"tab %s fits its box without being cut off (%.0f x %.0f of %.0f x %.0f)" % [editor.TABS[t], w, h, base_rects.content.size.x, base_rects.content.size.y])
		check(editor.tab_buttons.filter(func(b): return b.button_pressed).size() == 1, "  and exactly one tab button looks selected")
	editor._select_tab(0)
	# 1) nothing unlocked: locked items, hints, tabs
	for t in 3:
		editor._select_tab(t)
		await compare.call("tab %d (locked)" % t)
		for m: Dictionary in editor.marks.duplicate():
			if is_instance_valid(m.button):
				m.button.grab_focus()
				editor._look_at(m.key, garage.option(m.key, m.id), m.open)
				await compare.call("looking at %s/%s" % [m.key, m.id])
				m.button.pressed.emit()
				await compare.call("pressing %s/%s" % [m.key, m.id])
	await shot("editor_1_wheels_locked")
	# 2) everything unlocked: every option of every tab chosen in turn, with the longest descriptions
	garage.unlock_all = true
	garage.race_wins = [true, true, true]
	garage.bosses_beaten = ["final_boss"]
	for t in 3:
		editor._select_tab(t)
		await compare.call("tab %d (unlocked)" % t)
		for m: Dictionary in editor.marks.duplicate():
			if is_instance_valid(m.button):
				editor._look_at(m.key, garage.option(m.key, m.id), m.open)
				await compare.call("looking at %s/%s" % [m.key, m.id])
				m.button.pressed.emit()
				await compare.call("pressing %s/%s" % [m.key, m.id])
		if t == 1:
			await shot("editor_2_wheels_unlocked")
		if t == 2:
			await shot("editor_3_engine")
	editor._select_tab(0)
	await shot("editor_4_paint_after")
	check(moved == "", "%d measurements across every tab and option: no box moved or resized %s" % [measured, moved])
	check(window_unchanged() and root.content_scale_size == content_size, "the window size (%s) and screen scaling never changed (now %s, scale %s -> %s)" % [str(window_size), str(DisplayServer.window_get_size()), str(content_size), str(root.content_scale_size)])
	var vp := editor.view_container.get_child(0) as SubViewport
	check(Vector2i(vp.size) == Vector2i(base_rects.viewport.size), "the turntable viewport stayed %s" % str(vp.size))
	# the hint area and the content never grow past their boxes
	check(editor.hint_label.get_global_rect().size.x <= base_rects.hint.size.x + 0.5 and editor.content.get_global_rect().size.x <= base_rects.content.size.x + 0.5,
			"the text and control columns stay inside their boxes")

	print("-- going back")
	await key(KEY_ESCAPE)
	await create_timer(0.7).timeout
	check(scene_name() == "garage_select.gd", "Escape in the editor returns to the car pick")
	check(current_scene.current.id == chosen.id, "with the same car still highlighted")
	await key(KEY_ESCAPE)
	await create_timer(0.7).timeout
	check(scene_name() == "main_menu.gd", "Escape on the car pick returns to the main menu")
	# the buttons do the same
	change_scene_to_file("res://scenes/garage_select.tscn")
	await create_timer(0.7).timeout
	current_scene.back_button.pressed.emit()
	await create_timer(0.7).timeout
	check(scene_name() == "main_menu.gd", "the BACK button on the car pick goes to the main menu")
	change_scene_to_file("res://scenes/garage.tscn")
	await create_timer(0.7).timeout
	current_scene.bottom_buttons[1].pressed.emit()
	await create_timer(0.7).timeout
	check(scene_name() == "garage_select.gd", "the back button in the editor goes to the car pick")

	print("-- gamepad")
	var has_pad := func(action: String, button: int) -> bool:
		return InputMap.action_get_events(action).any(func(e): return e is InputEventJoypadButton and e.button_index == button)
	check(has_pad.call("ui_accept", JOY_BUTTON_A), "pad A is 'accept' (opens a car, chooses an option)")
	check(has_pad.call("ui_cancel", JOY_BUTTON_B), "pad B is 'back'")
	check(InputMap.action_get_events("ui_right").any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_DPAD_RIGHT), "the D-pad moves between cars and options")
	print("DONE, failures: ", failures)
	quit()
