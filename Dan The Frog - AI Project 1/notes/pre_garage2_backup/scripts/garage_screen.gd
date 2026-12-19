extends Control
## The GARAGE screen: your car on a turntable, and three tabs to change it.
##   PAINT   body colour, underglow, boost flame, number plate
##   WHEELS  tyre compound (a handling trade-off, no free speed) and rim design / colour
##   ENGINE  one small upgrade for every boss you have beaten
## Move the highlight with the arrow keys, D-pad or mouse; press to choose. Looking at an item previews it on the car at
## once. Locked items are greyed out and say how to unlock them. Every car remembers its own setup (see garage.gd).
## Turn the car with A / D or the right stick.

const SWATCH := 36
const TABS := ["PAINT", "WHEELS", "ENGINE"]
const STICK_DEADZONE := 0.2

var car_index := 0
var tab := 0
var turntable := Node3D.new()
var model: Node3D
var name_label: Label
var progress_label: Label
var hint_label: Label
var content := VBoxContainer.new()
var tab_buttons: Array[Button] = []
var preview: Dictionary = {}          # option key -> id: what you are looking at right now (not yet chosen)
var marks: Array = []                 # [{button, key, id}] so chosen items can be highlighted
var spin := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	for i in Game.cars.size():
		if Game.cars[i].id == Game.player_car.id:
			car_index = i

	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	page.add_theme_constant_override("separation", 8)
	add_child(page)
	page.add_child(UI.label("GARAGE", 44, UI.PINK))
	var top := HBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", 16)
	page.add_child(top)
	top.add_child(_make_car_view())
	top.add_child(_make_side_panel())

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 20)
	page.add_child(bottom)
	var reset := UI.button("RESET THIS CAR", UI.CYAN, 20)
	reset.pressed.connect(func():
		Garage.reset_car(_car().id)
		_refresh())
	bottom.add_child(reset)
	var back := UI.button("SAVE AND BACK", UI.YELLOW, 20)
	back.pressed.connect(_leave)
	bottom.add_child(back)
	_select_tab(0)
	Music.play_menu()


func _car() -> Dictionary:
	return Game.cars[car_index]


# ---------------------------------------------------------------------------------------------------
# The turntable
# ---------------------------------------------------------------------------------------------------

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
	turntable.rotation.y = PI * 0.82
	return frame


## Rebuilds the car on the turntable with the saved look, plus whatever you are previewing.
func _rebuild_car() -> void:
	if model:
		model.queue_free()
	var setup: Dictionary = Garage.setup_for(_car().id)
	for key: String in preview:
		setup[key] = preview[key]
	model = CarBuilder.build(Garage.styled_with(_car(), setup))
	turntable.add_child(model)


func _process(delta: float) -> void:
	# Slow spin, and you can nudge it with A / D or the right stick.
	var nudge := Input.get_axis("steer_left", "steer_right")
	var stick := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(stick) > STICK_DEADZONE:
		nudge += stick
	turntable.rotation.y += delta * (0.45 + nudge * 2.4)


# ---------------------------------------------------------------------------------------------------
# The side panel
# ---------------------------------------------------------------------------------------------------

func _make_side_panel() -> Control:
	var frame := UI.panel(UI.PINK)
	frame.custom_minimum_size.x = 560
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	frame.add_child(column)

	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 8)
	column.add_child(who)
	var prev := UI.button("<", UI.CYAN, 20)
	prev.custom_minimum_size.x = 48
	prev.pressed.connect(_change_car.bind(-1))
	who.add_child(prev)
	name_label = UI.label("", 22, UI.YELLOW)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(name_label)
	var next := UI.button(">", UI.CYAN, 20)
	next.custom_minimum_size.x = 48
	next.pressed.connect(_change_car.bind(1))
	who.add_child(next)

	progress_label = UI.label("", 15, Color(1, 1, 1, 0.8))
	column.add_child(progress_label)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	column.add_child(tab_row)
	var group := ButtonGroup.new()
	for i in TABS.size():
		var b := UI.button(TABS[i], UI.PINK, 18)
		b.custom_minimum_size.x = 0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_group = group
		b.pressed.connect(_select_tab.bind(i))
		tab_row.add_child(b)
		tab_buttons.append(b)

	content.add_theme_constant_override("separation", 4)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(content)
	hint_label = UI.label("", 17, UI.YELLOW)
	hint_label.custom_minimum_size.y = 44
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint_label)
	return frame


