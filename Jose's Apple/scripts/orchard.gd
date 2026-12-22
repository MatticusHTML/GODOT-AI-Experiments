@tool
extends Node3D
## Puts the orchard together: the big tree, its leaves and apples, the grass, and a few trees behind.
## It also runs in the editor, so the tree shows up in the 3D view without pressing Play.
## In the game: Space or a click shakes the tree. Drag to look around, wheel to zoom.

const APPLE_SCALE := 1.22
const APPLE_RADIUS := 0.057 * APPLE_SCALE
const BODY_DROP := 0.105 * APPLE_SCALE  ## how far the middle of an apple hangs below its twig

@export_range(0.1, 5.0) var seconds_between_drops := 0.7
@export var apples_on_the_grass := 26
@export_range(0.0, 3.0) var wind := 1.0

## Set in the sculptable scene. The tree, sign and apples then stand on this land, whatever shape it gets.
@export var land: Terrain3D

var lift := 0.0   ## how far the land has raised or lowered the whole tree
var apples: Array[Dictionary] = []   # every apple on the tree: node, home, phase, state
var time := 0.0
var shake := 0.0
var auto_drop := true
var _next_drop := 1.0
var _meshes: Array[Mesh] = []
var _skin: ShaderMaterial
var _stem: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
var _puff_mesh: Mesh
var _leaf_mat: ShaderMaterial
var _noise: NoiseTexture2D


func _ready() -> void:
	_rng.seed = 4
	for c in get_children():
		if c.has_meta("built"):
			c.free()
	_noise = NoiseTexture2D.new()
	_noise.seamless = true
	_noise.width = 512
	_noise.height = 512
	var fast := FastNoiseLite.new()
	fast.frequency = 0.012
	fast.fractal_octaves = 5
	_noise.noise = fast
	if not Engine.is_editor_hint():
		await _noise.changed
	if land:
		_paint_sky()
		land.data.maps_edited.connect(_land_edited)
	else:
		_build_ground()
	_build_tree(Vector3.ZERO, 0.0, 1.0, false)
	var others: Array = [] if land else [[-7.5, -6.5, 1.0, 1.05], [-1.8, -10.5, 2.4, 1.0], [5.2, -8.2, 4.1, 1.1], [10.5, -5.0, 0.4, 1.0], [-12.5, -13.0, 3.3, 1.1], [2.0, -17.0, 5.0, 1.15], [9.5, -15.5, 1.9, 1.1], [-5.0, -18.0, 0.2, 1.1], [16.5, -11.5, 2.9, 1.1],
			[-10.5, 1.5, 2.2, 1.0], [11.5, 3.5, 3.7, 1.05], [-7.0, 9.5, 1.2, 1.0], [6.5, 10.0, 5.4, 1.05], [0.0, 13.5, 0.9, 1.0]]
	for spot: Array in others:
		_build_tree(Vector3(spot[0], ground_height(spot[0], spot[1]), spot[1]), spot[2], spot[3], true)
	_seat()
	_build_apples()
	_paint_sign()


# ---------------------------------------------------------------- building

func ground_height(x: float, z: float) -> float:
	if land:
		# get_height only knows the grid points, so blend the four around this spot. The last part keeps
		# the answer from ever being below the real surface, whichever way that square is folded.
		var s := land.vertex_spacing
		var x0 := floorf(x / s) * s
		var z0 := floorf(z / s) * s
		var fx := (x - x0) / s
		var fz := (z - z0) / s
		var a := _land_point(x0, z0)
		var b := _land_point(x0 + s, z0)
		var c := _land_point(x0, z0 + s)
		var d := _land_point(x0 + s, z0 + s)
		var edge := minf(minf(fx, 1.0 - fx), minf(fz, 1.0 - fz))
		return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz) + absf(a + d - b - c) * minf(edge, 0.25)
	var r2 := x * x + z * z
	var r := sqrt(r2)
	var roll := 0.16 * sin(x * 0.33 + 1.0) * cos(z * 0.27) + 0.07 * sin(x * 0.9 + z * 0.6)
	return 0.13 * exp(-r2 / 2.2) + roll * smoothstep(1.0, 6.0, r) + 0.0004 * pow(maxf(r - 20.0, 0.0), 2.0)


func _land_point(x: float, z: float) -> float:
	var h := land.data.get_height(Vector3(x + 0.001, 0, z + 0.001))
	return 0.0 if is_nan(h) else h   # outside the land, or a hole


func _own(n: Node) -> void:
	n.set_meta("built", true)
	add_child(n)


