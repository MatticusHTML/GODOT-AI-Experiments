class_name BoostAudio
extends Node3D
## The sound of boosting. Every Car gets one of these.
##
##   YOUR boost:        centred (not positional), a little quieter than it used to be.
##   RIVALS' boosts:    3D sounds that come FROM the rival's car, so you can hear which way and how far.
##                      Quiet, with a limit on how many play at once and a cooldown per car so they can't pile up.
##   The FINAL BOSS:    his own roar, louder than the rivals', also coming from his car.
##   The stun sting:    stays centred (see boss_stun.gd).
## The camera is the "ears" (Godot uses the current 3D camera as the listener), so left/right and distance just work.
##
## >>> All the volume and distance numbers live in this block. <<<

## Decibels: 0 = the file's own loudness, -6 = half as loud, -12 = a quarter. (The old player boost was -4.)
## NOTE: the two boost sound FILES are mastered very loud (their peaks are above full scale), so even -8 is not quiet.
## A limiter on the master output (see settings.gd) makes sure several sounds at once can never clip.
const PLAYER_VOLUME_DB := -8.0     # your own boost, centred
const RIVAL_VOLUME_DB := -12.0     # a rival's boost, measured at RIVAL_UNIT_SIZE meters from their car
const BOSS_VOLUME_DB := -6.0       # the Final Boss's roar at BOSS_UNIT_SIZE meters: clearly louder and rarer
## Distance: a sound is at its set volume at "unit size" meters and fades with distance (inverse-distance, like real life:
## every doubling of distance is 6 dB quieter). Past "max distance" it is silent.
const RIVAL_UNIT_SIZE := 12.0
const RIVAL_MAX_DISTANCE := 110.0
const BOSS_UNIT_SIZE := 20.0
const BOSS_MAX_DISTANCE := 220.0
## Anti-spam.
const MAX_RIVAL_SOUNDS := 2        # at most this many rival boost sounds at once; a closer car takes the place of the farthest
const RIVAL_COOLDOWN := 2.5        # seconds before the same rival car may start another boost sound
const BOSS_COOLDOWN := 3.0
const PLAYER_COOLDOWN := 0.25      # your own boost can't re-trigger faster than this
const SOUND_PATH := "res://assets/audio/sfx/%s.ogg"

static var _playing: Array = []       # the rival BoostAudio nodes whose sound is playing right now
static var _last_player_time := -10.0

var car: Car
var is_boss := false
var voice: AudioStreamPlayer3D = null  # null for the player's own car (centred sound instead)
var was_boosting := false
var clock := 0.0
var last_start := -100.0


func setup(owner_car: Car) -> void:
	car = owner_car
	is_boss = bool(car.data.get("boss", false))
	if car.is_player:
		return
	voice = AudioStreamPlayer3D.new()
	voice.stream = load(SOUND_PATH % ("boss_boost" if is_boss else "boost"))
	voice.bus = "SFX"
	voice.volume_db = BOSS_VOLUME_DB if is_boss else RIVAL_VOLUME_DB
	voice.unit_size = BOSS_UNIT_SIZE if is_boss else RIVAL_UNIT_SIZE
	voice.max_distance = BOSS_MAX_DISTANCE if is_boss else RIVAL_MAX_DISTANCE
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	voice.max_db = 0.0  # never louder than the volume set above, however close
	position = Vector3(0, 0.8, -1.8)  # at the back of the car, where the flames are
	add_child(voice)


func _physics_process(delta: float) -> void:
	clock += delta
	var now := car.boosting
	if now and not was_boosting:
		request_sound()
	was_boosting = now


## A rival or the Boss has just started boosting: play their sound unless the rules say no.
## Returns true if a sound started (the tests use this).
func request_sound() -> bool:
	if voice == null:
		return false
	if clock - last_start < (BOSS_COOLDOWN if is_boss else RIVAL_COOLDOWN):
		return false  # this car boosted again too soon after its last sound
	if not is_boss:
		_playing = _playing.filter(func(a): return is_instance_valid(a) and a.voice.playing)
		if _playing.size() >= MAX_RIVAL_SOUNDS:
			# Full: only a car closer to the camera than the farthest sound that is playing may take its place.
			var farthest: BoostAudio = _playing[0]
			for other: BoostAudio in _playing:
				if other.distance_to_listener() > farthest.distance_to_listener():
					farthest = other
			if distance_to_listener() >= farthest.distance_to_listener():
				return false
			farthest.voice.stop()
			_playing.erase(farthest)
		_playing.append(self)
	last_start = clock
	voice.play()
	return true


## How far this car is from the camera, in meters (the camera is the listener).
func distance_to_listener() -> float:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	return global_position.distance_to(camera.global_position) if camera else 0.0


## YOUR boost sound: centred, quieter than before, and it can't re-trigger faster than PLAYER_COOLDOWN.
static func play_player() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_player_time < PLAYER_COOLDOWN:
		return
	_last_player_time = now
	Sfx.play("boost", PLAYER_VOLUME_DB)
