extends Control
## The main menu, in 4 different designs to choose from. Flip between them with Tab, the 1-4 keys,
## or the arrows on the bar at the bottom. The choice is remembered.

const STYLES := [
	{"name": "Command Deck", "mood": "clean, calm, official", "bg": "menu_command"},
	{"name": "Arcade Blast", "mood": "loud 90s box-art energy", "bg": "menu_arcade"},
	{"name": "Hangar Bay", "mood": "cozy, gritty, before the mission", "bg": "menu_hangar"},
	{"name": "Deep Space", "mood": "minimal, dreamy, chill", "bg": "menu_deep"},
]

var layer: Control              # everything that belongs to the current design
var bg: TextureRect
var buttons: Array[Button] = []
var t := 0.0
var fx_nodes: Dictionary = {}
var style_bar_label: Label


func _ready() -> void:
	Audio.play_music("res://assets/music/menu.ogg")
	bg = UI.texture_rect(null)
	add_child(UI.full(bg))
	_build_style_bar()
	_show_style(Game.menu_style)


func _items() -> Array:
	return [
		["Start Mission", func(): Game.go("briefing")],
		["Free Fly Practice", func():
			Game.mission_id = 0
			Game.go("free_fly")],
		["Pilot Roster", func(): Game.go("roster")],
		["Volume  %d%%" % roundi(Game.master_volume * 100), _cycle_volume],
		["Quit", func(): get_tree().quit()],
	]


func _cycle_volume() -> void:
	var v := Game.master_volume + 0.2
	if v > 1.01:
		v = 0.0
	Audio.set_volume(v)
	Game.save_settings()
	buttons[3].text = "Volume  %d%%" % roundi(Game.master_volume * 100)


# ---------------------------------------------------------------- switching designs

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB:
				_show_style((Game.menu_style + (3 if event.shift_pressed else 1)) % 4)
			KEY_1, KEY_2, KEY_3, KEY_4:
				_show_style(event.physical_keycode - KEY_1)


func _build_style_bar() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.15), 1, 6, 10))
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_top = -46
	bar.offset_bottom = -10
	bar.offset_left = -300
	bar.offset_right = 300
	bar.z_index = 10
	add_child(bar)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(row)
	var flat := UI.box(Color(0, 0, 0, 0))
	var left := UI.button("<", 18, flat, flat, Color(1, 1, 1, 0.7), Color.WHITE)
	left.focus_mode = Control.FOCUS_NONE
	left.pressed.connect(func(): _show_style((Game.menu_style + 3) % 4))
	var right := UI.button(">", 18, flat, flat, Color(1, 1, 1, 0.7), Color.WHITE)
	right.focus_mode = Control.FOCUS_NONE
	right.pressed.connect(func(): _show_style((Game.menu_style + 1) % 4))
	style_bar_label = UI.label("", 15, Color(1, 1, 1, 0.85))
	style_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style_bar_label.custom_minimum_size = Vector2(470, 0)
	row.add_child(left)
	row.add_child(style_bar_label)
	row.add_child(right)


func _show_style(i: int) -> void:
	Game.menu_style = i
	Game.save_settings()
	if layer:
		layer.queue_free()
	fx_nodes.clear()
	buttons.clear()
	layer = Control.new()
	add_child(UI.full(layer))
	move_child(layer, 1)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.texture = load("res://assets/menus/%s.webp" % STYLES[i].bg)
	bg.scale = Vector2.ONE
	bg.position = Vector2.ZERO
	bg.pivot_offset = Vector2(640, 360)
	bg.modulate = Color.WHITE
	style_bar_label.text = "Menu design %d of 4:  %s  (%s)   Tab / 1-4 to flip" % [i + 1, STYLES[i].name, STYLES[i].mood]
	match i:
		0: _build_command()
		1: _build_arcade()
		2: _build_hangar()
		3: _build_deep()
	for b in buttons:
		b.pressed.connect(func(): Audio.play("ui_ok", -6.0))
	if buttons.size() > 0:
		buttons[0].grab_focus.call_deferred()


func _add_items(parent: Container, make: Callable) -> void:
	for item in _items():
		var b: Button = make.call(item[0])
		b.pressed.connect(item[1])
		parent.add_child(b)
		buttons.append(b)


