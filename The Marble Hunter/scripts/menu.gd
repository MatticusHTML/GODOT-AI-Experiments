extends Control
## Everything before the match: the intro, the main menu, and the marble select screen with the magic pick of three rivals.

enum Page { INTRO, MENU, SELECT, MAGIC, LEAVING }

const LINES := ["Every night, the children wake up hungry.", "They don't want milk.", "They want marbles."]
const SHOTS := [[Vector2(0.20, 0.10), 2.1], [Vector2(0.20, -0.21), 2.0], [Vector2(0.15, 0.24), 2.0]]   # where the picture looks for each line
const LINE_TIME := 2.9
const SHELF_Y := 548.0                   # where the marbles stand on the velvet (in a 720 high picture)

var page := Page.INTRO
var t := 0.0
var bg: TextureRect
var bg_mat: ShaderMaterial
var logo: TextureRect
var line: Label
var hint: Label
var column: VBoxContainer
var best_label: Label
var fade: ColorRect
var overlay: Control

var sel: Control                         # the select screen
var vp: SubViewport
var cam: Camera3D
var balls: Array[MeshInstance3D] = []
var home: Array[Vector2] = []
var at: Array[Vector2] = []
var size_now: Array[float] = []
var picked := 0
var name_label: Label
var line_label: Label
var trail_label: Label
var top_label: Label
var roll_button: Button
var back_button: Button
var shadows: Control
var runner: Node3D                       # circles around the chosen marble to show its trail
var show_trail: Trail
var spark: CPUParticles3D

var _spot := -1                          # the marble the magic light is on
var _found: Array = []
var _hop := 0.0
var _next := 0.0
var _step := 0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	bg = TextureRect.new()
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = load("res://assets/ui/menu_bg.webp")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_mat = ShaderMaterial.new()
	bg_mat.shader = load("res://shaders/menu_bg.gdshader")
	bg.material = bg_mat
	add_child(bg)
	_build_menu()
	_build_select()
	line = UI.label(self, "", 44, UI.BONE, "title")
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.anchor_top = 0.72
	line.offset_top = 0.0
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint = UI.label(self, "Press any key to skip", 18, UI.DIM)
	hint.anchor_top = 0.94
	hint.anchor_right = 1.0
	hint.anchor_bottom = 0.98
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	Sound.music(true, 2.5)
	if Options.seen_intro:
		_show_menu(false)
	else:
		page = Page.INTRO
		logo.visible = false
		column.visible = false
		best_label.visible = false


# ------------------------------------------------------------------ main menu
func _build_menu() -> void:
	logo = TextureRect.new()
	logo.texture = load("res://assets/ui/logo.webp")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(18, 4)
	logo.size = Vector2(500, 333)
	logo.pivot_offset = logo.size * 0.5
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	column = VBoxContainer.new()
	column.position = Vector2(98, 338)
	column.add_theme_constant_override("separation", 9)
	add_child(column)
	UI.button(column, "PLAY", func(): _show_select(false), 340, 34, true)
	UI.button(column, "Beta Map", func(): _show_select(true), 340, 23)
	UI.button(column, "Options", func(): _open(UI.options(self, _closed)), 340, 23)
	UI.button(column, "How to play", func(): _open(UI.how_to(self, _closed)), 340, 23)
	UI.button(column, "Quit", func(): get_tree().quit(), 340, 23)
	column.get_child(1).tooltip_text = "The original neighborhood, just like in the first version."
	best_label = UI.label(self, "", 20, UI.DIM, "body", false)
	best_label.position = Vector2(98, 682)


func _best_text() -> String:
	var cf := ConfigFile.new()
	if cf.load("user://marble_hunter.cfg") != OK:
		return ""
	var a := float(cf.get_value("score_2", "best", 0.0))
	var b := float(cf.get_value("score_2", "best_beta", 0.0))
	var out := PackedStringArray()
	if a > 0.0:
		out.append("Best  %d:%02d" % [int(a) / 60, int(a) % 60])
	if b > 0.0:
		out.append("Beta Map  %d:%02d" % [int(b) / 60, int(b) % 60])
	return "      ".join(out)


func _open(o: Control) -> void:
	overlay = o
	fade.move_to_front()


func _closed() -> void:
	overlay = null
	(column.get_child(0) as Button).grab_focus()


