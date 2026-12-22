extends Node3D
## An on-rails mission. The squad flies forward on a fixed path ("the rail"); you steer inside a box on screen,
## shoot, barrel-roll to bat away shots, and look after your wingmen.
##   Mission 1  EARTHFALL         over Earth, against the Vhorr Brood (living ships, crawlers, spore towers)
##   Mission 2  RECLAIM THE MOON  over the Moon, against the Null Concord (machines, laser gates, pylons)
## Each mission starts with a takeoff cutscene (intro.gd). The enemy units are listed in units.gd;
## the level script is _events_m1 / _events_m2.

const SPEED := 55.0
const BOX_X := 13.0
const BOX_Y_LOW := -6.0
const BOX_Y_HIGH := 9.0
const GROUND_Y := -11.0
const FIRE_GAP := 0.12
const MISSION_NAMES := {1: "EARTHFALL", 2: "RECLAIM THE MOON"}
const CHASER := {"brood": "leech", "null": "vector"}

var mission := 1
var faction := "brood"
var enemy_voice := "vhorr"
var shot_color := Color(0.6, 1.0, 0.2)
var rail: Node3D
var cam: Camera3D
var player: Node3D
var player_ship: Node3D
var p := Vector2.ZERO            # player spot inside the box (rail space)
var pv := Vector2.ZERO
var dist := 0.0                  # how far along the rail
var speed_mul := 1.0
var launch_ramp := 0.0           # 0..1: the squad picks up speed after the takeoff
var boost := 1.0                 # 0..1 meter
var shield := 100.0
var max_shield := 100.0          # from the pilot's armor stat
var steer := 22.0                # top steering speed, from handling
var fire_gap := FIRE_GAP         # from firepower
var boost_drain := 0.45          # from speed
var muzzle_x := 0.9              # how far apart your two guns are
var roll_t := 0.0
var roll_dir := 1.0
var fire_cd := 0.0
var gun: Weapons.Gun             # your pilot's own weapon (scripts/weapons.gd); wingmen keep theirs in w.gun
var fired := 0                   # single shots that left your gun (shots counts them in pairs, for accuracy)
var shots := 0
var hits := 0
var kills := 0
var rings_passed := 0
var rings_total := 0
var hurt_flash := 0.0
var dead := false
var done := false
var finish_t := -1.0

var lasers: Array = []            # {node, pos, vel, life, friendly, owner}
var enemies: Array = []           # see _spawn_*
var props: Array = []             # world scenery, rings, pillars, gates, clouds
var wingmen: Array = []           # {id, node, home, pos, hp, gone, chased_by}
var events: Array = []
var ev_i := 0
var boss: Dictionary = {}
var mission_len := 7600.0
var said: Dictionary = {}
var chat_cd: Dictionary = {}     # moment -> seconds until that kind of small talk may be said again
var banter_t := randf_range(16.0, 26.0)   # seconds of flying until the squad may start some cross talk
var talked: Array = []           # cross talk already played in this mission
var talks_seen := 0              # how many of them were heard to the end
var wing_kills: Dictionary = {}  # wingman id -> kills (only the first few get a radio brag)
var kill_streak_t := 0.0
var streak := 0
var cloud_at := 0.0
var seen: Dictionary = {}        # unit ids and kinds that appeared (for the tests)

var scenery: Node               # the landscape: scripts/earth_city.gd (Mission 1) or moon_scenery.gd (Mission 2); earth_scenery.gd for the old look
var wreck: Wreck                # the buildings that can be broken, if this mission's scenery has them
var new_look := true            # false = the older landscapes (the Earth A/B/C look test, or `-- --old-land`)
var box_x := BOX_X              # how far you can steer to the sides (the new city avenue is wider)
var shake := 0.0                # camera shake 0..1, from collapsing buildings
var bump_cd := 0.0              # a moment of mercy after hitting a wall
var crashers: Array = []        # shot-down enemy ships on their way into something: {node, vel, t}
var intro: Intro
var in_intro := true
var comm: CommBox
var hud: Control
var overlay: Control
var center_msg: Label
var center_t := 0.0
var ui_layer: CanvasLayer

# test hooks
var autopilot := false
var god := false


func _ready() -> void:
	mission = Game.mission_id if Game.mission_id > 0 else 1
	faction = Units.FACTION_OF_MISSION.get(mission, "brood")
	enemy_voice = Units.SPEAKER[faction]
	shot_color = Units.SHOT_COLOR[faction]
	autopilot = OS.get_cmdline_user_args().has("--autopilot")
	new_look = not OS.get_cmdline_user_args().has("--old-land") and (mission != 1 or EarthStyle.current() == "")
	CityKit.on_earth()
	if mission == 1 and new_look:
		box_x = 20.0
	god = autopilot
	_apply_stats()
	_build_world()
	_build_squad()
	_build_ui()
	events = _events_m1() if mission == 1 else _events_m2()
	Audio.play_music("res://assets/music/mission.ogg", -2.0)
	intro = Intro.new()
	add_child(intro)
	intro.start(self, ui_layer)


## Your ship's stats change how it flies: armor = shield, handling = steering, firepower = fire rate,
## speed = how long boost and brake last.
func _apply_stats() -> void:
	var s := Game.stats(Game.pilot)
	max_shield = 70.0 + 12.0 * s.armor
	shield = max_shield
	steer = 16.0 + 2.6 * s.handling
	fire_gap = 0.15 - 0.012 * s.firepower
	boost_drain = 0.62 - 0.07 * s.speed


func _end_intro() -> void:
	in_intro = false
	_center("MISSION %d:  %s" % [mission, MISSION_NAMES[mission]], 3.0)


# =============================================================== world

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.glow_bloom = 0.05
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# light: a key sun that casts shadows on the ships, a cool rim light from behind, punchier color
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.glow_intensity = 0.8
	e.glow_hdr_threshold = 0.9
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 1.6
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 1.12
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	sun.shadow_blur = 1.5
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, -30, 0)    # from behind-left of the squad, toward the camera
	rim.light_color = Color(0.55, 0.7, 1.0)
	rim.light_energy = 0.8 if mission == 2 else 0.45
	rim.light_specular = 1.5
	add_child(rim)
	var ground_mat := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 256
	tex.height = 256
	ground_mat.albedo_texture = tex
	ground_mat.uv1_triplanar = true
	ground_mat.uv1_world_triplanar = true
	ground_mat.uv1_scale = Vector3.ONE * 0.012
	ground_mat.roughness = 0.95
	if mission == 2:
		# the Moon: a painted space sky (stars, nebula, the Milky Way) that the ships' metal reflects, Earth overhead
		var sky := Sky.new()
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load("res://assets/sky/space.jpg")
		pano.energy_multiplier = 1.1
		sky.sky_material = pano
		e.background_mode = Environment.BG_SKY
		e.sky = sky
		e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.35, 0.38, 0.5)
		e.ambient_light_energy = 0.6
		sun.rotation_degrees = Vector3(-35, 30, 0)
		sun.light_energy = 1.3
		if new_look:
			_vacuum(e, sun, rim)
		ground_mat.albedo_color = Color(0.55, 0.55, 0.58)
	else:
		# Earth: a bright day sky with a sick green haze on the horizon where the Brood are landing
		var sky := Sky.new()
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(0.2, 0.42, 0.78)
		sm.sky_horizon_color = Color(0.72, 0.84, 0.7)
		sm.ground_horizon_color = Color(0.55, 0.65, 0.5)
		sm.ground_bottom_color = Color(0.12, 0.2, 0.12)
		sm.sun_angle_max = 20.0
		sky.sky_material = sm
		e.background_mode = Environment.BG_SKY
		e.sky = sky
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		e.ambient_light_energy = 0.9
		e.fog_enabled = true
		e.fog_light_color = Color(0.68, 0.8, 0.7)
		e.fog_density = 0.0011
		e.fog_sky_affect = 0.25
		sun.rotation_degrees = Vector3(-40, 150, 0)
		sun.light_color = Color(1.0, 0.94, 0.82)
		sun.light_energy = 1.35
		if new_look:
			_evening(e, sun, rim)
		# fields, forests, sand and water from one noise texture
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.33, 0.38, 0.42, 0.6, 0.8, 1.0])
		g.colors = PackedColorArray([Color(0.08, 0.22, 0.4), Color(0.12, 0.33, 0.5), Color(0.75, 0.7, 0.5),
			Color(0.42, 0.55, 0.25), Color(0.3, 0.45, 0.2), Color(0.18, 0.32, 0.14), Color(0.35, 0.38, 0.25)])
		var ln := FastNoiseLite.new()
		ln.frequency = 0.008
		ln.fractal_octaves = 5
		tex.noise = ln
		tex.color_ramp = g
		tex.width = 512
		tex.height = 512
		ground_mat.albedo_color = Color.WHITE
		ground_mat.uv1_scale = Vector3.ONE * 0.004
		ground_mat.roughness = 0.9
	env.environment = e
	add_child(env)

	rail = Node3D.new()
	add_child(rail)
	# the ground follows the rail (its texture is locked to the world, so it still looks like you fly over it)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1200, 1200)
	ground.mesh = pm
	ground.material_override = ground_mat
	ground.position = Vector3(0, GROUND_Y, -400)
	rail.add_child(ground)
	# Earth gets real scenery: hills, buildings, roads. It may hide or replace the flat ground.
	if mission == 1:
		scenery = load("res://scripts/earth_city.gd" if new_look else "res://scripts/earth_scenery.gd").new()
		add_child(scenery)
		scenery.setup(self, ground)
	elif new_look:
		scenery = load("res://scripts/moon_scenery.gd").new()
		add_child(scenery)
		scenery.setup(self, ground)
	if scenery and "wreck" in scenery:
		wreck = scenery.wreck

	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 2600.0 if new_look else 1600.0
	rail.add_child(cam)
	player = Node3D.new()
	rail.add_child(player)
	player_ship = ShipBuilder.build(Game.pilot)
	player.add_child(player_ship)
	var fx := player_ship.get_node_or_null("ShipFX")
	if fx and fx.muzzles.size() >= 2:
		muzzle_x = clampf(absf(fx.muzzles[0].position.x - fx.muzzles[1].position.x) * 0.5, 0.35, 1.6)

	_add_speed_dust()
	if mission == 2 and new_look:
		_add_earth()
	elif mission == 2:
		_add_stars()
		var earth := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 140.0
		sp.height = 280.0
		earth.mesh = sp
		var em := StandardMaterial3D.new()
		em.albedo_texture = _earth_texture()
		em.emission_enabled = true
		em.emission_texture = em.albedo_texture
		em.emission_energy_multiplier = 0.6
		earth.material_override = em
		earth.position = Vector3(-260, 150, -1100)
		rail.add_child(earth)


