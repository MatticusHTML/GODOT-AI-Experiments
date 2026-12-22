extends Node3D
## Mission 1's Earth: an evening flight down the main avenue of a big city, through its suburbs, over farmland and a river, and
## into a second city that is already under attack.
##
## The land and every street line come from a baked map and one shader (land.gd, earth_ground.gdshader). This file fills it:
## buildings that can be broken (wreck.gd), trees, lamps, traffic, farms. It works in rows of 120 m, a bit ahead of the squad.
##
## The mission calls:  setup(mission, flat_ground)  once,  advance(dist)  every frame,  height_at(x, z)  for ground units.

const ROW := 120.0
const AHEAD := 1500.0
const BEHIND := 130.0
const CITY_EDGE := 440.0
const HQ_CLEAR := 110.0           # the launch compound (launch_tower.gd) stands on the first blocks
const BRIDGES := {5: 15.0, 9: 21.0, 13: 14.0, 17: 20.0, 46: 15.0, 50: 20.0, 54: 14.0, 58: 19.0, 62: 15.0}    # row -> height of a skybridge over the avenue
const TOPPLES := {14: -1, 48: 1, 57: -1}     # row -> which side's tower the Brood bring down as you arrive

const TOWERS := ["Tower_Glass", "Tower_Deco", "Tower_Twist", "Tower_Hex", "Tower_Slab", "Tower_Black", "Tower_Brick"]
const MIDS := ["Mid_Brick", "Mid_Office", "Mid_Apt", "Mid_Hotel", "Mid_Store", "Mid_Office", "Mid_Brick"]
const LOWS := ["Low_Shops", "Low_Shops", "Mid_Park", "Low_Warehouse", "Mid_Brick"]
const HOUSES := ["House_A", "House_B", "House_C", "House_D", "House_E"]
const CARS := ["Car_Sedan", "Car_Sedan", "Car_Taxi", "Car_SUV", "Car_Van", "Car_Bus", "Car_Sedan", "Car_SUV"]

var m: Node3D
var land: Land
var wreck: Wreck
var rows: Dictionary = {}         # int -> Node3D
var queue: Array = []
var zones := Vector4(2500, 3750, 5250, 4500)
var water: MeshInstance3D
var traffic: Array = []           # {node, d, u, v, lane}
var targets: Array = []           # front-row buildings, for the film and the Brood
var raids: Array = []             # {d, done}: where the Brood are already at work
var topples: Array = []           # {row, d, b, side, done}
var beam: MeshInstance3D
var built := 0
var rotors: Array = []
var _glow_quad: QuadMesh
var _hd_meshes: Dictionary = {}


func setup(mission: Node3D, flat_ground: MeshInstance3D) -> void:
	m = mission
	if flat_ground:
		flat_ground.visible = false
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/earth_ground.gdshader")
	mat.set_shader_parameter("albedo_layers", CityKit.ground_array("albedo"))
	mat.set_shader_parameter("normal_layers", CityKit.ground_array("normal"))
	mat.set_shader_parameter("asphalt", CityKit.tex("asphalt", "albedo"))
	mat.set_shader_parameter("asphalt_n", CityKit.tex("asphalt", "normal"))
	mat.set_shader_parameter("concrete", CityKit.tex("concrete", "albedo"))
	mat.set_shader_parameter("zones", zones)
	land = Land.new()
	add_child(land)
	land.finest = 1
	land.setup("earth", mat, m.GROUND_Y)
	water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(5000, 6000)
	water.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = load("res://scripts/water.gdshader")
	water.material_override = wm
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	wreck = Wreck.new()
	add_child(wreck)
	wreck.setup(m, m.GROUND_Y)
	wreck.lane_free = 15.0
	for d in [1130.0, 1690.0, 2210.0, 5560.0, 5900.0, 6300.0, 6740.0]:
		raids.append({"d": d, "done": false})
	for name in CityKit.manifest("city"):
		CityKit.model("city", name)          # all loaded up front, so nothing stutters in flight
	for u in ["gnasher", "ravager", "needlewing"]:
		Units._cache[Units.path(u)] = load(Units.path(u))
	fill_now()
	_start_traffic()


