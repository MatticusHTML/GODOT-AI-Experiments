## Builds the spooky basement around the board: walls, columns, torches, banners, window, fog.
class_name Castle
extends Node3D

const HALF := 15.0
const WALL_HEIGHT := 13.0

var flames: Array[Dictionary] = []
var _t := 0.0
var _env: Environment
var _shadow_torches: Array[OmniLight3D] = []


func set_fancy(on: bool) -> void:
	_env.volumetric_fog_enabled = on
	_env.ssao_enabled = on
	for light in _shadow_torches:
		light.shadow_enabled = on


static func texture(tex_name: String) -> Texture2D:
	var path := "res://assets/textures/%s.jpg" % tex_name
	return load(path) if ResourceLoader.exists(path) else null


static func stone(tex_name: String, tint: Color, scale_: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture(tex_name)
	m.albedo_color = tint
	m.roughness = 0.95
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale_
	return m


func _ready() -> void:
	var wall_mat := stone("stone_wall", Color(0.75, 0.75, 0.8), 0.22)
	var floor_mat := stone("stone_floor", Color(0.7, 0.68, 0.68), 0.2)
	var column_mat := stone("stone_wall", Color(0.6, 0.6, 0.66), 0.4)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.07, 0.07, 0.08)
	iron.metallic = 0.8
	iron.roughness = 0.5

	_environment()
	_box(Vector3(HALF * 2, 1, HALF * 2), Vector3(0, -1.0, 0), floor_mat, true)
	_box(Vector3(HALF * 2, 1, HALF * 2), Vector3(0, WALL_HEIGHT, 0), wall_mat)
	for side in [-1.0, 1.0]:
		_box(Vector3(1, WALL_HEIGHT + 1, HALF * 2), Vector3(side * HALF, WALL_HEIGHT / 2 - 0.5, 0), wall_mat)
		_box(Vector3(HALF * 2, WALL_HEIGHT + 1, 1), Vector3(0, WALL_HEIGHT / 2 - 0.5, side * HALF), wall_mat)

	# Two rows of columns down the sides, each with a torch, joined by arches.
	for side in [-1.0, 1.0]:
		var zs := [-10.5, -3.5, 3.5, 10.5]
		for z: float in zs:
			var x: float = side * 10.0
			_cylinder(0.75, WALL_HEIGHT, Vector3(x, WALL_HEIGHT / 2 - 0.5, z), column_mat)
			_box(Vector3(2.1, 0.6, 2.1), Vector3(x, -0.2, z), column_mat)
			_box(Vector3(2.0, 0.7, 2.0), Vector3(x, 8.6, z), column_mat)
			_torch(Vector3(x - side * 1.05, 3.4, z), iron, absf(z) < 5.0)
		for i in 3:
			_arch(Vector3(side * 10.0, 8.9, -7.0 + i * 7.0), 3.5, column_mat)

	# Heavy beams across the ceiling.
	for z: float in [-10.5, -3.5, 3.5, 10.5]:
		_box(Vector3(HALF * 2, 0.9, 0.8), Vector3(0, WALL_HEIGHT - 0.9, z), column_mat)

	# Raised platform under the board.
	_box(Vector3(12.6, 0.25, 12.6), Vector3(0, -0.375, 0), column_mat, true)
	_box(Vector3(11.2, 0.25, 11.2), Vector3(0, -0.2, 0), column_mat, true)

	# Braziers on the four corners of the platform.
	for x in [-5.35, 5.35]:
		for z in [-5.35, 5.35]:
			_brazier(Vector3(x, -0.08, z), iron)

	# Banners: each army hangs its colors behind its own side.
	_banner("banner_white", Vector3(-4.6, 6.0, HALF - 0.56), PI)
	_banner("banner_white", Vector3(4.6, 6.0, HALF - 0.56), PI)
	_banner("banner_black", Vector3(-4.6, 6.0, -HALF + 0.56), 0.0)
	_banner("banner_black", Vector3(4.6, 6.0, -HALF + 0.56), 0.0)
	_window(Vector3(0, 7.4, -HALF + 0.55), 0.0)
	_window(Vector3(0, 7.4, HALF - 0.55), PI)

	_chains(iron)
	_rubble(column_mat)
	_dust()


func _environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.008, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.34, 0.5)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.06
	env.ssao_enabled = true
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color(0.55, 0.55, 0.68)
	env.volumetric_fog_length = 40.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Cold moonlight from above.
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-62, 28, 0)
	moon.light_color = Color(0.62, 0.7, 1.0)
	moon.light_energy = 0.75
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 35.0
	add_child(moon)

	# Soft pool of light on the board so the pieces stay easy to read.
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 11.5, 0)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	spot.spot_range = 16.0
	spot.spot_angle = 36.0
	spot.light_color = Color(1.0, 0.88, 0.7)
	spot.light_energy = 3.2
	spot.light_volumetric_fog_energy = 0.5
	add_child(spot)


