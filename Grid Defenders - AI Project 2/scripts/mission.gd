extends Node3D
## An on-rails mission. The squad flies forward on a fixed path ("the rail"); you steer inside a box on screen,
## shoot, barrel-roll to bat away shots, and look after your wingmen. Mission 1 and 2 share this script and differ
## in their scenery and event list (see _events_m1 / _events_m2).

const SPEED := 55.0
const BOX_X := 13.0
const BOX_Y_LOW := -6.0
const BOX_Y_HIGH := 9.0
const GROUND_Y := -11.0
const FIRE_GAP := 0.12

var mission := 1
var rail: Node3D
var cam: Camera3D
var player: Node3D
var player_ship: Node3D
var p := Vector2.ZERO            # player spot inside the box (rail space)
var pv := Vector2.ZERO
var dist := 0.0                  # how far along the rail
var speed_mul := 1.0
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
var shots := 0
var hits := 0
var kills := 0
var rings_passed := 0
var rings_total := 0
var hurt_flash := 0.0
var dead := false
var done := false
var finish_t := -1.0

var lasers: Array = []            # {node, pos, vel, life, friendly, in_rail}
var enemies: Array = []           # see _spawn_*
var props: Array = []             # world scenery and rings
var wingmen: Array = []           # {id, node, home, pos, hp, gone, chased_by}
var events: Array = []
var ev_i := 0
var boss: Dictionary = {}
var mission_len := 7600.0
var said: Dictionary = {}
var chat_cd: Dictionary = {}     # moment -> seconds until that kind of small talk may be said again
var wing_kills: Dictionary = {}  # wingman id -> kills (only the first few get a radio brag)
var kill_streak_t := 0.0
var streak := 0

var comm: CommBox
var hud: Control
var overlay: Control
var center_msg: Label
var center_t := 0.0

# test hooks
var autopilot := false
var god := false


func _ready() -> void:
	mission = Game.mission_id if Game.mission_id > 0 else 1
	autopilot = OS.get_cmdline_user_args().has("--autopilot")
	god = autopilot
	_apply_stats()
	_build_world()
	_build_squad()
	_build_ui()
	events = _events_m1() if mission == 1 else _events_m2()
	Audio.play_music("res://assets/music/mission.ogg", -2.0)
	_center("MISSION %d:  %s" % [mission, "LUNAR GATE" if mission == 1 else "ATLANTIC WALL"], 3.0)


## Your ship's stats change how it flies: armor = shield, handling = steering, firepower = fire rate,
## speed = how long boost and brake last.
func _apply_stats() -> void:
	var s := Game.stats(Game.pilot)
	max_shield = 70.0 + 12.0 * s.armor
	shield = max_shield
	steer = 16.0 + 2.6 * s.handling
	fire_gap = 0.15 - 0.012 * s.firepower
	boost_drain = 0.62 - 0.07 * s.speed


