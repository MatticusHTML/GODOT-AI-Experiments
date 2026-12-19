class_name Scenery
extends Node3D
## Builds everything that does not move: sky, sea, islands, roads, bridges, buildings, palms, the dock, beach stuff.
## All made from code with plain shapes. Returns the spots the world needs (shop counters, towels, gym gear).

const SAND := Color(0.93, 0.86, 0.66)
const WET_SAND := Color(0.82, 0.74, 0.56)
const GRASS := Color(0.47, 0.68, 0.33)
const ASPHALT := Color(0.24, 0.24, 0.26)

var statics: StaticBody3D
var sun: DirectionalLight3D
var _palm_spots: Array[Vector3] = []


func build() -> void:
	statics = StaticBody3D.new()
	statics.collision_layer = 1
	statics.collision_mask = 0
	add_child(statics)
	_sky()
	_sea()
	for isl in MapData.ISLANDS:
		_island(isl)
	_roads()
	_bridges()
	for b in MapData.BUILDINGS:
		_building(b)
	_dock()
	_beach_props()
	_gas_station()
	_gym_gear()
	_pond()
	_lighthouse()
	_scatter_palms()
	_palms_multimesh()


# ------------------------------------------------------------------ sky and sea

func _sky() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.22, 0.48, 0.86)
	psm.sky_horizon_color = Color(0.95, 0.78, 0.68)
	psm.ground_horizon_color = Color(0.9, 0.78, 0.7)
	psm.ground_bottom_color = Color(0.2, 0.45, 0.55)
	psm.sun_angle_max = 30.0
	psm.sky_curve = 0.12
	sky.sky_material = psm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	e.fog_enabled = true
	e.fog_light_color = Color(0.92, 0.82, 0.78)
	e.fog_density = 0.0016
	e.fog_sky_affect = 0.25
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.18
	e.adjustment_contrast = 1.05
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.light_energy = 1.25
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.5
	add_child(sun)


func _sea() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3200, 3200)
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	mi.mesh = pm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec4 isl[4];
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float near = 99.0;
	for (int i = 0; i < 4; i++) {
		vec2 d = (wp.xz - isl[i].xy) / (isl[i].zw + vec2(22.0));
		near = min(near, length(d));
	}
	float shallow = smoothstep(1.9, 0.95, near);
	vec3 deep = vec3(0.05, 0.36, 0.58);
	vec3 mid = vec3(0.1, 0.62, 0.72);
	vec3 shal = vec3(0.45, 0.88, 0.82);
	vec3 col = mix(deep, mid, smoothstep(4.0, 1.9, near));
	col = mix(col, shal, shallow);
	float w = sin(wp.x * 0.21 + TIME * 0.9) * sin(wp.z * 0.17 - TIME * 0.7) + sin((wp.x + wp.z) * 0.05 + TIME * 0.4);
	col += vec3(w * 0.025);
	float foam = smoothstep(1.02, 0.97, near) * (0.5 + 0.5 * sin(TIME * 1.5 + wp.x * 0.3));
	col = mix(col, vec3(0.95), foam * 0.35);
	ALBEDO = pow(col, vec3(2.2));
	ROUGHNESS = 0.22;
	SPECULAR = 0.35;
	NORMAL = normalize(NORMAL + vec3(cos(wp.x * 0.4 + TIME) * 0.04, 0.0, sin(wp.z * 0.37 - TIME) * 0.04));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var arr: Array[Vector4] = []
	for isl in MapData.ISLANDS:
		arr.append(Vector4(isl["c"].x, isl["c"].y, isl["rx"], isl["rz"]))
	mat.set_shader_parameter("isl", arr)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# the sea floor you wade on
	var floor_shape := CollisionShape3D.new()
	var wb := WorldBoundaryShape3D.new()
	wb.plane = Plane(Vector3.UP, MapData.SEA)
	floor_shape.shape = wb
	statics.add_child(floor_shape)
	var bed := MeshInstance3D.new()
	var bp := PlaneMesh.new()
	bp.size = Vector2(3200, 3200)
	bed.mesh = bp
	bed.material_override = Stickman.mat(Color(0.75, 0.78, 0.62))
	bed.position.y = MapData.SEA
	add_child(bed)


