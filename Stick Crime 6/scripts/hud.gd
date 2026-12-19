class_name Hud
extends CanvasLayer
## Everything on screen: bars, money, heat, weapon, minimap, prompts, subtitles, notes, shop menu, pause, death screen.

var world: Node
var root: Control
var minimap: MiniMap
var bigmap: MiniMap
var money_lbl: Label
var heat_box: HBoxContainer
var weapon_lbl: Label
var prompt_lbl: Label
var sub_panel: PanelContainer
var sub_lbl: RichTextLabel
var banner: Label
var notes: VBoxContainer
var crosshair: Control
var vignette: ColorRect
var death: Control
var death_sub: Label
var shop_panel: PanelContainer
var shop_list: VBoxContainer
var shop_title: Label
var pause_menu: Control
var settings: SettingsPanel
var hint_lbl: Label
var speed_lbl: Label
var car_bar: ProgressBar
var bars := {}
var _sub_time := 0.0
var _banner_time := 0.0
var _shop_items: Array = []
var _shop_id := ""
var _hints: Array[String] = []
var _hint_t := 0.0

const PINK := Color(1.0, 0.45, 0.65)
const ORANGE := Color(1.0, 0.68, 0.3)


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vs := Shader.new()
	vs.code = """
shader_type canvas_item;
uniform float amount = 0.0;
uniform vec3 tint = vec3(0.8, 0.0, 0.05);
void fragment() {
	float d = distance(UV, vec2(0.5));
	COLOR = vec4(tint, smoothstep(0.35, 0.75, d) * amount);
}
"""
	var vm := ShaderMaterial.new()
	vm.shader = vs
	vignette.material = vm
	root.add_child(vignette)
	_build_corner()
	_build_center()
	_build_shop()
	_build_pause()
	_build_death()