# =============================================================== world

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.glow_bloom = 0.05
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = false
	add_child(sun)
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
	if mission == 1:
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.0, 0.0, 0.02)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.35, 0.38, 0.5)
		e.ambient_light_energy = 0.6
		sun.rotation_degrees = Vector3(-35, 30, 0)
		sun.light_energy = 1.3
		ground_mat.albedo_color = Color(0.55, 0.55, 0.58)
	else:
		var sky := Sky.new()
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(0.18, 0.12, 0.35)
		sm.sky_horizon_color = Color(1.0, 0.55, 0.3)
		sm.ground_horizon_color = Color(0.9, 0.5, 0.3)
		sm.ground_bottom_color = Color(0.05, 0.1, 0.2)
		sky.sky_material = sm
		e.background_mode = Environment.BG_SKY
		e.sky = sky
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		e.fog_enabled = true
		e.fog_light_color = Color(0.85, 0.6, 0.55)
		e.fog_density = 0.0012
		e.fog_sky_affect = 0.3
		sun.rotation_degrees = Vector3(-12, 160, 0)
		sun.light_color = Color(1.0, 0.75, 0.55)
		sun.light_energy = 1.4
		ground_mat.albedo_color = Color(0.06, 0.2, 0.38)
		ground_mat.metallic = 0.2
		ground_mat.roughness = 0.55
		ground_mat.uv1_scale = Vector3.ONE * 0.03
	env.environment = e
	add_child(env)

	rail = Node3D.new()
	add_child(rail)
	# the ground follows the rail (its texture is locked to the world, so it still looks like you fly over it)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	ground.mesh = pm
	ground.material_override = ground_mat
	ground.position = Vector3(0, GROUND_Y, -300)
	rail.add_child(ground)

	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 1400.0
	rail.add_child(cam)
	player = Node3D.new()
	rail.add_child(player)
	player_ship = ShipBuilder.build(Game.pilot)
	player.add_child(player_ship)
	var fx := player_ship.get_node_or_null("ShipFX")
	if fx and fx.muzzles.size() >= 2:
		muzzle_x = clampf(absf(fx.muzzles[0].position.x - fx.muzzles[1].position.x) * 0.5, 0.35, 1.6)

	if mission == 1:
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


# =============================================================== squad

const FORMATION := [Vector3(-11, 1.5, -10), Vector3(11, 1.5, -10), Vector3(0, 7.5, -18)]


func _build_squad() -> void:
	for i in Game.squad.size():
		var id: String = Game.squad[i]
		var n := ShipBuilder.build(id)
		rail.add_child(n)
		var home: Vector3 = FORMATION[i % 3]
		n.position = home + Vector3(0, 0, 30)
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
		w.node.position = w.pos
		var vel: Vector3 = (w.pos - prev) / maxf(delta, 0.001)
		w.node.rotation = Vector3(clampf(vel.y * 0.03, -0.5, 0.5), 0, clampf(-vel.x * 0.05, -0.9, 0.9))
		ShipBuilder.set_thrust(w.node, (1.6 if not w.chased_by.is_empty() else 1.0) * speed_mul)
		# wingmen take shots at enemies ahead of them
		w.fire_t -= delta
		if w.fire_t <= 0.0:
			w.fire_t = randf_range(w.fire_gap * 0.6, w.fire_gap * 1.2)
			var tgt := _nearest_enemy(rail.global_position + w.pos, 160.0)
			if not tgt.is_empty() and tgt.kind != "boss_core":
				var from: Vector3 = rail.global_position + w.pos + Vector3(0, 0, -2)
				var aim: Vector3 = (tgt.node.global_position - from).normalized()
				_fire_laser(from, aim, Game.color_of(w.id), true, w.id)


# =============================================================== events / level script

func _events_m1() -> Array:
	mission_len = 7400.0
	var ev := [
		{"at": 60, "chat": [0, "start"]},
		{"at": 300, "flavor": [1, 2]},
		{"at": 560, "chat": [2, "warn"]},
		{"at": 650, "wave": "line", "n": 5},
		{"at": 1000, "wave": "vee", "n": 5},
		{"at": 1200, "rings": 5},
		{"at": 1400, "turrets": 4},
		{"at": 1700, "wave": "sweep", "n": 6},
		{"at": 2100, "rocks": 14},
		{"at": 2400, "chase": 1},
		{"at": 2650, "flavor": [0, 1]},
		{"at": 2700, "wave": "vee", "n": 7},
		{"at": 3100, "turrets": 6},
		{"at": 3300, "wave": "line", "n": 6},
		{"at": 3700, "pillars": 10},
		{"at": 4000, "chase": 2},
		{"at": 4250, "flavor": [2, 1]},
		{"at": 4300, "wave": "sweep", "n": 8},
		{"at": 4800, "rocks": 18},
		{"at": 5200, "wave": "vee", "n": 8},
		{"at": 5600, "turrets": 6},
		{"at": 5900, "chase": 0},
		{"at": 6300, "wave": "line", "n": 8},
		{"at": 7000, "chat": [0, "boss"]},
		{"at": 7300, "boss": "warden"},
	]
	for i in 5:
		ev.append({"at": 1250 + i * 900, "ring": true})
	ev.sort_custom(func(a, b): return a.at < b.at)
	return ev


