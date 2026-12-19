class_name UI
## Small helpers for building the neon-looking menus in code.

const CYAN := Color("00e5ff")
const PINK := Color("ff2bd6")
const YELLOW := Color("ffe14d")


## IMPORTANT: text drawn straight onto the screen with draw_string() comes out as solid blocks unless a Label that uses
## the same font is alive at the same time (the font's letters are only prepared while some Label holds them).
## Anything that draws with draw_string (the logo, the start-up screens) calls this first: it puts a Label with every
## letter just off the top of the screen, under `parent`, and leaves it there until `parent` goes away.
static func warm_font(parent: Node) -> void:
	var l := label("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .:-!?/%", 48)
	l.modulate.a = 0.05
	l.position.y = -100.0   # off the top of the screen, so nobody sees it
	parent.add_child(l)


static func font() -> Font:
	return load("res://assets/fonts/retro.fnt")


static func label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func box(border: Color, fill := Color(0.02, 0.0, 0.06, 0.82)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(3)
	s.set_content_margin_all(12)
	s.shadow_color = Color(border, 0.45)
	s.shadow_size = 8
	return s


static func button(text: String, color := CYAN, size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", box(Color(color, 0.55)))
	b.add_theme_stylebox_override("hover", box(color, Color(color, 0.18)))
	b.add_theme_stylebox_override("pressed", box(Color.WHITE, Color(color, 0.4)))
	b.add_theme_stylebox_override("focus", box(YELLOW, Color(0, 0, 0, 0)))
	b.custom_minimum_size = Vector2(300, 0)
	b.pressed.connect(func(): Sfx.play("click"))
	return b


static func panel(color := PINK) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color))
	return p


## A centered vertical stack that fills the screen: handy for menu screens.
static func centered_column(parent: Node, spacing := 14) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", spacing)
	center.add_child(column)
	return column
