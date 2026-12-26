class_name Effects
extends Node3D
## Everything that flies, burns or fades: bullets, sparks, smoke, wall chunks.
## Moved by hand in _process, so slow motion and pause just work.

var _bits: Array[Dictionary] = []
var _smoke_picture: Texture2D
var _cube := BoxMesh.new()
var _quad := QuadMesh.new()
var _colors := {}


func _ready() -> void:
	_cube.size = Vector3.ONE
	# a soft round blob, used for smoke and flashes
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.98, 0.5)
	t.width = 64
	t.height = 64
	_smoke_picture = t


## A material that shines by itself.
static func glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * energy, c.g * energy, c.b * energy)
	return m


func _process(delta: float) -> void:
	for i in range(_bits.size() - 1, -1, -1):
		var b := _bits[i]
		var n: Node3D = b["node"]
		b["age"] += delta
		var t: float = b["age"] / b["life"]
		if t >= 1.0:
			n.queue_free()
			_bits.remove_at(i)
			continue
		if t < 0.0:
			continue
		n.visible = true
		var v: Vector3 = b["vel"]
		if b["gravity"] > 0.0:
			v.y -= b["gravity"] * delta
			n.position += v * delta
			if n.position.y < b["floor"] and v.y < 0.0:      # bounce once or twice, then lie still
				n.position.y = b["floor"]
				v = Vector3(v.x * 0.5, -v.y * 0.25, v.z * 0.5)
				b["spin"] = (b["spin"] as Vector3) * 0.4
			n.rotation += (b["spin"] as Vector3) * delta
		else:
			v *= maxf(0.0, 1.0 - delta * 2.5)
			n.position += v * delta
		b["vel"] = v
		match b["fade"]:
			"shrink":
				n.scale = b["size"] * (1.0 - smoothstep(0.75, 1.0, t))
			"smoke":
				n.scale = b["size"] * (0.5 + t * 1.3)
				(b["mat"] as StandardMaterial3D).albedo_color.a = b["alpha"] * (1.0 - t) * smoothstep(0.0, 0.08, t)
			"light":
				(n as OmniLight3D).light_energy = b["alpha"] * (1.0 - t)
			"text":
				(n as Label3D).modulate.a = 1.0 - smoothstep(0.6, 1.0, t)


func _add(node: Node3D, at: Vector3, life: float, more := {}) -> Dictionary:
	add_child(node)
	node.position = at
	var b := {"node": node, "age": 0.0, "life": life, "vel": Vector3.ZERO, "gravity": 0.0, "floor": 0.03,
		"spin": Vector3.ZERO, "fade": "none", "size": node.scale, "alpha": 1.0, "mat": null}
	b.merge(more, true)
	if b["age"] < 0.0:
		node.visible = false
	_bits.append(b)
	return b


func _color(c: Color, shine := false) -> Material:
	var key := str(c) + str(shine)
	if not _colors.has(key):
		_colors[key] = glow(c) if shine else House._flat(c)
	return _colors[key]


func _chunk(at: Vector3, size: Vector3, mat: Material, vel: Vector3, life: float, gravity := 11.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _cube
	m.material_override = mat
	m.scale = size
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(m, at, life, {"vel": vel, "gravity": gravity, "fade": "shrink", "size": size, "floor": size.y * 0.5,
		"spin": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))})


func smoke(at: Vector3, size: float, c: Color, life: float, vel := Vector3.ZERO, alpha := 0.5, delay := 0.0, shine := false) -> void:
	var m := MeshInstance3D.new()
	m.mesh = _quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = _smoke_picture
	mat.albedo_color = Color(c.r, c.g, c.b, 0.0)
	mat.render_priority = 5
	if shine:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(m, at, life, {"vel": vel, "fade": "smoke", "size": Vector3.ONE * size, "alpha": alpha, "mat": mat, "age": -delay})