func height_at(x: float, z: float) -> float:
	return land.height_at(x, z)


# ---------------------------------------------------------------- streaming

func advance(_dist: float) -> void:
	var z: float = m.rail.position.z
	land.advance(m.rail.position.x, z)
	water.position = Vector3(m.rail.position.x, m.GROUND_Y - 1.3, z - 1500.0)
	_want(-z)
	if not queue.is_empty() and Engine.get_physics_frames() % 4 == 0:
		_build_row(queue.pop_front())
	for r in raids:
		if not r.done and -z > r.d - 520.0:
			r.done = true
			if -z < r.d - 120.0:
				m.spawn_raid(_place(0.0, r.d), ["gnasher", "ravager", "gnasher", "needlewing"], 15.0, 30.0)
	for t in topples:
		if not t.done and -z > t.d - 330.0:
			t.done = true
			_brood_strike(t)


func _want(d: float) -> void:
	var r0 := int(floor((d - BEHIND) / ROW)) if d > 260.0 else -4      # the launch looks back over the city
	var r1 := int(floor((d + AHEAD) / ROW))
	for r in rows.keys():
		if r < r0 or r > r1 + 1:
			rows[r].queue_free()
			rows.erase(r)
			wreck.drop_behind(-(d - BEHIND))
	for r in range(r0, r1 + 1):
		if not rows.has(r) and not queue.has(r):
			queue.append(r)
	queue = queue.filter(func(r): return r >= r0 and r <= r1)


## Build everything in view at once (at the start, and when a film jumps ahead).
func fill_now() -> void:
	var z: float = m.rail.position.z
	land.advance(m.rail.position.x, z)
	water.position = Vector3(m.rail.position.x, m.GROUND_Y - 1.3, z - 1500.0)
	_want(-z)
	while not queue.is_empty():
		_build_row(queue.pop_front())
	for r in raids:
		if -z < r.d - 520.0:
			r.done = false
	for t in traffic:
		_place_car(t, -z + randf_range(-60.0, 900.0))


func _physics_process(delta: float) -> void:
	wreck.step(delta)
	_drive(delta)


## Which kind of land a distance falls in: 0 first city, 1 suburbs, 2 country, 3 second city.
func zone(d: float) -> int:
	var f := land.fold(d)
	return 0 if f < zones.x else (1 if f < zones.y else (2 if f < zones.z else 3))


func _place(u: float, d: float, lift := 0.0) -> Vector3:
	var x := u + Land.path_x(-d)
	return Vector3(x, land.height_at(x, -d) + lift, -d)


# ---------------------------------------------------------------- one row of the map

func _build_row(r: int) -> void:
	if rows.has(r):
		return
	built += 1
	var node := Node3D.new()
	add_child(node)
	rows[r] = node
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(r, 77))
	var d0 := r * ROW
	var many := {}                 # prop name -> transforms
	match zone(d0 + 60.0):
		0, 3:
			_city_row(node, rng, r, d0, many)
		1:
			_suburb_row(node, rng, r, d0, many)
		2:
			_country_row(node, rng, r, d0, many)
	for name in many:
		var mesh: Mesh = CityKit.prop(name)
		if mesh == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = many[name].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, many[name][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 1300.0 if name.begins_with("Tree") else 750.0
		if name in ["Hedge", "Fence"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)


func _put(many: Dictionary, name: String, u: float, d: float, yaw := 0.0, s := 1.0, lift := 0.0) -> void:
	if not many.has(name):
		many[name] = []
	many[name].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), _place(u, d, lift)))


