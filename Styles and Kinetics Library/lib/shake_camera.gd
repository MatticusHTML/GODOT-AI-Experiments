class_name ShakeCamera2D
extends Camera2D
## A Camera2D with the three things every game wants: trauma-based screen shake, zoom punch, and a smooth
## follow with look-ahead.
##
## REUSE: copy this file. Make it your Camera2D (or add one as a child), set `target`, then:
##   cam.add_trauma(0.5)     # 0..1, shake grows with trauma squared and fades by itself
##   cam.punch(0.06)         # quick zoom-in kick that springs back
##   cam.kick(Vector2(8, 0)) # shove the camera in a direction (recoil) that eases back

@export var target: Node2D
@export var follow_speed := 6.0
@export var look_ahead := 0.0            # pixels of lead in the direction the target moves
@export var max_offset := Vector2(26, 18)
@export var max_roll := 0.04
@export var base_zoom := 1.0
@export var shake_decay := 1.6
var trauma := 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0
var _zoom_punch := 0.0
var _zoom_v := 0.0
var _kick := Vector2.ZERO
var _lead := Vector2.ZERO
var _last_target_pos := Vector2.ZERO
var follow_offset := Vector2.ZERO

func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 1.4
	if target:
		global_position = target.global_position
		_last_target_pos = target.global_position
	make_current()

func add_trauma(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)

func punch(amount: float) -> void:
	_zoom_v += amount * 30.0

func kick(v: Vector2) -> void:
	_kick += v

func _process(delta: float) -> void:
	_t += delta
	if target and is_instance_valid(target):
		var tp := target.global_position
		var vel := (tp - _last_target_pos) / maxf(delta, 0.0001)
		_last_target_pos = tp
		_lead = _lead.lerp(vel.limit_length(500.0) / 500.0 * look_ahead, Kit.smooth(3.0, delta))
		var want := tp + _lead + follow_offset
		global_position = global_position.lerp(want, Kit.smooth(follow_speed, delta))
	# shake
	trauma = maxf(0.0, trauma - shake_decay * delta)
	var s := trauma * trauma
	var shake_off := Vector2(_noise.get_noise_2d(_t * 60.0, 0.0), _noise.get_noise_2d(0.0, _t * 60.0 + 100.0)) * max_offset * s
	var roll := _noise.get_noise_2d(_t * 50.0, 300.0) * max_roll * s
	_kick = _kick.lerp(Vector2.ZERO, Kit.smooth(9.0, delta))
	offset = shake_off + _kick
	rotation = roll
	# zoom punch spring
	_zoom_v += (-220.0 * _zoom_punch - 14.0 * _zoom_v) * delta
	_zoom_punch += _zoom_v * delta
	var z := base_zoom * (1.0 + _zoom_punch)
	zoom = Vector2(z, z)
