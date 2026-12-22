extends Node3D
## Mission 2's Moon: a baked landscape of craters, smooth old mountains and a winding rille (land.gd, moon_ground.gdshader),
## boulders, and Grid science bases that the Null Concord are tearing apart. The squad follows a smooth line over the ground
## (rail_y), so the hills really rise and fall around you.
##
## The mission calls:  setup, advance(dist), height_at(x, z)  and  rail_y(d)  (how high the flight path is after d meters).

const ROW := 128.0
const AHEAD := 1100.0
const BASE_AHEAD := 1500.0
const LAUNCH_HEIGHT := 46.0       # the carrier waits this far above the ground
const TO_SUN := Vector3(0.66, 0.50, -0.60)     # the same direction tools/level_overhaul/moon_land.py baked its shadows for

## The science bases: distance along the level, then [building, side offset, distance offset, turn in degrees].
const BASES := [
	[560.0, [["Moon_Dish", 62, 40, 20], ["Moon_Hab", -48, 30, 80], ["Moon_Tower", 34, -20, 0]]],
	[1330.0, [["Moon_Observatory", -52, 0, 0], ["Moon_Dome", 58, 30, 120], ["Moon_Reactor", 96, -40, 30]]],
	[2060.0, [["Moon_Greenhouse", 46, 10, 90], ["Moon_Dome", -56, -20, 60], ["Moon_Lab", 92, 60, 0]]],
	[2820.0, [["Moon_Dome", -38, -60, 60], ["Moon_Tower", 32, -40, 0], ["Moon_Lab", 48, 40, 200], ["Moon_Greenhouse", -46, 40, 95], ["Moon_Dish", -88, 90, 0], ["Moon_Hab", 52, 110, 80], ["Moon_Reactor", -50, 150, 20]]],
	[3170.0, [["Moon_Lab", 40, 0, 180], ["Moon_Dome", -42, 10, 90], ["Moon_Dish", 70, 80, 10], ["Moon_Greenhouse", -50, 90, 85]]],
	[3560.0, [["Moon_Reactor", 46, 0, 90], ["Moon_Hab", -44, 20, 100], ["Moon_Tower", -34, 80, 0], ["Moon_Dome", 52, 90, 30]]],
	[4420.0, [["Moon_Observatory", 54, 0, 0], ["Moon_Hab", -50, 40, 80]]],
	[5520.0, [["Moon_Lab", -44, 0, 90], ["Moon_Dome", 46, 20, 0], ["Moon_Tower", 34, 90, 0], ["Moon_Dish", -78, 100, 0], ["Moon_Greenhouse", 58, 150, 90], ["Moon_Hab", -48, 180, 85], ["Moon_Reactor", 90, 60, 0]]],
	[6650.0, [["Moon_Dome", 44, 0, 0], ["Moon_Hab", -46, 20, 70], ["Moon_Dish", 80, 70, 0]]],
	[7350.0, [["Moon_Lab", 48, 0, 0], ["Moon_Tower", -36, 30, 0], ["Moon_Reactor", -60, 90, 40]]],
	[8200.0, [["Moon_Greenhouse", -46, 0, 90], ["Moon_Dome", 50, 40, 0]]],
]

const PROPS := [["Moon_Pad", 15.0], ["Moon_Tanks", 11.0], ["Moon_Solar", 7.0], ["Moon_Solar", 7.0], ["Moon_Solar", 7.0], ["Moon_Solar", 7.0]]      # and the room each needs

var m: Node3D
var land: Land
var wreck: Wreck
var rail: PackedFloat32Array
var rows: Dictionary = {}
var queue: Array = []
var bases: Dictionary = {}         # index -> Node3D
var targets: Array = []
var raids: Array = []
var plans: Array = []              # where everything of each base stands, worked out while loading
var cutters: Array = []            # big Concord ships that hang over a base and cut it apart: {e, t}
var beam: MeshInstance3D
var beam_t := 0.0


