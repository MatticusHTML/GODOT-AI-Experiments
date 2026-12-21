extends Node3D
## Earth's landscape for Mission 1: real terrain instead of a flat floor, with towns, cities, farms, roads and traffic.
##
## The squad flies down a wide valley. The valley floor stays low and nearly flat under the flight path (so nothing
## blocks the player and ground enemies can always be hit), and the land rises into hills and mountains to the sides.
## The land is built in square chunks from a height function, a little ahead of the squad, and dropped behind it.
## Buildings, trees and cars are the Blender models in assets/earth3d (tools/blender/earth_props.py).
##
## The mission calls three things:  setup(mission, flat_ground)  once,  advance(dist)  every frame,
## and  height_at(x, z)  to stand turrets and land vehicles on the ground.

const CHUNK := 120.0            # meters per chunk side
const CELLS := 16               # quads per chunk side
const AHEAD := 1320.0           # build land this far in front of the squad
const BEHIND := 180.0
const HALF_WIDTH := 660.0
const FLAT_HALF := 50.0         # the valley floor: this far either side of the flight path stays low
const HILLS_FULL := 150.0       # by this distance the hills are at full height
const WATER_DROP := 1.3         # the water surface sits this far under the valley floor
const ROAD_OFFSET := 37.0       # the highway runs this far to the right of the flight path
const PROP_VIS := 900.0         # scenery models are not drawn past this distance

var m: Node3D                   # the mission
var ground_y := -11.0
var chunks: Dictionary = {}     # Vector2i -> Node3D
var queue: Array = []           # chunk keys waiting to be built, nearest first
var land_mat: Material
var road_mat: Material
var meshes: Dictionary = {}     # model name -> Mesh (the one mesh inside the .glb)
var scenes: Dictionary = {}     # model name -> PackedScene
var cars: Array = []            # {node, z, lane, speed}
var rotors: Array = []          # wind turbine rotors that turn
var n_hill := FastNoiseLite.new()
var n_detail := FastNoiseLite.new()
var n_town := FastNoiseLite.new()
var n_wood := FastNoiseLite.new()
var style := ""                 # "" = the normal look; "A", "B" or "C" = the Earth look test (see EarthStyle)
var cells := CELLS
var built := 0                  # for the tests
var build_ms := 0               # how long the first fill took

const CAR_MODELS := ["Car_Sedan", "Car_Hatch", "Car_SUV", "Car_Sport", "Pickup", "Van", "Truck", "Bus", "Ambulance", "Car_Police"]
const TOWN_COLORS := [Color(0.4, 0.41, 0.42), Color(0.56, 0.55, 0.5), Color(0.3, 0.5, 0.25), Color(0.42, 0.58, 0.3),
	Color(0.47, 0.47, 0.46), Color(0.35, 0.53, 0.28), Color(0.6, 0.55, 0.42)]
const CROSS_EVERY := 240.0      # in towns a side street crosses the valley this often
const FIELD_COLORS := [Color(0.38, 0.55, 0.22), Color(0.5, 0.6, 0.25), Color(0.68, 0.64, 0.3), Color(0.33, 0.48, 0.2),
	Color(0.55, 0.45, 0.26), Color(0.44, 0.6, 0.3)]


