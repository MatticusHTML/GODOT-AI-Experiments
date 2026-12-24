class_name UI
extends RefCounted
## Small helpers for building screens in code.


static func label(text: String, size := 18, color := Color.WHITE, display := false, outline := 0, outline_color := Color.BLACK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if display:
		l.add_theme_font_override("font", Game.font_display)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", outline_color)
	return l


## A label in the mono "tech readout" font used by the radio and the HUD.
static func mono(text: String, size := 14, color := Color.WHITE, outline := 0) -> Label:
	var l := label(text, size, color, false, outline, Color(0, 0, 0, 0.75))
	l.add_theme_font_override("font", Game.font_mono)
	return l


static func box(bg: Color, border := Color(0, 0, 0, 0), border_w := 0, radius := 0, pad := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.5
	s.content_margin_bottom = pad * 0.5
	return s


## A button styled with three boxes (normal / hover+focus / pressed) and two text colors.
static func button(text: String, size: int, normal: StyleBox, hot: StyleBox, fg: Color, fg_hot: Color, display := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", size)
	if display:
		b.add_theme_font_override("font", Game.font_display)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	b.add_theme_stylebox_override("pressed", hot)
	b.add_theme_stylebox_override("hover_pressed", hot)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg_hot)
	b.add_theme_color_override("font_focus_color", fg_hot)
	b.add_theme_color_override("font_pressed_color", fg_hot)
	b.add_theme_color_override("font_hover_pressed_color", fg_hot)
	b.mouse_entered.connect(func(): b.grab_focus())
	b.focus_entered.connect(func(): Audio.play("ui_move", -10.0))
	return b


static func texture_rect(tex: Texture2D, stretch := TextureRect.STRETCH_KEEP_ASPECT_COVERED) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = stretch
	return t


static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


static func spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


## A tiny node that keeps listening for the pause key even while the game is paused
## (a paused scene stops getting input, so the mission hands this job to one of these).
class PauseCatcher extends Node:
	var on_pause: Callable

	func _init(callback: Callable) -> void:
		on_pause = callback
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			on_pause.call()


## A small grey MAYBE tag for the pilots who are not on the main roster yet.
static func maybe_tag(at: Vector2) -> Label:
	var l := label("MAYBE", 10, Color(0.86, 0.90, 1.0), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bg := box(Color(0.10, 0.12, 0.20, 0.88), Color(0.7, 0.78, 0.95, 0.45), 1, 3)
	bg.set_content_margin_all(0)
	l.add_theme_stylebox_override("normal", bg)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = at
	l.ready.connect(func(): l.size = Vector2(42, 15))      # before it is on screen it still measures itself with the default font
	return l