func _show_menu(drop: bool) -> void:
	page = Page.MENU
	t = 0.0
	Options.seen_intro = true
	sel.visible = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	bg.texture = load("res://assets/ui/menu_bg.webp")
	bg_mat.set_shader_parameter("left_dark", 1.0)
	bg_mat.set_shader_parameter("mist", 1.0)
	line.text = ""
	hint.visible = false
	logo.visible = true
	column.visible = true
	best_label.visible = true
	best_label.text = _best_text()
	fade.color.a = 0.0
	if drop:
		logo.scale = Vector2.ONE * 2.6
		logo.modulate.a = 0.0
		column.modulate.a = 0.0
		best_label.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(logo, "modulate:a", 1.0, 0.18)
		tw.parallel().tween_property(logo, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): Sound.play("pound", -5.0, 0.85))
		tw.tween_property(logo, "scale", Vector2.ONE * 1.05, 0.07)
		tw.tween_property(logo, "scale", Vector2.ONE, 0.14)
		tw.tween_property(column, "modulate:a", 1.0, 0.5)
		tw.parallel().tween_property(best_label, "modulate:a", 1.0, 0.5)
	else:
		fade.color.a = 1.0
		create_tween().tween_property(fade, "color:a", 0.0, 0.5)
	(column.get_child(0) as Button).grab_focus.call_deferred()


# ------------------------------------------------------------------ marble select
func _w(p: Vector2, z := 0.0) -> Vector3:
	return Vector3((p.x - size.x * 0.5) / 100.0, (360.0 - p.y) / 100.0, z)


func _build_select() -> void:
	sel = Control.new()
	sel.set_anchors_preset(Control.PRESET_FULL_RECT)
	sel.visible = false
	add_child(sel)
	shadows = Control.new()
	shadows.set_anchors_preset(Control.PRESET_FULL_RECT)
	shadows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadows.draw.connect(_draw_shadows)
	sel.add_child(shadows)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA      # so glowing trails show on a see-through picture
	box.material = cm
	sel.add_child(box)
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.handle_input_locally = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	box.add_child(vp)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 7.2
	cam.position = Vector3(0, 0, 20)
	vp.add_child(cam)
	cam.current = true
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.55, 0.55, 0.8)
	we.environment.ambient_light_energy = 0.8
	we.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment.tonemap_white = 3.0
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -38, 0)
	key.light_color = Color(0.80, 0.88, 1.0)
	key.light_energy = 1.7
	vp.add_child(key)
	var warm := DirectionalLight3D.new()
	warm.rotation_degrees = Vector3(-12, 75, 0)
	warm.light_color = Color(1.0, 0.66, 0.38)
	warm.light_energy = 0.8
	vp.add_child(warm)
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 64
	sm.rings = 32
	for i in 8:
		var b := MeshInstance3D.new()
		b.mesh = sm
		b.material_override = MarbleKinds.material(i, 0.6)
		b.rotation = Vector3(0.3, i * 0.9, 0.2)
		vp.add_child(b)
		balls.append(b)
		home.append(Vector2.ZERO)
		at.append(Vector2.ZERO)
		size_now.append(1.0)
	runner = Node3D.new()
	vp.add_child(runner)
	spark = CPUParticles3D.new()
	Trail.bits(spark, 2, Color(0.75, 0.45, 1.0), Color(1.0, 0.95, 0.7), 1.3)
	spark.one_shot = true
	spark.explosiveness = 0.95
	spark.amount = 40
	spark.lifetime = 0.9
	spark.initial_velocity_max = 3.6
	spark.spread = 180.0
	vp.add_child(spark)

	top_label = UI.label(sel, "CHOOSE YOUR MARBLE", 52, UI.BONE, "title")
	top_label.anchor_right = 1.0
	top_label.offset_top = 20
	name_label = UI.label(sel, "", 66, UI.BONE, "title", false)
	name_label.position = Vector2(760, 175)
	line_label = UI.label(sel, "", 26, UI.BONE, "body", false)
	line_label.position = Vector2(764, 262)
	trail_label = UI.label(sel, "", 22, UI.DIM, "body", false)
	trail_label.position = Vector2(764, 304)
	back_button = UI.button(sel, "Back", func(): _show_menu(false), 170, 24)
	back_button.anchor_top = 1.0
	back_button.anchor_bottom = 1.0
	back_button.position = Vector2(30, -74)
	back_button.offset_top = -74
	back_button.offset_bottom = -26
	roll_button = UI.button(sel, "LET'S ROLL", _start_magic, 330, 32, true)
	roll_button.anchor_left = 0.5
	roll_button.anchor_right = 0.5
	roll_button.anchor_top = 1.0
	roll_button.anchor_bottom = 1.0
	roll_button.offset_left = -165
	roll_button.offset_right = 165
	roll_button.offset_top = -88
	roll_button.offset_bottom = -22
	for b in [back_button, roll_button]:
		b.focus_mode = Control.FOCUS_NONE      # the arrow keys choose marbles here


