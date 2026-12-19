class_name ShakeCamera3D
extends Camera3D
## A Camera3D with trauma-based shake and an FOV kick. Put it under whatever rig moves it.
##
## REUSE: copy this file.   cam.add_trauma(0.5)   cam.fov_kick(8.0)   (degrees, springs back)

@export var max_angle := 0.05
@export var max_shift := 0.25
@export var decay := 1.5
var base_fov := 70.0
var trauma := 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0
var _fov_extra := 0.0
var _fov_v := 0.0
var _base_pos := Vector3.ZERO

func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 1.5
	base_fov = fov
	_base_pos = position

func add_trauma(a: float) -> void:
	trauma = minf(1.0, trauma + a)

func fov_kick(deg: float) -> void:
	_fov_v += deg * 22.0

func _process(delta: float) -> void:
	_t += delta
	trauma = maxf(0.0, trauma - decay * delta)
	var s := trauma * trauma
	h_offset = _noise.get_noise_2d(_t * 60.0, 1.0) * max_shift * s
	v_offset = _noise.get_noise_2d(_t * 60.0, 50.0) * max_shift * s
	rotation.z = _noise.get_noise_2d(_t * 50.0, 200.0) * max_angle * s
	_fov_v += (-160.0 * _fov_extra - 12.0 * _fov_v) * delta
	_fov_extra += _fov_v * delta
	fov = base_fov + _fov_extra
