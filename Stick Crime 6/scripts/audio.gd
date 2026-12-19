extends Node
## Sound: small sound effects made from scratch at start-up (no files), voices, and the menu theme.

const RATE := 22050

var sfx := {}                                  # name -> AudioStreamWAV
var _pool2d: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _voice2d: AudioStreamPlayer
var _music: AudioStreamPlayer
var _music_tween: Tween = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus_name in ["Sfx", "Voice", "Music"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Sfx"), -6.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), -4.0)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_pool2d.append(p)
	for i in 20:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "Sfx"
		p3.unit_size = 12.0
		p3.max_distance = 140.0
		add_child(p3)
		_pool3d.append(p3)
	_voice2d = AudioStreamPlayer.new()
	_voice2d.bus = "Voice"
	add_child(_voice2d)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_build()
	apply_volume()
	Game.settings_changed.connect(apply_volume)


func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Game.master_volume, 0.001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Voice"), linear_to_db(maxf(Game.voice_volume, 0.001)) + 2.0)


# ---------------------------------------------------------------- playing

func play(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not sfx.has(sound):
		return
	for p in _pool2d:
		if not p.playing:
			p.stream = sfx[sound]
			p.volume_db = volume_db
			p.pitch_scale = pitch * _rng.randf_range(0.95, 1.05)
			p.play()
			return


func play_at(sound: String, pos: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	if not sfx.has(sound):
		return
	var best: AudioStreamPlayer3D = null
	for p in _pool3d:
		if not p.playing:
			best = p
			break
	if best == null:
		best = _pool3d[_rng.randi() % _pool3d.size()]
	best.global_position = pos
	best.stream = sfx[sound]
	best.volume_db = volume_db
	best.pitch_scale = pitch * _rng.randf_range(0.93, 1.07)
	best.play()


## A voice clip. With a node it comes from that spot in the world, without one it plays flat (you, your partner).
func voice(path: String, from: Node3D = null) -> float:
	if not ResourceLoader.exists(path):
		return 0.0
	var stream: AudioStream = load(path)
	if from == null:
		_voice2d.stream = stream
		_voice2d.play()
	else:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Voice"
		p.stream = stream
		p.unit_size = 9.0
		p.max_distance = 60.0
		from.add_child(p)
		p.position = Vector3(0, 1.6, 0)
		p.play()
		p.finished.connect(p.queue_free)
	return stream.get_length()


func stop_voice() -> void:
	_voice2d.stop()


func play_music(path: String) -> void:
	if _music.playing and _music.stream and _music.stream.resource_path == path and _music_tween == null:
		return
	if not ResourceLoader.exists(path):
		return
	if _music_tween:
		_music_tween.kill()      # a fade-out from leaving the menu must not stop the new song
		_music_tween = null
	var s: AudioStream = load(path)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	if _music.stream != s or not _music.playing:
		_music.stream = s
		_music.play()
	# gentle fade in
	_music.volume_db = -24.0
	var t := create_tween()
	t.tween_property(_music, "volume_db", 0.0, 1.5)


func stop_music() -> void:
	if _music.playing:
		if _music_tween:
			_music_tween.kill()
		_music_tween = create_tween()
		_music_tween.tween_property(_music, "volume_db", -40.0, 0.8)
		_music_tween.tween_callback(_music_stopped)


func _music_stopped() -> void:
	_music.stop()
	_music_tween = null


func loop_player(sound: String, parent: Node3D) -> AudioStreamPlayer3D:
	## A looping 3D sound (engine, siren) owned by a node.
	var p := AudioStreamPlayer3D.new()
	p.bus = "Sfx"
	p.stream = sfx[sound]
	p.unit_size = 10.0
	p.max_distance = 90.0
	parent.add_child(p)
	return p


# ---------------------------------------------------------------- making the sounds

func _wav(data: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = data.size()
	return w


func _noise_burst(length: float, decay: float, low: float, tone_hz := 0.0, tone_amt := 0.0, gain := 1.0) -> PackedFloat32Array:
	## Noise that dies away, smoothed by a one-pole low-pass (low = 0..1, higher = darker), with an optional tone.
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * decay)
		lp = lerpf(_rng.randf_range(-1.0, 1.0), lp, low)
		var s := lp * (1.0 + low * 2.0)
		if tone_hz > 0.0:
			s += sin(TAU * tone_hz * t * (1.0 - t * 0.8)) * tone_amt
		out[i] = s * env * gain
	return out


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, offset := 0) -> PackedFloat32Array:
	var out := a.duplicate()
	if out.size() < b.size() + offset:
		out.resize(b.size() + offset)
	for i in b.size():
		out[i + offset] += b[i]
	return out


func _tone(hz_from: float, hz_to: float, length: float, decay: float, shape := 0, gain := 0.6) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var hz := lerpf(hz_from, hz_to, t / length)
		ph += hz / RATE
		var s := sin(TAU * ph)
		if shape == 1:
			s = 1.0 if s > 0.0 else -1.0
		elif shape == 2:
			s = 2.0 * fposmod(ph, 1.0) - 1.0
		out[i] = s * exp(-t * decay) * gain * minf(1.0, t * 400.0)
	return out


func _build() -> void:
	_rng.seed = 4242
	sfx["pistol"] = _wav(_mix(_noise_burst(0.35, 16.0, 0.35, 0, 0, 0.9), _tone(140, 50, 0.2, 18.0, 0, 0.7)))
	sfx["smg"] = _wav(_mix(_noise_burst(0.16, 30.0, 0.25, 0, 0, 0.8), _tone(200, 90, 0.1, 30.0, 0, 0.4)))
	sfx["shotgun"] = _wav(_mix(_noise_burst(0.7, 7.0, 0.55, 0, 0, 1.0), _tone(90, 35, 0.4, 9.0, 0, 0.9)))
	sfx["punch"] = _wav(_mix(_tone(120, 60, 0.15, 25.0, 0, 0.9), _noise_burst(0.08, 50.0, 0.5, 0, 0, 0.6)))
	sfx["hit"] = _wav(_mix(_noise_burst(0.22, 18.0, 0.75, 0, 0, 0.9), _tone(90, 50, 0.15, 20.0, 0, 0.6)))
	sfx["wood"] = _wav(_mix(_tone(520, 380, 0.18, 26.0, 0, 0.8), _noise_burst(0.05, 60.0, 0.2, 0, 0, 0.5)))
	sfx["clang"] = _wav(_mix(_mix(_tone(1250, 1180, 0.6, 7.0, 0, 0.35), _tone(1870, 1800, 0.5, 9.0, 0, 0.25)), _noise_burst(0.04, 80.0, 0.1, 0, 0, 0.6)))
	var whoosh := PackedFloat32Array()
	whoosh.resize(int(0.28 * RATE))
	var lp := 0.0
	for i in whoosh.size():
		var t := float(i) / whoosh.size()
		lp = lerpf(_rng.randf_range(-1.0, 1.0), lp, 0.85 - t * 0.4)
		whoosh[i] = lp * sin(PI * t) * 2.2
	sfx["swing"] = _wav(whoosh)
	sfx["crash"] = _wav(_mix(_mix(_noise_burst(0.9, 5.0, 0.6, 0, 0, 1.0), _tone(70, 40, 0.5, 8.0, 0, 0.8)),
		_mix(_tone(900, 850, 0.4, 10.0, 0, 0.2), _tone(1400, 1300, 0.3, 12.0, 0, 0.15)), 900))
	sfx["bump"] = _wav(_mix(_noise_burst(0.3, 14.0, 0.7, 0, 0, 0.7), _tone(80, 50, 0.2, 15.0, 0, 0.6)))
	sfx["explosion"] = _wav(_mix(_noise_burst(1.8, 2.4, 0.82, 0, 0, 1.6), _tone(55, 25, 1.2, 3.0, 0, 0.9)))
	var crunch := PackedFloat32Array()
	for k in 3:
		crunch = _mix(crunch, _noise_burst(0.09, 35.0, 0.15, 0, 0, 0.7), int(k * 0.16 * RATE))
	sfx["eat"] = _wav(crunch)
	var gulp := PackedFloat32Array()
	for k in 3:
		gulp = _mix(gulp, _tone(180, 420, 0.12, 14.0, 0, 0.6), int(k * 0.22 * RATE))
	sfx["drink"] = _wav(gulp)
	sfx["cash"] = _wav(_mix(_tone(1760, 1760, 0.5, 6.0, 0, 0.35), _tone(2637, 2637, 0.6, 5.0, 0, 0.3), int(0.08 * RATE)))
	sfx["pickup"] = _wav(_mix(_tone(988, 988, 0.1, 10.0, 1, 0.18), _tone(1319, 1319, 0.25, 9.0, 1, 0.18), int(0.07 * RATE)))
	sfx["ui"] = _wav(_tone(660, 880, 0.06, 30.0, 1, 0.15))
	sfx["ui_back"] = _wav(_tone(520, 330, 0.08, 25.0, 1, 0.15))
	sfx["empty"] = _wav(_noise_burst(0.03, 120.0, 0.0, 2000, 0.3, 0.5))
	sfx["reload"] = _wav(_mix(_noise_burst(0.05, 90.0, 0.1, 0, 0, 0.6), _noise_burst(0.06, 70.0, 0.1, 0, 0, 0.7), int(0.25 * RATE)))
	sfx["splash"] = _wav(_noise_burst(0.5, 7.0, 0.5, 0, 0, 0.8))
	sfx["gym"] = _wav(_mix(_tone(620, 600, 0.5, 9.0, 0, 0.4), _tone(930, 910, 0.4, 11.0, 0, 0.25)))
	sfx["hiss"] = _wav(_noise_burst(0.8, 3.5, 0.0, 0, 0, 0.35))
	sfx["squawk"] = _wav(_mix(_tone(900, 700, 0.18, 8.0, 2, 0.3), _tone(950, 650, 0.2, 8.0, 2, 0.3), int(0.2 * RATE)))
	sfx["horn"] = _wav(_mix(_tone(392, 392, 0.45, 1.5, 1, 0.22), _tone(494, 494, 0.45, 1.5, 1, 0.18)))
	sfx["door"] = _wav(_mix(_tone(200, 140, 0.12, 20.0, 0, 0.6), _noise_burst(0.1, 40.0, 0.4, 0, 0, 0.5)))
	# engine: one second of a rough two-cylinder chug, whole cycles only so the loop has no click
	var eng := PackedFloat32Array()
	eng.resize(RATE)
	for i in RATE:
		var t := float(i) / RATE
		var s := 0.0
		s += (2.0 * fposmod(t * 45.0, 1.0) - 1.0) * 0.35
		s += sin(TAU * 90.0 * t) * 0.25 + sin(TAU * 135.0 * t) * 0.12
		s *= 0.75 + 0.25 * sin(TAU * 15.0 * t)
		eng[i] = s * 0.5
	sfx["engine"] = _wav(eng, true)
	var siren := PackedFloat32Array()
	siren.resize(RATE * 2)
	var sph := 0.0
	for i in siren.size():
		var t := float(i) / RATE
		var hz := 750.0 + 350.0 * sin(TAU * 0.5 * t - PI / 2)
		sph += hz / RATE
		siren[i] = (1.0 if sin(TAU * sph) > 0.0 else -1.0) * 0.12
	sfx["siren"] = _wav(siren, true)
