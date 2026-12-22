class_name UI
extends RefCounted
## The look of all menus and the HUD: fonts, buttons, panels.

const BONE := Color(0.96, 0.90, 0.76)
const RED := Color(0.93, 0.16, 0.10)
const DIM := Color(0.76, 0.70, 0.78)

static var _fonts := {}


static func font(kind := "body") -> Font:
	if not _fonts.has(kind):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Rockwell", "Georgia", "serif"]) if kind == "title" else PackedStringArray(["Trebuchet MS", "Verdana", "sans-serif"])
		f.font_weight = 800 if kind == "title" else 700
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		f.generate_mipmaps = true
		_fonts[kind] = f
	return _fonts[kind]


static func label(parent: Node, text: String, size: int, color := BONE, kind := "body", center := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.01, 0.05, 0.95))
	l.add_theme_constant_override("outline_size", maxi(5, size / 6))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if parent != null:
		parent.add_child(l)
	return l


static func box(bg: Color, border := Color.TRANSPARENT, width := 0, radius := 12, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing_size = 0.8
	return s


static func button(parent: Node, text: String, action: Callable, width := 340.0, size := 28, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, size * 2.0)
	b.add_theme_font_override("font", font("title"))
	b.add_theme_font_size_override("font_size", size)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, BONE if c == "font_color" else Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color(0.05, 0.0, 0.05, 0.9))
	b.add_theme_constant_override("outline_size", 6)
	var base := Color(0.55, 0.07, 0.06, 0.95) if main else Color(0.13, 0.07, 0.18, 0.88)
	var normal := box(base, Color(0.80, 0.66, 0.46, 0.75), 2, 12, 6)
	normal.border_width_bottom = 6
	normal.shadow_color = Color(0, 0, 0, 0.45)
	normal.shadow_size = 5
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = base.lightened(0.16)
	hover.border_color = Color(1.0, 0.86, 0.58)
	hover.shadow_color = Color(0.95, 0.15, 0.08, 0.5)
	hover.shadow_size = 13
	var down := hover.duplicate() as StyleBoxFlat
	down.border_width_bottom = 2
	down.content_margin_top = 10
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("hover_pressed", down)
	b.pressed.connect(func():
		Sound.play("choose", -5.0)
		action.call())
	b.mouse_entered.connect(func(): b.grab_focus())
	b.focus_entered.connect(func(): Sound.play("tick"))
	if parent != null:
		parent.add_child(b)
	return b


## A row of choices where one is lit.
static func choice(parent: Node, names: Array, now: int, action: Callable, width := 120.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var all: Array[Button] = []
	var show := func(k: int):
		for i in all.size():
			all[i].modulate = Color.WHITE if i == k else Color(0.62, 0.58, 0.66)
			(all[i].get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color(0.62, 0.09, 0.07, 0.95) if i == k else Color(0.13, 0.07, 0.18, 0.88)
	for i in names.size():
		var b := button(row, names[i], func():
			show.call(i)
			action.call(i), width, 20)
		b.custom_minimum_size.y = 44
		all.append(b)
	show.call(now)
	return row


static func slider(parent: Node, value: float, low: float, high: float, action: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(376, 40)
	var track := box(Color(0.10, 0.05, 0.14, 0.95), Color(0.80, 0.66, 0.46, 0.6), 2, 9, 0)
	track.content_margin_top = 9
	track.content_margin_bottom = 9
	var fill := box(Color(0.75, 0.13, 0.09), Color.TRANSPARENT, 0, 9, 0)
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.4, 0.35)
	g.fill_to = Vector2(1.0, 0.6)
	g.width = 34
	g.height = 34
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.55, 0.80, 0.86])
	gr.colors = PackedColorArray([Color(1, 1, 1), Color(0.45, 0.75, 1.0), Color(0.10, 0.25, 0.75), Color(0.1, 0.2, 0.7, 0)])
	g.gradient = gr
	for k in ["grabber", "grabber_highlight"]:
		s.add_theme_icon_override(k, g)
	s.value_changed.connect(action)
	parent.add_child(s)
	return s


static func panel(parent: Node, title: String) -> VBoxContainer:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.0, 0.04, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(shade)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(c)
	var p := PanelContainer.new()
	var st := box(Color(0.085, 0.045, 0.125, 0.96), Color(0.80, 0.66, 0.46), 3, 20, 30)
	st.shadow_color = Color(0, 0, 0, 0.6)
	st.shadow_size = 22
	p.add_theme_stylebox_override("panel", st)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 13)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	label(v, title, 46, RED, "title")
	v.set_meta("shade", shade)
	return v


## The options, used by the main menu and the pause screen. `closed` is called when it goes away.
static func options(parent: Node, closed: Callable) -> Control:
	var v := panel(parent, "OPTIONS")
	var shade: Control = v.get_meta("shade")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 11)
	v.add_child(grid)
	var name := func(t: String): label(grid, t, 23, BONE, "body", false)
	name.call("Opening scream")
	choice(grid, Options.SCREAM, Options.scream, func(i: int):
		Options.scream = i
		Sound.set_volumes()
		Sound.scream(Vector3.ZERO))
	for q in [["All sound", "master"], ["Music", "music"], ["Effects", "effects"]]:
		name.call(q[0])
		slider(grid, Options.get(q[1]), 0.0, 1.0, func(x: float):
			Options.set(q[1], x)
			Sound.set_volumes())
	name.call("Mouse speed")
	slider(grid, Options.mouse, 0.3, 2.5, func(x: float): Options.mouse = x)
	name.call("Graphics")
	choice(grid, ["Low", "Medium", "High"], Options.quality, func(i: int):
		Options.quality = i
		Options.apply())
	name.call("Full screen")
	choice(grid, ["Window", "Full"], 1 if Options.fullscreen else 0, func(i: int):
		Options.fullscreen = i == 1
		Options.apply())
	var done := func():
		Options.save()
		shade.queue_free()
		closed.call()
	var b := button(v, "Done", done, 260, 26, true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.grab_focus.call_deferred()
	shade.set_meta("done", done)
	return shade


static func how_to(parent: Node, closed: Callable) -> Control:
	var v := panel(parent, "HOW TO PLAY")
	var shade: Control = v.get_meta("shade")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for q in [["W A S D", "roll"], ["Mouse", "look around"], ["Shift", "a short sprint. It needs a moment to recharge"], ["Space", "jump. Goes over shockwaves and sweeping arms"], ["Esc / R", "pause / start again"]]:
		label(grid, q[0], 25, Color(1.0, 0.78, 0.40), "title", false)
		label(grid, q[1], 22, BONE, "body", false)
	var t := label(v, "Red marks on the ground show where something is about to land.\nA grab or a pounce that lands on you is the end. The rest only makes you dizzy.\nA new baby wakes up every minute, until there are three.", 21, DIM)
	t.add_theme_constant_override("line_spacing", 6)
	var done := func():
		shade.queue_free()
		closed.call()
	var b := button(v, "Got it", done, 260, 26, true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.grab_focus.call_deferred()
	shade.set_meta("done", done)
	return shade


static func marble_icon(kind: int, size: float, me := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = MarbleKinds.art(kind)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = Vector2(size, size)
	t.custom_minimum_size = t.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/marble_icon.gdshader")
	m.set_shader_parameter("ring", MarbleKinds.LIST[kind]["color2"] if not me else Color(1.0, 0.86, 0.45))
	m.set_shader_parameter("me", 1.0 if me else 0.0)
	t.material = m
	return t
