extends Control
## Title screen: a painted Keys sunset, the menu, settings (partner swap) and the controls list.
## The theme song plays if a file is dropped in assets/music/ (menu_theme.ogg, .mp3 or .wav).

var _t := 0.0
var _buttons: VBoxContainer
var _settings: SettingsPanel
var _controls: PanelContainer
var _bg: Control

const MUSIC := ["res://assets/music/menu_theme.ogg", "res://assets/music/menu_theme.mp3", "res://assets/music/menu_theme.wav"]


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	_bg = Control.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.draw.connect(_draw_bg)
	add_child(_bg)
	# title
	var title := Label.new()
	title.text = "STICK CRIME"
	var ls := LabelSettings.new()
	ls.font_size = 92
	ls.font_color = Color(1, 1, 1)
	ls.outline_size = 22
	ls.outline_color = Color(0.95, 0.25, 0.55)
	ls.shadow_size = 12
	ls.shadow_color = Color(0.2, 0.0, 0.25, 0.7)
	ls.shadow_offset = Vector2(6, 8)
	title.label_settings = ls
	title.position = Vector2(70, 60)
	add_child(title)
	var six := Label.new()
	six.text = "6"
	var ls6 := LabelSettings.new()
	ls6.font_size = 190
	ls6.font_color = Color(1.0, 0.72, 0.25)
	ls6.outline_size = 26
	ls6.outline_color = Color(0.95, 0.25, 0.55)
	ls6.shadow_size = 14
	ls6.shadow_color = Color(0.2, 0.0, 0.25, 0.7)
	ls6.shadow_offset = Vector2(8, 10)
	six.label_settings = ls6
	six.name = "Six"
	six.position = Vector2(690, 0)
	add_child(six)
	var tag := Label.new()
	tag.text = "THE KEYS.  STICKS.  CRIME."
	var lst := LabelSettings.new()
	lst.font_size = 24
	lst.font_color = Color(1, 0.95, 0.85)
	lst.outline_size = 8
	lst.outline_color = Color(0.25, 0.05, 0.3)
	tag.label_settings = lst
	tag.position = Vector2(78, 178)
	add_child(tag)
	_buttons = VBoxContainer.new()
	_buttons.position = Vector2(80, 270)
	_buttons.custom_minimum_size = Vector2(320, 0)
	_buttons.add_theme_constant_override("separation", 14)
	add_child(_buttons)
	for pair in [["PLAY", _play], ["SETTINGS", _open_settings], ["CONTROLS", _open_controls], ["QUIT", _quit]]:
		var b := Button.new()
		b.text = pair[0]
		SettingsPanel.style_button(b)
		b.add_theme_font_size_override("font_size", 28)
		b.pressed.connect(pair[1])
		b.mouse_entered.connect(func(): Audio.play("ui", -12.0))
		_buttons.add_child(b)
	var partner := Label.new()
	partner.name = "PartnerNote"
	var lsp := LabelSettings.new()
	lsp.font_size = 18
	lsp.font_color = Color(1, 1, 1, 0.9)
	lsp.outline_size = 6
	lsp.outline_color = Color(0, 0, 0, 0.8)
	partner.label_settings = lsp
	partner.position = Vector2(82, 560)
	add_child(partner)
	_settings = SettingsPanel.new()
	_settings.position = Vector2(80, 210)
	_settings.visible = false
	_settings.closed.connect(_close_panels)
	add_child(_settings)
	_controls = PanelContainer.new()
	SettingsPanel.style_panel(_controls)
	_controls.position = Vector2(80, 250)
	_controls.visible = false
	var cl := Label.new()
	cl.text = Hud.CONTROLS_TEXT + "\n\nClick to go back."
	cl.add_theme_font_size_override("font_size", 19)
	_controls.add_child(cl)
	_controls.gui_input.connect(_controls_click)
	add_child(_controls)
	var ver := Label.new()
	ver.text = "rough draft  ·  a stickman parody, not affiliated with anyone"
	ver.add_theme_font_size_override("font_size", 14)
	ver.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_left = 14
	ver.offset_top = -28
	add_child(ver)
	_refresh_partner_note()
	Game.settings_changed.connect(_refresh_partner_note)
	for m in MUSIC:
		if ResourceLoader.exists(m):
			Audio.play_music(m)
			break
	(_buttons.get_child(0) as Button).grab_focus()


func _refresh_partner_note() -> void:
	var n: Label = get_node_or_null("PartnerNote")
	if n:
		n.text = "Riding with you: %s   (change in Settings)" % Game.PARTNERS[Game.partner]["name"]


func _process(delta: float) -> void:
	_t += delta
	_bg.queue_redraw()
	var six: Label = get_node("Six")
	six.rotation = sin(_t * 1.3) * 0.04
	six.scale = Vector2.ONE * (1.0 + sin(_t * 2.6) * 0.02)


func _play() -> void:
	Audio.play("ui")
	Audio.stop_music()
	get_tree().change_scene_to_file("res://scenes/world.tscn")


func _open_settings() -> void:
	Audio.play("ui")
	_buttons.visible = false
	_settings.visible = true


func _open_controls() -> void:
	Audio.play("ui")
	_buttons.visible = false
	_controls.visible = true


