class_name WorldBuilder
extends RefCounted
## Builds the little neighborhood: ground, roads, houses, fences, trees, lamps, cars.
## Everything you can break is a Chunk (see chunk.gd).

const L_WORLD := 1
const L_MARBLE := 2
const L_CHUNK := 4
const L_SHARD := 8

const ARENA := 52.0

static var _phys: PhysicsMaterial
static var M := {}

const GROUND_SHADER := """
shader_type spatial;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float n = noise(p * 0.7) * 0.6 + noise(p * 3.1) * 0.4;
	vec3 grass = mix(vec3(0.035, 0.07, 0.045), vec3(0.075, 0.115, 0.07), n);
	float ax = abs(p.x);
	float az = abs(p.y);
	float m = min(ax, az);
	float road = 1.0 - step(4.5, m);
	float walk = (1.0 - step(6.5, m)) - road;
	vec3 asphalt = mix(vec3(0.045, 0.045, 0.055), vec3(0.085, 0.085, 0.095), n);
	vec3 col = grass;
	col = mix(col, vec3(0.2, 0.2, 0.22) * (0.8 + 0.4 * n), walk);
	col = mix(col, asphalt, road);
	float dash_z = step(abs(p.x), 0.13) * step(0.5, fract(p.y * 0.2)) * step(4.5, az) * road;
	float dash_x = step(abs(p.y), 0.13) * step(0.5, fract(p.x * 0.2)) * step(4.5, ax) * road;
	col = mix(col, vec3(0.55, 0.45, 0.12), max(dash_z, dash_x));
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
"""