# ------------------------------------------------------------------ islands

func _island(isl: Dictionary) -> void:
	## A flat-topped oval with a sandy edge sloping down into the sea.
	var c: Vector2 = isl["c"]
	var rx: float = isl["rx"]
	var rz: float = isl["rz"]
	var sandbar: bool = isl["name"] == "Pelican Sandbar"
	var top := MapData.TOP if not sandbar else 0.45
	# rings: (offset added to the radii, height, colour)
	var rings := [
		[-rx + 0.5, top, GRASS],
		[-16.0, top, GRASS],
		[-11.0, top, SAND],
		[0.0, top - 0.06, SAND],
		[10.0, 0.15, WET_SAND],
		[24.0, MapData.SEA - 0.05, WET_SAND.darkened(0.2)],
	]
	if sandbar:
		rings[1][2] = SAND
		rings[0][2] = SAND
	var seg := 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for r in rings:
		var ring := []
		for i in seg:
			var a := TAU * i / seg
			var ox: float = maxf(rx + r[0], 0.5)
			var oz: float = maxf(rz + r[0] * (rz / rx if r[0] < -20.0 else 1.0), 0.5)
			ring.append(Vector3(c.x + cos(a) * ox, r[1], c.y + sin(a) * oz))
		pts.append(ring)
	# centre fan
	for i in seg:
		var j := (i + 1) % seg
		st.set_color(rings[0][2])
		st.add_vertex(Vector3(c.x, top, c.y))
		st.add_vertex(pts[0][i])
		st.add_vertex(pts[0][j])
	for k in rings.size() - 1:
		for i in seg:
			var j := (i + 1) % seg
			var a: Vector3 = pts[k][i]
			var b: Vector3 = pts[k][j]
			var a2: Vector3 = pts[k + 1][i]
			var b2: Vector3 = pts[k + 1][j]
			# clockwise seen from above, so the faces point up (Godot's front faces are clockwise)
			st.set_color(rings[k][2])
			st.add_vertex(a)
			st.set_color(rings[k + 1][2])
			st.add_vertex(a2)
			st.set_color(rings[k][2])
			st.add_vertex(b)
			st.add_vertex(b)
			st.set_color(rings[k + 1][2])
			st.add_vertex(a2)
			st.add_vertex(b2)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	mi.material_override = m
	add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	statics.add_child(cs)
	# palms along the sandy edge and here and there inland
	var count := int((rx + rz) / 14.0)
	for i in count:
		var a := TAU * (i + randf() * 0.5) / count
		var f := randf_range(0.8, 0.93)
		var p := Vector3(c.x + cos(a) * rx * f, top, c.y + sin(a) * rz * f)
		if not _near_road(Vector2(p.x, p.z), 7.0) and not _in_building(Vector2(p.x, p.z), 4.0):
			_palm_spots.append(p)


func _near_road(p: Vector2, margin: float) -> bool:
	for road in MapData.ROADS:
		for i in road.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, road[i], road[i + 1]).distance_to(p) < MapData.ROAD_W * 0.5 + margin:
				return true
	return false


func _in_building(p: Vector2, margin: float) -> bool:
	for b in MapData.BUILDINGS:
		var s: Vector3 = b["size"]
		var bp: Vector2 = b["pos"]
		var w := s.x if b["front"] in ["n", "s"] else s.z
		var d := s.z if b["front"] in ["n", "s"] else s.x
		if absf(p.x - bp.x) < w * 0.5 + margin and absf(p.y - bp.y) < d * 0.5 + margin:
			return true
	return false


# ------------------------------------------------------------------ roads and bridges

