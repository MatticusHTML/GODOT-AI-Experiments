class_name ChaseCamera
extends Camera3D
## Follows a car from behind, lagging a little and widening the view at speed.

var car: Car
var smooth_yaw := 0.0
var shake := 0.0  # meters of random wobble, used when the Final Boss boosts near you


func snap_to(target: Car) -> void:
	car = target
	smooth_yaw = car.yaw
	far = 2500.0
	_move(1.0)


func _physics_process(delta: float) -> void:
	if car:
		_move(delta)


func _move(delta: float) -> void:
	smooth_yaw = lerp_angle(smooth_yaw, car.yaw, 1.0 - exp(-5.5 * delta))
	var back := -Vector3(sin(smooth_yaw), 0, cos(smooth_yaw))
	position = car.position + back * 6.6 + Vector3.UP * 2.5
	look_at(car.position - back * 4.0 + Vector3.UP * 0.9)
	if shake > 0.001:
		position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake
	var target_fov := 68.0 + absf(car.speed) * 0.16 + (8.0 if car.boosting else 0.0) + car.fov_kick
	fov = lerpf(fov, target_fov, 1.0 - exp(-4.0 * delta))
