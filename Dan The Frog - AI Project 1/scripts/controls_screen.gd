class_name ControlsScreen
extends CanvasLayer
## The CONTROLS screen: what every key and every controller button does.
## Nothing here is typed in by hand. It reads Godot's InputMap (the real bindings,
## set up in game.gd), so if a binding changes, this screen changes with it.

## What to show, in order: a label, then the input actions that belong to it.
const ROWS := [
	["ACCELERATE", ["accelerate"]],
	["BRAKE / REVERSE", ["brake"]],
	["STEER", ["steer_left", "steer_right"]],
	["BOOST", ["nitro"]],
	["RESET CAR", ["reset_car"]],
	["PAUSE / FREE DRIVE MENU", ["pause"]],
	["MOVE IN MENUS", ["ui_up", "ui_down", "ui_left", "ui_right"]],
	["CONFIRM", ["ui_accept"]],
	["BACK", ["ui_cancel"]],
]

static var current: ControlsScreen = null

var page := PanelContainer.new()
var tabs: Array[Button] = []
var back_button: Button
var came_from: Control = null  # whatever had focus before, so we can give it back


## Opens the screen on top of whatever is showing.
static func open(from: Node) -> void:
	if is_instance_valid(current):
		return
	current = ControlsScreen.new()
	current.came_from = from.get_viewport().gui_get_focus_owner()
	from.add_child(current)


static func is_open() -> bool:
	return is_instance_valid(current) and not current.is_queued_for_deletion()


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS  # it has to work from the pause menu too
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0, 0.03, 0.95)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var column := UI.centered_column(dim, 10)
	column.add_child(UI.label("CONTROLS", 44, UI.PINK))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	var group := ButtonGroup.new()
	for i in 2:
		var tab := UI.button(["KEYBOARD", "CONTROLLER"][i], UI.CYAN, 22)
		tab.custom_minimum_size.x = 280
		tab.toggle_mode = true
		tab.button_group = group
		tab.pressed.connect(show_tab.bind(i))
		row.add_child(tab)
		tabs.append(tab)

	page.add_theme_stylebox_override("panel", UI.box(UI.CYAN))
	page.custom_minimum_size = Vector2(1120, 460)
	column.add_child(page)
	back_button = UI.button("BACK", UI.YELLOW, 24)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(close)
	column.add_child(back_button)

	# Open on whichever one the player touched last.
	var first := 1 if Game.last_device == "controller" else 0
	tabs[first].button_pressed = true
	show_tab(first)
	tabs[first].grab_focus.call_deferred()


func show_tab(index: int) -> void:
	for child in page.get_children():
		child.queue_free()
	page.add_child(_keyboard_page() if index == 0 else _controller_page())


func close() -> void:
	queue_free()
	if is_instance_valid(came_from) and came_from.is_inside_tree():
		came_from.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()


# --- Reading the bindings --------------------------------------------------------------

## The keyboard keys bound to some actions, as short names like "W" or "SPACE".
static func keys_for(actions: Array) -> Array[String]:
	var names: Array[String] = []
	for action: String in actions:
		for event in InputMap.action_get_events(action):
			var key := event as InputEventKey
			if key == null:
				continue
			var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
			var text := OS.get_keycode_string(code).to_upper()
			text = {"ESCAPE": "ESC", "KP ENTER": ""}.get(text, text)
			if text != "" and not names.has(text):
				names.append(text)
	return names


## The controller parts bound to some actions, as names like "RT" or "A".
static func pad_for(actions: Array) -> Array[String]:
	const BUTTONS := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_START: "START", JOY_BUTTON_BACK: "BACK",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_DPAD_UP: "D-PAD", JOY_BUTTON_DPAD_DOWN: "D-PAD",
		JOY_BUTTON_DPAD_LEFT: "D-PAD", JOY_BUTTON_DPAD_RIGHT: "D-PAD"}
	const AXES := {JOY_AXIS_LEFT_X: "LEFT STICK", JOY_AXIS_LEFT_Y: "LEFT STICK",
		JOY_AXIS_RIGHT_X: "RIGHT STICK", JOY_AXIS_RIGHT_Y: "RIGHT STICK",
		JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}
	var names: Array[String] = []
	for action: String in actions:
		for event in InputMap.action_get_events(action):
			var text := ""
			if event is InputEventJoypadButton:
				text = BUTTONS.get(event.button_index, "")
			elif event is InputEventJoypadMotion:
				text = AXES.get(event.axis, "")
			if text != "" and not names.has(text):
				names.append(text)
	return names


# --- The two pages ---------------------------------------------------------------------

func _keyboard_page() -> Control:
	var list := VBoxContainer.new()
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation", 9)
	for entry in ROWS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var what := UI.label(entry[0], 21, UI.YELLOW)
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		what.custom_minimum_size.x = 440
		line.add_child(what)
		var gap := Control.new()
		gap.custom_minimum_size.x = 18
		line.add_child(gap)
		for key in keys_for(entry[1]):
			line.add_child(_keycap(key))
		list.add_child(line)
	return list


