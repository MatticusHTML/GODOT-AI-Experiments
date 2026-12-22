class_name Town
extends RefCounted
## Builds Hollow Pines, the main map, from assets/town (made by tools/build_town.py): ground, streets, houses, props and forest.
## The original neighborhood is in world_builder.gd and is still playable as the Beta Map.

const DIR := "res://assets/town/"
const EXT := 160                         # the ground reaches this far from the middle
const ARENA := 104.0
const LIT := ["craftsman", "colonial", "victorian", "ranch", "barnhouse", "bungalow", "church", "shop_milk", "shop_sweet"]

var game: Game
var heights: PackedFloat32Array
var layout: Dictionary
var maps: Image
var things: Array[Breakable] = []
var _rng := RandomNumberGenerator.new()


func ground(x: float, z: float) -> float:
	var n := EXT * 2 + 1
	var fx := clampf(x + EXT, 0.0, n - 1.001)
	var fz := clampf(z + EXT, 0.0, n - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var a := heights[iz * n + ix]
	var b := heights[iz * n + ix + 1]
	var c := heights[(iz + 1) * n + ix]
	var d := heights[(iz + 1) * n + ix + 1]
	return lerpf(lerpf(a, b, fx - ix), lerpf(c, d, fx - ix), fz - iz)


func build(g: Game) -> void:
	game = g
	_rng.seed = 9
	heights = FileAccess.get_file_as_bytes(DIR + "height.bin").to_float32_array()
	layout = JSON.parse_string(FileAccess.get_file_as_string(DIR + "layout.json"))
	maps = (load(DIR + "maps.png") as Texture2D).get_image()
	if maps.is_compressed():
		maps.decompress()
	_ground()
	_curbs()
	_wall()
	_houses()
	_items()
	_forest()
	if Options.quality > 0:
		_grass()


# ------------------------------------------------------------------ ground
func _ground() -> void:
	var n := EXT * 2 + 1
	var body := StaticBody3D.new()
	body.collision_layer = WorldBuilder.L_WORLD
	body.collision_mask = 0
	body.physics_material_override = WorldBuilder._phys_material()
	var hs := HeightMapShape3D.new()
	hs.map_width = n
	hs.map_depth = n
	hs.map_data = heights
	var cs := CollisionShape3D.new()
	cs.shape = hs
	body.add_child(cs)
	game.add_child(body)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	m.set_shader_parameter("maps", load(DIR + "maps.png"))
	for t in ["grass", "forest", "asphalt", "paving"]:
		m.set_shader_parameter(t, load(DIR + "tex/%s.webp" % t))
		m.set_shader_parameter(t + "_n", load(DIR + "tex/%s_n.webp" % t))
	m.set_shader_parameter("soil", load(DIR + "tex/soil.webp"))
	var step := 40
	for tz in range(0, n - 1, step):
		for tx in range(0, n - 1, step):
			var vs := PackedVector3Array()
			var ns := PackedVector3Array()
			var ts := PackedFloat32Array()
			var uv := PackedVector2Array()
			var ix := PackedInt32Array()
			for z in step + 1:
				for x in step + 1:
					var gx: int = tx + x
					var gz: int = tz + z
					vs.append(Vector3(gx - EXT, heights[gz * n + gx], gz - EXT))
					uv.append(Vector2(gx, gz))
					var l := heights[gz * n + maxi(gx - 1, 0)]
					var r := heights[gz * n + mini(gx + 1, n - 1)]
					var u := heights[maxi(gz - 1, 0) * n + gx]
					var d := heights[mini(gz + 1, n - 1) * n + gx]
					ns.append(Vector3(l - r, 2.0, u - d).normalized())
					ts.append_array([1.0, 0.0, 0.0, -1.0])
			for z in step:
				for x in step:
					var a: int = z * (step + 1) + x
					ix.append_array([a, a + 1, a + step + 1, a + 1, a + step + 2, a + step + 1])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = vs
			arr[Mesh.ARRAY_NORMAL] = ns
			arr[Mesh.ARRAY_TANGENT] = ts
			arr[Mesh.ARRAY_TEX_UV] = uv
			arr[Mesh.ARRAY_INDEX] = ix
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			game.add_child(mi)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u := 1.0, v := 1.0) -> void:
	var n := (c - a).cross(b - a).normalized()
	for q in [[a, Vector2(0, 0)], [b, Vector2(u, 0)], [c, Vector2(u, v)], [a, Vector2(0, 0)], [c, Vector2(u, v)], [d, Vector2(0, v)]]:
		st.set_normal(n)
		st.set_color(Color.WHITE)
		st.set_uv(q[1])
		st.add_vertex(q[0])


