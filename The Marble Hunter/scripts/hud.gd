class_name Hud
extends CanvasLayer
## Everything drawn on top of the 3D view: time, marbles left, dash meter, messages.

signal retry_pressed
signal menu_pressed
signal resume_pressed
signal escape_pressed

const VIGNETTE := """
shader_type canvas_item;
uniform float danger = 0.0;
void fragment() {
	vec2 uv = UV - 0.5;
	float v = smoothstep(0.25, 0.85, length(uv * vec2(1.0, 0.8)));
	vec3 c = mix(vec3(0.0), vec3(0.55, 0.0, 0.0), danger);
	COLOR = vec4(c, v * (0.55 + danger * 0.4));
}
"""

var time_label: Label
var left_label: Label
var dash_bar: ProgressBar
var banner_label: Label
var toast_label: Label
var vign_mat: ShaderMaterial
var over_panel: Control
var over_time: Label
var over_best: Label
var pause_panel: Control

var _banner_t := 0.0
var _toast_t := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var vign := ColorRect.new()
	vign.set_anchors_preset(Control.PRESET_FULL_RECT)
	vign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = VIGNETTE
	vign_mat = ShaderMaterial.new()
	vign_mat.shader = sh
	vign.material = vign_mat
	root.add_child(vign)

	time_label = _label(root, "0:00", 34, Color(0.95, 0.9, 0.85))
	time_label.position = Vector2(26, 14)
	var small := _label(root, "SURVIVED", 13, Color(0.7, 0.3, 0.3))
	small.position = Vector2(28, 8)
	time_label.position = Vector2(26, 22)

	left_label = _label(root, "", 22, Color(0.9, 0.85, 0.8))
	left_label.anchor_left = 1.0
	left_label.anchor_right = 1.0
	left_label.offset_left = -360.0
	left_label.offset_right = -26.0
	left_label.offset_top = 18.0
	left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	dash_bar = ProgressBar.new()
	dash_bar.min_value = 0.0
	dash_bar.max_value = 1.0
	dash_bar.show_percentage = false
	dash_bar.anchor_left = 0.5
	dash_bar.anchor_right = 0.5
	dash_bar.anchor_top = 1.0
	dash_bar.anchor_bottom = 1.0
	dash_bar.offset_left = -110.0
	dash_bar.offset_right = 110.0
	dash_bar.offset_top = -44.0
	dash_bar.offset_bottom = -30.0
	dash_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.05, 0.08, 0.7)
	back.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.3, 0.8, 1.0)
	fill.set_corner_radius_all(6)
	dash_bar.add_theme_stylebox_override("background", back)
	dash_bar.add_theme_stylebox_override("fill", fill)
	root.add_child(dash_bar)
	var dash_text := _label(root, "SPACE  dash", 13, Color(0.7, 0.8, 0.9))
	dash_text.anchor_left = 0.5
	dash_text.anchor_right = 0.5
	dash_text.anchor_top = 1.0
	dash_text.anchor_bottom = 1.0
	dash_text.offset_left = -110.0
	dash_text.offset_right = 110.0
	dash_text.offset_top = -70.0
	dash_text.offset_bottom = -46.0
	dash_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	banner_label = _label(root, "", 64, Color(0.85, 0.1, 0.1))
	banner_label.anchor_right = 1.0
	banner_label.anchor_top = 0.14
	banner_label.anchor_bottom = 0.34
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner_label.modulate.a = 0.0

	toast_label = _label(root, "", 24, Color(0.95, 0.8, 0.7))
	toast_label.anchor_right = 1.0
	toast_label.anchor_top = 0.78
	toast_label.anchor_bottom = 0.86
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.modulate.a = 0.0

	over_panel = _make_panel(root)
	var box := over_panel.get_node("Center/Box") as VBoxContainer
	var t := _label(box, "THE HUNTER GOT YOU", 54, Color(0.85, 0.1, 0.1))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_time = _label(box, "", 30, Color(0.95, 0.9, 0.85))
	over_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_best = _label(box, "", 22, Color(0.8, 0.7, 0.6))
	over_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(box, "Try again  (R)", func(): retry_pressed.emit())
	_button(box, "Main menu  (M)", func(): menu_pressed.emit())

	pause_panel = _make_panel(root)
	var pbox := pause_panel.get_node("Center/Box") as VBoxContainer
	var pt := _label(pbox, "PAUSED", 54, Color(0.9, 0.85, 0.8))
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(pbox, "Resume  (Esc)", func(): resume_pressed.emit())
	_button(pbox, "Restart  (R)", func(): retry_pressed.emit())
	_button(pbox, "Main menu  (M)", func(): menu_pressed.emit())


func _make_panel(root: Control) -> Control:
	var panel := ColorRect.new()
	panel.color = Color(0.0, 0.0, 0.0, 0.62)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.visible = false
	root.add_child(panel)
	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(center)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	return panel


func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", maxi(2, size / 8))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 52)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func set_time(seconds: float) -> void:
	var s := int(seconds)
	time_label.text = "%d:%02d" % [s / 60, s % 60]


func set_left(n: int) -> void:
	left_label.text = "Marbles still rolling: %d" % n


func set_dash(frac: float) -> void:
	dash_bar.value = frac
	var fill := dash_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill:
		fill.bg_color = Color(0.3, 0.8, 1.0) if frac >= 1.0 else Color(0.25, 0.35, 0.45)


func set_danger(v: float) -> void:
	vign_mat.set_shader_parameter("danger", v)


func banner(text: String, seconds: float) -> void:
	banner_label.text = text
	banner_label.modulate.a = 1.0
	_banner_t = seconds


func toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	_toast_t = 3.0


func show_game_over(seconds: float, best: float, new_best: bool) -> void:
	var s := int(seconds)
	over_time.text = "You lasted %d:%02d" % [s / 60, s % 60]
	var b := int(best)
	if new_best:
		over_best.text = "New best time!"
	else:
		over_best.text = "Best: %d:%02d" % [b / 60, b % 60]
	over_panel.visible = true


func show_pause(on: bool) -> void:
	pause_panel.visible = on


func _process(delta: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t < 1.0:
			banner_label.modulate.a = maxf(_banner_t, 0.0)
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t < 1.0:
			toast_label.modulate.a = maxf(_toast_t, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_ESCAPE:
			escape_pressed.emit()
		KEY_R:
			retry_pressed.emit()
		KEY_M:
			if over_panel.visible or pause_panel.visible:
				menu_pressed.emit()