func setup(mission: Node3D, flat_ground: MeshInstance3D) -> void:
	m = mission
	ground_y = m.GROUND_Y
	n_hill.seed = 7
	n_hill.frequency = 0.0032
	n_hill.fractal_octaves = 4
	n_detail.seed = 21
	n_detail.frequency = 0.02
	n_detail.fractal_octaves = 3
	n_town.seed = 5
	n_town.frequency = 0.0011
	n_town.fractal_octaves = 2
	n_wood.seed = 13
	n_wood.frequency = 0.008
	# the old flat floor becomes the water: lakes show wherever the land dips under it, and it is the sea beyond the land
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.1, 0.3, 0.42)
	water.metallic = 0.3
	water.roughness = 0.12
	flat_ground.material_override = water
	flat_ground.scale = Vector3(2.6, 1.0, 2.6)
	flat_ground.position.y = ground_y - WATER_DROP
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.vertex_color_is_srgb = true
	lm.roughness = 0.95
	land_mat = lm
	var rm := StandardMaterial3D.new()
	rm.vertex_color_use_as_albedo = true
	rm.vertex_color_is_srgb = true
	rm.roughness = 0.85
	road_mat = rm
	style = EarthStyle.current()
	if style != "" and not EarthStyle.available(style):
		push_warning("Earth style %s has no textures here; using the normal look" % style)
		style = ""
	if style != "":
		land_mat = EarthStyle.terrain_material(style)
		road_mat = EarthStyle.road_material(style)
		cells = 40
	var t0 := Time.get_ticks_msec()
	_load_models()
	# build everything in view before the mission starts, so the takeoff never waits for land
	_want_chunks(0.0)
	while not queue.is_empty():
		_build_chunk(queue.pop_front())
	_spawn_cars()
	_move_cars(0.0)
	build_ms = Time.get_ticks_msec() - t0


func _load_models() -> void:
	var folder := "res://assets/earth_hd" if style != "" else "res://assets/earth3d"
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for f in dir.get_files():
		var file := f.trim_suffix(".import")
		if not file.ends_with(".glb") or scenes.has(file.get_basename()):
			continue
		var ps: PackedScene = load(folder + "/" + file)
		if ps == null:
			continue
		var n := file.get_basename()
		scenes[n] = ps
		var inst := ps.instantiate()
		# the model's one mesh (some models also carry marker nodes, so look for the mesh by type)
		for c in inst.get_children():
			if c is MeshInstance3D:
				meshes[n] = (c as MeshInstance3D).mesh
				break
		if style != "":
			# textured materials go onto the shared mesh resources, so every copy of the model gets them
			var stack: Array = [inst]
			while not stack.is_empty():
				var c: Node = stack.pop_back()
				stack.append_array(c.get_children())
				if c is MeshInstance3D:
					EarthStyle.texture_mesh(style, (c as MeshInstance3D).mesh)
		inst.free()


# ---------------------------------------------------------------- the shape of the land

## Where the middle of the flight path is (side to side) at a given z.
func path_x(z: float) -> float:
	return sin(-z * 0.0011) * 25.0


## 0 in open country, rising to 1 in the middle of a town or city, as you fly along.
func town_at(z: float) -> float:
	return clampf((n_town.get_noise_1d(z) + 0.05) * 2.4, 0.0, 1.0)


func height_at(x: float, z: float) -> float:
	var d := absf(x - path_x(z))
	var rise := smoothstep(FLAT_HALF, HILLS_FULL, d)
	# the valley floor: gentle bumps, never high enough to get in the player's way
	var floor_h := ground_y + n_detail.get_noise_2d(x, z) * 0.9 + 0.2
	if rise <= 0.0:
		return _flatten_base(x, z, floor_h)
	var hill := n_hill.get_noise_2d(x, z)          # -1..1
	var big := maxf(0.0, hill + 0.15)
	# lower, flatter land where towns stand; proper mountains further out
	var calm := 1.0 - 0.75 * town_at(z) * (1.0 - smoothstep(250.0, 420.0, d))
	var far := 0.55 + 0.45 * smoothstep(150.0, 520.0, d)
	var h := pow(big, 1.35) * 150.0 * far * calm + n_detail.get_noise_2d(x * 0.5, z * 0.5) * 5.0 * rise
	# hollows fill with water: lakes and inlets to the sides of the valley
	if hill < -0.32:
		h -= (-0.32 - hill) * 60.0
	return _flatten_base(x, z, lerpf(floor_h, ground_y + h, rise))