func _events_m2() -> Array:
	mission_len = 8200.0
	var ev := [
		{"at": 60, "chat": [0, "start"]},
		{"at": 320, "flavor": [2, 2]},
		{"at": 540, "chat": [1, "warn"]},
		{"at": 600, "wave": "sweep", "n": 6},
		{"at": 900, "platforms": 4},
		{"at": 1300, "wave": "vee", "n": 7},
		{"at": 1700, "chase": 0},
		{"at": 2150, "flavor": [1, 1]},
		{"at": 2000, "platforms": 6},
		{"at": 2300, "wave": "line", "n": 8},
		{"at": 2700, "pillars": 12},
		{"at": 3000, "wave": "sweep", "n": 8},
		{"at": 3400, "chase": 1},
		{"at": 3650, "flavor": [0, 2]},
		{"at": 3800, "platforms": 6},
		{"at": 4200, "wave": "vee", "n": 9},
		{"at": 4600, "wave": "line", "n": 8},
		{"at": 5000, "chase": 2},
		{"at": 5400, "platforms": 8},
		{"at": 5900, "wave": "sweep", "n": 10},
		{"at": 6400, "pillars": 14},
		{"at": 6900, "wave": "vee", "n": 9},
		{"at": 7700, "chat": [1, "boss"]},
		{"at": 8000, "boss": "tidecrusher"},
	]
	for i in 4:
		ev.append({"at": 800 + i * 1600, "ring": true})
	ev.sort_custom(func(a, b): return a.at < b.at)
	return ev


func _run_events() -> void:
	while ev_i < events.size() and dist >= events[ev_i].at:
		var e: Dictionary = events[ev_i]
		ev_i += 1
		if e.has("chat"):
			_chat(_slot(e.chat[0]), e.chat[1], 2, 10.0)
		if e.has("flavor"):
			_say_voice(_slot(e.flavor[0]), e.flavor[1])
		if e.has("wave"):
			_spawn_wave(e.wave, e.n)
			if randf() < 0.35:
				_chat_any("warn", 1, 3.0, 20.0)
		if e.has("turrets"):
			for i in e.turrets:
				_spawn_turret(Vector3(_rail_x(260 + i * 45) + randf_range(-30, 30), GROUND_Y, rail.position.z - 260 - i * 45), false)
		if e.has("platforms"):
			for i in e.platforms:
				_spawn_turret(Vector3(_rail_x(260 + i * 50) + randf_range(-30, 30), GROUND_Y, rail.position.z - 260 - i * 50), true)
		if e.has("rocks"):
			for i in e.rocks:
				_spawn_rock(Vector3(_rail_x(240 + i * 22) + randf_range(-16, 16), randf_range(-5, 9), rail.position.z - 240 - i * 22))
		if e.has("pillars"):
			for i in e.pillars:
				_spawn_pillar(Vector3(_rail_x(260 + i * 40) + randf_range(-20, 20), GROUND_Y, rail.position.z - 260 - i * 40))
		if e.has("ring"):
			_spawn_ring(Vector3(_rail_x(300) + randf_range(-9, 9), randf_range(-2, 6), rail.position.z - 300))
		if e.has("chase"):
			_start_chase(_slot(e.chase))
		if e.has("boss"):
			_spawn_boss(e.boss)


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


# =============================================================== spawning

func _add_enemy(e: Dictionary) -> Dictionary:
	enemies.append(e)
	return e


