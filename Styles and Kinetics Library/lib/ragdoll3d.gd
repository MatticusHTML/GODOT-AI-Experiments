class_name Ragdoll3D
extends Node3D
## A 3D crash-test dummy ragdoll: 11 RigidBody3D parts, cone-twist joints at shoulders / hips / neck and hinge joints
## at elbows and knees (Jolt physics). Everything is built from capsules and spheres, no model files.
##
## REUSE: copy this file. Needs Jolt or Godot Physics; Jolt (Project Settings > Physics > 3D) is much more stable.
##   var rd := Ragdoll3D.spawn(self, Vector3(0, 3, 0))
##   rd.torso.apply_central_impulse(...)      rd.parts   rd.total_mass
##   rd.hit.connect(func(strength, pos): ...)  # hard impacts, for sounds and camera shake
## Collision layer 2, sees layers 1 and 2. A ragdoll never collides with its own parts.

signal hit(strength: float, pos: Vector3)

var parts := {}
var torso: RigidBody3D
var head: RigidBody3D
var total_mass := 0.0
var shirt := Color("#ffd23f")
var skin := Color("#f2f2ff")
var _limits_note := ""

static func spawn(parent: Node, pos: Vector3, shirt_col := Color(0, 0, 0, 0), yaw := 0.0) -> Ragdoll3D:
	var rd := Ragdoll3D.new()
	const SHIRTS := ["#ffd23f", "#ff5d8f", "#38e8ff", "#7dff9b", "#b57bff", "#ff8a3d"]
	rd.shirt = shirt_col if shirt_col.a > 0.0 else Color(SHIRTS[randi() % SHIRTS.size()])
	parent.add_child(rd)
	rd.position = pos
	rd.rotation = Vector3(randf_range(-0.9, 0.9), yaw, randf_range(-0.9, 0.9))   # a random tilt so nobody lands standing like a statue
	rd._build()
	return rd

func _build() -> void:
	# dimensions in meters; y up, the dummy faces -Z. Positions are local to this node (the hip is the origin).
	var pants := shirt.darkened(0.55)
	torso = _part("torso", Vector3(0, 0.45, 0), 0.16, 0.62, shirt, 3.5, true)
	head = _part("head", Vector3(0, 0.98, 0), 0.15, 0.0, skin, 1.0, false)
	var arm_u_l := _part("arm_u_l", Vector3(-0.30, 0.62, 0), 0.06, 0.30, skin, 0.7, true)
	var arm_l_l := _part("arm_l_l", Vector3(-0.30, 0.30, 0), 0.055, 0.28, skin, 0.5, true)
	var arm_u_r := _part("arm_u_r", Vector3(0.30, 0.62, 0), 0.06, 0.30, skin, 0.7, true)
	var arm_l_r := _part("arm_l_r", Vector3(0.30, 0.30, 0), 0.055, 0.28, skin, 0.5, true)
	var leg_u_l := _part("leg_u_l", Vector3(-0.11, -0.22, 0), 0.085, 0.42, pants, 1.6, true)
	var leg_l_l := _part("leg_l_l", Vector3(-0.11, -0.64, 0), 0.07, 0.40, pants, 1.2, true)
	var leg_u_r := _part("leg_u_r", Vector3(0.11, -0.22, 0), 0.085, 0.42, pants, 1.6, true)
	var leg_l_r := _part("leg_l_r", Vector3(0.11, -0.64, 0), 0.07, 0.40, pants, 1.2, true)
	# keep a ragdoll from fighting itself
	var list := parts.values()
	for i in list.size():
		for j in range(i + 1, list.size()):
			(list[i] as RigidBody3D).add_collision_exception_with(list[j])
	# joints: cone twist for ball joints (limb hangs along local X, so we turn the joint -90 degrees about Z)
	_cone(torso, head, Vector3(0, 0.82, 0), 0.9, 0.8)
	_cone(torso, arm_u_l, Vector3(-0.30, 0.76, 0), 1.8, 1.0)
	_cone(torso, arm_u_r, Vector3(0.30, 0.76, 0), 1.8, 1.0)
	_cone(torso, leg_u_l, Vector3(-0.11, -0.02, 0), 1.5, 0.8)
	_cone(torso, leg_u_r, Vector3(0.11, -0.02, 0), 1.5, 0.8)
	# hinges bend around the X axis (forward/back)
	_hinge(arm_u_l, arm_l_l, Vector3(-0.30, 0.47, 0), -2.3, 0.0)
	_hinge(arm_u_r, arm_l_r, Vector3(0.30, 0.47, 0), -2.3, 0.0)
	_hinge(leg_u_l, leg_l_l, Vector3(-0.11, -0.43, 0), 0.0, 2.3)
	_hinge(leg_u_r, leg_l_r, Vector3(0.11, -0.43, 0), 0.0, 2.3)
	for p in parts.values():
		total_mass += (p as RigidBody3D).mass

