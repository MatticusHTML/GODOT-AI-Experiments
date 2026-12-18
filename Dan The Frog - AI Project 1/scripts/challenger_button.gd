class_name ChallengerButton
extends Button
## The "FINAL CHALLENGER!" button. It waits a few seconds, then slams onto the top
## of the screen with a sting and pulses until the player decides what to do.

## >>> How many seconds after the victory screen appears before the button shows up. <<<
const SHOW_AFTER := 3.0


static func add_to(parent: Node) -> ChallengerButton:
	var button := ChallengerButton.new()
	parent.add_child(button)
	return button


func _ready() -> void:
	text = "FINAL CHALLENGER!"
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_theme_font_override("font", UI.font())
	add_theme_font_size_override("font_size", 38)
	add_theme_color_override("font_color", UI.YELLOW)
	var red := Color("ff1f3d")
	add_theme_stylebox_override("normal", UI.box(red, Color(0.35, 0.0, 0.05, 0.92)))
	add_theme_stylebox_override("hover", UI.box(UI.YELLOW, Color(0.6, 0.0, 0.08, 0.95)))
	add_theme_stylebox_override("pressed", UI.box(Color.WHITE, red))
	add_theme_stylebox_override("focus", UI.box(UI.YELLOW, Color(0, 0, 0, 0)))
	pressed.connect(_on_pressed)

	# Centered along the top edge of the screen.
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_left = -330
	offset_right = 330
	offset_top = 3
	offset_bottom = 65
	pivot_offset = Vector2(330, 31)

	get_tree().create_timer(SHOW_AFTER).timeout.connect(_appear)


func _appear() -> void:
	visible = true
	Sfx.stop("win")  # don't talk over the win jingle
	Sfx.play("challenger", 3.0)
	scale = Vector2(2.6, 2.6)
	modulate.a = 0.0
	var slam := create_tween().set_parallel()
	slam.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slam.tween_property(self, "modulate:a", 1.0, 0.25)
	slam.chain().tween_callback(_pulse)


func _pulse() -> void:
	var beat := create_tween().set_loops()
	beat.tween_property(self, "scale", Vector2(1.07, 1.07), 0.42).set_trans(Tween.TRANS_SINE)
	beat.parallel().tween_property(self, "modulate", Color(1.5, 1.15, 0.7), 0.42)
	beat.tween_property(self, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_SINE)
	beat.parallel().tween_property(self, "modulate", Color.WHITE, 0.42)


func _on_pressed() -> void:
	Sfx.play("click")
	Game.boss_race = true
	Game.goto("boss_intro")