## Mission 1's light: the sun is low, so windows, signs and street lamps show, and long shadows fall across the avenue.
func _evening(e: Environment, sun: DirectionalLight3D, rim: DirectionalLight3D) -> void:
	var to_sun := Vector3(0.55, 0.42, -0.72).normalized()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/dusk_sky.gdshader")
	sm.set_shader_parameter("sun_dir", Vector3(0.55, 0.25, -0.72).normalized())
	var sky := Sky.new()
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.55
	e.fog_light_color = Color(0.66, 0.57, 0.60)
	e.fog_light_energy = 0.75
	e.fog_density = 0.0007
	e.fog_sun_scatter = 0.35
	e.fog_aerial_perspective = 0.55
	e.fog_sky_affect = 0.05
	e.glow_intensity = 0.7
	e.glow_hdr_threshold = 1.1
	e.tonemap_exposure = 0.84
	e.ssao_radius = 2.0
	e.ssao_intensity = 2.0
	e.ssr_enabled = true
	e.ssr_max_steps = 48
	e.ssr_fade_out = 3.0
	sun.basis = Basis.looking_at(-to_sun, Vector3.UP)
	sun.light_color = Color(1.0, 0.79, 0.57)
	sun.light_energy = 2.3
	sun.light_angular_distance = 0.6
	sun.directional_shadow_max_distance = 480.0
	get_viewport().mesh_lod_threshold = 2.0       # far buildings use simpler versions of themselves a little sooner
	sun.directional_shadow_split_1 = 0.05
	sun.directional_shadow_split_2 = 0.16
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_blur = 1.0
	rim.light_color = Color(0.6, 0.66, 1.0)
	rim.light_energy = 0.32
	RenderingServer.directional_shadow_atlas_set_size(4096, true)


## Mission 2's light: one hard white sun, black shadows, and only a little light back from the ground and from Earth.
func _vacuum(e: Environment, sun: DirectionalLight3D, rim: DirectionalLight3D) -> void:
	var to_sun := Vector3(0.66, 0.50, -0.60).normalized()
	sun.basis = Basis.looking_at(-to_sun, Vector3.UP)
	sun.light_color = Color(1.0, 0.975, 0.93)
	sun.light_energy = 2.1
	sun.light_angular_distance = 0.5
	sun.directional_shadow_max_distance = 520.0
	sun.directional_shadow_split_1 = 0.05
	sun.directional_shadow_split_2 = 0.16
	sun.directional_shadow_split_3 = 0.42
	sun.shadow_blur = 0.8
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	e.ambient_light_color = Color(0.42, 0.5, 0.72)
	e.ambient_light_energy = 0.5
	e.sky.sky_material.energy_multiplier = 0.42
	e.tonemap_exposure = 0.95
	e.glow_intensity = 0.55
	e.glow_hdr_threshold = 1.2
	e.adjustment_saturation = 1.05
	rim.light_color = Color(0.5, 0.65, 1.0)
	rim.light_color = Color(0.86, 0.88, 1.0)
	rim.light_energy = 0.55
	rim.light_specular = 0.4
	rim.shadow_enabled = false
	rim.basis = Basis.looking_at(Vector3(0.35, -0.3, -0.9).normalized(), Vector3.UP)
	rim.light_cull_mask = 0xFFFFFFFF & ~Land.LAYER      # sunlight thrown back by the ground: it fills the dark sides of buildings and ships, not the ground itself


## Earth over the lunar horizon, and the glare of the sun.
func _add_earth() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(430, 430)
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	em.albedo_texture = load("res://assets/moon/earth.webp")
	em.albedo_color = Color(1.5, 1.5, 1.5)
	em.disable_fog = true
	q.material = em
	var earth := MeshInstance3D.new()
	earth.mesh = q
	earth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	earth.position = Vector3(-820, 660, -2050)
	rail.add_child(earth)
	earth.look_at_from_position(earth.position, earth.position * 2.0, Vector3(-0.3, -1.0, 0.0))     # turned so its day side faces the sun
	var s := QuadMesh.new()
	s.size = Vector2(620, 620)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/sun_glare.gdshader")
	s.material = sm
	var glare := MeshInstance3D.new()
	glare.mesh = s
	glare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glare.position = Vector3(0.66, 0.50, -0.60).normalized() * 2300.0
	rail.add_child(glare)
	glare.look_at_from_position(glare.position, glare.position * 2.0, Vector3.UP)


## Blue oceans, green-brown land and white clouds, made from noise (no picture file needed).
static func _earth_texture() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.52, 0.56, 0.7, 0.85, 1.0])
	g.colors = PackedColorArray([Color(0.05, 0.15, 0.5), Color(0.15, 0.4, 0.85), Color(0.3, 0.55, 0.25),
		Color(0.45, 0.5, 0.3), Color(0.9, 0.92, 0.95), Color(1, 1, 1)])
	var n := FastNoiseLite.new()
	n.frequency = 0.012
	n.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.noise = n
	tex.color_ramp = g
	tex.width = 512
	tex.height = 256
	tex.seamless = true
	return tex


func _add_stars() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	mm.mesh = q
	mm.instance_count = 500
	for i in mm.instance_count:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.05, 1), randf_range(-1, 0.2)).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(), dir * 1000.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := FX.glow_mat(Color(0.9, 0.95, 1.0), 1.5)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mmi.material_override = m
	rail.add_child(mmi)


## Thin streaks of dust that the squad rushes past, so you can feel the speed (faster when you boost).
func _add_speed_dust() -> void:
	var parts := GPUParticles3D.new()
	parts.amount = 90 if new_look else 220
	parts.lifetime = 2.2
	parts.local_coords = false
	parts.preprocess = 2.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(34, 16, 50)
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.0
	parts.process_material = pm
	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(0.03, 0.03, 2.8) if new_look else Vector3(0.05, 0.05, 2.8)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.92, 1.0, 0.28) if mission == 2 else Color(1, 1, 1, 0.3)
	if new_look:                        # thinner, and gone before they reach the camera
		mat.albedo_color.a = 0.2
		mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		mat.distance_fade_min_distance = 10.0
		mat.distance_fade_max_distance = 32.0
	streak_mesh.material = mat
	parts.draw_pass_1 = streak_mesh
	parts.position = Vector3(0, 1, -60)
	parts.visibility_aabb = AABB(Vector3(-60, -40, -120), Vector3(120, 80, 240))
	rail.add_child(parts)


## A soft cloud: a camera-facing quad with a noise texture fading out to its edges (Earth only).
var _cloud_mat: StandardMaterial3D


func _spawn_cloud() -> void:
	if _cloud_mat == null:
		var n := FastNoiseLite.new()
		n.frequency = 0.045
		n.fractal_octaves = 4
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var d := Vector2((x - 64.0) / 64.0, (y - 64.0) / 52.0).length()
				var fall := clampf(1.0 - d, 0.0, 1.0)
				var v := (n.get_noise_2d(x, y) * 0.5 + 0.5) * fall * 2.2 - 0.35
				var a := clampf(v, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0 - 0.04 * (1.0 - a), a * 0.9))
		_cloud_mat = StandardMaterial3D.new()
		_cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_cloud_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_cloud_mat.albedo_texture = ImageTexture.create_from_image(img)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	var s := randf_range(40.0, 90.0)
	q.size = Vector2(s * 1.6, s)
	mi.mesh = q
	mi.material_override = _cloud_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var side := -1.0 if randf() < 0.5 else 1.0
	var high := randf() < 0.7
	mi.global_position = Vector3(_rail_x(520) + side * randf_range(30.0, 200.0) * (0.4 if high else 1.0),
		randf_range(24.0, 80.0) if high else randf_range(-2.0, 14.0), rail.position.z - 520)
	props.append({"node": mi, "kind": "cloud"})


# =============================================================== squad

const FORMATION := [Vector3(-11, 1.5, -10), Vector3(11, 1.5, -10), Vector3(0, 7.5, -18)]


func _build_squad() -> void:
	for i in Game.squad.size():
		var id: String = Game.squad[i]
		var n := ShipBuilder.build(id)
		rail.add_child(n)
		var home: Vector3 = FORMATION[i % 3]
		n.position = home
		var st := Game.stats(id)
		var hp: float = 60.0 + 16.0 * st.armor
		wingmen.append({"id": id, "node": n, "home": home, "pos": n.position, "hp": hp, "max_hp": hp, "gone": false,
			"chased_by": {}, "fire_t": randf_range(1.0, 3.0), "help_t": 0.0, "phase": randf() * TAU,
			"fire_gap": 2.2 - 0.25 * st.firepower})


