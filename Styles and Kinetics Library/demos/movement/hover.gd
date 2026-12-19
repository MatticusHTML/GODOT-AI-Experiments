extends Node3D
## HOVER GLIDER (3D). The ship floats on four invisible springs. Each corner shoots a ray at the ground; the closer the
## ground, the harder that corner pushes up (spring), minus a damper so it does not bounce forever. Because the four
## corners push separately, the ship tilts and follows hills and bumps all by itself.
## On top of that: thrust along the ship's nose, steering torque, a "side grip" force that decides how driftable it is,
## a self-righting torque, a hop and a boost with an FOV kick.
##
## NEEDS: lib/kit3d.gd  lib/kit.gd  lib/shake_camera_3d.gd  lib/synth.gd  lib/kin_input.gd
## REUSE: copy the inner class `Ship` (hover springs are in `_hover`).

const MAP := 129          # heightmap samples per side
const CELL := 2.0         # meters per sample (the body is scaled)
const HEIGHT := 5.0

var ship: Ship
var cam: ShakeCamera3D
var hud: Label
var terrain: StaticBody3D
var heights := PackedFloat32Array()

func _ready() -> void:
	KinInput.setup()
	Kit3D.environment(self, Color("#1a0a55"), Color("#c84a9a"), Color("#12082e"), 0.6, 0.0025)
	_build_terrain()
	_build_pads()
	ship = Ship.new()
	ship.demo = self
	ship.position = Vector3(0, 6, 0)
	add_child(ship)
	cam = ShakeCamera3D.new()
	cam.fov = 75.0
	add_child(cam)
	cam.make_current()
	hud = Kit.hud_label(self, Vector2(18, 14), 16)

func height_at(x: float, z: float) -> float:
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.012
	n.fractal_octaves = 3
	var h := n.get_noise_2d(x, z) * 0.5 + 0.5
	var flat := clampf(1.0 - Vector2(x, z).length() / 24.0, 0.0, 1.0)   # flat spawn area in the middle
	return lerpf(h * HEIGHT, 0.4, flat * flat)

func _build_terrain() -> void:
	var half := (MAP - 1) * 0.5
	heights.resize(MAP * MAP)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for z in MAP:
		for x in MAP:
			var wx := (x - half) * CELL
			var wz := (z - half) * CELL
			var h := height_at(wx, wz)
			heights[z * MAP + x] = h
			pts.append(Vector3(wx, h, wz))
	for z in MAP - 1:
		for x in MAP - 1:
			var a: Vector3 = pts[z * MAP + x]
			var b: Vector3 = pts[z * MAP + x + 1]
			var c: Vector3 = pts[(z + 1) * MAP + x]
			var d: Vector3 = pts[(z + 1) * MAP + x + 1]
			for tri in [[a, b, c], [b, d, c]]:
				for v in tri:
					var hh := clampf((v as Vector3).y / HEIGHT, 0.0, 1.0)
					st.set_color(Color("#2a0f6e").lerp(Color("#00b8b0"), hh).lerp(Color("#ff5fa8"), clampf(hh * hh * 1.6 - 0.3, 0.0, 1.0)))
					st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.8
	mi.material_override = mat
	terrain = StaticBody3D.new()
	terrain.add_child(mi)
	# collision: HeightMapShape3D has 1 unit per sample, so scale the shape node by CELL horizontally
	var cs := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = MAP
	shape.map_depth = MAP
	# heights are laid out row by row, matching the mesh above
	shape.map_data = heights
	cs.shape = shape
	cs.scale = Vector3(CELL, 1.0, CELL)
	terrain.add_child(cs)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.4
	terrain.physics_material_override = pm
	add_child(terrain)

func _build_pads() -> void:
	# neon boost rings floating over the terrain
	for p in [Vector3(30, 0, -30), Vector3(-40, 0, -70), Vector3(10, 0, -110), Vector3(60, 0, -60), Vector3(-70, 0, 20)]:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 3.0
		tm.outer_radius = 3.5
		r.mesh = tm
		r.rotation_degrees = Vector3(90, 0, 0)
		r.material_override = Kit3D.material(Color("#2bd96a"), 1.6)
		var a := Area3D.new()
		a.position = Vector3(p.x, height_at(p.x, p.z) + 3.5, p.z)
		a.add_child(r)
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 3.4
		cs.shape = sh
		a.add_child(cs)
		a.body_entered.connect(func(b):
			if b == ship:
				ship.apply_boost_ring(a.global_position))
		add_child(a)

