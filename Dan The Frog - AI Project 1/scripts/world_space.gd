class_name SpaceWorld
## The look of race 3, "Frogstar Highway": a rainbow road floating in deep space.
## Starfield and nebula sky, planets, crystals, rainbow hoops, shooting stars,
## and something large and green waiting past the finish line.

const SIGNS := ["WARP SPEED", "DON'T LOOK DOWN", "ZERO G", "RIBBIT", "LAST STOP",
	"DAN WAS HERE", "NO GRAVITY", "HYPERHOP", "STAY IN YOUR ORBIT", "FINAL FROG-TIER"]
const RAINBOW := [Color("ff2b4f"), Color("ff8a1f"), Color("ffe600"), Color("39ff14"),
	Color("00e5ff"), Color("3b6bff"), Color("c13dff")]


static func environment() -> WorldEnvironment:
	var node := Scenery.environment(Color("c13dff"))
	var env := node.environment
	var sky := Sky.new()
	sky.sky_material = _shader("space_sky")
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_color = Color(0.6, 0.5, 0.95)
	env.ambient_light_energy = 0.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = false
	env.glow_intensity = 1.1
	env.glow_bloom = 0.16
	return node


static func build(track: Track) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3333  # same galaxy every time
	_road(track)
	_rails(track)
	_hoops(track)
	_crystals(track, rng)
	_beams(track, rng)
	_planets(track, rng)
	_shooting_stars(track, rng)
	_frog_planet(track)
	Scenery._signs(track, Color("00e5ff"), Color("ff2bd6"), SIGNS)
	Scenery._gate(track, Track.START_INDEX, "START", Color("00e5ff"))
	Scenery._gate(track, track.finish_index, "FINISH", Color("ffe600"))


static func _shader(path: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/%s.gdshader" % path)
	return mat


static func _road(track: Track) -> void:
	var mat := _shader("rainbow_road")
	mat.set_shader_parameter("width", track.half_width * 2.0)
	Scenery._ribbon(track, mat, Vector2(-track.half_width, 0), Vector2(track.half_width, 0))


## Solid-looking energy barriers: two bright rails with color running along them.
static func _rails(track: Track) -> void:
	var mat := _shader("rainbow_rail")
	var hw := track.half_width
	for side: float in [-1.0, 1.0]:
		Scenery._ribbon(track, mat, Vector2(side * hw, 0.3), Vector2(side * hw, 0.6))
		Scenery._ribbon(track, mat, Vector2(side * hw, 0.9), Vector2(side * hw, 1.25))


static func _hoops(track: Track) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = track.half_width + 2.0
	torus.outer_radius = track.half_width + 2.7
	torus.rings = 48
	torus.ring_segments = 8
	torus.material = _shader("rainbow_hoop")
	var spots: Array[Transform3D] = []
	for i in range(Track.START_INDEX + 70, track.finish_index - 30, 65):
		var basis := Basis(Vector3.UP, track.heading_at(i)) * Basis(Vector3.RIGHT, PI / 2)
		spots.append(Transform3D(basis, track.points[i] + Vector3.UP * 2.8))
	Scenery._multi(track, torus, spots)


## Spinning neon crystals: small ones line the road, big ones drift further out.
static func _crystals(track: Track, rng: RandomNumberGenerator) -> void:
	var gem := SphereMesh.new()
	gem.radius = 1.0
	gem.height = 3.0
	gem.radial_segments = 4
	gem.rings = 1
	gem.material = _shader("crystal")
	var spots: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in range(6, track.count(), 12):
		for side: float in [-1.0, 1.0]:
			var p := track.points[i] + track.rights[i] * side * (track.half_width + 2.6) + Vector3.UP * 3.0
			if Scenery._near_road(track, p, track.half_width + 1.0):
				continue
			spots.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.75), p))
			colors.append(RAINBOW[(i / 12) % 7])
	for i in range(0, track.count(), 5):
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var p := track.points[i] + track.rights[i] * side * rng.randf_range(35.0, 190.0)
		var size := rng.randf_range(2.5, 9.0)
		if Scenery._near_road(track, p, track.half_width + size * 2.0 + 5.0):
			continue
		p.y += rng.randf_range(-70.0, 75.0)
		spots.append(Transform3D(Basis.from_scale(Vector3.ONE * size), p))
		colors.append(RAINBOW[rng.randi() % 7])
	Scenery._multi_colored(track, gem, spots, colors, 400.0)