func _box(size: Vector3, pos: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		mi.add_child(body)
	return mi


func _cylinder(radius: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = h
	mesh.radial_segments = 24
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _arch(center: Vector3, radius: float, mat: Material) -> void:
	var steps := 9
	for i in steps:
		var a := PI * (i + 0.5) / steps
		var block := _box(Vector3(1.3, 0.7, PI * radius / steps + 0.08), center + Vector3(0, sin(a) * radius * 0.75, cos(a) * radius), mat)
		block.rotation.x = -atan2(cos(a) * 0.75, sin(a))


func _fire(pos: Vector3, size: float, energy: float, shadows: bool) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 28
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12 * size
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 1.6, 0)
	p.initial_velocity_min = 0.25 * size
	p.initial_velocity_max = 0.7 * size
	p.scale_amount_min = 0.6 * size
	p.scale_amount_max = 1.2 * size
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.75, 0.25, 0.9))
	ramp.set_color(1, Color(0.9, 0.12, 0.0, 0.0))
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.28, 0.28)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_dot()
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)

	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 0.35, 0)
	light.light_color = Color(1.0, 0.55, 0.2)
	light.omni_range = 9.0
	light.light_energy = energy
	light.shadow_enabled = shadows
	if shadows:
		_shadow_torches.append(light)
	add_child(light)
	flames.append({"light": light, "energy": energy, "phase": randf() * 100.0})


## A round blob that fades out at the edges, used for flames and dust.
static func soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t


func _torch(pos: Vector3, iron: Material, shadows: bool) -> void:
	var stick := _cylinder(0.07, 0.8, pos, iron)
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cup := _cylinder(0.19, 0.25, pos + Vector3(0, 0.48, 0), iron)
	cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire(pos + Vector3(0, 0.75, 0), 1.0, 2.6, shadows)


func _brazier(pos: Vector3, iron: Material) -> void:
	_cylinder(0.08, 1.2, pos + Vector3(0, 0.6, 0), iron)
	var bowl := _cylinder(0.42, 0.32, pos + Vector3(0, 1.3, 0), iron)
	bowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire(pos + Vector3(0, 1.6, 0), 1.35, 1.7, false)


func _banner(tex_name: String, pos: Vector3, yaw: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(3.0, 4.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture(tex_name)
	m.roughness = 1.0
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission = Color.WHITE
	m.emission_energy_multiplier = 0.25
	quad.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.position = pos
	mi.rotation.y = yaw
	add_child(mi)


func _window(pos: Vector3, yaw: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(3.6, 5.4)
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture("stained_glass")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.25, 1.25, 1.35)
	quad.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.position = pos
	mi.rotation.y = yaw
	add_child(mi)

	var beam := SpotLight3D.new()
	var inward := Vector3(0, 0, 1).rotated(Vector3.UP, yaw)
	beam.position = pos + inward * 0.4
	add_child(beam)
	beam.look_at(Vector3(0, 0, 0) + inward * -5.0)
	beam.light_color = Color(0.45, 0.65, 1.0)
	beam.light_energy = 5.0
	beam.spot_range = 22.0
	beam.spot_angle = 17.0
	beam.light_volumetric_fog_energy = 4.0


func _chains(iron: Material) -> void:
	var link := TorusMesh.new()
	link.inner_radius = 0.09
	link.outer_radius = 0.15
	link.rings = 12
	link.ring_segments = 6
	for spot: Vector3 in [Vector3(-7, 0, -6), Vector3(7.2, 0, 5), Vector3(-6.5, 0, 9), Vector3(6.8, 0, -10)]:
		var count := 14 + int(absf(spot.x))
		for i in count:
			var mi := MeshInstance3D.new()
			mi.mesh = link
			mi.material_override = iron
			mi.position = Vector3(spot.x, WALL_HEIGHT - 0.6 - i * 0.22, spot.z)
			mi.rotation = Vector3(PI / 2, (i % 2) * PI / 2, 0)
			mi.scale = Vector3(1, 1, 1.4)
			add_child(mi)


func _rubble(mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for pile: Vector3 in [Vector3(-12.6, -0.5, -12.4), Vector3(12.4, -0.5, 12.2), Vector3(12.8, -0.5, -12.6), Vector3(-12.2, -0.5, 12.7), Vector3(-13, -0.5, 0.5)]:
		for i in 16:
			var size := Vector3(rng.randf_range(0.3, 1.3), rng.randf_range(0.25, 0.8), rng.randf_range(0.3, 1.2))
			var b := _box(size, pile + Vector3(rng.randf_range(-1.8, 1.8), size.y * 0.4 + rng.randf() * 0.8, rng.randf_range(-1.8, 1.8)), mat)
			b.rotation = Vector3(rng.randf() * 0.7, rng.randf() * TAU, rng.randf() * 0.7)


func _dust() -> void:
	var p := CPUParticles3D.new()
	p.position = Vector3(0, 3.5, 0)
	p.amount = 160
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(8, 3.5, 8)
	p.gravity = Vector3(0, -0.015, 0)
	p.initial_velocity_min = 0.03
	p.initial_velocity_max = 0.12
	p.spread = 180.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.9, 0.7, 0))
	ramp.add_point(0.5, Color(1, 0.9, 0.7, 0.35))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 0.9, 0.7, 0))
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.045, 0.045)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_dot()
	quad.material = m
	p.mesh = quad
	add_child(p)


func _process(delta: float) -> void:
	_t += delta
	for f in flames:
		var ph: float = f.phase + _t
		var flicker := sin(ph * 7.3) * 0.12 + sin(ph * 13.1) * 0.08 + sin(ph * 2.9) * 0.12
		f.light.light_energy = f.energy * (1.0 + flicker)
