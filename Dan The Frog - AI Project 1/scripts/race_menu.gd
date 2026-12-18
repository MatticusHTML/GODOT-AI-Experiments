class_name RaceMenu
extends CanvasLayer
## The pause menu and the results screen. Keeps working while the game is paused.

var root: Control
var finished := false
var reset_car: Callable  # Free Drive sets this, which changes the pause menu's middle button
var rows_box: VBoxContainer  # holds the four result rows
var rows := {}               # car -> the parts of its row that change


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if finished or ControlsScreen.is_open() or not event.is_action_pressed("pause"):
		return
	if root:
		_close()
	else:
		_show_pause()


func _new_screen(color: Color) -> VBoxContainer:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var frame := UI.panel(color)
	center.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)
	return column


func _close() -> void:
	get_tree().paused = false
	root.queue_free()
	root = null


func _show_pause() -> void:
	get_tree().paused = true
	var column := _new_screen(UI.CYAN)
	column.add_child(UI.label("PAUSED", 56, UI.CYAN))
	var resume := UI.button("RESUME")
	resume.pressed.connect(_close)
	column.add_child(resume)
	var middle: Button
	if reset_car.is_valid():
		middle = UI.button("RESET CAR", UI.PINK)
		middle.pressed.connect(func():
			reset_car.call()
			_close())
	else:
		middle = UI.button("RESTART RACE", UI.PINK)
		middle.pressed.connect(Game.goto.bind("race"))
	column.add_child(middle)
	var controls := UI.button("CONTROLS", UI.PINK)
	controls.pressed.connect(func(): ControlsScreen.open(self))
	column.add_child(controls)
	var menu := UI.button("MAIN MENU", UI.PINK)
	menu.pressed.connect(Game.goto.bind("main_menu"))
	column.add_child(menu)
	resume.grab_focus.call_deferred()


## `standings` is the list of cars, first place first.
func show_results(standings: Array, won: bool) -> void:
	finished = true
	if root:
		_close()
	var color := UI.YELLOW if won else UI.PINK
	var column := _new_screen(color)
	column.add_child(UI.label("YOU WIN!" if won else "YOU LOST", 64, color))

	rows_box = VBoxContainer.new()
	rows_box.add_theme_constant_override("separation", 12)
	column.add_child(rows_box)
	for car: Car in standings:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var place := UI.label("", 42)
		place.custom_minimum_size.x = 50
		row.add_child(place)
		var pic := TextureRect.new()
		pic.texture = Game.portrait(car.data)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.custom_minimum_size = Vector2(72, 72)
		row.add_child(pic)
		var who := String(car.data.driver) + ("  (YOU)" if car.is_player else "")
		var name_label := UI.label(who, 24, UI.CYAN if car.is_player else Color.WHITE)
		name_label.custom_minimum_size.x = 400
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(name_label)
		var time := UI.label("", 22, Color(1, 1, 1, 0.75))
		time.custom_minimum_size.x = 160
		time.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(time)
		rows_box.add_child(row)
		rows[car] = {"row": row, "place": place, "time": time}
	update_results(standings)

	var first: Button
	if won and Game.boss_race:
		first = UI.button("CLAIM YOUR GLORY", UI.YELLOW)
		first.pressed.connect(Game.goto.bind("boss_victory"))
	elif won:
		var last_race: bool = Game.level >= TrackDefs.LEVELS.size() - 1
		first = UI.button("CLAIM YOUR TROPHY" if last_race else "NEXT RACE", UI.YELLOW)
		first.pressed.connect(_on_next.bind(last_race))
		if last_race:
			ChallengerButton.add_to(root)  # appears a few seconds later
	else:
		first = UI.button("RETRY RACE", UI.CYAN)
		first.pressed.connect(Game.goto.bind("race"))
		if Game.boss_race:
			_taunt()
	column.add_child(first)
	var menu := UI.button("MAIN MENU", UI.PINK)
	menu.pressed.connect(Game.goto.bind("main_menu"))
	column.add_child(menu)
	first.grab_focus.call_deferred()


## The Final Boss has something to say when you lose.
func _taunt() -> void:
	var voice := AudioStreamPlayer.new()
	voice.stream = load("res://assets/audio/boss/%s.ogg" % Game.boss_line("lose"))
	voice.bus = "SFX"
	voice.autoplay = true
	root.add_child(voice)


## Called every frame while the results are up, so cars that finish late
## get their time filled in and move into the right place.
func update_results(standings: Array) -> void:
	for i in standings.size():
		var car: Car = standings[i]
		var parts: Dictionary = rows[car]
		rows_box.move_child(parts.row, i)
		parts.place.text = str(i + 1) if car.finished else "-"
		parts.place.modulate = UI.YELLOW if i == 0 else Color.WHITE
		parts.time.text = _time_text(car)


func _on_next(last_race: bool) -> void:
	if last_race:
		Game.goto("win_screen")
	else:
		Game.level += 1
		Game.goto("race")


func _time_text(car: Car) -> String:
	if not car.finished:
		return "RACING..."
	return "%d:%05.2f" % [int(car.finish_time) / 60, fmod(car.finish_time, 60.0)]