func _roads() -> void:
	var road_mat := Stickman.mat(ASPHALT, 0.9)
	var line_mat := Stickman.mat(Color(1.0, 0.85, 0.2), 0.7)
	for road in MapData.ROADS:
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			var mid := (a + b) * 0.5
			var length := a.distance_to(b) + MapData.ROAD_W
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(MapData.ROAD_W, 0.04, length)
			mi.mesh = bm
			mi.material_override = road_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			mi.position = Vector3(mid.x, MapData.TOP + 0.035, mid.y)
			mi.rotation.y = atan2(b.x - a.x, b.y - a.y)
			# dashed centre line
			var dashes := int(a.distance_to(b) / 8.0)
			for k in dashes:
				var t := (k + 0.5) / dashes
				var pos := a.lerp(b, t)
				var d := MeshInstance3D.new()
				var dm := BoxMesh.new()
				dm.size = Vector3(0.25, 0.02, 3.0)
				d.mesh = dm
				d.material_override = line_mat
				d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				d.visibility_range_end = 160.0
				add_child(d)
				d.position = Vector3(pos.x, MapData.TOP + 0.065, pos.y)
				d.rotation.y = mi.rotation.y


func _bridges() -> void:
	var z := MapData.HIGHWAY_Z
	for br in MapData.BRIDGES:
		var x0: float = br.x
		var x1: float = br.y
		var length := x1 - x0
		var mid := (x0 + x1) * 0.5
		var deck_w := 12.0
		var deck := _static_box(Vector3(length, 0.6, deck_w), Vector3(mid, MapData.TOP - 0.28, z), Color(0.72, 0.7, 0.66))
		deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# railings only over the water part (so they do not wall off the island roads)
		var water_from := x0 + 12.0
		var water_to := x1 - 12.0
		for side in [-1.0, 1.0]:
			_static_box(Vector3(water_to - water_from, 0.9, 0.35), Vector3((water_from + water_to) * 0.5, MapData.TOP + 0.45, z + side * (deck_w * 0.5 - 0.2)), Color(0.9, 0.9, 0.88))
		# pillars
		var n := int(length / 18.0)
		for k in n:
			var px := x0 + (k + 0.5) * length / n
			for side in [-1.0, 1.0]:
				var p := Stickman.cyl(0.7, 3.0, Color(0.68, 0.66, 0.62), self, Vector3(px, MapData.TOP - 1.7, z + side * 4.0))
				p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# lamp posts
		for k in int(length / 40.0):
			var lx := x0 + 20.0 + k * 40.0
			Stickman.cyl(0.08, 5.0, Color(0.3, 0.3, 0.32), self, Vector3(lx, MapData.TOP + 2.6, z - deck_w * 0.5 + 0.4))
			Stickman.box(Vector3(1.2, 0.15, 0.3), Color(0.3, 0.3, 0.32), self, Vector3(lx, MapData.TOP + 5.1, z - deck_w * 0.5 + 0.9))


func _static_box(size: Vector3, pos: Vector3, c: Color, rot_y := 0.0) -> MeshInstance3D:
	var mi := Stickman.box(size, c, self, pos)
	mi.rotation.y = rot_y
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.rotation.y = rot_y
	statics.add_child(cs)
	return mi


# ------------------------------------------------------------------ buildings

