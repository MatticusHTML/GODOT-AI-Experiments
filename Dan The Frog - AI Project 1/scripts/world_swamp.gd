class_name SwampWorld
## The look of race 2, "Ribbit Bayou": a boardwalk through a glowing swamp at night.
## Giant mushrooms, lily pads, reeds, fireflies, mangrove arches and a big green moon.

const LIME := Color("9dff2e")
const MAGENTA := Color("ff2bd6")
const TEAL := Color("18f0c0")
const PURPLE := Color("a24dff")
const ORANGE := Color("ff8a1f")
const WATER_LEVEL := -1.3
const SIGNS := ["RIBBIT", "NO GATORS", "FLY BUFFET", "HOP ON", "BOG 24H", "SLOW: FROGS",
	"DAN WAS HERE", "CROAK", "MUD SPA", "SWAMP THINGS", "TADPOLE XING"]


static func environment() -> WorldEnvironment:
	var node := Scenery.environment(TEAL)
	var env := node.environment
	env.background_color = Color(0.0, 0.018, 0.02)
	env.ambient_light_color = Color(0.3, 0.6, 0.55)
	env.fog_light_color = Color(0.012, 0.075, 0.068)
	env.fog_density = 0.0058
	env.glow_intensity = 1.0
	return node


static func build(track: Track) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2222  # same swamp every time
	_boardwalk(track)
	_rails(track)
	_water(track)
	_mushrooms(track, rng)
	_lily_pads(track, rng)
	_reeds(track, rng)
	_fireflies(track, rng)
	_mangrove_arches(track)
	_frog_statues(track)
	_moon(track)
	Scenery._signs(track, LIME, MAGENTA, SIGNS)
	Scenery._gate(track, Track.START_INDEX, "START", LIME)
	Scenery._gate(track, track.finish_index, "FINISH", MAGENTA)


static func _shader(path: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/%s.gdshader" % path)
	return mat


static func _boardwalk(track: Track) -> void:
	var mat := _shader("boardwalk")
	mat.set_shader_parameter("edge_color", LIME)
	mat.set_shader_parameter("line_color", MAGENTA)
	mat.set_shader_parameter("width", track.half_width * 2.0)
	Scenery._ribbon(track, mat, Vector2(-track.half_width, 0), Vector2(track.half_width, 0))

	# Stilts holding the boardwalk up out of the water
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.09, 0.06, 0.04)
	var stilt := CylinderMesh.new()
	stilt.top_radius = 0.35
	stilt.bottom_radius = 0.45
	stilt.height = 1.0
	stilt.radial_segments = 6
	stilt.material = wood
	var spots: Array[Transform3D] = []
	for i in range(0, track.count(), 6):
		for side: float in [-1.0, 1.0]:
			var p := track.points[i] + track.rights[i] * side * (track.half_width - 0.8)
			var tall := p.y - (WATER_LEVEL - 1.0)
			var basis := Basis.from_scale(Vector3(1, tall, 1))
			spots.append(Transform3D(basis, Vector3(p.x, p.y - tall / 2.0 - 0.05, p.z)))
	Scenery._multi(track, stilt, spots)


## Wooden posts strung with two glowing ropes on each side.
static func _rails(track: Track) -> void:
	var hw := track.half_width
	for side: float in [-1.0, 1.0]:
		var rope := CarBuilder.glow_material(LIME if side < 0 else MAGENTA, 4.0)
		rope.cull_mode = BaseMaterial3D.CULL_DISABLED
		Scenery._ribbon(track, rope, Vector2(side * hw, 0.5), Vector2(side * hw, 0.66))
		Scenery._ribbon(track, rope, Vector2(side * hw, 0.95), Vector2(side * hw, 1.13))
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.2, 0.13, 0.07)
	var post := CylinderMesh.new()
	post.top_radius = 0.16
	post.bottom_radius = 0.2
	post.height = 1.5
	post.radial_segments = 6
	post.material = wood
	var lamp := SphereMesh.new()
	lamp.radius = 0.24
	lamp.height = 0.48
	lamp.material = CarBuilder.glow_material(TEAL, 5.0)
	var posts: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	for i in range(0, track.count(), 4):
		for side: float in [-1.0, 1.0]:
			var p := track.points[i] + track.rights[i] * side * (hw + 0.2)
			posts.append(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.75))
			if i % 12 == 0:
				lamps.append(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.7))
	Scenery._multi(track, post, posts)
	Scenery._multi(track, lamp, lamps)


