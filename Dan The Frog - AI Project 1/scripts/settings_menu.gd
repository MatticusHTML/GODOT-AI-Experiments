extends Control
## Settings screen: favorite songs (with preview) on the left,
## volumes, effects, trail lights and Free Drive options on the right.

var preview_buttons: Array[Button] = []
var playing_button: Button = null
var trail_preview := TrailPreview.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var outer := UI.centered_column(self, 8)
	outer.add_child(UI.label("SETTINGS", 38, UI.PINK))
	var frame := UI.panel(UI.CYAN)
	outer.add_child(frame)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 34)
	frame.add_child(columns)
	var music := VBoxContainer.new()
	music.add_theme_constant_override("separation", 6)
	columns.add_child(music)
	var options := VBoxContainer.new()
	options.add_theme_constant_override("separation", 5)
	options.custom_minimum_size.x = 450
	columns.add_child(options)

	var first := _song_section(music, "MENU MUSIC  (90S EDM)", Music.MENU_SONGS, "menu_song")
	_song_section(music, "RACE MUSIC  (R&B / HIP-HOP)", Music.RACE_SONGS, "race_song")

	options.add_child(UI.label("SOUND", 22, UI.YELLOW))
	_volume_row(options, "MUSIC", "music_volume")
	_volume_row(options, "EFFECTS", "sfx_volume")
	_volume_row(options, "BANTER", "banter_volume")
	_toggle_row(options, "DRIVER BANTER", "banter_on")
	options.add_child(UI.label("SCREEN", 22, UI.YELLOW))
	_toggle_row(options, "CRT SCANLINES", "crt")
	_toggle_row(options, "CHUNKY PIXELS", "pixelate")
	_toggle_row(options, "FULLSCREEN", "fullscreen")
	_trail_row(options)
	_npc_row(options)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 20)
	outer.add_child(bottom)
	var controls := UI.button("CONTROLS", UI.CYAN)
	controls.pressed.connect(func(): ControlsScreen.open(self))
	bottom.add_child(controls)
	var back := UI.button("SAVE AND BACK", UI.YELLOW)
	back.pressed.connect(_leave)
	bottom.add_child(back)
	first.grab_focus.call_deferred()
	Music.play_menu()


## One group of rows: "Random" plus the three songs, each with a preview button.
## Returns the first button so the screen can give it keyboard focus.
func _song_section(column: VBoxContainer, title: String, songs: Array, key: String) -> Button:
	column.add_child(UI.label(title, 22, UI.YELLOW))
	var group := ButtonGroup.new()
	var first: Button = null
	for i in range(-1, songs.size()):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var choice := UI.button("", UI.PINK, 18)
		choice.custom_minimum_size.x = 340
		choice.toggle_mode = true
		choice.button_group = group
		choice.button_pressed = Settings.get(key) == i
		var song_name: String = "RANDOM" if i < 0 else songs[i].name
		_mark(choice, song_name)
		choice.toggled.connect(func(on: bool):
			_mark(choice, song_name)
			if on:
				Settings.set(key, i)
				Settings.save_settings())
		row.add_child(choice)

		var preview := UI.button("PREVIEW" if i >= 0 else "", UI.CYAN, 18)
		preview.custom_minimum_size.x = 160
		if i < 0:
			preview.disabled = true
			preview.modulate.a = 0.0  # invisible spacer so the rows line up
			preview.focus_mode = Control.FOCUS_NONE
		else:
			preview.pressed.connect(_on_preview.bind(preview, songs[i].path))
			preview_buttons.append(preview)
		row.add_child(preview)
		column.add_child(row)
		if first == null:
			first = choice
	return first


func _mark(choice: Button, song_name: String) -> void:
	choice.text = ("> %s <" if choice.button_pressed else "%s") % song_name


func _on_preview(button: Button, path: String) -> void:
	for b in preview_buttons:
		b.text = "PREVIEW"
	if playing_button == button:
		playing_button = null
		Music.stop_preview()
		Music.play_menu()
	else:
		playing_button = button
		button.text = "STOP"
		Music.preview(path)


func _volume_row(column: VBoxContainer, title: String, key: String) -> void:
	var row := HBoxContainer.new()
	var label := UI.label(title, 18)
	label.custom_minimum_size.x = 150
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(label)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Settings.get(key)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(v: float):
		Settings.set(key, v)
		Settings.apply())
	row.add_child(slider)
	column.add_child(row)


func _toggle_row(column: VBoxContainer, title: String, key: String) -> void:
	var box := CheckButton.new()
	box.text = title
	box.add_theme_font_override("font", UI.font())
	box.add_theme_font_size_override("font_size", 18)
	box.add_theme_stylebox_override("focus", UI.box(UI.YELLOW, Color(0, 0, 0, 0)))
	box.button_pressed = Settings.get(key)
	box.toggled.connect(func(on: bool):
		Settings.set(key, on)
		Settings.apply()
		Crt.refresh())
	column.add_child(box)


## Trail lights: three buttons, one of them always selected.
func _trail_row(column: VBoxContainer) -> void:
	column.add_child(UI.label("TRAIL LIGHTS", 22, UI.YELLOW))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var group := ButtonGroup.new()
	var names := ["OFF", "LIGHT", "ON"]
	for i in names.size():
		var choice := UI.button("", UI.PINK, 18)
		choice.custom_minimum_size.x = 0
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.toggle_mode = true
		choice.button_group = group
		choice.button_pressed = Settings.trail_mode == i
		_mark(choice, names[i])
		choice.toggled.connect(func(on: bool):
			_mark(choice, names[i])
			if on:
				Settings.trail_mode = i
				Settings.save_settings()
				trail_preview.show_mode(i))
		# Hovering or moving onto an option previews it; moving off goes back to the chosen one.
		choice.focus_entered.connect(func(): trail_preview.show_mode(i))
		choice.mouse_entered.connect(func(): trail_preview.show_mode(i))
		choice.focus_exited.connect(func(): trail_preview.show_mode(Settings.trail_mode))
		choice.mouse_exited.connect(func(): trail_preview.show_mode(Settings.trail_mode))
		row.add_child(choice)
	column.add_child(row)
	column.add_child(trail_preview)


## The slider for how many computer-driven cars cruise around in Free Drive.
func _npc_row(column: VBoxContainer) -> void:
	column.add_child(UI.label("FREE DRIVE NPC DRIVERS", 22, UI.YELLOW))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var slider := HSlider.new()
	slider.name = "NpcSlider"
	slider.min_value = 0
	slider.max_value = Game.cars.size() - 1  # everyone except the car you pick
	slider.step = 1
	slider.value = Settings.npc_count
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number := UI.label(str(int(slider.value)), 30, UI.CYAN)
	number.custom_minimum_size.x = 60
	slider.value_changed.connect(func(v: float):
		Settings.npc_count = int(v)
		number.text = str(int(v)))
	row.add_child(slider)
	row.add_child(number)
	column.add_child(row)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not ControlsScreen.is_open():
		_leave()


func _leave() -> void:
	Settings.save_settings()
	if playing_button:
		Music.stop_preview()
	Game.goto("main_menu")