func _building(b: Dictionary) -> void:
	var pos: Vector2 = b["pos"]
	var s: Vector3 = b["size"]
	var f: String = b["front"]
	var rot := 0.0
	match f:
		"n":
			rot = PI
		"e":
			rot = PI / 2
		"w":
			rot = -PI / 2
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(pos.x, MapData.TOP, pos.y)
	root.rotation.y = rot
	# local: front faces +Z
	var wall: Color = b["color"]
	var trim: Color = b["trim"]
	var hut: bool = b.get("hut", false)
	var walls := Stickman.box(s, wall, root, Vector3(0, s.y * 0.5, 0))
	walls.visibility_range_end = 600.0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s
	cs.shape = bs
	statics.add_child(cs)
	cs.global_transform = Transform3D(Basis(Vector3.UP, rot), root.position + Vector3(0, s.y * 0.5, 0))
	if hut:
		# a thatched roof that overhangs
		var roof := Stickman.box(Vector3(s.x + 2.0, 0.5, s.z + 2.4), Color(0.78, 0.66, 0.38), root, Vector3(0, s.y + 0.25, 0.3))
		roof.rotation.x = 0.06
		var roof2 := Stickman.box(Vector3(s.x * 0.7, 0.6, s.z * 0.7), Color(0.72, 0.6, 0.33), root, Vector3(0, s.y + 0.75, 0.2))
		roof2.rotation.x = 0.0
	else:
		Stickman.box(Vector3(s.x + 0.4, 0.4, s.z + 0.4), trim, root, Vector3(0, s.y + 0.2, 0))
		# awning
		Stickman.box(Vector3(s.x * 0.7, 0.12, 2.2), trim, root, Vector3(0, s.y * 0.62, s.z * 0.5 + 1.1)).rotation.x = 0.18
	# door and windows
	Stickman.box(Vector3(1.6, 2.4, 0.1), Color(0.25, 0.18, 0.12), root, Vector3(0, 1.2, s.z * 0.5 + 0.03))
	var glass := Stickman.mat(Color(0.35, 0.6, 0.75), 0.1)
	var floors := maxi(1, int(s.y / 3.2))
	for fl in floors:
		var wy := 1.6 + fl * 3.2
		var nw := int(s.x / 4.0)
		for k in nw:
			var wx := -s.x * 0.5 + (k + 0.5) * s.x / nw
			if absf(wx) < 1.5 and fl == 0:
				continue
			var w := Stickman.box(Vector3(1.4, 1.2, 0.08), Color.WHITE, root, Vector3(wx, wy, s.z * 0.5 + 0.03))
			w.material_override = glass
	# sign
	if b["name"] != "":
		var board_w := minf(s.x * 0.9, b["name"].length() * 0.62 + 1.0)
		Stickman.box(Vector3(board_w, 1.2, 0.2), trim, root, Vector3(0, s.y + 0.9 + (0.6 if hut else 0.0), s.z * 0.5 - 0.3))
		var lbl := Label3D.new()
		lbl.text = b["name"]
		lbl.font_size = 96
		lbl.pixel_size = 0.0085
		lbl.outline_size = 18
		lbl.modulate = Color.WHITE
		lbl.outline_modulate = Color(0.05, 0.05, 0.08)
		lbl.position = Vector3(0, s.y + 0.9 + (0.6 if hut else 0.0), s.z * 0.5 - 0.18)
		lbl.visibility_range_end = 250.0
		root.add_child(lbl)
	if b["id"] == "trailer":
		Stickman.cyl(0.35, 0.3, Color(0.1, 0.1, 0.1), root, Vector3(-3, 0.35, 0)).rotation.x = PI / 2
		Stickman.cyl(0.35, 0.3, Color(0.1, 0.1, 0.1), root, Vector3(3, 0.35, 0)).rotation.x = PI / 2
	if b["id"] == "conch" or b["id"] == "bar":
		# picnic tables out front
		for k in 2:
			var tx := -2.5 + k * 5.0
			var t := Stickman.box(Vector3(2.4, 0.12, 1.2), Color(0.6, 0.42, 0.25), root, Vector3(tx, 0.85, s.z * 0.5 + 4.5))
			t.visibility_range_end = 200.0
			Stickman.box(Vector3(0.1, 0.8, 1.0), Color(0.5, 0.35, 0.2), root, Vector3(tx - 1.0, 0.4, s.z * 0.5 + 4.5))
			Stickman.box(Vector3(0.1, 0.8, 1.0), Color(0.5, 0.35, 0.2), root, Vector3(tx + 1.0, 0.4, s.z * 0.5 + 4.5))
			var umb := Stickman.cyl(1.6, 0.25, Color(1.0, 0.4, 0.3) if k == 0 else Color(0.3, 0.8, 0.9), root, Vector3(tx, 2.6, s.z * 0.5 + 4.5), 0.05)
			umb.visibility_range_end = 200.0
			Stickman.cyl(0.04, 2.6, Color(0.9, 0.9, 0.9), root, Vector3(tx, 1.3, s.z * 0.5 + 4.5))