## The launch base at the start of the mission stands on dead-flat ground.
func _flatten_base(x: float, z: float, h: float) -> float:
	var ex := maxf(absf(x) - 75.0, 0.0)
	var ez := maxf(maxf(z - 95.0, -150.0 - z), 0.0)
	var k := clampf(maxf(ex, ez) / 45.0, 0.0, 1.0)
	return lerpf(ground_y, h, k * k * (3.0 - 2.0 * k))


func _in_base(x: float, z: float) -> bool:
	return absf(x) < 85.0 and z < 105.0 and z > -160.0


func _hash(a: int, b: int) -> int:
	return absi((a * 73856093) ^ (b * 19349663) ^ 0x5bd1e995)


func _land_color(x: float, z: float, h: float, slope: float) -> Color:
	var rel := h - ground_y
	if rel < -WATER_DROP + 0.5:
		return Color(0.62, 0.58, 0.42).lerp(Color(0.2, 0.35, 0.35), clampf((-WATER_DROP + 0.5 - rel) / 3.0, 0.0, 1.0))
	if rel > 95.0:
		return Color(0.93, 0.95, 0.98)                      # snow
	if slope > 0.75 or rel > 70.0:
		return Color(0.45, 0.43, 0.4).lerp(Color(0.56, 0.54, 0.5), n_detail.get_noise_2d(x * 3.0, z * 3.0) * 0.5 + 0.5)
	var wood := n_wood.get_noise_2d(x, z)
	var town := town_at(z)
	if slope < 0.16 and rel < 22.0 and wood < 0.2:
		if town > 0.5 and absf(x - path_x(z)) < 330.0:
			# town and city blocks: paved lots, yards and parks
			return TOWN_COLORS[_hash(int(floor(x / 38.0)) + 7, int(floor(z / 38.0))) % TOWN_COLORS.size()]
		# farmland: a patchwork of fields
		var c: Color = FIELD_COLORS[_hash(int(floor(x / 46.0)), int(floor(z / 46.0))) % FIELD_COLORS.size()]
		return c.lerp(Color(0.36, 0.5, 0.24), 0.25)
	if wood > 0.2:
		return Color(0.16, 0.33, 0.15).lerp(Color(0.24, 0.42, 0.18), wood)   # forest floor
	return Color(0.34, 0.52, 0.24).lerp(Color(0.5, 0.56, 0.3), clampf(rel / 60.0, 0.0, 1.0))


## The Earth look test: how much of each ground texture a spot gets, and a soft tint.
## Returns [weights 0-3 (grass, crop, soil, forest), weights 4-7 (rock, sand, snow, paving), tint (0.5 = none)].
func _land_mix(x: float, z: float, h: float, slope: float) -> Array:
	var w := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var tint := Color(0.5, 0.5, 0.5)
	var rel := h - ground_y
	var wood := n_wood.get_noise_2d(x, z)
	var town := town_at(z)
	if rel < -WATER_DROP + 0.5:
		w[5] = 1.0
		var wet := clampf((-WATER_DROP + 0.5 - rel) / 3.0, 0.0, 1.0)
		tint = Color(0.5, 0.5, 0.5).lerp(Color(0.3, 0.34, 0.34), wet)
	elif rel > 95.0 or (rel > 82.0 and slope < 0.6):
		w[6] = 1.0
	elif slope > 0.75 or rel > 70.0:
		w[4] = 1.0
		if rel > 82.0:
			w[6] = clampf((rel - 82.0) / 13.0, 0.0, 1.0)
	elif slope < 0.16 and rel < 22.0 and wood < 0.2:
		if town > 0.5 and absf(x - path_x(z)) < 330.0:
			var lot: Color = TOWN_COLORS[_hash(int(floor(x / 38.0)) + 7, int(floor(z / 38.0))) % TOWN_COLORS.size()]
			if lot.g > lot.r + 0.08:
				w[0] = 1.0                # parks and yards
			else:
				w[7] = 1.0                # paved lots
				tint = Color(lot.r, lot.g, lot.b) * 1.05
		else:
			var f := _hash(int(floor(x / 46.0)), int(floor(z / 46.0))) % FIELD_COLORS.size()
			var fc: Color = FIELD_COLORS[f]
			if f == 2:
				w[1] = 1.0                # ripe crop
			elif f == 4:
				w[2] = 1.0                # plowed soil
			elif f == 1:
				w[1] = 0.5
				w[0] = 0.5
			else:
				w[0] = 1.0
			tint = Color(0.5, 0.5, 0.5).lerp(fc * Color(1.1, 0.9, 1.6), 0.3)
	elif wood > 0.2:
		w[3] = clampf((wood - 0.2) * 5.0, 0.0, 1.0)
		w[0] = 1.0 - w[3]
	else:
		w[0] = 1.0
		tint = Color(0.5, 0.5, 0.5).lerp(Color(0.56, 0.54, 0.42), clampf(rel / 60.0, 0.0, 1.0))
	# rocky patches on steeper grass
	if slope > 0.45 and w[4] < 1.0:
		var r := clampf((slope - 0.45) / 0.3, 0.0, 1.0)
		for i in 8:
			w[i] *= 1.0 - r
		w[4] += r
	return [Color(w[0], w[1], w[2], w[3]), Color(w[4], w[5], w[6], w[7]), tint]