func _close_panels() -> void:
	_settings.visible = false
	_controls.visible = false
	_buttons.visible = true
	(_buttons.get_child(0) as Button).grab_focus()


func _controls_click(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_close_panels()


func _quit() -> void:
	get_tree().quit()


# ------------------------------------------------------------------ the painted background

func _draw_bg() -> void:
	var s := _bg.size
	var horizon := s.y * 0.62
	# sky gradient: deep purple to hot pink to orange at the horizon
	var top := Color(0.16, 0.08, 0.35)
	var mid := Color(0.95, 0.3, 0.55)
	var low := Color(1.0, 0.68, 0.32)
	_bg.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, horizon * 0.55), Vector2(0, horizon * 0.55)]),
		PackedColorArray([top, top, mid, mid]))
	_bg.draw_polygon(PackedVector2Array([Vector2(0, horizon * 0.55), Vector2(s.x, horizon * 0.55), Vector2(s.x, horizon), Vector2(0, horizon)]),
		PackedColorArray([mid, mid, low, low]))
	# the sun, sliced by bars
	var sun_c := Vector2(s.x * 0.68, horizon - 20)
	var sun_r := s.y * 0.24
	_bg.draw_circle(sun_c, sun_r, Color(1.0, 0.85, 0.35))
	_bg.draw_circle(sun_c + Vector2(0, sun_r * 0.35), sun_r * 0.85, Color(1.0, 0.55, 0.3, 0.5))
	for k in 6:
		var y := sun_c.y + sun_r * (0.05 + k * 0.16)
		_bg.draw_rect(Rect2(sun_c.x - sun_r, y, sun_r * 2.0, 3.0 + k * 2.2), mid.lerp(low, 0.6))
	# sea
	var sea_top := Color(0.95, 0.45, 0.45)
	var sea_low := Color(0.12, 0.2, 0.42)
	_bg.draw_polygon(PackedVector2Array([Vector2(0, horizon), Vector2(s.x, horizon), Vector2(s.x, s.y), Vector2(0, s.y)]),
		PackedColorArray([sea_top, sea_top, sea_low, sea_low]))
	for k in 14:
		var y2 := horizon + 8 + k * k * 1.9
		var w := 40.0 + k * 22.0
		var x := sun_c.x + sin(_t * 0.8 + k) * 16.0
		_bg.draw_line(Vector2(x - w, y2), Vector2(x + w, y2), Color(1, 0.8, 0.5, 0.55 - k * 0.03), 2.0 + k * 0.25)
	# island silhouette with palms
	var isl := Color(0.12, 0.04, 0.16)
	var pts := PackedVector2Array()
	pts.append(Vector2(s.x * 0.35, horizon + 4))
	for i in 21:
		var a := float(i) / 20.0
		pts.append(Vector2(lerpf(s.x * 0.35, s.x * 1.05, a), horizon - sin(a * PI) * 38.0 + 4))
	_bg.draw_colored_polygon(pts, isl)
	for px in [0.47, 0.58, 0.83, 0.93]:
		_palm(Vector2(s.x * px, horizon - 20), 110.0 + px * 40.0, isl, px * 5.0)
	# two stick figures on the shore
	_stick(Vector2(s.x * 0.73, horizon - 24), 70.0, isl, 0.0)
	_stick(Vector2(s.x * 0.765, horizon - 26), 64.0, isl, 1.0)


func _palm(base: Vector2, h: float, c: Color, seed_f: float) -> void:
	var sway := sin(_t * 0.9 + seed_f) * 6.0
	var top := base + Vector2(20.0 + sway, -h)
	var prev := base
	for i in 8:
		var a := float(i + 1) / 8.0
		var p := base.lerp(top, a) + Vector2(sin(a * PI) * -12.0, 0)
		_bg.draw_line(prev, p, c, 9.0 - a * 4.0)
		prev = p
	for k in 7:
		var ang := -PI * 0.95 + k * (PI * 0.95 / 6.0) + sin(_t + k + seed_f) * 0.05
		var tip := top + Vector2(cos(ang), sin(ang) * 0.6 + 0.35) * 70.0
		var midp := top.lerp(tip, 0.5) + Vector2(0, -14)
		_bg.draw_polyline(PackedVector2Array([top, midp, tip]), c, 6.0)


func _stick(feet: Vector2, h: float, c: Color, ph: float) -> void:
	var hip := feet + Vector2(0, -h * 0.48)
	var neck := feet + Vector2(0, -h * 0.85)
	var w := 5.0
	_bg.draw_line(feet + Vector2(-h * 0.12, 0), hip, c, w)
	_bg.draw_line(feet + Vector2(h * 0.1, 0), hip, c, w)
	_bg.draw_line(hip, neck, c, w)
	var wave := sin(_t * 3.0 + ph) * 0.3
	_bg.draw_line(neck, neck + Vector2(-h * 0.25, h * 0.25), c, w)
	_bg.draw_line(neck, neck + Vector2(h * 0.22, -h * (0.2 + wave * 0.3)), c, w)
	_bg.draw_circle(neck + Vector2(0, -h * 0.12), h * 0.11, c)