static func mat(color: Color, rough := 0.9, emissive := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emissive
	return m


static func _phys_material() -> PhysicsMaterial:
	if _phys == null:
		_phys = PhysicsMaterial.new()
		_phys.friction = 0.7
		_phys.bounce = 0.1
	return _phys


## Makes one breakable piece. kind is "box", "sphere" (size.x = diameter) or "cylinder".
static func make_chunk(parent: Node, pos: Vector3, size: Vector3, material: Material, rot := Vector3.ZERO, kind := "box") -> Chunk:
	var c := Chunk.new()
	var shape := CollisionShape3D.new()
	var mi := MeshInstance3D.new()
	match kind:
		"sphere":
			var sm := SphereMesh.new()
			sm.radius = size.x * 0.5
			sm.height = size.x
			sm.radial_segments = 20
			sm.rings = 10
			mi.mesh = sm
			var ss := SphereShape3D.new()
			ss.radius = size.x * 0.5
			shape.shape = ss
		"cylinder":
			var cm := CylinderMesh.new()
			cm.top_radius = size.x * 0.5
			cm.bottom_radius = size.x * 0.5
			cm.height = size.y
			cm.radial_segments = 12
			mi.mesh = cm
			var cs := CylinderShape3D.new()
			cs.radius = size.x * 0.5
			cs.height = size.y
			shape.shape = cs
		_:
			var bm := BoxMesh.new()
			bm.size = size
			mi.mesh = bm
			var bs := BoxShape3D.new()
			bs.size = size
			shape.shape = bs
	mi.material_override = material
	c.add_child(shape)
	c.add_child(mi)
	c.mesh_node = mi
	c.mass = clampf(size.x * size.y * size.z * 55.0, 3.0, 160.0)
	c.reach = size.length() * 0.5
	c.half_h = size.y * 0.5
	c.collision_layer = L_CHUNK
	c.collision_mask = L_WORLD | L_MARBLE | L_CHUNK
	c.physics_material_override = _phys_material()
	c.freeze = true
	c.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	c.add_to_group("intact")
	c.transform = Transform3D(Basis.from_euler(rot), pos)
	parent.add_child(c)
	return c


## Says "a rests on b": when b breaks, a falls too.
static func link(a: Chunk, b: Chunk) -> void:
	b.dependents.append(a)
	a.supports += 1


## Works out what rests on what inside one house, by position.
static func _auto_link(parts: Array[Chunk]) -> void:
	for a in parts:
		for b in parts:
			if a == b:
				continue
			var d := a.position - b.position
			if d.y <= 0.2:
				continue
			if Vector2(d.x, d.z).length() > (a.reach + b.reach) * 0.55:
				continue
			if d.y > a.half_h + b.half_h + 0.45:
				continue
			link(a, b)


static func _init_materials() -> void:
	M["trunk"] = mat(Color(0.2, 0.13, 0.09), 0.95)
	M["leaf"] = mat(Color(0.07, 0.17, 0.09), 0.95)
	M["bush"] = mat(Color(0.06, 0.15, 0.08), 0.95)
	M["fence"] = mat(Color(0.62, 0.6, 0.55), 0.9)
	M["roof"] = mat(Color(0.2, 0.1, 0.11), 0.85)
	M["chimney"] = mat(Color(0.33, 0.2, 0.18), 0.9)
	M["post"] = mat(Color(0.1, 0.1, 0.12), 0.6)
	M["lamp_on"] = mat(Color(1.0, 0.82, 0.45), 0.5, 3.0)
	M["lamp_off"] = mat(Color(0.3, 0.3, 0.32), 0.5)
	M["window"] = mat(Color(1.0, 0.72, 0.35), 0.5, 1.8)
	M["furniture"] = mat(Color(0.25, 0.17, 0.12), 0.8)
	M["hedge"] = mat(Color(0.03, 0.08, 0.04), 1.0)
	M["car_glass"] = mat(Color(0.08, 0.1, 0.14), 0.2)


static func build(root: Node3D) -> void:
	_init_materials()
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242

	_build_ground(root)

	var wall_colors: Array[Color] = [
		Color(0.45, 0.4, 0.36), Color(0.34, 0.41, 0.4), Color(0.5, 0.42, 0.3),
		Color(0.4, 0.34, 0.44), Color(0.46, 0.27, 0.25), Color(0.36, 0.36, 0.34),
	]

	# [x, z, yaw in degrees, windows lit?]
	var houses := [
		[-36.0, -15.0, 180.0, false], [-18.0, -15.0, 180.0, true],
		[18.0, -15.0, 180.0, false], [36.0, -15.0, 180.0, true],
		[-36.0, 15.0, 0.0, true], [-18.0, 15.0, 0.0, false],
		[18.0, 15.0, 0.0, true], [36.0, 15.0, 0.0, false],
		[-15.0, -36.0, -90.0, false], [15.0, 36.0, 90.0, true],
	]
	var house_spots: Array[Vector2] = []
	var i := 0
	for h in houses:
		var hx: float = h[0]
		var hz: float = h[1]
		var yaw: float = h[2]
		var lit: bool = h[3]
		house_spots.append(Vector2(hx, hz))
		_house(root, Vector3(hx, 0.0, hz), yaw, wall_colors[i % wall_colors.size()], lit, rng)
		_yard(root, Vector3(hx, 0.0, hz), yaw)
		i += 1

	# Trees on the lawns, away from roads and houses.
	var placed := 0
	var tries := 0
	while placed < 18 and tries < 400:
		tries += 1
		var p := Vector2(rng.randf_range(-47.0, 47.0), rng.randf_range(-47.0, 47.0))
		if absf(p.x) < 10.0 or absf(p.y) < 10.0:
			continue
		var ok := true
		for s in house_spots:
			if absf(p.x - s.x) < 9.5 and absf(p.y - s.y) < 9.5:
				ok = false
				break
		if not ok:
			continue
		_tree(root, Vector3(p.x, 0.0, p.y), rng)
		placed += 1

	# Street lamps (a couple are dead), parked cars, hedge around the edge.
	var lamps := [
		[5.6, -26.0], [-5.6, -26.0], [5.6, 26.0], [-5.6, 26.0],
		[26.0, 5.6], [26.0, -5.6], [-26.0, 5.6], [-26.0, -5.6],
	]
	var li := 0
	for l in lamps:
		var lx: float = l[0]
		var lz: float = l[1]
		_lamp(root, Vector3(lx, 0.0, lz), li != 3 and li != 6)
		li += 1
	var cars := [[12.0, 2.8, 0.0], [-21.0, -2.8, PI], [2.8, -19.0, PI * 0.5], [-2.8, 31.0, PI * 0.5]]
	var ci := 0
	for c in cars:
		var cx: float = c[0]
		var cz: float = c[1]
		var cy: float = c[2]
		_car(root, Vector3(cx, 0.0, cz), cy, ci)
		ci += 1
	_build_boundary(root)


static func _build_ground(root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = L_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(260.0, 2.0, 260.0)
	cs.shape = bs
	cs.position = Vector3(0, -1.0, 0)
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260.0, 260.0)
	mi.mesh = pm
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	mi.material_override = sm
	body.add_child(mi)
	body.physics_material_override = _phys_material()
	root.add_child(body)


static func _build_boundary(root: Node3D) -> void:
	var span := ARENA + 1.0
	var defs := [
		[Vector3(0, 2.5, -span), Vector3(span * 2.0 + 4.0, 5.0, 1.6)],
		[Vector3(0, 2.5, span), Vector3(span * 2.0 + 4.0, 5.0, 1.6)],
		[Vector3(-span, 2.5, 0), Vector3(1.6, 5.0, span * 2.0 + 4.0)],
		[Vector3(span, 2.5, 0), Vector3(1.6, 5.0, span * 2.0 + 4.0)],
	]
	for d in defs:
		var pos: Vector3 = d[0]
		var size: Vector3 = d[1]
		var body := StaticBody3D.new()
		body.collision_layer = L_WORLD
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = M["hedge"]
		body.add_child(mi)
		body.position = pos
		root.add_child(body)


static func _house(root: Node3D, pos: Vector3, yaw_deg: float, base: Color, lit: bool, rng: RandomNumberGenerator) -> void:
	var house := Node3D.new()
	house.position = pos
	house.rotation.y = deg_to_rad(yaw_deg)
	root.add_child(house)

	var walls: Array[StandardMaterial3D] = [
		mat(base * 0.9, 0.9), mat(base, 0.9), mat(base * 1.1, 0.9),
	]
	var cols := 5
	var cw := 2.0
	var rows := 4
	var rh := 1.25
	var t := 0.4
	var hw := cols * cw * 0.5   # half width (5.0)
	var hd := 4.0               # half depth
	var top := rows * rh
	var parts: Array[Chunk] = []

	# Front (side -1) and back (side +1) walls.
	for side: int in [-1, 1]:
		var z: float = side * (hd - t * 0.5)
		for r in rows:
			for c in cols:
				var window := false
				if side == -1:
					if c == 2 and r < 2:
						continue   # the door
					window = r == 1 and (c == 0 or c == 4)
				else:
					window = r == 1 and c == 2
				var x: float = -hw + cw * 0.5 + c * cw
				var y: float = rh * 0.5 + r * rh
				if window:
					if lit:
						parts.append(make_chunk(house, Vector3(x, y, z), Vector3(cw - 0.1, rh - 0.1, 0.12), M["window"]))
					continue
				var m: StandardMaterial3D = walls[rng.randi() % walls.size()]
				parts.append(make_chunk(house, Vector3(x, y, z), Vector3(cw - 0.02, rh - 0.02, t), m))

	# Side walls.
	var side_cols := 3
	var sw := (2.0 * hd - 2.0 * t) / side_cols
	for sx: int in [-1, 1]:
		var x2: float = sx * (hw - t * 0.5)
		for r in rows:
			for c in side_cols:
				if r == 1 and c == 1:
					continue   # window gap
				var z2: float = -hd + t + sw * 0.5 + c * sw
				var y2: float = rh * 0.5 + r * rh
				var m2: StandardMaterial3D = walls[rng.randi() % walls.size()]
				parts.append(make_chunk(house, Vector3(x2, y2, z2), Vector3(t, rh - 0.02, sw - 0.02), m2))
		# Triangle of the roof end.
		for k in 3:
			var wdt: float = 7.2 - k * 2.4
			var gy: float = top + 0.35 + k * 0.7
			parts.append(make_chunk(house, Vector3(x2, gy, 0.0), Vector3(t, 0.68, wdt), walls[1]))

	# Roof: two sloped rows of tiles.
	var ang := deg_to_rad(28.0)
	var tile_w := (2.0 * hw + 0.4) / 5.0
	var slope_len := hd / cos(ang) + 0.4
	var roof_y := top + (hd * 0.5) * tan(ang) + 0.2
	for rside: int in [-1, 1]:
		for c in 5:
			var x3: float = -hw - 0.2 + tile_w * 0.5 + c * tile_w
			var tile := make_chunk(house, Vector3(x3, roof_y, rside * hd * 0.5), Vector3(tile_w - 0.03, 0.3, slope_len), M["roof"], Vector3(rside * ang, 0.0, 0.0))
			tile.half_h = 1.3
			parts.append(tile)
	parts.append(make_chunk(house, Vector3(2.8, top + 1.9, 1.4), Vector3(0.9, 2.2, 0.9), M["chimney"]))

	# A little furniture inside.
	parts.append(make_chunk(house, Vector3(-2.5, 0.4, 1.8), Vector3(1.6, 0.8, 1.0), M["furniture"]))
	parts.append(make_chunk(house, Vector3(3.0, 0.3, 0.8), Vector3(2.0, 0.6, 3.0), M["furniture"]))

	_auto_link(parts)

	if lit:
		var l := Flicker.new()
		l.light_color = Color(1.0, 0.72, 0.38)
		l.light_energy = 1.5
		l.omni_range = 10.0
		l.position = Vector3(0, 2.6, 0)
		house.add_child(l)


static func _yard(root: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos)
	_fence(root, xf * Vector3(-7.8, 0, -8.6), xf * Vector3(-1.8, 0, -8.6))
	_fence(root, xf * Vector3(1.8, 0, -8.6), xf * Vector3(7.8, 0, -8.6))
	_bush(root, xf * Vector3(-5.6, 0, -5.0), 1.7)
	_bush(root, xf * Vector3(5.6, 0, -5.0), 1.5)
	_bush(root, xf * Vector3(5.7, 0, 5.2), 2.0)


static func _fence(root: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var length := d.length()
	var n := int(ceilf(length / 1.8))
	var dir := d / length
	var yaw := atan2(-dir.z, dir.x)
	var piece := length / n
	for i in n:
		var p := a + dir * (piece * (i + 0.5))
		make_chunk(root, p + Vector3(0, 0.5, 0), Vector3(piece - 0.05, 1.0, 0.14), M["fence"], Vector3(0, yaw, 0))


static func _bush(root: Node3D, pos: Vector3, d: float) -> void:
	make_chunk(root, pos + Vector3(0, d * 0.4, 0), Vector3(d, d, d), M["bush"], Vector3.ZERO, "sphere")


static func _tree(root: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(3.0, 4.2)
	var trunk := make_chunk(root, pos + Vector3(0, h * 0.5, 0), Vector3(0.7, h, 0.7), M["trunk"], Vector3.ZERO, "cylinder")
	var d := rng.randf_range(3.2, 4.4)
	var canopy := make_chunk(root, pos + Vector3(0, h + d * 0.3, 0), Vector3(d, d, d), M["leaf"], Vector3.ZERO, "sphere")
	canopy.half_h = d * 0.5
	link(canopy, trunk)


static func _lamp(root: Node3D, pos: Vector3, on: bool) -> void:
	var post := make_chunk(root, pos + Vector3(0, 2.6, 0), Vector3(0.28, 5.2, 0.28), M["post"])
	var head := make_chunk(root, pos + Vector3(0, 5.3, 0), Vector3(0.8, 0.3, 0.8), M["lamp_on"] if on else M["lamp_off"])
	link(head, post)
	if on:
		var l := Flicker.new()
		l.light_color = Color(1.0, 0.85, 0.5)
		l.light_energy = 2.2
		l.omni_range = 16.0
		l.position = Vector3(0, -0.6, 0)
		head.add_child(l)


static func _car(root: Node3D, pos: Vector3, yaw: float, idx: int) -> void:
	var colors: Array[Color] = [Color(0.35, 0.1, 0.1), Color(0.12, 0.2, 0.3), Color(0.3, 0.3, 0.2), Color(0.2, 0.2, 0.22)]
	var body_mat := mat(colors[idx % colors.size()], 0.45)
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	var body := make_chunk(root, xf * Vector3(0, 0.65, 0), Vector3(4.2, 0.9, 1.9), body_mat, Vector3(0, yaw, 0))
	var cabin := make_chunk(root, xf * Vector3(-0.2, 1.4, 0), Vector3(2.3, 0.7, 1.7), M["car_glass"], Vector3(0, yaw, 0))
	link(cabin, body)