func _label(text: String, size: int, color := Color.WHITE, outline := 6) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = Color(0, 0, 0, 0.9)
	ls.shadow_size = 2
	ls.shadow_color = Color(0, 0, 0, 0.5)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_corner() -> void:
	# minimap bottom-left, masked into a circle
	var mask := Control.new()
	mask.name = "MapMask"
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.anchor_top = 1.0
	mask.anchor_bottom = 1.0
	mask.offset_left = 22
	mask.offset_top = -238
	mask.offset_right = 22 + 190
	mask.offset_bottom = -48
	mask.draw.connect(func(): mask.draw_circle(mask.size * 0.5, mask.size.x * 0.5, Color.WHITE))
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mask)
	minimap = MiniMap.new()
	minimap.set_anchors_preset(Control.PRESET_FULL_RECT)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(minimap)
	# bars under the map
	var bar_box := VBoxContainer.new()
	bar_box.anchor_top = 1.0
	bar_box.anchor_bottom = 1.0
	bar_box.offset_left = 22
	bar_box.offset_top = -42
	bar_box.offset_right = 212
	bar_box.offset_bottom = -6
	bar_box.add_theme_constant_override("separation", 2)
	root.add_child(bar_box)
	var row1 := HBoxContainer.new()
	var row2 := HBoxContainer.new()
	bar_box.add_child(row1)
	bar_box.add_child(row2)
	for spec in [["health", Color(0.35, 0.9, 0.35), row1, "HEALTH"], ["stamina", Color(1, 0.85, 0.3), row1, "RUN"], ["hunger", ORANGE, row2, "FOOD"], ["thirst", Color(0.35, 0.7, 1.0), row2, "DRINK"]]:
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(93, 16)
		pb.max_value = 100
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.6)
		bg.set_corner_radius_all(3)
		var fg := StyleBoxFlat.new()
		fg.bg_color = spec[1]
		fg.set_corner_radius_all(3)
		pb.add_theme_stylebox_override("background", bg)
		pb.add_theme_stylebox_override("fill", fg)
		pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb.tooltip_text = spec[0]
		spec[2].add_child(pb)
		bars[spec[0]] = pb
		var tag := _label(spec[3], 10, Color(1, 1, 1, 0.9), 3)
		tag.set_anchors_preset(Control.PRESET_FULL_RECT)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pb.add_child(tag)
	# money + heat top-right
	money_lbl = _label("$500", 38, Color(0.55, 1.0, 0.55), 8)
	money_lbl.anchor_left = 1.0
	money_lbl.anchor_right = 1.0
	money_lbl.offset_left = -300
	money_lbl.offset_right = -24
	money_lbl.offset_top = 14
	money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(money_lbl)
	heat_box = HBoxContainer.new()
	heat_box.anchor_left = 1.0
	heat_box.anchor_right = 1.0
	heat_box.offset_left = -300
	heat_box.offset_right = -24
	heat_box.offset_top = 64
	heat_box.alignment = BoxContainer.ALIGNMENT_END
	heat_box.add_theme_constant_override("separation", 4)
	root.add_child(heat_box)
	for i in 5:
		var badge := _label("●", 30, Color(1, 1, 1, 0.18), 4)
		heat_box.add_child(badge)
	weapon_lbl = _label("FISTS", 26, Color.WHITE, 7)
	weapon_lbl.anchor_left = 1.0
	weapon_lbl.anchor_right = 1.0
	weapon_lbl.anchor_top = 1.0
	weapon_lbl.anchor_bottom = 1.0
	weapon_lbl.offset_left = -420
	weapon_lbl.offset_right = -24
	weapon_lbl.offset_top = -64
	weapon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(weapon_lbl)
	speed_lbl = _label("", 22, Color(1, 1, 1, 0.9), 6)
	speed_lbl.anchor_left = 1.0
	speed_lbl.anchor_right = 1.0
	speed_lbl.anchor_top = 1.0
	speed_lbl.anchor_bottom = 1.0
	speed_lbl.offset_left = -420
	speed_lbl.offset_right = -24
	speed_lbl.offset_top = -104
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(speed_lbl)
	car_bar = ProgressBar.new()
	car_bar.show_percentage = false
	car_bar.anchor_left = 1.0
	car_bar.anchor_right = 1.0
	car_bar.anchor_top = 1.0
	car_bar.anchor_bottom = 1.0
	car_bar.offset_left = -200
	car_bar.offset_right = -24
	car_bar.offset_top = -74
	car_bar.offset_bottom = -64
	var cbg := StyleBoxFlat.new()
	cbg.bg_color = Color(0, 0, 0, 0.6)
	var cfg := StyleBoxFlat.new()
	cfg.bg_color = Color(0.95, 0.6, 0.2)
	car_bar.add_theme_stylebox_override("background", cbg)
	car_bar.add_theme_stylebox_override("fill", cfg)
	car_bar.visible = false
	root.add_child(car_bar)
	notes = VBoxContainer.new()
	notes.anchor_left = 0.0
	notes.offset_left = 22
	notes.offset_top = 18
	notes.offset_right = 600
	notes.add_theme_constant_override("separation", 4)
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(notes)
	hint_lbl = _label("", 18, Color(1, 1, 1, 0.95), 5)
	hint_lbl.offset_left = 22
	hint_lbl.offset_top = 150
	hint_lbl.offset_right = 520
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	root.add_child(hint_lbl)


