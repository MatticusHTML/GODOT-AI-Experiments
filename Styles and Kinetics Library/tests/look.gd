extends SceneTree
## Plays one demo with scripted input, takes real pictures (needs a window, run off-screen) and prints its state.
##
##   godot --path . --fixed-fps 60 --position 6000,6000 -s tests/look.gd -- --demo=platformer --out=C:/some/folder
##   add --noshots to run headless as a pure smoke test (no pictures).
##
## Scripted input lives in tests/plans.gd. Every demo also gets an idle check when it has no plan.

const Plans := preload("res://tests/plans.gd")

var demo_id := ""
var scene_path := ""
var out_dir := ""
var shots := true
var plan := {}
var frame := 0
var host: Node
var pending: Array = []
var errors := 0
var mouse_pos := Vector2.ZERO
var mouse_set := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--demo="): demo_id = a.substr(7)
		elif a.begins_with("--out="): out_dir = a.substr(6)
		elif a.begins_with("--scene="): scene_path = a.substr(8)
		elif a == "--noshots": shots = false
	if out_dir == "":
		out_dir = OS.get_user_data_dir() + "/look"
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.size = Vector2i(1280, 720)
	DemoRegistry.pending_id = demo_id.split("_lite")[0].replace("trail3d_car", "trail3d").replace("anim_curves_sets", "anim_curves").replace("ik_toggle", "ik_playground")
	plan = Plans.PLANS.get(demo_id, {"len": 2.0, "shots": [1.5]})
	for ev in plan.get("events", []):
		pending.append(ev.duplicate())
	pending.sort_custom(func(a, b): return a[0] < b[0])
	if scene_path != "":
		change_scene_to_file(scene_path)
	else:
		change_scene_to_file("res://app/menu.tscn" if demo_id.begins_with("menu") else "res://app/host.tscn")

func _process(_delta: float) -> bool:
	frame += 1
	var t := float(frame) / 60.0
	if host == null:
		host = current_scene
		if host == null:
			return false
	while pending.size() > 0 and pending[0][0] <= t:
		_do(pending.pop_front())
	var near := false
	for s in plan.get("shots", []):
		var sf := int(round(s * 60.0))
		if frame == sf:
			_shot(s)
		if frame >= sf - 3 and frame <= sf + 3:
			near = true
	# Rendering every frame is slow when the PC only offers a software renderer, so only draw around the pictures.
	if shots:
		RenderingServer.render_loop_enabled = near
	if t >= plan.get("len", 2.0):
		_finish()
		return true
	return false

func _send_mouse() -> void:
	var m := InputEventMouseMotion.new()
	m.position = mouse_pos
	m.global_position = mouse_pos
	Input.parse_input_event(m)

func _do(ev: Array) -> void:
	var kind: String = ev[1]
	match kind:
		"hold": Input.action_press(ev[2])
		"release": Input.action_release(ev[2])
		"tap":
			Input.action_press(ev[2])
			pending.append([float(frame) / 60.0 + 0.12, "release", ev[2]])
			pending.sort_custom(func(a, b): return a[0] < b[0])
		"key":
			var e := InputEventKey.new()
			e.keycode = ev[2] as Key
			e.physical_keycode = ev[2] as Key
			e.pressed = true
			Input.parse_input_event(e)
			e = e.duplicate()
			e.pressed = false
			Input.parse_input_event(e)
		"mouse":
			mouse_pos = Vector2(ev[2], ev[3])
			mouse_set = true
			Kit.test_mouse = mouse_pos
		"lmb", "rmb", "mmb":
			var b := InputEventMouseButton.new()
			b.button_index = {"lmb": MOUSE_BUTTON_LEFT, "rmb": MOUSE_BUTTON_RIGHT, "mmb": MOUSE_BUTTON_MIDDLE}[kind]
			b.position = mouse_pos if mouse_set else root.get_mouse_position()
			b.global_position = b.position
			b.pressed = ev[2]
			Input.parse_input_event(b)
		"wheel":
			var w := InputEventMouseButton.new()
			w.button_index = MOUSE_BUTTON_WHEEL_UP if ev[2] > 0 else MOUSE_BUTTON_WHEEL_DOWN
			w.pressed = true
			Input.parse_input_event(w)
		"call":
			var d: Node = host.get("demo") if host.get("demo") != null else host
			if d and d.has_method(ev[2]):
				d.callv(ev[2], ev.slice(3))
		"print": _print_state("ev")

func _print_state(tag: String) -> void:
	var d: Node = (host.get("demo") if host.get("demo") != null else host) if host else null
	if d and d.has_method("debug_state"):
		print("STATE[", tag, "] ", d.debug_state())

func _shot(s: float) -> void:
	_print_state("%.2fs" % s)
	if not shots:
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "%s/%s_%03d.png" % [out_dir, demo_id, int(round(s * 100.0))]
	img.save_png(path)
	print("SHOT ", path)

func _finish() -> void:
	_print_state("end")
	print("DONE ", demo_id)
	quit()
