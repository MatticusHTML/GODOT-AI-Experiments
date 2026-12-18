class_name Scenery
## Builds everything you can see along a Track: road, guardrails, neon pylons,
## signs, arches, the city and the night sky settings.

const SIGN_WORDS := ["RAMEN", "ARCADE", "24H", "DRIFT", "NEON", "KARAOKE", "TURBO",
	"SUSHI", "HOTEL", "MIDNIGHT", "DAN WAS HERE", "RIBBIT", "BOOST", "VIDEO"]


## Each race has a "theme" (see track_defs.gd). The city is built right here;
## the swamp and space have their own files: world_swamp.gd and world_space.gd.
static func build(track: Track) -> void:
	match track.def.theme:
		"swamp":
			SwampWorld.build(track)
		"space":
			SpaceWorld.build(track)
		"citadel":
			CitadelWorld.build(track)
		_:
			_build_city(track)


## The sky, fog and glow for a race.
static func environment_for(track_def: Dictionary) -> WorldEnvironment:
	match track_def.theme:
		"swamp":
			return SwampWorld.environment()
		"space":
			return SpaceWorld.environment()
		"citadel":
			return CitadelWorld.environment()
		_:
			return environment(track_def.color_b)


static func _build_city(track: Track) -> void:
	var a: Color = track.def.color_a
	var b: Color = track.def.color_b
	_road(track, a, b)
	_guardrails(track, a, b)
	_pylons(track, a, b)
	_signs(track, a, b)
	_arches(track, a, b)
	_gate(track, Track.START_INDEX, "START", a)
	_gate(track, track.finish_index, "FINISH", b)
	_city(track, a, b)


## Black sky, bloom and a little colored fog. Used by the race and the menus.
static func environment(tint: Color) -> WorldEnvironment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = tint.lerp(Color(0.4, 0.4, 0.6), 0.7)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = tint.darkened(0.93)
	env.fog_density = 0.0028
	var node := WorldEnvironment.new()
	node.environment = env
	return node


static func moon() -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, 35, 0)
	light.light_color = Color(0.6, 0.65, 1.0)
	light.light_energy = 0.5
	return light


# --- Road and rails: long ribbons of triangles that follow the centerline -------

static func _ribbon(track: Track, mat: Material, left: Vector2, right: Vector2) -> void:
	# `left` and `right` are the two edges of the ribbon as (sideways meters, height meters).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in track.count():
		var p := track.points[i]
		var r := track.rights[i]
		var v := i * Track.STEP
		st.set_uv(Vector2(0, v))
		st.add_vertex(p + r * left.x + Vector3.UP * left.y)
		st.set_uv(Vector2(1, v))
		st.add_vertex(p + r * right.x + Vector3.UP * right.y)
	for i in track.count() - 1:
		var k := i * 2
		for n in [k, k + 2, k + 1, k + 1, k + 2, k + 3]:
			st.add_index(n)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	track.add_child(mi)


static func _road(track: Track, a: Color, b: Color) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/road.gdshader")
	mat.set_shader_parameter("edge_color", a)
	mat.set_shader_parameter("line_color", b)
	mat.set_shader_parameter("width", track.half_width * 2.0)
	_ribbon(track, mat, Vector2(-track.half_width, 0), Vector2(track.half_width, 0))


static func _guardrails(track: Track, a: Color, b: Color) -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.32, 0.34, 0.42)
	steel.metallic = 0.85
	steel.roughness = 0.3
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hw := track.half_width
	for side: float in [-1.0, 1.0]:
		var neon := CarBuilder.glow_material(a if side < 0 else b, 4.0)
		neon.cull_mode = BaseMaterial3D.CULL_DISABLED
		var x: float = side * hw
		# Two steel rails with a glowing tube along the top.
		_ribbon(track, steel, Vector2(x, 0.25), Vector2(x, 0.5))
		_ribbon(track, steel, Vector2(x, 0.62), Vector2(x, 0.87))
		_ribbon(track, neon, Vector2(x, 0.95), Vector2(x, 1.07))

	var post := BoxMesh.new()
	post.size = Vector3(0.16, 1.0, 0.16)
	post.material = steel
	var spots: Array[Transform3D] = []
	for i in range(0, track.count(), 2):
		for side: float in [-1.0, 1.0]:
			var pos := track.points[i] + track.rights[i] * side * (hw + 0.12) + Vector3.UP * 0.5
			spots.append(Transform3D(Basis(Vector3.UP, track.heading_at(i)), pos))
	_multi(track, post, spots)