# ---------------------------------------------------------------- chunks

func advance(_dist: float) -> void:
	# go by where the squad really is in the world
	var dist: float = -m.rail.position.z
	_want_chunks(dist)
	# build a little each frame so the game never hitches
	for i in 2:
		if queue.is_empty():
			break
		_build_chunk(queue.pop_front())
	var rz := -dist
	for key in chunks.keys():
		if key.y * CHUNK > rz + BEHIND + CHUNK:
			chunks[key].queue_free()
			chunks.erase(key)
	_move_cars(rz)
	for r in rotors:
		if is_instance_valid(r):
			r.rotate_object_local(Vector3.FORWARD, 1.2 * minf(get_process_delta_time(), 0.05))


func _want_chunks(dist: float) -> void:
	var rz := -dist
	var z0 := int(floor((rz - AHEAD) / CHUNK))
	var z1 := int(floor((rz + BEHIND) / CHUNK))
	var cx := path_x(rz)
	var x0 := int(floor((cx - HALF_WIDTH) / CHUNK))
	var x1 := int(floor((cx + HALF_WIDTH) / CHUNK))
	for cz in range(z1, z0 - 1, -1):          # nearest rows first
		for ix in range(x0, x1 + 1):
			var key := Vector2i(ix, cz)
			if not chunks.has(key) and not queue.has(key):
				queue.append(key)


func _build_chunk(key: Vector2i) -> void:
	var ox := key.x * CHUNK
	var oz := key.y * CHUNK
	var step := CHUNK / cells
	var n := cells + 1
	# heights with one extra ring, so normals match across chunk edges
	var hs := PackedFloat32Array()
	hs.resize((n + 2) * (n + 2))
	for j in n + 2:
		for i in n + 2:
			hs[j * (n + 2) + i] = height_at(ox + (i - 1) * step, oz + (j - 1) * step)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var cw0 := PackedFloat32Array()
	var cw1 := PackedFloat32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	cols.resize(n * n)
	if style != "":
		cw0.resize(n * n * 4)
		cw1.resize(n * n * 4)
	for j in n:
		for i in n:
			var a := (j + 1) * (n + 2) + (i + 1)
			var h := hs[a]
			var dx := hs[a + 1] - hs[a - 1]
			var dz := hs[a + (n + 2)] - hs[a - (n + 2)]
			var nrm := Vector3(-dx, 2.0 * step, -dz).normalized()
			var x := ox + i * step
			var z := oz + j * step
			verts[j * n + i] = Vector3(i * step, h, j * step)
			norms[j * n + i] = nrm
			if style == "":
				cols[j * n + i] = _land_color(x, z, h, 1.0 - nrm.y)
			else:
				var mix := _land_mix(x, z, h, 1.0 - nrm.y)
				cols[j * n + i] = mix[2]
				for c in 4:
					cw0[(j * n + i) * 4 + c] = mix[0][c]
					cw1[(j * n + i) * 4 + c] = mix[1][c]
	var idx := PackedInt32Array()
	idx.resize(cells * cells * 6)
	var k := 0
	for j in cells:
		for i in cells:
			var a := j * n + i
			idx[k] = a
			idx[k + 1] = a + 1
			idx[k + 2] = a + n
			idx[k + 3] = a + 1
			idx[k + 4] = a + n + 1
			idx[k + 5] = a + n
			k += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	if style == "":
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	else:
		arrays[Mesh.ARRAY_CUSTOM0] = cw0
		arrays[Mesh.ARRAY_CUSTOM1] = cw1
		var fmt := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | \
			(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, fmt)
	var node := Node3D.new()
	node.position = Vector3(ox, 0, oz)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = land_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	add_child(node)
	chunks[key] = node
	built += 1
	_decorate(key, node, ox, oz)
	_road_piece(node, ox, oz)
	_side_street(node, ox, oz)


