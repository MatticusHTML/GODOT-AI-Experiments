extends Node
## Music, comm voices (on a "Radio" bus that sounds like a cockpit radio) and small synthesized sound effects.

var music: AudioStreamPlayer
var voice: AudioStreamPlayer
var hiss: AudioStreamPlayer          # very quiet radio static under a comm line
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx: Dictionary = {}
var _current_music := ""

const RATE := 22050


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	music = AudioStreamPlayer.new()
	music.bus = "Music"
	add_child(music)
	voice = AudioStreamPlayer.new()
	voice.bus = "Radio"
	add_child(voice)
	hiss = AudioStreamPlayer.new()
	hiss.bus = "Radio"
	hiss.volume_db = -80.0
	add_child(hiss)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_sfx_pool.append(p)
	_build_sfx()
	set_volume(Game.master_volume)


func _make_buses() -> void:
	for bus_name in ["Music", "Sfx", "Radio"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), -6.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Sfx"), -8.0)
	var radio := AudioServer.get_bus_index("Radio")
	AudioServer.set_bus_volume_db(radio, 1.0)
	if AudioServer.get_bus_effect_count(radio) == 0:
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 280.0
		AudioServer.add_bus_effect(radio, hp)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 5200.0
		AudioServer.add_bus_effect(radio, lp)
		var dist := AudioEffectDistortion.new()
		dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
		dist.drive = 0.12
		dist.post_gain = -2.0
		AudioServer.add_bus_effect(radio, dist)


func set_volume(v: float) -> void:
	Game.master_volume = clampf(v, 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Game.master_volume, 0.001)))


func play_music(path: String, volume_db := 0.0) -> void:
	if _current_music == path and music.playing:
		return
	_current_music = path
	var stream = load(path)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	music.stream = stream
	music.volume_db = volume_db
	music.play()


func stop_music() -> void:
	_current_music = ""
	music.stop()


## Plays a comm voice clip. Returns its length in seconds (0 when there is no clip).
func play_voice(path: String) -> float:
	if not ResourceLoader.exists(path):
		play("chirp")
		return 0.0
	var stream: AudioStream = load(path)
	voice.stream = stream
	voice.play()
	return stream.get_length()


func stop_voice() -> void:
	voice.stop()


## Fades the faint radio hiss in while someone is on the radio, and out after.
func radio_hiss(on: bool) -> void:
	if hiss.stream == null:
		return
	if on and not hiss.playing:
		hiss.play()
	var tw := create_tween()
	tw.tween_property(hiss, "volume_db", -31.0 if on else -80.0, 0.12 if on else 0.35)
	if not on:
		tw.tween_callback(hiss.stop)


