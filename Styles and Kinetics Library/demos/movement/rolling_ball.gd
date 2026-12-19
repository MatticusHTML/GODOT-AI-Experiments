extends Node3D
## ROLLING BALL (3D). A real physics marble: it rolls because we apply TORQUE (like pushing it with your hand),
## not because we move it. Friction does the rest, so it gets heavy momentum, rolls down ramps and bounces off bumpers.
## Tricks that make it playable: extra sideways force so it is not slippery, a speed cap, a jump you can only do
## on the ground (a ray under the ball), a boost with cooldown, and a chase camera you steer with the mouse.
##
## NEEDS: lib/kit3d.gd  lib/kit.gd  lib/shake_camera_3d.gd  lib/synth.gd  lib/kin_input.gd
## REUSE: copy the inner class `Ball` and `ChaseRig`.

var ball: Ball
var rig: ChaseRig
var hud: Label
var stars := 0
var total_stars := 0
var finished := false
var start_pos := Vector3(0, 2, 8)
var _goal: Node3D

func _ready() -> void:
	KinInput.setup()
	Kit3D.environment(self, Color("#1f4fd8"), Color("#ff8fc0"), Color("#1a123d"), 1.1, 0.0012)
	_build_course()
	ball = Ball.new()
	ball.demo = self
	ball.position = start_pos
	add_child(ball)
	rig = ChaseRig.new()
	rig.target = ball
	add_child(rig)
	hud = Kit.hud_label(self, Vector2(18, 14), 16)

func _build_course() -> void:
	var floor_col := Color("#4a3fd0")
	var trim := Color("#ff5d8f")
	Kit3D.box(self, Vector3(16, 1, 24), Vector3(0, -0.5, 6), floor_col)                        # start pad
	Kit3D.box(self, Vector3(8, 1, 22), Vector3(0, 1.4, -16), floor_col, Vector3(12, 0, 0))     # ramp up
	Kit3D.box(self, Vector3(10, 1, 12), Vector3(0, 4.1, -32), floor_col)                       # landing
	# bumpers (bouncy cylinders)
	var bouncy := PhysicsMaterial.new()
	bouncy.bounce = 1.3
	bouncy.friction = 0.3
	for p in [Vector3(-2.5, 5, -30), Vector3(2.5, 5, -33), Vector3(0, 5, -36)]:
		Kit3D.cylinder(self, 0.9, 1.6, p, Color("#ffd23f"), 0.6, bouncy)
	# narrow bridge with a gap
	Kit3D.box(self, Vector3(2.6, 0.6, 18), Vector3(0, 3.8, -50), floor_col)
	Kit3D.box(self, Vector3(2.6, 0.6, 14), Vector3(0, 3.8, -74), floor_col)
	# moving platform over the gap
	var mover := AnimatableBody3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(3, 0.6, 3)
	mi.mesh = bm
	mi.material_override = Kit3D.material(Color("#38e8ff"), 0.8)
	mover.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(3, 0.6, 3)
	cs.shape = sh
	mover.add_child(cs)
	mover.position = Vector3(-4, 3.8, -62)
	add_child(mover)
	var tw := create_tween().set_loops()
	tw.tween_property(mover, "position:x", 4.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(mover, "position:x", -4.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# bridge between the two parts for the moving platform to feed
	Kit3D.box(self, Vector3(2.6, 0.6, 7), Vector3(0, 3.8, -62), floor_col)
	mover.position.z = -62.0
	# downhill to the goal
	Kit3D.box(self, Vector3(9, 1, 30), Vector3(0, 1.6, -96), floor_col, Vector3(-9, 0, 0))
	Kit3D.box(self, Vector3(14, 1, 16), Vector3(0, -1.5, -120), floor_col)
	# guard rails on the start pad and goal pad
	for x in [-8.3, 8.3]:
		Kit3D.box(self, Vector3(0.6, 1.2, 24), Vector3(x, 0.4, 6), trim, Vector3.ZERO, 0.5)
	# stars
	var spots := [Vector3(0, 1.2, -2), Vector3(0, 3.6, -20), Vector3(-2.5, 6.4, -30), Vector3(2.5, 6.4, -33), Vector3(0, 5.2, -50), Vector3(0, 5.2, -74), Vector3(0, 4.0, -92), Vector3(0, 0.3, -112)]
	for s in spots:
		var st := Star.new()
		st.position = s
		add_child(st)
		total_stars += 1
	# goal ring
	_goal = Node3D.new()
	_goal.position = Vector3(0, 0.2, -122)
	add_child(_goal)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.4
	tm.outer_radius = 2.9
	ring.mesh = tm
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.position.y = 3.0
	ring.material_override = Kit3D.material(Color("#7dff9b"), 2.5)
	_goal.add_child(ring)

func _physics_process(_dt: float) -> void:
	for s in get_children():
		if s is Star and s.position.distance_to(ball.position) < 1.4:
			stars += 1
			Synth.play(self, "pickup", -4.0, 0.9 + stars * 0.06)
			Kit3D.burst(self, s.position, Color("#ffd23f"), 18, 5.0, 0.6, 0.12)
			s.queue_free()
	if not finished and ball.position.distance_to(_goal.position + Vector3(0, 3, 0)) < 3.0:
		finished = true
		Synth.play(self, "ok")
		Kit3D.burst(self, _goal.position + Vector3(0, 3, 0), Color("#7dff9b"), 60, 9.0, 1.2, 0.18)
		rig.cam.add_trauma(0.6)
	if ball.position.y < -25.0:
		ball.respawn()

func _process(_dt: float) -> void:
	hud.text = "stars %d/%d    speed %.1f m/s    %s" % [stars, total_stars, ball.linear_velocity.length(), "GOAL!  (R to restart)" if finished else ("boost ready" if ball.boost_cd <= 0.0 else "boost...")]

func debug_state() -> Dictionary:
	return {"pos": ball.position.snapped(Vector3.ONE * 0.1), "speed": snappedf(ball.linear_velocity.length(), 0.1), "grounded": ball.grounded, "stars": stars, "finished": finished}

# =====================================================================================================
class Star extends Node3D:
	func _ready() -> void:
		var mi := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 0.35
		m.height = 0.7
		m.radial_segments = 8
		m.rings = 4
		mi.mesh = m
		mi.material_override = Kit3D.material(Color("#ffd23f"), 2.0)
		add_child(mi)
	func _process(dt: float) -> void:
		rotation.y += dt * 3.0
		scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() * 0.005) * 0.12)

