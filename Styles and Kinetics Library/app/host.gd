extends Node
## Runs one demo on top of an overlay: the controls hint, back-to-menu, restart, fps counter.
## The demos know nothing about this file, so they stay copy-paste friendly.

var demo_def := {}
var demo: Node
var _overlay: CanvasLayer
var _hint: Control
var _fps: Label
var _hint_timer := 0.0
var _hint_pinned := true

func _ready() -> void:
	KinInput.setup()
	Engine.time_scale = 1.0
	demo_def = DemoRegistry.by_id(DemoRegistry.pending_id)
	if demo_def.is_empty():
		push_warning("host: no demo called '%s', going back to the menu" % DemoRegistry.pending_id)
		get_tree().change_scene_to_file("res://app/menu.tscn")
		return
	_spawn_demo()
	_build_overlay()

func _spawn_demo() -> void:
	if is_instance_valid(demo):
		demo.queue_free()
	var path: String = demo_def["scene"]
	var res := load(path)
	if res is PackedScene:
		demo = (res as PackedScene).instantiate()
	elif res is GDScript:
		demo = (res as GDScript).new()
	else:
		push_error("host: cannot load " + path)
		return
	add_child(demo)
	move_child(demo, 0)

func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 100
	add_child(_overlay)
	var accent := DemoRegistry.cat_color(demo_def["cat"])
	# hint card, bottom-left
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.12, 0.82)
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(2)
	sb.border_color = accent
	sb.content_margin_left = 14
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 14
	panel.offset_bottom = -14
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(panel)
	_hint = panel
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)
	var title := Label.new()
	title.text = demo_def["title"].to_upper()
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", accent)
	vb.add_child(title)
	var tag := Label.new()
	tag.text = demo_def["tagline"]
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", Color("#a9b2ff"))
	vb.add_child(tag)
	if demo_def.has("node"):
		var nl := Label.new()
		nl.text = "BUILT-IN: " + demo_def["node"]
		nl.add_theme_font_size_override("font_size", 13)
		nl.add_theme_color_override("font_color", Color("#7dff9b"))
		vb.add_child(nl)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	vb.add_child(gap)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 1)
	vb.add_child(grid)
	for pair in demo_def["controls"]:
		var k := Label.new()
		k.text = pair[0]
		k.add_theme_font_size_override("font_size", 13)
		k.add_theme_color_override("font_color", Color("#ffe27a"))
		grid.add_child(k)
		var a := Label.new()
		a.text = pair[1]
		a.add_theme_font_size_override("font_size", 13)
		a.add_theme_color_override("font_color", Color("#e8ecff"))
		grid.add_child(a)
	# corner reminder, top-right
	var corner := Label.new()
	corner.text = "Esc menu    R restart    H hints    F3 fps    F11 fullscreen"
	corner.anchor_left = 1.0
	corner.anchor_right = 1.0
	corner.offset_left = -430
	corner.offset_right = -12
	corner.offset_top = 8
	corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	corner.add_theme_font_size_override("font_size", 12)
	corner.add_theme_color_override("font_color", Color(0.8, 0.85, 1.0, 0.55))
	corner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	corner.add_theme_constant_override("outline_size", 3)
	_overlay.add_child(corner)
	_fps = Label.new()
	_fps.position = Vector2(12, 8)
	_fps.visible = false
	_fps.add_theme_font_size_override("font_size", 13)
	_fps.add_theme_color_override("font_color", Color("#7dff9b"))
	_fps.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_fps.add_theme_constant_override("outline_size", 3)
	_overlay.add_child(_fps)
	_hint_timer = 14.0

func _process(delta: float) -> void:
	if _fps and _fps.visible:
		_fps.text = "%d fps   %d draw calls   %d objects" % [Engine.get_frames_per_second(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)]
	if _hint and _hint_pinned and _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			_hint_pinned = false
			create_tween().tween_property(_hint, "modulate:a", 0.25, 0.6)

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:
		KEY_ESCAPE:
			_back()
		KEY_R:
			Engine.time_scale = 1.0
			_spawn_demo()
		KEY_H:
			_hint_pinned = true
			_hint_timer = 0.0
			var shown := _hint.modulate.a > 0.5
			create_tween().tween_property(_hint, "modulate:a", 0.0 if shown else 1.0, 0.2)
		KEY_F3:
			_fps.visible = not _fps.visible
		KEY_F11:
			var m := DisplayServer.window_get_mode()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if m == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventJoypadButton and e.pressed and (e.button_index == JOY_BUTTON_START or e.button_index == JOY_BUTTON_BACK):
		_back()

func _back() -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DemoRegistry.pending_id = ""
	get_tree().change_scene_to_file("res://app/menu.tscn")
