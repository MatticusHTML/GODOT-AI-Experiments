extends Node
## Autoload "Options": the saved settings, and what was picked for the next match.

const SCREAM := ["Full", "Half", "Off"]

var path := "user://marble_hunter_options.cfg"      # the tests use another file
var scream := 0                          # 0 full, 1 half, 2 off
var master := 0.8
var music := 0.8
var effects := 0.8
var mouse := 1.0
var quality := 2                         # 0 low, 1 medium, 2 high
var fullscreen := false

# the next match
var beta := false
var marble := 0                          # index into MarbleKinds.LIST
var rivals: Array = []                   # three more
var seen_intro := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_file()
	apply.call_deferred()


func load_file() -> void:
	var cf := ConfigFile.new()
	if cf.load(path) == OK:
		scream = clampi(int(cf.get_value("sound", "scream", 0)), 0, 2)
		master = clampf(float(cf.get_value("sound", "master", master)), 0.0, 1.0)
		music = clampf(float(cf.get_value("sound", "music", music)), 0.0, 1.0)
		effects = clampf(float(cf.get_value("sound", "effects", effects)), 0.0, 1.0)
		mouse = clampf(float(cf.get_value("game", "mouse", mouse)), 0.2, 3.0)
		quality = clampi(int(cf.get_value("game", "quality", quality)), 0, 2)
		fullscreen = bool(cf.get_value("game", "fullscreen", false))
		beta = bool(cf.get_value("game", "beta", false))
		marble = clampi(int(cf.get_value("game", "marble", 0)), 0, 7)


func save() -> void:
	var cf := ConfigFile.new()
	for k in ["scream", "master", "music", "effects"]:
		cf.set_value("sound", k, get(k))
	for k in ["mouse", "quality", "fullscreen", "beta", "marble"]:
		cf.set_value("game", k, get(k))
	cf.save(path)


func apply() -> void:
	Sound.set_volumes()
	var v := get_viewport()
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	v.scaling_3d_scale = 0.8 if quality == 0 else 1.0
	if DisplayServer.get_name() != "headless":
		var w := get_window()
		if fullscreen and w.mode != Window.MODE_FULLSCREEN:
			w.mode = Window.MODE_FULLSCREEN
		elif not fullscreen and w.mode == Window.MODE_FULLSCREEN:
			w.mode = Window.MODE_WINDOWED


## Three different marbles for the computer, never the player's.
func pick_rivals() -> Array:
	var all := range(8)
	all.erase(marble)
	all.shuffle()
	rivals = all.slice(0, 3)
	return rivals