# ---------------------------------------------------------------- towns, farms, forests

## Collects where each model goes in this chunk, then makes one MultiMesh per model.
func _decorate(key: Vector2i, node: Node3D, ox: float, oz: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash(key.x, key.y)
	var put: Dictionary = {}       # model -> Array of Transform3D (chunk space)
	var cz := oz + CHUNK * 0.5
	var town := town_at(cz)
	var mid := absf(ox + CHUNK * 0.5 - path_x(cz))
	if mid > 420.0:
		_forest(rng, put, ox, oz, 4)
		_make_multimeshes(node, put)
		return
	var tries := 4
	if town > 0.75:
		tries = 16
	elif town > 0.4:
		tries = 11
	for i in tries:
		var x := ox + rng.randf() * CHUNK
		var z := oz + rng.randf() * CHUNK
		var d := absf(x - path_x(z))
		if d < 34.0 or _in_base(x, z) or absf(x - path_x(z) - ROAD_OFFSET) < 12.0 or absf(z - _street_z(z)) < 9.0:
			continue
		var h := height_at(x, z)
		if h < ground_y - WATER_DROP + 0.6:
			if rng.randf() < 0.25 and d > 60.0:
				_add(put, "Sailboat", Vector3(x - ox, ground_y - WATER_DROP, z - oz), rng.randf() * TAU, 1.5)
			continue
		var slope := absf(height_at(x + 6.0, z) - h) + absf(height_at(x, z + 6.0) - h)
		if slope > 3.5:
			continue
		# fronts look toward the flight path (model fronts face -Z, turned to face the valley)
		var face := (PI * 0.5 if x > path_x(z) else -PI * 0.5) + rng.randf_range(-0.25, 0.25)
		var name := ""
		var s := 1.0
		if town > 0.75:
			# a city: towers stand back from the valley, shops and flats line it
			if d > 95.0:
				name = ["Skyscraper_A", "Skyscraper_B", "Office", "Office", "Apartment", "Crane"][rng.randi() % 6]
			elif d > 55.0:
				name = ["Office", "Apartment", "Apartment", "Factory", "Warehouse", "Church", "Storage_Tank"][rng.randi() % 7]
			else:
				name = ["Shop_Row", "Gas_Station", "House_Hip", "Apartment", "Billboard", "Building_Ruin"][rng.randi() % 6]
		elif town > 0.4:
			# a town: houses, a church, a water tower
			if d > 70.0:
				name = ["House_Gable", "House_Hip", "House_Gable", "Farmhouse", "WaterTower", "Church", "Warehouse", "House_Burning",
					"Grid_FlakGun"][rng.randi() % 9]
			else:
				name = ["House_Gable", "House_Hip", "Shop_Row", "Gas_Station", "Tree_Round", "StreetLamp"][rng.randi() % 6]
		else:
			# countryside: farms, turbines, pylons, the odd crater from the invasion
			var roll := rng.randf()
			if roll < 0.22:
				name = "Farmhouse"
				_add(put, "Barn", Vector3(x - ox + 18.0, height_at(x + 18.0, z + 6.0), z - oz + 6.0), face + 0.4, 1.0)
				_add(put, "Silo", Vector3(x - ox + 28.0, height_at(x + 28.0, z - 6.0), z - oz - 6.0), 0.0, 1.0)
				for b in 5:
					var bx := x + rng.randf_range(-30, 30)
					var bz := z + rng.randf_range(-30, 30)
					_add(put, "Haybale", Vector3(bx - ox, height_at(bx, bz), bz - oz), rng.randf() * TAU, 1.3)
			elif roll < 0.3 and d > 110.0:
				name = "WindTurbine"
			elif roll < 0.38 and d > 60.0:
				name = "PowerPylon"
				face = 0.0
			elif roll < 0.46:
				name = "Brood_Pod_Crater" if rng.randf() < 0.4 else "Crater"
				for b in 3:
					var tx := x + rng.randf_range(-16, 16)
					var tz := z + rng.randf_range(-16, 16)
					_add(put, "Tree_Burnt", Vector3(tx - ox, height_at(tx, tz), tz - oz), rng.randf() * TAU, 1.0)
			elif roll < 0.52 and d > 80.0:
				name = "RadioTower" if rng.randf() < 0.3 else "Grid_Radar"
			elif roll < 0.6:
				name = "Brood_Growth"
				s = 1.4
			else:
				name = ["Tree_Oak", "Tree_Clump", "Poplar", "Rock_Cluster", "Bush"][rng.randi() % 5]
				s = rng.randf_range(0.8, 1.4)
		if name == "" or not scenes.has(name):
			continue
		# nothing tall close to the flight path
		if d < 55.0 and name in ["Apartment", "Office", "Church", "WaterTower", "Building_Ruin", "Billboard"]:
			continue
		if name in ["WindTurbine", "Building_Ruin", "House_Burning", "Brood_Pod_Crater", "Crater"]:
			_place_single(node, name, Vector3(x - ox, h, z - oz), face, s)
		else:
			_add(put, name, Vector3(x - ox, h, z - oz), face, s)
	_forest(rng, put, ox, oz, 5 if town < 0.4 else 2)
	_make_multimeshes(node, put)


func _forest(rng: RandomNumberGenerator, put: Dictionary, ox: float, oz: float, tries: int) -> void:
	for i in tries:
		var x := ox + rng.randf() * CHUNK
		var z := oz + rng.randf() * CHUNK
		if absf(x - path_x(z)) < 30.0 or _in_base(x, z) or absf(x - path_x(z) - ROAD_OFFSET) < 12.0:
			continue
		var h := height_at(x, z)
		var rel := h - ground_y
		if rel < -WATER_DROP + 0.8 or rel > 80.0 or n_wood.get_noise_2d(x, z) < 0.05:
			continue
		for t in 3:
			var tx := x + rng.randf_range(-16, 16)
			var tz := z + rng.randf_range(-16, 16)
			var th := height_at(tx, tz)
			if th - ground_y < -WATER_DROP + 0.8:
				continue
			_add(put, "Pine_Clump" if rel > 25.0 or rng.randf() < 0.4 else "Tree_Clump", Vector3(tx - ox, th, tz - oz),
				rng.randf() * TAU, rng.randf_range(0.9, 1.6))


func _add(put: Dictionary, name: String, pos: Vector3, yaw: float, s: float) -> void:
	if not meshes.has(name):
		return
	if not put.has(name):
		put[name] = []
	put[name].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos))