# ---------------------------------------------------------------- design 1: Command Deck

func _build_command() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.02, 0.06, 0.55)
	shade.custom_minimum_size = Vector2(520, 0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 520
	layer.add_child(shade)

	var col := VBoxContainer.new()
	col.position = Vector2(70, 110)
	col.add_theme_constant_override("separation", 6)
	layer.add_child(col)
	col.add_child(UI.label("EARTH DEFENSE GRID", 15, Color(0.5, 0.9, 1.0, 0.8)))
	var title := UI.label("GRID DEFENDERS", 58, Color(0.92, 0.98, 1.0), true)
	col.add_child(title)
	var line := ColorRect.new()
	line.color = Color(0.4, 0.95, 1.0, 0.9)
	line.custom_minimum_size = Vector2(380, 2)
	col.add_child(line)
	col.add_child(UI.label("BASTION SQUADRON  /  CAPITAL: EARTH", 14, Color(0.6, 0.8, 0.9, 0.7)))
	col.add_child(UI.spacer(40))
	var normal := UI.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 16)
	var hot := UI.box(Color(0.3, 0.9, 1.0, 0.16), Color(0.4, 0.95, 1.0, 0.9), 0, 0, 16)
	hot.border_width_left = 3
	_add_items(col, func(txt):
		var b := UI.button(txt.to_upper(), 22, normal, hot, Color(0.75, 0.88, 0.95), Color.WHITE)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(360, 44)
		return b)

	var status := UI.label("", 13, Color(0.5, 0.95, 1.0, 0.75))
	status.position = Vector2(70, 640)
	layer.add_child(status)
	fx_nodes["status"] = status
	var scan := ColorRect.new()
	scan.color = Color(0.4, 0.95, 1.0, 0.07)
	scan.size = Vector2(1280, 3)
	layer.add_child(scan)
	fx_nodes["scan"] = scan


# ---------------------------------------------------------------- design 2: Arcade Blast

func _build_arcade() -> void:
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.25)
	layer.add_child(UI.full(dark))
	var title := UI.label("GRID DEFENDERS", 96, Color(1.0, 0.85, 0.2), true, 18, Color(0.55, 0.05, 0.05))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -640
	title.offset_right = 640
	title.offset_top = 40
	title.pivot_offset = Vector2(640, 60)
	layer.add_child(title)
	fx_nodes["title"] = title
	var sub := UI.label("DEFEND THE CAPITAL!", 26, Color.WHITE, true, 8, Color(0.1, 0.1, 0.5))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	sub.offset_left = -640
	sub.offset_right = 640
	sub.offset_top = 165
	layer.add_child(sub)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.offset_left = -220
	col.offset_right = 220
	col.offset_top = -40
	col.offset_bottom = 230
	layer.add_child(col)
	var normal := UI.box(Color(0, 0, 0, 0))
	var hot := UI.box(Color(0.9, 0.1, 0.1, 0.85), Color(1, 0.85, 0.2), 3, 10, 8)
	_add_items(col, func(txt):
		var b := UI.button(txt.to_upper(), 30, normal, hot, Color(1, 1, 1), Color(1, 0.95, 0.4), true)
		b.add_theme_constant_override("outline_size", 8)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		return b)
	var blink := UI.label("PRESS START", 22, Color(1, 1, 1), true, 6, Color.BLACK)
	blink.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blink.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	blink.offset_left = -300
	blink.offset_right = 300
	blink.offset_top = -100
	layer.add_child(blink)
	fx_nodes["blink"] = blink


# ---------------------------------------------------------------- design 3: Hangar Bay