func _physics_process(_dt: float) -> void:
	if ship.position.y < -30.0:
		ship.respawn()
	# soft world edge: bounce off an invisible wall at the map border
	var lim := (MAP - 1) * 0.5 * CELL - 8.0
	for axis in [0, 2]:
		if absf(ship.position[axis]) > lim:
			var s := signf(ship.position[axis])
			var p := ship.position
			p[axis] = s * lim
			ship.position = p
			var v := ship.linear_velocity
			v[axis] = -absf(v[axis]) * 0.5 * s
			ship.linear_velocity = v
			cam.add_trauma(0.3)
			Synth.play(self, "thud", -6.0)

func _process(dt: float) -> void:
	# chase camera: follows the ship's heading (not its roll), smoothed
	var yaw := ship.heading()
	var back := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
	var want := ship.global_position + back * 9.0 + Vector3(0, 5.0, 0)
	cam.global_position = cam.global_position.lerp(want, Kit.smooth(6.0, dt))
	cam.look_at(ship.global_position + Vector3(0, 1.2, 0) - back * 2.0, Vector3.UP)
	var sp := ship.linear_velocity.length()
	hud.text = "speed %d    hover %.1f m    %s" % [int(sp * 3.6), ship.last_height, "BOOST" if ship.boosting else ""]

func debug_state() -> Dictionary:
	return {"pos": ship.position.snapped(Vector3.ONE * 0.1), "speed": snappedf(ship.linear_velocity.length(), 0.1), "height": snappedf(ship.last_height, 0.01), "grounded": ship.ground_contacts}

