extends Node3D
## JOLT PHYSICS (built into Godot 4.8). Jolt is a modern physics engine that Godot ships with. This whole library runs on it
## (Project Settings > Physics > 3D > Physics Engine = Jolt Physics). What it is good at, all in one arena:
##   STABLE STACKS      a tall tower of boxes that just stands there (try the wrecking ball)
##   FAST THINGS        a 70 m/s ball hits a paper-thin wall and does NOT tunnel through it (continuous collision)
##   CHAINS AND JOINTS  a wrecking ball on a chain of hinged links
##   CROWDS             hundreds of bodies at once, with the live body count and physics time on screen
## Same nodes as always (RigidBody3D, joints), just a better engine under them. The only decision is that one project setting.
##
## NODE:  Project Settings > Physics > 3D > Physics Engine = "Jolt Physics"   (RigidBody3D, HingeJoint3D, PinJoint3D as usual)
## NEEDS: lib/kit3d.gd  lib/kit.gd  lib/shake_camera_3d.gd  lib/synth.gd  lib/kin_input.gd

var orbit: Kit3D.Orbit
var hud: Label
var bodies: Array[RigidBody3D] = []
var tower: Array[RigidBody3D] = []
var ball_swing: RigidBody3D
var wall: StaticBody3D
var tunneled := 0
var shots := 0
var _fast_balls: Array = []
var loose: Array = []   # the rain balls, so C can clear them

func _ready() -> void:
	KinInput.setup()
	Kit3D.stage(self, Color("#2b2470"), 80.0)
	orbit = Kit3D.orbit(self, Vector3(0, 3.0, 0), 22.0, 0.55, -0.32)
	_build_tower()
	_build_chain()
	_build_thin_wall()
	hud = Kit.hud_label(self, Vector2(18, 14), 15)

func _box(pos: Vector3, size: Vector3, col: Color, mass := 1.0) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = mass
	b.position = pos
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	b.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Kit3D.material(col, 0.0, 0.6)
	b.add_child(mi)
	add_child(b)
	bodies.append(b)
	return b

func _build_tower() -> void:
	# a brick wall (running bond) 12 high and 8 wide
	for row in 12:
		for i in 8:
			var off := 0.5 if row % 2 == 1 else 0.0
			var col := Color.from_hsv(0.02 + row * 0.015, 0.6, 0.9)
			var b := _box(Vector3(-9.0 + (i + off) * 1.05, 0.25 + row * 0.5, -4.0), Vector3(1.0, 0.5, 0.5), col, 2.0)
			tower.append(b)

func _build_chain() -> void:
	# an anchor high up, 8 links, and a big iron ball
	var anchor := StaticBody3D.new()
	anchor.position = Vector3(4.0, 12.0, -4.0)
	add_child(anchor)
	var prev: PhysicsBody3D = anchor
	var y := 12.0
	for i in 8:
		y -= 0.8
		var link := _box(Vector3(4.0, y - 0.0, -4.0), Vector3(0.18, 0.7, 0.18), Color("#aab4c8"), 0.6)
		var j := PinJoint3D.new()
		j.position = Vector3(4.0, y + 0.4, -4.0)
		add_child(j)
		j.node_a = j.get_path_to(prev)
		j.node_b = j.get_path_to(link)
		prev = link
	var ball := RigidBody3D.new()
	ball.mass = 40.0
	ball.position = Vector3(4.0, y - 1.0, -4.0)
	ball.continuous_cd = true
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.9
	cs.shape = sh
	ball.add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.9
	sm.height = 1.8
	mi.mesh = sm
	mi.material_override = Kit3D.material(Color("#2a2f4a"), 0.0, 0.3, 0.9)
	ball.add_child(mi)
	add_child(ball)
	var j2 := PinJoint3D.new()
	j2.position = Vector3(4.0, y, -4.0)
	add_child(j2)
	j2.node_a = j2.get_path_to(prev)
	j2.node_b = j2.get_path_to(ball)
	ball_swing = ball
	bodies.append(ball)