func _change_car(step: int) -> void:
	car_index = posmod(car_index + step, Game.cars.size())
	Game.player_car = _car()
	preview = {}
	Sfx.play("click")
	_refresh()


func _select_tab(i: int) -> void:
	tab = i
	tab_buttons[i].set_pressed_no_signal(true)
	preview = {}
	_refresh()


## Redraws the header, the tab's controls and the car.
func _refresh() -> void:
	name_label.text = "%s  -  %s" % [String(_car().driver).to_upper(), String(_car().car).to_upper()]
	var wins := "".join(Garage.race_wins.map(func(w): return "[X] " if w else "[ ] "))
	var bosses := "%d/%d" % [Garage.engine_tier(), Garage.data.engine.bosses.size()]
	progress_label.text = "RACES WON %s  BOSSES BEATEN %s" % [wins.strip_edges(), bosses]
	if Garage.unlock_all:
		progress_label.text = "EVERYTHING UNLOCKED (THIS SESSION ONLY, NOT SAVED)"
	for child in content.get_children():
		child.queue_free()
		content.remove_child(child)
	marks = []
	match tab:
		0:
			_build_paint()
		1:
			_build_wheels()
		2:
			_build_engine()
	hint_label.text = ""
	_rebuild_car()


# ---------------------------------------------------------------------------------------------------
# Building the tabs
# ---------------------------------------------------------------------------------------------------

func _section(title: String) -> void:
	var l := UI.label(title, 16, UI.CYAN)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	content.add_child(l)


## A grid of colour squares for one option (body, glow, flame or rim_color).
func _colour_grid(key: String) -> void:
	var grid := GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	content.add_child(grid)
	var car: Dictionary = _car()
	for o: Dictionary in Garage.options(key):
		var colour := Color(String(o.color)) if o.has("color") else Color(String(car.paint if key == "body" else car.neon))
		var b := Button.new()
		b.custom_minimum_size = Vector2(SWATCH, SWATCH)
		_style_swatch(b, colour, Garage.is_unlocked(o.unlock), false)
		if not Garage.is_unlocked(o.unlock):
			b.text = "X"
			b.add_theme_font_override("font", UI.font())
			b.add_theme_font_size_override("font_size", 16)
			b.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
		_wire(b, key, o)
		grid.add_child(b)
		marks.append({"button": b, "key": key, "id": o.id, "colour": colour, "open": Garage.is_unlocked(o.unlock)})
	_mark_chosen()