func play(sfx_name: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not _sfx.has(sfx_name):
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = _sfx[sfx_name]
			p.volume_db = volume_db
			p.pitch_scale = pitch * randf_range(0.96, 1.04)
			p.play()
			return


# ---------------------------------------------------------------- tiny synth for the placeholder effects

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w


func _sweep(len_s: float, f0: float, f1: float, square := 0.0, noise := 0.0, decay := 6.0) -> PackedFloat32Array:
	var n := int(len_s * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, t)
		phase += TAU * f / RATE
		var s := sin(phase)
		if square > 0.0:
			s = lerpf(s, signf(s), square)
		if noise > 0.0:
			s = lerpf(s, randf_range(-1.0, 1.0), noise)
		var env := exp(-decay * t) * minf(1.0, t * 80.0)
		out[i] = s * env * 0.6
	return out


func _build_sfx() -> void:
	_sfx["laser"] = _wav(_sweep(0.16, 1500.0, 380.0, 0.5, 0.0, 7.0))
	_sfx["enemy_shot"] = _wav(_sweep(0.22, 600.0, 220.0, 0.7, 0.05, 5.0))
	_sfx["hit"] = _wav(_sweep(0.12, 300.0, 120.0, 0.3, 0.5, 9.0))
	_sfx["boom"] = _wav(_sweep(0.7, 140.0, 40.0, 0.2, 0.85, 4.5))
	_sfx["big_boom"] = _wav(_sweep(1.6, 90.0, 25.0, 0.2, 0.9, 3.0))
	_sfx["hurt"] = _wav(_sweep(0.3, 220.0, 90.0, 0.8, 0.35, 5.0))
	_sfx["roll"] = _wav(_sweep(0.45, 200.0, 900.0, 0.0, 0.6, 2.5))
	_sfx["chirp"] = _wav(_sweep(0.09, 1800.0, 2400.0, 0.9, 0.0, 3.0))
	_sfx["ring"] = _wav(_sweep(0.35, 880.0, 1760.0, 0.0, 0.0, 4.0))
	_sfx["ui_move"] = _wav(_sweep(0.05, 900.0, 1100.0, 0.6, 0.0, 4.0))
	_sfx["ui_ok"] = _wav(_sweep(0.18, 700.0, 1400.0, 0.4, 0.0, 4.0))
	_sfx["boost"] = _wav(_sweep(0.6, 120.0, 260.0, 0.1, 0.7, 2.0))
	_build_weapon_sfx()
	# the radio keying on (a crackle and a click up) and off (a short squelch)
	var on := _sweep(0.16, 1400.0, 2600.0, 0.6, 0.85, 5.0)
	var off := _sweep(0.11, 1900.0, 900.0, 0.8, 0.7, 6.0)
	_sfx["radio_on"] = _wav(on)
	_sfx["radio_off"] = _wav(off)
	# one second of soft static that loops
	var n := RATE
	var noise := PackedFloat32Array()
	noise.resize(n)
	var prev := 0.0
	for i in n:
		prev = lerpf(prev, randf_range(-1.0, 1.0), 0.55)
		noise[i] = prev * 0.5
	var h := _wav(noise)
	h.loop_mode = AudioStreamWAV.LOOP_FORWARD
	h.loop_begin = 0
	h.loop_end = n
	hiss.stream = h


# ---------------------------------------------------------------- weapon sounds (one per pilot, see weapons.gd)

## One synth voice. shape: 0 sine, 1 square, 2 saw, 3 triangle. The pitch slides from f0 to f1 (evenly by ear).
## vib_hz and vib wobble the pitch, attack is how fast it starts (bigger = snappier).
func _tone(len_s: float, f0: float, f1: float, shape := 0, noise := 0.0, decay := 6.0, vib_hz := 0.0, vib := 0.0, attack := 80.0) -> PackedFloat32Array:
	var n := int(len_s * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		var f := f0 * pow(f1 / f0, t)
		if vib > 0.0:
			f *= 1.0 + vib * sin(TAU * vib_hz * i / RATE)
		phase += f / RATE
		var x := fmod(phase, 1.0)
		var s := sin(TAU * x)
		match shape:
			1:
				s = 1.0 if x < 0.5 else -1.0
			2:
				s = 2.0 * x - 1.0
			3:
				s = 4.0 * absf(x - 0.5) - 1.0
		if noise > 0.0:
			s = lerpf(s, randf_range(-1.0, 1.0), noise)
		out[i] = s * exp(-decay * t) * minf(1.0, t * attack) * 0.6
	return out


## Lays sound b over sound a, starting delay_s seconds in.
func _layer(a: PackedFloat32Array, b: PackedFloat32Array, gain := 1.0, delay_s := 0.0) -> PackedFloat32Array:
	var start := int(delay_s * RATE)
	var out := a.duplicate()
	if out.size() < start + b.size():
		out.resize(start + b.size())
	for i in b.size():
		out[start + i] += b[i] * gain
	return out


func _build_weapon_sfx() -> void:
	# Anchor: a heavy cannon thump with a crack on top
	_sfx["w_ines"] = _wav(_layer(_tone(0.26, 230.0, 55.0, 1, 0.3, 6.0), _tone(0.05, 1500.0, 300.0, 0, 0.7, 9.0), 0.6))
	# Riptide: a watery "pew" that wobbles
	_sfx["w_juno"] = _wav(_tone(0.2, 1100.0, 320.0, 0, 0.0, 5.0, 38.0, 0.12))
	# Boulder: a deep slow whoomp
	_sfx["w_ozzo"] = _wav(_layer(_tone(0.38, 150.0, 42.0, 0, 0.2, 4.5), _tone(0.1, 420.0, 90.0, 3, 0.5, 8.0), 0.5))
	# Byte: a two-note 8-bit blip
	_sfx["w_pixel"] = _wav(_layer(_tone(0.035, 1320.0, 1320.0, 1, 0.0, 1.5, 0.0, 0.0, 400.0), _tone(0.045, 1760.0, 1760.0, 1, 0.0, 3.0, 0.0, 0.0, 400.0), 1.0, 0.035))
	# Stitches: a tiny sharp "tsip"
	_sfx["w_sefa"] = _wav(_tone(0.07, 3200.0, 1700.0, 0, 0.12, 6.0, 0.0, 0.0, 300.0))
	# Afterglow: a rising shimmer with an octave on top
	_sfx["w_vexra"] = _wav(_layer(_tone(0.22, 620.0, 1250.0, 3, 0.0, 5.0, 24.0, 0.05), _tone(0.22, 1240.0, 2500.0, 0, 0.0, 6.0), 0.4))
	# Granny G: an old machine gun "dak"
	_sfx["w_hattie"] = _wav(_layer(_tone(0.1, 210.0, 110.0, 1, 0.55, 8.0, 0.0, 0.0, 300.0), _tone(0.03, 2400.0, 900.0, 0, 0.8, 6.0, 0.0, 0.0, 400.0), 0.5))
	# Static: an electric zap that buzzes
	_sfx["w_tomas"] = _wav(_tone(0.15, 2600.0, 280.0, 2, 0.35, 6.0, 95.0, 0.25))
	# Thunderhorn: a rocket whoosh with a low kick
	_sfx["w_ylva"] = _wav(_layer(_tone(0.45, 160.0, 620.0, 2, 0.85, 3.2, 0.0, 0.0, 25.0), _tone(0.14, 190.0, 60.0, 0, 0.2, 7.0), 0.8))
	# Nine: a soft rising hum
	_sfx["w_nine"] = _wav(_layer(_tone(0.3, 300.0, 640.0, 0, 0.0, 3.5, 0.0, 0.0, 30.0), _tone(0.3, 600.0, 1280.0, 0, 0.0, 5.0, 0.0, 0.0, 30.0), 0.35))
	# Wobble: a little "bloop"
	_sfx["w_zuzu"] = _wav(_tone(0.1, 330.0, 980.0, 0, 0.0, 3.5, 0.0, 0.0, 200.0))
	# Typo: a soft blip played backward, "bwip"
	var undo := _layer(_tone(0.12, 520.0, 1180.0, 0, 0.0, 3.0, 0.0, 0.0, 200.0), _tone(0.12, 1040.0, 2360.0, 0, 0.0, 4.0, 0.0, 0.0, 200.0), 0.35)
	undo.reverse()
	_sfx["w_typo"] = _wav(undo)
	# Redline: a crisp, fast "pyew"
	_sfx["w_rhys"] = _wav(_layer(_tone(0.13, 3400.0, 480.0, 2, 0.0, 7.0, 0.0, 0.0, 400.0), _tone(0.13, 1700.0, 240.0, 1, 0.0, 8.0), 0.3))
	# Prism: three quick notes going up
	var arp := _tone(0.05, 880.0, 880.0, 3, 0.0, 3.0, 0.0, 0.0, 300.0)
	arp = _layer(arp, _tone(0.05, 1108.0, 1108.0, 3, 0.0, 3.0, 0.0, 0.0, 300.0), 1.0, 0.04)
	arp = _layer(arp, _tone(0.09, 1318.0, 1318.0, 3, 0.0, 4.0, 0.0, 0.0, 300.0), 1.0, 0.08)
	_sfx["w_priya"] = _wav(arp)
	# Wrench: a clanky "ka-chunk" with a metal ring
	var clank := _layer(_tone(0.16, 330.0, 100.0, 1, 0.6, 7.0, 0.0, 0.0, 300.0), _tone(0.2, 1930.0, 1900.0, 0, 0.0, 9.0), 0.35)
	_sfx["w_grek"] = _wav(_layer(clank, _tone(0.2, 2870.0, 2840.0, 0, 0.0, 11.0), 0.25))
	# Dust Devil: a gritty buzz
	_sfx["w_mars"] = _wav(_tone(0.09, 540.0, 250.0, 2, 0.45, 5.0, 60.0, 0.1, 300.0))
	# Chime: a small bell (the three shards of a burst play three notes of a chord)
	var bell := _layer(_tone(0.4, 1047.0, 1047.0, 0, 0.0, 5.0, 0.0, 0.0, 400.0), _tone(0.4, 2890.0, 2890.0, 0, 0.0, 8.0, 0.0, 0.0, 400.0), 0.4)
	_sfx["w_selk"] = _wav(_layer(bell, _tone(0.25, 5650.0, 5650.0, 0, 0.0, 12.0, 0.0, 0.0, 400.0), 0.2))
