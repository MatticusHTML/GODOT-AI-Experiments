extends Control
## The GARAGE editor for ONE car (you pick the car first on garage_select.tscn): the car on a turntable, and three tabs.
##   PAINT   body colour, underglow, boost flame, number plate
##   WHEELS  tyre compound (a handling trade-off, no free speed) and rim design / colour
##   ENGINE  one small upgrade for every boss you have beaten
## Move the highlight with the arrow keys, D-pad or mouse; press to choose. Looking at an item previews it on the car at
## once. Locked items are greyed out and say how to unlock them. Every car remembers its own setup (see garage.gd).
## Turn the car with A / D or the right stick. BACK (Esc / pad B) returns to the car pick.
##
## FIXED LAYOUT: every box below has an exact position and size, and nothing inside can make it grow, shrink or move.
## Choosing an option, switching a tab or previewing an item only swaps what is drawn INSIDE the boxes, which clip
## anything that doesn't fit. (All sizes are in the game's 1280 x 720 screen units.)

const CAR_VIEW := Rect2(14, 66, 640, 584)       # the frame with the turntable
const PANEL := Rect2(668, 66, 598, 584)         # the options panel
# Inside the panel (positions relative to the panel):
const NAME_ROW := Rect2(10, 8, 578, 34)
const PROGRESS_ROW := Rect2(10, 44, 578, 20)
const TAB_Y := 68.0
const TAB_SIZE := Vector2(184, 42)
const TAB_X := [14.0, 207.0, 400.0]
const CONTENT := Rect2(10, 118, 578, 396)       # the tab's controls live here (clipped to this box)
const HINT := Rect2(10, 520, 578, 54)           # the one-line explanation at the bottom (clipped)
const BOTTOM_Y := 660.0
const BOTTOM_SIZE := Vector2(300, 44)
const SWATCH := 34
const TABS := ["PAINT", "WHEELS", "ENGINE"]
const STICK_DEADZONE := 0.2

var car: Dictionary = {}              # the car being edited
var tab := 0
var turntable := Node3D.new()
var model: Node3D
var car_frame: Panel
var panel: Panel
var view_container: SubViewportContainer
var name_label: Label
var progress_label: Label
var hint_label: Label
var content_box: Control
var content := VBoxContainer.new()
var hint_box: Control
var tab_buttons: Array[Button] = []
var bottom_buttons: Array[Button] = []
var title_label: Label
var preview: Dictionary = {}          # option key -> id: what you are looking at right now (not yet chosen)
var marks: Array = []                 # [{button, key, id, colour, open}] so chosen items can be highlighted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	car = Game.player_car
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	title_label = _fixed_label("GARAGE", Rect2(0, 8, 1280, 52), 44, UI.PINK, self)
	_build_car_view()
	_build_panel()
	var reset := _fixed_button("RESET THIS CAR", Rect2(Vector2(330, BOTTOM_Y), BOTTOM_SIZE), UI.CYAN, 20, self)
	reset.pressed.connect(func():
		Garage.reset_car(car.id)
		_refresh())
	var back := _fixed_button("BACK TO CAR PICK", Rect2(Vector2(650, BOTTOM_Y), BOTTOM_SIZE), UI.YELLOW, 20, self)
	back.pressed.connect(_leave)
	bottom_buttons = [reset, back]
	_select_tab(0)
	Music.play_menu()


# ---------------------------------------------------------------------------------------------------
# Building the fixed boxes
# ---------------------------------------------------------------------------------------------------

func _fixed_label(text: String, rect: Rect2, size: int, color: Color, parent: Node) -> Label:
	var l := UI.label(text, size, color)
	l.position = rect.position
	l.size = rect.size
	l.custom_minimum_size = rect.size
	l.clip_text = true                                   # long text is cut off, never allowed to widen the box
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _fixed_button(text: String, rect: Rect2, color: Color, size: int, parent: Node) -> Button:
	var b := UI.button(text, color, size)
	b.custom_minimum_size = rect.size     # (first: UI.button asks for 300 wide, and a size can't be set below the minimum)
	b.position = rect.position
	b.size = rect.size
	b.clip_text = true
	parent.add_child(b)
	return b


func _frame(rect: Rect2, color: Color, parent: Node) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", UI.box(color))
	parent.add_child(p)
	return p