func _curbs() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for run in layout["curbs"]:
		for i in run.size() - 1:
			var a := Vector3(run[i][0], run[i][1], run[i][2])
			var b := Vector3(run[i + 1][0], run[i + 1][1], run[i + 1][2])
			var o := (b - a).cross(Vector3.UP).normalized() * 0.2           # away from the street
			if maps.get_pixel(clampi(int((a.x + o.x * 4.0 + EXT) * 4.0), 0, 1279), clampi(int((a.z + o.z * 4.0 + EXT) * 4.0), 0, 1279)).r < 0.5:
				o = -o
			var h := Vector3(0, 0.12, 0)
			var dn := Vector3(0, -0.12, 0)
			var l := a.distance_to(b)
			if o.dot((b - a).cross(Vector3.UP)) > 0.0:
				_quad(st, a + h, b + h, b + o + h, a + o + h, l, 0.2)
				_quad(st, a + dn, b + dn, b + h, a + h, l, 0.2)
				_quad(st, b + o + dn, a + o + dn, a + o + h, b + o + h, l, 0.2)
			else:
				_quad(st, b + h, a + h, a + o + h, b + o + h, l, 0.2)
				_quad(st, b + dn, a + dn, a + h, b + h, l, 0.2)
				_quad(st, a + o + dn, b + o + dn, b + o + h, a + o + h, l, 0.2)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Mats.of("concrete")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(mi)


func _box(st: SurfaceTool, c: Vector3, along: Vector3, l: float, y0: float, y1: float, w: float, slope := 0.0) -> void:
	var s := along * l * 0.5
	var t := Vector3(-along.z, 0, along.x) * w * 0.5
	var up := Vector3(0, slope * 0.5, 0)
	var p := func(i: float, j: float, y: float) -> Vector3: return c + s * i + t * j + Vector3(0, y, 0) + up * i
	_quad(st, p.call(-1, 1, y0), p.call(1, 1, y0), p.call(1, 1, y1), p.call(-1, 1, y1), l, y1 - y0)
	_quad(st, p.call(1, -1, y0), p.call(-1, -1, y0), p.call(-1, -1, y1), p.call(1, -1, y1), l, y1 - y0)
	_quad(st, p.call(1, 1, y0), p.call(1, -1, y0), p.call(1, -1, y1), p.call(1, 1, y1), w, y1 - y0)
	_quad(st, p.call(-1, -1, y0), p.call(-1, 1, y0), p.call(-1, 1, y1), p.call(-1, -1, y1), w, y1 - y0)
	_quad(st, p.call(-1, 1, y1), p.call(1, 1, y1), p.call(1, -1, y1), p.call(-1, -1, y1), l, w)


## The old stone wall around the town, with iron gates across the streets.
func _wall() -> void:
	var stone := SurfaceTool.new()
	var iron := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e := ARENA + 1.0
	for side in 4:
		var along := Vector3.RIGHT if side < 2 else Vector3.BACK
		var off := (Vector3.BACK if side < 2 else Vector3.RIGHT) * (e if side % 2 == 0 else -e)
		var i := -e
		while i < e:
			var a := along * i + off
			var b := along * (i + 3.0) + off
			var ya := ground(a.x, a.z)
			var yb := ground(b.x, b.z)
			var c := (a + b) * 0.5
			c.y = (ya + yb) * 0.5
			var px := maps.get_pixel(clampi(int((c.x + EXT) * 4.0), 0, 1279), clampi(int((c.z + EXT) * 4.0), 0, 1279)).r
			if (px - 0.5) * 16.0 < 1.6:
				for k in 10:
					var q := a.lerp(b, (k + 0.5) / 10.0)
					q.y = lerpf(ya, yb, (k + 0.5) / 10.0)
					_box(iron, q, along, 0.05, 0.0, 2.9 + 0.25 * (k % 2), 0.05)
				for y in [0.3, 2.4]:
					_box(iron, c, along, 3.0, y, y + 0.08, 0.07, yb - ya)
			else:
				_box(stone, c, along, 3.02, -1.0, 1.55 + _rng.randf_range(-0.06, 0.06), 0.7, yb - ya)
				_box(stone, c, along, 3.02, 1.5, 1.72, 0.92, yb - ya)
				if int(roundf((i + e) / 3.0)) % 5 == 0:
					_box(stone, a + Vector3(0, ya, 0), along, 1.0, -1.0, 2.3, 1.05)
					_box(stone, a + Vector3(0, ya, 0), along, 1.25, 2.3, 2.5, 1.3)
			i += 3.0
		var body := StaticBody3D.new()
		body.collision_layer = WorldBuilder.L_WORLD
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = along * (e * 2.0 + 4.0) + Vector3(0, 60, 0) + (Vector3.ONE - along - Vector3.UP) * 1.0
		cs.shape = bs
		cs.position = off
		body.add_child(cs)
		game.add_child(body)
	stone.generate_tangents()
	for q in [[stone, "stone"], [iron, "iron"]]:
		var mi := MeshInstance3D.new()
		mi.mesh = (q[0] as SurfaceTool).commit()
		mi.material_override = Mats.of(q[1])
		game.add_child(mi)