func _spawn_wave(pattern: String, n: int) -> void:
	for i in n:
		var node := ShipBuilder.enemy_drone()
		rail.add_child(node)
		var rel := Vector3.ZERO
		var f := float(i) / maxf(1.0, n - 1.0) - 0.5
		match pattern:
			"line":
				rel = Vector3(f * 26.0, randf_range(0, 5), -230 - i * 8)
			"vee":
				rel = Vector3(f * 24.0, 2.0 + absf(f) * 8.0, -230 - absf(f) * 30)
			"sweep":
				rel = Vector3(-30 if i % 2 == 0 else 30, randf_range(-2, 7), -200 - i * 14)
		node.position = rel
		_add_enemy({"kind": "drone", "node": node, "rel": rel, "hp": 1, "radius": 2.0, "pattern": pattern,
			"t": randf() * 2.0, "fire_t": randf_range(1.0, 3.5), "in_rail": true, "score": 1})


func _spawn_turret(world: Vector3, platform: bool) -> void:
	var node := ShipBuilder.enemy_turret()
	add_child(node)
	if platform:
		var deck := MeshInstance3D.new()
		deck.mesh = ShipBuilder.box(9, 2.5, 9)
		deck.material_override = ShipBuilder.mat(Color(0.3, 0.32, 0.36), 0.0, 0.6, 0.5)
		deck.position = Vector3(0, -0.2, 0)
		node.add_child(deck)
		var lamp := MeshInstance3D.new()
		lamp.mesh = ShipBuilder.box(9.2, 0.3, 0.3)
		lamp.material_override = FX.glow_mat(Color(1.0, 0.3, 0.2), 2.0)
		lamp.position = Vector3(0, 1.1, 4.5)
		node.add_child(lamp)
		world.y += 1.0
	node.global_position = world
	_add_enemy({"kind": "turret", "node": node, "hp": 3, "radius": 2.6, "fire_t": randf_range(0.5, 2.0),
		"in_rail": false, "score": 1, "aim_off": Vector3(0, 1.5, 0)})


func _spawn_rock(world: Vector3) -> void:
	var node := ShipBuilder.rock(randf_range(1.6, 3.2))
	add_child(node)
	node.global_position = world
	_add_enemy({"kind": "rock", "node": node, "hp": 2, "radius": 2.6, "in_rail": false, "score": 0,
		"spin": Vector3(randf(), randf(), randf()) * 0.8})


func _spawn_pillar(world: Vector3) -> void:
	var node := Node3D.new()
	add_child(node)
	node.global_position = world
	var h := randf_range(16.0, 30.0)
	var col := Color(0.42, 0.42, 0.45) if mission == 1 else Color(0.55, 0.57, 0.62)
	ShipBuilder.part(node, ShipBuilder.box(3.0, h, 3.0), ShipBuilder.mat(col, 0.0, 0.4, 0.6), Vector3(0, h * 0.5, 0))
	ShipBuilder.part(node, ShipBuilder.box(3.4, 0.5, 3.4), FX.glow_mat(Color(0.3, 0.9, 1.0), 2.0), Vector3(0, h, 0))
	props.append({"node": node, "kind": "pillar", "h": h})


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
	var node := ShipBuilder.enemy_drone()
	node.scale = Vector3.ONE * 1.1
	rail.add_child(node)
	var e := _add_enemy({"kind": "chaser", "node": node, "rel": w.pos + Vector3(0, 0, 8), "hp": 3, "radius": 2.2,
		"target": id, "fire_t": 2.0, "in_rail": true, "score": 2, "life": 0.0})
	node.position = e.rel
	w.chased_by = e
	_chat(id, "tail", 3, 12.0)


