class_name CameraRig
extends Node3D
## Third person camera that orbits what it follows, stays out of walls and hills, and shakes on impacts.

var game: Game
var target: Node3D
var yaw := 0.0
var pitch := 0.42                        # how high the camera sits (radians above the target)
var distance := 10.5
var look_height := 1.4
var shake := 0.0
var cam: Camera3D

var _focus := Vector3.ZERO
var _limit := 1.0
var _lift := 0.0                         # looks more from above while something low (a car) hides the marble
var _want_distance := 10.5
var _sens := 0.0035
var _shot: Baby                          # the opening shot: looks at this baby from low behind the player's marble
var _shot_t := 0.0
var _lamp: OmniLight3D
var _end: Baby
var _cine := false


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.12
	cam.far = 420.0
	add_child(cam)
	cam.current = true
	_want_distance = distance
	_sens = 0.0035 * Options.mouse


func look(relative: Vector2) -> void:
	yaw -= relative.x * _sens
	tilt(relative.y * _sens)


func tilt(v: float) -> void:
	pitch = clampf(pitch + v, -0.12, 1.25)


func add_shake(amount: float) -> void:
	shake = minf(shake + amount, 1.0)


func opening(b: Baby) -> void:
	_shot = b
	_shot_t = 0.0
	_lamp = OmniLight3D.new()            # a little light on the face
	_lamp.light_color = Color(0.72, 0.80, 1.0)
	_lamp.light_energy = 5.0
	_lamp.omni_range = 26.0
	_lamp.position = Vector3(3.5, 2.5, 1.0)
	cam.add_child(_lamp)


func follow(node: Node3D) -> void:
	target = node
	_shot = null
	if _lamp != null:
		_lamp.queue_free()
		_lamp = null
	_focus = node.global_position + Vector3(0, look_height, 0)


## Follow something else (used for the dramatic ending shot). With a baby, the camera moves round to its face.
func cinematic(node: Node3D, dist: float, new_pitch: float, height: float, face: Baby = null) -> void:
	target = node
	distance = dist
	pitch = new_pitch
	look_height = height
	_end = face
	_cine = true


func _exit_tree() -> void:
	_see(0.0)


## Trees between the camera and the marble turn see-through.
func _see(far: float) -> void:
	for n in ["leaves", "bark"]:
		(Mats.of(n) as ShaderMaterial).set_shader_parameter("see", far)


func _process(delta: float) -> void:
	_see(cam.global_position.distance_to(_focus) if _shot == null and target != null and cam.current else 0.0)
	shake = maxf(shake - delta * 1.3, 0.0)
	var s := shake * shake
	cam.h_offset = randf_range(-1.0, 1.0) * s * 0.6
	cam.v_offset = randf_range(-1.0, 1.0) * s * 0.6
	if _shot != null and is_instance_valid(_shot):
		_shot_t += delta
		# starts close to the face, pulls back over the houses
		var k := smoothstep(0.0, 1.0, _shot_t / 3.0)
		var f := _shot.forward()
		var side := f.cross(Vector3.UP)
		var head := _shot.rig.head_pos()
		var p := head + f * lerpf(9.0, 17.0, k) + side * lerpf(3.5, -2.0, k) + Vector3(0, lerpf(-5.5, -4.5, k), 0)
		if game != null:
			p.y = maxf(p.y, game.ground_at(p.x, p.z) + 1.0)
		cam.global_position = p
		cam.look_at(head + Vector3(0, -0.6 - k * 0.8, 0), Vector3.UP)
		cam.fov = 58.0
		return
	if target == null or not is_instance_valid(target):
		return
	var goal := target.global_position + Vector3(0.0, look_height, 0.0)
	if _focus == Vector3.ZERO:
		_focus = goal
	_focus = _focus.lerp(goal, 1.0 - exp(-(14.0 if not _cine else 6.0) * delta))
	_want_distance = lerpf(_want_distance, distance, 1.0 - exp(-3.0 * delta))
	if _end != null and is_instance_valid(_end):
		_focus = _focus.lerp(_end.rig.head_pos() + Vector3(0, -1.5, 0), 1.0 - exp(-8.0 * delta))
		yaw = lerp_angle(yaw, _end.heading + PI + 0.35, 1.0 - exp(-2.5 * delta))
	var fast := 0.0
	if target is Marble and (target as Marble).boost_t > 0.0:
		fast = 1.0
	cam.fov = lerpf(cam.fov, 68.0 + fast * 9.0, 1.0 - exp(-7.0 * delta))
	cam.global_position = _focus + _offset() * _limit
	if game != null:
		var gy := game.ground_at(cam.global_position.x, cam.global_position.z) + 0.5
		cam.global_position.y = maxf(cam.global_position.y, gy)
	if cam.global_position.distance_to(_focus) > 0.05:
		cam.look_at(_focus, Vector3.UP)


func _offset() -> Vector3:
	return _at_pitch(minf(pitch + _lift, 1.3))


func _at_pitch(p: float) -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3(0.0, sin(p), cos(p)) * _want_distance


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or _shot != null:
		return
	var full := _offset()
	var q := PhysicsRayQueryParameters3D.create(_focus, _focus + full + full.normalized() * 0.4, WorldBuilder.L_WORLD | WorldBuilder.L_CHUNK)
	var hit := get_world_3d().direct_space_state.intersect_ray(q) if not _cine else {}
	var want := 1.0
	if not hit.is_empty():
		want = clampf(((hit["position"] as Vector3) - _focus).length() / maxf(full.length(), 0.01) - 0.05, 0.2, 1.0)
	_limit = lerpf(_limit, want, 0.35 if want < _limit else 0.08)
	var hidden := false
	if not _cine:
		var eye := _focus + _at_pitch(pitch)
		var q2 := PhysicsRayQueryParameters3D.create(target.global_position + Vector3(0, 0.3, 0), eye, WorldBuilder.L_CHUNK)
		hidden = want > 0.9 and not get_world_3d().direct_space_state.intersect_ray(q2).is_empty()
	_lift = lerpf(_lift, 0.55 if hidden else 0.0, 1.0 - exp(-(5.0 if hidden else 2.0) * delta))