func _show_select(beta: bool) -> void:
	Options.beta = beta
	page = Page.SELECT
	t = 0.0
	logo.visible = false
	column.visible = false
	best_label.visible = false
	sel.visible = true
	bg.texture = load("res://assets/ui/select_bg.webp")
	bg_mat.set_shader_parameter("left_dark", 0.0)
	bg_mat.set_shader_parameter("mist", 0.35)
	bg_mat.set_shader_parameter("zoom", 1.0)
	bg_mat.set_shader_parameter("drift", Vector2.ZERO)
	bg_mat.set_shader_parameter("dim", 1.0)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 0.45)
	top_label.text = "CHOOSE YOUR MARBLE"
	top_label.modulate.a = 1.0
	_found.clear()
	_spot = -1
	for b in [back_button, roll_button, name_label, line_label, trail_label]:
		b.visible = true
	_layout()
	for i in 8:
		at[i] = home[i] - Vector2(0, 420 + i * 60)      # they drop onto the shelf
		size_now[i] = 1.1
	picked = -1
	_pick(Options.marble, false)


func _layout() -> void:
	var gap := minf(size.x / 8.6, 150.0)
	for i in 8:
		home[i] = Vector2(size.x * 0.5 + (i - 3.5) * gap, SHELF_Y - 55.0)
	name_label.position.x = size.x * 0.5 + 120.0
	line_label.position.x = name_label.position.x + 4.0
	trail_label.position.x = name_label.position.x + 4.0


func _stage() -> Vector2:
	return Vector2(size.x * 0.5 - 75.0, 272.0)          # where the chosen marble floats


func _pick(i: int, loud := true) -> void:
	i = posmod(i, 8)
	if i == picked:
		return
	picked = i
	Options.marble = i
	if loud:
		Sound.play("tick", 0.0, 0.9 + i * 0.05)
	var k: Dictionary = MarbleKinds.LIST[i]
	name_label.text = k["name"]
	name_label.add_theme_color_override("font_color", (k["color"] as Color).lerp(Color.WHITE, 0.35))
	line_label.text = k["line"]
	trail_label.text = "Sprint trail:  %s" % k["trail"]
	if show_trail != null:
		show_trail.queue_free()
	show_trail = Trail.new()
	vp.add_child(show_trail)
	show_trail.setup(i, runner, 0.75)
	show_trail.eye = cam
	show_trail.points = 30
	show_trail.strength = 1.0


func _draw_shadows() -> void:
	for i in 8:
		var h := clampf((home[i].y - at[i].y) / 260.0, 0.0, 1.0)
		var c := Vector2(at[i].x, SHELF_Y + 1.0)
		var r := 56.0 * (1.0 - h * 0.45)
		var col: Color = MarbleKinds.LIST[i]["color"]
		for k in 5:
			var f := 1.0 - k * 0.17
			shadows.draw_set_transform(c, 0.0, Vector2(1.0, 0.27))
			shadows.draw_circle(Vector2.ZERO, r * (0.55 + f * 0.6), Color(0.02, 0.0, 0.05, 0.17 * (1.0 - h * 0.7)))
		shadows.draw_circle(Vector2(0, 34), r * 0.5, Color(col, 0.20 * (1.0 - h)))
	shadows.draw_set_transform(Vector2.ZERO)
	var on := _spot if page == Page.MAGIC else -1
	if on >= 0:
		# the magic light looking for a rival
		var p := home[on]
		for k in 6:
			var w := 18.0 + k * 12.0
			shadows.draw_colored_polygon(PackedVector2Array([Vector2(p.x - w * 0.3, 0), Vector2(p.x + w * 0.3, 0), Vector2(p.x + w, SHELF_Y + 8), Vector2(p.x - w, SHELF_Y + 8)]), Color(0.85, 0.65, 1.0, 0.075))


# ------------------------------------------------------------------ the magic pick
func _start_magic() -> void:
	if page != Page.SELECT:
		return
	page = Page.MAGIC
	t = 0.0
	Options.pick_rivals()
	Options.save()
	_found.clear()
	_step = 0
	_hop = 0.0
	_next = 0.45
	for b in [back_button, roll_button, name_label, line_label, trail_label]:
		b.visible = false
	top_label.text = "THE MAGIC PICKS YOUR RIVALS"
	Sound.play("magic")


## Where the four players line up in the air.
func _seat(n: int) -> Vector2:
	return Vector2(size.x * 0.5 + (n - 1.5) * 190.0, 265.0)


func _run_magic(delta: float) -> void:
	_next -= delta
	if _found.size() < 3:
		if _next <= 0.0:
			var left := range(8).filter(func(i): return i != picked and not _found.has(i))
			_step += 1
			if _step < 7:
				var o := _spot
				while _spot == o:
					_spot = left.pick_random()
				_next = 0.05 + _step * 0.014
				Sound.play("tick", -3.0, 1.0 + _step * 0.06)
			else:
				_spot = Options.rivals[_found.size()]
				_found.append(_spot)
				_step = 0
				_next = 0.34
				spark.position = _w(home[_spot], 1.0)
				spark.restart()
				Sound.play("choose", 0.0, 0.9 + _found.size() * 0.12)
	elif _next <= -0.9:
		_leave()


