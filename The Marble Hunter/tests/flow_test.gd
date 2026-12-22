extends SceneTree
## Goes through the whole game like a player would, with real key presses: intro, menu, options, marble select, magic pick,
## match, sprint, jump, pause, restart, back to the menu, Beta Map.   Godot --headless --fixed-fps 60 --path . -s tests/flow_test.gd
var n := 0
var steps := []
var at := 0
var wait := 0
var fails := 0
var o
func key(k: int, down := true):
	var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e)
func tap(k: int): key(k); key(k, false)
func ok(what: String, good: bool): print("  ok   " if good else "  FAIL ", what); if not good: fails += 1
## The babies wait far away, so nothing knocks the marble around during the control checks.
func _calm():
	for b in current_scene.babies: b.set_state(19); b.position = Vector3(60, 0, 60)
func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		o = root.get_node("Options"); o.path = "user://flow_options.cfg"; DirAccess.remove_absolute("user://flow_options.cfg"); o.marble = 0; o.scream = 0; o.beta = false; o.seen_intro = false
		change_scene_to_file("res://scenes/main_menu.tscn")
		steps = [
			[30, func(): ok("the intro plays first", current_scene.page == 0); tap(KEY_X)],
			[100, func(): ok("any key skips to the menu", current_scene.page == 1 and current_scene.logo.visible); current_scene.column.get_child(2).pressed.emit()],
			[10, func(): ok("options open", current_scene.overlay != null)],
			[2, func(): var b = current_scene.overlay.find_children("*", "Button", true, false); b[1].pressed.emit(); ok("scream set to half", o.scream == 1 and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Scream")) < -9.0); b[2].pressed.emit(); ok("scream set to off", o.scream == 2 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Scream"))); tap(KEY_ESCAPE)],
			[10, func(): var cf := ConfigFile.new(); cf.load(o.path); ok("the setting is saved", cf.get_value("sound", "scream", 9) == 2); current_scene._show_select(false)],
			[30, func(): ok("eight marbles to choose from", current_scene.balls.size() == 8); tap(KEY_RIGHT)],
			[5, func(): ok("the arrow key picks the next one", o.marble == 1); tap(KEY_D)],
			[5, func(): ok("so does D", o.marble == 2); tap(KEY_ENTER)],
			[20, func(): ok("the magic picks three others", current_scene.page == 3 and o.rivals.size() == 3 and not o.rivals.has(2)); o.set_meta("r", o.rivals.duplicate())],
			[420, func(): ok("the match starts", current_scene is Node3D and current_scene.player.kind == 2 and current_scene.npcs.map(func(m): return m.kind) == o.get_meta("r")); current_scene.save_path = "user://flow.cfg"],
			[170, func(): ok("the controls work after the opening shot", current_scene.player.controls); _calm(); key(KEY_W)],
			[60, func(): ok("W rolls forward", current_scene.player.linear_velocity.length() > 5.0); key(KEY_SHIFT)],
			[25, func(): ok("Shift sprints", current_scene.player.linear_velocity.length() > 13.0 and current_scene.player.trail.strength > 0.5); key(KEY_SHIFT, false)],
			[70, func(): key(KEY_W, false); tap(KEY_SPACE)],
			[16, func(): ok("Space jumps", current_scene.player.global_position.y - current_scene.ground_at(current_scene.player.global_position.x, current_scene.player.global_position.z) > 1.2); tap(KEY_ESCAPE)],
			[5, func(): ok("Esc pauses", paused); tap(KEY_ESCAPE)],
			[5, func(): ok("and goes on", not paused); tap(KEY_R)],
			[60, func(): ok("R starts again", current_scene.elapsed < 1.5 and current_scene.player.kind == 2); current_scene.save_path = "user://flow.cfg"; tap(KEY_ESCAPE)],
			[5, func(): tap(KEY_M)],
			[60, func(): ok("M goes back to the menu, without the intro", current_scene is Control and current_scene.page == 1 and not paused); current_scene.column.get_child(1).pressed.emit()],
			[30, func(): current_scene._start_magic()],
			[40, func(): tap(KEY_SPACE)],
			[200, func(): ok("the Beta Map starts", current_scene is Node3D and current_scene.town == null and get_nodes_in_group("intact").size() > 400)],
		]
		return false
	wait += 1
	if at < steps.size() and wait >= steps[at][0]:
		wait = 0; at += 1; steps[at - 1][1].call()
	if at >= steps.size() and wait > 5:
		print("ALL CHECKS PASSED" if fails == 0 else "%d CHECKS FAILED" % fails); quit(0 if fails == 0 else 1); return true
	return false
