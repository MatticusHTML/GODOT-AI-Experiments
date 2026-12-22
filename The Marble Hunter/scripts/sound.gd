extends Node
## Autoload "Sound". Plays one-shot sounds, 3D sounds and loops, all at levels that belong together.
## levels.json holds how loud every file really is (tools/measure_audio.py). MIX holds how loud it should be, in LUFS at the
## loudest moment, right next to you (the effects together get 5 dB more after the compressor). The opening scream is the loudest sound of the game, on its own volume setting.

const DIR := "res://assets/audio/"
const MIX := {
	"wail": -10.0,
	"stomp": -25.0, "break": -23.0, "debris": -28.0, "splinter": -27.0, "window": -28.0, "tree": -26.0, "metal": -26.0,
	"crunch": -21.0, "laugh": -22.0, "giggle_a": -25.0, "giggle_b": -25.0, "giggle_c": -25.0, "wake": -20.0,
	"swat": -26.0, "pound": -22.0, "wave": -25.0, "sweep": -25.0, "leap": -24.0, "block": -25.0, "crawl": -25.0,
	"jump": -27.0, "land": -33.0, "boost": -27.0, "bonk": -23.0,
	"alarm": -33.0, "hydrant": -32.0, "gameover": -21.0,
	"roll": -35.0, "heartbeat": -30.0, "ambience": -38.0, "menu_music": -24.0,
	"tick": -32.0, "choose": -26.0, "magic": -25.0,
}
const SCREAM_DB := [0.0, -10.0, -80.0]      # full, half (sounds half as loud), off

var levels := {}
var played := {}                             # how often each sound was asked for (for the tests)
var _cache := {}
var _players: Array[AudioStreamPlayer] = []
var _players3d: Array[AudioStreamPlayer3D] = []
var _loops := {}
var _last := {}
var _music: AudioStreamPlayer
var _screamer: AudioStreamPlayer
var _music_tw: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "Effects", "Scream"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, "Master")
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, lim)
	# many things breaking at once must not add up to a wall of noise
	var comp := AudioEffectCompressor.new()
	comp.threshold = -20.0
	comp.ratio = 5.0
	comp.attack_us = 800.0
	comp.release_ms = 180.0
	comp.gain = 5.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), comp)
	var f := FileAccess.open(DIR + "levels.json", FileAccess.READ)
	if f != null:
		levels = JSON.parse_string(f.get_as_text())
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		_players.append(p)
	for i in 26:
		var p3 := AudioStreamPlayer3D.new()
		p3.max_distance = 0.0
		p3.bus = "Effects"
		p3.max_db = 0.0
		p3.attenuation_filter_db = -14.0
		p3.panning_strength = 0.8
		add_child(p3)
		_players3d.append(p3)
	_screamer = AudioStreamPlayer.new()
	_screamer.bus = "Scream"
	add_child(_screamer)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)


func set_volumes() -> void:
	var v := {"Master": Options.master, "Music": Options.music, "Effects": Options.effects}
	for b in v:
		# 0.8 on the slider is the level everything was balanced at
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), linear_to_db(maxf(v[b] / 0.8, 0.0001)))
		AudioServer.set_bus_mute(AudioServer.get_bus_index(b), v[b] < 0.01)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Scream"), SCREAM_DB[Options.scream])
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Scream"), Options.scream == 2)


## The gain that brings a file to its place in the mix.
func gain(sound_name: String) -> float:
	return clampf(MIX.get(sound_name, -26.0) - float(levels.get(sound_name, -16.0)), -40.0, 14.0)


func _stream(sound_name: String) -> AudioStream:
	if not _cache.has(sound_name):
		var path := DIR + sound_name + (".ogg" if sound_name == "menu_music" else ".mp3")
		_cache[sound_name] = load(path) if ResourceLoader.exists(path) else null
	return _cache[sound_name]


## Plain (non 3D) sound, for menus.
func play(sound_name: String, volume_db := 0.0, pitch := 1.0) -> void:
	var s := _stream(sound_name)
	played[sound_name] = played.get(sound_name, 0) + 1
	if s == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = s
			p.volume_db = gain(sound_name) + volume_db
			p.pitch_scale = pitch
			p.play()
			return


## The opening scream: not 3D, so it is just as loud wherever the first baby stands.
func scream(_pos: Vector3) -> void:
	played["wail"] = played.get("wail", 0) + 1
	var s := _stream("wail")
	if s == null or Options.scream == 2:
		_screamer.stop()
		return
	_screamer.stream = s
	_screamer.volume_db = gain("wail")
	_screamer.play()                     # one player only, so two screams never pile up


## A sound that comes from a place in the world. unit_size = up to where it is at full volume.
func play_at(sound_name: String, pos: Vector3, volume_db := 0.0, pitch := 1.0, unit_size := 20.0) -> void:
	played[sound_name] = played.get(sound_name, 0) + 1
	var s := _stream(sound_name)
	if s == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(sound_name, -1000)) < 45:
		return                               # the same sound twice in one moment is only louder, not better
	_last[sound_name] = now
	for p in _players3d:
		if not p.playing:
			p.stream = s
			p.global_position = pos
			p.volume_db = gain(sound_name) + volume_db
			p.pitch_scale = pitch
			p.unit_size = unit_size
			p.play()
			return


## Starts a looping sound if it is not already running.
func loop(sound_name: String, volume_db := 0.0, pitch := 1.0) -> void:
	if _loops.has(sound_name):
		set_loop(sound_name, volume_db, pitch)
		return
	var s := _stream(sound_name)
	if s == null:
		return
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Effects"
	p.volume_db = gain(sound_name) + volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	_loops[sound_name] = p


func set_loop(sound_name: String, volume_db: float, pitch := 1.0) -> void:
	if not _loops.has(sound_name):
		return
	var p: AudioStreamPlayer = _loops[sound_name]
	p.volume_db = gain(sound_name) + volume_db
	p.pitch_scale = maxf(pitch, 0.05)


func stop_all_loops() -> void:
	for k in _loops.keys():
		(_loops[k] as Node).queue_free()
	_loops.clear()


func music(on: bool, seconds := 1.5) -> void:
	if _music_tw != null:
		_music_tw.kill()
	var full := gain("menu_music")
	if on:
		if not _music.playing:
			var s := _stream("menu_music")
			if s == null:
				return
			(s as AudioStreamOggVorbis).loop = true
			_music.stream = s
			_music.volume_db = full - 30.0
			_music.play()
		_music_tw = create_tween()
		_music_tw.tween_property(_music, "volume_db", full, seconds)
	elif _music.playing:
		_music_tw = create_tween()
		_music_tw.tween_property(_music, "volume_db", full - 45.0, seconds)
		_music_tw.tween_callback(_music.stop)