## Set buildings side by side along a street. dir = which way the fronts face across it (+1 right, -1 left).
func _street_wall(node: Node3D, rng: RandomNumberGenerator, u_front: float, dir: float, d_from: float, d_to: float, tall: float, front: bool) -> void:
	var d := d_from
	while d < d_to - 14.0:
		var pool: Array = TOWERS if rng.randf() < tall else (MIDS if rng.randf() < 0.35 + tall * 1.2 else LOWS)
		var name := ""
		var size := Vector3.ZERO
		for tries in 8:
			var n: String = pool[rng.randi() % pool.size()]
			var s: Array = CityKit.manifest("city")[n].size
			if d + s[0] <= d_to + 1.0:
				name = n
				size = Vector3(s[0], s[1], s[2])
				break
			if tries > 3:
				pool = MIDS + LOWS
		if name == "":
			break
		_building(node, name, u_front, dir, d + size.x * 0.5, front)
		d += size.x + rng.randf_range(0.8, 5.0)


func _building(node: Node3D, name: String, u_front: float, dir: float, d: float, front: bool) -> Dictionary:
	var s: Array = CityKit.manifest("city")[name].size
	var u := u_front - dir * (float(s[2]) * 0.5 + 0.3)
	var at := _place(u, d)
	at.y = m.GROUND_Y + maxf(at.y - m.GROUND_Y, 0.0)
	var turn := atan2(Land.path_x(-d - 5.0) - Land.path_x(-d + 5.0), 10.0)
	var yaw := (PI * 0.5 if dir > 0.0 else -PI * 0.5) - turn
	if absf(u) < 210.0:
		var b := wreck.add("city", name, at, yaw, node)
		if front and not b.is_empty():
			targets.append(b)
		return b
	var mi := MeshInstance3D.new()
	mi.mesh = CityKit.model("city", name).whole
	if absf(u) > 300.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	return {}


func _city_row(node: Node3D, rng: RandomNumberGenerator, r: int, d0: float, many: Dictionary) -> void:
	var war := zone(d0 + 60.0) == 3
	var mid := (d0 + 60.0 - 1500.0) / 900.0 if not war else (land.fold(d0 + 60.0) - 6700.0) / 1300.0
	var peak := exp(-mid * mid)
	var a := d0 + 12.0
	var b := d0 + ROW - 12.0
	targets = targets.filter(func(t): return is_instance_valid(t.node) and not t.gone)
	for side: float in [-1.0, 1.0]:
		var bay := side < 0.0 and d0 > 130.0 and d0 < 2800.0
		var k := -1
		while k < 4:
			var u0 := 22.4 if k < 0 else 100.0 + 86.0 * k + 9.8
			var u1 := 90.2 if k < 0 else 100.0 + 86.0 * (k + 1) - 9.8
			k += 1
			if u1 > (CITY_EDGE if not bay else 432.0):
				break
			if d0 < HQ_CLEAR and k == 0:
				continue               # the launch compound stands here
			var near := exp(-pow(u0 / 190.0, 2.0))
			var tall := clampf(0.06 + 0.62 * peak * near, 0.0, 0.7)
			if d0 < 480.0:
				tall *= 0.25           # keep the skyline low around the headquarters
			if k == 0:
				if BRIDGES.has(r):
					_building(node, "Mid_Office", side * u0, -side, d0 + 60.0, true)
					_street_wall(node, rng, side * u0, -side, a, d0 + 42.0, tall, true)
					_street_wall(node, rng, side * u0, -side, d0 + 78.5, b, tall, true)
				elif TOPPLES.get(r, 0) == int(side):
					var tw := _building(node, "Tower_Slab" if r % 2 == 0 else "Tower_Brick", side * u0, -side, d0 + 60.0, false)
					topples.append({"row": r, "d": d0 + 60.0, "b": tw, "side": side, "done": false})
					_street_wall(node, rng, side * u0, -side, a, d0 + 36.0, 0.0, true)
					_street_wall(node, rng, side * u0, -side, d0 + 84.0, b, 0.0, true)
				else:
					_street_wall(node, rng, side * u0, -side, a, b, tall, true)
			elif rng.randf() < 0.1:
				# a city park
				for i in 26:
					_put(many, ["Tree_Big", "Tree_Round", "Tree_Street"][rng.randi() % 3], side * rng.randf_range(u0 + 4, u1 - 4), rng.randf_range(a, b), rng.randf() * TAU, rng.randf_range(0.8, 1.2))
				continue
			else:
				_street_wall(node, rng, side * u0, -side, a, b, tall, false)
			_street_wall(node, rng, side * u1, side, a, b, tall * 0.9, false)
			# trees and parked cars in the middle of the block
			for i in 5:
				_put(many, "Tree_Round", side * ((u0 + u1) * 0.5 + rng.randf_range(-2, 2)), rng.randf_range(a, b), rng.randf() * TAU, rng.randf_range(0.7, 1.0))
	if BRIDGES.has(r):
		var at := _place(0.0, d0 + 60.0)
		wreck.add("city", "Sky_Bridge", Vector3(at.x, m.GROUND_Y + BRIDGES[r], at.z), 0.0, node)
	if war:
		for bd in targets:
			if bd.box.get_center().z < -d0 and bd.box.get_center().z > -d0 - ROW and not bd.broken and rng.randf() < 0.17:
				wreck.pre_damage(bd, rng)
	if d0 < 60.0:
		_city_street(node, rng, d0, many, d0 < 0.0)
		return
	_city_street(node, rng, d0, many, false)


