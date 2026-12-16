## Plays all music, ambience and sound effects. Other scripts just call play("name").
class_name GameAudio
extends Node

const SFX := ["ui_hover", "ui_click", "select", "illegal", "move", "gallop", "strike",
	"shatter", "check", "checkmate", "draw", "promote", "game_start"]

var music_volume := 0.6
var sfx_volume := 0.8

var _music := AudioStreamPlayer.new()
var _ambience := AudioStreamPlayer.new()
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _fade: Tween


func _ready() -> void:
	add_child(_music)
	add_child(_ambience)
	_music.stream = _load_loop("menu_music")
	_ambience.stream = _load_loop("ambience")
	for n: String in SFX:
		var path := "res://assets/audio/%s.mp3" % n
		if ResourceLoader.exists(path):
			_streams[n] = load(path)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func _load_loop(n: String) -> AudioStream:
	var path := "res://assets/audio/%s.mp3" % n
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStreamMP3 = load(path)
	s.loop = true
	return s


func play(n: String) -> void:
	if not _streams.has(n) or sfx_volume <= 0.001:
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[n]
			p.volume_db = linear_to_db(sfx_volume * (0.35 if n == "ui_hover" else 1.0))
			p.play()
			return


func menu_mode() -> void:
	_crossfade(1.0, 0.35)


func game_mode() -> void:
	_crossfade(0.0, 1.0)


var _music_mix := 0.0
var _ambience_mix := 0.0


func _crossfade(music: float, ambience: float) -> void:
	if _music.stream and music > 0.0 and not _music.playing:
		_music.play()
	if _ambience.stream and not _ambience.playing:
		_ambience.play()
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()
	_fade.tween_property(self, "_music_mix", music, 1.6)
	_fade.tween_property(self, "_ambience_mix", ambience, 1.6)


func _process(_delta: float) -> void:
	_music.volume_db = linear_to_db(maxf(0.0001, _music_mix * music_volume))
	_ambience.volume_db = linear_to_db(maxf(0.0001, _ambience_mix * sfx_volume))
	if _music.playing and _music_mix <= 0.001:
		_music.stop()
