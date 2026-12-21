class_name EarthStyle
extends RefCounted
## The Mission 1 Earth look test (2026-12-21): three textured versions of the same, more detailed Earth.
##   A  textures made in Blender only (procedural)         assets/earth_tex/A
##   B  textures painted by the OpenAI image generator     assets/earth_tex/B
##   C  Pat's Stratum 512x pack (private: never committed) assets_local/earth_tex/C
## Start the game with `-- --earth=A` (B, C) to fly Mission 1 with one of them; without it Earth looks as before.
## All three use the higher-polygon props in assets/earth_hd and a finer terrain grid; only the textures differ.

const TERRAIN := ["grass", "crop", "soil", "forest", "rock", "sand", "snow", "paving"]
## meters one texture tile covers
const METERS := {"grass": 3.0, "crop": 4.0, "soil": 3.0, "forest": 3.0, "rock": 4.0, "sand": 2.0, "snow": 4.0, "paving": 5.0,
	"asphalt": 3.0, "plaster": 2.5, "stonewall": 2.5, "brick": 2.0, "planks": 2.0, "concrete": 3.0, "rooftile": 2.0, "slate": 2.0,
	"metal": 2.0, "bark": 1.2, "leaves": 1.5, "straw": 1.2}
## which texture each of the props' palette colors gets (palette keys from tools/blender/earth_props.py)
const SLOT_OF := {"wall_cream": "plaster", "wall_white": "plaster", "wall_tan": "plaster", "wall_stone": "stonewall",
	"brick": "brick", "barn_red": "planks", "concrete": "concrete", "roof_red": "rooftile", "roof_slate": "slate",
	"roof_grey": "metal", "metal_light": "metal", "metal_dark": "metal", "metal_blue": "metal", "door": "planks",
	"door_metal": "metal", "trunk": "bark", "leaf_pine": "leaves", "leaf": "leaves", "leaf_light": "leaves",
	"leaf_dark": "leaves", "straw": "straw", "rock": "rock", "asphalt": "asphalt", "dirt": "soil", "scorch": "soil",
	"grid_hull": "metal", "grid_dark": "metal", "sign_green": "metal"}
## palette colors whose own color should show through the texture (walls come in several colors, leaves in several greens)
const KEEP_COLOR := ["wall_cream", "wall_white", "wall_tan", "metal_blue", "metal_dark", "grid_hull", "grid_dark", "roof_grey",
	"leaf_pine", "leaf_light", "leaf_dark", "door", "scorch", "sign_green"]

static var _cache: Dictionary = {}     # style -> {slot: {albedo, normal, rough, metal, mean}}


static func current() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--earth="):
			return a.substr(8).to_upper()
	return ""


static func folder(style: String) -> String:
	return "res://assets_local/earth_tex/C/" if style == "C" else "res://assets/earth_tex/%s/" % style


static func available(style: String) -> bool:
	return style != "" and ResourceLoader.exists(folder(style) + "grass_albedo.png")


static func _img(path: String, srgb_mips := true) -> Image:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if not img.has_mipmaps():
		img.generate_mipmaps()
	return img


## All 20 textures of a style, with mipmaps (the files are imported as plain 2D images).
static func textures(style: String) -> Dictionary:
	if _cache.has(style):
		return _cache[style]
	var out := {}
	var dir := folder(style)
	for slot in METERS:
		var t := {}
		for kind in ["albedo", "normal", "rough", "metal"]:
			var img := _img(dir + "%s_%s.png" % [slot, kind])
			if img:
				t[kind + "_img"] = img
				t[kind] = ImageTexture.create_from_image(img)
		if t.has("albedo_img"):
			var small: Image = t.albedo_img.duplicate()
			small.clear_mipmaps()
			small.resize(1, 1, Image.INTERPOLATE_CUBIC)
			t["mean"] = small.get_pixel(0, 0)
		out[slot] = t
	_cache[style] = out
	return out