## Everything along the avenue and the side streets: trees, lamps, lights, bus stops, parked cars.
func _city_street(node: Node3D, rng: RandomNumberGenerator, d0: float, many: Dictionary, bare: bool) -> void:
	var i := 0
	while i < 10 and not bare:
		var d := d0 + 6.0 + i * 12.0          # low trees down the middle, so they stay under the ships
		i += 1
		var cross := absf(d - roundf(d / 120.0) * 120.0)
		if cross > 14.0:
			_put(many, "Tree_Street", 0.0, d, rng.randf() * TAU, rng.randf_range(0.42, 0.56), 0.1)
			for side in [-1.0, 1.0]:
				if rng.randf() < 0.72 and absf(fposmod(d, 30.0) - 0.0) > 4.0:
					_put(many, "Tree_Street", side * 19.6, d, rng.randf() * TAU, rng.randf_range(0.55, 0.75))
	for j in 4:
		var d := d0 + j * 30.0
		if j == 0:
			d += 0.0
		for side in [-1.0, 1.0]:
			if not bare:
				if j > 0:
					_put(many, "Lamp", side * 17.9, d, PI if side > 0 else 0.0)
				if j % 2 == 1:
					_lamp_light(node, side * 14.5, d)
			for k in 4:
				var su := 100.0 + 86.0 * k
				if j > 0 and su < CITY_EDGE:
					_put(many, "Lamp", side * (su + 5.9), d, PI)
					if rng.randf() < 0.8:
						_put(many, "Tree_Street", side * (su - 7.4), d + 14.0, rng.randf() * TAU, 0.6)
	if not bare:
		for side in [-1.0, 1.0]:
			_put(many, "Traffic_Light", side * 18.3, d0 + 8.6 * -side, PI if side > 0 else 0.0)
		if rng.randf() < 0.6:
			_put(many, "Bus_Stop", 19.4, d0 + 40.0, -PI * 0.5)
		if rng.randf() < 0.6:
			_put(many, "Bus_Stop", -19.4, d0 + 72.0, PI * 0.5)
	# cars parked along the side streets
	for side in [-1.0, 1.0]:
		for k in 3:
			for n in 9:
				if rng.randf() < 0.55:
					_put(many, CARS[rng.randi() % 5], side * (100.0 + 86.0 * k - 3.6), d0 + 18.0 + n * 9.0, 0.0 if rng.randf() < 0.5 else PI)
			if rng.randf() < 0.7:
				_put(many, CARS[rng.randi() % CARS.size()], side * rng.randf_range(24.0, 420.0), d0 + 3.4 * (1 if rng.randf() < 0.5 else -1), PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5)


func _lamp_light(node: Node3D, u: float, d: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.66, 0.34)
	l.light_energy = 3.2
	l.omni_range = 17.0
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 170.0
	l.distance_fade_length = 60.0
	node.add_child(l)
	l.position = _place(u, d, 8.6)


