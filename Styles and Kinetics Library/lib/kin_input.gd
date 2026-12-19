class_name KinInput
extends RefCounted
## Registers the input actions every demo uses (keyboard + gamepad), only if they do not exist yet.
## All names start with "kin_" so they never clash with a game's own actions.
##
## REUSE: copy this file next to any demo. Call KinInput.setup() once (every demo does it in _ready).
## Or ignore it and wire your own actions: the demos only read the names listed below.
##
##   kin_left kin_right kin_up kin_down   move (WASD / arrows / left stick / d-pad)
##   kin_jump                             Space / K / pad A
##   kin_dash                             Shift / L / pad X
##   kin_fire                             J / left mouse / pad right trigger
##   kin_alt                              right mouse / pad left trigger
##   kin_action                           E / pad Y

static func setup() -> void:
	if InputMap.has_action("kin_left"):
		return
	_keys("kin_left", [KEY_A, KEY_LEFT])
	_keys("kin_right", [KEY_D, KEY_RIGHT])
	_keys("kin_up", [KEY_W, KEY_UP])
	_keys("kin_down", [KEY_S, KEY_DOWN])
	_keys("kin_jump", [KEY_SPACE, KEY_K])
	_keys("kin_dash", [KEY_SHIFT, KEY_L])
	_keys("kin_fire", [KEY_J])
	_keys("kin_action", [KEY_E])
	_axis("kin_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("kin_right", JOY_AXIS_LEFT_X, 1.0)
	_axis("kin_up", JOY_AXIS_LEFT_Y, -1.0)
	_axis("kin_down", JOY_AXIS_LEFT_Y, 1.0)
	_button("kin_left", JOY_BUTTON_DPAD_LEFT)
	_button("kin_right", JOY_BUTTON_DPAD_RIGHT)
	_button("kin_up", JOY_BUTTON_DPAD_UP)
	_button("kin_down", JOY_BUTTON_DPAD_DOWN)
	_button("kin_jump", JOY_BUTTON_A)
	_button("kin_dash", JOY_BUTTON_X)
	_button("kin_action", JOY_BUTTON_Y)
	_axis("kin_fire", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axis("kin_alt", JOY_AXIS_TRIGGER_LEFT, 1.0)
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	_add("kin_fire", m)
	var r := InputEventMouseButton.new()
	r.button_index = MOUSE_BUTTON_RIGHT
	_add("kin_alt", r)

## The move stick/keys as one vector (length up to 1).
static func move() -> Vector2:
	return Input.get_vector("kin_left", "kin_right", "kin_up", "kin_down")

static func _add(action: String, ev: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	InputMap.action_add_event(action, ev)

static func _keys(action: String, codes: Array) -> void:
	for c in codes:
		var e := InputEventKey.new()
		e.physical_keycode = c as Key
		_add(action, e)

static func _axis(action: String, axis: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis as JoyAxis
	e.axis_value = value
	_add(action, e)

static func _button(action: String, button: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button as JoyButton
	_add(action, e)