func _build_hangar() -> void:
	var lamp := ColorRect.new()
	lamp.color = Color(1.0, 0.6, 0.2, 0.0)
	layer.add_child(UI.full(lamp))
	lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_nodes["lamp"] = lamp

	var panel := PanelContainer.new()
	var ps := UI.box(Color(0.09, 0.08, 0.06, 0.88), Color(0.95, 0.7, 0.2, 0.9), 2, 2, 26)
	panel.add_theme_stylebox_override("panel", ps)
	panel.position = Vector2(820, 90)
	panel.custom_minimum_size = Vector2(400, 0)
	layer.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	panel.add_child(col)
	var stripes := ColorRect.new()
	stripes.color = Color(0.95, 0.7, 0.2)
	stripes.custom_minimum_size = Vector2(0, 8)
	col.add_child(stripes)
	col.add_child(UI.label("LAUNCH BAY 03  //  ORBITAL DOCK", 13, Color(0.95, 0.7, 0.2, 0.8)))
	col.add_child(UI.label("GRID", 64, Color(0.93, 0.9, 0.82), true))
	col.add_child(UI.label("DEFENDERS", 40, Color(0.93, 0.9, 0.82), true))
	col.add_child(UI.spacer(14))
	var normal := UI.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 10)
	var hot := UI.box(Color(0.95, 0.7, 0.2), Color(0, 0, 0, 0), 0, 0, 10)
	_add_items(col, func(txt):
		var b := UI.button("> " + txt.to_upper(), 21, normal, hot, Color(0.93, 0.88, 0.75), Color(0.08, 0.07, 0.05), true)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		return b)
	col.add_child(UI.spacer(10))
	col.add_child(UI.label("CHECKLIST: FUEL OK  /  ARMS OK  /  PILOT ?", 12, Color(0.95, 0.7, 0.2, 0.6)))


# ---------------------------------------------------------------- design 4: Deep Space

func _build_deep() -> void:
	var dots := Control.new()
	layer.add_child(UI.full(dots))
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_nodes["dots"] = dots
	var stars: Array = []
	for i in 70:
		var d := ColorRect.new()
		var s := randf_range(1.0, 2.5)
		d.size = Vector2(s, s)
		d.color = Color(0.8, 0.9, 1.0, randf_range(0.2, 0.8))
		d.position = Vector2(randf() * 1280, randf() * 720)
		dots.add_child(d)
		stars.append([d, randf_range(3.0, 14.0)])
	fx_nodes["stars"] = stars

	var col := VBoxContainer.new()
	col.position = Vector2(90, 380)
	col.add_theme_constant_override("separation", 2)
	layer.add_child(col)
	var title := UI.label("grid defenders", 44, Color(0.85, 0.9, 1.0, 0.9))
	title.add_theme_constant_override("line_spacing", 0)
	col.add_child(title)
	col.add_child(UI.label("a quiet orbit. a long watch.", 15, Color(0.7, 0.75, 0.95, 0.55)))
	col.add_child(UI.spacer(22))
	var normal := UI.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 4)
	_add_items(col, func(txt):
		var b := UI.button(txt.to_lower(), 20, normal, normal, Color(0.75, 0.8, 1.0, 0.4), Color(1, 1, 1, 1))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		return b)


# ---------------------------------------------------------------- little animations per design

func _process(delta: float) -> void:
	t += delta
	match Game.menu_style:
		0:
			bg.scale = Vector2.ONE * (1.0 + 0.015 * sin(t * 0.2))
			if fx_nodes.has("scan"):
				fx_nodes.scan.position.y = fmod(t * 90.0, 760.0) - 20.0
				fx_nodes.status.text = "GRID STATUS  %d%% ONLINE   //   NODES %d / 512   //   UTC %s" % [
					97 + int(t) % 3, 509 + int(t * 0.5) % 3, Time.get_time_string_from_system()]
		1:
			bg.scale = Vector2.ONE * (1.04 + 0.03 * sin(t * 0.5))
			bg.pivot_offset = size * 0.5
			if fx_nodes.has("title"):
				fx_nodes.title.scale = Vector2.ONE * (1.0 + 0.03 * sin(t * 3.0))
				fx_nodes.blink.visible = fmod(t, 1.0) < 0.6
		2:
			if fx_nodes.has("lamp"):
				var flick := 0.06 + 0.04 * sin(t * 1.3) + (0.05 if fmod(t, 7.3) < 0.08 else 0.0)
				fx_nodes.lamp.color.a = flick
		3:
			bg.pivot_offset = size * 0.5
			bg.scale = Vector2.ONE * (1.05 + 0.02 * sin(t * 0.07))
			bg.position.x = -20.0 + 20.0 * sin(t * 0.05)
			if fx_nodes.has("stars"):
				for s in fx_nodes.stars:
					s[0].position.x -= s[1] * delta
					if s[0].position.x < -4:
						s[0].position.x = 1284