func _spawn_boss(kind: String) -> void:
	var root := Node3D.new()
	rail.add_child(root)
	var dark := ShipBuilder.mat(Color(0.13, 0.1, 0.14), 0.0, 0.7, 0.35)
	var trim := FX.glow_mat(Color(1.0, 0.15, 0.1), 2.5)
	if kind == "warden":
		ShipBuilder.part(root, ShipBuilder.box(30, 7, 14), dark, Vector3.ZERO)
		ShipBuilder.part(root, ShipBuilder.prism(36, 10, 5), dark, Vector3(0, 4, 0), Vector3(-90, 0, 0))
		ShipBuilder.part(root, ShipBuilder.box(31, 0.5, 0.5), trim, Vector3(0, -3, 7))
	else:
		ShipBuilder.part(root, ShipBuilder.box(40, 6, 18), dark, Vector3.ZERO)
		ShipBuilder.part(root, ShipBuilder.box(12, 9, 10), dark, Vector3(0, 6, 2))
		ShipBuilder.part(root, ShipBuilder.cyl(1.0, 1.0, 16), dark, Vector3(-12, 3, -6), Vector3(90, 0, 0))
		ShipBuilder.part(root, ShipBuilder.cyl(1.0, 1.0, 16), dark, Vector3(12, 3, -6), Vector3(90, 0, 0))
		ShipBuilder.part(root, ShipBuilder.box(41, 0.5, 0.5), trim, Vector3(0, -2.5, 9))
	root.position = Vector3(0, 4, -260)
	boss = {"node": root, "kind": kind, "cores": [], "t": 0.0, "fire_t": 2.0, "dead": false, "max_hp": 0}
	var spots := [Vector3(-10, 0, 7.5), Vector3(0, 2, 7.5), Vector3(10, 0, 7.5)]
	if kind == "tidecrusher":
		spots = [Vector3(-14, 0, 9.5), Vector3(-4, 3, 9.5), Vector3(4, 3, 9.5), Vector3(14, 0, 9.5)]
	for s in spots:
		var core := MeshInstance3D.new()
		core.mesh = ShipBuilder.sphere(1.8, 10)
		core.material_override = FX.glow_mat(Color(1.0, 0.85, 0.2), 3.0)
		core.position = s
		root.add_child(core)
		var e := _add_enemy({"kind": "boss_core", "node": core, "hp": 14, "radius": 2.6, "in_rail": true,
			"score": 5, "boss": true})
		boss.cores.append(e)
		boss.max_hp += 14
	_center("WARNING:  %s APPROACHING" % ("THE WARDEN" if kind == "warden" else "TIDECRUSHER"), 3.0)
	_chat(_slot(2 if mission == 1 else 0), "boss", 1, 6.0)


# =============================================================== frame update

func _physics_process(delta: float) -> void:
	if dead and finish_t < 0:
		return
	_update_player(delta)
	var move := SPEED * speed_mul * delta
	if not boss.is_empty() and not boss.dead:
		move = SPEED * 0.55 * delta   # slow down for the boss fight
	if finish_t >= 0.0:
		move = SPEED * 1.5 * delta
	dist += move
	rail.position.z -= move
	rail.position.x = sin(dist * 0.0011) * 25.0
	_run_events()
	_update_enemies(delta)
	_update_lasers(delta)
	_update_props()
	_update_squad(delta)
	_update_boss(delta)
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
		if finish_t > 5.0 and not done:
			done = true
			_show_results()
	if hud:
		hud.queue_redraw()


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
	p.x = clampf(p.x, -BOX_X, BOX_X)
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
	cam.look_at(rail.global_position + Vector3(p.x * 0.75, p.y * 0.6 + 1.0, -40), Vector3.UP)
	cam.rotate_object_local(Vector3.FORWARD, clampf(pv.x * 0.004, -0.08, 0.08))
	# fire
	fire_cd -= delta
	if want_fire and fire_cd <= 0.0 and not dead:
		fire_cd = fire_gap
		var aim := _aim_dir()
		var from := player.global_position + aim * 2.5
		_fire_laser(from + Vector3(muzzle_x, 0, 0), aim, Color(0.3, 1.0, 0.5), true, "player")
		_fire_laser(from + Vector3(-muzzle_x, 0, 0), aim, Color(0.3, 1.0, 0.5), true, "player")
		shots += 1
		Audio.play("laser", -10.0)


## Where the guns point: straight ahead, tilted a little by how you are steering.
func _aim_dir() -> Vector3:
	return Vector3(pv.x * 0.012 + p.x * 0.004, pv.y * 0.012 + p.y * 0.003, -1.0).normalized()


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