func _leave() -> void:
	if page == Page.LEAVING:
		return
	page = Page.LEAVING
	_spot = -1
	top_label.text = "ROLL FOR YOUR LIFE"
	Sound.music(false, 0.8)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(fade, "color:a", 1.0, 0.35)
	tw.tween_callback(func():
		var l := UI.label(self, "BETA MAP" if Options.beta else "HOLLOW PINES", 60, UI.BONE, "title")
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER)
	tw.tween_interval(0.5)
	tw.tween_callback(func(): get_tree().change_scene_to_file("res://scenes/game.tscn"))


# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	t += delta
	bg_mat.set_shader_parameter("view", size)
	match page:
		Page.INTRO: _run_intro()
		Page.MENU:
			bg_mat.set_shader_parameter("dim", 1.0)
			bg_mat.set_shader_parameter("zoom", 1.06 + 0.02 * sin(t * 0.13))
			bg_mat.set_shader_parameter("drift", Vector2(sin(t * 0.11) * 0.008, cos(t * 0.09) * 0.006))
			logo.rotation = sin(t * 0.7) * 0.008
		_: _run_select(delta)


func _run_intro() -> void:
	var n := int(t / LINE_TIME)
	if n >= LINES.size():
		_show_menu(true)
		return
	var k := fmod(t, LINE_TIME) / LINE_TIME
	line.text = LINES[n]
	var a := smoothstep(0.0, 0.18, k) * (1.0 - smoothstep(0.86, 1.0, k))
	line.modulate.a = a
	fade.color.a = 0.0
	hint.modulate.a = smoothstep(0.5, 1.5, t) * 0.7
	bg_mat.set_shader_parameter("dim", a * 0.62)
	bg_mat.set_shader_parameter("zoom", SHOTS[n][1] + k * 0.12)
	bg_mat.set_shader_parameter("drift", SHOTS[n][0])


func _run_select(delta: float) -> void:
	_layout()
	if page == Page.MAGIC:
		_run_magic(delta)
	var e := 1.0 - exp(-9.0 * delta)
	for i in 8:
		var goal := home[i]
		var s := 1.1
		if i == picked:
			goal = _stage() if page == Page.SELECT else _seat(0)
			goal.y += sin(t * 1.7) * 7.0
			s = 2.35 if page == Page.SELECT else 1.7
		elif _found.has(i):
			goal = _seat(1 + _found.find(i)) + Vector2(0, sin(t * 1.7 + i) * 6.0)
			s = 1.5
		elif page == Page.SELECT and _under_mouse() == i:
			goal.y -= 14.0
			s = 1.22
		at[i] = at[i].lerp(goal, e)
		size_now[i] = lerpf(size_now[i], s, e)
		var b := balls[i]
		b.position = _w(at[i])
		b.scale = Vector3.ONE * size_now[i]
		b.rotate_y(delta * (0.9 if i == picked else 0.35))
		b.rotate_x(delta * 0.13)
	var st := at[picked]
	var a := t * 3.4
	var r := size_now[picked] * 0.5 + 0.42
	runner.position = _w(st) + Vector3(cos(a) * r, sin(a) * r * 0.32, sin(a) * r)
	if show_trail != null:
		show_trail.strength = 1.0 if page == Page.SELECT and t > 0.5 else 0.0
	shadows.queue_redraw()


func _under_mouse() -> int:
	var m := get_local_mouse_position()
	for i in 8:
		if i != picked and m.distance_to(at[i]) < 58.0:
			return i
	return -1


func _unhandled_input(event: InputEvent) -> void:
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventJoypadButton and event.pressed)
	if not press:
		return
	if page == Page.INTRO:
		if t > 0.3:
			_show_menu(true)
		return
	if page == Page.MAGIC:
		if t > 0.3:
			_found = Options.rivals.duplicate()
			_next = minf(_next, -0.45)
		return
	if event is InputEventMouseButton:
		if page == Page.SELECT and event.button_index == MOUSE_BUTTON_LEFT:
			var i := _under_mouse()
			if i >= 0:
				_pick(i)
		return
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE:
		if overlay != null and is_instance_valid(overlay):
			overlay.get_meta("done").call()
		elif page == Page.SELECT:
			Sound.play("tick")
			_show_menu(false)
		return
	if page != Page.SELECT:
		return
	if event.is_action_pressed("ui_left") or (event is InputEventKey and event.physical_keycode == KEY_A):
		_pick(picked - 1)
	elif event.is_action_pressed("ui_right") or (event is InputEventKey and event.physical_keycode == KEY_D):
		_pick(picked + 1)
	elif event.is_action_pressed("ui_accept"):
		Sound.play("choose", -5.0)
		_start_magic()
