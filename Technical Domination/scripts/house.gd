class_name House
extends Node3D
## Builds the house from HouseMap, and answers questions about it:
## "how do I walk there?", "can I see that?", "which room is this?"

const CELL := 2.0   ## one room square
const NAV := 0.5    ## path finding uses a finer grid
const NAV_REGION := Rect2i(-13, -13, 75, 60)

var sections: Array[WallSection] = []
var nav := AStarGrid2D.new()
var yard_nav := AStarGrid2D.new()     ## the same map, but the house itself is off limits
var cols := 0
var rows := 0
var server_node: Node3D

var mat_cap_brick := _flat(Color("23262c"))
var mat_cap_soft := _flat(Color("d9c7a3"))
var mat_steel := _flat(Color("8d98a6"), 0.75, 0.38)
var mat_steel_dark := _flat(Color("5b6571"), 0.75, 0.4)
var mat_hazard := _hazard()
var mat_rubble := _flat(Color("a89a85"))
var mat_frame := _flat(Color("e8e0d0"))
var mat_board := _flat(Color("a9713c"))
var _wall_mats := {}


func build() -> void:
	rows = (HouseMap.PLAN.size() - 1) / 2
	cols = (HouseMap.PLAN[0].length() - 1) / 2
	for n: AStarGrid2D in [nav, yard_nav]:
		n.region = NAV_REGION
		n.cell_size = Vector2(NAV, NAV)
		n.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		n.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		n.update()
	_build_ground()
	_build_floors()
	_build_walls()
	_build_furniture()
	for x in range(NAV_REGION.position.x, NAV_REGION.end.x):
		for z in range(NAV_REGION.position.y, NAV_REGION.end.y):
			var indoors := x >= 0 and z >= 0 and x * NAV <= cols * CELL and z * NAV <= rows * CELL
			yard_nav.set_point_solid(Vector2i(x, z), indoors or nav.is_point_solid(Vector2i(x, z)))


## For testing: doors and windows that have something standing in front of them.
func blocked_openings() -> PackedStringArray:
	var out: PackedStringArray = []
	for s in sections:
		if s.state == WallSection.State.BRICK:
			continue
		for side: float in [-1.0, 1.0]:
			if not is_free(to_nav(s.spot(side, 0.5))):
				out.append("%s at %s, side %d" % [s.describe(), s.position, side])
	return out


## Which room letter is at this spot ("" = outside).
func room_at(p: Vector3) -> String:
	var c := floori(p.x / CELL)
	var r := floori(p.z / CELL)
	return _room(r, c)


func room_name_at(p: Vector3) -> String:
	var r := room_at(p)
	return "yard" if r == "" else HouseMap.ROOMS[r]["name"]


func _room(r: int, c: int) -> String:
	if r < 0 or c < 0 or r >= rows or c >= cols:
		return ""
	return HouseMap.PLAN[r * 2 + 1][c * 2 + 1]


func section_near(p: Vector3, reach := 0.8) -> WallSection:
	var best: WallSection = null
	var best_d := reach
	for s in sections:
		var local := p - s.position
		var d := absf(local.dot(s.normal)) + maxf(0.0, absf(local.dot(s.along)) - 1.0) * 2.0
		if d < best_d:
			best_d = d
			best = s
	return best


# ------------------------------------------------------------- walking around

func to_nav(p: Vector3) -> Vector2i:
	var c := Vector2i(roundi(p.x / NAV), roundi(p.z / NAV))
	return c.clamp(NAV_REGION.position, NAV_REGION.end - Vector2i.ONE)      # stay on the map


func from_nav(c: Vector2i) -> Vector3:
	return Vector3(c.x * NAV, 0, c.y * NAV)


func is_free(c: Vector2i) -> bool:
	return nav.is_in_boundsv(c) and not nav.is_point_solid(c)


## The closest spot to p where a person can stand.
func free_spot(p: Vector3) -> Vector3:
	var c := to_nav(p)
	if is_free(c):
		return from_nav(c)
	var best := c
	var best_d := INF
	for dx in range(-5, 6):
		for dy in range(-5, 6):
			var n := c + Vector2i(dx, dy)
			var d := from_nav(n).distance_to(Vector3(p.x, 0, p.z))
			if is_free(n) and d < best_d:
				best_d = d
				best = n
	return from_nav(best)


## A walking path. Boarded doors and windows count as "slow", not as "blocked":
## whoever walks into one smashes it.
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := to_nav(free_spot(from))
	var b := to_nav(free_spot(to))
	var ids: Array[Vector2i] = []
	if not yard_nav.is_point_solid(a) and not yard_nav.is_point_solid(b):
		ids = yard_nav.get_id_path(a, b)      # yard to yard: walk around the house, not through it
	if ids.is_empty():
		ids = nav.get_id_path(a, b)
	if ids.is_empty():
		return out
	# skip points we can walk past in a straight line, so nobody walks in zigzags
	var i := 0
	out.append(from_nav(ids[0]))
	while i < ids.size() - 1:
		var j := mini(ids.size() - 1, i + 24)
		while j > i + 1 and not _straight(ids[i], ids[j]):
			j -= 1
		out.append(from_nav(ids[j]))
		i = j
	return out


