class_name CityKit
extends RefCounted
## The breakable buildings (assets/city), street props (assets/street) and their materials.
## The Blender models only carry material names; this file decides what each name looks like. Textures are the ones painted for
## the Earth look test (assets/earth_tex/B).

static var mats: Dictionary = {}
static var models: Dictionary = {}       # name -> {whole: Mesh, chunks: {Vector3i: {mesh, box}}, size, kind}
static var props: Dictionary = {}        # name -> Mesh

const TEX := "res://assets/earth_tex/B/"


static func tex(slot: String, kind: String) -> Texture2D:
	return load(TEX + "%s_%s.png" % [slot, kind])


static func wall(slot: String, meters: float, tint := Color.WHITE, metal := 0.0, rough := 1.0, dirt := 0.35, glow := 0.16, gray := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/wall.gdshader")
	m.set_shader_parameter("albedo_tex", tex(slot, "albedo"))
	m.set_shader_parameter("normal_tex", tex(slot, "normal"))
	m.set_shader_parameter("rough_tex", tex(slot, "rough"))
	m.set_shader_parameter("scale", 1.0 / meters)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rough_mul", rough)
	m.set_shader_parameter("dirt", dirt)
	m.set_shader_parameter("street_glow", glow)
	m.set_shader_parameter("gray", gray)
	return m


static func lit(picture: String, power: float, led := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/lit.gdshader")
	if picture != "":
		m.set_shader_parameter("picture", load(picture))
	m.set_shader_parameter("power", power)
	m.set_shader_parameter("led", led)
	return m


static func plates(c: Color, metal: float, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/hull.gdshader")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rough", rough)
	return m


static func plain(c: Color, metal := 0.0, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.vertex_color_use_as_albedo = true
	m.metallic = metal
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func materials() -> Dictionary:
	if not mats.is_empty():
		return mats
	var win := ShaderMaterial.new()
	win.shader = load("res://scripts/window.gdshader")
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.75, 0.8, 0.28)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 0.9
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var car := ShaderMaterial.new()
	car.shader = load("res://scripts/carpaint.gdshader")
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://scripts/leaves.gdshader")
	leaves.set_shader_parameter("leaf_tex", load("res://assets/city/tex/leaves.png"))
	leaves.set_shader_parameter("street_glow", 0.12)
	leaves.set_shader_parameter("tint", Color(0.62, 0.66, 0.6))
	mats = {
		"brick": wall("brick", 2.6, Color(0.92, 0.86, 0.8), 0.0, 1.0, 0.4, 0.16, 0.3), "concrete": wall("concrete", 4.0, Color(0.92, 0.9, 0.88)),
		"plaster": wall("plaster", 3.0, Color(1.05, 1.03, 1.0), 0.0, 1.0, 0.45, 0.16, 0.7), "stone": wall("stonewall", 3.4, Color(1.1, 1.05, 0.98), 0.0, 1.0, 0.4, 0.16, 0.6),
		"metal": wall("metal", 2.5, Color(0.72, 0.75, 0.8), 0.75, 0.75, 0.15, 0.08, 1.0), "dark": plain(Color(0.055, 0.06, 0.07), 0.4, 0.5),
		"core": wall("concrete", 2.6, Color(0.72, 0.68, 0.64), 0.0, 1.0, 0.2, 0.0), "roof": wall("concrete", 5.0, Color(0.42, 0.41, 0.42), 0.0, 1.0, 0.5, 0.0),
		"carpet": wall("concrete", 2.0, Color(0.42, 0.37, 0.34), 0.0, 1.0, 0.7, 0.0), "signplate": plain(Color(0.012, 0.018, 0.035), 0.0, 0.95), "planks": wall("planks", 2.2), "rooftile": wall("rooftile", 2.4, Color(1.5, 1.45, 1.4), 0.0, 1.0, 0.3, 0.0, 1.0),
		"siding": wall("planks", 2.6, Color(1.45, 1.45, 1.45), 0.0, 1.0, 0.15, 0.12, 1.0), "frame": plain(Color(0.82, 0.81, 0.78), 0.0, 0.6),
		"fabric": plain(Color(0.9, 0.9, 0.9), 0.0, 0.9), "deckdark": plain(Color(0.05, 0.05, 0.055), 0.0, 0.9), "leafbox": wall("leaves", 1.6, Color(0.75, 0.9, 0.55)),
		"grassroof": wall("grass", 3.0, Color(0.8, 0.95, 0.6), 0.0, 1.0, 0.0, 0.0), "bark": wall("bark", 1.4, Color(0.9, 0.85, 0.8), 0.0, 1.0, 0.0, 0.2),
		"window": win, "carglass": plain(Color(0.03, 0.04, 0.05), 0.6, 0.05), "railglass": glass, "leaves": leaves, "carpaint": car,
		"neon": lit("", 1.9), "headlight": lit("", 6.0), "taillight": lit("", 4.0),
		"shop": lit("res://assets/city/tex/shopfronts.webp", 1.15), "billboard": lit("res://assets/city/tex/billboards.webp", 1.5, 1.0),
		# the headquarters and the Moon bases use these too
		"hull": plates(Color(0.80, 0.83, 0.88), 0.2, 0.42), "hulldark": plates(Color(0.10, 0.12, 0.16), 0.15, 0.4), "sign": lit("", 1.15),
		"solar": _solar(), "moonrock": _moonrock(),
		"gold": plain(Color(1.0, 0.7, 0.28), 0.95, 0.25), "warn": plain(Color(1.0, 0.72, 0.08), 0.1, 0.5),
	}
	return mats


static func dress(mesh: Mesh) -> void:
	var all := materials()
	for s in mesh.get_surface_count():
		var o := mesh.surface_get_material(s)
		if o and all.has(o.resource_name):
			mesh.surface_set_material(s, all[o.resource_name])


static func _meshes(path: String) -> Dictionary:
	var out := {}
	var ps: PackedScene = load(path)
	if ps == null:
		return out
	var inst := ps.instantiate()
	var stack: Array = [inst]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		if c is MeshInstance3D:
			out[str(c.name)] = c.mesh
			dress(c.mesh)
	inst.free()
	return out


## A breakable model: the whole building as one mesh, and every chunk with its box (building space).
static func model(folder: String, name: String) -> Dictionary:
	if models.has(name):
		return models[name]
	var list: Dictionary = manifest(folder)
	if not list.has(name):
		return {}
	var inf: Dictionary = list[name]
	var parts := _meshes("res://assets/%s/%s.glb" % [folder, name])
	var chunks := {}
	for k in inf.chunks:
		var n := "C_" + str(k)
		if not parts.has(n):
			continue
		var b: Array = inf.chunks[k]
		var i := str(k).split("_")
		chunks[Vector3i(int(i[0]), int(i[1]), int(i[2]))] = {"mesh": parts[n],
			"box": AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2]))}
	models[name] = {"name": name, "whole": parts.get("Whole"), "chunks": chunks, "kind": inf.kind, "size": Vector3(inf.size[0], inf.size[1], inf.size[2])}
	return models[name]