func _make_multimeshes(node: Node3D, put: Dictionary) -> void:
	for name in put:
		var list: Array = put[name]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[name]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = PROP_VIS
		mmi.visibility_range_end_margin = 40.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		node.add_child(mmi)


## Models with a moving part or smoke are placed as their own scene.
func _place_single(node: Node3D, name: String, pos: Vector3, yaw: float, s: float) -> void:
	var inst: Node3D = scenes[name].instantiate()
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * s
	node.add_child(inst)
	var stack: Array = [inst]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		if c is GeometryInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.visibility_range_end = PROP_VIS
		if c.name == "Rotor":
			rotors.append(c)
		elif str(c.name).begins_with("Smoke") or c.name == "Spore_Vent":
			_smoke(c as Node3D, c.name == "Spore_Vent")


## A cheap column of smoke (or green spores) rising from a marker.
func _smoke(at: Node3D, spores: bool) -> void:
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.direction = Vector3(0.25, 1, 0)
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 7.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 9.0
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(0.5, 0.9, 0.3, 0.3) if spores else Color(0.12, 0.11, 0.1, 0.42)
	q.material = mat
	p.mesh = q
	p.visibility_range_end = PROP_VIS
	at.add_child(p)


# ---------------------------------------------------------------- the highway and its traffic

