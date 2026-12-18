class_name FreeScenery
## Draws the Free Drive map: oval, village, plaza, lamps, trees and the skyline.
## Only visuals live here. Walls and roads-for-NPCs are in free_world.gd.

const CYAN := Color("00e5ff")
const PINK := Color("ff2bd6")
const GREEN := Color("39ff14")
const YELLOW := Color("ffd166")
const PURPLE := Color("9d4dff")
const SHOP_SIGNS := ["RAMEN", "ARCADE", "24H", "KARAOKE", "SUSHI", "VIDEO", "BOBA",
	"DINER", "RECORDS", "FROG MART", "PIZZA", "HOTEL", "GARAGE", "NOODLES"]


static func build(world: FreeWorld) -> void:
	_ground(world)
	_oval(world)
	_links(world)
	_streets(world)
	_houses(world)
	_plaza(world)
	_lamps_and_trees(world)
	_skyline(world)


static func _ground(world: FreeWorld) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(6000, 6000)
	var grid := ShaderMaterial.new()
	grid.shader = load("res://assets/shaders/grid.gdshader")
	grid.set_shader_parameter("color", PURPLE)
	plane.material = grid
	mi.mesh = plane
	mi.position.y = -0.05
	world.add_child(mi)


# --- Helpers --------------------------------------------------------------------------

## A flat or upright strip that follows a list of points.
## `left` and `right` are its two edges as (sideways meters, height meters).
static func _ribbon(world: Node3D, path: PackedVector3Array, mat: Material, left: Vector2, right: Vector2) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run := 0.0
	for i in path.size():
		var ahead := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		var f := ahead.normalized()
		var r := Vector3(-f.z, 0, f.x)
		if i > 0:
			run += path[i].distance_to(path[i - 1])
		st.set_uv(Vector2(0, run))
		st.add_vertex(path[i] + r * left.x + Vector3.UP * left.y)
		st.set_uv(Vector2(1, run))
		st.add_vertex(path[i] + r * right.x + Vector3.UP * right.y)
	for i in path.size() - 1:
		var k := i * 2
		for n in [k, k + 2, k + 1, k + 1, k + 2, k + 3]:
			st.add_index(n)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	world.add_child(mi)