const STRIPES := """
shader_type spatial;
uniform vec3 base_color : source_color = vec3(1.0, 0.82, 0.25);
uniform vec3 stripe_color : source_color = vec3(1.0, 0.25, 0.5);
varying vec3 obj;
void vertex() { obj = VERTEX; }
void fragment() {
	float s = step(0.0, sin(obj.x * 14.0) * sin(obj.y * 14.0) * sin(obj.z * 14.0));
	ALBEDO = mix(base_color, stripe_color, s);
	ROUGHNESS = 0.35;
	METALLIC = 0.1;
}
"""

class Ball extends RigidBody3D:
	# ---- the feel -------------------------------------------------------------------------------
	const TORQUE := 14.0
	const PUSH := 7.0              # extra sideways force: keeps it controllable
	const MAX_SPEED := 14.0
	const JUMP_IMPULSE := 6.5
	const BOOST_IMPULSE := 7.0
	const BOOST_COOLDOWN := 1.4
	# ---------------------------------------------------------------------------------------------
	var demo
	var grounded := false
	var boost_cd := 0.0
	var coyote := 0.0
	var _was_grounded := false
	var _last_vy := 0.0

	func _ready() -> void:
		mass = 1.0
		continuous_cd = true
		can_sleep = false
		linear_damp = 0.15
		angular_damp = 0.6
		var pm := PhysicsMaterial.new()
		pm.friction = 1.2
		pm.bounce = 0.15
		physics_material_override = pm
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.5
		cs.shape = sh
		add_child(cs)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		mi.mesh = sm
		var shader := Shader.new()
		shader.code = STRIPES
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mi.material_override = mat
		add_child(mi)

	func respawn() -> void:
		global_position = demo.start_pos
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		Synth.play(self, "zap", -6.0)

	func _physics_process(dt: float) -> void:
		boost_cd = maxf(0.0, boost_cd - dt)
		# ground check: a short ray straight down
		var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 0.62)
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		grounded = not hit.is_empty()
		coyote = 0.1 if grounded else maxf(0.0, coyote - dt)
		var move := KinInput.move()
		var yaw: float = demo.rig.yaw
		var cam_basis := Basis(Vector3.UP, yaw)
		var dir := (cam_basis * Vector3(move.x, 0.0, move.y))
		if dir.length() > 0.01:
			# roll: torque around the axis perpendicular to where we want to go
			var axis := Vector3.UP.cross(dir)
			var spd := Vector2(linear_velocity.x, linear_velocity.z).length()
			var scale_t := 1.0 if spd < MAX_SPEED else 0.2
			apply_torque(axis * TORQUE * scale_t * (1.0 if grounded else 0.35))
			apply_central_force(dir * PUSH * scale_t * (1.0 if grounded else 0.6))
		# jump
		if Input.is_action_just_pressed("kin_jump") and coyote > 0.0:
			linear_velocity.y = maxf(linear_velocity.y, 0.0)
			apply_central_impulse(Vector3.UP * JUMP_IMPULSE)
			coyote = 0.0
			Synth.play(self, "jump", -6.0)
			Kit3D.burst(get_parent(), global_position + Vector3.DOWN * 0.45, Color(1, 1, 1), 8, 2.5, 0.4, 0.08, -2.0)
		# boost
		if Input.is_action_just_pressed("kin_dash") and boost_cd <= 0.0:
			var d := dir if dir.length() > 0.01 else Vector3(linear_velocity.x, 0, linear_velocity.z).normalized()
			if d.length() > 0.01:
				apply_central_impulse(d.normalized() * BOOST_IMPULSE)
				boost_cd = BOOST_COOLDOWN
				demo.rig.cam.fov_kick(9.0)
				demo.rig.cam.add_trauma(0.25)
				Synth.play(self, "whoosh", -2.0)
				Kit3D.burst(get_parent(), global_position, Color("#38e8ff"), 20, 5.0, 0.5, 0.1, 0.0)
		# landing thud
		if grounded and not _was_grounded and _last_vy < -6.0:
			demo.rig.cam.add_trauma(clampf(-_last_vy / 25.0, 0.0, 0.4))
			Synth.play(self, "land", -6.0)
		_was_grounded = grounded
		_last_vy = linear_velocity.y

	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		# soft speed cap (keeps the physics from running away on long downhills)
		var h := Vector3(state.linear_velocity.x, 0, state.linear_velocity.z)
		if h.length() > MAX_SPEED * 1.6:
			var capped := h.normalized() * MAX_SPEED * 1.6
			state.linear_velocity = Vector3(capped.x, state.linear_velocity.y, capped.z)

class ChaseRig extends Node3D:
	var target: Node3D
	var cam: ShakeCamera3D
	var yaw := 0.0
	var pitch := -0.38
	var dist := 7.0
	var _drag := false

	func _ready() -> void:
		cam = ShakeCamera3D.new()
		cam.position = Vector3(0, 0, dist)
		cam.fov = 72.0
		add_child(cam)
		cam.make_current()

	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			if e.button_index == MOUSE_BUTTON_RIGHT:
				_drag = e.pressed
			elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
				dist = maxf(3.5, dist - 0.6)
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
				dist = minf(14.0, dist + 0.6)
		elif e is InputEventMouseMotion and _drag:
			yaw -= e.relative.x * 0.006
			pitch = clampf(pitch - e.relative.y * 0.005, -1.2, -0.1)

	func _process(dt: float) -> void:
		var step := 2.0 * dt
		if Input.is_key_pressed(KEY_Q):
			yaw += step
		if Input.is_key_pressed(KEY_E):
			yaw -= step
		if target:
			global_position = global_position.lerp(target.global_position, Kit.smooth(9.0, dt))
		rotation = Vector3(pitch, yaw, 0.0)
		cam.position.z = lerpf(cam.position.z, dist, Kit.smooth(6.0, dt))
