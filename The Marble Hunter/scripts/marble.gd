class_name Marble
extends RigidBody3D
## A rolling glass marble. The player drives one; the others run away on their own.

const RADIUS := 0.55
const ACCEL := 46.0
const MAX_SPEED_PLAYER := 11.5
const MAX_SPEED_NPC := 8.4
const DASH_COOLDOWN := 2.6
const DASH_SPEED := 8.5

const SHADER_CODE := """
shader_type spatial;
uniform vec3 c1 : source_color = vec3(0.1, 0.6, 1.0);
uniform vec3 c2 : source_color = vec3(1.0, 1.0, 1.0);
uniform float glow = 0.6;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float s = sin(lp.x * 9.0 + sin(lp.y * 7.0 + lp.z * 5.0) * 2.2) * 0.5 + 0.5;
	float s2 = sin(lp.z * 11.0 + lp.y * 6.0) * 0.5 + 0.5;
	vec3 col = mix(c1, c2, smoothstep(0.45, 0.55, s) * 0.85);
	col = mix(col, c1 * 0.35, smoothstep(0.6, 0.72, s2) * 0.55);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col;
	ROUGHNESS = 0.08;
	METALLIC = 0.1;
	SPECULAR = 0.9;
	EMISSION = col * glow * 0.35 + c1 * fres * glow;
}
"""

static var _shader: Shader

var is_player := false
var autopilot := false           # used by tests: lets the player marble run away by itself
var alive := true
var tint := Color(0.2, 0.7, 1.0)
var monster: Node3D
var move_dir := Vector3.ZERO     # where it wants to go (ground direction, length 0 to 1)
var cam_yaw := 0.0               # set by the game so "forward" means "away from the camera"
var dash_cooldown := 0.0
var held_by: Node3D = null
var mesh_node: MeshInstance3D
var light: OmniLight3D

var _side := 1.0
var _side_timer := 0.0
var _wander_dir := Vector3.FORWARD
var _wander_timer := 0.0
var _stuck_timer := 0.0


func setup(color: Color, player: bool) -> void:
	is_player = player
	tint = color
	mass = 1.0
	continuous_cd = true
	can_sleep = false
	linear_damp = 0.25
	angular_damp = 0.3
	collision_layer = WorldBuilder.L_MARBLE
	collision_mask = WorldBuilder.L_WORLD | WorldBuilder.L_MARBLE | WorldBuilder.L_CHUNK
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.3
	physics_material_override = pm

	var cs := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = RADIUS
	cs.shape = ss
	add_child(cs)

	mesh_node = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = RADIUS
	sm.height = RADIUS * 2.0
	sm.radial_segments = 48
	sm.rings = 24
	mesh_node.mesh = sm
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("c1", color)
	mat.set_shader_parameter("c2", Color.WHITE.lerp(color, 0.15))
	mat.set_shader_parameter("glow", 1.1 if player else 0.7)
	mesh_node.material_override = mat
	add_child(mesh_node)

	light = OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.7 if player else 0.8
	light.omni_range = 7.0 if player else 4.5
	add_child(light)

	_side = 1.0 if randf() < 0.5 else -1.0
	_wander_timer = randf_range(0.5, 2.0)


## Called when the monster grabs this marble.
func seize(hand: Node3D) -> void:
	held_by = hand
	alive = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0
	if light:
		light.light_energy *= 1.6


func _physics_process(delta: float) -> void:
	if held_by != null:
		if is_instance_valid(held_by):
			global_position = held_by.global_position
		return
	if not alive:
		return
	dash_cooldown = maxf(dash_cooldown - delta, 0.0)
	if is_player and not autopilot:
		_read_player_input()
	else:
		_npc_think(delta)

	var hv := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var cap := MAX_SPEED_PLAYER if is_player else MAX_SPEED_NPC
	apply_central_force(move_dir * ACCEL * mass)
	apply_central_force(-hv * 2.0 * mass)
	if hv.length() > cap:
		apply_central_force(-hv.normalized() * (hv.length() - cap) * 6.0 * mass)


func _read_player_input() -> void:
	var ix := 0.0
	var iz := 0.0
	if Input.is_physical_key_pressed(KEY_W):
		iz -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		iz += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		ix -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		ix += 1.0
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.25:
		ix += stick.x
		iz += stick.y
	var local := Vector3(ix, 0.0, iz)
	if local.length() > 1.0:
		local = local.normalized()
	move_dir = Basis(Vector3.UP, cam_yaw) * local
	var dash_pressed := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	if dash_pressed and dash_cooldown <= 0.0:
		dash()


func dash() -> void:
	var dir := move_dir
	if dir.length() < 0.1:
		dir = Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	if dir.length() < 0.1:
		return
	apply_central_impulse(dir.normalized() * DASH_SPEED * mass)
	dash_cooldown = DASH_COOLDOWN
	Sound.play("swat", -14.0, 2.0)


func _ray_blocked(dir: Vector3, length: float) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0.0, 0.1, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * length, WorldBuilder.L_WORLD | WorldBuilder.L_CHUNK)
	q.exclude = [get_rid()]
	return not space.intersect_ray(q).is_empty()


## The runaway brain: flee from the monster, curve sideways, stay inside the arena,
## and steer around walls.
func _npc_think(delta: float) -> void:
	if monster == null:
		move_dir = Vector3.ZERO
		return
	_side_timer -= delta
	if _side_timer <= 0.0:
		if randf() < 0.45:
			_side = -_side
		_side_timer = randf_range(1.5, 3.5)
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(2.0, 5.0)
		_wander_dir = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)

	var p := global_position
	var away := Vector3(p.x - monster.global_position.x, 0.0, p.z - monster.global_position.z)
	var dist := away.length()
	if dist < 0.01:
		away = Vector3.FORWARD
	else:
		away = away / dist
	var dir := Vector3.ZERO
	var strength := 0.4
	if dist < 36.0:
		var tangent := Vector3(-away.z, 0.0, away.x) * _side
		dir = away + tangent * 0.55
		strength = 1.0
	else:
		dir = _wander_dir
		strength = 0.35
	var edge := maxf(absf(p.x), absf(p.z))
	if edge > 38.0:
		var inward := -Vector3(p.x, 0.0, p.z).normalized()
		dir += inward * ((edge - 38.0) / 6.0) * 2.5
	if dir.length() < 0.01:
		dir = away
	dir = dir.normalized()

	if _ray_blocked(dir, 3.2):
		var left := dir.rotated(Vector3.UP, 1.0)
		var right := dir.rotated(Vector3.UP, -1.0)
		if not _ray_blocked(left, 3.0):
			dir = left
		elif not _ray_blocked(right, 3.0):
			dir = right
		else:
			dir = -dir
	move_dir = dir * strength

	# Stuck against something? Shake loose.
	var hv := Vector3(linear_velocity.x, 0.0, linear_velocity.z).length()
	if strength > 0.8 and hv < 1.2:
		_stuck_timer += delta
		if _stuck_timer > 0.8:
			_stuck_timer = 0.0
			_side = -_side
			apply_central_impulse(Vector3(randf_range(-1.0, 1.0), 0.4, randf_range(-1.0, 1.0)) * 4.0 * mass)
	else:
		_stuck_timer = 0.0