## A row of text buttons for one option (plate, rim, tire).
func _text_row(key: String, columns: int, size := 15) -> void:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	content.add_child(grid)
	for o: Dictionary in Garage.options(key):
		var open: bool = Garage.is_unlocked(o.unlock)
		var b := UI.button(String(o.name), UI.PINK if open else Color(1, 1, 1, 0.3), size)
		b.custom_minimum_size = Vector2(0, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not open:
			b.modulate = Color(1, 1, 1, 0.5)
		_wire(b, key, o)
		grid.add_child(b)
		marks.append({"button": b, "key": key, "id": o.id, "colour": null, "open": open})
	_mark_chosen()


func _build_paint() -> void:
	_section("BODY COLOUR")
	_colour_grid("body")
	_section("UNDERGLOW")
	_colour_grid("glow")
	_section("BOOST FLAME")
	_colour_grid("flame")
	_section("NUMBER PLATE")
	_text_row("plate", 3)


func _build_wheels() -> void:
	_section("TYRES  (LOOSE SLIDES, TIGHT GRIPS)")
	_text_row("tire", 5, 14)
	_section("RIM DESIGN")
	_text_row("rim", 5, 13)
	_section("RIM COLOUR")
	_colour_grid("rim_color")


func _build_engine() -> void:
	_section("ENGINE  (ONE UPGRADE PER BOSS YOU BEAT)")
	var per_speed := int(round(Garage.data.engine.top_speed_per_tier * 100.0))
	var per_accel := int(round(Garage.data.engine.accel_per_tier * 100.0))
	var tier := 0
	for boss: Dictionary in Garage.data.engine.bosses:
		tier += 1
		var rule := {"type": "boss", "id": boss.id}
		var open: bool = Garage.is_unlocked(rule)
		var text := "TIER %d  %s  +%d%% SPEED  +%d%% ACCEL   %s" % [tier, String(boss.name), per_speed, per_accel, "ON" if open else "LOCKED"]
		var b := UI.button(text, UI.YELLOW if open else Color(1, 1, 1, 0.35), 15)
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not open:
			b.modulate = Color(1, 1, 1, 0.55)
		b.focus_entered.connect(func(): hint_label.text = "" if open else Garage.hint_for(rule))
		b.mouse_entered.connect(func(): hint_label.text = "" if open else Garage.hint_for(rule))
		content.add_child(b)
	for n in int(Garage.data.engine.future_tiers_shown):
		tier += 1
		var future := UI.button("TIER %d  ???" % tier, Color(1, 1, 1, 0.3), 15)
		future.custom_minimum_size = Vector2(0, 40)
		future.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		future.modulate = Color(1, 1, 1, 0.4)
		future.focus_entered.connect(func(): hint_label.text = "A FUTURE BOSS")
		future.mouse_entered.connect(func(): hint_label.text = "A FUTURE BOSS")
		content.add_child(future)
	var note := UI.label("The engine upgrades apply to your car in races and Free Drive. Rivals and bosses never get one.", 14, Color(1, 1, 1, 0.7))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(note)


# ---------------------------------------------------------------------------------------------------
# Choosing
# ---------------------------------------------------------------------------------------------------

func _wire(b: Button, key: String, o: Dictionary) -> void:
	var open: bool = Garage.is_unlocked(o.unlock)
	b.focus_entered.connect(_look_at.bind(key, o, open))
	b.mouse_entered.connect(_look_at.bind(key, o, open))
	b.pressed.connect(func():
		if not open:
			hint_label.text = "%s: %s" % [String(o.name), Garage.hint_for(o.unlock)]
			return
		Sfx.play("click")
		Garage.set_option(_car().id, key, o.id)
		preview = {}
		_rebuild_car()
		_mark_chosen())


## Focus or mouse over an item: say what it is and (if it is yours) show it on the car.
func _look_at(key: String, o: Dictionary, open: bool) -> void:
	var text := String(o.name)
	if key == "tire":
		text += ": " + String(o.note)
	if not open:
		text += "  -  " + Garage.hint_for(o.unlock)
	hint_label.text = text
	if open:
		preview[key] = o.id
		_rebuild_car()


## Puts a bright border on whatever is chosen for this car.
func _mark_chosen() -> void:
	var setup: Dictionary = Garage.setup_for(_car().id)
	for m: Dictionary in marks:
		var chosen: bool = setup[m.key] == m.id
		var b: Button = m.button
		if m.colour != null:
			_style_swatch(b, m.colour, m.open, chosen)
		else:
			b.text = ("> %s <" if chosen else "%s") % b.text.trim_prefix("> ").trim_suffix(" <")


func _style_swatch(b: Button, colour: Color, open: bool, chosen: bool) -> void:
	var fill := colour if open else colour.darkened(0.7)
	var normal := StyleBoxFlat.new()
	normal.bg_color = fill
	normal.set_border_width_all(4 if chosen else 2)
	normal.border_color = Color.WHITE if chosen else Color(0, 0, 0, 0.6)
	var focus := normal.duplicate()
	focus.border_color = UI.YELLOW
	focus.set_border_width_all(4)
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, normal)
	b.add_theme_stylebox_override("focus", focus)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_leave()


func _leave() -> void:
	Game.player_car = _car()   # the car you were tuning is the one you will race
	Garage.save()
	Game.goto("main_menu")
