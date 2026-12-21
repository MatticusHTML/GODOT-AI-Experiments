class_name FX
extends RefCounted
## Cheap visual effects: laser bolts and explosions (no particles, so it stays smooth on laptop graphics).


static var _laser_mesh: Mesh
static var _bolt_mesh: Mesh
static var _blast_mesh: Mesh
static var _mats: Dictionary = {}


static func glow_mat(color: Color, energy := 3.0) -> StandardMaterial3D:
	var key := "%s_%s" % [color.to_html(), energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


static func laser(color: Color) -> MeshInstance3D:
	if _laser_mesh == null:
		var b := BoxMesh.new()
		b.size = Vector3(0.18, 0.18, 3.2)
		_laser_mesh = b
	var mi := MeshInstance3D.new()
	mi.mesh = _laser_mesh
	mi.material_override = glow_mat(color, 4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func bolt(color: Color) -> MeshInstance3D:
	if _bolt_mesh == null:
		var s := SphereMesh.new()
		s.radius = 0.55
		s.height = 1.1
		s.radial_segments = 8
		s.rings = 4
		_bolt_mesh = s
	var mi := MeshInstance3D.new()
	mi.mesh = _bolt_mesh
	mi.material_override = glow_mat(color, 4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## An expanding, fading fireball plus a few flying chunks. Cleans itself up.
static func explode(parent: Node, pos: Vector3, size := 1.0, color := Color(1.0, 0.55, 0.15)) -> void:
	if _blast_mesh == null:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 10
		s.rings = 5
		_blast_mesh = s
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos
	var ball := MeshInstance3D.new()
	ball.mesh = _blast_mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 3.0
	ball.material_override = m
	ball.scale = Vector3.ONE * 0.3 * size
	root.add_child(ball)
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * 3.2 * size, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.5)
	tw.tween_property(m, "emission", Color(0.5, 0.1, 0.05), 0.5)
	var chunk_mat := glow_mat(Color(1.0, 0.8, 0.4), 2.0)
	for i in 6:
		var c := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.25 * size
		c.mesh = bm
		c.material_override = chunk_mat
		root.add_child(c)
		var dir := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		tw.tween_property(c, "position", dir * randf_range(3.0, 6.0) * size, 0.6)
		tw.tween_property(c, "scale", Vector3.ZERO, 0.6)
	tw.chain().tween_callback(root.queue_free)


# ---------------------------------------------------------------- weapon effects (see weapons.gd)

static var _unit_ball: Mesh
static var _unit_box: Mesh
static var _unit_ring: Mesh


## A dark hull drawn inside-out around a glowing shape, so a shot has an outline and shows up on a bright sky too.
static func edge_mat(color: Color) -> StandardMaterial3D:
	var key := "edge_" + color.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	_mats[key] = m
	return m


## A glowing material you can see from both sides (for flat shapes like crescents and flashes).
static func flat_mat(color: Color, energy := 3.0) -> StandardMaterial3D:
	var key := "flat_%s_%s" % [color.to_html(), energy]
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = glow_mat(color, energy).duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


## A see-through glow (bubbles, flames, afterimages). add = true makes it add light instead of covering.
static func ghost_mat(color: Color, alpha := 0.4, add := false) -> StandardMaterial3D:
	var key := "ghost_%s_%s_%s" % [color.to_html(), alpha, add]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(color, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mats[key] = m
	return m


static func _ball() -> Mesh:
	if _unit_ball == null:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 8
		s.rings = 4
		_unit_ball = s
	return _unit_ball


static func _shape(parent: Node, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	return mi


## A ball that swells up fast and then shrinks away (smoke, flak, a hit flash). Cleans itself up.
static func puff(parent: Node, pos: Vector3, color: Color, size := 1.0, secs := 0.35, energy := 2.0) -> void:
	var mi := _shape(parent, _ball(), glow_mat(color, energy), pos)
	mi.scale = Vector3.ONE * 0.35 * size
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * size, secs * 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mi, "scale", Vector3.ZERO, secs * 0.65)
	tw.tween_callback(mi.queue_free)


## A quick four-point star where a shot lands.
static func spark(parent: Node, pos: Vector3, color: Color, size := 1.0) -> void:
	if _unit_box == null:
		var b := BoxMesh.new()
		b.size = Vector3(1, 1, 1)
		_unit_box = b
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos
	root.rotation.z = randf() * TAU
	var m := glow_mat(color, 3.0)
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = _unit_box
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3(2.6, 0.22, 0.22) if i == 0 else Vector3(0.22, 2.6, 0.22)
		root.add_child(mi)
	root.scale = Vector3.ONE * 0.5 * size
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE * size, 0.05)
	tw.tween_property(root, "scale", Vector3.ZERO, 0.11)
	tw.tween_callback(root.queue_free)


## A ring that opens up and is gone (a bubble popping, a shockwave). It faces the camera side (+Z).
static func ring_pop(parent: Node, pos: Vector3, color: Color, size := 1.0, secs := 0.22) -> void:
	if _unit_ring == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.86
		t.outer_radius = 1.0
		t.rings = 16
		t.ring_segments = 4
		_unit_ring = t
	var mi := _shape(parent, _unit_ring, glow_mat(color, 3.0), pos)
	mi.rotation.x = PI * 0.5
	mi.scale = Vector3.ONE * 0.3 * size
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(size, 0.2 * size, size), secs).set_ease(Tween.EASE_OUT)
	tw.tween_callback(mi.queue_free)


## A flak burst: a bright flash inside a few dark smoke balls.
static func flak(parent: Node, pos: Vector3, flash: Color, smoke: Color, size := 1.0) -> void:
	puff(parent, pos, flash, 1.1 * size, 0.16, 3.5)
	for i in 3:
		var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-0.6, 0.6)) * 1.1 * size
		puff(parent, pos + off, smoke, randf_range(0.9, 1.4) * size, randf_range(0.45, 0.7), 0.0)


## A jagged lightning arc between two points. Gone in a blink.
static func arc(parent: Node, a: Vector3, b: Vector3, color: Color, width := 0.16) -> void:
	if _unit_box == null:
		var bm := BoxMesh.new()
		bm.size = Vector3(1, 1, 1)
		_unit_box = bm
	var root := Node3D.new()
	parent.add_child(root)
	var steps := clampi(int(a.distance_to(b) / 2.5), 3, 7)
	var prev := a
	var m := glow_mat(color, 4.0)
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / steps)
		if i < steps:
			p += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.9
		var seg := MeshInstance3D.new()
		seg.mesh = _unit_box
		seg.material_override = m
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(seg)
		var mid := (prev + p) * 0.5
		var d := p - prev
		seg.global_position = mid
		if d.length() > 0.01:
			seg.look_at(p, Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT)
		seg.scale = Vector3(width, width, d.length())
		prev = p
	var tw := root.create_tween()
	tw.tween_interval(0.05)
	tw.tween_property(root, "scale", Vector3.ONE, 0.04)
	tw.tween_callback(root.queue_free)
