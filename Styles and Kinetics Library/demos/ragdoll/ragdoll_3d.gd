extends Node3D
## RAGDOLL ARENA (3D). Crash-test dummies in a toy arena: grab and fling them, fire a cannon, blow things up.
## The "grab" is a spring pulling the part you clicked toward the mouse ray at the same depth, scaled by the whole
## dummy's mass, so you can hold one by a foot and it dangles and swings from its joints.
##
## NEEDS: lib/ragdoll3d.gd  lib/kit3d.gd  lib/kit.gd  lib/shake_camera_3d.gd  lib/synth.gd  lib/kin_input.gd
## REUSE: lib/ragdoll3d.gd is the dummy. The grab and explosion code below works on any RigidBody3D.

const MAX_DUMMIES := 14

var cam: ShakeCamera3D
var rig: Node3D
var yaw := 0.6
var pitch := -0.42
var dist := 11.0
var focus := Vector3(0, 1.2, 0)
var _orbit := false
var dummies: Array[Ragdoll3D] = []
var props: Array[RigidBody3D] = []
var grab_body: RigidBody3D
var grab_local := Vector3.ZERO
var grab_depth := 5.0
var grab_mass := 1.0
var hud: Label
var slowmo := false
var _hit_cool := 0.0

func _ready() -> void:
	KinInput.setup()
	Kit3D.environment(self, Color("#2b3cff"), Color("#ff7fb8"), Color("#1a123d"), 1.0, 0.0012)
	_build_arena()
	rig = Node3D.new()
	add_child(rig)
	cam = ShakeCamera3D.new()
	cam.fov = 62.0
	rig.add_child(cam)
	cam.make_current()
	hud = Kit.hud_label(self, Vector2(18, 14), 16)
	for i in 3:
		_spawn_dummy(Vector3(-2.5 + i * 2.5, 2.0 + i * 0.5, 0.0))

