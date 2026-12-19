extends Node3D
## PHYSICAL BONE RAGDOLL. The "official" Godot ragdoll: your character keeps its skinned mesh and its animations, and
## when it gets hit you flip it from animation to physics. A PhysicalBoneSimulator3D sits under the Skeleton3D, with one
## PhysicalBone3D (a physics body with a collision shape and a joint) per bone. Start the simulation and the mesh follows
## the bodies; stop it and the animation takes over again.
## (The other two ragdoll tiles in this library, "Ragdoll Sandbox" and "Ragdoll Arena 3D", build their dummies from plain
## RigidBody nodes and joints instead. Use this one when you have a real animated character model.)
##
## NODE:  PhysicalBoneSimulator3D  with  PhysicalBone3D  children (bone_name, joint_type, collision shape)
##        physical_bones_start_simulation()  /  physical_bones_stop_simulation()
## NEEDS: lib/rig3d.gd  lib/kit3d.gd  lib/kit.gd  lib/shake_camera_3d.gd  lib/synth.gd  lib/kin_input.gd

const BONES := ["hips", "spine", "chest", "neck", "head", "upperarm.L", "forearm.L", "upperarm.R", "forearm.R", "thigh.L", "shin.L", "thigh.R", "shin.R"]
var rig: Rig3D
var sim: PhysicalBoneSimulator3D
var pbones := {}
var orbit: Kit3D.Orbit
var hud: Label
var balls: Array[RigidBody3D] = []
var down := false
var _walk_t := 0.0

func _ready() -> void:
	KinInput.setup()
	Kit3D.stage(self, Color("#352a80"), 60.0)
	# a little ramp and steps to tumble over
	Kit3D.box(self, Vector3(3, 0.3, 4), Vector3(3.2, 0.5, -1.5), Color("#ffd23f"), Vector3(0, 0, 18), 0.2)
	Kit3D.box(self, Vector3(2, 0.4, 2), Vector3(-3.0, 0.2, -1.0), Color("#38e8ff"), Vector3.ZERO, 0.2)
	rig = Rig3D.build(self)
	rig.player.play("walk")
	var sk := rig.skeleton
	sim = PhysicalBoneSimulator3D.new()
	sim.name = "PhysicalBoneSimulator3D"
	sk.add_child(sim)
	for bn in BONES:
		var def := _def_for(bn)
		var pb := PhysicalBone3D.new()
		pb.name = "PB_" + bn.replace(".", "_")
		sim.add_child(pb)
		pb.bone_name = bn
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		pb.mass = 4.0 if bn in ["hips", "spine", "chest"] else 1.0
		pb.friction = 0.9
		pb.linear_damp = 0.1
		pb.angular_damp = 2.0
		var tip: Vector3 = def[3]
		var length := tip.length()
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = def[4] * 0.9
		cap.height = maxf(length + cap.radius, cap.radius * 2.0 + 0.01)
		cs.shape = cap
		if length > 0.001:
			cs.position = tip * 0.5
			if absf(tip.normalized().dot(Vector3.UP)) < 0.99:
				cs.basis = Basis(Quaternion(Vector3.UP, tip.normalized()))
		pb.add_child(cs)
		pbones[bn] = pb
	orbit = Kit3D.orbit(self, Vector3(0, 1.0, 0), 5.0, 0.7, -0.22)
	orbit.follow_speed = 5.0
	hud = Kit.hud_label(self, Vector2(18, 14), 15)

func _def_for(bone: String) -> Array:
	for d in rig._defs:
		if d[0] == bone:
			return d
	return []

func knock_down(impulse := Vector3(0, 2.0, -9.0)) -> void:
	if down:
		return
	down = true
	sim.physical_bones_start_simulation()
	(pbones["chest"] as PhysicalBone3D).apply_central_impulse(impulse)
	(pbones["head"] as PhysicalBone3D).apply_central_impulse(impulse * 0.4)
	orbit.cam.add_trauma(0.4)
	Synth.play(self, "hit", -2.0)
	Kit3D.burst(self, rig.bone_global("chest"), Color("#ffe9a8"), 16, 4.0, 0.5, 0.08)

func get_up() -> void:
	if not down:
		return
	down = false
	sim.physical_bones_stop_simulation()
	rig.player.play("walk")
	Synth.play(self, "boing", -6.0)

func fire_ball() -> void:
	var b := RigidBody3D.new()
	b.mass = 6.0
	b.continuous_cd = true
	b.position = rig.bone_global("chest") + Vector3(random_side() * 6.0, 0.3, 5.0)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.25
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	mi.mesh = sm
	mi.material_override = Kit3D.material(Color("#2a2f4a"), 0.0, 0.3, 0.8)
	b.add_child(mi)
	add_child(b)
	var dir := (rig.bone_global("chest") - b.position).normalized()
	b.linear_velocity = dir * 22.0
	balls.append(b)
	Synth.play(self, "boom", -6.0, 1.4)

func random_side() -> float:
	return randf_range(-0.4, 0.4)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE: knock_down()
			KEY_G: get_up()
			KEY_F: fire_ball()
			KEY_E: knock_down(Vector3(randf_range(-6, 6), 7.0, randf_range(-6, 6)))

func _physics_process(_dt: float) -> void:
	for b in balls.duplicate():
		if not is_instance_valid(b):
			balls.erase(b)
			continue
		if not down and b.position.distance_to(rig.bone_global("chest")) < 0.7:
			knock_down(b.linear_velocity * 0.5 + Vector3(0, 2.0, 0))
		if b.position.y < -10.0 or b.position.z < -20.0:
			b.queue_free()
			balls.erase(b)

func _process(dt: float) -> void:
	orbit.focus = rig.bone_global("hips") + Vector3(0, 0.1, 0)
	hud.text = "state: %s    simulating physics: %s\n\nSpace / E: knock it down (animation -> physics)    G: get up (physics -> animation)\nF: fire a cannonball at it    right-drag: orbit" % ["RAGDOLL" if down else "walking (animation)", str(sim.is_simulating_physics())]

func debug_state() -> Dictionary:
	return {"down": down, "simulating": sim.is_simulating_physics(), "bodies": pbones.size(), "hips": rig.bone_global("hips").snapped(Vector3.ONE * 0.01), "head": rig.bone_global("head").snapped(Vector3.ONE * 0.01)}
