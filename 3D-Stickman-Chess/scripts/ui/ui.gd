## All the 2D screens: main menu, how to play, settings, in-game HUD, pause, promotion, game over.
class_name GameUI
extends CanvasLayer

signal play_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal promotion_picked(piece_type: int)
signal settings_changed

const GOLD := Color(0.93, 0.78, 0.45)
const NAMES := {1: "Pawn", 2: "Knight", 3: "Bishop", 4: "Rook", 5: "Queen", 6: "King"}

var audio: GameAudio
var settings := {"music": 0.6, "sfx": 0.8, "auto_camera": true, "fullscreen": false,
	# Laptops with built-in graphics start on the lighter setting so the game stays smooth.
	"fancy": RenderingServer.get_video_adapter_type() != RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU}

var _root := Control.new()
var _screens := {}
var _turn_label: Label
var _alert_label: Label
var _hover_label: Label
var _fallen := {}
var _over_title: Label
var _over_line: Label
var _font := SystemFont.new()


static func team_name(team: int) -> String:
	return "The Shadows" if team == ChessRules.BLACK else "The Holy Warriors"


func build() -> void:
	_font.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "serif"])
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)
	_build_hud()
	_build_menu()
	_build_how()
	_build_settings()
	_build_pause()
	_build_promotion()
	_build_game_over()


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = _font
	t.default_font_size = 22
	t.set_stylebox("normal", "Button", _box(Color(0.06, 0.05, 0.08, 0.82), Color(GOLD, 0.45)))
	t.set_stylebox("hover", "Button", _box(Color(0.16, 0.11, 0.2, 0.92), GOLD))
	t.set_stylebox("focus", "Button", _box(Color(0.16, 0.11, 0.2, 0.55), GOLD))
	t.set_stylebox("pressed", "Button", _box(Color(0.25, 0.17, 0.08, 0.95), GOLD))
	t.set_color("font_color", "Button", Color(0.88, 0.84, 0.76))
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", GOLD)
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.03, 0.025, 0.045, 0.88), Color(GOLD, 0.35), 26))
	return t


func _box(bg: Color, border: Color, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(pad)
	return s


func _label(text: String, size: int, color := Color(0.88, 0.84, 0.76)) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(280, 50)
	b.pressed.connect(func():
		audio.play("ui_click")
		action.call())
	b.mouse_entered.connect(func(): audio.play("ui_hover"))
	parent.add_child(b)
	return b


## A centered panel with a vertical list inside. Returns the list.
func _screen(id: String, framed := true) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	if framed:
		var panel := PanelContainer.new()
		center.add_child(panel)
		panel.add_child(list)
	else:
		center.add_child(list)
	center.visible = false
	_screens[id] = center
	return list


func show_screen(id: String) -> void:
	for key: String in _screens:
		_screens[key].visible = key == id or (key == "hud" and id not in ["menu", "how", "settings"])
	if id != "hud" and _screens.has(id):
		var first: Button = _find_button(_screens[id])
		if first:
			first.grab_focus.call_deferred()


func _find_button(n: Node) -> Button:
	if n is Button:
		return n
	for c in n.get_children():
		var b := _find_button(c)
		if b:
			return b
	return null


func _build_menu() -> void:
	var v := _screen("menu", false)
	v.add_child(_label("STICKMAN CHESS", 92, GOLD))
	v.add_child(_label("Shadows  vs  Holy Warriors", 34, Color(0.72, 0.58, 0.95)))
	var gap := Control.new()
	gap.custom_minimum_size.y = 34
	v.add_child(gap)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(buttons)
	_button(buttons, "Play", func(): play_pressed.emit())
	_button(buttons, "How to Play", func(): show_screen("how"))
	_button(buttons, "Settings", func(): show_screen("settings"))
	_button(buttons, "Quit", func(): get_tree().quit())


func _build_how() -> void:
	var v := _screen("how")
	v.add_child(_label("How to Play", 44, GOLD))
	var lines := [
		"Two players, one PC. Take turns. The Shadows always move first.",
		"",
		"Mouse:  click a piece, then click a glowing square.",
		"Hold right mouse and drag to look around. Scroll to zoom.",
		"",
		"Keyboard:  arrow keys to move the cursor, Enter to pick, Backspace to cancel.",
		"Controller:  d-pad to move the cursor, A to pick, B to cancel. Pass it over!",
		"",
		"U  undo a move          C  camera back to the current player",
		"Esc or Start  pause menu          F11  fullscreen",
		"",
		"Green dot = you can move there.   Red square = you can smash that piece.",
	]
	v.add_child(_label("\n".join(lines), 22))
	var b := _button(v, "Back", func(): show_screen("menu"))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _build_settings() -> void:
	var v := _screen("settings")
	v.add_child(_label("Settings", 44, GOLD))
	_slider(v, "Music", "music")
	_slider(v, "Sound effects and ambience", "sfx")
	_check(v, "Camera swings to the current player", "auto_camera")
	_check(v, "Fullscreen", "fullscreen")
	_check(v, "Fancy graphics (fog and extra shadows, needs a stronger PC)", "fancy")
	var b := _button(v, "Back", func(): show_screen("menu"))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _slider(parent: Node, text: String, key: String) -> void:
	parent.add_child(_label(text, 22))
	var s := HSlider.new()
	s.name = key
	s.max_value = 1.0
	s.step = 0.05
	s.custom_minimum_size = Vector2(380, 28)
	s.value = settings[key]
	s.value_changed.connect(func(value: float):
		settings[key] = value
		settings_changed.emit())
	parent.add_child(s)


func _check(parent: Node, text: String, key: String) -> void:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = settings[key]
	c.toggled.connect(func(on: bool):
		settings[key] = on
		settings_changed.emit())
	parent.add_child(c)


func _build_hud() -> void:
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	_root.add_child(hud)
	_screens["hud"] = hud

	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 14
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top)
	_turn_label = _label("", 42, GOLD)
	top.add_child(_turn_label)
	_alert_label = _label("", 34, Color(1.0, 0.25, 0.2))
	top.add_child(_alert_label)
	_hover_label = _label("", 24, GOLD)
	top.add_child(_hover_label)

	for team in [ChessRules.BLACK, ChessRules.WHITE]:
		var l := _label("", 19)
		var left: bool = team == ChessRules.BLACK
		l.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if left else Control.PRESET_TOP_RIGHT)
		l.grow_horizontal = Control.GROW_DIRECTION_END if left else Control.GROW_DIRECTION_BEGIN
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
		l.offset_top = 20
		if left:
			l.offset_left = 22
		else:
			l.offset_right = -22
		hud.add_child(l)
		_fallen[team] = l

	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -10
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom)
	bottom.add_child(_label("Right-drag: look around     Scroll: zoom     U: undo     C: reset camera     Esc: menu", 17, Color(0.7, 0.68, 0.64)))


