class_name CitadelWorld
## The look of the bonus race, "Final Boss Citadel": an obsidian road over a sea of lava,
## under a red storm, lined with spires and skull-frog banners, ending at his throne.

const RED := Color("ff1f3d")
const PURPLE := Color("a020ff")
const GOLD := Color("ffb300")
const LAVA_LEVEL := -16.0
const SIGNS := ["TURN BACK", "NO MERCY", "ABANDON FLY", "YOU WILL LOSE", "FROG LEGS 2 FOR 1",
	"KNEEL", "DAN WAS HERE", "LAST CHANCE", "HE IS BEHIND YOU", "NO REFUNDS"]


static func environment() -> WorldEnvironment:
	var node := Scenery.environment(RED)
	var env := node.environment
	var sky := Sky.new()
	sky.sky_material = _shader("storm_sky")
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_color = Color(0.75, 0.3, 0.45)
	env.ambient_light_energy = 0.65
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_light_color = Color(0.085, 0.006, 0.025)
	env.fog_density = 0.0032
	env.fog_sky_affect = 0.1
	env.glow_intensity = 0.8
	env.glow_bloom = 0.04
	return node


static func build(track: Track) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6666  # same citadel every time
	_road(track)
	_rails(track)
	_lava(track)
	_spires(track, rng)
	_monoliths(track, rng)
	_banner_gates(track)
	_throne(track)
	Scenery._signs(track, RED, GOLD, SIGNS)
	Scenery._gate(track, Track.START_INDEX, "START", GOLD)
	Scenery._gate(track, track.finish_index, "FINISH", RED)


static func _shader(path: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/%s.gdshader" % path)
	return mat


static func _road(track: Track) -> void:
	var mat := _shader("obsidian_road")
	mat.set_shader_parameter("width", track.half_width * 2.0)
	Scenery._ribbon(track, mat, Vector2(-track.half_width, 0), Vector2(track.half_width, 0))


## Black posts topped with spikes, joined by a red bar and a gold bar.
static func _rails(track: Track) -> void:
	var hw := track.half_width
	for side: float in [-1.0, 1.0]:
		var low := CarBuilder.glow_material(RED, 4.5)
		low.cull_mode = BaseMaterial3D.CULL_DISABLED
		var high := CarBuilder.glow_material(GOLD, 4.0)
		high.cull_mode = BaseMaterial3D.CULL_DISABLED
		Scenery._ribbon(track, low, Vector2(side * hw, 0.45), Vector2(side * hw, 0.68))
		Scenery._ribbon(track, high, Vector2(side * hw, 0.95), Vector2(side * hw, 1.12))
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.06, 0.04, 0.07)
	iron.metallic = 0.9
	iron.roughness = 0.3
	var post := BoxMesh.new()
	post.size = Vector3(0.28, 1.35, 0.28)
	post.material = iron
	var spike := CylinderMesh.new()
	spike.top_radius = 0.0
	spike.bottom_radius = 0.24
	spike.height = 0.8
	spike.radial_segments = 4
	spike.material = CarBuilder.glow_material(PURPLE, 3.5)
	var posts: Array[Transform3D] = []
	var spikes: Array[Transform3D] = []
	for i in range(0, track.count(), 4):
		for side: float in [-1.0, 1.0]:
			var p := track.points[i] + track.rights[i] * side * (hw + 0.2)
			posts.append(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.65))
			spikes.append(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.72))
	Scenery._multi(track, post, posts)
	Scenery._multi(track, spike, spikes)


static func _lava(track: Track) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12000, 12000)
	plane.material = _shader("lava")
	mi.mesh = plane
	mi.position = track.points[track.count() / 2]
	mi.position.y = LAVA_LEVEL
	track.add_child(mi)


## Jagged obsidian spires rising out of the lava on both sides of the road.
static func _spires(track: Track, rng: RandomNumberGenerator) -> void:
	var spire := CylinderMesh.new()
	spire.top_radius = 0.03
	spire.bottom_radius = 1.0
	spire.height = 1.0
	spire.radial_segments = 5
	spire.rings = 6
	spire.material = _shader("spire")
	var spots: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in range(0, track.count(), 3):
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var r := rng.randf_range(4.0, 15.0)
		var p := track.points[i] + track.rights[i] * side * (track.half_width + r + rng.randf_range(4.0, 120.0))
		if Scenery._near_road(track, p, track.half_width + r + 2.5):
			continue
		var h := rng.randf_range(35.0, 150.0)
		var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(r, h, r))
		spots.append(Transform3D(basis, Vector3(p.x, LAVA_LEVEL + h / 2.0 - 1.0, p.z)))
		colors.append([RED, PURPLE, PURPLE, GOLD][rng.randi() % 4])
	Scenery._multi_colored(track, spire, spots, colors, 5.0, 60, 620.0)


