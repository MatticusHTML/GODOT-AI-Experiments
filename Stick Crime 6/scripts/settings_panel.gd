class_name SettingsPanel
extends PanelContainer
## Settings, used by the main menu and the pause menu. Changes save straight away.

signal closed

var _partner_buttons := {}


static func style_panel(p: Control, c := Color(0.06, 0.05, 0.1, 0.92)) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.border_color = Color(1.0, 0.45, 0.65)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", sb)


static func style_button(b: Button, accent := Color(1.0, 0.45, 0.65)) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.1, 0.18, 0.9) if state == "normal" else (accent if state != "focus" else Color(0.12, 0.1, 0.18, 0.9))
		sb.border_color = accent
		sb.set_border_width_all(2 if state != "focus" else 3)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(10)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_hover_color", Color(0.05, 0.03, 0.08))
	b.add_theme_color_override("font_pressed_color", Color(0.05, 0.03, 0.08))
	b.add_theme_font_size_override("font_size", 22)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	style_panel(self)
	custom_minimum_size = Vector2(560, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.7, 0.3))
	v.add_child(title)
	# partner choice
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	v.add_child(prow)
	prow.add_child(_label("Your partner"))
	for id in Game.PARTNERS:
		var b := Button.new()
		b.toggle_mode = true
		b.text = Game.PARTNERS[id]["name"]
		b.custom_minimum_size = Vector2(110, 0)
		style_button(b)
		b.pressed.connect(_pick_partner.bind(id))
		prow.add_child(b)
		_partner_buttons[id] = b
	var blurb := Label.new()
	blurb.name = "Blurb"
	blurb.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	blurb.add_theme_font_size_override("font_size", 16)
	v.add_child(blurb)
	_refresh_partner()
	v.add_child(_slider("Master volume", Game.master_volume, _set_master))
	v.add_child(_slider("Voices", Game.voice_volume, _set_voice))
	v.add_child(_slider("Mouse speed", Game.mouse_sens / 2.0, _set_mouse))
	v.add_child(_check("Invert mouse up/down", Game.invert_y, _set_invert))
	v.add_child(_check("Blood", Game.blood, _set_blood))
	v.add_child(_check("Full screen", Game.fullscreen, _set_full))
	var back := Button.new()
	back.text = "Back"
	style_button(back)
	back.pressed.connect(_back)
	v.add_child(back)


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(190, 0)
	l.add_theme_font_size_override("font_size", 20)
	return l


func _slider(t: String, value: float, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_child(_label(t))
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(280, 28)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(on_change)
	row.add_child(s)
	return row


func _check(t: String, value: bool, on_change: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = t
	c.button_pressed = value
	c.add_theme_font_size_override("font_size", 20)
	c.toggled.connect(on_change)
	return c


func _pick_partner(id: String) -> void:
	Game.partner = id
	Game.save()
	Audio.play("ui")
	_refresh_partner()


func _refresh_partner() -> void:
	for id in _partner_buttons:
		_partner_buttons[id].button_pressed = id == Game.partner
	var blurb: Label = find_child("Blurb", true, false)
	if blurb:
		blurb.text = Game.PARTNERS[Game.partner]["name"] + ": " + Game.PARTNERS[Game.partner]["blurb"]


func _set_master(x: float) -> void:
	Game.master_volume = x
	Game.save()


func _set_voice(x: float) -> void:
	Game.voice_volume = x
	Game.save()


func _set_mouse(x: float) -> void:
	Game.mouse_sens = maxf(0.1, x * 2.0)
	Game.save()


func _set_invert(on: bool) -> void:
	Game.invert_y = on
	Game.save()


func _set_blood(on: bool) -> void:
	Game.blood = on
	Game.save()


func _set_full(on: bool) -> void:
	Game.fullscreen = on
	Game.save()


func _back() -> void:
	Audio.play("ui_back")
	closed.emit()