func setup(mission: Node3D, flat_ground: MeshInstance3D) -> void:
	m = mission
	if flat_ground:
		flat_ground.visible = false
	CityKit.on_moon()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/moon_ground.gdshader")
	mat.set_shader_parameter("rock", CityKit.tex("rock", "albedo"))
	mat.set_shader_parameter("rock_n", CityKit.tex("rock", "normal"))
	mat.set_shader_parameter("grain_n", CityKit.tex("soil", "normal"))
	land = Land.new()
	add_child(land)
	land.setup("moon", mat, m.GROUND_Y)
	rail = PackedFloat32Array(land.info.rail)
	wreck = Wreck.new()
	add_child(wreck)
	wreck.setup(m, m.GROUND_Y - 300.0)
	wreck.airless = true
	wreck.gravity = 7.0            # truer would be 1.6, but then nothing would land while you can still see it
	wreck.dust_tint = Color(0.6, 0.59, 0.57)
	wreck.smoke_mat.set_shader_parameter("light_side", Color(1.0, 0.98, 0.95))
	wreck.smoke_mat.set_shader_parameter("dark_side", Color(0.30, 0.30, 0.33))
	wreck.ground_fn = height_at
	for name in CityKit.manifest("moon"):
		CityKit.model("moon", name)
	for b in BASES:
		raids.append({"d": b[0] + 60.0, "done": false, "big": b[0] in [1330.0, 2820.0, 3170.0, 3560.0, 5520.0, 7350.0]})
	for u in ["cipher", "tessera", "vector", "monolith"]:
		Units._cache[Units.path(u)] = load(Units.path(u))
	for i in BASES.size():
		plans.append(_plan(i))
	m.rail.position.y = rail_y(0.0)
	fill_now()


func height_at(x: float, z: float) -> float:
	return land.height_at(x, z)


## The height of the flight path after d meters (the ground under it sits about 11 m lower).
func rail_y(d: float) -> float:
	var f := (land.fold(d) - land._d0) / 10.0
	var i := clampi(int(f), 0, rail.size() - 2)
	return lerpf(rail[i], rail[i + 1], clampf(f - i, 0.0, 1.0)) + LAUNCH_HEIGHT * (1.0 - smoothstep(70.0, 460.0, d))


func advance(_dist: float) -> void:
	var z: float = m.rail.position.z
	land.advance(m.rail.position.x, z)
	_want(-z)
	if not queue.is_empty() and Engine.get_physics_frames() % 3 == 0:
		_build_row(queue.pop_front())
	for r in raids:
		if not r.done and -z > r.d - 640.0:
			r.done = true
			if -z < r.d - 120.0:
				m.spawn_raid(_at(0.0, r.d), ["cipher", "tessera", "cipher", "vector", "tessera"], 26.0, 34.0)
				if r.big:
					m.spawn_raid(_at(0.0, r.d + 30.0), ["monolith"], 12.0, 66.0)
					cutters.append({"e": m.enemies[-1], "t": 2.0})


func _want(d: float) -> void:
	var r0 := int(floor((d - 100.0) / ROW))
	var r1 := int(floor((d + AHEAD) / ROW))
	for r in rows.keys():
		if r < r0 or r > r1 + 1:
			rows[r].queue_free()
			rows.erase(r)
	for r in range(r0, r1 + 1):
		if not rows.has(r) and not queue.has(r):
			queue.append(r)
	queue = queue.filter(func(r): return r >= r0 and r <= r1)
	for i in BASES.size():
		var bd: float = BASES[i][0]
		if bases.has(i) and d > bd + 420.0:
			bases[i].queue_free()
			bases.erase(i)
			wreck.drop_behind(-(d - 60.0))
		elif not bases.has(i) and d > bd - BASE_AHEAD and d < bd + 300.0:
			bases[i] = _build_base(i)
			break


func fill_now() -> void:
	land.advance(m.rail.position.x, m.rail.position.z)
	for i in 5:
		_want(-m.rail.position.z)
	while not queue.is_empty():
		_build_row(queue.pop_front())
	for r in raids:
		if -m.rail.position.z < r.d - 640.0:
			r.done = false


func _physics_process(delta: float) -> void:
	wreck.step(delta)
	_cut(delta)


