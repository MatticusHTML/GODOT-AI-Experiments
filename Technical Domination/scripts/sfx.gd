class_name Sfx
extends Node
## Plays short sounds. A name can have several recordings (step_1, step_2 ...): one is picked at random.

const VOICES := 20

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _sounds := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# many guns at once get very loud: this keeps the total under control
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.5
		AudioServer.add_bus_effect(0, limiter)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for f in ResourceLoader.list_directory("res://assets/sounds"):
		if f.get_extension() in ["ogg", "wav"]:
			var key := f.get_basename()
			if key.right(1).is_valid_int():
				key = key.left(key.rfind("_"))
			if not _sounds.has(key):
				_sounds[key] = []
			_sounds[key].append(load("res://assets/sounds/" + f))


## at = where it happens. For now it only decides nothing: from this high up, everything is "here".
func at(sound: String, _where := Vector3.ZERO, volume := 0.0) -> void:
	play(sound, volume)


func play(sound: String, volume := 0.0) -> void:
	if not _sounds.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = (_sounds[sound] as Array).pick_random()
	p.volume_db = volume - 6.0
	# slow motion sounds deeper
	p.pitch_scale = randf_range(0.94, 1.06) * lerpf(0.45, 1.0, clampf(Engine.time_scale, 0.0, 1.0))
	p.play()