func _wingman(id: String) -> Dictionary:
	for w in wingmen:
		if w.id == id:
			return w
	return {}


func _update_squad(delta: float) -> void:
	for w in wingmen:
		if w.gone:
			w.pos += Vector3(0, 6, -60) * delta
			w.node.position = w.pos
			continue
		w.phase += delta
		var target: Vector3 = w.home + Vector3(sin(w.phase * 0.7) * 1.5, sin(w.phase * 1.1) * 0.8, 0)
		if not w.chased_by.is_empty():
			# being chased: the wingman runs ahead of you, weaving, so you can shoot the chaser off
			target = Vector3(sin(w.phase * 1.3) * 7.0, 1.0 + sin(w.phase * 0.9) * 3.0, -34)
		var prev: Vector3 = w.pos
		w.pos = w.pos.lerp(target, clampf(delta * 1.6, 0, 1))
		w.node.position = w.pos + Vector3(0, _lift(w.pos.z), 0)
		var vel: Vector3 = (w.pos - prev) / maxf(delta, 0.001)
		w.node.rotation = Vector3(clampf(vel.y * 0.03, -0.5, 0.5), 0, clampf(-vel.x * 0.05, -0.9, 0.9))
		ShipBuilder.set_thrust(w.node, (1.6 if not w.chased_by.is_empty() else 1.0) * speed_mul)
		ShipBuilder.set_damage(w.node, w.id, w.hp / w.max_hp)
		# wingmen take shots at enemies ahead of them, each with their own weapon (a smaller volley than yours)
		if not w.has("gun"):
			w.gun = Weapons.Gun.new(w.id, w.node, true)
		var wgun: Weapons.Gun = w.gun
		var tgt := _nearest_enemy(w.node.global_position, 160.0)
		var has_target: bool = not tgt.is_empty() and tgt.kind != "boss_core"
		if has_target:
			wgun.aim = (tgt.node.global_position - (w.node.global_position + Vector3(0, 0, -2))).normalized()
		for s in wgun.step(delta, has_target, randf_range(w.fire_gap * 0.6, w.fire_gap * 1.2)):
			_fire_weapon(wgun, s, wgun.aim, w.id)
		if not wgun.sfx.is_empty():
			Audio.play(wgun.sfx[0], wgun.sfx[1] - 9.0, wgun.sfx[2])


# =============================================================== events / level script

func _rings(ev: Array, n: int, first: float, gap: float) -> void:
	for i in n:
		ev.append({"at": first + i * gap, "ring": true})


func _events_m1() -> Array:
	mission_len = 7600.0
	var ev := [
		{"at": 120, "flavor": [1, 2]},
		{"at": 260, "enemy": "intro"},
		{"at": 420, "air": "mite", "n": 10},
		{"at": 520, "sight": true},
		{"at": 700, "air": "gnasher", "n": 5, "pattern": "line"},
		{"at": 900, "ground": "crawler", "n": 3},
		{"at": 960, "control": "m1_ground"},
		{"at": 1150, "turrets": ["spore_tower", "acid_geyser"], "n": 4},
		{"at": 1400, "air": "needlewing", "n": 4},
		{"at": 1600, "pillars": "hive_spire", "n": 6},
		{"at": 1750, "chase": 1},
		{"at": 1950, "enemy": "taunt1"},
		{"at": 2100, "air": "spitter", "n": 3},
		{"at": 2300, "ground": "burrower", "n": 4},
		{"at": 2450, "trash": true},
		{"at": 2650, "carrier": "broodmaw"},
		{"at": 2900, "flavor": [0, 1]},
		{"at": 3300, "air": "gnasher", "n": 6, "pattern": "vee"},
		{"at": 3400, "air": "ravager", "n": 2},
		{"at": 3600, "turrets": ["spore_tower", "acid_geyser"], "n": 6},
		{"at": 3850, "chase": 2},
		{"at": 4050, "air": "sporecaster", "n": 3},
		{"at": 4300, "enemy": "taunt2"},
		{"at": 4450, "air": "gloomray", "n": 2},
		{"at": 4650, "ground": "siege_grub", "n": 2},
		{"at": 4750, "ground": "crawler", "n": 3},
		{"at": 5000, "air": "mite", "n": 14},
		{"at": 5200, "pillars": "hive_spire", "n": 8},
		{"at": 5350, "chase": 0},
		{"at": 5600, "air": "needlewing", "n": 5},
		{"at": 5650, "air": "gnasher", "n": 5, "pattern": "sweep"},
		{"at": 5900, "enemy": "taunt3"},
		{"at": 6000, "trash": true},
		{"at": 6200, "turrets": ["spore_tower", "acid_geyser"], "n": 6},
		{"at": 6500, "air": "spitter", "n": 3},
		{"at": 6600, "air": "ravager", "n": 2},
		{"at": 6950, "control": "m1_boss"},
		{"at": 7300, "boss": "hive_tyrant"},
	]
	_rings(ev, 5, 1250, 900)
	ev.sort_custom(func(a, b): return a.at < b.at)
	return ev


func _events_m2() -> Array:
	mission_len = 8200.0
	var ev := [
		{"at": 120, "flavor": [2, 2]},
		{"at": 260, "enemy": "intro"},
		{"at": 420, "air": "bit", "n": 10},
		{"at": 520, "sight": true},
		{"at": 700, "air": "cipher", "n": 5, "pattern": "vee"},
		{"at": 900, "ground": "sentinel", "n": 3},
		{"at": 1100, "turrets": ["eye_turret"], "n": 4},
		{"at": 1300, "air": "vector", "n": 4},
		{"at": 1500, "control": "m2_gates"},
		{"at": 1700, "gate": "grid_gate"},
		{"at": 1850, "chase": 0},
		{"at": 2000, "enemy": "taunt1"},
		{"at": 2150, "air": "tessera", "n": 2},
		{"at": 2300, "ground": "plough", "n": 4},
		{"at": 2450, "pillars": "pylon", "n": 8},
		{"at": 2600, "trash": true},
		{"at": 2800, "carrier": "monolith"},
		{"at": 3050, "flavor": [1, 1]},
		{"at": 3400, "air": "cipher", "n": 6, "pattern": "line"},
		{"at": 3500, "air": "lattice", "n": 1},
		{"at": 3700, "gate": "grid_gate"},
		{"at": 3900, "chase": 1},
		{"at": 4100, "air": "orbital", "n": 3},
		{"at": 4350, "enemy": "taunt2"},
		{"at": 4500, "air": "apex", "n": 2},
		{"at": 4700, "ground": "tripod", "n": 2},
		{"at": 4800, "ground": "sentinel", "n": 3},
		{"at": 5050, "air": "bit", "n": 14},
		{"at": 5250, "turrets": ["eye_turret"], "n": 6},
		{"at": 5400, "chase": 2},
		{"at": 5600, "air": "splitter", "n": 2},
		{"at": 5700, "air": "vector", "n": 5},
		{"at": 5950, "enemy": "taunt3"},
		{"at": 6050, "trash": true},
		{"at": 6200, "gate": "grid_gate"},
		{"at": 6400, "pillars": "pylon", "n": 10},
		{"at": 6600, "air": "tessera", "n": 2},
		{"at": 6700, "air": "lattice", "n": 1},
		{"at": 7700, "control": "m2_boss"},
		{"at": 8000, "boss": "arbiter"},
	]
	_rings(ev, 4, 800, 1600)
	ev.sort_custom(func(a, b): return a.at < b.at)
	return ev


func _run_events() -> void:
	while ev_i < events.size() and dist >= events[ev_i].at:
		var e: Dictionary = events[ev_i]
		ev_i += 1
		if e.has("flavor"):
			_say_voice(_slot(e.flavor[0]), e.flavor[1])
		if e.has("enemy"):
			_enemy_say(e.enemy, 2, 10.0)
		if e.has("control"):
			comm.say("control", Game.chatter_text("control", e.control), Game.chatter_voice("control", e.control), 0.6, 3, 12.0)
		if e.has("sight"):
			_chat_any(faction + "_sight", 2, 6.0, 0.0)
		if e.has("trash"):
			_chat_any("trash_" + faction, 2, 6.0, 0.0)
		if e.has("air"):
			_spawn_air(e.air, e.get("pattern", ""), e.n)
			if randf() < 0.3:
				_chat_any("warn", 1, 3.0, 20.0)
		if e.has("ground"):
			_spawn_ground(e.ground, e.n)
		if e.has("turrets"):
			for i in e.n:
				var unit: String = e.turrets[i % e.turrets.size()]
				var tx: float = _rail_x(260 + i * 45) + (randf_range(-15, 15) if wreck and mission == 1 else randf_range(-30, 30))
				var tz: float = rail.position.z - 260 - i * 45
				_spawn_turret(Vector3(tx, _ground_y(tx, tz), tz), unit)
		if e.has("pillars"):
			for i in e.n:
				var px: float = _rail_x(260 + i * 40) + randf_range(-20, 20)
				var pz: float = rail.position.z - 260 - i * 40
				_spawn_pillar(Vector3(px, _ground_y(px, pz), pz), e.pillars)
		if e.has("gate"):
			_spawn_gate(e.gate)
		if e.has("carrier"):
			_spawn_carrier(e.carrier)
		if e.has("ring"):
			_spawn_ring(Vector3(_rail_x(300) + randf_range(-9, 9), rail.position.y + _lift(-300.0) + randf_range(-2, 6), rail.position.z - 300))
		if e.has("chase"):
			_start_chase(_slot(e.chase))
		if e.has("boss"):
			_spawn_boss(e.boss)


