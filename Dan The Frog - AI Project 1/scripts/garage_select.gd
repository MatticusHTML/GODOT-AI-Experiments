extends Control
## GARAGE, step 1: pick the car you want to work on. Same look as the car select screen: the roster with portraits and
## names, the chosen car turning on a turntable (wearing the look you gave it), and its driver and stats beside it.
## Press a car (Enter / A / click) to open the editor for THAT car (garage.tscn); BACK (Esc / pad B) goes to the main menu.
##
## FIXED LAYOUT: every box has an exact position and size, so moving between cars never makes anything move or resize.
## (All sizes are in the game's 1280 x 720 screen units.)

const TITLE := Rect2(0, 8, 1280, 52)
const CAR_VIEW := Rect2(14, 66, 640, 424)
const INFO := Rect2(668, 66, 598, 424)
const PORTRAIT := Rect2(14, 14, 190, 190)       # inside INFO
const DRIVER_ROW := Rect2(220, 14, 364, 40)
const CAR_ROW := Rect2(220, 56, 364, 28)
const STATS_Y := 100.0
const STAT_ROW_H := 30.0
const NOTE := Rect2(14, 214, 570, 80)
const BACK_BUTTON := Rect2(14, 366, 130, 44)
const OPEN_BUTTON := Rect2(184, 366, 400, 44)
const GRID_POS := Vector2(31, 500)
const TILE := 96
const GRID_GAP := 6

var turntable := Node3D.new()
var model: Node3D
var car_frame: Panel
var info_panel: Panel
var portrait := TextureRect.new()
var driver_label: Label
var car_label: Label
var note_label: Label
var bars := {}
var tiles: Array[Button] = []
var current: Dictionary = {}
var open_button: Button
var back_button: Button
var title_label: Label
var view_container: SubViewportContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	title_label = _label("GARAGE: CHOOSE A CAR", TITLE, 40, UI.PINK, self)
	_build_car_view()
	_build_info()
	var grid := GridContainer.new()
	grid.columns = 12
	grid.position = GRID_POS
	grid.add_theme_constant_override("h_separation", GRID_GAP)
	grid.add_theme_constant_override("v_separation", GRID_GAP)
	add_child(grid)
	var first: Button = null
	for car: Dictionary in Game.cars:
		var tile := _make_tile(car)
		grid.add_child(tile)
		tiles.append(tile)
		if car.id == Game.player_car.id:
			first = tile
	_show(Game.player_car)
	first.grab_focus.call_deferred()
	Music.play_menu()


func _label(text: String, rect: Rect2, size: int, color: Color, parent: Node) -> Label:
	var l := UI.label(text, size, color)
	l.position = rect.position
	l.size = rect.size
	l.custom_minimum_size = rect.size
	l.clip_text = true                                   # long names are trimmed, they never widen the box
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _frame(rect: Rect2, color: Color) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", UI.box(color))
	add_child(p)
	return p


func _build_car_view() -> void:
	car_frame = _frame(CAR_VIEW, UI.CYAN)
	view_container = SubViewportContainer.new()
	view_container.stretch = true
	view_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_container.position = Vector2(8, 8)
	view_container.size = CAR_VIEW.size - Vector2(16, 16)
	car_frame.add_child(view_container)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view_container.add_child(view)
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
	turntable.rotation.y = PI * 0.82


func _build_info() -> void:
	info_panel = _frame(INFO, UI.PINK)
	portrait.position = PORTRAIT.position
	portrait.size = PORTRAIT.size
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = PORTRAIT.size
	info_panel.add_child(portrait)
	driver_label = _label("", DRIVER_ROW, 28, UI.YELLOW, info_panel)
	driver_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	car_label = _label("", CAR_ROW, 20, UI.CYAN, info_panel)
	car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var n := 0
	for stat in [["speed", "SPEED"], ["accel", "ACCEL"], ["handling", "HANDLING"]]:
		var y := STATS_Y + STAT_ROW_H * n
		var name_label := _label(stat[1], Rect2(220, y, 130, 26), 17, Color.WHITE, info_panel)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var bar := ProgressBar.new()
		bar.position = Vector2(356, y + 5)
		bar.size = Vector2(228, 16)
		bar.custom_minimum_size = bar.size
		bar.max_value = 10
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", UI.box(Color(UI.CYAN, 0.4)))
		var fill := UI.box(UI.CYAN, UI.CYAN)
		fill.set_content_margin_all(0)
		bar.add_theme_stylebox_override("fill", fill)
		info_panel.add_child(bar)
		bars[stat[0]] = bar
		n += 1
	note_label = UI.label("", 16, Color(1, 1, 1, 0.8))
	note_label.position = NOTE.position
	note_label.size = NOTE.size
	note_label.custom_minimum_size = NOTE.size
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.clip_text = true
	note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	note_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	info_panel.add_child(note_label)
	back_button = UI.button("BACK", UI.PINK, 20)
	back_button.custom_minimum_size = BACK_BUTTON.size    # (first: UI.button asks for 300 wide, and a size can't be set below the minimum)
	back_button.position = BACK_BUTTON.position
	back_button.size = BACK_BUTTON.size
	back_button.pressed.connect(Game.goto.bind("main_menu"))
	info_panel.add_child(back_button)
	open_button = UI.button("OPEN THIS CAR'S GARAGE", UI.YELLOW, 20)
	open_button.custom_minimum_size = OPEN_BUTTON.size    # (first: UI.button asks for 300 wide, and a size can't be set below the minimum)
	open_button.position = OPEN_BUTTON.position
	open_button.size = OPEN_BUTTON.size
	open_button.clip_text = true
	open_button.pressed.connect(func(): _open(current))
	info_panel.add_child(open_button)


func _make_tile(car: Dictionary) -> Button:
	var tile := Button.new()
	tile.custom_minimum_size = Vector2(TILE, TILE)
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
	tile.mouse_entered.connect(_show.bind(car))
	tile.pressed.connect(func():
		Sfx.play("click")
		_open(car))
	return tile


## Shows a car: its model (wearing its saved Garage look), portrait, name and stats. Only the CONTENTS change.
func _show(car: Dictionary) -> void:
	if current == car:
		return
	current = car
	if model:
		model.queue_free()
	model = CarBuilder.build(Garage.styled(car))
	turntable.add_child(model)
	portrait.texture = Game.portrait(car)
	driver_label.text = String(car.driver)
	car_label.text = String(car.car)
	for stat in bars:
		bars[stat].value = car[stat]
	note_label.text = "Press to open this car's garage: paint, wheels, tyres and engine upgrades."


func _open(car: Dictionary) -> void:
	Game.player_car = car          # the car you tune is the car you will race
	Game.goto("garage")


func _process(delta: float) -> void:
	turntable.rotation.y += delta * 0.7


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Game.goto("main_menu")