static func _multi(track: Track, mesh: Mesh, spots: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	track.add_child(node)
	return node


## Like _multi, but every copy gets its own color. The copies are split into chunks
## of `chunk` (they are made in track order), so the chunks you can't see aren't drawn.
## `see` is how far away a chunk can be before it is skipped, in meters (0 = never skip).
static func _multi_colored(track: Track, mesh: Mesh, spots: Array[Transform3D], colors: Array[Color], cull_margin := 30.0, chunk := 120, see := 0.0) -> void:
	for first in range(0, spots.size(), chunk):
		var count := mini(chunk, spots.size() - first)
		var middle := Vector3.ZERO
		for n in count:
			middle += spots[first + n].origin / count
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = count
		var reach := 0.0
		for n in count:
			var spot := spots[first + n]
			spot.origin -= middle
			reach = maxf(reach, spot.origin.length())
			mm.set_instance_transform(n, spot)
			mm.set_instance_color(n, colors[first + n])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.position = middle
		node.extra_cull_margin = cull_margin  # room for shaders that move things around
		if see > 0.0:
			node.visibility_range_end = see + reach
		track.add_child(node)


# --- Roadside neon ----------------------------------------------------------------

static func _pylons(track: Track, a: Color, b: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.28, 7.0, 0.28)
		mesh.material = CarBuilder.glow_material(a if side < 0 else b, 5.0)
		var spots: Array[Transform3D] = []
		for i in range(5, track.count(), 14):
			var pos := track.points[i] + track.rights[i] * side * (track.half_width + 2.5) + Vector3.UP * 3.0
			spots.append(Transform3D(Basis.IDENTITY, pos))
		_multi(track, mesh, spots)


static func _signs(track: Track, a: Color, b: Color, words: Array = SIGN_WORDS) -> void:
	var font: Font = load("res://assets/fonts/retro.fnt")
	var n := 0
	for i in range(60, track.finish_index - 20, 55):
		var side := 1.0 if n % 2 == 0 else -1.0
		var sign_label := Label3D.new()
		sign_label.text = words[(n * 5 + 3) % words.size()]
		sign_label.font = font
		sign_label.font_size = 48
		sign_label.pixel_size = 0.045
		sign_label.outline_size = 0
		var col := a if n % 3 else b
		sign_label.modulate = Color(col.r * 2.2, col.g * 2.2, col.b * 2.2)
		sign_label.position = track.points[i] + track.rights[i] * side * (track.half_width + 7.0) + Vector3.UP * 8.5
		sign_label.rotation.y = track.heading_at(i) + PI
		track.add_child(sign_label)
		n += 1


static func _arches(track: Track, a: Color, b: Color) -> void:
	var n := 0
	for i in range(Track.START_INDEX + 90, track.finish_index - 40, 120):
		_frame(track, i, CarBuilder.glow_material(a if n % 2 else b, 4.5), 7.5, 0.35)
		n += 1


static func _frame(track: Track, i: int, mat: Material, height: float, thick: float) -> Node3D:
	var root := Node3D.new()
	root.position = track.points[i]
	root.rotation.y = track.heading_at(i)
	var span := track.half_width + 1.2
	CarBuilder._box(root, mat, Vector3(thick, height, thick), Vector3(-span, height / 2, 0))
	CarBuilder._box(root, mat, Vector3(thick, height, thick), Vector3(span, height / 2, 0))
	CarBuilder._box(root, mat, Vector3(span * 2 + thick, thick, thick), Vector3(0, height, 0))
	track.add_child(root)
	return root


static func _gate(track: Track, i: int, text: String, color: Color) -> void:
	var gate := _frame(track, i, CarBuilder.glow_material(color, 6.0), 9.0, 0.6)
	var label := Label3D.new()
	label.text = text
	label.font = load("res://assets/fonts/retro.fnt")
	label.font_size = 48
	label.pixel_size = 0.05
	label.outline_size = 0
	label.modulate = Color(2.5, 2.5, 2.5)
	label.position = Vector3(0, 10.6, 0)
	label.rotation.y = PI
	gate.add_child(label)

	# Checkered line painted across the road
	var white := CarBuilder.glow_material(Color.WHITE, 1.6)
	var tiles := 12
	var tile := track.half_width * 2.0 / tiles
	for col in tiles:
		for row in 2:
			if (col + row) % 2 == 0:
				var x := -track.half_width + (col + 0.5) * tile
				CarBuilder._box(gate, white, Vector3(tile, 0.04, tile), Vector3(x, 0.03, (row - 0.5) * tile))


# --- The city around the track ------------------------------------------------------

static func _city(track: Track, a: Color, b: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(track.def.name)  # same city every time for the same track
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/building.gdshader")
	box.material = mat
	mm.mesh = box

	var spots: Array[Transform3D] = []
	for i in range(0, track.count(), 7):
		for side: float in [-1.0, 1.0]:
			var out := rng.randf_range(45.0, 210.0)
			var pos := track.points[i] + track.rights[i] * side * out
			var w := rng.randf_range(16.0, 34.0)
			if _near_road(track, pos, w * 0.75 + track.half_width + 6.0):
				continue
			var h := rng.randf_range(35.0, 150.0)
			pos.y = h / 2.0 - 10.0
			spots.append(Transform3D(Basis.from_scale(Vector3(w, h, w)), pos))

	mm.instance_count = spots.size()
	var palette := [a, b, Color("ffd166"), Color("7b2cff")]
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		mm.set_instance_color(i, palette[rng.randi() % palette.size()])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	track.add_child(node)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(9000, 9000)
	var grid := ShaderMaterial.new()
	grid.shader = load("res://assets/shaders/grid.gdshader")
	grid.set_shader_parameter("color", b)
	plane.material = grid
	ground.mesh = plane
	ground.position = track.points[track.count() / 2]
	ground.position.y = -10.0
	track.add_child(ground)


static func _near_road(track: Track, pos: Vector3, clearance: float) -> bool:
	for j in range(0, track.count(), 4):
		var p := track.points[j]
		if Vector2(p.x - pos.x, p.z - pos.z).length_squared() < clearance * clearance:
			return true
	return false
