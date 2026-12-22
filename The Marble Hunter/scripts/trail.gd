class_name Trail
extends Node3D
## The small streak behind a marble while it boosts: a short ribbon plus a few flying bits. Different for every marble.

const LEN := 14                          # how many points long the ribbon is
var points := LEN

var source: Node3D
var strength := 0.0                      # 1 while boosting, fades out after
var width := 0.40
var eye: Camera3D

var _pts: Array[Vector3] = []
var _mesh := ImmediateMesh.new()
var _mi := MeshInstance3D.new()
var _bits := CPUParticles3D.new()
var _t := 0.0


func setup(kind: int, src: Node3D, size := 1.0) -> void:
	source = src
	top_level = true
	var k: Dictionary = MarbleKinds.LIST[kind]
	width = 0.40 * size
	_mi.mesh = _mesh
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ribbon.gdshader")
	m.set_shader_parameter("c1", k["color"])
	m.set_shader_parameter("c2", k["color2"])
	m.set_shader_parameter("style", k["ribbon"])
	_mi.material_override = m
	add_child(_mi)
	_mi.custom_aabb = AABB(Vector3(-300, -60, -300), Vector3(600, 160, 600))
	bits(_bits, k["bit"], k["color"], k["color2"], size)
	_bits.gravity = Vector3(0, k["grav"], 0) * size
	add_child(_bits)


static func bits(p: CPUParticles3D, shape: int, c1: Color, c2: Color, size := 1.0) -> void:
	p.amount = 20
	p.lifetime = 0.75
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.34 * size
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 0.4 * size
	p.initial_velocity_max = 1.7 * size
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	p.scale_amount_min = 0.11 * size
	p.scale_amount_max = 0.24 * size
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(0.2, 1.0))
	c.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, c2)
	g.set_color(1, Color(c1.r, c1.g, c1.b, 0.0))
	g.add_point(0.35, c1.lerp(c2, 0.3))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/trail_bit.gdshader")
	m.set_shader_parameter("shape", shape)
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func clear() -> void:
	_pts.clear()


func _process(delta: float) -> void:
	if source == null or not is_instance_valid(source):
		return
	var p := source.global_position
	_bits.global_position = p
	_bits.emitting = strength > 0.35
	_t += delta
	if _t > 0.016:
		_t = 0.0
		_pts.push_front(p)
		if _pts.size() > points:
			_pts.resize(points)
	_mesh.clear_surfaces()
	var cam := eye if eye != null else get_viewport().get_camera_3d()
	if strength < 0.02 or _pts.size() < 3 or cam == null:
		return
	var eyep := cam.global_position
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _pts.size():
		var a := p if i == 0 else _pts[i]
		var b := _pts[mini(i + 1, _pts.size() - 1)]
		var o := _pts[maxi(i - 1, 0)]
		var side := (b - o).cross(eyep - a)
		side = side.normalized() if side.length() > 0.0001 else Vector3.UP
		var f := float(i) / (_pts.size() - 1)
		var w := width * (1.0 - f * 0.75)
		for s in [0.0, 1.0]:
			_mesh.surface_set_color(Color(1, 1, 1, strength))
			_mesh.surface_set_uv(Vector2(s, f))
			_mesh.surface_add_vertex(a + side * w * (s * 2.0 - 1.0))
	_mesh.surface_end()
