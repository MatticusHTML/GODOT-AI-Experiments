extends Node
## Autoload "Game". Remembers things between screens:
## the car roster, which car the player picked, and which race they are on.

var cars: Array = []             # every car, loaded from assets/data/cars.json
var player_car: Dictionary = {}  # the car the player picked
var level: int = 0               # 0, 1, 2 = race 1, 2, 3
var free_drive: bool = false     # true when the player chose FREE DRIVE on the menu
var boss_race: bool = false      # true during the bonus race against the Final Boss
var best_times := {}             # race number (0, 1, 2) -> your winning time, for the ending
var boss_time := 0.0             # your time against the Final Boss, once you beat him
var _boss := {}
var boost_lab := false           # true only when started with "Try Boost Effects.bat"
var ai_seed := -1                # -1 = every race is different. A number makes the rivals' luck repeatable (used by the tests).
var last_stun_line := ""         # the Final Boss's last stun taunt, so a retry doesn't play the same one twice in a row
var menu_music_fade := 0.0       # seconds. The start-up sequence sets this so the menu music fades in; the menu then resets it to 0
var last_device := "keyboard"    # "keyboard" or "controller", whichever was touched last


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep noticing the last-used device while paused
	var text := FileAccess.get_file_as_string("res://assets/data/cars.json")
	cars = JSON.parse_string(text)
	player_car = cars[0]
	_setup_controls()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		last_device = "keyboard"
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		last_device = "controller"


func portrait(car: Dictionary) -> Texture2D:
	var path := "res://assets/portraits/%s.webp" % car.id
	if ResourceLoader.exists(path):
		return load(path)
	return null


## Random rivals for a race, never the same car as the player.
func pick_enemies(count: int) -> Array:
	var pool := cars.filter(func(c): return c.id != player_car.id)
	pool.shuffle()
	return pool.slice(0, count)


## Everything about the Final Boss (his car and his lines), from assets/data/boss.json.
## He is kept out of `cars`, so he can't show up in car select, races or Free Drive.
func boss() -> Dictionary:
	if _boss.is_empty():
		_boss = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/boss.json"))
	return _boss


## Which version of one of the Final Boss's lines to use. Some of his lines are about
## frogs, so they have a second version (ending in _other) for every driver except Dan.
func boss_line(key: String) -> String:
	if player_car.id != "kaeru" and boss().voice.has(key + "_other"):
		return key + "_other"
	return key


func goto(scene_name: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred("res://scenes/%s.tscn" % scene_name)


# --- Controls -----------------------------------------------------------------
# Made in code so keyboard and gamepad bindings are easy to read and change.

func _setup_controls() -> void:
	_add_action("accelerate", [KEY_W, KEY_UP], [], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_action("brake", [KEY_S, KEY_DOWN], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_action("steer_left", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_add_action("steer_right", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_add_action("nitro", [KEY_SPACE, KEY_SHIFT], [JOY_BUTTON_A])
	_add_action("reset_car", [KEY_R], [JOY_BUTTON_Y])
	_add_action("pause", [KEY_ESCAPE], [JOY_BUTTON_START])
	# Godot's built-in menu actions have no controller buttons for these two.
	_add_pad_button("ui_accept", JOY_BUTTON_A)
	_add_pad_button("ui_cancel", JOY_BUTTON_B)


func _add_pad_button(action: String, button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.device = -1
	if not InputMap.action_has_event(action, e):
		InputMap.action_add_event(action, e)


func _add_action(action: String, keys: Array, buttons: Array, axis := -1, axis_dir := 0.0) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.device = -1
		InputMap.action_add_event(action, e)
	if axis >= 0:
		var e := InputEventJoypadMotion.new()
		e.axis = axis as JoyAxis
		e.axis_value = axis_dir
		e.device = -1
		InputMap.action_add_event(action, e)
