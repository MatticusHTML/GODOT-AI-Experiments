class_name MarbleKinds
extends RefCounted
## The eight marbles. They all play the same. Only the looks and the boost trail are different.
## bit = the shape that flies off while boosting (see shaders/trail_bit.gdshader)

const LIST := [
	{"name": "OLD BLUE", "art": "oldblue", "line": "The one that started it all.", "trail": "Glass ribbon", "color": Color(0.22, 0.55, 1.0), "color2": Color(0.85, 0.97, 1.0), "bit": 0, "grav": -2.0, "ribbon": 0},
	{"name": "MAGMA", "art": "magma", "line": "Hot enough to leave a mark.", "trail": "Burning embers", "color": Color(1.0, 0.36, 0.05), "color2": Color(1.0, 0.85, 0.25), "bit": 1, "grav": 3.0, "ribbon": 1},
	{"name": "NEBULA", "art": "nebula", "line": "A whole galaxy, rolling downhill.", "trail": "Falling stars", "color": Color(0.62, 0.22, 1.0), "color2": Color(0.25, 0.95, 0.95), "bit": 2, "grav": 0.4, "ribbon": 0},
	{"name": "TOXIC", "art": "toxic", "line": "Do not lick.", "trail": "Slime bubbles", "color": Color(0.35, 1.0, 0.08), "color2": Color(0.9, 1.0, 0.2), "bit": 3, "grav": 1.8, "ribbon": 2},
	{"name": "STORMY", "art": "stormy", "line": "Always in a bad mood.", "trail": "Lightning", "color": Color(0.62, 0.32, 1.0), "color2": Color(1.0, 0.92, 0.35), "bit": 4, "grav": 0.0, "ribbon": 3},
	{"name": "KOI", "art": "koi", "line": "Calm on the inside.", "trail": "Cherry petals", "color": Color(1.0, 0.45, 0.32), "color2": Color(1.0, 0.75, 0.82), "bit": 5, "grav": -1.3, "ribbon": 2},
	{"name": "SUGAR", "art": "sugar", "line": "Sweet, loud and a little sticky.", "trail": "Sprinkles", "color": Color(1.0, 0.25, 0.55), "color2": Color(1.0, 1.0, 1.0), "bit": 6, "grav": -7.0, "ribbon": 4},
	{"name": "MIDAS", "art": "midas", "line": "Worth more than the whole street.", "trail": "Gold dust", "color": Color(1.0, 0.72, 0.18), "color2": Color(1.0, 0.95, 0.65), "bit": 7, "grav": -1.0, "ribbon": 0},
]

static var _mats := {}


static func art(i: int) -> Texture2D:
	return load("res://assets/marbles/%s.webp" % LIST[i]["art"]) as Texture2D


static func material(i: int, glow := 0.45) -> ShaderMaterial:
	var key := "%d %.2f" % [i, glow]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/marble.gdshader")
		m.set_shader_parameter("art", art(i))
		m.set_shader_parameter("rim", LIST[i]["color2"])
		m.set_shader_parameter("glow", glow)
		_mats[key] = m
	return _mats[key]