func road_x(z: float) -> float:
	return path_x(z) + ROAD_OFFSET


func road_y(z: float) -> float:
	return height_at(road_x(z), z) + 0.25


## The stretch of highway that crosses this chunk: a grey ribbon with a dashed center line, laid on the valley floor.
func _road_piece(node: Node3D, ox: float, oz: float) -> void:
	var rx_mid := road_x(oz + CHUNK * 0.5)
	if rx_mid < ox - 20.0 or rx_mid >= ox + CHUNK + 20.0:
		return
	# only the chunk that holds the road's middle builds it, so pieces never double up
	if rx_mid < ox or rx_mid >= ox + CHUNK:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 10.0
	var count := int(CHUNK / seg)
	for i in count:
		var z0 := oz + i * seg
		var z1 := z0 + seg
		if _in_base(road_x(z0), z0) or _in_base(road_x(z1), z1):
			continue          # the launch base has its own tarmac
		var a := Vector3(road_x(z0) - ox, road_y(z0), z0 - oz)
		var b := Vector3(road_x(z1) - ox, road_y(z1), z1 - oz)
		_quad(st, a, b, 5.0, 0.0, Color(0.2, 0.2, 0.22))
		_quad(st, a, b, 5.6, 5.0, Color(0.75, 0.75, 0.7))          # pale shoulders
		_quad(st, a, b, -5.0, -5.6, Color(0.75, 0.75, 0.7))
		_quad(st, a, b, 0.0, -5.0, Color(0.2, 0.2, 0.22))
		if i % 2 == 0:
			var up := Vector3(0, 0.04, 0)
			_quad(st, a + up, a.lerp(b, 0.6) + up, 0.18, -0.18, Color(0.95, 0.9, 0.55))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = road_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	# signs over the road, the odd wreck on the shoulder
	var pick := _hash(int(ox / CHUNK), int(oz / CHUNK) + 99) % 7
	var sz := oz + 60.0
	if not _in_base(road_x(sz), sz):
		var extra := {}
		if pick == 0:
			_add(extra, "Sign_Gantry", Vector3(road_x(sz) - ox, road_y(sz) - 0.25, sz - oz), 0.0, 1.0)
		elif pick == 1:
			_add(extra, "RoadSign", Vector3(road_x(sz) + 8.0 - ox, road_y(sz) - 0.25, sz - oz), 0.0, 1.3)
		elif pick == 2 and scenes.has("Car_Wreck"):
			_place_single(node, "Car_Wreck", Vector3(road_x(sz) + 7.6 - ox, height_at(road_x(sz) + 7.6, sz), sz - oz), 0.5, 1.6)
		_make_multimeshes(node, extra)
	# street lamps along the road in towns
	if town_at(oz + CHUNK * 0.5) > 0.4 and meshes.has("StreetLamp"):
		var put := {}
		for i in 4:
			var z := oz + 15.0 + i * 30.0
			_add(put, "StreetLamp", Vector3(road_x(z) + 6.5 - ox, road_y(z) - 0.25, z - oz), -PI * 0.5, 1.0)
		_make_multimeshes(node, put)