func _gas_station() -> void:
	var b := MapData.building("kwik")
	var p: Vector2 = b["pos"]
	var cz := p.y + 15.0
	Stickman.box(Vector3(16, 0.4, 9), Color(0.95, 0.95, 0.95), self, Vector3(p.x, MapData.TOP + 4.6, cz))
	Stickman.box(Vector3(16.2, 0.5, 9.2), Color(0.9, 0.15, 0.2), self, Vector3(p.x, MapData.TOP + 4.25, cz))
	for x in [-6.0, 6.0]:
		for z in [-3.5, 3.5]:
			_static_box(Vector3(0.4, 4.4, 0.4), Vector3(p.x + x, MapData.TOP + 2.2, cz + z), Color(0.85, 0.85, 0.85))
	for x in [-3.0, 3.0]:
		_static_box(Vector3(0.8, 1.6, 0.6), Vector3(p.x + x, MapData.TOP + 0.8, cz), Color(0.9, 0.2, 0.25))
		Stickman.box(Vector3(0.6, 0.4, 0.62), Color(0.1, 0.1, 0.1), self, Vector3(p.x + x, MapData.TOP + 1.2, cz))
	# price sign by the road
	_static_box(Vector3(0.3, 5.0, 0.3), Vector3(p.x + 11, MapData.TOP + 2.5, p.y + 22), Color(0.6, 0.6, 0.6))
	Stickman.box(Vector3(3.2, 2.0, 0.3), Color(0.9, 0.15, 0.2), self, Vector3(p.x + 11, MapData.TOP + 5.5, p.y + 22))
	var lbl := Label3D.new()
	lbl.text = "GAS\n$4.99"
	lbl.font_size = 72
	lbl.pixel_size = 0.01
	lbl.outline_size = 10
	lbl.position = Vector3(p.x + 11, MapData.TOP + 5.5, p.y + 22.2)
	add_child(lbl)


func _dock() -> void:
	# Earl's dock: a pier sticking out north into the water, with a couple of boats
	var x := 46.0
	_static_box(Vector3(4.0, 0.35, 44.0), Vector3(x, MapData.TOP - 0.18, -120.0), Color(0.55, 0.4, 0.26))
	for k in 8:
		for side in [-1.8, 1.8]:
			Stickman.cyl(0.18, 3.6, Color(0.4, 0.3, 0.2), self, Vector3(x + side, MapData.TOP - 1.6, -100.0 - k * 6.0))
	_boat(Vector3(x + 5.0, 0.0, -125.0), Color(0.95, 0.95, 0.95), Color(0.2, 0.4, 0.8))
	_boat(Vector3(x - 5.5, 0.0, -134.0), Color(0.9, 0.85, 0.3), Color(0.8, 0.2, 0.2))
	_boat(Vector3(-300, 0.0, 140.0), Color(1, 1, 1), Color(0.2, 0.7, 0.6))


func _boat(pos: Vector3, hull: Color, stripe: Color) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = pos
	root.rotation.y = randf() * 0.4
	Stickman.box(Vector3(2.4, 1.0, 7.0), hull, root, Vector3(0, 0.3, 0))
	Stickman.box(Vector3(2.45, 0.25, 7.05), stripe, root, Vector3(0, 0.55, 0))
	var bow := Stickman.box(Vector3(1.7, 0.9, 1.7), hull, root, Vector3(0, 0.3, -3.6))
	bow.rotation.y = PI / 4
	Stickman.box(Vector3(1.6, 1.2, 2.0), Color(0.95, 0.95, 0.95), root, Vector3(0, 1.3, 0.8))
	var t := root.create_tween().set_loops()
	t.tween_property(root, "position:y", pos.y + 0.12, 1.6).set_trans(Tween.TRANS_SINE)
	t.tween_property(root, "position:y", pos.y - 0.05, 1.6).set_trans(Tween.TRANS_SINE)


