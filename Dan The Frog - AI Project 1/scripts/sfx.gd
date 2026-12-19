extends Node
## Autoload "Sfx". Call Sfx.play("click") from anywhere to play a sound effect.

var players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# A few players so sounds can overlap (a crash during a boost, for example).
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)


func play(sound: String, volume_db := 0.0) -> void:
	var path := _path(sound)
	if path == "":
		return
	for p in players:
		if not p.playing:
			p.stream = load(path)
			p.volume_db = volume_db
			p.play()
			return


func stop(sound: String) -> void:
	var path := _path(sound)
	for p in players:
		if p.playing and p.stream and p.stream.resource_path == path:
			p.stop()


func _path(sound: String) -> String:
	for ending in ["ogg", "mp3", "wav"]:
		var path := "res://assets/audio/sfx/%s.%s" % [sound, ending]
		if ResourceLoader.exists(path):
			return path
	return ""