## How high the ground is at a spot in the world (flat, unless the mission has hilly scenery).
func _ground_y(x: float, z: float) -> float:
	if scenery:
		return scenery.height_at(x, z)
	return GROUND_Y


## How much higher the flight path is at a spot ahead of you (z in rail space, minus = ahead) than where you are now.
func _lift(z: float) -> float:
	if scenery and scenery.has_method("rail_y"):
		return scenery.rail_y(dist - z) - rail.position.y
	return 0.0


## Where the middle of the flight path will be (side to side) once the squad has flown `ahead` more units.
func _rail_x(ahead: float) -> float:
	return sin((dist + ahead) * 0.0011) * 25.0


## Plays one of a character's two recorded personality lines in the comm box (small talk, once each).
func _say_voice(id: String, n: int) -> void:
	var c := Game.character(id)
	if c.is_empty() or said.has("%s%d" % [id, n]):
		return
	var w := _wingman(id)
	if not w.is_empty() and w.gone:
		return
	said["%s%d" % [id, n]] = true
	comm.say(id, Game.clean_line(c.lines[n - 1]), Game.voice_path(id, n), 0.6, 1, 6.0)


## The wingman in squad slot i (0-2), as an id.
func _slot(i: int) -> String:
	return wingmen[i % wingmen.size()].id if wingmen.size() > 0 else ""


## A wingman says their line for a moment (see data/chatter.json). prio 1 = small talk, 2 = normal, 3 = urgent.
func _chat(id: String, moment: String, prio := 2, ttl := 6.0) -> void:
	if id == "":
		return
	var w := _wingman(id)
	if not w.is_empty() and w.gone and moment != "retreat":
		return
	comm.say(id, Game.chatter_text(id, moment), Game.chatter_voice(id, moment), 0.6, prio, ttl)


## A random wingman still flying says a small-talk line, if that kind of line hasn't been said for `cooldown` s.
func _chat_any(moment: String, prio := 1, ttl := 3.0, cooldown := 15.0, exclude := "") -> void:
	if chat_cd.get(moment, 0.0) > 0.0:
		return
	var pool := []
	for w in wingmen:
		if not w.gone and w.chased_by.is_empty() and w.id != exclude:
			pool.append(w.id)
	if pool.is_empty():
		return
	chat_cd[moment] = cooldown
	_chat(pool.pick_random(), moment, prio, ttl)


## Now and then, in a quiet moment, pilots who fly together talk to each other (data/banter.json). Which conversations
## can come up depends on who is in the squad, so a new party has new things to say.
func _update_banter(delta: float) -> void:
	banter_t -= delta
	if comm.talks_done > talks_seen:
		talks_seen = comm.talks_done       # only a conversation that was not cut off counts as heard
		if not Game.banter_heard.has(talked[-1]):
			Game.banter_heard.append(talked[-1])
	if banter_t > 0.0 or finish_t >= 0.0 or not boss.is_empty() or not comm.queue.is_empty() or shield < max_shield * 0.3:
		return
	var here := [Game.pilot]
	for w in wingmen:
		if not w.chased_by.is_empty():
			return                         # someone is in trouble, no time for jokes
		if not w.gone:
			here.append(w.id)
	var pool: Array = Game.banter_for(here).filter(func(x): return not talked.has(x.id))
	if pool.is_empty():
		banter_t = 30.0
		return
	# how far it is to the next call that would cut them off: only start what fits in the gap (a line takes about 4 seconds)
	var gap := mission_len - dist
	for i in range(ev_i, events.size()):
		if events[i].has("chase") or events[i].has("control") or events[i].has("boss"):
			gap = events[i].at - dist
			break
	pool = pool.filter(func(x): return x.lines.size() * 4.0 * SPEED < gap)
	if pool.is_empty():
		return
	var fresh := pool.filter(func(x): return not Game.banter_heard.has(x.id))
	var talk: Dictionary = (fresh if not fresh.is_empty() else pool).pick_random()
	talked.append(talk.id)
	var lines := []
	for i in talk.lines.size():
		lines.append({"id": talk.lines[i][0], "text": Game.clean_line(talk.lines[i][1]), "voice": Game.banter_voice(talk.id, i + 1)})
	comm.say_exchange(lines)
	banter_t = randf_range(22.0, 34.0)


## The enemy breaks into the squad channel (the Hive or the Arbiter, by mission).
func _enemy_say(moment: String, prio := 2, ttl := 8.0) -> void:
	if said.has("enemy_" + moment):
		return
	said["enemy_" + moment] = true
	comm.say(enemy_voice, Game.chatter_text(enemy_voice, moment), Game.chatter_voice(enemy_voice, moment), 0.5, prio, ttl)


# =============================================================== spawning

func _add_enemy(e: Dictionary) -> Dictionary:
	enemies.append(e)
	seen[e.get("unit", e.kind)] = true
	seen[e.kind] = true
	return e


func _unit_enemy(id: String, node: Node3D, extra: Dictionary) -> Dictionary:
	var u := Units.info(id)
	var e := {"unit": id, "node": node, "hp": int(u.get("hp", 2)), "radius": float(u.get("radius", 2.5)),
		"score": int(u.get("score", 1)), "t": randf() * 2.0, "fire_t": randf_range(1.0, 3.0), "in_rail": true,
		"spread": bool(u.get("spread", false)), "big": int(u.get("hp", 2)) >= 5}
	e.merge(extra, true)
	return _add_enemy(e)


## A wave of flying enemies. pattern: line / vee / sweep / swarm, or "" for the unit's own way of flying.
func _spawn_air(id: String, pattern: String, n: int) -> void:
	var behavior: String = Units.info(id).get("behavior", "wave")
	if pattern == "":
		pattern = {"wave": "line", "swarm": "swarm"}.get(behavior, behavior)
	for i in n:
		var node := Units.build(id)
		rail.add_child(node)
		var f := float(i) / maxf(1.0, n - 1.0) - 0.5
		var rel := Vector3.ZERO
		match pattern:
			"line":
				rel = Vector3(f * 26.0, randf_range(0, 5), -230 - i * 8)
			"vee":
				rel = Vector3(f * 24.0, 2.0 + absf(f) * 8.0, -230 - absf(f) * 30)
			"sweep":
				rel = Vector3(-30 if i % 2 == 0 else 30, randf_range(-2, 7), -200 - i * 14)
			"swarm":
				rel = Vector3(randf_range(-20, 20), randf_range(-4, 9), -220 - randf_range(0, 70))
			"dive":
				rel = Vector3(randf_range(-22, 22), randf_range(18, 28), -260 - i * 26)
			"bomber":
				rel = Vector3(f * 30.0, randf_range(10, 14), -260 - i * 30)
			_:
				rel = Vector3(f * 22.0, randf_range(0, 6), -250 - i * 20)
		node.position = rel
		_unit_enemy(id, node, {"kind": "drone", "rel": rel, "pattern": pattern, "hold_t": 6.0 if pattern != "sniper" else 7.0,
			"fire_t": randf_range(1.0, 3.5)})


## A carrier parks ahead of you and launches swarmers until you destroy it (or it gives up and leaves).
func _spawn_carrier(id: String) -> void:
	var node := Units.build(id)
	rail.add_child(node)
	var rel := Vector3(0, 7, -280)
	node.position = rel
	_unit_enemy(id, node, {"kind": "carrier", "rel": rel, "life": 0.0, "spawn_t": 2.5, "fire_t": 2.0})
	_center("%s INBOUND" % str(Units.info(id).name).to_upper(), 2.0)


func _spawn_ground(id: String, n: int) -> void:
	var u := Units.info(id)
	for i in n:
		var node := Units.build(id)
		add_child(node)
		var ahead := 260.0 + i * 55.0
		var cross := randf() < 0.6
		var side := -1.0 if i % 2 == 0 else 1.0
		var pos := Vector3(_rail_x(ahead) + (side * (randf_range(17, 20) if wreck and mission == 1 else randf_range(18, 34)) if cross else randf_range(-14, 14)), GROUND_Y,
			rail.position.z - ahead)
		pos.y = _ground_y(pos.x, pos.z)
		node.global_position = pos
		var vel := Vector3(-side * float(u.speed), 0, 0) if cross else Vector3(0, 0, float(u.speed))
		node.rotation.y = atan2(vel.x, vel.z)
		_unit_enemy(id, node, {"kind": "ground", "vel": vel, "in_rail": false, "fire_t": randf_range(0.8, 2.5),
			"aim_off": Vector3(0, float(u.aim_y) * float(u.scale), 0)})


func _spawn_turret(world: Vector3, id: String) -> void:
	var u := Units.info(id)
	var node := Units.build(id)
	add_child(node)
	node.global_position = world
	_unit_enemy(id, node, {"kind": "turret", "in_rail": false, "fire_t": randf_range(0.5, 2.0),
		"aim_off": Vector3(0, float(u.aim_y) * float(u.scale), 0)})


func _spawn_pillar(world: Vector3, id: String) -> void:
	var u := Units.info(id)
	var node := Units.build(id)
	add_child(node)
	node.global_position = world
	node.rotation.y = randf() * TAU
	props.append({"node": node, "kind": "pillar", "h": float(u.height) * float(u.scale)})
	seen[id] = true