func _build_thin_wall() -> void:
	# a paper-thin sheet (5 cm) in front of a target
	wall = Kit3D.box(self, Vector3(6.0, 4.0, 0.05), Vector3(0, 2.0, 8.0), Color(0.5, 0.9, 1.0, 1.0), Vector3.ZERO, 0.6)
	Kit3D.box(self, Vector3(6.0, 4.0, 0.3), Vector3(0, 2.0, 12.0), Color("#ff5d8f"))

func _fire_fast() -> void:
	shots += 1
	var b := RigidBody3D.new()
	b.mass = 2.0
	b.continuous_cd = true
	b.position = Vector3(randf_range(-2.0, 2.0), randf_range(1.0, 3.0), 0.0)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.2
	cs.shape = sh
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	mi.mesh = sm
	mi.material_override = Kit3D.material(Color("#ffd23f"), 2.5)
	b.add_child(mi)
	add_child(b)
	b.linear_velocity = Vector3(0, 0, 70.0)
	_fast_balls.append(b)
	Synth.play(self, "boom", -6.0, 1.6)
	var tw := create_tween()
	tw.tween_interval(4.0)
	tw.tween_callback(func(): if is_instance_valid(b): b.queue_free())

func _rain(n: int) -> void:
	for i in n:
		var s := randf_range(0.25, 0.5)
		var b := RigidBody3D.new()
		b.position = Vector3(randf_range(-6, 6), 8.0 + randf() * 8.0, randf_range(-8, 3))
		b.mass = s * 4.0
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = s
		cs.shape = sh
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = s
		sm.height = s * 2.0
		sm.radial_segments = 12
		sm.rings = 6
		mi.mesh = sm
		mi.material_override = Kit3D.material(Color.from_hsv(randf(), 0.7, 1.0), 0.0, 0.5)
		b.add_child(mi)
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.4
		b.physics_material_override = pm
		add_child(b)
		bodies.append(b)
		loose.append(b)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE: _fire_fast()
			KEY_B: _rain(60)
			KEY_W: _release_ball()
			KEY_C:
				for b in loose:
					if is_instance_valid(b):
						b.queue_free()
				loose.clear()

func _release_ball() -> void:
	# yank the wrecking ball toward the tower
	ball_swing.apply_central_impulse(Vector3(-1000.0, 60.0, 0.0))
	orbit.cam.add_trauma(0.2)
	Synth.play(self, "whoosh", -4.0)

func _physics_process(_dt: float) -> void:
	for b in _fast_balls.duplicate():
		if not is_instance_valid(b):
			_fast_balls.erase(b)
		elif b.position.z > 8.4:
			tunneled += 1
			_fast_balls.erase(b)
	for b in bodies.duplicate():
		if not is_instance_valid(b):
			bodies.erase(b)
		elif b.position.y < -20.0:
			b.queue_free()
			bodies.erase(b)

func _process(_dt: float) -> void:
	var standing := 0
	for b in tower:
		if is_instance_valid(b) and b.position.y > 0.2 and absf(b.position.z + 4.0) < 1.0:
			standing += 1
	hud.text = "physics engine: %s\nbodies: %d    active: %d    physics time: %.2f ms    fps: %d\ntower blocks still in place: %d / %d\nfast balls through the thin wall: %d of %d fired\n\nSpace: fire a 70 m/s ball at the paper-thin wall    W: swing the wrecking ball into the tower\nB: rain 60 balls    C: clear the balls    right-drag: orbit" % [
		str(ProjectSettings.get_setting("physics/3d/physics_engine")), bodies.size(), int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Engine.get_frames_per_second(), standing, tower.size(), tunneled, shots]

func debug_state() -> Dictionary:
	var standing := 0
	for b in tower:
		if is_instance_valid(b) and b.position.y > 0.2:
			standing += 1
	return {"engine": str(ProjectSettings.get_setting("physics/3d/physics_engine")), "bodies": bodies.size(), "tower_standing": standing, "shots": shots, "tunneled": tunneled}
