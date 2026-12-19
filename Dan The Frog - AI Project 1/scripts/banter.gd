extends Node
## Autoload "Banter". The voices of the drivers (and the Final Boss) during races.
##
## Other scripts only ever ask: "something happened, here are the lines that would fit" (see request()).
## This script decides whether it is a good moment: one line at a time, spaced out, never the same line twice,
## limited per driver and per race, and the Boss always allowed through. It shows the speaker's picture in the
## corner box (CommBox), plays the voice on a "radio" audio bus, and dips the music a touch while someone talks.
## banter_watcher.gd is the part that WATCHES the race and sends the requests.
##
## Every number you might want to tune is in the block of constants just below.

# =====================================================================================================
# LOUDNESS (the clips are all about -19.4 LUFS; the race music is about -12 and the engine about -10)
# =====================================================================================================
const BUS_GAIN_DB := 5.0            # the voices are lifted this much (before a limiter catches the loudest peaks), so they sit with the music and engines
const LIMITER_CEILING_DB := -2.0    # no voice peak goes above this, so a lifted voice can never clip or squash the music
const MUSIC_DUCK_DB := -3.0         # the music dips this much (and no more) while a driver talks
const DUCK_ATTACK := 0.25           # seconds to dip
const DUCK_RELEASE := 1.6           # seconds to come back (slow, so it never "pumps")
const RADIO_HIGHPASS_HZ := 300.0    # the "radio" sound: thin out the bass...
const RADIO_LOWPASS_HZ := 5800.0    # ...and the very top. Light on purpose. (The Boss skips this: his voice is already 8-bit.)
const CRACKLE_DB := -22.0           # the little click when a radio opens and closes

# =====================================================================================================
# ANTI-SPAM (all in seconds unless it says otherwise)
# =====================================================================================================
const GLOBAL_GAP := 8.0             # quiet time after any driver line, before the next driver line
const BOSS_GAP := 6.0               # the Boss may speak again this soon after his own last line
const SPEAKER_GAP := 25.0           # the same driver can't speak again for this long
const PAIR_GAP := 45.0              # the same driver talking to the same target
const MAX_LINES := 12               # most driver lines in one race (the Boss's lines don't count)
const STALE_AFTER := 2.0            # an event that has waited this long for its turn is forgotten
# "Try Banter.bat" shortens the spacing so you can hear a lot quickly. It is never used in the normal game.
const DEBUG_GLOBAL_GAP := 2.0
const DEBUG_BOSS_GAP := 2.0
const DEBUG_SPEAKER_GAP := 2.0
const DEBUG_PAIR_GAP := 4.0
const DEBUG_MAX_LINES := 99
const DEBUG_CHANCE_SCALE := 4.0     # makes the "sometimes" events (boosts, AI passes ...) happen more often

# What matters most when two events want the same moment: boss events, then lead changes, passes, and last the chatter.
enum Priority { AMBIENT = 1, PASS = 2, LEAD = 3, BOSS = 4 }

const PLAYER_FRAME := Color("00e5ff")   # your own driver's picture gets a bright cyan frame
const BOSS_FRAME := Color("ff1f3d")

signal line_started(info: Dictionary)   # speaker, trigger, id: used by the tests

var data := BanterData.new()
var comm := CommBox.new()
var clock := 0.0                 # race time, advanced by the race (so pausing pauses everything)
var in_race := false
var boss_race := false
var player_car_id := ""
var player_frame := PLAYER_FRAME    # your driver's frame: cyan, or your underglow colour if you picked one in the Garage
var debug := false

var pending: Dictionary = {}     # the one event waiting for its turn
var current: Dictionary = {}     # the line being spoken right now ({} when quiet)
var last_end := -1000.0          # when the last driver line ended
var last_boss_end := -1000.0     # when the last Boss line ended
var blocked_until := 0.0         # the Boss's stun taunt holds everything else back
var speaker_last: Dictionary = {}   # speaker -> when their last line started
var pair_last: Dictionary = {}      # "speaker>target" -> when
var lines_this_race := 0
var log: Array = []              # what happened, for the tests and the race log: {t, trigger, speaker, target, id, result}

