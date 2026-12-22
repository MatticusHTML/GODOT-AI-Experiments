class_name Marble
extends RigidBody3D
## A rolling glass marble. The player drives one, the other three run away on their own.
## Shift = a short sprint, Space = jump.

const RADIUS := 0.55
const ACCEL := 46.0
const MAX_SPEED_PLAYER := 11.5
const MAX_SPEED_NPC := 10.2
const BOOST_TIME := 0.75
const BOOST_COOLDOWN := 2.4
const BOOST_SPEED := 18.5
const JUMP_SPEED := 9.6
const DAZE_TIME := 1.15

var game: Game
var kind := 0
var is_player := false
var autopilot := false                   # used by tests: lets the player marble run away by itself
var alive := true
var tint := Color(0.2, 0.7, 1.0)
var move_dir := Vector3.ZERO             # where it wants to go (ground direction, length 0 to 1)
var cam_yaw := 0.0                       # set by the game so "forward" means "away from the camera"
var controls := true
var steer := Vector3.ZERO                # used by the films: where to roll while the controls are off
var boost_t := 0.0
var boost_cooldown := 0.0
var dazed := 0.0
var safe := 0.0                          # a short pause before it can be dazed again
var on_ground := true
var held_by: Node3D = null
var mesh_node: MeshInstance3D
var light: OmniLight3D
var trail: Trail
var stars: CPUParticles3D

var _jump_want := 0.0
var _coyote := 0.0
var _air := 0.0
var _jump_lock := 0.0
var _boost_dir := Vector3.FORWARD
var _side := 1.0
var _side_timer := 0.0
var _wander := Vector3.FORWARD
var _wander_timer := 0.0
var _stuck := 0.0
var _nerve := 0.5                        # how quickly a computer marble reacts
var _seen := {}
var _bonk := 0.0
var _last_v := Vector3.ZERO


func setup(g: Game, which: int, player: bool) -> void:
	game = g
	kind = which
	is_player = player
	tint = MarbleKinds.LIST[which]["color"]
	mass = 1.0
	gravity_scale = 2.0
	continuous_cd = true
	can_sleep = false
	linear_damp = 0.25
	angular_damp = 0.3
	collision_layer = WorldBuilder.L_MARBLE
	collision_mask = WorldBuilder.L_WORLD | WorldBuilder.L_MARBLE | WorldBuilder.L_CHUNK | Breakable.L_SMALL
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.22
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
	mesh_node.material_override = MarbleKinds.material(which, 0.6 if player else 0.5)
	add_child(mesh_node)
	light = OmniLight3D.new()
	light.light_color = tint
	light.light_energy = 1.5 if player else 0.9
	light.omni_range = 7.0 if player else 5.0
	add_child(light)
	trail = Trail.new()
	add_child(trail)
	trail.setup(which, self)
	stars = CPUParticles3D.new()
	Trail.bits(stars, 8, Color(1.0, 0.8, 0.2), Color(1.0, 0.95, 0.6))
	stars.amount = 8
	stars.gravity = Vector3.ZERO
	stars.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	stars.emission_ring_axis = Vector3.UP
	stars.emission_ring_radius = 0.7
	stars.emission_ring_inner_radius = 0.6
	stars.emission_ring_height = 0.1
	stars.top_level = true
	add_child(stars)
	_side = 1.0 if randf() < 0.5 else -1.0
	_wander_timer = randf_range(0.5, 2.0)
	_nerve = randf_range(0.35, 0.9)


## Called when a baby grabs this marble.
func seize(hand: Node3D) -> void:
	held_by = hand
	alive = false
	boost_t = 0.0
	dazed = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0
	light.light_energy *= 1.6


## Hit by something that does not kill: thrown around, and no steering for a moment.
func daze(push: Vector3) -> bool:
	if not alive or safe > 0.0:
		return false
	linear_velocity = push
	dazed = DAZE_TIME
	safe = DAZE_TIME + 1.4
	boost_t = 0.0
	Sound.play_at("bonk", global_position, 0.0, randf_range(0.95, 1.1), 26.0)
	return true