func _update_lasers(delta: float) -> void:
	var player_pos := player.global_position
	for i in range(lasers.size() - 1, -1, -1):
		var l: Dictionary = lasers[i]
		l.pos += l.vel * delta
		l.life -= delta
		l.node.global_position = l.pos
		var gone: bool = l.life <= 0.0
		if l.friendly:
			for e in enemies:
				if e.hp > 0 and e.node.global_position.distance_to(l.pos) < e.radius + 0.6:
					_damage_enemy(e, 1, l.owner)
					gone = true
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
					if not w.gone and l.pos.distance_to(rail.global_position + w.pos) < 2.0:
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
	elif shield > max_shield * 0.6:
		said.erase("low")
	if shield <= 0.0 and not dead:
		shield = 0.0
		dead = true
		FX.explode(rail, player.global_position, 2.5)
		Audio.play("big_boom")
		player.visible = false
		comm.say(_slot(0), "Lead is down! Pull back, everyone, pull back!", "", 1.0, 3)
		get_tree().create_timer(3.0).timeout.connect(_show_failed)


func _check_wingman(w: Dictionary) -> void:
	if w.hp <= 0.0 and not w.gone:
		w.gone = true
		_chat(w.id, "retreat", 3, 10.0)


func _damage_enemy(e: Dictionary, amount: int, by: String) -> void:
	e.hp -= amount
	if by == "player":
		hits += 1
	Audio.play("hit", -12.0)
	if e.hp > 0:
		if e.kind == "boss_core":
			e.node.scale = Vector3.ONE * 1.25
		return
	FX.explode(rail if e.in_rail else self, e.node.global_position, 2.0 if e.kind == "boss_core" else 1.0)
	Audio.play("boom", -4.0)
	e.node.visible = false
	if e.kind == "chaser":
		var w := _wingman(e.target)
		if not w.is_empty():
			w.chased_by = {}
			if not w.gone:
				_chat(e.target, "saved", 2, 6.0)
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
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var remove := false
		if e.hp <= 0:
			remove = true
		elif e.kind == "drone":
			e.t += delta
			var r: Vector3 = e.rel
			r.z += 34.0 * delta
			match e.pattern:
				"sweep":
					r.x = lerpf(r.x, sin(e.t * 1.3) * 16.0, delta * 1.5)
				"vee":
					r.y += sin(e.t * 2.0) * 3.0 * delta
				_:
					r.x += sin(e.t * 1.7) * 6.0 * delta
			e.rel = r
			e.node.position = r
			e.node.rotation.z = sin(e.t * 2.0) * 0.4
			if r.z > 25.0:
				remove = true
			_enemy_fire(e, delta, player_pos, r.z < -40.0 and r.z > -180.0)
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
			e.node.position = e.rel
			if e.rel.z > 40.0:
				remove = true
		elif e.kind == "turret":
			var tp: Vector3 = e.node.global_position
			var ahead := rz - tp.z
			_enemy_fire(e, delta, player_pos, ahead > 30.0 and ahead < 200.0)
			if tp.z > rz + 30.0:
				remove = true
		elif e.kind == "rock":
			e.node.rotation += e.spin * delta
			var tp: Vector3 = e.node.global_position
			if tp.distance_to(player_pos) < e.radius + 1.2 and not dead:
				_hurt(15.0)
				e.hp = 0
				FX.explode(self, tp, 1.2, Color(0.8, 0.7, 0.6))
			if tp.z > rz + 30.0:
				remove = true
		if remove:
			if is_instance_valid(e.node) and e.kind != "boss_core":
				e.node.queue_free()
			enemies.remove_at(i)