func _build_center() -> void:
	crosshair = Control.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(_draw_crosshair)
	root.add_child(crosshair)
	prompt_lbl = _label("", 22, Color.WHITE, 7)
	prompt_lbl.anchor_left = 0.5
	prompt_lbl.anchor_right = 0.5
	prompt_lbl.anchor_top = 0.5
	prompt_lbl.anchor_bottom = 0.5
	prompt_lbl.offset_left = -400
	prompt_lbl.offset_right = 400
	prompt_lbl.offset_top = 70
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(prompt_lbl)
	sub_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.55)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	sub_panel.add_theme_stylebox_override("panel", sb)
	sub_panel.anchor_left = 0.5
	sub_panel.anchor_right = 0.5
	sub_panel.anchor_top = 1.0
	sub_panel.anchor_bottom = 1.0
	sub_panel.offset_left = -380
	sub_panel.offset_right = 380
	sub_panel.offset_top = -130
	sub_panel.offset_bottom = -70
	sub_panel.visible = false
	sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sub_panel)
	sub_lbl = RichTextLabel.new()
	sub_lbl.bbcode_enabled = true
	sub_lbl.fit_content = true
	sub_lbl.add_theme_font_size_override("normal_font_size", 22)
	sub_lbl.add_theme_font_size_override("bold_font_size", 22)
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_panel.add_child(sub_lbl)
	banner = _label("", 54, Color(1.0, 0.75, 0.4), 10)
	banner.anchor_left = 0.5
	banner.anchor_right = 0.5
	banner.offset_left = -500
	banner.offset_right = 500
	banner.offset_top = 90
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.modulate.a = 0.0
	root.add_child(banner)
	bigmap = MiniMap.new()
	bigmap.big = true
	bigmap.set_anchors_preset(Control.PRESET_FULL_RECT)
	bigmap.offset_left = 60
	bigmap.offset_right = -60
	bigmap.offset_top = 60
	bigmap.offset_bottom = -60
	bigmap.visible = false
	bigmap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bigmap)


func _draw_crosshair() -> void:
	if world == null or world.player == null or world.player.in_car or world.player.dead:
		return
	var p: Player = world.player
	var gun: bool = Weapons.get_info(p.weapon)["kind"] == "gun"
	if not gun:
		crosshair.draw_circle(Vector2.ZERO, 2.5, Color(1, 1, 1, 0.6))
		return
	var gap := 5.0 if p.aiming else 11.0
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		crosshair.draw_line(d * gap, d * (gap + 8.0), Color(0, 0, 0, 0.8), 4.0)
		crosshair.draw_line(d * gap, d * (gap + 8.0), Color.WHITE, 2.0)