func _physics_process(delta: float) -> void:
	stars.global_position = global_position + Vector3(0, 0.75, 0)
	stars.emitting = dazed > 0.0 and alive
	trail.strength = move_toward(trail.strength, 1.0 if boost_t > 0.0 else 0.0, delta * (9.0 if boost_t > 0.0 else 2.6))
	if held_by != null:
		if is_instance_valid(held_by):
			global_position = held_by.global_position
		return
	if not alive:
		return
	boost_cooldown = maxf(boost_cooldown - delta, 0.0)
	dazed = maxf(dazed - delta, 0.0)
	safe = maxf(safe - delta, 0.0)
	_bonk = maxf(_bonk - delta, 0.0)
	_jump_want = maxf(_jump_want - delta, 0.0)
	_jump_lock = maxf(_jump_lock - delta, 0.0)
	_feel_ground(delta)
	if is_player and not autopilot:
		_read_player_input()
	else:
		_npc_think(delta)
	var drive := 1.0 if dazed <= 0.0 else 0.12
	if not on_ground:
		drive *= 0.55
	var hv := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	if boost_t > 0.0:
		boost_t -= delta
		var want := (move_dir.normalized() if move_dir.length() > 0.2 else _boost_dir) * BOOST_SPEED
		apply_central_force((want - hv) * 9.0 * mass)
		if hv.length() > 13.0:
			game.bump(self)
	else:
		var cap := MAX_SPEED_PLAYER if is_player else MAX_SPEED_NPC
		apply_central_force(move_dir * ACCEL * drive * mass)
		apply_central_force(-hv * (2.0 if on_ground and dazed <= 0.0 else 0.7) * mass)
		if hv.length() > cap:
			apply_central_force(-hv.normalized() * (hv.length() - cap) * 6.0 * mass)
	if _jump_want > 0.0 and _coyote > 0.0 and dazed <= 0.0:
		_jump()
	# a hard knock against a wall
	var dv := (linear_velocity - _last_v).length()
	if dv > 7.0 and _bonk <= 0.0 and _jump_lock <= 0.0 and safe <= 0.0:
		_bonk = 0.4
		Sound.play_at("block", global_position, -7.0, randf_range(1.2, 1.5), 14.0)
	_last_v = linear_velocity


func _feel_ground(delta: float) -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3(0, -RADIUS - 0.28, 0), WorldBuilder.L_WORLD | WorldBuilder.L_CHUNK | Breakable.L_SMALL)
	var was := on_ground
	on_ground = not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if on_ground:
		_coyote = 0.12
		if not was and _air > 0.35:
			Sound.play_at("land", global_position, 0.0 if is_player else -6.0, randf_range(0.95, 1.1), 14.0)
		_air = 0.0
	else:
		_coyote = maxf(_coyote - delta, 0.0)
		_air += delta


func jump() -> void:
	_jump_want = 0.13


func _jump() -> void:
	if _jump_lock > 0.0:
		return
	_jump_want = 0.0
	_coyote = 0.0
	_jump_lock = 0.25
	linear_velocity.y = maxf(linear_velocity.y, 0.0) * 0.3 + JUMP_SPEED
	Sound.play_at("jump", global_position, 0.0 if is_player else -7.0, randf_range(0.96, 1.06), 14.0)


func boost() -> void:
	if boost_cooldown > 0.0 or dazed > 0.0 or not alive:
		return
	var dir := move_dir
	if dir.length() < 0.1:
		dir = Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	if dir.length() < 0.1:
		return
	_boost_dir = dir.normalized()
	boost_t = BOOST_TIME
	boost_cooldown = BOOST_COOLDOWN + BOOST_TIME
	apply_central_impulse(_boost_dir * 5.0 * mass)
	trail.clear()
	Sound.play_at("boost", global_position, 0.0 if is_player else -7.0, randf_range(0.96, 1.05), 14.0)


func boost_ready() -> float:
	if boost_t > 0.0:
		return boost_t / BOOST_TIME
	return 1.0 - boost_cooldown / BOOST_COOLDOWN


