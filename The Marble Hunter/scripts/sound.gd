extends Node
## Autoload "Sound". Plays one-shot sounds, 3D sounds and loops.
## A missing sound file is skipped quietly, so the game always runs.

const DIR := "res://assets/audio/"

var _cache := {}
var _players: Array[AudioStreamPlayer] = []
var _players3d: Array[AudioStreamPlayer3D] = []
var _loops := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for i in 16:
		var p3 := AudioStreamPlayer3D.new()
		p3.max_distance = 0.0
		add_child(p3)
		_players3d.append(p3)


func _stream(sound_name: String) -> AudioStream:
	if _cache.has(sound_name):
		return _cache[sound_name]
	var path := DIR + sound_name + ".mp3"
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
	_cache[sound_name] = s
	return s


## Plain (non 3D) sound, for menus and UI.
func play(sound_name: String, volume_db := 0.0, pitch := 1.0) -> void:
	var s := _stream(sound_name)
	if s == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = s
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.play()
			return


## A sound that comes from a place in the world. unit_size = how far it carries.
func play_at(sound_name: String, pos: Vector3, volume_db := 0.0, pitch := 1.0, unit_size := 20.0) -> void:
	var s := _stream(sound_name)
	if s == null:
		return
	for p in _players3d:
		if not p.playing:
			p.stream = s
			p.global_position = pos
			p.volume_db = volume_db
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
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	_loops[sound_name] = p


func set_loop(sound_name: String, volume_db: float, pitch := 1.0) -> void:
	if not _loops.has(sound_name):
		return
	var p: AudioStreamPlayer = _loops[sound_name]
	p.volume_db = volume_db
	p.pitch_scale = pitch


func stop_loop(sound_name: String) -> void:
	if not _loops.has(sound_name):
		return
	var p: AudioStreamPlayer = _loops[sound_name]
	p.queue_free()
	_loops.erase(sound_name)


func stop_all_loops() -> void:
	for k in _loops.keys():
		stop_loop(k)