var _duck: AudioEffectAmplify
var _duck_tween: Tween
var _open_click := AudioStreamPlayer.new()
var _close_click := AudioStreamPlayer.new()
var _cars: Dictionary = {}       # car id -> car dictionary, for pictures and frame colours


func _ready() -> void:
	data.load_table()
	_make_buses()
	_open_click.stream = _make_click(0.045, 0.55)
	_close_click.stream = _make_click(0.03, 0.35)
	for p: AudioStreamPlayer in [_open_click, _close_click]:
		p.bus = "Banter"
		p.volume_db = CRACKLE_DB
		add_child(p)
	add_child(comm)
	apply_volume()


# ---------------------------------------------------------------------------------------------------
# Audio setup
# ---------------------------------------------------------------------------------------------------

## Two buses: "Banter" (drivers, with the radio filter) and "BanterBoss" (the Boss, left clean).
## Both go to the master output, so the BANTER volume slider is their only volume control.
func _make_buses() -> void:
	for bus_name: String in ["Banter", "BanterBoss"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
		AudioServer.set_bus_send(AudioServer.get_bus_index(bus_name), "Master")
	var radio := AudioServer.get_bus_index("Banter")
	if AudioServer.get_bus_effect_count(radio) == 0:
		var high := AudioEffectHighPassFilter.new()
		high.cutoff_hz = RADIO_HIGHPASS_HZ
		AudioServer.add_bus_effect(radio, high)
		var low := AudioEffectLowPassFilter.new()
		low.cutoff_hz = RADIO_LOWPASS_HZ
		AudioServer.add_bus_effect(radio, low)
	# Last stage on both voice buses: the lift (pre-gain) and a limiter that stops the loudest peaks.
	for bus_name: String in ["Banter", "BanterBoss"]:
		var bus := AudioServer.get_bus_index(bus_name)
		if ClassDB.class_exists("AudioEffectHardLimiter") and not _has_limiter(bus):
			var limiter := AudioEffectHardLimiter.new()
			limiter.pre_gain_db = BUS_GAIN_DB
			limiter.ceiling_db = LIMITER_CEILING_DB
			limiter.release = 0.1
			AudioServer.add_bus_effect(bus, limiter)
	# The music dip is an Amplify effect on the Music bus: it never touches the player's own music volume.
	var music := AudioServer.get_bus_index("Music")
	if music != -1:
		for i in AudioServer.get_bus_effect_count(music):
			if AudioServer.get_bus_effect(music, i) is AudioEffectAmplify:
				_duck = AudioServer.get_bus_effect(music, i)
		if _duck == null:
			_duck = AudioEffectAmplify.new()
			AudioServer.add_bus_effect(music, _duck)


func _has_limiter(bus: int) -> bool:
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectHardLimiter:
			return true
	return false


## Sets the voice volume from the Settings slider (called whenever settings change).
func apply_volume() -> void:
	var db := linear_to_db(maxf(Settings.banter_volume, 0.0001))
	for bus_name: String in ["Banter", "BanterBoss"]:
		var i := AudioServer.get_bus_index(bus_name)
		if i != -1:
			AudioServer.set_bus_volume_db(i, db)


## A few milliseconds of fading noise: the click of a radio switching on or off.
func _make_click(seconds: float, level: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * seconds)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 3
	for i in n:
		var fade := pow(1.0 - float(i) / float(n), 3.0)
		bytes.encode_s16(i * 2, int(noise.randf_range(-1.0, 1.0) * fade * level * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream


func _dip_music(on: bool) -> void:
	if _duck == null:
		return
	if _duck_tween:
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_property(_duck, "volume_db", MUSIC_DUCK_DB if on else 0.0, DUCK_ATTACK if on else DUCK_RELEASE)


# ---------------------------------------------------------------------------------------------------
# A race starts and ends
# ---------------------------------------------------------------------------------------------------

func begin_race(is_boss_race: bool, car_id: String) -> void:
	data.load_table()
	data.begin_race()
	in_race = true
	boss_race = is_boss_race
	player_car_id = car_id
	var look: Dictionary = Garage.styled(Game.player_car)
	player_frame = Color(String(look.neon)) if look.custom_glow else PLAYER_FRAME
	clock = 0.0
	pending = {}
	current = {}
	last_end = -1000.0
	last_boss_end = -1000.0
	blocked_until = 0.0
	speaker_last = {}
	pair_last = {}
	lines_this_race = 0
	log = []
	if _cars.is_empty():
		for c: Dictionary in Game.cars:
			_cars[c.id] = c
		_cars["final_boss"] = Game.boss().car


## Leaving the race (restart, quit to menu): stop talking, remember which lines were used.
func end_race() -> void:
	in_race = false
	pending = {}
	if not current.is_empty():
		current = {}
		comm.hide_now()
		_dip_music(false)
	data.end_race()


## The Boss's stun taunt takes over the corner box: anything playing stops, and nothing starts for a few seconds.
func interrupt_for_stun(hold_seconds := 4.0) -> void:
	pending = {}
	if not current.is_empty():
		current = {}
		comm.hide_now()
		_dip_music(false)
	blocked_until = clock + hold_seconds


func _spacing(normal: float, debug_value: float) -> float:
	return debug_value if debug else normal


func chance_scale() -> float:
	return DEBUG_CHANCE_SCALE if debug else 1.0


# ---------------------------------------------------------------------------------------------------
# Asking for a line
# ---------------------------------------------------------------------------------------------------

## `ev` describes something that just happened:
##   options  - Array of ways to say it, best first. Each is {car: id of the speaker, trigger: "...", target: car id or ""}.
##              The first one that is allowed right now is used (so a driver on cooldown lets the next option speak).
##   priority - a Priority value
##   stale    - seconds the event may wait for its turn (default STALE_AFTER)
##   delay    - seconds before it may start
##   ignore_gap - true for scripted moments (the grid, the finish) that should not be held back by the 8 s quiet time
func request(ev: Dictionary) -> void:
	if not in_race or not data.loaded:
		return
	var verdict := _resolve(ev, false)
	if verdict.result != "ok" and verdict.result != "wait":
		_note(ev, verdict, "dropped: " + verdict.result)
		return
	var event := ev.duplicate()
	event["created"] = clock
	event["ready_at"] = clock + float(ev.get("delay", 0.0))
	event["priority"] = int(ev.get("priority", Priority.AMBIENT))
	if not pending.is_empty() and int(pending.priority) >= event.priority:
		_note(event, verdict, "dropped: busy")   # something at least as important is already waiting
		return
	pending = event


func _note(ev: Dictionary, verdict: Dictionary, result: String) -> void:
	var opt: Dictionary = verdict.get("option", ev.options[0] if ev.has("options") and not ev.options.is_empty() else {})
	log.append({"t": snappedf(clock, 0.1), "trigger": opt.get("trigger", ""), "speaker": data.speaker_of(opt.get("car", "")),
			"target": opt.get("target", ""), "id": verdict.get("line", {}).get("id", ""), "result": result})


## Goes through the options and returns {result, option, line}.
## result: "ok" (can speak now), "wait" (only the quiet-time rules hold it back), or the reason it can't ever speak.
func _resolve(ev: Dictionary, timing: bool) -> Dictionary:
	var best := {"result": "nothing to say"}
	for opt: Dictionary in ev.get("options", []):
		var speaker := data.speaker_of(opt.car)
		if speaker == "":
			continue
		var boss := data.is_boss(speaker)
		if not boss and not Settings.banter_on:
			best = {"result": "banter off", "option": opt}
			continue
		if not data.has_fresh(opt.trigger, speaker, opt.get("target", "")):
			continue
		if not boss and lines_this_race >= _spacing(MAX_LINES, DEBUG_MAX_LINES):
			best = {"result": "race limit", "option": opt}
			continue
		# Scripted moments (the grid, the finish) are not held back by the per-driver and per-pair spacing: they only happen once.
		var scripted: bool = ev.get("ignore_gap", false)
		if not scripted and clock - speaker_last.get(speaker, -1000.0) < _spacing(SPEAKER_GAP if not boss else BOSS_GAP, DEBUG_SPEAKER_GAP if not boss else DEBUG_BOSS_GAP):
			best = {"result": "same speaker too soon", "option": opt}
			continue
		var pair_key := "%s>%s" % [speaker, opt.get("target", "")]
		if not scripted and opt.get("target", "") != "" and clock - pair_last.get(pair_key, -1000.0) < _spacing(PAIR_GAP, DEBUG_PAIR_GAP):
			best = {"result": "same pair too soon", "option": opt}
			continue
		# The quiet-time rules decide WHEN, not whether.
		var quiet_ok := true
		if not ev.get("ignore_gap", false):
			var last := last_boss_end if boss else last_end
			var gap := _spacing(BOSS_GAP if boss else GLOBAL_GAP, DEBUG_BOSS_GAP if boss else DEBUG_GLOBAL_GAP)
			quiet_ok = clock - last >= gap
		if not quiet_ok and not timing:
			# Fine to queue only if the wait is short enough to be worth it.
			var remaining := (last_boss_end if boss else last_end) + _spacing(BOSS_GAP if boss else GLOBAL_GAP, DEBUG_BOSS_GAP if boss else DEBUG_GLOBAL_GAP) - clock
			if remaining > float(ev.get("stale", STALE_AFTER)):
				best = {"result": "too soon after the last line", "option": opt}
				continue
		if not quiet_ok:
			return {"result": "wait", "option": opt}
		return {"result": "ok", "option": opt, "line": data.pick(opt.trigger, speaker, opt.get("target", ""))}
	return best


# ---------------------------------------------------------------------------------------------------
# Time passes (called by the race every physics frame)
# ---------------------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	if not in_race:
		return
	clock += delta
	# The current line ends on the race clock (the same moment the audio ends, but it also works in fast simulated races).
	if not current.is_empty() and clock >= current.ends_at:
		_finish_line()
	if pending.is_empty() or not current.is_empty() or clock < blocked_until:
		return
	if clock < pending.ready_at:
		return
	if clock - pending.created > float(pending.get("stale", STALE_AFTER)) + float(pending.get("delay", 0.0)):
		_note(pending, {}, "dropped: stale")
		pending = {}
		return
	var verdict := _resolve(pending, true)
	if verdict.result == "wait":
		return
	var ev := pending
	pending = {}
	if verdict.result != "ok" or verdict.line.is_empty():
		_note(ev, verdict, "dropped: " + verdict.result)
		return
	_start(ev, verdict.option, verdict.line)


func _start(ev: Dictionary, opt: Dictionary, line: Dictionary) -> void:
	var speaker: String = line.speaker
	var boss := data.is_boss(speaker)
	var stream := load(data.path_of(line)) as AudioStream
	if stream == null:
		_note(ev, {"option": opt, "line": line}, "dropped: missing audio")
		return
	data.mark_played(line)
	speaker_last[speaker] = clock
	if opt.get("target", "") != "":
		pair_last["%s>%s" % [speaker, opt.target]] = clock
	if not boss:
		lines_this_race += 1
	current = {"line": line, "boss": boss, "ends_at": clock + float(line.seconds) + 0.15}
	var car_id: String = opt.car
	var car: Dictionary = _cars.get(car_id, {})
	var frame := BOSS_FRAME
	if not boss:
		frame = player_frame if car_id == player_car_id else Color(car.get("neon", "#ffffff"))
	if not boss:
		_open_click.play()
	comm.show_line(Game.portrait(car), frame, boss, stream, 0.0, 2.0, "BanterBoss" if boss else "Banter")
	_dip_music(true)
	log.append({"t": snappedf(clock, 0.1), "trigger": line.trigger, "speaker": speaker, "target": line.target, "id": line.id, "result": "played"})
	line_started.emit({"speaker": speaker, "trigger": line.trigger, "target": line.target, "id": line.id, "car": car_id,
			"frame": frame, "boss": boss})


func _finish_line() -> void:
	var boss: bool = current.boss
	current = {}
	comm.close()
	_dip_music(false)
	if boss:
		last_boss_end = clock
	else:
		last_end = clock
		_close_click.play()