static func _road_material(width: float, edge: Color, line: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/road.gdshader")
	mat.set_shader_parameter("edge_color", edge)
	mat.set_shader_parameter("line_color", line)
	mat.set_shader_parameter("width", width)
	return mat


## Many copies of one mesh in a single draw call.
static func _many(world: Node3D, mesh: Mesh, spots: Array[Transform3D]) -> void:
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	world.add_child(node)


static func _box_mesh(size: Vector3, mat: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	return mesh


static func _label(world: Node3D, text: String, color: Color, pos: Vector3, turn: float, pixel: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = load("res://assets/fonts/retro.fnt")
	label.font_size = 48
	label.pixel_size = pixel
	label.outline_size = 0
	label.double_sided = false  # otherwise the back of the text shows through, mirrored
	label.modulate = Color(color.r * 2.3, color.g * 2.3, color.b * 2.3)
	label.position = pos
	label.rotation.y = turn
	world.add_child(label)


# --- The oval -------------------------------------------------------------------------

static func _oval(world: FreeWorld) -> void:
	var path := PackedVector3Array()
	var length := FreeWorld.oval_length()
	var steps := int(length / 6.0)
	for i in steps + 1:
		var p := FreeWorld.oval_point(length * i / steps)
		p.y = 0.02
		path.append(p)
	var half := FreeWorld.WIDTH / 2.0
	_ribbon(world, path, _road_material(FreeWorld.WIDTH, CYAN, PINK), Vector2(-half, 0), Vector2(half, 0))

	# Two more dashed lane lines
	var dash := _box_mesh(Vector3(0.25, 0.03, 6.0), CarBuilder.glow_material(YELLOW, 2.0))
	var dashes: Array[Transform3D] = []
	var t := 0.0
	while t < length:
		var p := FreeWorld.oval_point(t)
		var f := (FreeWorld.oval_point(t + 1.0) - p).normalized()
		var r := Vector3(-f.z, 0, f.x)
		for lane in [-8.0, 8.0]:
			dashes.append(Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), p + r * lane + Vector3.UP * 0.05))
		t += 16.0
	_many(world, dash, dashes)

	# Walls. The outer one is unbroken. The inner one skips the four openings.
	_wall(world, path, 1.0, PINK, false)
	_wall(world, path, -1.0, CYAN, true)

	# Light towers around the outside
	var tower := _box_mesh(Vector3(0.5, 16.0, 0.5), CarBuilder.glow_material(PINK, 4.5))
	var towers: Array[Transform3D] = []
	t = 0.0
	while t < length:
		var p := FreeWorld.oval_point(t)
		var out := (p - FreeWorld.spine_point(p)).normalized()
		towers.append(Transform3D(Basis.IDENTITY, p + out * (half + 6.0) + Vector3.UP * 8.0))
		t += 55.0
	_many(world, tower, towers)

	# Start / finish stripe and arch, just for show
	var white := CarBuilder.glow_material(Color.WHITE, 1.6)
	var tiles: Array[Transform3D] = []
	var tile := FreeWorld.WIDTH / 16.0
	for col in 16:
		for row in 2:
			if (col + row) % 2 == 0:
				tiles.append(Transform3D(Basis.IDENTITY, Vector3(FreeWorld.INNER + (col + 0.5) * tile, 0.06, 140.0 + row * tile)))
	_many(world, _box_mesh(Vector3(tile, 0.04, tile), white), tiles)
	var frame := CarBuilder.glow_material(YELLOW, 5.0)
	var span := FreeWorld.WIDTH + 4.0
	var arch := Node3D.new()
	arch.position = Vector3(FreeWorld.RADIUS, 0, 141.0)
	CarBuilder._box(arch, frame, Vector3(0.7, 11, 0.7), Vector3(-span / 2, 5.5, 0))
	CarBuilder._box(arch, frame, Vector3(0.7, 11, 0.7), Vector3(span / 2, 5.5, 0))
	CarBuilder._box(arch, frame, Vector3(span, 0.7, 0.7), Vector3(0, 11, 0))
	world.add_child(arch)
	# Traffic on this straight drives toward -Z, so the sign faces +Z.
	_label(world, "THE FROG 500", YELLOW, Vector3(FreeWorld.RADIUS, 13.6, 141.0), 0.0, 0.075)


## One wall along the oval. `side` +1 is the outside edge of the road, -1 the infield edge.
static func _wall(world: FreeWorld, path: PackedVector3Array, side: float, color: Color, openings: bool) -> void:
	# Split the loop into runs of points, breaking wherever there is an opening.
	var runs: Array[PackedVector3Array] = [PackedVector3Array()]
	var half := FreeWorld.WIDTH / 2.0
	for i in path.size():
		var p := path[i]
		var out := (p - FreeWorld.spine_point(p))
		out.y = 0
		var edge := p + out.normalized() * half * side
		if openings and FreeWorld.in_gap(edge):
			if runs[-1].size() > 0:
				runs.append(PackedVector3Array())
		else:
			runs[-1].append(p)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.32, 0.34, 0.42)
	steel.metallic = 0.85
	steel.roughness = 0.3
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var neon := CarBuilder.glow_material(color, 4.0)
	neon.cull_mode = BaseMaterial3D.CULL_DISABLED
	var x := side * half
	for run in runs:
		if run.size() < 2:
			continue
		_ribbon(world, run, steel, Vector2(x, 0.25), Vector2(x, 0.55))
		_ribbon(world, run, steel, Vector2(x, 0.7), Vector2(x, 1.0))
		_ribbon(world, run, neon, Vector2(x, 1.1), Vector2(x, 1.25))


# --- Village --------------------------------------------------------------------------

static func _links(world: FreeWorld) -> void:
	for link in FreeWorld.LINKS:
		var a: Vector3 = link[0]
		var b: Vector3 = link[1]
		var dir := (b - a).normalized()
		var from := a + dir * (FreeWorld.STREET_WIDTH / 2.0)
		var to := b - dir * (FreeWorld.WIDTH / 2.0 - 0.5)
		var path := PackedVector3Array()
		for i in 21:
			path.append(from.lerp(to, i / 20.0) + Vector3.UP * 0.015)
		_ribbon(world, path, _road_material(16.0, PURPLE, YELLOW), Vector2(-8, 0), Vector2(8, 0))