func _suburb_row(node: Node3D, rng: RandomNumberGenerator, _r: int, d0: float, many: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		for k in range(-1, 4):
			var u0 := 10.2 if k < 0 else 70.0 + 64.0 * k + 6.2
			var u1 := 70.0 + 64.0 * (k + 1) - 6.2
			if u1 > 345.0:
				break
			for p in 5:
				var pd := d0 + p * 24.0
				if p == 0:
					_put(many, "Tree_Big", side * (u0 + 16.0), pd + 13.0, rng.randf() * TAU, rng.randf_range(0.8, 1.1))
					_put(many, "Tree_Round", side * (u1 - 14.0), pd + 12.0, rng.randf() * TAU, rng.randf_range(0.8, 1.2))
					continue
				for front in [true, false]:
					if rng.randf() < 0.05:
						continue
					var name: String = HOUSES[rng.randi() % HOUSES.size()]
					var uf := side * (u0 + 6.0) if front else side * (u1 - 6.0)
					var dir := -side if front else side
					if k < 1:
						_building(node, name, uf, dir, pd + 8.4, front and k < 0)
					else:
						var s: Array = CityKit.manifest("city")[name].size
						var mi := MeshInstance3D.new()
						mi.mesh = CityKit.model("city", name).whole
						mi.visibility_range_end = 1100.0
						node.add_child(mi)
						mi.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 if dir > 0.0 else -PI * 0.5), _place(uf - dir * float(s[2]) * 0.5, pd + 8.4))
					# a car on the driveway, a tree and a hedge
					if rng.randf() < 0.6:
						_put(many, CARS[[0, 3, 4, 0][rng.randi() % 4]], uf - dir * rng.randf_range(0.0, 3.0), pd + 18.6, PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5)
					if rng.randf() < 0.7:
						_put(many, ["Tree_Round", "Tree_Street", "Tree_Big"][rng.randi() % 3], uf + dir * 2.5, pd + 22.4, rng.randf() * TAU, rng.randf_range(0.55, 0.85))
					if rng.randf() < 0.5:
						_put(many, "Hedge", uf + dir * 4.0, pd + 8.0)
				if rng.randf() < 0.85:
					_put(many, "Fence", side * (u0 + u1) * 0.5, pd + 6.0, PI * 0.5)
					_put(many, "Fence", side * (u0 + u1) * 0.5, pd + 18.0, PI * 0.5)
				if rng.randf() < 0.6:
					_put(many, "Tree_Big" if rng.randf() < 0.5 else "Tree_Round", side * ((u0 + u1) * 0.5 + rng.randf_range(-4, 4)), pd + rng.randf_range(2, 22), rng.randf() * TAU, rng.randf_range(0.7, 1.15))
	for j in 4:
		for side in [-1.0, 1.0]:
			_put(many, "Lamp", side * 9.0, d0 + j * 30.0, PI if side > 0 else 0.0, 0.8)
			if j % 2 == 0:
				_lamp_light(node, side * 6.8, d0 + j * 30.0)
	_woods(rng, d0, many, 370.0, 60)


## Trees on the hills: thick where the noise says forest.
func _woods(rng: RandomNumberGenerator, d0: float, many: Dictionary, from_u: float, n: int) -> void:
	for i in n:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var u := side * (from_u + pow(rng.randf(), 1.4) * (760.0 - from_u))
		var d := d0 + rng.randf() * ROW
		var c := Vector2(floor(u / 70.0), floor(d / 70.0))
		if fposmod(sin(c.dot(Vector2(12.9, 78.2))) * 4375.5, 1.0) < 0.42:
			continue
		var at := _place(u, d)
		var h := at.y - float(m.GROUND_Y)
		if h < 0.2 or h > 120.0:
			continue
		var name := "Tree_Pine" if h > 22.0 or rng.randf() < 0.3 else ("Tree_Big" if rng.randf() < 0.5 else "Tree_Round")
		if not many.has(name):
			many[name] = []
		many[name].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.5)), at - Vector3(0, 0.3, 0)))


# ---------------------------------------------------------------- the country