func _build_car_view() -> void:
	car_frame = _frame(CAR_VIEW, UI.CYAN, self)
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


func _build_panel() -> void:
	panel = _frame(PANEL, UI.PINK, self)
	name_label = _fixed_label("", NAME_ROW, 22, UI.YELLOW, panel)
	progress_label = _fixed_label("", PROGRESS_ROW, 15, Color(1, 1, 1, 0.8), panel)
	for i in TABS.size():
		var b := _fixed_button(TABS[i], Rect2(Vector2(TAB_X[i], TAB_Y), TAB_SIZE), UI.PINK, 18, panel)
		b.toggle_mode = true
		b.button_group = tab_buttons[0].button_group if not tab_buttons.is_empty() else ButtonGroup.new()
		b.pressed.connect(_select_tab.bind(i))
		tab_buttons.append(b)
	# The tab's controls sit in a box of exactly CONTENT's size that clips whatever is inside.
	content_box = Control.new()
	content_box.position = CONTENT.position
	content_box.size = CONTENT.size
	content_box.custom_minimum_size = CONTENT.size
	content_box.clip_contents = true
	panel.add_child(content_box)
	content.position = Vector2.ZERO
	content.add_theme_constant_override("separation", 4)
	content_box.add_child(content)
	hint_box = Control.new()
	hint_box.position = HINT.position
	hint_box.size = HINT.size
	hint_box.custom_minimum_size = HINT.size
	hint_box.clip_contents = true
	panel.add_child(hint_box)
	hint_label = UI.label("", 17, UI.YELLOW)
	hint_label.position = Vector2.ZERO
	hint_label.size = HINT.size
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	hint_label.custom_minimum_size = Vector2(HINT.size.x, 0)
	hint_box.add_child(hint_label)


## The exact rectangles of every fixed box (the tests compare these before and after changing options).
func layout_rects() -> Dictionary:
	var rects := {"title": title_label.get_global_rect(), "car_frame": car_frame.get_global_rect(),
			"view": view_container.get_global_rect(), "viewport": Rect2(Vector2.ZERO, Vector2((view_container.get_child(0) as SubViewport).size)),
			"panel": panel.get_global_rect(), "name": name_label.get_global_rect(), "progress": progress_label.get_global_rect(),
			"content": content_box.get_global_rect(), "hint": hint_box.get_global_rect()}
	for i in tab_buttons.size():
		rects["tab%d" % i] = tab_buttons[i].get_global_rect()
	for i in bottom_buttons.size():
		rects["bottom%d" % i] = bottom_buttons[i].get_global_rect()
	return rects


# ---------------------------------------------------------------------------------------------------
# The turntable
# ---------------------------------------------------------------------------------------------------

## Rebuilds the car on the turntable with the saved look, plus whatever you are previewing.
func _rebuild_car() -> void:
	if model:
		model.queue_free()
	var setup: Dictionary = Garage.setup_for(car.id)
	for key: String in preview:
		setup[key] = preview[key]
	model = CarBuilder.build(Garage.styled_with(car, setup))
	turntable.add_child(model)


func _process(delta: float) -> void:
	# Slow spin, and you can nudge it with A / D or the right stick.
	var nudge := Input.get_axis("steer_left", "steer_right")
	var stick := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(stick) > STICK_DEADZONE:
		nudge += stick
	turntable.rotation.y += delta * (0.45 + nudge * 2.4)


# ---------------------------------------------------------------------------------------------------
# Tabs
# ---------------------------------------------------------------------------------------------------

func _select_tab(i: int) -> void:
	tab = i
	for k in tab_buttons.size():
		tab_buttons[k].set_pressed_no_signal(k == i)   # exactly one tab looks selected
	preview = {}
	_refresh()


## Redraws the header, the tab's controls and the car (inside the fixed boxes).
func _refresh() -> void:
	name_label.text = "%s  -  %s" % [String(car.driver).to_upper(), String(car.car).to_upper()]
	var wins := "".join(Garage.race_wins.map(func(w): return "[X] " if w else "[ ] "))
	var bosses := "%d/%d" % [Garage.engine_tier(), Garage.data.engine.bosses.size()]
	progress_label.text = "RACES WON %s  BOSSES BEATEN %s" % [wins.strip_edges(), bosses]
	if Garage.unlock_all:
		progress_label.text = "EVERYTHING UNLOCKED (THIS SESSION ONLY, NOT SAVED)"
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	content.size = CONTENT.size       # (the column is always exactly the box's size: it can't grow the box)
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