func _mesh(file: String) -> Mesh:
	var scene: Node = (load("res://assets/models/%s.glb" % file) as PackedScene).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = (found[0] as MeshInstance3D).mesh if found else (scene as MeshInstance3D).mesh
	scene.free()
	return m


func _shader(file: String, textures := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % file)
	for key: String in textures:
		m.set_shader_parameter(key, load("res://assets/textures/%s.png" % textures[key]))
	return m


func _many(mesh: Mesh, material: Material, file: String, limit := -1) -> MultiMeshInstance3D:
	var data := FileAccess.get_file_as_bytes("res://assets/data/" + file).to_float32_array()
	var count := data.size() / 16
	if limit > 0 and limit < count:
		count = limit
		data = data.slice(0, count * 16)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.buffer = data
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	return node


func _build_ground() -> void:
	var g := MeshInstance3D.new()
	g.name = "Ground"
	g.mesh = _mesh("ground")
	var m := _shader("ground")
	m.set_shader_parameter("noise_tex", _noise)
	g.material_override = m
	_own(g)
	if not Engine.is_editor_hint():
		g.create_trimesh_collision()
		(g.get_child(0) as StaticBody3D).physics_material_override = _surface(0.9, 0.1)
	var grass := _many(_mesh("grass"), _shader("grass"), "grass.bin")
	grass.name = "Grass"
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_own(grass)
	var fm := _shader("grass")
	fm.set_shader_parameter("flower", true)
	var daisies := _many(_mesh("daisy"), fm, "daisies.bin")
	daisies.name = "Daisies"
	_own(daisies)
	_paint_sky()


func _paint_sky() -> void:
	var env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env and env.environment.sky:
		(env.environment.sky.sky_material as ShaderMaterial).set_shader_parameter("noise_tex", _noise)


func _surface(friction: float, bounce: float) -> PhysicsMaterial:
	var p := PhysicsMaterial.new()
	p.friction = friction
	p.bounce = bounce
	return p


func _build_tree(at: Vector3, turn: float, size: float, background: bool) -> void:
	var tree := Node3D.new()
	tree.name = "BackTree" if background else "AppleTree"
	tree.position = at
	tree.rotation.y = turn
	tree.scale = Vector3.ONE * size
	_own(tree)
	var wood := MeshInstance3D.new()
	wood.name = "Wood"
	wood.mesh = _mesh("tree_wood")
	wood.material_override = _shader("bark", {"albedo_tex": "bark_color", "normal_tex": "bark_normal", "rough_tex": "bark_rough"})
	tree.add_child(wood)
	if _leaf_mat == null:
		_leaf_mat = _shader("leaf", {"albedo_tex": "leaf_color", "normal_tex": "leaf_normal"})
	var lm := _leaf_mat
	if background:
		lm = _leaf_mat.duplicate()
		lm.set_shader_parameter("leaf_scale", 1.45)
	var leaves := _many(_mesh("leaf_far" if background else "leaf"), lm, "leaves.bin", 5200 if background else -1)
	leaves.name = "Leaves"
	tree.add_child(leaves)
	if background:
		wood.lod_bias = 0.3
		var spots := FileAccess.get_file_as_bytes("res://assets/data/apples.bin").to_float32_array()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh("apple_far")
		mm.instance_count = spots.size() / 3
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 1.25), Vector3(spots[i * 3], spots[i * 3 + 1], spots[i * 3 + 2])))
		var dots := MultiMeshInstance3D.new()
		dots.multimesh = mm
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(0.72, 0.07, 0.06)
		red.roughness = 0.35
		dots.material_override = red
		tree.add_child(dots)
	elif not Engine.is_editor_hint():
		var body := StaticBody3D.new()
		body.physics_material_override = _surface(0.7, 0.25)
		var shape := CollisionShape3D.new()
		shape.shape = _mesh("tree_collision").create_trimesh_shape()
		body.add_child(shape)
		tree.add_child(body)


