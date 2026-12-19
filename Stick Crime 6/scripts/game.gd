extends Node
## Settings that last between runs (partner choice, volume, mouse, blood) and the key bindings.

signal settings_changed

const SAVE := "user://settings.cfg"

var partner := "sol"          # "sol" or "kay"
var master_volume := 0.8
var voice_volume := 1.0
var mouse_sens := 1.0
var invert_y := false
var blood := true
var fullscreen := false

# Who each partner is, so the menu and the world agree.
const PARTNERS := {
	"sol": {"name": "Sol", "blurb": "Ex-bartender. All hustle, no patience."},
	"kay": {"name": "Kay", "blurb": "Chaos with a phone. Films everything."},
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	_bind_keys()
	_apply_window()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK:
		return
	partner = cfg.get_value("game", "partner", partner)
	if not PARTNERS.has(partner):
		partner = "sol"
	master_volume = cfg.get_value("audio", "master", master_volume)
	voice_volume = cfg.get_value("audio", "voice", voice_volume)
	mouse_sens = cfg.get_value("controls", "mouse_sens", mouse_sens)
	invert_y = cfg.get_value("controls", "invert_y", invert_y)
	blood = cfg.get_value("game", "blood", blood)
	fullscreen = cfg.get_value("video", "fullscreen", fullscreen)


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "partner", partner)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "voice", voice_volume)
	cfg.set_value("controls", "mouse_sens", mouse_sens)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("game", "blood", blood)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.save(SAVE)
	_apply_window()
	settings_changed.emit()


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want and not (want == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
		DisplayServer.window_set_mode(want)


func _bind_keys() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT], "jump": [KEY_SPACE], "interact": [KEY_E], "shop": [KEY_Q],
		"vehicle": [KEY_F], "handbrake": [KEY_SPACE], "reload": [KEY_R], "map": [KEY_M, KEY_TAB],
		"pause": [KEY_ESCAPE, KEY_P], "horn": [KEY_H], "partner_talk": [KEY_T],
		"weapon_1": [KEY_1], "weapon_2": [KEY_2], "weapon_3": [KEY_3], "weapon_4": [KEY_4],
		"weapon_5": [KEY_5], "weapon_6": [KEY_6],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for pair in [["attack", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)
	# a game pad works too (left stick, right stick look is read directly in the player script)
	var pad := {"attack": JOY_BUTTON_RIGHT_SHOULDER, "aim": JOY_BUTTON_LEFT_SHOULDER, "jump": JOY_BUTTON_A,
		"interact": JOY_BUTTON_X, "vehicle": JOY_BUTTON_Y, "sprint": JOY_BUTTON_LEFT_STICK, "pause": JOY_BUTTON_START,
		"shop": JOY_BUTTON_B, "map": JOY_BUTTON_BACK}
	for action in pad:
		var jb := InputEventJoypadButton.new()
		jb.button_index = pad[action]
		InputMap.action_add_event(action, jb)
	for axis in [["move_left", JOY_AXIS_LEFT_X, -1.0], ["move_right", JOY_AXIS_LEFT_X, 1.0],
			["move_forward", JOY_AXIS_LEFT_Y, -1.0], ["move_back", JOY_AXIS_LEFT_Y, 1.0]]:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axis[1]
		jm.axis_value = axis[2]
		InputMap.action_add_event(axis[0], jm)