# ------------------------------------------------------------------ houses and props
func _put(n: String, pos: Vector3, yaw: float, color := Color.WHITE, paint := -1.0, size := 1.0) -> Breakable:
	var b := Breakable.new()
	b.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), pos)
	b.setup(game, n, color, paint)
	game.add_child(b)
	things.append(b)
	return b


func _light(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := Flicker.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.position = pos
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 20.0
	parent.add_child(l)
	return l


func _houses() -> void:
	for h in layout["houses"]:
		var n: String = h["m"]
		var b := _put(n, Vector3(h["x"], h["y"], h["z"]), h["yaw"], Color(h["tint"][0], h["tint"][1], h["tint"][2]))
		var front := b.model.box.position.z
		if n in LIT:
			b.lights.append(_light(b, Vector3(0, 2.2, front - 0.6), Color(1.0, 0.68, 0.34), 1.5, 11.0))
			b.lights.append(_light(b, Vector3(0, 2.4, 0.5), Color(1.0, 0.66, 0.34), 1.3, 9.0))
		elif n == "manor":
			b.lights.append(_light(b, Vector3(0, 6.5, front - 1.0), Color(0.45, 0.9, 0.55), 1.1, 16.0))
		b.on_open = func(): game.effect("house", b.global_position + Vector3.UP * 3.0)
		if n == "watertower":
			b.on_break = func(f: float): if f > 0.3 and not b.has_meta("burst"):
				b.set_meta("burst", true)
				game.effect("tower", b.global_position + Vector3.UP * 9.0)


func _items() -> void:
	var last: Vector3
	var have := false
	var wires: Dictionary = {}
	var poles: Array[Breakable] = []
	for it in layout["items"]:
		var n: String = it["m"]
		var pos := Vector3(it["x"], it["y"], it["z"])
		var b := _put(n if n != "rock" else "gravestone", pos, it["yaw"], Color.WHITE, it.get("paint", -1.0), it.get("s", 1.0)) if n != "rock" else null
		match n:
			"rock":
				_rock(pos, it["s"])
			"lamp":
				var on: bool = it.get("on", true)
				if on:
					b.lights.append(_light(b, Vector3(0, 4.2, 0), Color(1.0, 0.78, 0.45), 2.6, 15.0))
				b.set_power(1.0 if on else 0.02)
				b.on_break = func(_f: float): game.effect("lamp", b.global_position + Vector3.UP * 4.0)
			"hydrant":
				b.on_break = func(_f: float): game.effect("hydrant", b.global_position)
			"pole":
				if have and last.distance_to(pos) < 40.0:
					var w := _wire(last, pos, it["yaw"])
					wires[poles.size()] = w
				poles.append(b)
				last = pos
				have = true
	for i in poles.size():
		var mine: Array = [wires.get(i), wires.get(i + 1)]
		poles[i].on_break = func(_f: float):
			for w in mine:
				if w != null and is_instance_valid(w):
					w.queue_free()
					game.effect("lamp", w.get_meta("mid"))


func _wire(a: Vector3, b: Vector3, yaw: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	for k in [-1.15, -0.6, 0.6, 1.15]:
		var p: Vector3 = a + side * k + Vector3.UP * 8.1
		for i in range(1, 13):
			var t := i / 12.0
			var q: Vector3 = a.lerp(b, t) + side * k + Vector3.UP * (8.1 - 4.0 * t * (1.0 - t) * 0.9)
			_quad(st, p, q, q + Vector3(0, 0.035, 0), p + Vector3(0, 0.035, 0))
			_quad(st, q, p, p + Vector3(0, 0.035, 0), q + Vector3(0, 0.035, 0))
			p = q
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Mats.of("dark")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("mid", (a + b) * 0.5 + Vector3.UP * 7.0)
	game.add_child(mi)
	return mi


static var _rock_mesh: Mesh


func _rock(pos: Vector3, s: float) -> void:
	if _rock_mesh == null:
		var sp := SphereMesh.new()
		sp.radial_segments = 18
		sp.rings = 10
		var arr := sp.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var c := PackedColorArray()
		var nz := FastNoiseLite.new()
		nz.frequency = 1.1
		for i in v.size():
			var d := v[i].normalized()
			var k := 0.55 + 0.4 * nz.get_noise_3dv(d) + 0.12 * nz.get_noise_3dv(d * 3.0)
			v[i] = d * k * Vector3(1.3, 0.85, 1.0)
			c.append(Color(0.75, 0.75, 0.78))
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_COLOR] = c
		var raw := ArrayMesh.new()
		raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var st := SurfaceTool.new()
		st.create_from(raw, 0)
		st.generate_normals()
		st.generate_tangents()
		_rock_mesh = st.commit()
	var body := StaticBody3D.new()
	body.collision_layer = Breakable.L_SMALL
	body.collision_mask = 0
	var mi := MeshInstance3D.new()
	mi.mesh = _rock_mesh
	mi.material_override = Mats.of("rock")
	mi.scale = Vector3.ONE * s * 1.5
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.62 * s * 1.3
	cs.shape = sh
	body.add_child(cs)
	body.position = pos + Vector3(0, 0.12 * s, 0)
	body.rotation.y = _rng.randf() * TAU
	game.add_child(body)


func _forest() -> void:
	var sets := {"Tree_Pine": [], "Tree_Big": []}
	for f in layout["forest"]:
		sets["Tree_Pine" if f[5] else "Tree_Big"].append(Transform3D(Basis(Vector3.UP, f[3]).scaled(Vector3.ONE * f[4]), Vector3(f[0], f[1], f[2])))
	for n in sets:
		# split by side of the town, so the trees behind the camera are not drawn
		var mesh := TownModel.get_model(n).whole
		for q in 4:
			var some: Array = sets[n].filter(func(t: Transform3D): return (0 if absf(t.origin.x) > absf(t.origin.z) else 2) + (1 if (t.origin.x if absf(t.origin.x) > absf(t.origin.z) else t.origin.z) > 0 else 0) == q)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = some.size()
			for i in some.size():
				mm.set_instance_transform(i, some[i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.layers = 2
			game.add_child(mi)


func _grass() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := _rng.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.02, 0.2)
		var t := Vector3(-sin(a * 2.0), 0, cos(a * 2.0)) * 0.022
		var tip := o * 1.9 + Vector3(0, _rng.randf_range(0.2, 0.42), 0)
		for v in [[o - t, 0.0], [o + t, 0.0], [tip, 1.0]]:
			st.set_uv(Vector2(0, v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var blade := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass.gdshader")
	var tiles := {}
	var want := 46000 if Options.quality > 1 else 22000
	for i in want * 2:
		var x := _rng.randf_range(-ARENA, ARENA)
		var z := _rng.randf_range(-ARENA, ARENA)
		var p := maps.get_pixel(clampi(int((x + EXT) * 4.0), 0, 1279), clampi(int((z + EXT) * 4.0), 0, 1279))
		if (p.r - 0.5) * 16.0 < 2.3 or p.g < 0.53 or p.b > 0.6:
			continue
		var key := Vector2i(int(floorf(x / 20.0)), int(floorf(z / 20.0)))
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(Vector3(x, ground(x, z) - 0.02, z))
	for key in tiles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = blade
		var list: Array = tiles[key]
		mm.instance_count = list.size()
		var mid := Vector3((key.x + 0.5) * 20.0, 0, (key.y + 0.5) * 20.0)
		for i in list.size():
			var s := _rng.randf_range(0.7, 1.35)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), list[i] - mid))
			var dry := _rng.randf()
			mm.set_instance_custom_data(i, Color(1.0 + dry * 0.9, 1.0 + dry * 0.25, 1.0, 1))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.position = mid
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 62.0
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		game.add_child(mi)


## Moonlit night with fog between the houses.
static func environment(g: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky.gdshader")
	var dir := Vector3(-0.45, 0.42, -0.78).normalized()
	sm.set_shader_parameter("moon_dir", dir)
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.40, 0.66)
	env.ambient_light_energy = 0.68
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.35
	env.fog_enabled = true
	env.fog_light_color = Color(0.095, 0.10, 0.20)
	env.fog_density = 0.0075
	env.fog_sky_affect = 0.12
	env.fog_height = 1.0
	env.fog_height_density = 0.03
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.0
	env.ssao_enabled = Options.quality > 0
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.22
	var we := WorldEnvironment.new()
	we.environment = env
	g.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.look_at_from_position(dir * 10.0, Vector3.ZERO)
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.light_energy = 1.35
	moon.light_specular = 0.35
	moon.shadow_enabled = true
	moon.shadow_blur = 1.4
	moon.directional_shadow_max_distance = 110.0 if Options.quality > 0 else 60.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if Options.quality > 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_blend_splits = true
	g.add_child(moon)
	# a weak light from the other side, so nothing is ever completely black
	var fill := DirectionalLight3D.new()
	fill.look_at_from_position(Vector3(0.5, 0.5, 0.75) * 10.0, Vector3.ZERO)
	fill.light_color = Color(0.50, 0.55, 0.95)
	fill.light_energy = 0.28
	fill.light_specular = 0.0
	fill.shadow_enabled = false
	g.add_child(fill)