static func _water(track: Track) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(9000, 9000)
	plane.material = _shader("swamp_water")
	mi.mesh = plane
	mi.position = track.points[track.count() / 2]
	mi.position.y = WATER_LEVEL
	track.add_child(mi)


## A random spot beside the road that is not on top of another part of the road.
## Returns Vector3.INF if this try landed too close to the track.
static func _beside(track: Track, rng: RandomNumberGenerator, i: int, nearest: float, furthest: float, room: float) -> Vector3:
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var p := track.points[i] + track.rights[i] * side * (track.half_width + rng.randf_range(nearest, furthest))
	if Scenery._near_road(track, p, track.half_width + room):
		return Vector3.INF
	p.y = WATER_LEVEL
	return p


static func _mushrooms(track: Track, rng: RandomNumberGenerator) -> void:
	var stem := CylinderMesh.new()
	stem.top_radius = 0.16
	stem.bottom_radius = 0.24
	stem.height = 1.0
	stem.radial_segments = 8
	stem.material = _shader("glow_instance")
	var cap := SphereMesh.new()
	cap.radius = 1.0
	cap.height = 1.0
	cap.is_hemisphere = true
	cap.radial_segments = 20
	cap.rings = 8
	cap.material = _shader("mushroom_cap")
	var stems: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	var stem_colors: Array[Color] = []
	var cap_colors: Array[Color] = []
	var palette := [MAGENTA, TEAL, PURPLE, ORANGE, LIME]
	for i in range(0, track.count(), 3):
		var h := rng.randf_range(5.0, 30.0)
		var r := h * rng.randf_range(0.38, 0.6)
		var p := _beside(track, rng, i, 5.0 + r, 95.0, r + 1.5)
		if not p.is_finite():
			continue
		stems.append(Transform3D(Basis.from_scale(Vector3(h * 0.45, h, h * 0.45)), p + Vector3.UP * h / 2.0))
		caps.append(Transform3D(Basis.from_scale(Vector3(r, r * 0.75, r)), p + Vector3.UP * h))
		stem_colors.append(Color(0.1, 0.42, 0.38))
		cap_colors.append(palette[rng.randi() % palette.size()])
	Scenery._multi_colored(track, stem, stems, stem_colors, 5.0, 40, 650.0)
	Scenery._multi_colored(track, cap, caps, cap_colors, 5.0, 40, 650.0)


static func _lily_pads(track: Track, rng: RandomNumberGenerator) -> void:
	var pad := CylinderMesh.new()
	pad.top_radius = 1.0
	pad.bottom_radius = 1.0
	pad.height = 0.14
	pad.radial_segments = 24
	pad.material = _shader("lily_pad")
	var spots: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in range(0, track.count(), 2):
		var r := rng.randf_range(2.2, 7.5)
		var p := _beside(track, rng, i, 2.0 + r, 75.0, r + 0.5)
		if not p.is_finite():
			continue
		var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(r, 1, r))
		spots.append(Transform3D(basis, p + Vector3.UP * (0.12 + rng.randf() * 0.1)))
		colors.append(LIME.lerp(TEAL, rng.randf()))
	Scenery._multi_colored(track, pad, spots, colors, 5.0, 60, 380.0)


static func _reeds(track: Track, rng: RandomNumberGenerator) -> void:
	var reed := BoxMesh.new()
	reed.size = Vector3(0.13, 1.0, 0.13)
	reed.subdivide_height = 2
	reed.material = _shader("sway")
	var spots: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in range(0, track.count(), 2):
		var p := _beside(track, rng, i, 1.6, 30.0, 1.5)
		if not p.is_finite():
			continue
		for n in 5:
			var h := rng.randf_range(2.5, 6.5)
			var at := p + Vector3(rng.randf_range(-2.2, 2.2), h / 2.0, rng.randf_range(-2.2, 2.2))
			spots.append(Transform3D(Basis.from_scale(Vector3(1, h, 1)), at))
			colors.append(TEAL.lerp(LIME, rng.randf()) if rng.randf() < 0.85 else MAGENTA)
	Scenery._multi_colored(track, reed, spots, colors, 5.0, 200, 230.0)


