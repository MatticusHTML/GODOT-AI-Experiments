class_name Mats
extends RefCounted
## All materials of the new town, looked up by the material names used in the Blender models.

const TEX := "res://assets/town/tex/"
static var _cache := {}


static func _tex(n: String) -> Texture2D:
	return load(TEX + n) as Texture2D


## tex, texture scale, roughness, metal, tinted by the house color, glow
static func _town(tex: String, scale := 1.0, rough := 0.85, metal := 0.0, tinted := 0.0, glow := 0.0, bump := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/town.gdshader")
	if tex != "":
		m.set_shader_parameter("tex", _tex(tex + ".webp"))
		if ResourceLoader.exists(TEX + tex + "_n.webp"):
			m.set_shader_parameter("nrm", _tex(tex + "_n.webp"))
	m.set_shader_parameter("scale", Vector2(scale, scale))
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("tinted", tinted)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("bump", bump)
	return m


static func _plain(c: Color, rough := 0.6, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


static func of(n: String) -> Material:
	if _cache.has(n):
		return _cache[n]
	var m: Material
	match n:
		"siding": m = _town("siding", 1.0 / 2.4, 0.8, 0.0, 1.0)
		"shingle": m = _town("slate", 0.35, 0.8)
		"wood", "floor": m = _town("wood", 0.5, 0.7)
		"stone": m = _town("stonewall", 0.3, 0.9)
		"brick": m = _town("brick", 0.4, 0.9)
		"concrete": m = _town("concrete", 0.4, 0.9)
		"rock": m = _town("stonewall", 0.35, 0.95)
		"metal": m = _town("metal", 0.6, 0.45, 0.55)
		"iron": m = _plain(Color(0.045, 0.05, 0.06), 0.45, 0.6)
		"bark": m = _town("bark", 0.4, 0.95)
		"signs", "blocks": m = _town(n, 1.0, 0.7, 0.0, 0.0, 0.22 if n == "signs" else 0.0)
		"paint": m = _town("", 1.0, 0.6)
		"paper": m = _town("", 1.0, 0.95)
		"fabric": m = _town("", 1.0, 1.0)
		"core": m = _town("wood", 0.7, 0.95)
		"dark": m = _plain(Color(0.03, 0.03, 0.035), 0.6)
		"neon": m = _town("", 1.0, 0.5, 0.0, 0.0, 3.0)
		"lamp":
			m = _town("", 1.0, 0.4, 0.0, 0.0, 5.0)
			m.set_shader_parameter("tinted", 1.0)
		"window", "stained":
			var w := ShaderMaterial.new()
			w.shader = load("res://shaders/window.gdshader")
			w.set_shader_parameter("stained", 1.0 if n == "stained" else 0.0)
			m = w
		"leaves", "leafbox":
			if n == "leafbox":
				m = _town("grass", 0.6, 0.95)
				m.set_shader_parameter("bump", 1.6)
			else:
				var l := ShaderMaterial.new()
				l.shader = load("res://shaders/leaves.gdshader")
				l.set_shader_parameter("leaf_tex", _tex("leaves.png"))
				l.set_shader_parameter("tint", Color(0.75, 0.75, 0.75))
				m = l
		"carpaint":
			var c := ShaderMaterial.new()
			c.shader = load("res://shaders/carpaint.gdshader")
			m = c
		"carglass": m = _plain(Color(0.02, 0.03, 0.05), 0.08, 0.4)
		"headlight": m = _plain(Color(1.0, 0.95, 0.8), 0.2, 0.0, 0.25)
		"taillight": m = _plain(Color(0.6, 0.02, 0.02), 0.3, 0.0, 0.5)
		_: m = _plain(Color(0.6, 0.6, 0.6))
	_cache[n] = m
	return m
