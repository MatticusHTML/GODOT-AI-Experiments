extends Control
## The character selector: browse every pilot, hear both voice lines, see their ship,
## and star the ones you like (the stars are saved, and "Copy picks" puts the list on the clipboard).

var grid: GridContainer
var tiles: Dictionary = {}
var current := ""
var d_portrait: TextureRect
var d_ship: TextureRect
var d_name: Label
var d_meta: Label
var d_type: Label
var d_personality: Label
var d_background: Label
var d_ship_name: Label
var d_ship_desc: Label
var line_buttons: Array[Button] = []
var star_button: Button
var count_label: Label
var frame: Panel


func _ready() -> void:
	Audio.play_music("res://assets/music/menu.ogg")
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.09)
	add_child(UI.full(bg))
	var bg_art := UI.texture_rect(load("res://assets/menus/menu_deep.webp"))
	bg_art.modulate = Color(1, 1, 1, 0.35)
	add_child(UI.full(bg_art))

	var head := UI.label("PILOT ROSTER", 34, Color(0.92, 0.97, 1.0), true)
	head.position = Vector2(36, 18)
	add_child(head)
	var hint := UI.label("Pick the 8 you like: press Enter or click the star. Arrows to browse. 1 and 2 play the voice lines. Esc to go back.", 14, Color(0.7, 0.8, 0.95, 0.8))
	hint.position = Vector2(38, 64)
	add_child(hint)
	count_label = UI.label("", 18, Color(1.0, 0.85, 0.3), true)
	count_label.position = Vector2(1000, 26)
	add_child(count_label)

	grid = GridContainer.new()
	grid.columns = 5              # room for 20 pilots
	grid.position = Vector2(36, 100)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	for c in Game.characters:
		grid.add_child(_make_tile(c))

	_build_detail()

	var back_style := UI.box(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.3), 1, 6, 12)
	var back := UI.button("Back", 16, back_style, UI.box(Color(1, 1, 1, 0.25), Color.WHITE, 1, 6, 12), Color(1, 1, 1, 0.8), Color.WHITE)
	back.position = Vector2(36, 668)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func(): Game.go("main_menu"))
	add_child(back)
	var copy := UI.button("Copy picks", 16, back_style, UI.box(Color(1, 1, 1, 0.25), Color.WHITE, 1, 6, 12), Color(1, 1, 1, 0.8), Color.WHITE)
	copy.position = Vector2(120, 668)
	copy.focus_mode = Control.FOCUS_NONE
	copy.pressed.connect(_copy_picks)
	add_child(copy)

	_select(Game.characters[0].id)
	_refresh_stars()
	tiles[Game.characters[0].id].grab_focus.call_deferred()