# =====================================================================================================
class Ship extends RigidBody3D:
	# ---- the feel -------------------------------------------------------------------------------
	const HOVER_HEIGHT := 1.5
	const SPRING := 4.2            # x weight per corner
	const DAMPER := 1.5
	const THRUST := 26.0
	const BRAKE := 20.0
	const TURN_TORQUE := 5.0
	const SIDE_GRIP := 4.0         # lower = drifts more
	const MAX_SPEED := 42.0
	const BOOST_MULT := 2.0
	const HOP_IMPULSE := 5.5
	# ---------------------------------------------------------------------------------------------
	var demo
	var last_height := 0.0
	var ground_contacts := 0
	var boosting := false
	var boost_energy := 1.0
	var _corners := [Vector3(-0.8, 0, -1.2), Vector3(0.8, 0, -1.2), Vector3(-0.8, 0, 1.2), Vector3(0.8, 0, 1.2)]
	var _glow: MeshInstance3D
	var _trail: CPUParticles3D

	func _ready() -> void:
		mass = 1.0
		linear_damp = 0.25
		angular_damp = 3.0
		can_sleep = false
		continuous_cd = true
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.7, 0.5, 2.8)
		cs.shape = sh
		add_child(cs)
		var pm := PhysicsMaterial.new()
		pm.friction = 0.05
		pm.bounce = 0.1
		physics_material_override = pm
		# body: a wedge nose, a cockpit and glowing underside
		var hull := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.6, 0.35, 2.6)
		hull.mesh = bm
		hull.material_override = Kit3D.material(Color("#ff3d8b"), 0.2, 0.3, 0.4)
		add_child(hull)
		var nose := MeshInstance3D.new()
		var pr := PrismMesh.new()
		pr.size = Vector3(1.6, 0.35, 1.2)
		nose.mesh = pr
		nose.rotation_degrees = Vector3(-90, 0, 0)
		nose.position = Vector3(0, 0, -1.8)
		nose.material_override = Kit3D.material(Color("#ff3d8b"), 0.2, 0.3, 0.4)
		add_child(nose)
		var cockpit := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.45
		sm.height = 0.7
		cockpit.mesh = sm
		cockpit.position = Vector3(0, 0.3, 0.2)
		cockpit.material_override = Kit3D.material(Color("#38e8ff"), 1.0, 0.1, 0.0)
		add_child(cockpit)
		_glow = MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(1.3, 0.06, 2.2)
		_glow.mesh = gm
		_glow.position = Vector3(0, -0.22, 0)
		_glow.material_override = Kit3D.material(Color("#38e8ff"), 3.0)
		add_child(_glow)
		_trail = CPUParticles3D.new()
		_trail.position = Vector3(0, 0, 1.5)
		_trail.amount = 40
		_trail.lifetime = 0.5
		_trail.direction = Vector3(0, 0, 1)
		_trail.spread = 12.0
		_trail.initial_velocity_min = 6.0
		_trail.initial_velocity_max = 10.0
		_trail.gravity = Vector3.ZERO
		var tm := BoxMesh.new()
		tm.size = Vector3.ONE * 0.18
		tm.material = Kit3D.material(Color("#ffb347"), 3.0)
		_trail.mesh = tm
		_trail.emitting = false
		add_child(_trail)

	func heading() -> float:
		var f := -global_transform.basis.z
		return atan2(-f.x, -f.z)

	func respawn() -> void:
		global_position = Vector3(0, 6, 0)
		global_rotation = Vector3.ZERO
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		Synth.play(self, "zap", -6.0)

	func apply_boost_ring(at: Vector3) -> void:
		var f := -global_transform.basis.z
		linear_velocity += f * 16.0
		demo.cam.fov_kick(12.0)
		demo.cam.add_trauma(0.35)
		Synth.play(self, "pickup", -2.0, 1.2)
		Kit3D.burst(get_parent(), at, Color("#7dff9b"), 30, 8.0, 0.8, 0.15, 0.0)

	func _physics_process(dt: float) -> void:
		var move := KinInput.move()
		var throttle := -move.y          # up = +1
		var steer := -move.x             # left = +1 around Y
		var up := global_transform.basis.y
		var fwd := -global_transform.basis.z
		var space := get_world_3d().direct_space_state
		# --- hover: one spring per corner
		var normal_sum := Vector3.ZERO
		ground_contacts = 0
		var avg_h := 0.0
		for c in _corners:
			var origin: Vector3 = global_transform * c
			var q := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * HOVER_HEIGHT * 2.2)
			q.exclude = [get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			ground_contacts += 1
			var dist: float = origin.distance_to(hit["position"])
			avg_h += dist
			normal_sum += hit["normal"]
			var compression := clampf((HOVER_HEIGHT - dist) / HOVER_HEIGHT, -0.6, 1.0)
			var r: Vector3 = origin - global_position
			var point_vel := linear_velocity + angular_velocity.cross(r)
			var f := (SPRING * compression * mass * 9.8 / 4.0 / 0.4) - DAMPER * point_vel.y * mass / 4.0 * 3.0
			if f > 0.0:
				apply_force(Vector3.UP * f, r)
		if ground_contacts > 0:
			last_height = avg_h / ground_contacts
		var grounded := ground_contacts > 0
		# --- boost
		boosting = Input.is_action_pressed("kin_dash") and boost_energy > 0.02 and throttle > 0.0
		if boosting:
			boost_energy = maxf(0.0, boost_energy - dt * 0.4)
			demo.cam.add_trauma(0.01)
		else:
			boost_energy = minf(1.0, boost_energy + dt * 0.15)
		_trail.emitting = boosting
		# --- thrust and brake along the nose (flattened so hills do not launch us)
		var flat_fwd := Vector3(fwd.x, 0, fwd.z).normalized()
		var sp := linear_velocity.dot(flat_fwd)
		if grounded:
			if throttle > 0.0:
				var mult := BOOST_MULT if boosting else 1.0
				var cap := MAX_SPEED * (1.35 if boosting else 1.0)
				if sp < cap:
					apply_central_force(flat_fwd * THRUST * throttle * mult * mass)
			elif throttle < 0.0:
				apply_central_force(-linear_velocity.normalized() * BRAKE * mass * minf(1.0, linear_velocity.length() / 4.0))
			# --- side grip: remove sideways speed (this is the drift dial)
			var right := Vector3(-flat_fwd.z, 0, flat_fwd.x)
			var side := linear_velocity.dot(right)
			apply_central_force(-right * side * SIDE_GRIP * mass)
			# --- steering
			apply_torque(Vector3.UP * steer * TURN_TORQUE * mass * clampf(0.4 + absf(sp) / 14.0, 0.4, 1.2))
		else:
			apply_torque(Vector3.UP * steer * TURN_TORQUE * 0.3 * mass)
		# --- self-righting: gently align the ship's up with the ground normal (or world up in the air)
		var target_up := (normal_sum.normalized() if ground_contacts > 0 else Vector3.UP)
		var correction := up.cross(target_up)
		apply_torque(correction * 22.0 * mass - Vector3(angular_velocity.x, 0, angular_velocity.z) * 3.0 * mass)
		# --- hop
		if Input.is_action_just_pressed("kin_jump") and grounded:
			apply_central_impulse(Vector3.UP * HOP_IMPULSE * mass)
			Synth.play(self, "boing", -8.0, 1.2)
		# --- visuals: underglow pulses with how close the ground is
		var gm := _glow.material_override as StandardMaterial3D
		gm.emission_energy_multiplier = 2.0 + 3.0 * clampf(1.0 - last_height / (HOVER_HEIGHT * 2.0), 0.0, 1.0) + (2.0 if boosting else 0.0)
		if Input.is_action_just_pressed("kin_dash") and throttle > 0.0:
			demo.cam.fov_kick(8.0)
			Synth.play(self, "whoosh", -4.0, 0.9)