## A textured material for one palette key of the props, or null to keep the original (glass, lights, car paint...).
static func prop_material(style: String, key: String, orig: BaseMaterial3D) -> BaseMaterial3D:
	if not SLOT_OF.has(key):
		return null
	var slot: String = SLOT_OF[key]
	var t: Dictionary = textures(style).get(slot, {})
	if not t.has("albedo"):
		return null
	var m := StandardMaterial3D.new()
	m.resource_name = "Earth_%s_%s" % [key, style]
	m.albedo_texture = t.albedo
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE / float(METERS[slot])
	if key in KEEP_COLOR and orig:
		# keep the model's own color: scale the texture so its average comes out as the palette color
		var mean: Color = t.get("mean", Color(0.5, 0.5, 0.5))
		var c := orig.albedo_color
		if slot == "leaves":
			# greens: only lighter or darker, so the texture keeps its own leaf colors
			var k := clampf(c.get_luminance() / maxf(mean.get_luminance(), 0.05), 0.45, 1.8)
			m.albedo_color = Color(k, k, k)
		else:
			m.albedo_color = Color(clampf(c.r / maxf(mean.r, 0.05), 0.2, 2.2), clampf(c.g / maxf(mean.g, 0.05), 0.2, 2.2),
				clampf(c.b / maxf(mean.b, 0.05), 0.2, 2.2))
	if t.has("normal"):
		m.normal_enabled = true
		m.normal_texture = t.normal
		m.normal_scale = 1.0
	if t.has("rough"):
		m.roughness_texture = t.rough
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = 1.0
	if t.has("metal"):
		m.metallic_texture = t.metal
		m.metallic = 1.0
	elif orig:
		m.metallic = orig.metallic
	return m


## Swap textured materials onto every surface of a mesh whose material is one of the props' palette colors.
static func texture_mesh(style: String, mesh: Mesh) -> void:
	if mesh == null:
		return
	for s in mesh.get_surface_count():
		var orig := mesh.surface_get_material(s) as BaseMaterial3D
		if orig == null:
			continue
		var key := orig.resource_name.to_lower().trim_prefix("earth_")
		var nm := prop_material(style, key, orig)
		if nm:
			mesh.surface_set_material(s, nm)


static func _array(style: String, kind: String) -> Texture2DArray:
	var imgs: Array[Image] = []
	var t := textures(style)
	for slot in TERRAIN:
		var img: Image = t[slot].get(kind + "_img")
		if img == null:
			return null
		var c := img.duplicate() as Image
		if c.get_width() != 1024:
			c.clear_mipmaps()
			c.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
			c.generate_mipmaps()
		imgs.append(c)
	var arr := Texture2DArray.new()
	arr.create_from_images(imgs)
	return arr


## The terrain: eight textures blended by the weights each vertex carries (CUSTOM0, CUSTOM1).
static func terrain_material(style: String) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/earth_terrain.gdshader")
	sm.set_shader_parameter("albedo_layers", _array(style, "albedo"))
	sm.set_shader_parameter("normal_layers", _array(style, "normal"))
	sm.set_shader_parameter("rough_layers", _array(style, "rough"))
	var scales := PackedFloat32Array()
	for slot in TERRAIN:
		scales.append(1.0 / float(METERS[slot]))
	sm.set_shader_parameter("layer_scale", scales)
	return sm


## Roads: asphalt with pale paved shoulders; painted lines keep their vertex color.
static func road_material(style: String) -> ShaderMaterial:
	var t := textures(style)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/earth_road.gdshader")
	sm.set_shader_parameter("asphalt", t.asphalt.get("albedo"))
	sm.set_shader_parameter("asphalt_n", t.asphalt.get("normal"))
	sm.set_shader_parameter("paving", t.paving.get("albedo"))
	sm.set_shader_parameter("asphalt_scale", 1.0 / float(METERS.asphalt))
	sm.set_shader_parameter("paving_scale", 1.0 / float(METERS.paving))
	return sm