## Where the nearest side street is (its z), or INF when this stretch is open country.
func _street_z(z: float) -> float:
	var zc := roundf(z / CROSS_EVERY) * CROSS_EVERY
	if town_at(zc) > 0.4 and not _in_base(0.0, zc):
		return zc
	return INF


## In towns, a side street runs across the valley and up toward the hills.
func _side_street(node: Node3D, ox: float, oz: float) -> void:
	var zc := _street_z(oz + CHUNK * 0.5)
	if zc == INF or zc < oz or zc >= oz + CHUNK:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var seg := 7.5
	for i in int(CHUNK / seg):
		var x0 := ox + i * seg
		var x1 := x0 + seg
		if absf(x0 - path_x(zc)) > 330.0:
			continue
		var h0 := height_at(x0, zc)
		var h1 := height_at(x1, zc)
		if minf(h0, h1) < ground_y - WATER_DROP + 0.5 or absf(h1 - h0) > 2.6:
			continue          # no street through water or straight up a cliff
		var a := Vector3(x0 - ox, h0 + 0.22, zc - oz)
		var b := Vector3(x1 - ox, h1 + 0.22, zc - oz)
		st.set_normal(Vector3.UP)
		st.set_color(Color(0.24, 0.24, 0.26))
		for v in [a + Vector3(0, 0, -3.2), b + Vector3(0, 0, -3.2), a + Vector3(0, 0, 3.2),
				a + Vector3(0, 0, 3.2), b + Vector3(0, 0, -3.2), b + Vector3(0, 0, 3.2)]:
			st.add_vertex(v)
		any = true
	if not any:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = road_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


## A flat strip between two points along the road, from side offset x_a to x_b.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, x_a: float, x_b: float, c: Color) -> void:
	var p0 := a + Vector3(x_a, 0, 0)
	var p1 := a + Vector3(x_b, 0, 0)
	var p2 := b + Vector3(x_a, 0, 0)
	var p3 := b + Vector3(x_b, 0, 0)
	st.set_color(c)
	st.set_normal(Vector3.UP)
	for v in [p0, p2, p1, p1, p2, p3]:
		st.add_vertex(v)


func _spawn_cars() -> void:
	var names := CAR_MODELS.filter(func(n): return scenes.has(n))
	if names.is_empty():
		return
	for i in 26:
		var inst: Node3D = scenes[names[i % names.size()]].instantiate()
		var stack: Array = [inst]
		while not stack.is_empty():
			var c: Node = stack.pop_back()
			stack.append_array(c.get_children())
			if c is GeometryInstance3D:
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.scale = Vector3.ONE * 1.6          # a little oversized so traffic reads from the air
		add_child(inst)
		var away := i % 2 == 0
		cars.append({"node": inst, "z": -200.0 - i * 47.0, "lane": 2.6 if away else -2.6,
			"speed": (-1.0 if away else 1.0) * randf_range(20.0, 34.0)})


## Cars drive along the highway and wrap around, so there is always traffic near the squad.
func _move_cars(rz: float) -> void:
	var dt := minf(get_process_delta_time(), 0.05)
	for c in cars:
		c.z += c.speed * dt
		if c.z > rz + 120.0:
			c.z -= 1250.0
		elif c.z < rz - 1130.0:
			c.z += 1250.0
		var z: float = c.z
		var node: Node3D = c.node
		if _in_base(road_x(z), z):
			node.visible = false
			continue
		node.visible = true
		node.position = Vector3(road_x(z) + c.lane, road_y(z) + 0.05, z)
		# model fronts face -Z: cars driving toward +Z turn around
		node.rotation.y = (0.0 if c.speed < 0.0 else PI) + (path_x(z - 6.0) - path_x(z + 6.0)) * 0.08 * (1.0 if c.speed < 0.0 else -1.0)