func _make_tile(c: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(100, 132)
	b.focus_mode = Control.FOCUS_ALL
	var col := Color(c.color)
	b.add_theme_stylebox_override("normal", UI.box(Color(0.06, 0.07, 0.12, 0.9), Color(col, 0.25), 2, 6))
	b.add_theme_stylebox_override("hover", UI.box(Color(0.1, 0.12, 0.2, 0.95), col, 3, 6))
	b.add_theme_stylebox_override("focus", UI.box(Color(0.1, 0.12, 0.2, 0.95), col, 3, 6))
	b.add_theme_stylebox_override("pressed", UI.box(Color(0.1, 0.12, 0.2, 0.95), col, 3, 6))
	var pic := UI.texture_rect(Game.portrait(c.id))
	pic.position = Vector2(4, 6)
	pic.size = Vector2(92, 92)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pic)
	var nm := UI.label(c.callsign.to_upper(), 13, col, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.position = Vector2(0, 104)
	nm.size = Vector2(100, 20)
	nm.clip_text = true
	nm.add_theme_font_size_override("font_size", 10 if str(c.callsign).length() > 10 else (11 if str(c.callsign).length() > 9 else 13))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(nm)
	var star := UI.label("", 22, Color(1.0, 0.85, 0.3), true, 5, Color.BLACK)
	star.position = Vector2(74, 0)
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(star)
	if Game.is_maybe(c.id):
		b.add_child(UI.maybe_tag(Vector2(5, 5)))
	b.set_meta("star", star)
	b.focus_entered.connect(func(): _select(c.id))
	b.mouse_entered.connect(func(): b.grab_focus())
	b.pressed.connect(func(): _toggle_star(c.id))
	tiles[c.id] = b
	return b


func _build_detail() -> void:
	frame = Panel.new()
	frame.position = Vector2(580, 100)
	frame.size = Vector2(670, 556)
	add_child(frame)

	d_portrait = UI.texture_rect(null)
	d_portrait.position = Vector2(20, 20)
	d_portrait.size = Vector2(220, 220)
	frame.add_child(d_portrait)

	var info := VBoxContainer.new()
	info.position = Vector2(258, 16)
	info.size = Vector2(392, 230)
	info.add_theme_constant_override("separation", 4)
	frame.add_child(info)
	d_name = UI.label("", 28, Color.WHITE, true)
	d_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(d_name)
	d_meta = UI.label("", 15, Color(0.75, 0.82, 0.95))
	d_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(d_meta)
	d_type = UI.label("", 19, Color.WHITE, true)
	info.add_child(d_type)
	d_personality = UI.label("", 15, Color(0.88, 0.9, 0.95))
	d_personality.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_personality.custom_minimum_size = Vector2(392, 0)
	info.add_child(d_personality)

	d_background = UI.label("", 14, Color(0.72, 0.76, 0.86))
	d_background.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_background.position = Vector2(20, 250)
	d_background.size = Vector2(630, 60)
	frame.add_child(d_background)

	for i in 2:
		var lb := UI.button("", 14, UI.box(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.2), 1, 6, 10),
			UI.box(Color(1, 1, 1, 0.18), Color.WHITE, 1, 6, 10), Color(0.9, 0.92, 1.0), Color.WHITE)
		lb.focus_mode = Control.FOCUS_NONE
		lb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.position = Vector2(20, 316 + i * 46)
		lb.size = Vector2(630, 40)
		var n := i + 1
		lb.pressed.connect(func(): _play_line(n))
		frame.add_child(lb)
		line_buttons.append(lb)

	d_ship = UI.texture_rect(null)
	d_ship.position = Vector2(20, 414)
	d_ship.size = Vector2(186, 124)
	frame.add_child(d_ship)
	d_ship_name = UI.label("", 18, Color.WHITE, true)
	d_ship_name.position = Vector2(222, 414)
	frame.add_child(d_ship_name)
	d_ship_desc = UI.label("", 14, Color(0.8, 0.85, 0.95))
	d_ship_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_ship_desc.position = Vector2(222, 442)
	d_ship_desc.size = Vector2(320, 96)
	frame.add_child(d_ship_desc)

	star_button = UI.button("", 16, UI.box(Color(1, 0.85, 0.3, 0.12), Color(1, 0.85, 0.3), 2, 6, 10),
		UI.box(Color(1, 0.85, 0.3, 0.35), Color(1, 0.85, 0.3), 2, 6, 10), Color(1, 0.9, 0.5), Color.WHITE, true)
	star_button.focus_mode = Control.FOCUS_NONE
	star_button.position = Vector2(554, 490)
	star_button.size = Vector2(100, 46)
	star_button.pressed.connect(func(): _toggle_star(current))
	frame.add_child(star_button)


func _select(id: String) -> void:
	if id == current:
		return
	current = id
	Audio.stop_voice()
	var c := Game.character(id)
	var col := Color(c.color)
	frame.add_theme_stylebox_override("panel", UI.box(Color(0.04, 0.05, 0.1, 0.92), col, 2, 8))
	d_portrait.texture = Game.portrait(id)
	d_ship.texture = Game.ship_art(id)
	d_name.text = "%s  \"%s\"" % [c.name, c.callsign]
	d_name.add_theme_color_override("font_color", col)
	d_meta.text = "%s   /   %s" % [c.species, c.role]
	d_type.text = c.type
	d_personality.text = c.personality
	d_background.text = c.background
	for i in 2:
		line_buttons[i].text = "  Play line %d:  \"%s\"" % [i + 1, Game.clean_line(c.lines[i])]
	d_ship_name.text = "SHIP: %s  (%s)" % [c.ship.name.to_upper(), c.ship["class"]]
	d_ship_desc.text = c.ship.description
	_refresh_stars()


func _play_line(n: int) -> void:
	Audio.play_voice(Game.voice_path(current, n))


func _toggle_star(id: String) -> void:
	if id in Game.shortlist:
		Game.shortlist.erase(id)
	else:
		Game.shortlist.append(id)
		Audio.play("ui_ok", -6.0)
	Game.save_settings()
	_refresh_stars()


func _refresh_stars() -> void:
	for id in tiles:
		tiles[id].get_meta("star").text = "*" if id in Game.shortlist else ""
	if star_button:
		star_button.text = "PICKED" if current in Game.shortlist else "PICK"
	count_label.text = "Picked %d / 8" % Game.shortlist.size()
	count_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5) if Game.shortlist.size() == 8 else Color(1.0, 0.85, 0.3))


func _copy_picks() -> void:
	var names: Array = []
	for id in Game.shortlist:
		names.append(Game.character(id).name)
	DisplayServer.clipboard_set("My 8: " + ", ".join(names))
	count_label.text = "Copied!"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		Game.go("main_menu")
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_1:
			_play_line(1)
		elif event.physical_keycode == KEY_2:
			_play_line(2)