static func _streets(world: FreeWorld) -> void:
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color(0.015, 0.015, 0.03)
	asphalt.roughness = 0.28
	asphalt.metallic = 0.35
	var span: float = FreeWorld.STREETS[-1] - FreeWorld.STREETS[0] + FreeWorld.STREET_WIDTH
	var pad := MeshInstance3D.new()
	pad.mesh = _box_mesh(Vector3(span, 0.02, span), asphalt)
	pad.position.y = 0.0
	world.add_child(pad)

	# Glowing curbs around every block
	var long: float = FreeWorld.STREETS[1] - FreeWorld.STREETS[0] - FreeWorld.STREET_WIDTH
	var curb_x := _box_mesh(Vector3(long, 0.1, 0.3), CarBuilder.glow_material(CYAN, 2.6))
	var curb_z := _box_mesh(Vector3(0.3, 0.1, long), CarBuilder.glow_material(PINK, 2.6))
	var across: Array[Transform3D] = []
	var along: Array[Transform3D] = []
	var dashes: Array[Transform3D] = []
	for bx in FreeWorld.STREETS.size() - 1:
		for bz in FreeWorld.STREETS.size() - 1:
			var cx: float = (FreeWorld.STREETS[bx] + FreeWorld.STREETS[bx + 1]) / 2.0
			var cz: float = (FreeWorld.STREETS[bz] + FreeWorld.STREETS[bz + 1]) / 2.0
			for s: float in [-1.0, 1.0]:
				across.append(Transform3D(Basis.IDENTITY, Vector3(cx, 0.06, cz + s * long / 2.0)))
				along.append(Transform3D(Basis.IDENTITY, Vector3(cx + s * long / 2.0, 0.06, cz)))
	for street: float in FreeWorld.STREETS:
		for block in FreeWorld.STREETS.size() - 1:
			var start: float = FreeWorld.STREETS[block] + FreeWorld.STREET_WIDTH
			for k in 5:
				var d := start + k * 13.0
				dashes.append(Transform3D(Basis.IDENTITY, Vector3(street, 0.04, d)))
				dashes.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(d, 0.04, street)))
	_many(world, curb_x, across)
	_many(world, curb_z, along)
	_many(world, _box_mesh(Vector3(0.22, 0.03, 5.0), CarBuilder.glow_material(YELLOW, 1.8)), dashes)


static func _houses(world: FreeWorld) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/building.gdshader")
	mat.set_shader_parameter("dark_windows", 0.35)  # village windows are mostly lit
	box.material = mat
	mm.mesh = box
	mm.instance_count = world.houses.size()
	var palette := [CYAN, PINK, YELLOW, GREEN, PURPLE]
	for i in world.houses.size():
		var house: Rect2 = world.houses[i]
		var h := rng.randf_range(6.0, 13.0)
		var center := house.get_center()
		var basis := Basis.from_scale(Vector3(house.size.x, h, house.size.y))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(center.x, h / 2.0, center.y)))
		var color: Color = palette[rng.randi() % palette.size()]
		mm.set_instance_color(i, color)
		# About one in three is a shop, with a sign on the side facing north or south.
		if rng.randf() < 0.34:
			var south := rng.randf() < 0.5
			var z := house.position.y - 0.15 if south else house.end.y + 0.15
			var text: String = SHOP_SIGNS[rng.randi() % SHOP_SIGNS.size()]
			var pixel := minf(0.032, house.size.x * 0.85 / (text.length() * 36.0))
			_label(world, text, palette[rng.randi() % 4], Vector3(center.x, h + 1.3, z), PI if south else 0.0, pixel)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	world.add_child(node)