func _section(title: String) -> void:
	var l := UI.label(title, 16, UI.CYAN)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(CONTENT.size.x, 20)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(l)


## A grid of colour squares for one option (body, glow, flame or rim_color).
func _colour_grid(key: String) -> void:
	var grid := GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	content.add_child(grid)
	for o: Dictionary in Garage.options(key):
		var colour := Color(String(o.color)) if o.has("color") else Color(String(car.paint if key == "body" else car.neon))
		var b := Button.new()
		b.custom_minimum_size = Vector2(SWATCH, SWATCH)
		var open: bool = Garage.is_unlocked(o.unlock)
		_style_swatch(b, colour, open, false)
		if not open:
			b.text = "X"
			b.add_theme_font_override("font", UI.font())
			b.add_theme_font_size_override("font_size", 16)
			b.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
		_wire(b, key, o)
		grid.add_child(b)
		marks.append({"button": b, "key": key, "id": o.id, "colour": colour, "open": open})
	_mark_chosen()


## A row of text buttons for one option (plate, rim, tire). Every button has the same fixed width.
func _text_row(key: String, columns: int, size := 15) -> void:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	content.add_child(grid)
	var width := (CONTENT.size.x - 6.0 * (columns - 1)) / columns
	for o: Dictionary in Garage.options(key):
		var open: bool = Garage.is_unlocked(o.unlock)
		var b := Button.new()
		b.text = String(o.name)
		b.add_theme_font_override("font", UI.font())
		b.add_theme_font_size_override("font_size", size)
		b.custom_minimum_size = Vector2(width, 30)
		b.clip_text = true
		_style_text_button(b, open, false)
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
		b.custom_minimum_size = Vector2(CONTENT.size.x, 40)
		b.clip_text = true
		if not open:
			b.modulate = Color(1, 1, 1, 0.55)
		b.focus_entered.connect(func(): hint_label.text = "" if open else Garage.hint_for(rule))
		b.mouse_entered.connect(func(): hint_label.text = "" if open else Garage.hint_for(rule))
		content.add_child(b)
	for n in int(Garage.data.engine.future_tiers_shown):
		tier += 1
		var future := UI.button("TIER %d  ???" % tier, Color(1, 1, 1, 0.3), 15)
		future.custom_minimum_size = Vector2(CONTENT.size.x, 40)
		future.clip_text = true
		future.modulate = Color(1, 1, 1, 0.4)
		future.focus_entered.connect(func(): hint_label.text = "A FUTURE BOSS")
		future.mouse_entered.connect(func(): hint_label.text = "A FUTURE BOSS")
		content.add_child(future)
	var note := UI.label("The engine upgrades apply to your car in races and Free Drive. Rivals and bosses never get one.", 14, Color(1, 1, 1, 0.7))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(CONTENT.size.x, 40)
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
		Garage.set_option(car.id, key, o.id)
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
	var setup: Dictionary = Garage.setup_for(car.id)
	for m: Dictionary in marks:
		var chosen: bool = setup[m.key] == m.id
		var b: Button = m.button
		if m.colour != null:
			_style_swatch(b, m.colour, m.open, chosen)
		else:
			_style_text_button(b, m.open, chosen)   # (the chosen one gets a bright frame; its text never changes width)


## Small flat boxes for the text buttons, so a row is always the same height; the chosen one has a bright white frame.
func _style_text_button(b: Button, open: bool, chosen: bool) -> void:
	var colour := UI.PINK if open else Color(1, 1, 1, 0.3)
	var normal := UI.box(Color.WHITE if chosen else Color(colour, 0.6), Color(colour, 0.3 if chosen else 0.0) if open else Color(0, 0, 0, 0.3))
	normal.set_content_margin_all(3)
	normal.shadow_size = 0
	normal.set_border_width_all(4 if chosen else 2)
	var focus := UI.box(UI.YELLOW, Color(0, 0, 0, 0))
	focus.set_content_margin_all(3)
	focus.set_border_width_all(4)
	focus.shadow_size = 0
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, normal)
	b.add_theme_stylebox_override("focus", focus)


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


## Back to the car pick (which then goes back to the main menu).
func _leave() -> void:
	Garage.save()
	Game.goto("garage_select")
