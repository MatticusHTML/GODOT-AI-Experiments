extends Node
## Autoload "Settings". Player options, saved to user://settings.cfg
## so they are still there next time the game starts.

const PATH := "user://settings.cfg"

var menu_song: int = -1     # -1 = random, otherwise 0, 1 or 2
var race_song: int = -1     # -1 = random, otherwise 0, 1 or 2
var music_volume: float = 0.7
var sfx_volume: float = 0.8
var crt: bool = true        # scanlines + vignette
var pixelate: bool = false  # chunky low-res look
var fullscreen: bool = false
var trail_mode: int = 0     # trail lights: 0 = off, 1 = light (tail lights), 2 = on (Tron ribbon)
var npc_count: int = 16     # how many other drivers cruise around in Free Drive
var banter_on: bool = true       # drivers talk during races 1 to 3 (the Final Boss always talks)
var banter_volume: float = 0.8   # voice volume of all that talk


func _ready() -> void:
	_make_bus("Music")
	_make_bus("SFX")
	_add_safety_limiter()
	load_settings()
	apply()


func _make_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)


## A limiter on the very last stage of the audio. It does nothing while the mix is under -1 dB; it only
## catches the rare moment when engines, a boost, the music and a voice all peak together, so nothing ever clips.
func _add_safety_limiter() -> void:
	if not ClassDB.class_exists("AudioEffectHardLimiter"):
		return
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.release = 0.1
	AudioServer.add_bus_effect(0, limiter)


func apply() -> void:
	_set_volume("Music", music_volume)
	_set_volume("SFX", sfx_volume)
	var banter := get_node_or_null("/root/Banter")   # (it loads after this script, so it may not exist yet at start-up)
	if banter:
		banter.apply_volume()
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)


func _set_volume(bus_name: String, value: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(value, 0.0001)))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("music", "menu_song", menu_song)
	cfg.set_value("music", "race_song", race_song)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "banter_volume", banter_volume)
	cfg.set_value("banter", "on", banter_on)
	cfg.set_value("video", "crt", crt)
	cfg.set_value("video", "pixelate", pixelate)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "trail_mode", trail_mode)
	cfg.set_value("free_drive", "npc_count", npc_count)
	cfg.set_value("free_drive", "npc_default", 16)
	cfg.save(PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return  # first launch: keep the defaults above
	menu_song = clampi(cfg.get_value("music", "menu_song", menu_song), -1, 2)
	race_song = clampi(cfg.get_value("music", "race_song", race_song), -1, 2)
	music_volume = cfg.get_value("audio", "music_volume", music_volume)
	sfx_volume = cfg.get_value("audio", "sfx_volume", sfx_volume)
	banter_volume = clampf(cfg.get_value("audio", "banter_volume", banter_volume), 0.0, 1.0)
	banter_on = cfg.get_value("banter", "on", banter_on)
	crt = cfg.get_value("video", "crt", crt)
	pixelate = cfg.get_value("video", "pixelate", pixelate)
	fullscreen = cfg.get_value("video", "fullscreen", fullscreen)
	trail_mode = clampi(cfg.get_value("video", "trail_mode", trail_mode), 0, 2)
	npc_count = maxi(cfg.get_value("free_drive", "npc_count", npc_count), 0)
	# The default used to be 12. A save from back then that still says 12 moves up to 16.
	if npc_count == 12 and not cfg.has_section_key("free_drive", "npc_default"):
		npc_count = 16
