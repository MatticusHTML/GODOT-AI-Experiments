class_name CameraRig
extends Node3D
## Third person camera that orbits what it follows, avoids walls and shakes on impacts.

var target: Node3D
var yaw := 0.0
var pitch := 0.55            # how high the camera sits (radians above the target)
var distance := 10.0
var look_height := 1.2
var shake := 0.0
var cam: Camera3D

var _focus := Vector3.ZERO
var _limit := 1.0
var _want_distance := 10.0
var _want_pitch := 0.55
var _sens := 0.0035


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.15
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	_want_distance = distance
	_want_pitch = pitch


func look(relative: Vector2) -> void:
	yaw -= relative.x * _sens
	pitch = clampf(pitch + relative.y * _sens, 0.1, 1.25)
	_want_pitch = pitch


func add_shake(amount: float) -> void:
	shake = minf(shake + amount, 1.0)


## Follow something else (used for the dramatic ending shot).
func cinematic(node: Node3D, dist: float, new_pitch: float, height: float) -> void:
	target = node
	distance = dist
	_want_pitch = new_pitch
	look_height = height


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var goal := target.global_position + Vector3(0.0, look_height, 0.0)
	if _focus == Vector3.ZERO:
		_focus = goal
	_focus = _focus.lerp(goal, 1.0 - exp(-14.0 * delta))
	pitch = lerpf(pitch, _want_pitch, 1.0 - exp(-2.0 * delta))
	_want_distance = lerpf(_want_distance, distance, 1.0 - exp(-2.0 * delta))
	var offset := Basis(Vector3.UP, yaw) * Vector3(0.0, sin(pitch), cos(pitch)) * _want_distance * _limit
	cam.global_position = _focus + offset
	cam.look_at(_focus, Vector3.UP)
	shake = maxf(shake - delta * 1.3, 0.0)
	var s := shake * shake
	cam.h_offset = randf_range(-1.0, 1.0) * s * 0.7
	cam.v_offset = randf_range(-1.0, 1.0) * s * 0.7


func _physics_process(_delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var start := _focus
	var dir := (cam.global_position - _focus)
	if dir.length() < 0.1:
		return
	var full := Basis(Vector3.UP, yaw) * Vector3(0.0, sin(pitch), cos(pitch)) * _want_distance
	var q := PhysicsRayQueryParameters3D.create(start, start + full + full.normalized() * 0.4, WorldBuilder.L_WORLD | WorldBuilder.L_CHUNK)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var want := 1.0
	if not hit.is_empty():
		var hp: Vector3 = hit["position"]
		want = clampf((hp - start).length() / maxf(full.length(), 0.01) - 0.05, 0.25, 1.0)
	_limit = lerpf(_limit, want, 0.25)