func path_length(path: PackedVector3Array) -> float:
	var d := 0.0
	for i in range(1, path.size()):
		d += path[i].distance_to(path[i - 1])
	return d


func _straight(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in steps + 1:
		var p := Vector2(a).lerp(Vector2(b), float(i) / steps)
		for c: Vector2i in [Vector2i(floori(p.x), floori(p.y)), Vector2i(ceili(p.x), ceili(p.y)), Vector2i(floori(p.x), ceili(p.y)), Vector2i(ceili(p.x), floori(p.y))]:
			if not is_free(c) or (nav.get_point_weight_scale(c) > 1.5 and c != a and c != b):
				return false
	return true


func update_nav(s: WallSection) -> void:
	for i in [-1, 0, 1]:
		var c := to_nav(s.position + s.along * (i * NAV))
		nav.set_point_solid(c, s.is_solid())
		var weight := 1.0
		if s.state == WallSection.State.BOARDED:
			weight = 16.0
		elif s.kind == "window":
			weight = 4.0
		nav.set_point_weight_scale(c, weight)


# --------------------------------------------------------------------- seeing

## Is there a clear line between two points? layer 1 = walls, layer 2 = low cover.
func clear_line(a: Vector3, b: Vector3, mask := 1) -> bool:
	return ray(a, b, mask).is_empty()


func ray(a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask)
	return get_world_3d().direct_space_state.intersect_ray(q)


# ------------------------------------------------------------------- building

func wall_material(room: String, brick: bool) -> Material:
	var key := room + ("#" if brick else "")
	if room != "":
		key = room
	if not _wall_mats.has(key):
		var m := StandardMaterial3D.new()
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.roughness = 0.9
		if room == "":
			m.albedo_texture = load("res://assets/textures/%s.png" % ("brick" if brick else "siding"))
			m.albedo_color = Color.WHITE if brick else Color("fff3df")
			m.uv1_scale = Vector3.ONE * (0.6 if brick else 0.5)
		else:
			m.albedo_texture = load("res://assets/textures/plaster.png")
			m.albedo_color = (HouseMap.ROOMS[room]["paint"] as Color).lightened(0.25) * 1.35
			m.uv1_scale = Vector3.ONE * 0.5
		_wall_mats[key] = m
	return _wall_mats[key]


func _build_ground() -> void:
	var grass := _picture("grass", 0.22, Color("9fc27c"))
	_slab(Vector3(12, -0.06, 5), Vector2(60, 28), grass)
	var street := _picture("street", 0.2, Color("a5adba"))
	_slab(Vector3(12, -0.05, 25), Vector2(60, 12), street)
	_slab(Vector3(12, -0.035, 18.6), Vector2(60, 1.1), _flat(Color("9a9c9f")))
	_slab(Vector3(11, -0.03, 17.1), Vector2(1.8, 2.4), _flat(Color("a9aaa8")))
	for i in 9:
		_slab(Vector3(-10 + i * 6, -0.04, 25.2), Vector2(2.4, 0.18), _flat(Color("d8cf9a")))


func _build_floors() -> void:
	for r in rows:
		for c in cols:
			var room: Dictionary = HouseMap.ROOMS[_room(r, c)]
			_slab(Vector3((c + 0.5) * CELL, 0, (r + 0.5) * CELL), Vector2(CELL, CELL), _picture(room["floor"], 0.35, Color.WHITE))
	# one warm lamp per room (no shadows: cheap for the graphics card)
	for l: Array in [["K", 4, 3, 7], ["S", 12, 3, 7.5], ["B", 20, 3, 7], ["H", 4, 7, 5], ["H", 12, 7, 5], ["H", 20, 7, 5],
			["L", 5, 12, 8], ["T", 11, 10, 3.5], ["H", 13, 10, 3.5], ["E", 12, 14, 4.5], ["G", 19, 12, 8]]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(l[1], 2.7, l[2])
		lamp.omni_range = l[3]
		lamp.omni_attenuation = 0.8
		lamp.light_energy = 1.5
		lamp.light_color = HouseMap.ROOMS[l[0]]["lamp"]
		lamp.light_specular = 0.2
		add_child(lamp)


func _build_walls() -> void:
	var posts := {}
	for li in HouseMap.PLAN.size():
		var line: String = HouseMap.PLAN[li]
		for ci in line.length():
			var horizontal := li % 2 == 0 and ci % 2 == 1
			var vertical := li % 2 == 1 and ci % 2 == 0
			if not (horizontal or vertical) or line[ci] == " ":
				continue
			var center: Vector3
			var a: String
			var b: String
			if horizontal:
				center = Vector3(ci * 0.5 * CELL, 0, li * 0.5 * CELL)
				a = _room(li / 2 - 1, ci / 2)
				b = _room(li / 2, ci / 2)
			else:
				center = Vector3(ci * 0.5 * CELL, 0, li * 0.5 * CELL)
				a = _room(li / 2, ci / 2 - 1)
				b = _room(li / 2, ci / 2)
			var kind: String = {"=": "wall", "-": "wall", "d": "door", "w": "window"}[line[ci]]
			var state := WallSection.State.SOFT
			if line[ci] == "=":
				state = WallSection.State.BRICK
			elif kind != "wall":
				state = WallSection.State.BOARDED if a == "" or b == "" else WallSection.State.OPEN
			var s := WallSection.new()
			add_child(s)
			s.setup(self, sections.size(), center, horizontal, kind, state, a, b)
			sections.append(s)
			for e: float in [-1.0, 1.0]:
				posts[Vector3i((center + s.along * e) * 2.0)] = true
	for p: Vector3i in posts:
		var at := Vector3(p) / 2.0
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.27, 1.58, 0.27)
		m.mesh = box
		m.material_override = mat_cap_brick
		m.position = at + Vector3(0, 0.79, 0)
		add_child(m)
		nav.set_point_solid(to_nav(at), true)
		_block_box(at, Vector3(0.25, 3.0, 0.25), 1)


