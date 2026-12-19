extends Node
## Global game state: the character list, who is flying, the squad, settings, and screen changes.

const SETTINGS_PATH := "user://settings.cfg"

## The one pilot you can fly in this rough draft, and the default squad of NPC wingmen.
const PLAYABLE := ["juno"]
const DEFAULT_SQUAD := ["ines", "pixel", "ozzo"]

var characters: Array = []          # dictionaries from data/characters.json
var by_id: Dictionary = {}
var pilot := "juno"
var squad: Array = DEFAULT_SQUAD.duplicate()
var mission_id := 1                 # 1, 2, or 0 for free fly
var menu_style := 0                 # which of the 4 main menu designs is showing
var shortlist: Array = []           # character ids the dev marked in the roster screen
var master_volume := 0.8
var unlocked := 1                   # highest mission unlocked
var last_result: Dictionary = {}


func _ready() -> void:
	_load_characters()
	_load_settings()
	_setup_input()
	_setup_theme()


func _load_characters() -> void:
	var text := FileAccess.get_file_as_string("res://data/characters.json")
	var data = JSON.parse_string(text)
	if data is Array:
		characters = data
		for c in characters:
			by_id[c.id] = c


func character(id: String) -> Dictionary:
	return by_id.get(id, {})


func portrait(id: String) -> Texture2D:
	return load("res://assets/portraits/%s.webp" % id)


func ship_art(id: String) -> Texture2D:
	return load("res://assets/ships/%s.webp" % id)


func color_of(id: String) -> Color:
	return Color(character(id).get("color", "#ffffff"))


## A voice line as shown on screen: the [delivery tags] are only for recording, so they are taken out.
func clean_line(text: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]\\s*")
	return re.sub(text, "", true).strip_edges()


func voice_path(id: String, n: int) -> String:
	return "res://assets/voices/%s_%d.ogg" % [id, n]


func go(scene: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % scene)


# ---------------------------------------------------------------- settings

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	menu_style = int(cfg.get_value("ui", "menu_style", 0))
	shortlist = cfg.get_value("ui", "shortlist", [])
	master_volume = float(cfg.get_value("audio", "master", 0.8))
	unlocked = int(cfg.get_value("progress", "unlocked", 1))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("ui", "menu_style", menu_style)
	cfg.set_value("ui", "shortlist", shortlist)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("progress", "unlocked", unlocked)
	cfg.save(SETTINGS_PATH)


# ---------------------------------------------------------------- controls

func _add_action(action: String, keys: Array, pad_buttons: Array = [], axis: Array = []) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for b in pad_buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b
		InputMap.action_add_event(action, jb)
	if axis.size() == 2:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axis[0]
		jm.axis_value = axis[1]
		InputMap.action_add_event(action, jm)


func _setup_input() -> void:
	_add_action("fly_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [JOY_AXIS_LEFT_X, -1.0])
	_add_action("fly_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [JOY_AXIS_LEFT_X, 1.0])
	_add_action("fly_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], [JOY_AXIS_LEFT_Y, -1.0])
	_add_action("fly_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], [JOY_AXIS_LEFT_Y, 1.0])
	_add_action("fire", [KEY_SPACE, KEY_J], [JOY_BUTTON_A])
	_add_action("boost", [KEY_SHIFT, KEY_K], [JOY_BUTTON_RIGHT_SHOULDER])
	_add_action("brake", [KEY_CTRL, KEY_L], [JOY_BUTTON_LEFT_SHOULDER])
	_add_action("roll_left", [KEY_Q], [JOY_BUTTON_X])
	_add_action("roll_right", [KEY_E], [JOY_BUTTON_B])
	_add_action("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])


# ---------------------------------------------------------------- look

var font_display: Font
var font_body: Font


func _setup_theme() -> void:
	var display := SystemFont.new()
	display.font_names = PackedStringArray(["Bahnschrift", "Segoe UI Black", "Arial Black", "Sans-Serif"])
	display.font_weight = 700
	font_display = display
	var body := SystemFont.new()
	body.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Sans-Serif"])
	font_body = body
	var theme := Theme.new()
	theme.default_font = body
	theme.default_font_size = 18
	get_tree().root.theme = theme