func _build_apples() -> void:
	for i in 3:
		_meshes.append(_mesh("apple_%d" % (i + 1)))
	_skin = _shader("apple", {"albedo_tex": "apple_color"})
	_stem = StandardMaterial3D.new()
	_stem.albedo_color = Color(0.30, 0.19, 0.09)
	_stem.roughness = 0.85
	var spots := FileAccess.get_file_as_bytes("res://assets/data/apples.bin").to_float32_array()
	for i in spots.size() / 3:
		var a := {"home": Vector3(spots[i * 3], spots[i * 3 + 1], spots[i * 3 + 2]), "phase": _rng.randf() * TAU,
				"turn": _rng.randf() * TAU, "size": _rng.randf_range(0.88, 1.12), "grow": 1.0, "regrow": 0.0, "on": true}
		a.node = _apple_mesh(a.size)
		a.node.name = "Apple%d" % i
		_own(a.node)
		apples.append(a)
	_place_apples()
	if Engine.is_editor_hint():
		return
	for i in apples_on_the_grass:
		var ang := _rng.randf() * TAU
		var r := sqrt(_rng.randf_range(0.12, 1.0)) * 2.3
		var p := Vector3(cos(ang) * r, 0, sin(ang) * r)
		p.y = ground_height(p.x, p.z) + 0.09
		var b := _loose_apple(Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf() * TAU, _rng.randf_range(-1.6, 1.6))), p), _rng.randf_range(0.88, 1.12), _apple_mesh(1.0))
		b.sleeping = false


func _apple_mesh(size: float) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = _meshes[_rng.randi() % 3]
	n.set_surface_override_material(0, _skin)
	n.set_surface_override_material(1, _stem)
	n.scale = Vector3.ONE * size * APPLE_SCALE
	var warm := _rng.randf()
	n.set_instance_shader_parameter("tint", Vector3(1.0, lerpf(0.85, 1.35, warm), lerpf(0.9, 1.1, _rng.randf())))
	n.set_instance_shader_parameter("turn", _rng.randf())
	return n


# ---------------------------------------------------------------- living

func sway(p: Vector3) -> Vector3:
	var w := smoothstep(0.7, 3.8, p.y) + 0.35 * smoothstep(0.5, 1.8, Vector2(p.x, p.z).length()) * smoothstep(0.7, 1.3, p.y)
	var t := time
	var a := sin(t * 1.15 + p.x * 0.7 + p.z * 0.4) * 0.6 + sin(t * 2.4 + p.y * 1.4 + p.z * 1.1) * 0.35
	var b := sin(t * 0.95 + p.z * 0.8 + 1.7) * 0.5 + sin(t * 2.9 + p.x * 1.3) * 0.3
	var o := Vector3(a, -0.25 * absf(a), b * 0.7) * 0.034 * wind * w
	return o + Vector3(sin(t * 31.0 + p.y * 2.0), sin(t * 37.0 + p.x * 3.0) * 0.5, cos(t * 29.0 + p.z * 2.0)) * 0.022 * shake * w


func _place_apples() -> void:
	for a in apples:
		if not a.on:
			continue
		var swing := Vector3(sin(time * 2.3 + a.phase) * 0.09 * wind + sin(time * 24.0 + a.phase) * 0.22 * shake, a.turn, cos(time * 1.9 + a.phase * 1.7) * 0.08 * wind)
		a.node.transform = Transform3D(Basis.from_euler(swing).scaled(Vector3.ONE * a.size * APPLE_SCALE * a.grow), a.home + sway(a.home) + Vector3(0, lift, 0))


func _process(delta: float) -> void:
	time += delta
	shake = move_toward(shake, 0.0, delta * 1.1)
	RenderingServer.global_shader_parameter_set("wind_time", time)
	RenderingServer.global_shader_parameter_set("wind_gust", wind)
	RenderingServer.global_shader_parameter_set("tree_shake", shake)
	if apples.is_empty():
		return
	_place_apples()
	if Engine.is_editor_hint():
		return
	for a in apples:
		if a.regrow > 0.0:   # a new apple slowly grows where the old one was
			a.regrow -= delta
			if a.regrow <= 0.0:
				a.node = _apple_mesh(a.size)
				_own(a.node)
				a.grow = 0.02
				a.on = true
		elif a.grow < 1.0:
			a.grow = minf(1.0, a.grow + delta / 14.0)
	if auto_drop:
		_next_drop -= delta
		if _next_drop <= 0.0:
			_next_drop = seconds_between_drops * _rng.randf_range(0.5, 1.6)
			drop_random()


func drop_random() -> void:
	var ripe := range(apples.size()).filter(func(i: int) -> bool: return apples[i].on and apples[i].grow >= 1.0)
	if ripe:
		drop(ripe[_rng.randi() % ripe.size()])


## Lets go of one apple. It becomes a real physics object that bounces off branches and rolls away.
func drop(i: int) -> RigidBody3D:
	var a := apples[i]
	if not a.on:
		return null
	a.on = false
	a.regrow = _rng.randf_range(12.0, 20.0)
	var n: MeshInstance3D = a.node
	var basis_now := n.transform.basis.orthonormalized()
	var middle: Vector3 = n.position - basis_now.y * BODY_DROP * a.size
	n.remove_meta("built")
	remove_child(n)
	var b := _loose_apple(Transform3D(basis_now, middle), a.size, n)
	b.linear_velocity = Vector3(_rng.randf_range(-0.25, 0.25), 0, _rng.randf_range(-0.25, 0.25))
	b.angular_velocity = Vector3(_rng.randf_range(-3, 3), _rng.randf_range(-1, 1), _rng.randf_range(-3, 3))
	_leaf_puff(a.home + Vector3(0, lift, 0), 3)
	return b


