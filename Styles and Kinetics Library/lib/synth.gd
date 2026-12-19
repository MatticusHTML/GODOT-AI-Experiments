class_name Synth
extends RefCounted
## Tiny sound-effect synthesizer. Makes short retro blips, thuds and booms from math, so the demos
## have sound without any audio files.
##
## REUSE: copy this file. Then   Synth.play(self, "jump")   from any node.
## Names: jump land hit thud boom shoot laser pickup dash whoosh boing tick ok back zap
## Or build your own:  Synth.make(freq, seconds, "square", volume, slide, decay)

const RATE := 22050
static var _cache := {}
static var enabled := true
static var master_db := -6.0

static func play(from: Node, name: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not enabled or from == null or not from.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.stream = get_sfx(name)
	p.volume_db = volume_db + master_db
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.finished.connect(p.queue_free)
	p.autoplay = true
	from.get_tree().root.add_child.call_deferred(p)

static func get_sfx(name: String) -> AudioStreamWAV:
	if _cache.has(name):
		return _cache[name]
	var s: AudioStreamWAV
	match name:
		"jump": s = make(300.0, 0.18, "square", 0.35, 700.0, 7.0)
		"land": s = make(120.0, 0.10, "noise", 0.40, -60.0, 14.0)
		"hit": s = make(220.0, 0.14, "noise", 0.55, -150.0, 11.0)
		"thud": s = make(90.0, 0.16, "sine", 0.7, -50.0, 9.0)
		"boom": s = make(70.0, 0.55, "noise", 0.8, -60.0, 4.5)
		"shoot": s = make(900.0, 0.10, "square", 0.3, -700.0, 12.0)
		"laser": s = make(1400.0, 0.18, "saw", 0.28, -1100.0, 8.0)
		"pickup": s = make(660.0, 0.16, "square", 0.3, 800.0, 8.0)
		"dash": s = make(500.0, 0.16, "noise", 0.35, -300.0, 9.0)
		"whoosh": s = make(300.0, 0.30, "noise", 0.3, -200.0, 5.0)
		"boing": s = make(180.0, 0.30, "sine", 0.55, 260.0, 5.0)
		"tick": s = make(1000.0, 0.04, "square", 0.2, 0.0, 30.0)
		"ok": s = make(520.0, 0.14, "square", 0.25, 520.0, 9.0)
		"back": s = make(500.0, 0.14, "square", 0.25, -300.0, 9.0)
		"zap": s = make(200.0, 0.22, "saw", 0.3, 900.0, 8.0)
		_: s = make(440.0, 0.1, "sine", 0.3, 0.0, 10.0)
	_cache[name] = s
	return s

## freq in Hz, dur in seconds, kind: sine square saw tri noise, slide = Hz change per second, decay = how fast it fades.
static func make(freq: float, dur: float, kind := "square", vol := 0.5, slide := 0.0, decay := 8.0) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var f := freq
	var rng := RandomNumberGenerator.new()
	rng.seed = int(freq * 31.0 + dur * 977.0)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		f = maxf(20.0, freq + slide * t)
		phase += f / RATE
		var ph := fmod(phase, 1.0)
		var v := 0.0
		match kind:
			"sine": v = sin(ph * TAU)
			"square": v = 1.0 if ph < 0.5 else -1.0
			"saw": v = ph * 2.0 - 1.0
			"tri": v = absf(ph * 4.0 - 2.0) - 1.0
			"noise":
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), clampf(f / 4000.0, 0.05, 1.0))
				v = lp * 1.8
		var env := exp(-decay * t / maxf(dur, 0.01) * 1.0)
		if i < 40:
			env *= float(i) / 40.0
		var sample := clampi(int(v * env * vol * 32000.0), -32767, 32767)
		data.encode_s16(i * 2, sample)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