## Huge black slabs hanging in the air, turning slowly.
static func _monoliths(track: Track, rng: RandomNumberGenerator) -> void:
	var slab := BoxMesh.new()
	slab.size = Vector3(1.0, 1.0, 1.0)
	slab.material = _shader("monolith")
	var spots: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in range(20, track.count(), 37):
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var p := track.points[i] + track.rights[i] * side * rng.randf_range(55.0, 170.0)
		if Scenery._near_road(track, p, track.half_width + 30.0):
			continue
		var w := rng.randf_range(9.0, 20.0)
		p.y = rng.randf_range(45.0, 120.0)
		spots.append(Transform3D(Basis.from_scale(Vector3(w, w * 2.6, w * 0.45)), p))
		colors.append(GOLD if rng.randf() < 0.5 else RED)
	Scenery._multi_colored(track, slab, spots, colors, 60.0, 12, 900.0)


## Arches made of two torch towers and a skull-frog banner hanging between them.
static func _banner_gates(track: Track) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.07, 0.04, 0.09)
	stone.metallic = 0.6
	stone.roughness = 0.4
	var trim := CarBuilder.glow_material(GOLD, 3.5)
	var cloth := StandardMaterial3D.new()
	cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloth.albedo_texture = load("res://assets/textures/skull_frog.png")
	cloth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in range(Track.START_INDEX + 85, track.finish_index - 40, 105):
		var root := Node3D.new()
		root.position = track.points[i]
		root.rotation.y = track.heading_at(i)
		var span := track.half_width + 2.4
		for side: float in [-1.0, 1.0]:
			CarBuilder._box(root, stone, Vector3(2.2, 15.0, 2.2), Vector3(side * span, 7.5, 0))
			CarBuilder._box(root, trim, Vector3(2.5, 0.35, 2.5), Vector3(side * span, 15.1, 0))
			BossCars._flame(root, Vector3(side * span, 15.2, 0), Vector3.ZERO, 4.5)
		CarBuilder._box(root, stone, Vector3(span * 2, 1.2, 1.4), Vector3(0, 13.4, 0))
		CarBuilder._box(root, trim, Vector3(span * 2 - 2.2, 0.18, 1.6), Vector3(0, 12.75, 0))
		var banner := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(5.4, 6.0)
		quad.material = cloth
		banner.mesh = quad
		banner.position = Vector3(0, 9.6, 0)
		banner.rotation.y = PI  # face the cars coming toward it
		root.add_child(banner)
		track.add_child(root)


## His throne, towering past the finish line.
static func _throne(track: Track) -> void:
	var throne := Node3D.new()
	throne.name = "Throne"
	var last := track.count() - 1
	throne.position = track.points[last] + track.forwards[last] * 210.0
	throne.position.y = LAVA_LEVEL
	throne.rotation.y = track.heading_at(last) + PI  # facing the racers
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.08, 0.03, 0.1)
	stone.metallic = 0.7
	stone.roughness = 0.35
	stone.emission_enabled = true
	stone.emission = Color(0.12, 0.0, 0.16)
	stone.disable_fog = true
	var gold := CarBuilder.glow_material(GOLD, 3.5)
	gold.disable_fog = true
	var red := CarBuilder.glow_material(RED, 4.5)
	red.disable_fog = true
	# Steps
	for n in 6:
		var w := 260.0 - n * 30.0
		CarBuilder._box(throne, stone, Vector3(w, 14.0, w * 0.7), Vector3(0, 7.0 + n * 14.0, -n * 9.0))
		CarBuilder._box(throne, red if n % 2 else gold, Vector3(w, 1.5, 1.5), Vector3(0, 14.0 + n * 14.0, -n * 9.0 + w * 0.35))
	# Seat, arms and the tall back
	CarBuilder._box(throne, stone, Vector3(90, 30, 70), Vector3(0, 99, -55))
	for side: float in [-1.0, 1.0]:
		CarBuilder._box(throne, stone, Vector3(24, 62, 80), Vector3(side * 58, 115, -55))
		CarBuilder._box(throne, gold, Vector3(26, 3, 82), Vector3(side * 58, 147, -55))
		BossCars._flame(throne, Vector3(side * 58, 149, -20), Vector3.ZERO, 45.0)
	CarBuilder._box(throne, stone, Vector3(130, 230, 26), Vector3(0, 199, -98))
	for n in 7:
		var spike := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 10.0
		cone.height = 70.0 + 45.0 * (3 - absi(n - 3))
		cone.radial_segments = 4
		cone.material = gold if n % 2 else red
		spike.mesh = cone
		spike.position = Vector3(-57 + n * 19, 314 + cone.height / 2.0, -98)
		throne.add_child(spike)
	var emblem := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(110, 122)
	var face := StandardMaterial3D.new()
	face.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face.albedo_texture = load("res://assets/textures/skull_frog.png")
	face.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	face.disable_fog = true
	quad.material = face
	emblem.mesh = quad
	emblem.position = Vector3(0, 225, -84)
	throne.add_child(emblem)
	track.add_child(throne)
