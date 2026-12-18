extends Control
## The big ending, shown after beating the Final Boss.
## Everything arrives in stages: fireworks, headlines, the two drivers, then your stats.

var clock := 0.0
var next_firework := 0.4
var turntable := Node3D.new()
var voice := AudioStreamPlayer.new()
var menu_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.015, 0.0, 0.035)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var column := UI.centered_column(self, 6)
	var first := UI.label("FINAL BOSS DEFEATED", 62, Color("ff1f3d"))
	column.add_child(first)
	var second := UI.label("YOU BEAT THE GAME!", 76, UI.YELLOW)
	column.add_child(second)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	column.add_child(row)
	row.add_child(_driver_card(Game.player_car, "CHAMPION", UI.YELLOW, false))
	row.add_child(_car_view())
	row.add_child(_driver_card(Game.boss().car, "DEFEATED", Color("ff1f3d"), true))

	var last_words := "THE FROGS WILL SING OF THIS DAY." if Game.player_car.id == "kaeru" \
		else "THEY WILL TELL THIS STORY FOR YEARS."
	var words := UI.label("THREE WORLDS, ONE CITADEL, AND NOT ONE OF THEM COULD STOP YOU.\nTHE NEON STREETS ARE YOURS. " + last_words, 21, UI.CYAN)
	column.add_child(words)
	var stats := UI.label(_stats_text(), 21, Color.WHITE)
	column.add_child(stats)

	menu_button = UI.button("MAIN MENU", UI.CYAN, 28)
	menu_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu_button.pressed.connect(Game.goto.bind("main_menu"))
	column.add_child(menu_button)

	# Bring each part in one after the other.
	_reveal(first, 0.3)
	_reveal(second, 1.4)
	_reveal(row, 2.6)
	_reveal(words, 3.8)
	_reveal(stats, 4.6)
	_reveal(menu_button, 5.4)
	get_tree().create_timer(5.5).timeout.connect(menu_button.grab_focus)

	Music.stop()
	Sfx.play("fanfare")
	voice.bus = "SFX"
	voice.stream = load("res://assets/audio/boss/%s.ogg" % Game.boss_line("defeat"))
	add_child(voice)
	get_tree().create_timer(6.6).timeout.connect(voice.play)
	get_tree().create_timer(15.0).timeout.connect(Music.play_menu)


func _reveal(node: CanvasItem, delay: float) -> void:
	node.modulate.a = 0.0
	create_tween().tween_property(node, "modulate:a", 1.0, 0.6).set_delay(delay)


func _driver_card(data: Dictionary, caption: String, color: Color, beaten: bool) -> Control:
	var card := VBoxContainer.new()
	var frame := UI.panel(color)
	var pic := TextureRect.new()
	pic.texture = Game.portrait(data)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.custom_minimum_size = Vector2(210, 210)
	if beaten:
		pic.modulate = Color(0.42, 0.34, 0.42)  # drained of all his power
	frame.add_child(pic)
	card.add_child(frame)
	card.add_child(UI.label(caption, 30, color))
	card.add_child(UI.label(String(data.driver), 20, Color.WHITE))
	return card


## Your car on a turntable, between the two portraits.
func _car_view() -> Control:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.custom_minimum_size = Vector2(430, 280)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	container.add_child(view)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 35, 0)
	light.light_energy = 1.4
	view.add_child(light)
	var camera := Camera3D.new()
	camera.fov = 42
	camera.look_at_from_position(Vector3(0, 2.0, 6.0), Vector3(0, 0.6, 0))
	view.add_child(camera)
	turntable.add_child(CarBuilder.build(Game.player_car))
	view.add_child(turntable)
	return container


func _stats_text() -> String:
	var parts: Array[String] = []
	for level in 3:
		if Game.best_times.has(level):
			parts.append("RACE %d  %s" % [level + 1, _time(Game.best_times[level])])
	if Game.boss_time > 0.0:
		parts.append("FINAL BOSS  %s" % _time(Game.boss_time))
	return "     ".join(parts)


func _time(seconds: float) -> String:
	return "%d:%05.2f" % [int(seconds) / 60, fmod(seconds, 60.0)]


func _process(delta: float) -> void:
	clock += delta
	turntable.rotation.y += delta * 0.9
	next_firework -= delta
	if next_firework <= 0.0:
		next_firework = randf_range(0.25, 0.7)
		_firework()


func _firework() -> void:
	var burst := CPUParticles2D.new()
	var screen := get_viewport_rect().size
	burst.position = Vector2(randf_range(0.05, 0.95) * screen.x, randf_range(0.05, 0.6) * screen.y)
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 90
	burst.lifetime = 1.5
	burst.direction = Vector2.UP
	burst.spread = 180.0
	burst.gravity = Vector2(0, 190)
	burst.initial_velocity_min = 90.0
	burst.initial_velocity_max = 330.0
	burst.scale_amount_min = 4.0
	burst.scale_amount_max = 9.0
	burst.color = [UI.CYAN, UI.PINK, UI.YELLOW, Color("39ff14"), Color("ff1f3d"), Color("a020ff")].pick_random()
	var fade_out := Gradient.new()
	fade_out.set_color(0, Color.WHITE)
	fade_out.set_color(1, Color(1, 1, 1, 0))
	burst.color_ramp = fade_out
	add_child(burst)
	move_child(burst, 1)  # behind the text, in front of the background
	burst.emitting = true
	get_tree().create_timer(2.0).timeout.connect(burst.queue_free)