func _keycap(text: String) -> Control:
	var cap := PanelContainer.new()
	var style := UI.box(UI.CYAN, Color(0.05, 0.1, 0.16, 1))
	style.set_content_margin_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.set_corner_radius_all(7)
	style.border_width_bottom = 6  # the chunky bottom edge is what makes it look like a key
	style.shadow_size = 4
	cap.add_theme_stylebox_override("panel", style)
	cap.custom_minimum_size.x = 46
	cap.add_child(UI.label(text, 19))
	return cap


func _controller_page() -> Control:
	var art := PadArt.new()
	art.custom_minimum_size = Vector2(1090, 430)
	return art


## Draws a controller, with a line from each part to what it does.
class PadArt extends Control:
	# Where each part is on the drawing, and where its label goes: [part, label, is on the left]
	const PARTS := {
		"LT": [Vector2(415, 62), Vector2(300, 45), true],
		"LB": [Vector2(422, 104), Vector2(300, 100), true],
		"LEFT STICK": [Vector2(428, 185), Vector2(300, 185), true],
		"D-PAD": [Vector2(472, 275), Vector2(300, 290), true],
		"RT": [Vector2(675, 62), Vector2(790, 45), false],
		"RB": [Vector2(668, 104), Vector2(790, 100), false],
		"Y": [Vector2(662, 150), Vector2(790, 150), false],
		"B": [Vector2(699, 187), Vector2(790, 205), false],
		"A": [Vector2(662, 224), Vector2(790, 275), false],
		"X": [Vector2(625, 187), Vector2(790, 330), false],
		"START": [Vector2(586, 166), Vector2(545, 395), false],
	}

	func _draw() -> void:
		var cyan := UI.CYAN
		var font := UI.font()
		# Body and grips
		var body := PackedVector2Array([
			Vector2(385, 120), Vector2(455, 100), Vector2(635, 100), Vector2(705, 120),
			Vector2(750, 210), Vector2(775, 340), Vector2(725, 375), Vector2(640, 285),
			Vector2(450, 285), Vector2(365, 375), Vector2(315, 340), Vector2(340, 210), Vector2(385, 120)])
		draw_colored_polygon(body, Color(0.06, 0.03, 0.12))
		draw_polyline(body, cyan, 3.0, true)
		# Triggers and bumpers
		for x in [390.0, 650.0]:
			draw_rect(Rect2(x, 42, 50, 42), Color(0.06, 0.03, 0.12))
			draw_rect(Rect2(x, 42, 50, 42), UI.PINK, false, 3.0)
			draw_rect(Rect2(x - 8, 92, 68, 22), Color(0.06, 0.03, 0.12))
			draw_rect(Rect2(x - 8, 92, 68, 22), cyan, false, 3.0)
		# Sticks
		for stick in [Vector2(428, 185), Vector2(605, 250)]:
			draw_circle(stick, 36, Color(0.02, 0.01, 0.05))
			draw_arc(stick, 36, 0, TAU, 48, UI.PINK, 3.0, true)
			draw_circle(stick, 20, Color(0.16, 0.08, 0.28))
		# D-pad
		draw_rect(Rect2(460, 237, 24, 76), Color(0.16, 0.08, 0.28))
		draw_rect(Rect2(434, 263, 76, 24), Color(0.16, 0.08, 0.28))
		# Face buttons
		var faces := {"Y": [Vector2(662, 150), Color("ffe14d")], "B": [Vector2(699, 187), Color("ff3b3b")],
			"A": [Vector2(662, 224), Color("39ff14")], "X": [Vector2(625, 187), Color("3b9bff")]}
		for letter: String in faces:
			var at: Vector2 = faces[letter][0]
			draw_circle(at, 19, Color(0.02, 0.01, 0.05))
			draw_arc(at, 19, 0, TAU, 32, faces[letter][1], 3.0, true)
			draw_string(font, at + Vector2(-7, 8), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, faces[letter][1])
		# Start
		draw_circle(Vector2(586, 166), 13, Color(0.02, 0.01, 0.05))
		draw_arc(Vector2(586, 166), 13, 0, TAU, 24, cyan, 2.5, true)

		# What each part does, gathered from the real bindings
		var jobs := {}
		for entry in ControlsScreen.ROWS:
			for part in ControlsScreen.pad_for(entry[1]):
				if not jobs.has(part):
					jobs[part] = []
				jobs[part].append(entry[0])
		for part: String in jobs:
			if not PARTS.has(part):
				continue
			var spot: Vector2 = PARTS[part][0]
			var label_at: Vector2 = PARTS[part][1]
			draw_line(spot, label_at, Color(UI.YELLOW, 0.75), 2.0, true)
			draw_circle(spot, 5, UI.YELLOW)
			var lines: Array = jobs[part]
			for n in lines.size():
				var text: String = lines[n]
				if text == "PAUSE / FREE DRIVE MENU":
					text = "PAUSE / MENU"
				var y := label_at.y + 7 + n * 25
				if part == "START":
					draw_string(font, Vector2(label_at.x - 200, y + 14), text + "  (START)", HORIZONTAL_ALIGNMENT_CENTER, 400, 19, UI.YELLOW)
				elif PARTS[part][2]:
					draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_RIGHT, label_at.x - 10, 19, UI.YELLOW)
				else:
					draw_string(font, Vector2(label_at.x + 12, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.YELLOW)