func _enemy_fire(e: Dictionary, delta: float, player_pos: Vector3, allowed: bool) -> void:
	e.fire_t -= delta
	if e.fire_t > 0.0 or dead or finish_t >= 0.0:
		return
	e.fire_t = randf_range(2.2, 4.5) if e.kind == "drone" else randf_range(1.6, 3.0)
	if not allowed:
		return
	var from: Vector3 = e.node.global_position + e.get("aim_off", Vector3.ZERO)
	# aim a little ahead of where you will be (the rail keeps moving)
	var lead := player_pos + Vector3(0, 0, -SPEED * speed_mul * 0.9)
	var dir := (lead - from).normalized()
	_fire_laser(from, dir, Color(1.0, 0.35, 0.15), false, "enemy")
	lasers[-1].vel += Vector3(0, 0, -SPEED * speed_mul)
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
		if pr.kind == "pillar" and not dead:
			var dx := absf(np.x - pp.x)
			var dz := absf(np.z - pp.z)
			if dx < 2.6 and dz < 2.6 and pp.y < np.y + pr.h:
				_hurt(12.0)
				pr.kind = "pillar_hit"
		if np.z > rz + 30.0:
			pr.node.queue_free()
			props.remove_at(i)


func _update_boss(delta: float) -> void:
	if boss.is_empty() or boss.dead:
		return
	boss.t += delta
	var n: Node3D = boss.node
	var target_z := -95.0
	n.position = Vector3(sin(boss.t * 0.45) * 12.0, 5.0 + sin(boss.t * 0.8) * 2.0, lerpf(n.position.z, target_z, delta * 0.5))
	var alive := 0
	for c in boss.cores:
		if c.hp > 0:
			alive += 1
			c.node.scale = c.node.scale.lerp(Vector3.ONE, delta * 6.0)
	boss.fire_t -= delta
	if boss.fire_t <= 0.0 and not dead:
		boss.fire_t = 1.5 if alive > 1 else 0.9
		for c in boss.cores:
			if c.hp > 0:
				var from: Vector3 = c.node.global_position
				var lead := player.global_position + Vector3(randf_range(-4, 4), randf_range(-2, 2), -SPEED * 0.55 * 0.9)
				_fire_laser(from, (lead - from).normalized(), Color(1.0, 0.4, 0.1), false, "enemy")
				lasers[-1].vel += Vector3(0, 0, -SPEED * 0.55)
		Audio.play("enemy_shot", -8.0, 0.7)
	if alive == 0:
		boss.dead = true
		# a chain of blasts across the hull, then it's gone (the tween belongs to the boss, so it stops if you leave)
		var tw := n.create_tween()
		for k in 6:
			var off := Vector3(randf_range(-15, 15), randf_range(-3, 5), randf_range(-5, 5))
			tw.tween_callback(func(): FX.explode(rail, n.global_position + off, 3.0))
			tw.tween_interval(0.25)
		tw.tween_callback(n.queue_free)
		Audio.play("big_boom")
		finish_t = 0.0
		var said_win := 0
		for w in wingmen:
			if not w.gone and said_win < 2:
				said_win += 1
				_chat(w.id, "win", 2, 12.0)
		Game.unlocked = maxi(Game.unlocked, mission + 1)
		Game.save_settings()


func _nearest_enemy(from: Vector3, max_ahead: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for e in enemies:
		if e.hp <= 0 or e.kind == "rock":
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
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = preload("res://scripts/hud.gd").new()
	hud.mission = self
	layer.add_child(UI.full(hud))
	comm = CommBox.new()
	layer.add_child(comm)
	center_msg = UI.label("", 40, Color(1, 1, 1), true, 10, Color(0, 0, 0, 0.8))
	center_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_msg.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center_msg.offset_left = -600
	center_msg.offset_right = 600
	center_msg.offset_top = -170
	center_msg.offset_bottom = -110
	layer.add_child(center_msg)
	add_child(UI.PauseCatcher.new(_toggle_pause))
	overlay = Control.new()
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(UI.full(overlay))
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _center(text: String, secs: float) -> void:
	center_msg.text = text
	center_t = secs


func _toggle_pause() -> void:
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