func _beach_props() -> void:
	var colors := [Color(1, 0.35, 0.35), Color(0.3, 0.75, 1), Color(1, 0.85, 0.2), Color(0.5, 0.9, 0.5), Color(1, 0.5, 0.8)]
	var i := 0
	for t in MapData.TOWELS:
		var c: Color = colors[i % colors.size()]
		var towel := Stickman.box(Vector3(1.1, 0.03, 2.1), c, self, Vector3(t.x, MapData.TOP - 0.02, t.y))
		towel.rotation.y = randf_range(-0.3, 0.3)
		var u := Stickman.cyl(1.4, 0.3, colors[(i + 2) % colors.size()], self, Vector3(t.x + 1.3, MapData.TOP + 2.3, t.y - 0.6), 0.05)
		u.rotation.z = 0.15
		Stickman.cyl(0.04, 2.4, Color(0.95, 0.95, 0.95), self, Vector3(t.x + 1.3, MapData.TOP + 1.1, t.y - 0.6))
		i += 1
	# lifeguard tower
	var lx := 4.0
	var lz := 96.0
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_static_box(Vector3(0.2, 3.0, 0.2), Vector3(lx + x, MapData.TOP + 1.5, lz + z), Color(0.95, 0.95, 0.95))
	_static_box(Vector3(2.6, 0.2, 2.6), Vector3(lx, MapData.TOP + 3.0, lz), Color(0.95, 0.95, 0.95))
	Stickman.box(Vector3(2.4, 1.6, 2.4), Color(1, 0.3, 0.25), self, Vector3(lx, MapData.TOP + 3.9, lz))
	Stickman.box(Vector3(3.0, 0.2, 3.0), Color(1, 1, 1), self, Vector3(lx, MapData.TOP + 4.8, lz))
	# the treasure chest on the sandbar
	var ch := MapData.CHEST
	Stickman.box(Vector3(1.0, 0.6, 0.7), Color(0.5, 0.32, 0.15), self, Vector3(ch.x, 0.75, ch.y)).name = "Chest"


func _gym_gear() -> void:
	for g in MapData.GYM_GEAR:
		var p: Vector2 = g["pos"]
		match g["kind"]:
			"bench":
				_static_box(Vector3(0.6, 0.5, 2.0), Vector3(p.x, MapData.TOP + 0.25, p.y), Color(0.15, 0.15, 0.15))
				Stickman.box(Vector3(0.1, 1.3, 0.1), Color(0.6, 0.6, 0.6), self, Vector3(p.x - 0.7, MapData.TOP + 0.65, p.y - 0.7))
				Stickman.box(Vector3(0.1, 1.3, 0.1), Color(0.6, 0.6, 0.6), self, Vector3(p.x + 0.7, MapData.TOP + 0.65, p.y - 0.7))
				var bar := Stickman.cyl(0.03, 2.0, Color(0.7, 0.7, 0.7), self, Vector3(p.x, MapData.TOP + 1.3, p.y - 0.7))
				bar.rotation.z = PI / 2
				for x in [-0.9, 0.9]:
					Stickman.cyl(0.25, 0.1, Color(0.1, 0.1, 0.1), self, Vector3(p.x + x, MapData.TOP + 1.3, p.y - 0.7)).rotation.z = PI / 2
			"bag":
				Stickman.box(Vector3(0.15, 3.2, 0.15), Color(0.3, 0.3, 0.3), self, Vector3(p.x, MapData.TOP + 1.6, p.y - 1.2))
				Stickman.box(Vector3(0.15, 0.15, 1.3), Color(0.3, 0.3, 0.3), self, Vector3(p.x, MapData.TOP + 3.15, p.y - 0.6))
				_static_box(Vector3(0.6, 1.3, 0.6), Vector3(p.x, MapData.TOP + 1.6, p.y), Color(0.75, 0.15, 0.12))
			"bar":
				for x in [-1.0, 1.0]:
					_static_box(Vector3(0.12, 2.6, 0.12), Vector3(p.x + x, MapData.TOP + 1.3, p.y), Color(0.6, 0.6, 0.6))
				Stickman.cyl(0.035, 2.2, Color(0.7, 0.7, 0.7), self, Vector3(p.x, MapData.TOP + 2.6, p.y)).rotation.z = PI / 2