## A capsule (or sphere when length == 0) centered at local `center`.
func _part(pname: String, center: Vector3, radius: float, length: float, col: Color, mass_value: float, capsule: bool) -> RigidBody3D:
	var b := Ragdoll3DPart.new()
	b.rd = self
	b.name = pname
	b.mass = mass_value
	b.collision_layer = 2
	b.collision_mask = 3
	b.linear_damp = 0.08
	b.angular_damp = 1.5
	b.continuous_cd = true
	b.contact_monitor = true
	b.max_contacts_reported = 2
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.1
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var mi := MeshInstance3D.new()
	if capsule and length > 0.0:
		var c := CapsuleShape3D.new()
		c.radius = radius
		c.height = length + radius * 2.0
		cs.shape = c
		var m := CapsuleMesh.new()
		m.radius = radius
		m.height = length + radius * 2.0
		mi.mesh = m
	else:
		var s := SphereShape3D.new()
		s.radius = radius
		cs.shape = s
		var m := SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		mi.mesh = m
	mi.material_override = Kit3D.material(col, 0.0, 0.5)
	b.add_child(cs)
	b.add_child(mi)
	b.position = center
	add_child(b)
	parts[pname] = b
	if pname == "head":
		# little eyes so you can see which way it faces (-Z)
		for sx in [-1.0, 1.0]:
			var e := MeshInstance3D.new()
			var em := SphereMesh.new()
			em.radius = 0.035
			em.height = 0.07
			e.mesh = em
			e.position = Vector3(sx * 0.06, 0.03, -0.135)
			e.material_override = Kit3D.material(Color("#1a1030"))
			b.add_child(e)
	return b

func _cone(a: RigidBody3D, b: RigidBody3D, pos: Vector3, swing: float, twist: float) -> void:
	var j := ConeTwistJoint3D.new()
	j.position = pos
	j.rotation = Vector3(0, 0, -PI / 2.0)
	add_child(j)
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
	j.set("swing_span", swing)
	j.set("twist_span", twist)

func _hinge(a: RigidBody3D, b: RigidBody3D, pos: Vector3, lo: float, hi: float) -> void:
	var j := HingeJoint3D.new()
	j.position = pos
	j.rotation = Vector3(0, PI / 2.0, 0)      # hinge axis (local Z) -> world X
	add_child(j)
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
	j.set("angular_limit/enable", true)
	j.set("angular_limit/lower", lo)
	j.set("angular_limit/upper", hi)

func _on_part_hit(strength: float, pos: Vector3) -> void:
	hit.emit(strength, pos)

class Ragdoll3DPart extends RigidBody3D:
	var rd: Ragdoll3D
	var _pv := Vector3.ZERO
	var _cool := 0.0
	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		var v := state.linear_velocity
		var dv := (v - _pv).length()
		_pv = v
		_cool = maxf(0.0, _cool - state.step)
		if _cool <= 0.0 and dv > 6.0 and state.get_contact_count() > 0:
			_cool = 0.15
			rd._on_part_hit.call_deferred(dv, state.get_contact_collider_position(0))