func light(at: Vector3, c: Color, energy: float, reach: float, life: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = reach
	l.light_energy = energy
	_add(l, at, life, {"fade": "light", "alpha": energy})


## A thin streak for one bullet.
func tracer(a: Vector3, b: Vector3, c: Color) -> void:
	var length := a.distance_to(b)
	if length < 0.3:
		return
	var m := MeshInstance3D.new()
	m.mesh = _cube
	m.material_override = _color(c, true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.scale = Vector3(0.022, 0.022, length)
	_add(m, (a + b) / 2.0, 0.06)
	m.look_at_from_position((a + b) / 2.0, b, Vector3.UP)
	m.scale = Vector3(0.022, 0.022, length)


func sparks(at: Vector3, c := Color("ffcf70"), count := 5) -> void:
	for i in count:
		_chunk(at, Vector3.ONE * randf_range(0.03, 0.06), _color(c, true),
			Vector3(randf_range(-2.5, 2.5), randf_range(1, 3.5), randf_range(-2.5, 2.5)), randf_range(0.2, 0.45))


func dust(at: Vector3) -> void:
	smoke(at, 0.35, Color("cfc4b0"), 0.5, Vector3(0, 0.6, 0), 0.4)
	_chunk(at, Vector3.ONE * 0.05, _color(Color("cfc4b0")), Vector3(randf_range(-1, 1), 1.5, randf_range(-1, 1)), 0.5)


func blood(at: Vector3, _team: int) -> void:
	for i in 4:
		_chunk(at, Vector3.ONE * randf_range(0.04, 0.09), _color(Color("a01820")),
			Vector3(randf_range(-1.8, 1.8), randf_range(0.5, 2.5), randf_range(-1.8, 1.8)), randf_range(0.5, 1.2))


func explosion(at: Vector3, size := 1.0) -> void:
	light(at + Vector3(0, 1.4, 0), Color("ffb45e"), 9.0 * size, 9.0 * size, 0.4)
	smoke(at + Vector3(0, 1.1, 0), 4.4 * size, Color("ffd890"), 0.26, Vector3.ZERO, 1.0, 0.0, true)
	for i in 7:
		var d := Vector3(randf_range(-1, 1), randf_range(0.2, 1), randf_range(-1, 1))
		smoke(at + Vector3(0, 1.0, 0) + d * 0.5, randf_range(1.2, 2.1) * size, Color("ff8a35"), randf_range(0.35, 0.65), d * 3.4, 0.95, 0.0, true)
	for i in 9:
		var d := Vector3(randf_range(-1, 1), randf_range(0.1, 0.8), randf_range(-1, 1))
		smoke(at + Vector3(0, 0.6, 0) + d * 0.5, randf_range(1.1, 2.0) * size, Color("6d6a66"), randf_range(1.2, 2.4), d * 2.4, 0.42, 0.08)
	sparks(at + Vector3(0, 0.8, 0), Color("ffc15a"), 14)


## Thermite: a glowing frame eats through both sides of the wall and spits sparks.
func burn(s: WallSection, seconds: float) -> void:
	for side: float in [-1.0, 1.0]:
		for part: Array in [[-0.62, 0.8, 0.1, 1.3], [0.62, 0.8, 0.1, 1.3], [0.0, 1.42, 1.34, 0.1], [0.0, 0.18, 1.34, 0.1]]:
			var m := MeshInstance3D.new()
			m.mesh = _cube
			m.material_override = glow(Color("ffb14a"), 1.6)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var thin := 0.05
			m.scale = Vector3(part[2], part[3], thin) if s.along == Vector3.RIGHT else Vector3(thin, part[3], part[2])
			_add(m, s.spot(side, 0.23, part[0]) + Vector3(0, part[1], 0), seconds, {"size": m.scale})
		light(s.spot(side, 0.6) + Vector3(0, 1.0, 0), Color("ff9a3a"), 5.0, 5.0, seconds * 1.4)
		for i in int(seconds * 26.0):
			var edge := randf_range(-0.65, 0.65)
			var at := s.spot(side, 0.28, edge) + Vector3(0, 1.4 if randf() < 0.5 else randf_range(0.2, 1.4), 0)
			var m := MeshInstance3D.new()
			m.mesh = _cube
			m.material_override = _color(Color("ffd27a"), true)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var size := Vector3.ONE * randf_range(0.04, 0.08)
			m.scale = size
			_add(m, at, randf_range(0.35, 0.7), {"age": -randf() * seconds, "vel": s.normal * side * randf_range(0.6, 2.6) + s.along * randf_range(-1.2, 1.2) + Vector3(0, randf_range(0.2, 2.4), 0),
				"gravity": 9.0, "fade": "shrink", "size": size})
	for i in 7:
		smoke(s.position + Vector3(0, 1.6, 0) + s.along * randf_range(-0.6, 0.6), 0.8, Color("b9b4ad"), 1.3, Vector3(0, 1.2, 0), 0.35, i * seconds / 7.0)


## Pieces of a wall fly into the room.
func wall_chunks(s: WallSection, into: float, paint: Color) -> void:
	for i in 30:
		var at := s.position + s.along * randf_range(-0.9, 0.9) + Vector3(0, randf_range(0.2, 1.5), 0)
		var size := Vector3(randf_range(0.08, 0.32), randf_range(0.06, 0.22), randf_range(0.04, 0.1))
		var vel := s.normal * into * randf_range(1.5, 6.5) + s.along * randf_range(-1.8, 1.8) + Vector3(0, randf_range(0.5, 4.0), 0)
		_chunk(at, size, _color(paint if i % 3 else Color("8a6a48")), vel, randf_range(3.0, 6.0))


func splinters(s: WallSection) -> void:
	for i in 12:
		_chunk(s.position + s.along * randf_range(-0.7, 0.7) + Vector3(0, randf_range(0.4, 1.4), 0),
			Vector3(randf_range(0.2, 0.6), 0.05, 0.1), _color(Color("a9713c")),
			Vector3(randf_range(-2.5, 2.5), randf_range(0.5, 2.5), randf_range(-2.5, 2.5)), randf_range(1.5, 3.0))


func flash_bang(at: Vector3) -> void:
	light(at + Vector3(0, 1.2, 0), Color("eef6ff"), 14.0, 10.0, 0.5)
	smoke(at + Vector3(0, 0.9, 0), 4.5, Color("f4faff"), 0.3, Vector3.ZERO, 1.0, 0.0, true)
	smoke(at + Vector3(0, 0.9, 0), 2.0, Color("ffffff"), 0.6, Vector3.ZERO, 0.8, 0.0, true)
	for i in 4:
		smoke(at + Vector3(0, 0.5, 0), 1.1, Color("d9dde2"), 1.4, Vector3(randf_range(-1.5, 1.5), 0.5, randf_range(-1.5, 1.5)), 0.35)


func text(at: Vector3, words: String, c: Color) -> void:
	var l := Label3D.new()
	l.text = words
	l.font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	l.font_size = 64
	l.pixel_size = 0.009
	l.outline_size = 14
	l.modulate = c
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 9
	l.outline_render_priority = 8
	_add(l, at + Vector3(0, 2.2, 0), 1.3, {"vel": Vector3(0, 1.0, 0), "fade": "text"})