func _hd(name: String) -> Mesh:
	if not _hd_meshes.has(name):
		var inst: Node = load("res://assets/earth_hd/%s.glb" % name).instantiate()
		var found: Mesh = null
		var stack := [inst]
		while not stack.is_empty() and found == null:
			var c: Node = stack.pop_back()
			stack.append_array(c.get_children())
			if c is MeshInstance3D:
				found = c.mesh
		EarthStyle.texture_mesh("B", found)
		inst.free()
		_hd_meshes[name] = found
	return _hd_meshes[name]


func _put_hd(node: Node3D, name: String, u: float, d: float, yaw: float, s := 1.0) -> void:
	var at := _place(u, d)
	if at.y < m.GROUND_Y - 0.4:
		return
	if name == "WindTurbine":
		_turbine(node, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), at))
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _hd(name)
	mi.visibility_range_end = 1400.0
	node.add_child(mi)
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), at)


func _turbine(node: Node3D, xf: Transform3D) -> void:
	var t: Node3D = load("res://assets/earth_hd/WindTurbine.glb").instantiate()
	node.add_child(t)
	t.transform = xf
	for c in t.find_children("*", "MeshInstance3D", true, false):
		EarthStyle.texture_mesh("B", c.mesh)
		if "rotor" in str(c.name).to_lower():
			rotors.append(c)


func _country_row(node: Node3D, rng: RandomNumberGenerator, _r: int, d0: float, many: Dictionary) -> void:
	var river := absf(d0 + 60.0 - zones.w) < 200.0
	if absf(d0 + 60.0 - zones.w) <= 60.0:
		var mi := MeshInstance3D.new()
		mi.mesh = CityKit.prop("River_Bridge")
		node.add_child(mi)
		mi.position = Vector3(Land.path_x(-zones.w), m.GROUND_Y, -zones.w)
	for j in 2:
		for side in [-1.0, 1.0]:
			if not river:
				_put(many, "Lamp", side * 10.4, d0 + j * 60.0, PI if side > 0 else 0.0)
	_woods(rng, d0, many, 46.0, 90)
	if river:
		return
	for side: float in [-1.0, 1.0]:
		var roll := rng.randf()
		if roll < 0.5:
			# a farm: house, barn, silos, bales
			var u := side * rng.randf_range(40.0, 70.0)
			var d := d0 + 60.0
			_building(node, HOUSES[rng.randi() % HOUSES.size()], side * 34.0, -side, d - 22.0, true)
			_put_hd(node, "Barn", u + side * 10.0, d + 14.0, PI * 0.5 * side)
			_put_hd(node, "Silo", u + side * 28.0, d + 6.0, 0.0)
			_put_hd(node, "Silo", u + side * 28.0, d + 15.0, 0.0)
			for i in 8:
				_put_hd(node, "Haybale", side * rng.randf_range(36.0, 130.0), d0 + rng.randf() * ROW, rng.randf() * TAU)
			for i in 5:
				_put(many, "Fence", side * 16.0, d - 30.0 + i * 12.0, PI * 0.5)
			_put(many, "Car_SUV", side * 28.0, d, rng.randf() * TAU)
		elif roll < 0.62:
			_put_hd(node, "WaterTower", side * 60.0, d0 + 50.0, 0.0)
			_building(node, "Low_Warehouse", side * 40.0, -side, d0 + 84.0, true)
		elif roll < 0.8:
			_put_hd(node, "Rock_Cluster", side * rng.randf_range(30.0, 90.0), d0 + 60.0, rng.randf() * TAU, 1.4)
		if rng.randf() < 0.4:
			_put_hd(node, "WindTurbine", side * rng.randf_range(150.0, 330.0), d0 + 50.0, 0.0, 1.3)
	_put_hd(node, "PowerPylon", 30.0, d0 + 60.0, 0.0)


# ---------------------------------------------------------------- traffic