## The big ships' cutting beams: every couple of seconds one slices through a building that still stands.
func _cut(delta: float) -> void:
	if beam and beam.visible:
		beam_t -= delta
		var w := maxf(beam_t / 0.55, 0.02)
		(beam.mesh as CylinderMesh).top_radius = 0.55 * w
		(beam.mesh as CylinderMesh).bottom_radius = 0.9 * w
		beam.visible = beam_t > 0.0
	cutters = cutters.filter(func(c): return is_instance_valid(c.e.node) and m.enemies.has(c.e))
	for c in cutters:
		c.t -= delta
		var from: Vector3 = c.e.node.global_position
		var ahead: float = m.rail.position.z - from.z
		if c.t > 0.0 or ahead < 90.0 or ahead > 430.0:
			continue
		c.t = randf_range(1.8, 2.8)
		var best := {}
		var near := 1e9
		for b in targets:
			if b.gone or not is_instance_valid(b.node):
				continue
			if b.broken and b.alive.size() < b.info.chunks.size() * 0.55:
				continue
			var q: float = b.box.get_center().distance_to(from)
			if q < near:
				near = q
				best = b
		if best.is_empty() or near > 170.0:
			continue
		var mid: Vector3 = best.box.get_center()
		_beam(from, Vector3(mid.x, best.box.position.y + best.box.size.y * 0.3, mid.z))
		wreck.puff(mid, 9.0, 0.8, true, Color.WHITE, 5)
		Audio.play("big_boom", -8.0, 1.1)
		# a cut: everything near a tilted plane through the middle is burned away
		var n := Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized()
		for k in best.info.chunks.keys():
			var at: Vector3 = best.xf * best.info.chunks[k].box.get_center()
			if absf((at - mid).dot(n)) < 3.6:
				wreck.damage_chunk(best, k, 99.0, at, n * randf_range(-9.0, 9.0) + Vector3(0, 5, 0))


func _beam(from: Vector3, to: Vector3) -> void:
	if beam == null:
		beam = MeshInstance3D.new()
		beam.mesh = CylinderMesh.new()
		beam.material_override = FX.glow_mat(Color(1.0, 0.16, 0.10), 7.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
	var cy := beam.mesh as CylinderMesh
	cy.top_radius = 0.55
	cy.bottom_radius = 0.9
	cy.height = from.distance_to(to)
	beam.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (from - to).normalized())), (from + to) * 0.5)
	beam_t = 0.55
	beam.visible = true


func _at(u: float, d: float) -> Vector3:
	var x := u + Land.path_x(-d)
	return Vector3(x, land.height_at(x, -d), -d)


# ---------------------------------------------------------------- boulders