func _build_shop() -> void:
	shop_panel = PanelContainer.new()
	SettingsPanel.style_panel(shop_panel)
	shop_panel.anchor_left = 0.5
	shop_panel.anchor_right = 0.5
	shop_panel.anchor_top = 0.5
	shop_panel.anchor_bottom = 0.5
	shop_panel.offset_left = -270
	shop_panel.offset_right = 270
	shop_panel.offset_top = -250
	shop_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	shop_panel.visible = false
	root.add_child(shop_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	shop_panel.add_child(v)
	shop_title = _label("SHOP", 32, ORANGE, 6)
	v.add_child(shop_title)
	shop_list = VBoxContainer.new()
	shop_list.add_theme_constant_override("separation", 6)
	v.add_child(shop_list)
	var hint := _label("Click or press a number.  Esc or Q to leave.", 15, Color(1, 1, 1, 0.7), 3)
	v.add_child(hint)


func _build_pause() -> void:
	pause_menu = Control.new()
	pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_menu.visible = false
	root.add_child(pause_menu)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(dim)
	var box := VBoxContainer.new()
	box.name = "Buttons"
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -170
	box.offset_right = 170
	box.offset_top = -180
	box.add_theme_constant_override("separation", 12)
	pause_menu.add_child(box)
	var t := _label("PAUSED", 56, PINK, 10)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	for pair in [["Resume", _resume], ["Settings", _open_settings], ["Controls", _show_controls], ["Quit to Menu", _quit_to_menu]]:
		var b := Button.new()
		b.text = pair[0]
		SettingsPanel.style_button(b)
		b.pressed.connect(pair[1])
		box.add_child(b)
	var help := _label("", 17, Color(1, 1, 1, 0.92), 4)
	help.name = "Help"
	help.anchor_left = 0.5
	help.anchor_right = 0.5
	help.anchor_top = 0.5
	help.offset_left = 200
	help.offset_right = 640
	help.offset_top = -170
	help.visible = false
	help.text = CONTROLS_TEXT
	pause_menu.add_child(help)
	settings = SettingsPanel.new()
	settings.anchor_left = 0.5
	settings.anchor_right = 0.5
	settings.anchor_top = 0.5
	settings.anchor_bottom = 0.5
	settings.offset_left = -280
	settings.offset_top = -260
	settings.visible = false
	settings.closed.connect(_settings_closed)
	pause_menu.add_child(settings)


const CONTROLS_TEXT := """ON FOOT
  WASD move      Shift run      Space jump
  Mouse look     Left click attack / shoot
  Right click aim (guns)     1-6 or wheel: weapons
  E talk / use      Q shop      T chat with partner
  F get in a car (or pull the driver out)
IN A CAR
  W gas   S brake / reverse   A D steer
  Space handbrake      H horn      F get out
ANYWHERE
  M or Tab map      Esc pause"""


func _build_death() -> void:
	death = Control.new()
	death.set_anchors_preset(Control.PRESET_FULL_RECT)
	death.visible = false
	death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(death)
	var dim := ColorRect.new()
	dim.color = Color(0.2, 0.0, 0.02, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death.add_child(dim)
	var big := _label("FLATLINED", 96, Color(0.95, 0.1, 0.15), 14)
	big.set_anchors_preset(Control.PRESET_CENTER)
	big.offset_left = -500
	big.offset_right = 500
	big.offset_top = -80
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death.add_child(big)
	death_sub = _label("", 24, Color.WHITE, 6)
	death_sub.set_anchors_preset(Control.PRESET_CENTER)
	death_sub.offset_left = -500
	death_sub.offset_right = 500
	death_sub.offset_top = 40
	death_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death.add_child(death_sub)


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	var p: Player = world.player
	bars["health"].value = p.health / p.max_health * 100.0
	bars["stamina"].value = p.stamina / p.max_stamina * 100.0
	bars["hunger"].value = p.hunger
	bars["thirst"].value = p.thirst
	for k in ["hunger", "thirst"]:
		bars[k].modulate = Color(1, 0.4, 0.4) if bars[k].value < 15.0 and fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.0 else Color.WHITE
	money_lbl.text = "$%s" % _commas(p.money)
	var heat: int = world.heat
	for i in heat_box.get_child_count():
		var b: Label = heat_box.get_child(i)
		var on := i < heat
		var flash := fmod(Time.get_ticks_msec() / 250.0, 2.0) < 1.0
		b.label_settings.font_color = (Color(1, 0.2, 0.25) if flash else Color(0.3, 0.5, 1.0)) if on else Color(1, 1, 1, 0.15)
	var info := Weapons.get_info(p.weapon)
	if p.in_car:
		var car: Car = p.in_car
		weapon_lbl.text = car.model.to_upper()
		speed_lbl.text = "%d mph" % int(absf(car.speed()) * 2.237)
		car_bar.visible = true
		car_bar.value = car.health / car.max_health * 100.0
	else:
		speed_lbl.text = ""
		car_bar.visible = false
		weapon_lbl.text = info["name"].to_upper() + (("   %d" % p.ammo.get(p.weapon, 0)) if info["kind"] == "gun" else "")
	crosshair.queue_redraw()
	var hurt := p.hurt_flash()
	var low := clampf(1.0 - p.health / (p.max_health * 0.35), 0.0, 1.0) * (0.55 + 0.25 * sin(Time.get_ticks_msec() * 0.006))
	(vignette.material as ShaderMaterial).set_shader_parameter("amount", maxf(hurt * 1.6, low))
	if _sub_time > 0.0:
		_sub_time -= delta
		if _sub_time <= 0.0:
			sub_panel.visible = false
	if _banner_time > 0.0:
		_banner_time -= delta
		banner.modulate.a = clampf(_banner_time, 0.0, 1.0)
	bigmap.visible = Input.is_action_pressed("map") and not get_tree().paused and not shop_panel.visible
	if _hint_t > 0.0:
		_hint_t -= delta
		hint_lbl.modulate.a = clampf(_hint_t * 1.5, 0.0, 1.0)
		if _hint_t <= 0.0:
			_next_hint()


func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func set_prompt(text: String) -> void:
	prompt_lbl.text = text


func show_subtitle(who: String, text: String, secs: float) -> void:
	sub_lbl.text = "[b][color=#ff9ec4]%s:[/color][/b] %s" % [who, text]
	sub_panel.visible = true
	_sub_time = secs


func show_banner(text: String) -> void:
	banner.text = text
	_banner_time = 3.5
	banner.modulate.a = 1.0


func notify(text: String, color := Color.WHITE) -> void:
	var l := _label(text, 20, color, 6)
	notes.add_child(l)
	var t := l.create_tween()
	t.tween_interval(3.5)
	t.tween_property(l, "modulate:a", 0.0, 0.8)
	t.tween_callback(l.queue_free)
	while notes.get_child_count() > 5:
		notes.get_child(0).free()


func queue_hints(list: Array[String]) -> void:
	_hints = list
	_next_hint()


func _next_hint() -> void:
	if _hints.is_empty():
		hint_lbl.text = ""
		return
	hint_lbl.text = _hints.pop_front()
	_hint_t = 7.0
	hint_lbl.modulate.a = 1.0


# ------------------------------------------------------------------ shop

func open_shop(id: String, can_rob: bool) -> void:
	_shop_id = id
	var data: Dictionary = MapData.SHOPS[id]
	shop_title.text = data["title"].to_upper()
	for c in shop_list.get_children():
		c.queue_free()
	_shop_items = data["items"].duplicate()
	if can_rob:
		_shop_items.append({"name": "Rob the register (you have a gun)", "price": 0, "rob": true})
	var i := 0
	for item in _shop_items:
		i += 1
		var b := Button.new()
		var owned: bool = item.has("weapon") and world.player.weapons.has(item["weapon"])
		var price: String = ("$%d" % item["price"]) if item["price"] > 0 else ""
		b.text = "%d.  %s%s   %s" % [i, item["name"], "  (owned)" if owned else "", price]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		SettingsPanel.style_button(b, Color(1.0, 0.68, 0.3) if not item.get("rob", false) else Color(1, 0.25, 0.3))
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(_buy.bind(item))
		shop_list.add_child(b)
	shop_panel.visible = true
	world.player.controls_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_shop() -> void:
	shop_panel.visible = false
	world.player.controls_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Audio.play("ui_back", -6.0)


func _buy(item: Dictionary) -> void:
	world.buy(_shop_id, item)
	if item.get("rob", false):
		close_shop()
	else:
		open_shop(_shop_id, false)


func _unhandled_input(event: InputEvent) -> void:
	if shop_panel.visible:
		if event.is_action_pressed("pause") or event.is_action_pressed("shop"):
			close_shop()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var n: int = event.physical_keycode - KEY_1
			if n >= 0 and n < _shop_items.size():
				_buy(_shop_items[n])
				get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and not death.visible:
		if get_tree().paused:
			_resume()
		else:
			_pause()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ pause

func _pause() -> void:
	get_tree().paused = true
	pause_menu.visible = true
	pause_menu.get_node("Buttons").visible = true
	pause_menu.get_node("Help").visible = false
	settings.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.play("ui")


func _resume() -> void:
	get_tree().paused = false
	pause_menu.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	world.apply_settings()


func _open_settings() -> void:
	pause_menu.get_node("Buttons").visible = false
	pause_menu.get_node("Help").visible = false
	settings.visible = true
	Audio.play("ui")


func _settings_closed() -> void:
	settings.visible = false
	pause_menu.get_node("Buttons").visible = true


func _show_controls() -> void:
	var h: Label = pause_menu.get_node("Help")
	h.visible = not h.visible
	Audio.play("ui")


func _quit_to_menu() -> void:
	get_tree().paused = false
	Audio.stop_voice()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func show_death(text: String) -> void:
	death.visible = true
	death_sub.text = text
	death.modulate.a = 0.0
	var t := death.create_tween()
	t.tween_property(death, "modulate:a", 1.0, 0.8)


func hide_death() -> void:
	death.visible = false