func _build_furniture() -> void:
	for f: Array in HouseMap.FURNITURE:
		var path := "res://assets/props/%s.glb" % f[0]
		if not ResourceLoader.exists(path):
			path = "res://assets/props/%s.gltf" % f[0]
		var node: Node3D = (load(path) as PackedScene).instantiate()
		add_child(node)
		node.scale = Vector3.ONE * float(f[4])
		node.rotation_degrees.y = f[3]
		node.position = Vector3(f[1], 0, f[2])
		var box := _bounds(node)
		# put the middle of the model on the spot, feet on the floor
		var fix := Vector3(f[1], 0, f[2]) - box.get_center()
		fix.y = -box.position.y + 0.005
		node.position += fix
		box.position += fix
		if f[5] == "flat":
			continue
		if f[5] == "tree":
			_block_box(Vector3(f[1], 0, f[2]), Vector3(0.6, 3, 0.6), 1)
			_block_nav(AABB(Vector3(f[1] - 0.3, 0, f[2] - 0.3), Vector3(0.6, 1, 0.6)))
			continue
		var tall: bool = f[5] == "tall"
		var c := box.get_center()
		_block_box(Vector3(c.x, 0, c.z), Vector3(box.size.x, 3.0 if tall else minf(box.size.y, 1.0), box.size.z), 1 if tall else 2)
		_block_nav(box)
	# the server the attackers want
	server_node = (load("res://assets/props/Props_ComputerSmall.glb") as PackedScene).instantiate()
	add_child(server_node)
	server_node.position = HouseMap.SERVER_AT
	server_node.scale = Vector3.ONE * 0.95
	_block_nav(AABB(HouseMap.SERVER_AT - Vector3(0.3, 0, 0.25), Vector3(0.6, 1, 0.5)))
	_block_box(HouseMap.SERVER_AT, Vector3(0.7, 1.0, 0.5), 2)
	var glow := OmniLight3D.new()
	glow.light_color = Color("4cf0ff")
	glow.light_energy = 1.6
	glow.omni_range = 2.6
	glow.position = HouseMap.SERVER_AT + Vector3(0, 1.5, 0.7)
	add_child(glow)


func _block_nav(box: AABB) -> void:
	var grown := box.grow(0.16)
	for x in range(ceili(grown.position.x / NAV), floori(grown.end.x / NAV) + 1):
		for z in range(ceili(grown.position.z / NAV), floori(grown.end.z / NAV) + 1):
			if nav.is_in_bounds(x, z):
				nav.set_point_solid(Vector2i(x, z), true)


func _block_box(at: Vector3, size: Vector3, layer: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y / 2.0
	body.add_child(shape)
	body.position = at
	add_child(body)


static func _bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var b := m.global_transform * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _slab(center: Vector3, size: Vector2, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	m.mesh = plane
	m.material_override = mat
	m.position = center
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


var _pictures := {}

func _picture(file: String, tile: float, tint: Color) -> Material:
	var key := file + str(tint)
	if not _pictures.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/textures/%s.png" % file)
		m.albedo_color = tint
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * tile
		m.roughness = 0.95
		_pictures[key] = m
	return _pictures[key]


static func _flat(c: Color, metal := 0.0, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m


## Yellow and black stripes, drawn in code.
static func _hazard() -> StandardMaterial3D:
	var img := Image.create(32, 32, true, Image.FORMAT_RGB8)
	for x in 32:
		for y in 32:
			img.set_pixel(x, y, Color("f2b90f") if (x + y) % 32 < 16 else Color("1c1c1c"))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 2.0
	m.roughness = 0.7
	return m