static func _fireflies(track: Track, rng: RandomNumberGenerator) -> void:
	var fly := SphereMesh.new()
	fly.radius = 0.13
	fly.height = 0.26
	fly.radial_segments = 6
	fly.rings = 3
	fly.material = _shader("firefly")
	var spots: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in range(0, track.count(), 2):
		for n in 2:
			var out := rng.randf_range(-track.half_width - 28.0, track.half_width + 28.0)
			var p := track.points[i] + track.rights[i] * out + Vector3.UP * rng.randf_range(1.8, 11.0)
			spots.append(Transform3D(Basis.IDENTITY, p))
			colors.append(Color("e8ff3a") if rng.randf() < 0.75 else TEAL)
	Scenery._multi_colored(track, fly, spots, colors, 5.0, 120, 220.0)


## Instead of the city's square arches: two mangrove trunks and a branch dripping with vines.
static func _mangrove_arches(track: Track) -> void:
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.13, 0.09, 0.07)
	var vine := _shader("sway")
	for i in range(Track.START_INDEX + 90, track.finish_index - 40, 95):
		var root := Node3D.new()
		root.position = track.points[i]
		root.rotation.y = track.heading_at(i)
		var span := track.half_width + 1.6
		for side: float in [-1.0, 1.0]:
			CarBuilder._box(root, bark, Vector3(1.0, 12.5, 1.0), Vector3(side * span, 4.6, 0))
		CarBuilder._box(root, bark, Vector3(span * 2 + 3.0, 0.9, 1.1), Vector3(0, 10.6, 0))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var strand := BoxMesh.new()
		strand.size = Vector3(0.14, 1.0, 0.14)
		strand.subdivide_height = 5
		strand.material = vine
		mm.mesh = strand
		mm.instance_count = 13
		for n in 13:
			var drop := 2.0 + 2.6 * absf(sin(n * 2.3 + i))
			var x := lerpf(-span + 1.0, span - 1.0, n / 12.0)
			# Scaled by a negative height so the free end (the one that sways) hangs down.
			var basis := Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(1, drop, 1))
			mm.set_instance_transform(n, Transform3D(basis, Vector3(x, 10.2 - drop / 2.0, 0)))
			mm.set_instance_color(n, [TEAL, MAGENTA, LIME, PURPLE][n % 4])
		var vines := MultiMeshInstance3D.new()
		vines.multimesh = mm
		root.add_child(vines)
		track.add_child(root)


static func _frog_statues(track: Track) -> void:
	var skin := CarBuilder.glow_material(Color("3fdc2a"), 1.0)
	var belly := CarBuilder.glow_material(LIME, 2.2)
	var eye := CarBuilder.glow_material(Color("ffe600"), 4.0)
	var pupil := CarBuilder.glow_material(Color(0.02, 0, 0.04), 0.0)
	var placed := 0
	for i in range(Track.START_INDEX + 130, track.finish_index, 40):
		var side := 1.0 if placed % 2 == 0 else -1.0
		var p := track.points[i] + track.rights[i] * side * (track.half_width + 15.0)
		if Scenery._near_road(track, p, track.half_width + 9.0):
			continue
		var frog := Node3D.new()
		frog.position = Vector3(p.x, WATER_LEVEL, p.z)
		var to_road := track.points[i] - p
		frog.rotation.y = atan2(to_road.x, to_road.z)  # look at the road
		FreeScenery._ball(frog, skin, Vector3(11, 8, 9), Vector3(0, 3.6, 0))
		FreeScenery._ball(frog, belly, Vector3(8, 5.5, 4), Vector3(0, 2.8, 3.1))
		for x: float in [-3.0, 3.0]:
			FreeScenery._ball(frog, skin, Vector3(4.4, 4.4, 4.4), Vector3(x, 7.6, 1.4))
			FreeScenery._ball(frog, eye, Vector3(3.2, 3.2, 2.0), Vector3(x, 7.9, 2.8))
			FreeScenery._ball(frog, pupil, Vector3(1.2, 2.2, 1.0), Vector3(x, 7.9, 3.7))
		track.add_child(frog)
		placed += 1
		if placed >= 9:
			return


static func _moon(track: Track) -> void:
	var mi := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 230.0
	ball.height = 460.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 1.0, 0.6)
	mat.disable_fog = true
	ball.material = mat
	mi.mesh = ball
	var far_end := track.points[track.count() - 1]
	mi.position = Vector3(far_end.x, 560.0, far_end.z + 1500.0)
	track.add_child(mi)