func _pond() -> void:
	# Gary's gator pond
	var p := Vector3(505, MapData.TOP + 0.03, 0)
	var water := Stickman.cyl(13.0, 0.05, Color(0.25, 0.45, 0.3), self, p)
	water.material_override = Stickman.mat(Color(0.22, 0.42, 0.3), 0.15)
	for k in 14:
		var a := TAU * k / 14.0
		var bush := Stickman.ball(randf_range(1.2, 2.0), Color(0.2, 0.42, 0.2), self, p + Vector3(cos(a) * 14.5, 0.8, sin(a) * 14.5))
		bush.scale.y = 0.7
	var lbl := Label3D.new()
	lbl.text = "NO SWIMMING\n(CHOMPS)"
	lbl.font_size = 64
	lbl.pixel_size = 0.01
	lbl.outline_size = 10
	lbl.modulate = Color(1, 0.9, 0.3)
	lbl.position = p + Vector3(-15, 2.0, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(lbl)
	Stickman.cyl(0.08, 2.0, Color(0.4, 0.3, 0.2), self, p + Vector3(-15, 0.9, 0))


func _lighthouse() -> void:
	var p := Vector3(-515, MapData.TOP, 30)
	for k in 6:
		var c := Color(0.95, 0.95, 0.95) if k % 2 == 0 else Color(0.9, 0.15, 0.15)
		Stickman.cyl(2.4 - k * 0.2, 3.0, c, self, p + Vector3(0, 1.5 + k * 3.0, 0), 2.2 - k * 0.2)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.4
	cyl.height = 18.0
	cs.shape = cyl
	cs.position = p + Vector3(0, 9.0, 0)
	statics.add_child(cs)
	var lamp := Stickman.cyl(1.3, 1.6, Color(1, 0.95, 0.6), self, p + Vector3(0, 19.0, 0))
	lamp.material_override = Stickman.mat(Color(1, 0.95, 0.6), 0.2, true)
	Stickman.cyl(1.6, 0.6, Color(0.15, 0.15, 0.15), self, p + Vector3(0, 20.1, 0), 0.4)


# ------------------------------------------------------------------ palms

func _scatter_palms() -> void:
	# extra palms lining the roads on Mango Key
	for x in range(-160, 170, 26):
		for z in [-28.0, -12.0]:
			var p := Vector2(x + randf_range(-3, 3), z + (-1.5 if z < -20 else 1.5))
			if not _in_building(p, 3.0) and MapData.island_at(p.x, p.y, 12.0) >= 0:
				_palm_spots.append(Vector3(p.x, MapData.TOP, p.y))
	for z in range(-10, 60, 18):
		for x in [-132.0, 132.0, -118.0, 118.0]:
			var p2 := Vector2(x, z)
			if not _in_building(p2, 3.0) and not _near_road(p2, 1.0):
				_palm_spots.append(Vector3(p2.x, MapData.TOP, p2.y))


func _palms_multimesh() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16
	trunk_mesh.bottom_radius = 0.26
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 6
	trunk_mesh.rings = 1
	trunk_mesh.material = Stickman.mat(Color(0.55, 0.42, 0.28))
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(0.9, 0.06, 3.6)
	leaf_mesh.material = Stickman.mat(Color(0.2, 0.55, 0.22))
	var trunks: Array[Transform3D] = []
	var leaves: Array[Transform3D] = []
	for p in _palm_spots:
		var h := randf_range(6.0, 9.5)
		var lean := Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12))
		var basis := Basis.from_euler(lean)
		var t := Transform3D(basis.scaled(Vector3(1, h, 1)), p + basis * Vector3(0, h * 0.5, 0))
		trunks.append(t)
		var top := p + basis * Vector3(0, h, 0)
		var n := 7
		var spin := randf() * TAU
		for k in n:
			var yaw := spin + TAU * k / n
			var lb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.35)
			leaves.append(Transform3D(lb, top + lb * Vector3(0, 0, -1.6) + Vector3(0, -0.25, 0)))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.3
		cyl.height = 4.0
		cs.shape = cyl
		cs.position = p + Vector3(0, 2.0, 0)
		statics.add_child(cs)
	for pair in [[trunk_mesh, trunks], [leaf_mesh, leaves]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pair[0]
		mm.instance_count = pair[1].size()
		for i in pair[1].size():
			mm.set_instance_transform(i, pair[1][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)