func set_turn(team: int, alert: String) -> void:
	_turn_label.text = team_name(team) + " to move"
	_turn_label.add_theme_color_override("font_color", Color(0.75, 0.55, 1.0) if team == ChessRules.BLACK else GOLD)
	_alert_label.text = alert


func set_banner(text: String) -> void:
	_turn_label.text = text
	_alert_label.text = ""


func set_fallen(team: int, types: Array) -> void:
	var lines := PackedStringArray([team_name(team), "Fallen:" if types.size() else ""])
	var counts := {}
	for t: int in types:
		counts[t] = counts.get(t, 0) + 1
	for t: int in [5, 4, 3, 2, 1]:
		if counts.has(t):
			lines.append("%s x%d" % [NAMES[t], counts[t]])
	_fallen[team].text = "\n".join(lines)


func set_hover(piece: int) -> void:
	if piece == 0:
		_hover_label.text = ""
	else:
		var team := ChessRules.color_of(piece)
		_hover_label.text = "%s  (%s)" % [NAMES[ChessRules.type_of(piece)], team_name(team)]


func _build_pause() -> void:
	var v := _screen("pause")
	v.add_child(_label("Paused", 48, GOLD))
	_button(v, "Resume", func(): resume_pressed.emit())
	_button(v, "Restart Game", func(): restart_pressed.emit())
	_button(v, "Main Menu", func(): menu_pressed.emit())


func _build_promotion() -> void:
	var v := _screen("promotion")
	v.add_child(_label("Your pawn made it across!", 38, GOLD))
	v.add_child(_label("Choose what it becomes", 24))
	for t: int in [5, 4, 3, 2]:
		_button(v, NAMES[t], func(): promotion_picked.emit(t))


func _build_game_over() -> void:
	var v := _screen("over")
	_over_title = _label("", 58, GOLD)
	v.add_child(_over_title)
	_over_line = _label("", 28)
	v.add_child(_over_line)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(buttons)
	_button(buttons, "Play Again", func(): restart_pressed.emit())
	_button(buttons, "Main Menu", func(): menu_pressed.emit())


func show_game_over(title: String, line: String) -> void:
	_over_title.text = title
	_over_line.text = line
	show_screen("over")