func _start_traffic() -> void:
	_glow_quad = QuadMesh.new()
	_glow_quad.size = Vector2(5.0, 15.0)
	_glow_quad.orientation = PlaneMesh.FACE_Y
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/headlight.gdshader")
	_glow_quad.material = sm
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 84:
		var name: String = CARS[rng.randi() % CARS.size()]
		var mi := MeshInstance3D.new()
		mi.mesh = CityKit.prop(name)
		add_child(mi)
		mi.set_instance_shader_parameter("paint", rng.randf())
		var g := MeshInstance3D.new()
		g.mesh = _glow_quad
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.position = Vector3(0, 0.12, -10.0 if name != "Car_Bus" else -13.0)
		mi.add_child(g)
		var t := {"node": mi, "d": 0.0, "lane": i % 6, "v": rng.randf_range(11.0, 19.0)}
		traffic.append(t)
		_place_car(t, -m.rail.position.z + rng.randf_range(-60.0, 900.0))


func _place_car(t: Dictionary, d: float) -> void:
	t.d = d
	if t.d < 170.0:
		t.d += 900.0


func _drive(delta: float) -> void:
	rotors = rotors.filter(func(r): return is_instance_valid(r))
	for r in rotors:
		r.rotate_object_local(Vector3(0, 0, 1), delta * 0.9)
	var here: float = -m.rail.position.z
	for t in traffic:
		var go := 1.0 if t.lane < 3 else -1.0
		t.d += t.v * go * delta
		if t.d < here - 50.0:
			t.d += 960.0
		elif t.d > here + 920.0:
			t.d -= 960.0
		var zn := zone(t.d)
		var lane: float
		if zn == 0 or zn == 3:
			lane = 4.6 + 4.6 * (t.lane % 3)
		elif zn == 1:
			lane = 4.0
		else:
			lane = 2.1 + 4.1 * (t.lane % 2)
		var n: MeshInstance3D = t.node
		var u := lane * go
		n.visible = t.d > 160.0
		n.position = Vector3(u + Land.path_x(-t.d), land.height_at(u + Land.path_x(-t.d), -t.d) if zn == 2 else float(m.GROUND_Y), -t.d)
		if zn == 2 and absf(t.d - zones.w) < 92.0:
			n.position.y = m.GROUND_Y
		n.rotation.y = 0.0 if go > 0.0 else PI


# ---------------------------------------------------------------- the Brood bring a tower down

func _brood_strike(t: Dictionary) -> void:
	if t.b.is_empty() or t.b.gone or not is_instance_valid(t.b.node):
		return
	var c: Vector3 = t.b.box.get_center()
	var foot := Vector3(c.x - t.side * 6.0, m.GROUND_Y + 12.0, c.z)
	if beam == null:
		beam = MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 1.6
		cy.bottom_radius = 0.9
		cy.height = 1.0
		beam.mesh = cy
		beam.material_override = FX.glow_mat(Color(0.55, 1.0, 0.25), 6.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
	var from := foot + Vector3(-t.side * 60.0, 260.0, -120.0)
	var dir := (foot - from)
	beam.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, -dir.normalized())).scaled_local(Vector3(1, dir.length(), 1)), (from + foot) * 0.5)
	beam.visible = true
	var tw := create_tween()
	tw.tween_property(beam, "scale", Vector3(0.05, dir.length(), 0.05), 0.5).set_delay(0.35)
	tw.tween_callback(func(): beam.visible = false)
	Audio.play("big_boom", -2.0, 0.8)
	wreck.puff(foot, 14.0, 0.9, true, Color(0.8, 1.0, 0.5), 5)
	wreck.topple(t.b, Vector3(-t.side, 0, 0.12).normalized())


## The nearest building ahead that still stands (the film aims the guns at it).
func film_target(from: Vector3) -> Vector3:
	var best := from + Vector3(0, 0, -150)
	var bd := 1e9
	for b in targets:
		if b.gone or not is_instance_valid(b.node):
			continue
		var c: Vector3 = b.box.get_center()
		var ahead := from.z - c.z
		if ahead < 55.0 or ahead > 240.0:
			continue
		if b.broken and b.alive.size() < b.info.chunks.size() * 0.5:
			continue
		if ahead < bd:
			bd = ahead
			best = Vector3(c.x, b.box.position.y + minf(b.box.size.y * 0.22, 14.0), c.z)
	return best