## A laser gate across the whole flight path: you have to fly through the gaps between the beams.
func _spawn_gate(id: String) -> void:
	var u := Units.info(id)
	var node := Units.build(id)
	add_child(node)
	var gx := _rail_x(320)
	var gz := rail.position.z - 320
	var gy := _ground_y(gx, gz) if mission == 1 or not new_look else rail.position.y + _lift(-320.0) + GROUND_Y
	node.global_position = Vector3(gx, gy, gz)
	var bars := []
	for b in u.bars:
		bars.append(gy + float(b) * float(u.scale))
	props.append({"node": node, "kind": "gate", "bars": bars, "half_w": float(u.half_w) * float(u.scale), "done": false})
	seen[id] = true
	seen["gate"] = true


func _spawn_ring(world: Vector3) -> void:
	var node := Node3D.new()
	add_child(node)
	node.global_position = world
	var tor := TorusMesh.new()
	tor.inner_radius = 3.6
	tor.outer_radius = 4.2
	tor.rings = 24
	tor.ring_segments = 6
	ShipBuilder.part(node, tor, FX.glow_mat(Color(0.3, 1.0, 0.6), 2.5), Vector3.ZERO, Vector3(90, 0, 0))
	props.append({"node": node, "kind": "ring", "done": false})
	rings_total += 1


func _start_chase(id: String) -> void:
	var w := _wingman(id)
	if w.is_empty() or w.gone:
		return
	var unit: String = CHASER[faction]
	var node := Units.build(unit, false)
	rail.add_child(node)
	var e := _unit_enemy(unit, node, {"kind": "chaser", "rel": w.pos + Vector3(0, 0, 8), "hp": 3, "radius": 2.4,
		"target": id, "fire_t": 2.0, "score": 2, "life": 0.0})
	node.position = e.rel
	w.chased_by = e
	_chat(id, "tail", 3, 12.0)


func _spawn_boss(id: String) -> void:
	var u := Units.info(id)
	var root := Units.build(id)
	rail.add_child(root)
	root.position = Vector3(0, 6, -280)
	boss = {"node": root, "unit": id, "name": u.name, "cores": [], "t": 0.0, "fire_t": 2.0, "dead": false, "max_hp": 0,
		"hurt_said": false}
	var glow: Color = Units.SHOT_COLOR[faction]
	for marker in Units.markers(root, "Core_"):
		# a pulsing shell over each weak point; it goes dark when the core is destroyed
		var shell := MeshInstance3D.new()
		shell.mesh = ShipBuilder.sphere(1.15, 12)
		var mat := FX.glow_mat(glow, 2.5).duplicate() as StandardMaterial3D
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(glow, 0.55)
		shell.material_override = mat
		marker.add_child(shell)
		var e := _add_enemy({"kind": "boss_core", "unit": id, "node": marker, "shell": shell, "hp": int(u.core_hp),
			"radius": 1.3 * float(u.scale) + 1.0, "in_rail": true, "score": 5, "boss": true})
		boss.cores.append(e)
		boss.max_hp += int(u.core_hp)
	_center("WARNING:  %s APPROACHING" % u.name, 3.0)
	_enemy_say("boss", 3, 10.0)


# =============================================================== frame update

func _physics_process(delta: float) -> void:
	if dead and finish_t < 0:
		return
	if in_intro:
		intro.step(delta)
		if intro.rolling:
			launch_ramp = minf(1.0, launch_ramp + delta / 2.5)
			_advance(SPEED * launch_ramp * delta)
		if hud:
			hud.queue_redraw()
		return
	launch_ramp = minf(1.0, launch_ramp + delta / 2.5)
	_update_player(delta)
	var move := SPEED * speed_mul * launch_ramp * delta
	if not boss.is_empty() and not boss.dead:
		move = SPEED * 0.55 * delta   # slow down for the boss fight
	if finish_t >= 0.0:
		move = SPEED * 1.5 * delta
	_advance(move)
	_run_events()
	_update_enemies(delta)
	_update_lasers(delta)
	if wreck:
		_update_crashes(delta)
	_update_props()
	_update_squad(delta)
	_update_boss(delta)
	_update_banter(delta)
	hurt_flash = maxf(0.0, hurt_flash - delta * 2.0)
	for k in chat_cd:
		chat_cd[k] -= delta
	kill_streak_t -= delta
	if kill_streak_t <= 0.0:
		streak = 0
	if center_t > 0.0:
		center_t -= delta
		center_msg.modulate.a = clampf(center_t * 2.0, 0.0, 1.0)
	if finish_t >= 0.0:
		finish_t += delta
		if finish_t > 6.0 and not done:
			done = true
			_show_results()
	if hud:
		hud.queue_redraw()


func _advance(move: float) -> void:
	dist += move
	rail.position.z -= move
	rail.position.x = sin(dist * 0.0011) * 25.0
	if scenery:
		scenery.advance(dist)
		if scenery.has_method("rail_y"):
			rail.position.y = scenery.rail_y(dist)
	if mission == 1 and not new_look and dist >= cloud_at:
		cloud_at = dist + randf_range(70.0, 140.0)
		_spawn_cloud()
	if in_intro:
		_update_props()


