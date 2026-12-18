extends Control
## Shown after all three races are won.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_add_confetti()

	var column := UI.centered_column(self, 14)
	var room := Control.new()
	room.custom_minimum_size.y = 62  # space at the top for the FINAL CHALLENGER button
	column.add_child(room)
	column.add_child(UI.label("YOU BEAT THE GAME!", 70, UI.YELLOW))
	column.add_child(UI.label("KING OF THE NEON STREETS", 32, UI.CYAN))

	var frame := UI.panel(UI.PINK)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pic := TextureRect.new()
	pic.texture = Game.portrait(Game.player_car)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.custom_minimum_size = Vector2(225, 225)
	frame.add_child(pic)
	column.add_child(frame)

	column.add_child(UI.label(String(Game.player_car.driver), 42, UI.PINK))
	column.add_child(UI.label(String(Game.player_car.car), 22, Color.WHITE))
	var menu := UI.button("MAIN MENU", UI.CYAN)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu.pressed.connect(Game.goto.bind("main_menu"))
	column.add_child(menu)
	menu.grab_focus.call_deferred()

	ChallengerButton.add_to(self)  # the bonus race, if they dare

	Music.play_menu()
	Sfx.play("win")


func _add_confetti() -> void:
	var colors := [UI.CYAN, UI.PINK, UI.YELLOW]
	for color in colors:
		var confetti := CPUParticles2D.new()
		confetti.position = Vector2(get_viewport_rect().size.x / 2.0, -20)
		confetti.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		confetti.emission_rect_extents = Vector2(get_viewport_rect().size.x / 2.0, 10)
		confetti.amount = 70
		confetti.lifetime = 7.0
		confetti.preprocess = 4.0
		confetti.direction = Vector2.DOWN
		confetti.spread = 20.0
		confetti.gravity = Vector2(0, 40)
		confetti.initial_velocity_min = 60.0
		confetti.initial_velocity_max = 140.0
		confetti.angular_velocity_min = -220.0
		confetti.angular_velocity_max = 220.0
		confetti.scale_amount_min = 6.0
		confetti.scale_amount_max = 12.0
		confetti.color = color
		add_child(confetti)
