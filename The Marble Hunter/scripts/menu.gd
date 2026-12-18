extends Control
## Title screen.

var _title: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sound.loop("ambience", -10.0)

	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.22, 0.03, 0.04))
	grad.set_color(1, Color(0.01, 0.005, 0.015))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.55)
	gt.fill_to = Vector2(1.0, 1.0)
	gt.width = 512
	gt.height = 512
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	_title = Label.new()
	_title.text = "THE MARBLE HUNTER"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 84)
	_title.add_theme_color_override("font_color", Color(0.85, 0.1, 0.1))
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_title.add_theme_constant_override("outline_size", 10)
	box.add_child(_title)

	var sub := Label.new()
	sub.text = "Something huge is looking for you. It cannot see. It can hear."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(0.75, 0.65, 0.6))
	box.add_child(sub)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	box.add_child(gap)

	var play := _button(box, "PLAY")
	play.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/game.tscn"))
	var how := _button(box, "HOW TO PLAY")
	var help := Label.new()
	help.text = "W A S D  roll        Mouse or arrow keys  look around\nSpace or Shift  dash (every few seconds)\nEsc  pause        R  restart\n\nSurvive as long as you can. The other marbles are running too.\nWatch its hand: when it rears back, change direction."
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 20)
	help.add_theme_color_override("font_color", Color(0.85, 0.8, 0.75))
	help.visible = false
	box.add_child(help)
	how.pressed.connect(func(): help.visible = not help.visible)
	var quit := _button(box, "QUIT")
	quit.pressed.connect(func(): get_tree().quit())
	play.grab_focus()


func _button(parent: Node, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 56)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 24)
	b.mouse_entered.connect(func(): Sound.play("debris", -22.0, 2.0))
	parent.add_child(b)
	return b


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var flick := 0.85 + 0.15 * sin(t * 9.0) * sin(t * 2.3)
	if fmod(t, 7.0) > 6.85:
		flick = 0.3
	_title.modulate.a = flick