func _build_arena() -> void:
	var floor_mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = floor(wp.xz * 0.5);
	float c = mod(g.x + g.y, 2.0);
	vec2 f = abs(fract(wp.xz * 0.5) - 0.5);
	float line = smoothstep(0.46, 0.5, max(f.x, f.y));
	ALBEDO = mix(vec3(0.18, 0.12, 0.42), vec3(0.24, 0.17, 0.52), c) + vec3(0.1, 0.9, 1.0) * line * 0.35;
	ROUGHNESS = 0.8;
}
"""
	floor_mat.shader = sh
	var fl := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(60, 1, 60)
	mi.mesh = bm
	mi.material_override = floor_mat
	fl.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(60, 1, 60)
	cs.shape = bs
	fl.add_child(cs)
	fl.position.y = -0.5
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	fl.physics_material_override = pm
	add_child(fl)
	var wall := Color("#ff5d8f")
	for p in [Vector3(0, 1.5, -30.5), Vector3(0, 1.5, 30.5)]:
		Kit3D.box(self, Vector3(61, 4, 1), p, wall, Vector3.ZERO, 0.3)
	for p in [Vector3(-30.5, 1.5, 0), Vector3(30.5, 1.5, 0)]:
		Kit3D.box(self, Vector3(1, 4, 61), p, wall, Vector3.ZERO, 0.3)
	# a ramp, a platform with a ladder-less drop, and a trampoline
	Kit3D.box(self, Vector3(6, 0.5, 8), Vector3(7, 0.9, -4), Color("#ffd23f"), Vector3(0, 0, 14), 0.2)
	Kit3D.box(self, Vector3(5, 0.6, 5), Vector3(-8, 3.0, -4), Color("#38e8ff"), Vector3.ZERO, 0.2)
	Kit3D.box(self, Vector3(0.6, 3.0, 0.6), Vector3(-10, 1.5, -6), Color("#38e8ff"))
	Kit3D.box(self, Vector3(0.6, 3.0, 0.6), Vector3(-6, 1.5, -6), Color("#38e8ff"))
	var bouncy := PhysicsMaterial.new()
	bouncy.bounce = 1.1
	Kit3D.box(self, Vector3(5, 0.4, 5), Vector3(0, 0.2, 9), Color("#7dff9b"), Vector3.ZERO, 0.5, bouncy)

# ------------------------------------------------------------------------------------------- spawning
func _spawn_dummy(pos: Vector3) -> Ragdoll3D:
	if dummies.size() >= MAX_DUMMIES:
		var old: Ragdoll3D = dummies.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var rd := Ragdoll3D.spawn(self, pos, Color(0, 0, 0, 0), randf_range(-1.0, 1.0))
	rd.hit.connect(_on_hit)
	for p in rd.parts.values():
		(p as Node).add_to_group("phys")
	dummies.append(rd)
	return rd

func _spawn_crate(pos: Vector3) -> void:
	var b := RigidBody3D.new()
	var s := randf_range(0.6, 1.1)
	b.position = pos
	b.mass = s * s * s * 3.0
	b.collision_layer = 2
	b.collision_mask = 3
	b.add_to_group("phys")
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3.ONE * s
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * s
	mi.mesh = bm
	mi.material_override = Kit3D.material(Color.from_hsv(randf_range(0.02, 0.12), 0.6, 0.85), 0.0, 0.7)
	b.add_child(mi)
	add_child(b)
	props.append(b)
	if props.size() > 40:
		var old: RigidBody3D = props.pop_front()
		if is_instance_valid(old):
			old.queue_free()

func fire_cannon() -> void:
	var b := RigidBody3D.new()
	b.mass = 12.0
	b.continuous_cd = true
	b.collision_layer = 2
	b.collision_mask = 3
	b.add_to_group("phys")
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.28
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	mi.mesh = sm
	mi.material_override = Kit3D.material(Color("#2a2f4a"), 0.0, 0.3, 0.8)
	b.add_child(mi)
	var dir := -cam.global_transform.basis.z
	b.position = cam.global_position + dir * 1.5 + Vector3(0, -0.4, 0)
	b.linear_velocity = dir * 38.0
	add_child(b)
	props.append(b)
	cam.add_trauma(0.3)
	cam.fov_kick(3.0)
	Synth.play(self, "boom", -4.0, 1.5)
	var tw := create_tween()
	tw.tween_interval(10.0)
	tw.tween_callback(func(): if is_instance_valid(b): b.queue_free())

func pointer_hit() -> Vector3:
	var mp := Kit.screen_mouse(self)
	var from := cam.project_ray_origin(mp)
	var to := from + cam.project_ray_normal(mp) * 80.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 3)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else from + cam.project_ray_normal(mp) * 10.0

func explode(at: Vector3, radius := 9.0, power := 14.0) -> void:
	for n in get_tree().get_nodes_in_group("phys"):
		var b := n as RigidBody3D
		if b == null:
			continue
		var d := b.global_position - at
		var dist_to := d.length()
		if dist_to > radius:
			continue
		var fall := 1.0 - dist_to / radius
		var dir := (d.normalized() + Vector3.UP * 0.5).normalized()
		b.apply_central_impulse(dir * power * fall * maxf(b.mass, 0.6))
		b.angular_velocity += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 8.0 * fall   # a tumble (set directly: limbs have tiny inertia)
	Kit3D.burst(self, at, Color("#ffb347"), 50, 9.0, 0.8, 0.22, -3.0)
	Kit3D.burst(self, at, Color("#ffffff"), 24, 5.0, 0.5, 0.15, 0.0)
	cam.add_trauma(0.8)
	cam.fov_kick(6.0)
	Synth.play(self, "boom")

func _on_hit(strength: float, pos: Vector3) -> void:
	if _hit_cool > 0.0:
		return
	_hit_cool = 0.08
	var k := clampf(strength / 18.0, 0.0, 1.0)
	Kit3D.burst(self, pos, Color("#ffe9a8"), int(6 + 10 * k), 2.5 + 4.0 * k, 0.5, 0.08)
	Synth.play(self, "thud" if k < 0.5 else "hit", -8.0 + 8.0 * k, 1.2 - 0.4 * k)
	if k > 0.4:
		cam.add_trauma(0.15 + 0.3 * k)

# ------------------------------------------------------------------------------------------------ input
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			_orbit = e.pressed
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_try_grab()
			else:
				grab_body = null
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist = maxf(3.0, dist - 0.8)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist = minf(30.0, dist + 0.8)
	elif e is InputEventMouseMotion and _orbit:
		yaw -= e.relative.x * 0.006
		pitch = clampf(pitch - e.relative.y * 0.005, -1.45, -0.05)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE, KEY_F: fire_cannon()
			KEY_E: explode(pointer_hit())
			KEY_1: _spawn_dummy(focus + Vector3(randf_range(-2, 2), 4.0, randf_range(-2, 2)))
			KEY_2: _rain()
			KEY_3:
				for i in 6:
					_spawn_crate(focus + Vector3(randf_range(-1.5, 1.5), 1.0 + i * 1.1, randf_range(-1.5, 1.5)))
			KEY_C: _clear()
			KEY_T:
				slowmo = not slowmo
				Engine.time_scale = 0.25 if slowmo else 1.0

func _rain() -> void:
	var tw := create_tween()
	for i in 6:
		tw.tween_callback(func(): _spawn_dummy(Vector3(randf_range(-8, 8), 9.0, randf_range(-8, 8))))
		tw.tween_interval(0.25)

func _clear() -> void:
	grab_body = null
	for d in dummies:
		if is_instance_valid(d):
			d.queue_free()
	dummies.clear()
	for b in props:
		if is_instance_valid(b):
			b.queue_free()
	props.clear()

func _try_grab() -> void:
	var mp := Kit.screen_mouse(self)
	var from := cam.project_ray_origin(mp)
	var dir := cam.project_ray_normal(mp)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 80.0, 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var b := hit["collider"] as RigidBody3D
	if b == null:
		return
	grab_body = b
	grab_local = b.to_local(hit["position"])
	grab_depth = from.distance_to(hit["position"])
	grab_mass = b.mass
	if b is Ragdoll3D.Ragdoll3DPart:
		grab_mass = (b as Ragdoll3D.Ragdoll3DPart).rd.total_mass
	Synth.play(self, "tick", -2.0, 0.7)

func _physics_process(dt: float) -> void:
	_hit_cool = maxf(0.0, _hit_cool - dt)
	if grab_body and is_instance_valid(grab_body):
		var mp := Kit.screen_mouse(self)
		var target := cam.project_ray_origin(mp) + cam.project_ray_normal(mp) * grab_depth
		var gp := grab_body.to_global(grab_local)
		var f := ((target - gp) * 45.0 - grab_body.linear_velocity * 6.0) * grab_mass
		f = f.limit_length(grab_mass * 380.0)
		grab_body.apply_force(f, gp - grab_body.global_position)
	elif grab_body:
		grab_body = null
	for d in dummies.duplicate():
		if not is_instance_valid(d):
			dummies.erase(d)
		elif d.torso.global_position.y < -20.0:
			d.queue_free()
			dummies.erase(d)

func _process(dt: float) -> void:
	if Input.is_key_pressed(KEY_LEFT):
		yaw += dt * 1.6
	if Input.is_key_pressed(KEY_RIGHT):
		yaw -= dt * 1.6
	rig.global_position = focus
	rig.rotation = Vector3(pitch, yaw, 0.0)
	cam.position.z = lerpf(cam.position.z, dist, Kit.smooth(8.0, dt))
	hud.text = "%d dummies   %d props   %s" % [dummies.size(), props.size(), "SLOW-MO" if slowmo else ""]

func debug_state() -> Dictionary:
	var out := {"dummies": dummies.size(), "props": props.size()}
	if dummies.size() > 0 and is_instance_valid(dummies[0]):
		var rd := dummies[0]
		out["d0_torso"] = rd.torso.global_position.snapped(Vector3.ONE * 0.1)
		out["d0_head_gap"] = snappedf(rd.head.global_position.distance_to(rd.torso.global_position), 0.01)
		out["d0_arm_gap"] = snappedf((rd.parts["arm_l_l"] as Node3D).global_position.distance_to((rd.parts["arm_u_l"] as Node3D).global_position), 0.01)
	return out
