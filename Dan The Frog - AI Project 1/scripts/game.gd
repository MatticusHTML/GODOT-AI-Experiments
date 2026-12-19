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
var bracket: Array = []          # this campaign's rivals: three groups of three cars, one group per race (empty until a campaign starts)
var bracket_for := ""            # the id of the player's car the bracket was made for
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


# --- The campaign "bracket" -------------------------------------------------------------------------------
# Races 1, 2 and 3 each have their OWN three rivals: nine different drivers per campaign, so it feels like fighting
# your way through a bracket. They are picked when a campaign starts (after you choose your car) and stay the same
# if you retry a race. Starting a new campaign picks new ones.

const BRACKET_SIZE := 3              # rivals per race
const BRACKET_SPREAD_LIMIT := 3      # the three groups' total top-speed ratings may differ by at most this much,
									 # so no race gets all the quick drivers and another all the slow ones
const BRACKET_TRIES := 300           # random splits to try before falling back to a guaranteed fair "snake draft"


## Picks the nine rivals for a new campaign. Call it when the player starts a new run (see car_select.gd).
func start_campaign() -> void:
	var rng := RandomNumberGenerator.new()
	if ai_seed >= 0:
		rng.seed = hash([ai_seed, "bracket", player_car.id])   # tests: the same seed always gives the same bracket
	else:
		rng.randomize()
	var pool: Array = cars.filter(func(c): return c.id != player_car.id)
	_shuffle(pool, rng)
	var nine: Array = pool.slice(0, BRACKET_SIZE * 3)
	var groups: Array = []
	for attempt in BRACKET_TRIES:
		_shuffle(nine, rng)
		groups = [nine.slice(0, 3), nine.slice(3, 6), nine.slice(6, 9)]
		if bracket_spread(groups) <= BRACKET_SPREAD_LIMIT:
			break
		groups = []
	if groups.is_empty():
		groups = _snake_draft(nine)
	bracket = groups
	bracket_for = player_car.id


## The three rivals for race `level` (0, 1 or 2). Starts a campaign first if there isn't one for this car yet.
func rivals_for(level: int) -> Array:
	if bracket.size() != 3 or bracket_for != player_car.id:
		start_campaign()
	return bracket[clampi(level, 0, 2)]


## How uneven a split is: the biggest minus the smallest group total of the top-speed rating.
static func bracket_spread(groups: Array) -> int:
	var sums: Array[int] = []
	for g: Array in groups:
		var total := 0
		for c: Dictionary in g:
			total += int(c.speed)
		sums.append(total)
	return sums.max() - sums.min()


## A guaranteed-fair split: deal the nine cars, fastest first, to the groups in the order 1 2 3 3 2 1 1 2 3.
func _snake_draft(nine: Array) -> Array:
	var sorted := nine.duplicate()
	sorted.sort_custom(func(a, b): return a.speed > b.speed)
	var groups: Array = [[], [], []]
	var order := [0, 1, 2, 2, 1, 0, 0, 1, 2]
	for i in sorted.size():
		groups[order[i]].append(sorted[i])
	return groups


func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = list[i]
		list[i] = list[j]
		list[j] = tmp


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
