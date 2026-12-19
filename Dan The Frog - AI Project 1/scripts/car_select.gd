extends Control
## Pick your car: a turntable with the 3D car, the driver's portrait and stats,
## and a grid with every driver in the roster.

var turntable := Node3D.new()
var model: Node3D
var portrait := TextureRect.new()
var driver_label: Label
var car_label: Label
var bars := {}
var start_button: Button
var current: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	page.add_theme_constant_override("separation", 10)
	add_child(page)
	page.add_child(UI.label("CHOOSE YOUR RIDE", 44, UI.PINK))

	var top := HBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 18)
	page.add_child(top)
	top.add_child(_make_car_view())
	top.add_child(_make_info_panel())

	var grid := GridContainer.new()
	grid.columns = 12
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.add_child(grid)
	var first: Button = null
	for car in Game.cars:
		var tile := _make_tile(car)
		grid.add_child(tile)
		if car.id == Game.player_car.id:
			first = tile
	_show(Game.player_car)
	first.grab_focus.call_deferred()
	Music.play_menu()


func _make_car_view() -> Control:
	var frame := UI.panel(UI.CYAN)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(container)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	container.add_child(view)

	view.add_child(Scenery.environment(UI.PINK))
	view.add_child(Scenery.moon())
	var camera := Camera3D.new()
	camera.fov = 42
	camera.look_at_from_position(Vector3(0, 1.9, 5.5), Vector3(0, 0.6, 0))
	view.add_child(camera)
	var floor_mesh := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 3.3
	disc.bottom_radius = 3.3
	disc.height = 0.08
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.02, 0.07)
	mat.metallic = 0.6
	mat.roughness = 0.25
	disc.material = mat
	floor_mesh.mesh = disc
	floor_mesh.position.y = -0.05
	view.add_child(floor_mesh)
	view.add_child(turntable)
	turntable.rotation.y = PI * 0.82  # start with the rear plate in view
	return frame


func _make_info_panel() -> Control:
	var frame := UI.panel(UI.PINK)
	frame.custom_minimum_size.x = 430
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	frame.add_child(column)

	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.custom_minimum_size.y = 120
	column.add_child(portrait)
	driver_label = UI.label("", 30, UI.YELLOW)
	column.add_child(driver_label)
	car_label = UI.label("", 20, UI.CYAN)
	column.add_child(car_label)

	for stat in [["speed", "SPEED"], ["accel", "ACCEL"], ["handling", "HANDLING"]]:
		var row := HBoxContainer.new()
		var name_label := UI.label(stat[1], 17)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_label.custom_minimum_size.x = 150
		row.add_child(name_label)
		var bar := ProgressBar.new()
		bar.max_value = 10
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size.y = 16
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background", UI.box(Color(UI.CYAN, 0.4)))
		var fill := UI.box(UI.CYAN, UI.CYAN)
		fill.set_content_margin_all(0)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		column.add_child(row)
		bars[stat[0]] = bar

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	var back := UI.button("BACK", UI.PINK, 20)
	back.custom_minimum_size.x = 120
	back.pressed.connect(Game.goto.bind("main_menu"))
	buttons.add_child(back)
	start_button = UI.button("START ENGINE", UI.YELLOW, 22)
	start_button.custom_minimum_size.x = 0
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.pressed.connect(_start)
	buttons.add_child(start_button)
	return frame


func _make_tile(car: Dictionary) -> Button:
	var tile := Button.new()
	tile.custom_minimum_size = Vector2(96, 96)
	tile.icon = Game.portrait(car)
	tile.expand_icon = true
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.tooltip_text = "%s - %s" % [car.driver, car.car]
	var normal := UI.box(Color(String(car.neon), 0.6))
	normal.set_content_margin_all(3)
	normal.shadow_size = 0
	var focus := UI.box(UI.YELLOW, Color(0, 0, 0, 0))
	focus.set_border_width_all(4)
	tile.add_theme_stylebox_override("normal", normal)
	tile.add_theme_stylebox_override("hover", normal)
	tile.add_theme_stylebox_override("pressed", normal)
	tile.add_theme_stylebox_override("focus", focus)
	tile.focus_entered.connect(_show.bind(car))
	tile.pressed.connect(func():
		Sfx.play("click")
		_show(car)
		start_button.grab_focus())
	return tile


func _show(car: Dictionary) -> void:
	if current == car:
		return
	current = car
	if model:
		model.queue_free()
	model = CarBuilder.build(Garage.styled(car))   # shows the look you gave this car in the Garage
	turntable.add_child(model)
	portrait.texture = Game.portrait(car)
	driver_label.text = String(car.driver)
	car_label.text = String(car.car)
	for stat in bars:
		bars[stat].value = car[stat]


func _process(delta: float) -> void:
	turntable.rotation.y += delta * 0.7


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Game.goto("main_menu")


func _start() -> void:
	Game.player_car = current
	Game.level = 0
	if not Game.free_drive:
		Game.start_campaign()   # a new run: draw this campaign's nine rivals (three per race)
	Game.goto("free_drive" if Game.free_drive else "race")
