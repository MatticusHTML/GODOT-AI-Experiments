class_name Fx
extends RefCounted
## One-off effects: blood sprays and splats, bullet tracers, dust, muzzle flashes, explosions, smoke.
## Everything is cheap: a handful of particles and flat quads, with a cap on how many splats stay on the ground.

static var _splats: Array[Node3D] = []
const MAX_SPLATS := 90


static func _root() -> Node:
	return Engine.get_main_loop().current_scene


static func burst(pos: Vector3, dir: Vector3, color: Color, amount: int, speed: float, size: float, life := 0.6, gravity := 9.8) -> void:
	var root := _root()
	if root == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	var dirn := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	p.direction = dirn
	p.spread = 35.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -gravity, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var shrink := Curve.new()      # bits shrink away instead of hanging in the air
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.6, 0.8))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 4
	m.rings = 2
	m.material = Stickman.mat(color, 0.3)
	p.mesh = m
	root.add_child(p)
	p.global_position = pos
	p.emitting = true
	root.get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


static func blood(pos: Vector3, dir: Vector3, amount := 1.0) -> void:
	if not Game.blood:
		return
	burst(pos, dir + Vector3(0, 0.6, 0), Color(0.6, 0.0, 0.02), int(clampf(10.0 * amount, 4, 26)), 3.5 + amount, 0.045, 0.7)
	# a few drops land on the ground as splats
	var ground := pos
	ground.y = ground_height(pos)
	splat(ground + dir.normalized() * randf_range(0.2, 1.2), randf_range(0.25, 0.5) * clampf(amount, 0.6, 2.0))


static func ground_height(pos: Vector3) -> float:
	var root := _root()
	if root == null:
		return 0.0
	var space := (root as Node3D).get_world_3d().direct_space_state if root is Node3D else null
	if space == null:
		return pos.y - 1.0
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 6.0, 1)
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else pos.y - 1.0


static func splat(pos: Vector3, radius: float, grow_to := 0.0) -> Node3D:
	if not Game.blood:
		return null
	var root := _root()
	if root == null:
		return null
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.01
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = Stickman.mat(Color(0.45, 0.0, 0.02), 0.2)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = pos + Vector3(0, 0.02 + randf() * 0.01, 0)
	mi.scale = Vector3(randf_range(0.7, 1.3), 1, randf_range(0.7, 1.3))
	mi.rotation.y = randf() * TAU
	if grow_to > 0.0:
		var t := mi.create_tween()
		t.tween_property(mi, "scale", Vector3(grow_to / radius, 1, grow_to / radius * 0.85), 6.0)
	_splats.append(mi)
	while _splats.size() > MAX_SPLATS:
		var old: Node3D = _splats.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	return mi


static func tracer(from: Vector3, to: Vector3) -> void:
	var root := _root()
	if root == null or from.distance_to(to) < 0.5:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var length := from.distance_to(to)
	bm.size = Vector3(0.02, 0.02, length)
	mi.mesh = bm
	mi.material_override = Stickman.mat(Color(1.0, 0.92, 0.55), 0.5, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = (from + to) * 0.5
	mi.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT)
	root.get_tree().create_timer(0.05).timeout.connect(mi.queue_free)


static func flash(pos: Vector3) -> void:
	var root := _root()
	if root == null:
		return
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.8, 0.4)
	l.light_energy = 3.0
	l.omni_range = 4.0
	root.add_child(l)
	l.global_position = pos
	root.get_tree().create_timer(0.05).timeout.connect(l.queue_free)


static func dust(pos: Vector3, normal: Vector3) -> void:
	burst(pos, normal, Color(0.75, 0.7, 0.6), 6, 2.0, 0.04, 0.4)


static func splash(pos: Vector3) -> void:
	burst(pos, Vector3.UP, Color(0.85, 0.95, 1.0), 14, 4.0, 0.06, 0.7)


static func sparks(pos: Vector3, dir: Vector3) -> void:
	burst(pos, dir, Color(1.0, 0.75, 0.3), 8, 5.0, 0.025, 0.35)


static func explosion(pos: Vector3) -> void:
	burst(pos, Vector3.UP, Color(1.0, 0.55, 0.1), 30, 9.0, 0.25, 0.9, 3.0)
	burst(pos, Vector3.UP, Color(0.32, 0.31, 0.3), 22, 5.0, 0.4, 1.6, -1.5)
	var root := _root()
	if root == null:
		return
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.6, 0.2)
	l.light_energy = 8.0
	l.omni_range = 18.0
	root.add_child(l)
	l.global_position = pos + Vector3.UP
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, 0.8)
	t.tween_callback(l.queue_free)


static func smoke_emitter(parent: Node3D, color: Color, rate: int) -> CPUParticles3D:
	## A small endless smoke (or fire) puff that a damaged car keeps on its bonnet.
	var p := CPUParticles3D.new()
	p.amount = rate
	p.lifetime = 1.4
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, 0.6, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.6
	var m := SphereMesh.new()
	m.radius = 0.18
	m.height = 0.36
	m.radial_segments = 5
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if color.r > 0.8:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 2.0
	m.material = mat
	p.mesh = m
	parent.add_child(p)
	return p