func _unhandled_input(event: InputEvent) -> void:
	if in_intro and (event.is_action_pressed("fire") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		intro.skip()


func _update_player(delta: float) -> void:
	var input := Vector2(Input.get_axis("fly_left", "fly_right"), Input.get_axis("fly_down", "fly_up"))
	var want_fire := Input.is_action_pressed("fire")
	if autopilot:
		var t := _nearest_enemy(rail.global_position + Vector3(p.x, p.y, 0), 170.0)
		if not t.is_empty():
			var rel: Vector3 = t.node.global_position - rail.global_position
			input = Vector2(clampf((rel.x - p.x) * 0.2, -1, 1), clampf((rel.y - p.y) * 0.2, -1, 1))
		for pr in props:
			# a ring coming up soon wins over shooting
			var ahead: float = rail.global_position.z - pr.node.global_position.z
			if pr.kind == "ring" and not pr.done and ahead > 0.0 and ahead < 160.0:
				var rr: Vector3 = pr.node.global_position - rail.global_position
				input = Vector2(clampf((rr.x - p.x) * 0.3, -1, 1), clampf((rr.y - p.y) * 0.3, -1, 1))
		want_fire = true
	if dead:
		input = Vector2.ZERO
		want_fire = false
	pv = pv.lerp(input * steer, clampf(delta * 6.0, 0, 1))
	p += pv * delta
	p.x = clampf(p.x, -box_x, box_x)
	p.y = clampf(p.y, BOX_Y_LOW, BOX_Y_HIGH)
	player.position = Vector3(p.x, p.y, 0)
	# boost and brake
	speed_mul = lerpf(speed_mul, 1.0, delta * 2.0)
	if Input.is_action_pressed("boost") and boost > 0.05 and not dead:
		speed_mul = lerpf(speed_mul, 1.7, delta * 4.0)
		boost -= delta * boost_drain
	elif Input.is_action_pressed("brake") and boost > 0.05 and not dead:
		speed_mul = lerpf(speed_mul, 0.5, delta * 4.0)
		boost -= delta * boost_drain
	else:
		boost = minf(1.0, boost + delta * 0.2)
	ShipBuilder.set_thrust(player_ship, lerpf(0.45, 1.0, clampf((speed_mul - 0.5) * 2.0, 0.0, 1.0)) if speed_mul < 1.0 else speed_mul * 1.1)
	ShipBuilder.set_damage(player_ship, Game.pilot, shield / max_shield)
	if Input.is_action_just_pressed("boost") and boost > 0.2:
		Audio.play("boost", -6.0)
	# barrel roll
	if roll_t <= 0.0 and not dead:
		if Input.is_action_just_pressed("roll_left"):
			roll_t = 0.5
			roll_dir = 1.0
			Audio.play("roll", -6.0)
		elif Input.is_action_just_pressed("roll_right"):
			roll_t = 0.5
			roll_dir = -1.0
			Audio.play("roll", -6.0)
	var bank := clampf(-pv.x * 0.045, -0.8, 0.8)
	if roll_t > 0.0:
		roll_t -= delta
		bank += roll_dir * TAU * (1.0 - roll_t / 0.5)
	player_ship.rotation = Vector3(clampf(pv.y * 0.025, -0.45, 0.45), clampf(-pv.x * 0.012, -0.3, 0.3), bank)
	# camera follows partly, so the edges of the box are still reachable
	cam.position = Vector3(p.x * 0.55, p.y * 0.5 + 3.0, 14.0)
	cam.look_at(rail.global_position + Vector3(p.x * 0.75, p.y * 0.6 + 1.0 + _lift(-60.0) * 0.5, -40), Vector3.UP)
	cam.rotate_object_local(Vector3.FORWARD, clampf(pv.x * 0.004, -0.08, 0.08))
	_shake_camera(delta)
	# fire
	# your pilot's own weapon: the gun decides when shots leave (rate, bursts, which muzzle) from your fire_gap
	if gun == null:
		gun = Weapons.Gun.new(Game.pilot, player_ship)
	for s in gun.step(delta, want_fire and not dead, fire_gap):
		_fire_weapon(gun, s, _aim_dir(), "player")
		fired += 1
	shots = ceili(fired * 0.5)
	if not gun.sfx.is_empty():
		Audio.play(gun.sfx[0], gun.sfx[1], gun.sfx[2])


## Where the guns point: straight ahead, tilted a little by how you are steering.
func _aim_dir() -> Vector3:
	return Vector3(pv.x * 0.012 + p.x * 0.004, pv.y * 0.012 + p.y * 0.003 + _lift(-120.0) / 120.0, -1.0).normalized()


func _fire_laser(from: Vector3, dir: Vector3, color: Color, friendly: bool, owner_id: String) -> void:
	var n := FX.laser(color) if friendly else FX.bolt(color)
	add_child(n)
	n.global_position = from
	if dir.length() > 0.01:
		n.look_at(from + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var spd := 260.0 if friendly else 70.0
	var base := Vector3(0, 0, -SPEED * speed_mul) if friendly else Vector3.ZERO
	lasers.append({"node": n, "pos": from, "vel": dir * spd + base, "life": 1.6 if friendly else 5.0,
		"friendly": friendly, "owner": owner_id})


## One shot of a pilot's own weapon (see weapons.gd): leaves the gun's muzzle along aim and joins the lasers list.
func _fire_weapon(from_gun: Weapons.Gun, s: Dictionary, aim: Vector3, owner_id: String) -> void:
	lasers.append(from_gun.launch(rail, s, aim, Vector3(0, 0, -SPEED * speed_mul), owner_id))


## Rumble from things falling down nearby.
func _shake_camera(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 0.9)
	if shake > 0.0:
		var t := Time.get_ticks_msec() * 0.001
		var a := shake * shake * 0.5
		cam.position += Vector3(sin(t * 47.0), sin(t * 59.0 + 1.0), 0.0) * a
		cam.rotate_object_local(Vector3.FORWARD, sin(t * 41.0) * a * 0.05)


## Ships against buildings: you bounce off and break what you hit, enemy ships plow through, and shot-down ones crash.
func _update_crashes(delta: float) -> void:
	bump_cd = maxf(0.0, bump_cd - delta)
	var pp := player.global_position
	if not dead and wreck.hit_body(pp, 1.5, Vector3(pv.x, pv.y, -SPEED * speed_mul), 99.0 if bump_cd <= 0.0 else 0.0):
		if bump_cd <= 0.0:
			bump_cd = 0.7
			shake = 0.8
			_hurt(14.0)
			FX.explode(self, pp + Vector3(signf(p.x) * 1.5, 0, -2), 1.0)
		if absf(p.x) > 13.0:
			pv.x = -signf(p.x) * 26.0
	for e in enemies:
		if e.kind == "drone" and e.hp > 0:
			var ep: Vector3 = e.node.global_position
			if absf(ep.x - rail.position.x) > 17.0 and e.t > e.get("ram_t", 0.0) and wreck.hit_body(ep, e.radius * 0.5, Vector3(0, 0, -40)):
				e["ram_t"] = e.t + 0.6
	for i in range(crashers.size() - 1, -1, -1):
		var c: Dictionary = crashers[i]
		c.t += delta
		c.vel.y -= 9.0 * delta
		var n: Node3D = c.node
		n.global_position += c.vel * delta
		n.rotate_object_local(Vector3.FORWARD, c.spin * delta)
		n.rotate_y(c.spin * 0.3 * delta)
		c.puff -= delta
		if c.puff <= 0.0:
			c.puff = 0.09
			wreck.puff(n.global_position, 1.5, 0.9, c.t < 0.5, Color(0.2, 0.19, 0.2) if c.t >= 0.5 else Color(1, 0.8, 0.5), 1)
		var at := n.global_position
		if wreck.hit_body(at, 2.0, c.vel, 99.0) or at.y < _ground_y(at.x, at.z) + 1.0 or c.t > 4.0:
			FX.explode(self, at, 2.2)
			wreck.puff(at, 7.0, 1.0, true, Color(1, 0.8, 0.5), 3)
			Audio.play("boom", -5.0, 0.8)
			n.queue_free()
			crashers.remove_at(i)


## A shot-down enemy ship tumbles toward the nearest building instead of just vanishing.
func _crash(e: Dictionary) -> void:
	var n: Node3D = e.node
	var from := n.global_position
	var side := signf(from.x - rail.position.x)
	if side == 0.0:
		side = 1.0
	n.reparent(self, true)
	var goal := Vector3(rail.position.x + side * 30.0, GROUND_Y + randf_range(8.0, 24.0), from.z - randf_range(30.0, 70.0))
	crashers.append({"node": n, "vel": (goal - from) / 1.1 + Vector3(0, 5.0, 0), "t": 0.0, "spin": randf_range(4.0, 8.0) * side, "puff": 0.0})


func _update_lasers(delta: float) -> void:
	var player_pos := player.global_position
	for i in range(lasers.size() - 1, -1, -1):
		var l: Dictionary = lasers[i]
		var was: Vector3 = l.pos
		if l.has("w"):
			# a pilot's weapon: it may weave, spin, grow, speed up or steer
			Weapons.move(l, delta, enemies)
		else:
			l.pos += l.vel * delta
			l.node.global_position = l.pos
		l.life -= delta
		var gone: bool = l.life <= 0.0
		if wreck and not gone and wreck.hit_shot(was, l.pos, float(l.get("damage", 1)) if l.friendly else float(l.get("blast", 1.5)), Color(1.0, 0.75, 0.4) if l.friendly else shot_color):
			gone = true
		if l.friendly:
			for e in enemies:
				if e.hp > 0 and Weapons.touches(l, e):
					_damage_enemy(e, l.get("damage", 1), l.owner)
					# the hit effect, plus splash and chain damage; those extra hits do not count toward accuracy
					var extra := Weapons.impact(rail, l, e, enemies, _damage_enemy)
					if l.owner == "player":
						hits -= extra
					gone = gone or l.pierce < 0   # piercing shots keep going
					break
		else:
			if not dead and l.pos.distance_to(player_pos) < 1.8:
				if roll_t > 0.0:
					# the barrel roll bats the shot away
					l.vel = -l.vel * 1.5 + Vector3(randf_range(-20, 20), 20, 0)
					l.friendly = true
					l.owner = "player"
					Audio.play("chirp", -6.0, 0.7)
				else:
					_hurt(8.0)
					gone = true
			elif l.pos.z > rail.global_position.z + 30:
				gone = true
			else:
				for w in wingmen:
					if not w.gone and l.pos.distance_to(w.node.global_position) < 2.0:
						w.hp -= 6.0
						gone = true
						_check_wingman(w)
						break
		if gone:
			l.node.queue_free()
			lasers.remove_at(i)


func _hurt(amount: float) -> void:
	if god:
		return
	shield -= amount
	hurt_flash = 1.0
	Audio.play("hurt", -4.0)
	if shield < max_shield * 0.35 and not said.has("low"):
		said["low"] = true
		_chat_any("lead_hurt", 2, 5.0, 0.0)
		_enemy_say("lead_hit", 1, 6.0)
	elif shield > max_shield * 0.6:
		said.erase("low")
	if shield <= 0.0 and not dead:
		shield = 0.0
		dead = true
		FX.explode(rail, player.global_position, 2.5)
		Audio.play("big_boom")
		player.visible = false
		_chat_any("lead_down", 3, 6.0, 0.0)
		_enemy_say("victory", 3, 8.0)
		get_tree().create_timer(4.0).timeout.connect(_show_failed)


func _check_wingman(w: Dictionary) -> void:
	if w.hp <= 0.0 and not w.gone:
		w.gone = true
		_chat(w.id, "retreat", 3, 10.0)
		if chat_cd.get("enemy_gloat", 0.0) <= 0.0:
			chat_cd["enemy_gloat"] = 30.0
			said.erase("enemy_wing_down")
			_enemy_say("wing_down", 2, 8.0)


func _damage_enemy(e: Dictionary, amount: int, by: String) -> void:
	e.hp -= amount
	if by == "player":
		hits += 1
	Audio.play("hit", -12.0)
	if e.hp > 0:
		if e.kind == "boss_core":
			e.shell.scale = Vector3.ONE * 1.3
		elif e.get("big", false) or e.kind == "carrier":
			e.node.scale = Vector3.ONE * 1.08
		return
	var size: float = clampf(e.radius / 2.2, 0.8, 3.0)
	if e.kind == "boss_core":
		# the weak point burns out: the shell goes dark and smokes
		var burnt := StandardMaterial3D.new()
		burnt.albedo_color = Color(0.08, 0.07, 0.06)
		burnt.roughness = 1.0
		e.shell.material_override = burnt
		e.shell.scale = Vector3.ONE
		FX.explode(rail, e.node.global_position, 2.2)
	else:
		FX.explode(rail if e.in_rail else self, e.node.global_position, size)
		if wreck and e.kind == "drone" and crashers.size() < 5 and randf() < 0.7:
			_crash(e)
			e["crashing"] = true
		else:
			e.node.visible = false
	Audio.play("big_boom" if e.kind == "carrier" else "boom", -4.0)
	if e.kind == "chaser":
		var w := _wingman(e.target)
		if not w.is_empty():
			w.chased_by = {}
			if not w.gone:
				_chat(e.target, "saved", 2, 6.0)
	if e.kind == "carrier":
		_center("%s DESTROYED" % str(Units.info(e.unit).name).to_upper(), 2.0)
	if by == "player":
		kills += 1
		streak += 1
		kill_streak_t = 3.0
		if streak == 4:
			_chat_any("nice", 1, 3.0, 25.0)
	elif _wingman(by).size() > 0:
		# a wingman got one: now and then they brag about it on the radio
		wing_kills[by] = wing_kills.get(by, 0) + 1
		if wing_kills[by] <= 3 and chat_cd.get("kill", 0.0) <= 0.0 and randf() < 0.6:
			chat_cd["kill"] = 9.0
			_chat(by, "kill", 1, 2.5)


func _update_enemies(delta: float) -> void:
	var rz := rail.global_position.z
	var player_pos := player.global_position
	var player_rel := Vector3(p.x, p.y, 0)
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var remove := false
		if e.hp <= 0:
			remove = true
		elif e.kind == "drone":
			remove = _update_air(e, delta, player_pos, player_rel)
		elif e.kind == "carrier":
			remove = _update_carrier(e, delta, player_pos)
		elif e.kind == "chaser":
			var w := _wingman(e.target)
			if w.is_empty() or w.gone:
				e.rel = e.rel + Vector3(0, 0, 40) * delta
			else:
				e.rel = e.rel.lerp(w.pos + Vector3(sin(e.life * 2.0) * 2.0, 0.5, 9.0), clampf(delta * 1.4, 0, 1))
				e.life += delta
				e.fire_t -= delta
				if e.fire_t <= 0.0 and e.life > 2.0:
					e.fire_t = 1.6
					w.hp -= 9.0
					Audio.play("enemy_shot", -10.0)
					_check_wingman(w)
					if w.hp < w.max_hp * 0.5 and not w.gone and not said.has("help2" + w.id):
						said["help2" + w.id] = true
						_chat(w.id, "hurry", 3, 5.0)
			e.node.position = e.rel + Vector3(0, _lift(e.rel.z), 0)
			if e.rel.z > 40.0:
				remove = true
		elif e.kind == "ground":
			var tp: Vector3 = e.node.global_position
			e.node.global_position = tp + e.vel * delta
			e.t += delta
			e.node.position.y = _ground_y(e.node.position.x, e.node.position.z) + absf(sin(e.t * 6.0)) * 0.08
			var ahead := rz - tp.z
			_enemy_fire(e, delta, player_pos, ahead > 30.0 and ahead < 210.0)
			if tp.z > rz + 30.0:
				remove = true
		elif e.kind == "raider":
			remove = _update_raider(e, delta, player_pos, rz)
		elif e.kind == "turret":
			var tp: Vector3 = e.node.global_position
			var ahead := rz - tp.z
			_enemy_fire(e, delta, player_pos, ahead > 30.0 and ahead < 200.0)
			if tp.z > rz + 30.0:
				remove = true
		elif e.kind == "mine":
			var tp: Vector3 = e.node.global_position
			e.t += delta
			e.node.scale = Vector3.ONE * (1.0 + 0.15 * sin(e.t * 8.0))
			if tp.distance_to(player_pos) < e.radius + 1.0 and not dead:
				_hurt(10.0)
				e.hp = 0
				FX.explode(self, tp, 1.2, shot_color)
			if tp.z > rz + 30.0:
				remove = true
		if remove:
			if is_instance_valid(e.node) and e.kind != "boss_core" and not e.has("crashing"):
				e.node.queue_free()
			enemies.remove_at(i)


## Enemy ships that circle over a place and blast its buildings, whether you are there yet or not.
func spawn_raid(center: Vector3, units: Array, reach: float, height: float) -> void:
	for i in units.size():
		var node := Units.build(units[i])
		add_child(node)
		_unit_enemy(units[i], node, {"kind": "raider", "in_rail": false, "c": center, "r": reach * randf_range(0.6, 1.0), "a": TAU * i / units.size(),
			"w": (1.0 if i % 2 == 0 else -1.0) * randf_range(0.45, 0.75), "h": height * randf_range(0.75, 1.25), "blast_t": randf_range(0.5, 2.5), "out": 0.0})
		node.global_position = center + Vector3(0, height, 0)


func _update_raider(e: Dictionary, delta: float, player_pos: Vector3, rz: float) -> bool:
	var n: Node3D = e.node
	var ahead: float = rz - e.c.z
	e.a += e.w * delta
	if ahead < 95.0:
		e.out += delta * 26.0            # they scatter upward as you come through
	var was := n.global_position
	n.global_position = e.c + Vector3(cos(e.a) * (e.r + e.out), e.h + sin(e.a * 1.7) * 4.0 + e.out, sin(e.a) * e.r * 0.9)
	var v := (n.global_position - was) / maxf(delta, 0.001)
	if v.length() > 1.0:
		n.rotation = Vector3(clampf(-v.y * 0.02, -0.4, 0.4), lerp_angle(n.rotation.y, atan2(v.x, v.z), clampf(delta * 5.0, 0.0, 1.0)), -0.45 * signf(e.w))
	e.blast_t -= delta
	if e.blast_t <= 0.0 and ahead > 40.0 and ahead < 460.0 and wreck and finish_t < 0.0:
		e.blast_t = randf_range(0.9, 2.2)
		var at := wreck.raid_target(e.c)
		if at != Vector3.INF:
			_fire_laser(n.global_position, (at - n.global_position).normalized(), shot_color, false, "raid")
			lasers[-1].vel *= 2.0
			lasers[-1]["blast"] = 9.0
			Audio.play("enemy_shot", -16.0, 0.6)
	_enemy_fire(e, delta, player_pos, ahead > 40.0 and ahead < 170.0)
	return rz - n.global_position.z < -30.0


## One flying enemy for one frame. Returns true when it has gone past and should be removed.
func _update_air(e: Dictionary, delta: float, player_pos: Vector3, player_rel: Vector3) -> bool:
	e.t += delta
	var r: Vector3 = e.rel
	var firing := r.z < -40.0 and r.z > -190.0
	match e.pattern:
		"swarm":
			r.z += 40.0 * delta
			r.x += sin(e.t * 3.1 + r.y) * 14.0 * delta
			r.y += cos(e.t * 2.7 + r.x * 0.1) * 6.0 * delta
		"sweep":
			r.z += 34.0 * delta
			r.x = lerpf(r.x, sin(e.t * 1.3) * 16.0, delta * 1.5)
		"vee":
			r.z += 34.0 * delta
			r.y += sin(e.t * 2.0) * 3.0 * delta
		"line":
			r.z += 34.0 * delta
			r.x += sin(e.t * 1.7) * 6.0 * delta
		"dive":
			# swoop down from above at where you are, then keep going
			r.z += 62.0 * delta
			if r.z < -50.0:
				r.x = lerpf(r.x, player_rel.x, delta * 1.2)
				r.y = lerpf(r.y, player_rel.y, delta * 1.4)
		"heavy", "sniper":
			# fly in, park ahead of you for a while, fire hard, then leave
			var hold_z := -95.0 if e.pattern == "heavy" else -150.0
			if r.z < hold_z or e.hold_t <= 0.0:
				r.z += (38.0 if e.hold_t > 0.0 else 30.0) * delta
			else:
				e.hold_t -= delta
				r.x = lerpf(r.x, player_rel.x + sin(e.t * 0.8) * 8.0, delta * 0.6)
				r.y = lerpf(r.y, clampf(player_rel.y + 3.0, -2.0, 10.0), delta * 0.6)
			firing = r.z > -200.0
		"bomber":
			r.z += 26.0 * delta
			r.x += sin(e.t * 0.7) * 4.0 * delta
		"mines":
			r.z += 24.0 * delta
			r.x += sin(e.t * 1.1) * 5.0 * delta
			e["mine_t"] = e.get("mine_t", 1.0) - delta
			if e.mine_t <= 0.0 and r.z > -200.0 and r.z < -30.0:
				e.mine_t = 1.4
				_drop_mine(e.node.global_position + Vector3(0, -1.5, 0))
		_:
			r.z += 34.0 * delta
	e.rel = r
	var prev: Vector3 = e.node.position
	e.node.position = r + Vector3(0, _lift(r.z), 0)
	var v: Vector3 = (e.node.position - prev) / maxf(delta, 0.001)
	e.node.rotation = Vector3(clampf(-v.y * 0.02, -0.5, 0.5), clampf(v.x * 0.01, -0.4, 0.4), clampf(-v.x * 0.03, -0.6, 0.6))
	if e.pattern != "mines":
		_enemy_fire(e, delta, player_pos, firing)
	return r.z > 25.0


func _drop_mine(world: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = ShipBuilder.sphere(0.9, 10)
	node.material_override = FX.glow_mat(shot_color, 3.0)
	add_child(node)
	node.global_position = world
	_add_enemy({"kind": "mine", "node": node, "hp": 1, "radius": 1.4, "in_rail": false, "score": 0, "t": randf()})


func _update_carrier(e: Dictionary, delta: float, player_pos: Vector3) -> bool:
	e.life += delta
	var r: Vector3 = e.rel
	if e.life < 34.0:
		r.z = lerpf(r.z, -125.0, delta * 0.5)
		r.x = sin(e.life * 0.35) * 10.0
		r.y = 7.0 + sin(e.life * 0.6) * 2.0
		e.spawn_t -= delta
		if e.spawn_t <= 0.0 and r.z > -170.0:
			e.spawn_t = 3.0
			var minion: String = Units.info(e.unit).spawn
			for k in 3:
				var node := Units.build(minion)
				rail.add_child(node)
				var rel := r + Vector3(randf_range(-6, 6), randf_range(-3, 3), 6)
				node.position = rel
				_unit_enemy(minion, node, {"kind": "drone", "rel": rel, "pattern": "swarm", "hold_t": 0.0,
					"fire_t": randf_range(1.5, 3.0)})
		_enemy_fire(e, delta, player_pos, true)
	else:
		# it gives up and climbs away
		r.y += 14.0 * delta
		r.z -= 20.0 * delta
	e.rel = r
	e.node.position = r + Vector3(0, _lift(r.z), 0)
	e.node.scale = e.node.scale.lerp(Vector3.ONE, delta * 6.0)
	return e.life > 44.0


func _enemy_fire(e: Dictionary, delta: float, player_pos: Vector3, allowed: bool) -> void:
	e.fire_t -= delta
	if e.fire_t > 0.0 or dead or finish_t >= 0.0:
		return
	var heavy: bool = e.get("pattern", "") in ["heavy", "sniper"] or e.kind == "carrier"
	e.fire_t = randf_range(2.2, 4.5) if e.kind == "drone" and not heavy else randf_range(1.3, 2.6)
	if not allowed:
		return
	var from: Vector3 = e.node.global_position + e.get("aim_off", Vector3.ZERO)
	# aim a little ahead of where you will be (the rail keeps moving)
	var lead := player_pos + Vector3(0, 0, -SPEED * speed_mul * 0.9)
	var dir := (lead - from).normalized()
	var shots_fired := 3 if (e.get("spread", false) or e.get("pattern", "") == "bomber" or e.kind == "carrier") else 1
	for k in shots_fired:
		var d := dir
		if shots_fired > 1:
			d = (dir + Vector3((k - 1) * 0.06, 0, 0)).normalized()
		_fire_laser(from, d, shot_color, false, "enemy")
		lasers[-1].vel += Vector3(0, 0, -SPEED * speed_mul)
		if e.get("pattern", "") == "sniper":
			lasers[-1].vel = d * 120.0 + Vector3(0, 0, -SPEED * speed_mul)
	Audio.play("enemy_shot", -14.0)


func _update_props() -> void:
	var rz := rail.global_position.z
	var pp := player.global_position
	for i in range(props.size() - 1, -1, -1):
		var pr: Dictionary = props[i]
		var np: Vector3 = pr.node.global_position
		if pr.kind == "ring" and not pr.done and absf(np.z - pp.z) < 2.0:
			pr.done = true
			if Vector2(np.x - pp.x, np.y - pp.y).length() < 4.0:
				rings_passed += 1
				shield = minf(max_shield, shield + max_shield * 0.1)
				Audio.play("ring", -4.0)
				_center("RING %d / %d   +SHIELD" % [rings_passed, rings_total], 1.2)
		if pr.kind == "pillar" and not dead and not in_intro:
			var dx := absf(np.x - pp.x)
			var dz := absf(np.z - pp.z)
			if dx < 2.8 and dz < 2.8 and pp.y < np.y + pr.h:
				_hurt(12.0)
				pr.kind = "pillar_hit"
		if pr.kind == "gate" and not pr.done and absf(np.z - pp.z) < 1.5:
			pr.done = true
			if absf(pp.x - np.x) < pr.half_w:
				var hit := false
				for by in pr.bars:
					if absf(pp.y - by) < 1.1:
						hit = true
				if hit:
					_hurt(15.0)
					_center("LASER GATE!", 1.0)
				else:
					Audio.play("ring", -10.0, 1.4)
		if np.z > rz + 30.0:
			pr.node.queue_free()
			props.remove_at(i)


func _update_boss(delta: float) -> void:
	if boss.is_empty() or boss.dead:
		return
	boss.t += delta
	var n: Node3D = boss.node
	var target_z := -110.0
	var hover: float = float(Units.info(boss.unit).get("hover_y", 8.0))
	n.position = Vector3(sin(boss.t * 0.45) * 12.0, hover + sin(boss.t * 0.8) * 2.0 + _lift(-110.0), lerpf(n.position.z, target_z, delta * 0.5))
	n.rotation.z = sin(boss.t * 0.45) * -0.08
	var alive := 0
	for c in boss.cores:
		if c.hp > 0:
			alive += 1
			var pulse := 1.0 + 0.08 * sin(boss.t * 5.0 + c.node.position.x)
			c.shell.scale = c.shell.scale.lerp(Vector3.ONE * pulse, delta * 6.0)
	if alive <= boss.cores.size() / 2 and not boss.hurt_said:
		boss.hurt_said = true
		_enemy_say("boss_hurt", 3, 8.0)
	boss.fire_t -= delta
	if boss.fire_t <= 0.0 and not dead:
		boss.fire_t = 1.5 if alive > 1 else 0.9
		for c in boss.cores:
			if c.hp > 0:
				var from: Vector3 = c.node.global_position
				var lead := player.global_position + Vector3(randf_range(-4, 4), randf_range(-2, 2), -SPEED * 0.55 * 0.9)
				_fire_laser(from, (lead - from).normalized(), shot_color, false, "enemy")
				lasers[-1].vel += Vector3(0, 0, -SPEED * 0.55)
		Audio.play("enemy_shot", -8.0, 0.7)
	if alive == 0:
		boss.dead = true
		# a chain of blasts across the hull, then it's gone (the tween belongs to the boss, so it stops if you leave)
		var tw := n.create_tween()
		for k in 8:
			var off := Vector3(randf_range(-15, 15), randf_range(-4, 6), randf_range(-6, 6))
			tw.tween_callback(func(): FX.explode(rail, n.global_position + off, 3.0))
			tw.tween_interval(0.25)
		tw.tween_callback(n.queue_free)
		Audio.play("big_boom")
		finish_t = 0.0
		_enemy_say("boss_die", 3, 10.0)
		comm.say("control", Game.chatter_text("control", "m%d_win" % mission), Game.chatter_voice("control", "m%d_win" % mission),
			0.6, 2, 15.0)
		var said_win := 0
		for w in wingmen:
			if not w.gone and said_win < 1:
				said_win += 1
				_chat(w.id, "win", 2, 15.0)
		Game.unlocked = maxi(Game.unlocked, mission + 1)
		Game.save_settings()


func _nearest_enemy(from: Vector3, max_ahead: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for e in enemies:
		if e.hp <= 0 or e.kind == "mine":
			continue
		var pos: Vector3 = e.node.global_position
		var ahead := from.z - pos.z
		if ahead < 8.0 or ahead > max_ahead:
			continue
		var d := pos.distance_to(from)
		if d < best_d:
			best_d = d
			best = e
	return best


# =============================================================== UI

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	hud = preload("res://scripts/hud.gd").new()
	hud.mission = self
	ui_layer.add_child(UI.full(hud))
	comm = CommBox.new()
	ui_layer.add_child(comm)
	center_msg = UI.label("", 40, Color(1, 1, 1), true, 10, Color(0, 0, 0, 0.8))
	center_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_msg.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center_msg.offset_left = -600
	center_msg.offset_right = 600
	center_msg.offset_top = -170
	center_msg.offset_bottom = -110
	ui_layer.add_child(center_msg)
	add_child(UI.PauseCatcher.new(_toggle_pause))
	overlay = Control.new()
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	ui_layer.add_child(UI.full(overlay))
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _center(text: String, secs: float) -> void:
	center_msg.text = text
	center_t = secs


func _toggle_pause() -> void:
	if in_intro:
		intro.skip()
		return
	if not done and not dead:
		if get_tree().paused:
			_close_overlay()
		else:
			_show_menu("PAUSED", [["Resume", _close_overlay], ["Restart mission", _restart],
				["Quit to menu", func(): Game.go("main_menu")]])


func _close_overlay() -> void:
	for c in overlay.get_children():
		c.queue_free()
	get_tree().paused = false


func _restart() -> void:
	Game.go("mission")


func _show_menu(title: String, items: Array, lines: Array = []) -> void:
	get_tree().paused = true
	for c in overlay.get_children():
		c.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0.05, 0.7)
	overlay.add_child(UI.full(dim))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	overlay.add_child(UI.full(col))
	var t := UI.label(title, 52, Color.WHITE, true, 10, Color.BLACK)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	for line in lines:
		var l := UI.label(line, 20, Color(0.85, 0.9, 1.0))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	col.add_child(UI.spacer(16))
	var first: Button = null
	for it in items:
		var b := UI.button(it[0], 24, UI.box(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.2), 1, 6, 18),
			UI.box(Color(0.3, 0.9, 1.0, 0.3), Color(0.4, 0.95, 1.0), 2, 6, 18), Color(0.85, 0.9, 1.0), Color.WHITE, true)
		b.custom_minimum_size = Vector2(340, 48)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(it[1])
		col.add_child(b)
		if first == null:
			first = b
	if first:
		first.grab_focus.call_deferred()


func _show_failed() -> void:
	_show_menu("MISSION FAILED", [["Try again", _restart], ["Mission select", func(): Game.go("briefing")],
		["Main menu", func(): Game.go("main_menu")]], ["The squad pulls back to regroup."])


func _show_results() -> void:
	var acc := 0.0 if shots == 0 else 100.0 * hits / (shots * 2.0)
	var squad_txt := []
	for w in wingmen:
		squad_txt.append("%s %s" % [Game.character(w.id).callsign, "OK" if not w.gone else "retreated"])
	var lines := [
		"Enemies down: %d     Hits: %d     Accuracy: %d%%" % [kills, hits, roundi(acc)],
		"Shield left: %d%%     Rings: %d / %d" % [roundi(100.0 * shield / max_shield), rings_passed, rings_total],
		"Squad: " + ",  ".join(squad_txt),
	]
	if mission == 1 and rings_passed == rings_total:
		lines.append("All rings! A hidden route is open (forking paths come in the full game).")
	Game.last_result = {"mission": mission, "kills": kills, "hits": hits, "rings": rings_passed}
	var items := []
	if mission == 1:
		items.append(["Next: Mission 2", func():
			Game.mission_id = 2
			Game.go("squad_select")])
	items.append(["Mission select", func(): Game.go("briefing")])
	items.append(["Main menu", func(): Game.go("main_menu")])
	_show_menu("MISSION COMPLETE", items, lines)