static func _plaza(world: FreeWorld) -> void:
	var plaza := Node3D.new()
	plaza.rotation.y = PI  # so the frog faces you when you start
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.09, 0.07, 0.16)
	stone.roughness = 0.5
	_cylinder(plaza, stone, FreeWorld.FOUNTAIN_RADIUS, 1.0, Vector3(0, 0.5, 0))
	_cylinder(plaza, CarBuilder.glow_material(CYAN, 1.6), FreeWorld.FOUNTAIN_RADIUS - 0.7, 0.2, Vector3(0, 1.02, 0))
	_cylinder(plaza, stone, 4.2, 2.6, Vector3(0, 2.2, 0))

	# A statue of a very important frog
	var skin := CarBuilder.glow_material(Color("5cff3b"), 0.9)
	var shades := CarBuilder.glow_material(Color(0.02, 0.0, 0.05), 0.0)
	var rims := CarBuilder.glow_material(PINK, 4.0)
	_ball(plaza, skin, Vector3(7.0, 5.0, 5.6), Vector3(0, 5.8, 0))
	for x: float in [-2.0, 2.0]:
		_ball(plaza, skin, Vector3(2.9, 2.9, 2.9), Vector3(x, 8.3, 0.6))
		CarBuilder._box(plaza, rims, Vector3(2.9, 1.6, 0.3), Vector3(x, 8.4, 2.0))
		CarBuilder._box(plaza, shades, Vector3(2.5, 1.2, 0.5), Vector3(x, 8.4, 2.05))
	CarBuilder._box(plaza, rims, Vector3(1.3, 0.3, 0.3), Vector3(0, 8.7, 2.0))
	CarBuilder._box(plaza, shades, Vector3(3.6, 0.3, 0.6), Vector3(0, 5.5, 2.75))

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 24.0
	torus.outer_radius = 24.6
	torus.material = CarBuilder.glow_material(GREEN, 3.0)
	ring.mesh = torus
	ring.scale.y = 0.15
	ring.position.y = 0.1
	plaza.add_child(ring)

	var light := OmniLight3D.new()
	light.light_color = Color("8dff70")
	light.light_energy = 3.0
	light.omni_range = 38.0
	light.position = Vector3(0, 13, 9)
	plaza.add_child(light)
	world.add_child(plaza)
	_label(world, "FROG PLAZA", GREEN, Vector3(0, 13.2, 0), 0.0, 0.06)
	_label(world, "FROG PLAZA", GREEN, Vector3(0, 13.2, 0), PI, 0.06)


static func _cylinder(parent: Node3D, mat: Material, radius: float, height: float, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)


static func _ball(parent: Node3D, mat: Material, size: Vector3, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.material = mat
	mi.mesh = mesh
	mi.scale = size
	mi.position = pos
	parent.add_child(mi)


static func _lamps_and_trees(world: FreeWorld) -> void:
	var poles: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var off := FreeWorld.STREET_WIDTH / 2.0 + 1.2
	for x: float in FreeWorld.STREETS:
		for z: float in FreeWorld.STREETS:
			for corner: Vector2 in [Vector2(off, off), Vector2(-off, -off)]:
				var base := Vector3(x + corner.x, 0, z + corner.y)
				if absf(base.x) > 200.0 or absf(base.z) > 200.0:
					continue
				poles.append(Transform3D(Basis.IDENTITY, base + Vector3.UP * 2.6))
				heads.append(Transform3D(Basis.IDENTITY, base + Vector3.UP * 5.4))
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.2, 0.2, 0.28)
	_many(world, _box_mesh(Vector3(0.18, 5.2, 0.18), metal), poles)
	_many(world, _box_mesh(Vector3(0.75, 0.45, 0.75), CarBuilder.glow_material(YELLOW, 6.0)), heads)

	var trunks: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	for tree in world.trees:
		trunks.append(Transform3D(Basis.IDENTITY, tree + Vector3.UP * 0.9))
		crowns.append(Transform3D(Basis.IDENTITY, tree + Vector3.UP * 4.3))
	_many(world, _box_mesh(Vector3(0.4, 1.8, 0.4), metal), trunks)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 2.1
	cone.height = 5.4
	cone.radial_segments = 6
	cone.material = CarBuilder.glow_material(Color("18c45a"), 1.5)
	_many(world, cone, crowns)


static func _skyline(world: FreeWorld) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/building.gdshader")
	box.material = mat
	mm.mesh = box
	mm.instance_count = 260
	var palette := [CYAN, PINK, YELLOW, PURPLE]
	for i in mm.instance_count:
		var t := rng.randf() * FreeWorld.oval_length()
		var p := FreeWorld.oval_point(t)
		var out := (p - FreeWorld.spine_point(p)).normalized()
		var w := rng.randf_range(28.0, 60.0)
		var h := rng.randf_range(60.0, 240.0)
		var pos := p + out * rng.randf_range(75.0, 520.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, h, w)), Vector3(pos.x, h / 2.0, pos.z)))
		mm.set_instance_color(i, palette[rng.randi() % palette.size()])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	world.add_child(node)
