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