static var _lists: Dictionary = {}


static func manifest(folder: String) -> Dictionary:
	if not _lists.has(folder):
		_lists[folder] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/%s/%s.json" % [folder, folder]))
	return _lists[folder]


## A plain prop: one mesh.
static func prop(name: String, folder := "street") -> Mesh:
	if not props.has(name):
		var parts := _meshes("res://assets/%s/%s.glb" % [folder, name])
		props[name] = parts.values()[0] if not parts.is_empty() else null
		if name in ["Car_Taxi", "Car_Bus"]:
			# taxis are always yellow and city buses always blue
			for s in props[name].get_surface_count():
				if props[name].surface_get_material(s) == mats["carpaint"]:
					var own: ShaderMaterial = mats["carpaint"].duplicate()
					own.set_shader_parameter("fixed", Color(0.9, 0.5, 0.03) if name == "Car_Taxi" else Color(0.05, 0.2, 0.42))
					props[name].surface_set_material(s, own)
	return props[name]


## The ground's eight textures as one texture array (they stay compressed on the graphics card).
static func ground_array(kind: String) -> Texture2DArray:
	var imgs: Array[Image] = []
	for slot in EarthStyle.TERRAIN:
		imgs.append(tex(slot, kind).get_image())
	var arr := Texture2DArray.new()
	arr.create_from_images(imgs)
	return arr


## On the Moon nothing is lit by street lamps, and walls gather no city dirt.
static func on_moon() -> void:
	for k in materials():
		var m: Material = mats[k]
		if m is ShaderMaterial and m.shader.resource_path.get_file() in ["wall.gdshader", "hull.gdshader"]:
			m.set_shader_parameter("street_glow", 0.0)
			m.set_shader_parameter("ground", -900.0)
	mats["hull"].set_shader_parameter("tint", Color(0.60, 0.62, 0.66))      # the bare sun is harsh, so the white paint is a little grayer


## Back to the city's settings (Mission 1 can follow Mission 2 in one sitting): forget everything and load it again.
static func on_earth() -> void:
	mats.clear()
	models.clear()
	props.clear()


static func _moonrock() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/moon_rock.gdshader")
	m.set_shader_parameter("rock", tex("rock", "albedo"))
	m.set_shader_parameter("rock_n", tex("rock", "normal"))
	return m


## A solar panel: dark blue cells with fine silver lines.
static func _solar() -> StandardMaterial3D:
	var img := Image.create(128, 128, true, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var edge := x < 3 or y < 3 or x > 124 or y > 124
			var line := x % 32 < 2 or y % 32 < 2
			img.set_pixel(x, y, Color(0.6, 0.62, 0.66) if edge else (Color(0.25, 0.3, 0.42) if line else Color(0.02, 0.045, 0.14)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.metallic = 0.5
	m.roughness = 0.22
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