func _build_row(r: int) -> void:
	if rows.has(r):
		return
	var node := Node3D.new()
	add_child(node)
	rows[r] = node
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(r, 1969))
	var list := {"Moon_Rock_A": [], "Moon_Rock_B": [], "Moon_Rock_C": []}
	var names: Array = list.keys()
	# rocks lie in fields: thrown out of young craters and rolled down from the slopes
	for c in 26:
		var cu := rng.randf_range(-260.0, 260.0)
		var cd := (r + rng.randf()) * ROW
		var here := _at(cu, cd)
		var slope := absf(land.height_at(here.x + 6.0, here.z) - land.height_at(here.x - 6.0, here.z)) / 12.0
		var n := int(rng.randf_range(2.0, 9.0) * (0.6 + 3.0 * minf(slope, 0.6)))
		var spread := rng.randf_range(5.0, 24.0)
		for k in n:
			var u := cu + rng.randfn() * spread
			var d := cd + rng.randfn() * spread
			var s := 0.28 * pow(1.0 - rng.randf() * 0.985, -0.62)
			if absf(u) < 16.0 and s > 1.6:
				continue
			var at := _at(u, d)
			var b := Basis(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf() * TAU).scaled(Vector3(rng.randf_range(0.8, 1.3), rng.randf_range(0.7, 1.1), 1.0) * s)
			list[names[rng.randi() % 3]].append(Transform3D(b, at + Vector3(0, s * 0.22, 0)))
	for name in names:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = CityKit.prop(name, "moon")
		mm.instance_count = list[name].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, list[name][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 900.0
		node.add_child(mi)


# ---------------------------------------------------------------- the bases

## How uneven the ground is under a round building.
func _rough(p: Vector3, r: float) -> float:
	var lo := p.y
	var hi := p.y
	for i in 8:
		var a := TAU * i / 8.0
		for q in [0.55, 1.0]:
			var h := land.height_at(p.x + cos(a) * r * q, p.z + sin(a) * r * q)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return hi - lo


func _in_sun(p: Vector3) -> bool:
	var dir := TO_SUN.normalized()
	for i in range(1, 26):
		var q := p + Vector3(0, 6, 0) + dir * (i * i * 0.9)
		if land.height_at(q.x, q.z) > q.y:
			return false
	return true


## The flattest sunny spot near the one asked for.
func _spot(u: float, d: float, r: float, taken: Array) -> Vector3:
	var best := _at(u, d)
	var score := 1e9
	for i in 70:
		var a := i * 2.39996
		var w := sqrt(i / 70.0) * 46.0
		var qu := u + cos(a) * w
		var qd := d + sin(a) * w
		if absf(qu) < r + 17.0:
			continue
		var p := _at(qu, qd)
		var s := _rough(p, r) + w * 0.03 + (0.0 if _in_sun(p) else 5.0)
		for t in taken:
			if Vector2(t[0].x - p.x, t[0].z - p.z).length() < t[1] + r + 3.0:
				s += 50.0
		if s < score:
			score = s
			best = p
	return best


func _plan(i: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + i
	var bd: float = BASES[i][0]
	var taken: Array = []
	for it in BASES[i][1]:
		var size: Array = CityKit.manifest("moon")[it[0]].size
		var r := maxf(size[0], size[2]) * 0.5
		taken.append([_spot(float(it[1]), bd + float(it[2]), r, taken), r])
	for spec in PROPS:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		taken.append([_spot(side * rng.randf_range(40.0, 110.0), bd + rng.randf_range(-70.0, 130.0), spec[1], taken), spec[1]])
	return taken


func _build_base(i: int) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + i
	var bd: float = BASES[i][0]
	var plan: Array = plans[i]
	var at_i := 0
	targets = targets.filter(func(t): return is_instance_valid(t.node) and not t.gone)
	for it in BASES[i][1]:
		var at: Vector3 = plan[at_i][0]
		var r: float = plan[at_i][1]
		at_i += 1
		var b := wreck.add("moon", it[0], at + Vector3(0, 0.3, 0), deg_to_rad(it[3]), node)
		if b.is_empty():
			continue
		targets.append(b)
		if rng.randf() < 0.38 and i > 0:
			wreck.pre_damage(b, rng, 0.35)
		_light(node, at + Vector3(0, 7, r + 4.0), Color(1.0, 0.8, 0.55), 26.0)
		# lamps around it and a rover parked by the door
		for k in 6:
			var a := TAU * k / 6.0 + rng.randf()
			_prop(node, "Moon_Light", at + Vector3(cos(a), 0, sin(a)) * (r + 5.0), 0.0)
		if rng.randf() < 0.7:
			_prop(node, "Moon_Rover", at + Vector3(rng.randf_range(-6, 6), 0, r + 9.0), rng.randf() * TAU)
	for spec in PROPS:
		var at: Vector3 = plan[at_i][0]
		at_i += 1
		_prop(node, spec[0], at, rng.randf() * TAU if spec[0] != "Moon_Solar" else 0.0)
		if spec[0] == "Moon_Pad":
			_prop(node, "Moon_Lander", at + Vector3(0, 0.95, 0), rng.randf() * TAU, false)
			_light(node, at + Vector3(0, 8, 0), Color(0.6, 0.85, 1.0), 24.0)
	_floor(node, bd)
	return node


func _prop(node: Node3D, name: String, at: Vector3, yaw: float, drop := true) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = CityKit.prop(name, "moon")
	mi.visibility_range_end = 1200.0
	node.add_child(mi)
	if drop:
		at.y = land.height_at(at.x, at.z)
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), at)


func _light(node: Node3D, at: Vector3, c: Color, reach: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 6.0
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 380.0
	l.distance_fade_length = 90.0
	node.add_child(l)
	l.position = at


## Solid ground around a base, for the wreckage to land on.
func _floor(node: Node3D, bd: float) -> void:
	var faces := PackedVector3Array()
	const N := 34
	const S := 8.0
	var x0 := Land.path_x(-bd) - N * S * 0.5
	var z0 := -bd - 60.0 - N * S * 0.5
	var h := PackedFloat32Array()
	for j in N + 1:
		for i in N + 1:
			h.append(land.height_at(x0 + i * S, z0 + j * S))
	var v := func(i: int, j: int) -> Vector3: return Vector3(x0 + i * S, h[j * (N + 1) + i], z0 + j * S)
	for j in N:
		for i in N:
			faces.append_array([v.call(i, j), v.call(i + 1, j), v.call(i, j + 1), v.call(i + 1, j), v.call(i + 1, j + 1), v.call(i, j + 1)])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(cs)
	node.add_child(body)


func film_target(from: Vector3) -> Vector3:
	var best := from + Vector3(0, 0, -150)
	var bd := 1e9
	for b in targets:
		if b.gone or not is_instance_valid(b.node):
			continue
		var c: Vector3 = b.box.get_center()
		var ahead := from.z - c.z
		if ahead < 50.0 or ahead > 260.0 or ahead > bd:
			continue
		if b.broken and b.alive.size() < b.info.chunks.size() * 0.35:
			continue
		bd = ahead
		best = Vector3(c.x, b.box.position.y + b.box.size.y * 0.35, c.z)
	return best