func _read_player_input() -> void:
	if not controls:
		move_dir = steer
		return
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
	if Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_X) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.5:
		boost()


func _unhandled_input(event: InputEvent) -> void:
	if not is_player or autopilot or not controls or not alive:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		jump()
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		jump()


func _blocked(dir: Vector3, length: float) -> bool:
	var from := global_position + Vector3(0.0, 0.15, 0.0)
	var up := game.ground_at(from.x + dir.x * length, from.z + dir.z * length) - game.ground_at(from.x, from.z)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * length + Vector3(0, maxf(up, 0.0) + 0.1, 0), WorldBuilder.L_WORLD | WorldBuilder.L_CHUNK | Breakable.L_SMALL)
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## The runaway brain: flee from every baby, curve sideways, jump over shockwaves and sweeping arms, get out of the red marks
## on the ground, stay inside the town and steer around walls.
func _npc_think(delta: float) -> void:
	_side_timer -= delta
	if _side_timer <= 0.0:
		if randf() < 0.45:
			_side = -_side
		_side_timer = randf_range(1.5, 3.5)
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(2.0, 5.0)
		_wander = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var p := global_position
	var dir := Vector3.ZERO
	var near := 1e9
	for b in game.babies:
		var away := Vector3(p.x - b.global_position.x, 0.0, p.z - b.global_position.z)
		var d := maxf(away.length(), 0.1)
		near = minf(near, d)
		if d < 40.0:
			away /= d
			dir += (away + Vector3(-away.z, 0.0, away.x) * _side * 0.55) * pow(1.0 - d / 42.0, 1.5) * (1.6 if b.target == self else 1.0)
	var strength := 1.0 if near < 36.0 else 0.4
	if near >= 40.0:
		dir = _wander
	# marks on the ground: get out of there
	for t in game.threats:
		if not _seen.has(t["id"]):
			_seen[t["id"]] = t["at"] + randf_range(0.10, 0.42) + (0.35 if randf() > _nerve else 0.0)
		if game.elapsed < _seen[t["id"]]:
			continue
		var o := Vector3(p.x - t["pos"].x, 0, p.z - t["pos"].z)
		match t["type"]:
			"spot":
				if o.length() < t["r"] + 1.5:
					dir = (o.normalized() if o.length() > 0.2 else Vector3(_side, 0, 0.3)) * 2.0
					strength = 1.0
					boost()
			"lane":
				var f: Vector3 = t["dir"]
				var along := o.dot(f)
				if along > -3.0 and along < t["len"] and (o - f * along).length() < 4.0:
					var out := o - f * along
					dir = (out.normalized() if out.length() > 0.2 else f.cross(Vector3.UP)) * 2.0
					strength = 1.0
					boost()
			"jump":
				if o.length() < t["r"] + 4.5 and o.length() > t["r"] - 1.0 and on_ground:
					jump()
	if near < 11.0 and boost_cooldown <= 0.0 and randf() < delta * 2.0 * _nerve:
		boost()
	var edge := maxf(absf(p.x), absf(p.z))
	var lim := game.arena - 16.0
	if edge > lim:
		dir += -Vector3(p.x, 0.0, p.z).normalized() * ((edge - lim) / 6.0) * 1.6
	if dir.length() < 0.01:
		dir = _wander
	dir = dir.normalized()
	if _blocked(dir, 3.4):
		var found := false
		for a in [0.6, 1.2, 1.8]:
			for s in [_side, -_side]:
				var alt := dir.rotated(Vector3.UP, a * s)
				if not _blocked(alt, 3.2):
					dir = alt
					found = true
					break
			if found:
				break
		if not found:
			dir = -dir
	move_dir = dir * strength
	var hv := Vector3(linear_velocity.x, 0.0, linear_velocity.z).length()
	if strength > 0.8 and hv < 1.6 and dazed <= 0.0:
		_stuck += delta
		if _stuck > 0.5:
			_stuck = 0.0
			_side = -_side
			jump()
			apply_central_impulse(Vector3(randf_range(-1.0, 1.0), 0.2, randf_range(-1.0, 1.0)) * 4.0 * mass)
	else:
		_stuck = 0.0