## Tall shafts of light rising past the road.
static func _beams(track: Track, rng: RandomNumberGenerator) -> void:
	var beam := CylinderMesh.new()
	beam.top_radius = 1.0
	beam.bottom_radius = 1.0
	beam.height = 1.0
	beam.radial_segments = 12
	beam.cap_top = false
	beam.cap_bottom = false
	beam.material = _shader("light_beam")
	var spots: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in range(40, track.count(), 55):
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var p := track.points[i] + track.rights[i] * side * rng.randf_range(32.0, 85.0)
		var r := rng.randf_range(3.0, 7.0)
		if Scenery._near_road(track, p, track.half_width + r + 6.0):
			continue
		spots.append(Transform3D(Basis.from_scale(Vector3(r, 700.0, r)), Vector3(p.x, 0, p.z)))
		colors.append(RAINBOW[rng.randi() % 7])
	Scenery._multi_colored(track, beam, spots, colors)


static func _planets(track: Track, rng: RandomNumberGenerator) -> void:
	var count := 12
	for n in count:
		var i := int(track.count() * (n + 0.5) / count)
		var side := 1.0 if n % 2 == 0 else -1.0
		var radius := rng.randf_range(70.0, 190.0)
		var p := track.points[i] + track.rights[i] * side * rng.randf_range(520.0, 1050.0)
		p.y = rng.randf_range(-260.0, 380.0)
		if Scenery._near_road(track, p, radius + 260.0):
			continue
		var planet := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = radius
		ball.height = radius * 2.0
		var mat := _shader("planet")
		mat.set_shader_parameter("color_a", RAINBOW[rng.randi() % 7])
		mat.set_shader_parameter("color_b", RAINBOW[rng.randi() % 7])
		ball.material = mat
		planet.mesh = ball
		planet.position = p
		track.add_child(planet)
		if n % 3 == 0:
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = radius * 1.35
			torus.outer_radius = radius * 1.85
			torus.rings = 64
			torus.ring_segments = 6
			torus.material = _shader("rainbow_hoop")
			ring.mesh = torus
			ring.position = p
			ring.scale.y = 0.04
			ring.rotation = Vector3(0.4, 0, 0.25 * side)
			track.add_child(ring)


static func _shooting_stars(track: Track, rng: RandomNumberGenerator) -> void:
	var streak := BoxMesh.new()
	streak.size = Vector3(0.9, 0.9, 85.0)
	streak.material = _shader("shooting_star")
	var spots: Array[Transform3D] = []
	for n in 70:
		var i := rng.randi() % track.count()
		var p := track.points[i] + Vector3(rng.randf_range(-600, 600), rng.randf_range(90, 420), rng.randf_range(-500, 500))
		var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.2, 0.6))
		spots.append(Transform3D(basis, p))
	Scenery._multi(track, streak, spots).extra_cull_margin = 700.0


## The destination.
static func _frog_planet(track: Track) -> void:
	var frog := Node3D.new()
	var skin := _shader("planet")
	skin.set_shader_parameter("color_a", Color("39ff14"))
	skin.set_shader_parameter("color_b", Color("0f8f1d"))
	var eye := CarBuilder.glow_material(Color("39ff14"), 0.8)
	var rims := CarBuilder.glow_material(Color("ff2bd6"), 4.0)
	var lens := CarBuilder.glow_material(Color(0.02, 0, 0.05), 0.0)
	FreeScenery._ball(frog, skin, Vector3(520, 470, 520), Vector3.ZERO)
	frog.get_child(0).name = "FrogPlanet"
	for x: float in [-150.0, 150.0]:
		FreeScenery._ball(frog, eye, Vector3(210, 210, 210), Vector3(x, 225, 110))
		CarBuilder._box(frog, rims, Vector3(230, 125, 20), Vector3(x, 235, 222))
		CarBuilder._box(frog, lens, Vector3(200, 95, 34), Vector3(x, 235, 224))
	CarBuilder._box(frog, rims, Vector3(80, 24, 20), Vector3(0, 260, 222))
	CarBuilder._box(frog, lens, Vector3(300, 20, 60), Vector3(0, -40, 252))
	var last := track.count() - 1
	frog.position = track.points[last] + track.forwards[last] * 1150.0 + Vector3.UP * 230.0
	frog.rotation.y = track.heading_at(last) + PI  # face the drivers
	track.add_child(frog)