func _loose_apple(where: Transform3D, size: float, mesh: MeshInstance3D) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = 0.2
	b.physics_material_override = _surface(0.8, 0.12)
	b.angular_damp = 2.2
	b.linear_damp = 0.12
	b.continuous_cd = true
	b.contact_monitor = true
	b.max_contacts_reported = 2
	var c := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = APPLE_RADIUS * size * 0.94
	c.shape = s
	b.add_child(c)
	mesh.transform = Transform3D(Basis().scaled(Vector3.ONE * size * APPLE_SCALE), Vector3(0, BODY_DROP * size, 0))
	b.add_child(mesh)
	b.transform = where
	_own(b)
	b.body_entered.connect(_bump.bind(b))
	# after a while on the grass it shrinks away, so the pile never grows forever
	var tw := b.create_tween()
	tw.tween_interval(_rng.randf_range(26.0, 40.0))
	tw.tween_property(mesh, "scale", Vector3.ONE * 0.01, 1.2)
	tw.tween_callback(b.queue_free)
	return b


func _bump(_other: Node, b: RigidBody3D) -> void:
	if b.linear_velocity.length() > 1.4 and b.position.y > lift + 0.9:
		_leaf_puff(b.position, 2)


## A few loose leaves that flutter down.
func _leaf_puff(at: Vector3, count: int) -> void:
	if _puff_mesh == null:
		_puff_mesh = _mesh("leaf")
	for k in count:
		var l := MeshInstance3D.new()
		l.mesh = _puff_mesh
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/textures/leaf_color.png")
		m.albedo_color = Color(1.25, 1.12, 0.6).lerp(Color(1, 1, 1), _rng.randf())
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.backlight_enabled = true
		m.backlight = Color(0.25, 0.3, 0.05)
		l.material_override = m
		l.scale = Vector3.ONE * _rng.randf_range(0.09, 0.13)
		_own(l)
		var p := at + Vector3(_rng.randf_range(-0.1, 0.1), _rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.1, 0.1))
		var ph := _rng.randf() * TAU
		var fall := _rng.randf_range(0.45, 0.75)
		var rock := _rng.randf_range(2.4, 3.6)
		var life := (p.y - ground_height(p.x, p.z) - 0.06) / fall
		var size := l.scale.x
		var tw := l.create_tween()
		tw.tween_method(func(t: float) -> void:
			var s := sin(t * rock + ph)
			l.transform = Transform3D(Basis.from_euler(Vector3(1.4 + 0.7 * s, ph + t * 0.8, 0.6 * cos(t * rock + ph))).scaled(Vector3.ONE * size),
				p + Vector3((s - sin(ph)) * 0.16 + t * 0.08 * wind, -fall * t - 0.05 * absf(s), cos(t * rock * 0.6 + ph) * 0.08)), 0.0, life, life)
		tw.tween_interval(6.0)
		tw.tween_callback(l.queue_free)


func shake_tree(how_many := 9) -> void:
	shake = 1.0
	for i in how_many:
		get_tree().create_timer(_rng.randf_range(0.05, 0.9)).timeout.connect(drop_random)


func _paint_sign() -> void:
	var sign_mesh := get_node_or_null("Sign") as Node3D
	if sign_mesh == null:
		return
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = load("res://assets/textures/plank_color.png")
	wood.normal_enabled = true
	wood.normal_texture = load("res://assets/textures/plank_normal.png")
	wood.roughness = 0.85
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.55, 0.05, 0.04)
	paint.roughness = 0.45
	for m: MeshInstance3D in sign_mesh.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			m.set_surface_override_material(i, paint if mat and mat.resource_name.begins_with("paint") else wood)


# ---------------------------------------------------------------- standing on the sculpted land

## Moves the tree and the sign to the height of the land under them.
func _seat() -> void:
	if land == null:
		return
	lift = ground_height(0, 0) - 0.13
	get_node("AppleTree").position.y = lift
	var post := get_node_or_null("Sign") as Node3D
	if post:
		post.position.y = ground_height(post.position.x, post.position.z) - 0.02


func _land_edited(_area: AABB) -> void:
	_seat()
