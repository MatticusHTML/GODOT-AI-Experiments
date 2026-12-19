class_name CarBuilder
## Builds a boxy Japanese-style car out of simple boxes and cylinders.
## No 3D model files needed. The car faces +Z and sits on the ground at y = 0.
##
## The car data can carry the player's Garage look (see garage.gd): paint, neon (underglow), shiny (champion paint),
## rim_style, rim_color and plate {base, frame, text}. Any that are missing just give the car's stock look.

# Per body style: overall length, where the cabin starts and ends (z), cabin height.
const BODIES := {
	"coupe": {"length": 4.3, "cabin_back": -1.25, "cabin_front": 0.55, "cabin_height": 0.52},
	"sedan": {"length": 4.5, "cabin_back": -1.30, "cabin_front": 0.70, "cabin_height": 0.58},
	"hatch": {"length": 3.95, "cabin_back": -1.85, "cabin_front": 0.55, "cabin_height": 0.60},
	"wagon": {"length": 4.5, "cabin_back": -2.10, "cabin_front": 0.65, "cabin_height": 0.62},
	"van": {"length": 4.4, "cabin_back": -2.10, "cabin_front": 1.45, "cabin_height": 0.95},
	"kei": {"length": 3.4, "cabin_back": -1.60, "cabin_front": 0.90, "cabin_height": 0.82},
}
const WIDTH := 1.8


static func build(data: Dictionary) -> Node3D:
	if data.get("boss", false):
		return BossCars.build(data)  # the Final Boss has his own garage
	var root := Node3D.new()
	root.name = "Model"
	var b: Dictionary = BODIES[data.body]
	var half: float = b.length / 2.0
	var neon := Color(String(data.neon))

	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(String(data.paint))
	paint.metallic = 0.55
	paint.roughness = 0.28
	paint.emission_enabled = true
	paint.emission = paint.albedo_color
	paint.emission_energy_multiplier = 0.12  # a little self-light so it reads at night
	if data.get("shiny", false):   # the champion paint: mirror-bright gold
		paint.metallic = 0.95
		paint.roughness = 0.12
		paint.emission_energy_multiplier = 0.4

	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.03, 0.04, 0.09)
	glass.metallic = 0.9
	glass.roughness = 0.08

	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.04, 0.04, 0.05)
	dark.roughness = 0.7

	var neon_mat := glow_material(neon, 4.0)
	var rim_mat := glow_material(Color(String(data.get("rim_color", data.neon))), 4.0)
	var rim_style := String(data.get("rim_style", "stock"))
	var plate_look: Dictionary = data.get("plate", {})
	var head_mat := glow_material(Color(1.0, 0.95, 0.7), 5.0)
	var tail_mat := glow_material(Color(1.0, 0.05, 0.08), 4.5)

	# Lower body
	_box(root, paint, Vector3(WIDTH, 0.55, b.length), Vector3(0, 0.55, 0))
	# Cabin: a band of glass with a painted roof on top
	var cab_len: float = b.cabin_front - b.cabin_back
	var cab_z: float = (b.cabin_front + b.cabin_back) / 2.0
	var cab_h: float = b.cabin_height
	_box(root, glass, Vector3(WIDTH - 0.16, cab_h, cab_len), Vector3(0, 0.825 + cab_h / 2, cab_z))
	_box(root, paint, Vector3(WIDTH - 0.12, 0.08, cab_len - 0.2), Vector3(0, 0.865 + cab_h, cab_z))
	# Window pillars
	for z in [b.cabin_back + 0.1, cab_z, b.cabin_front - 0.1]:
		_box(root, paint, Vector3(WIDTH - 0.13, cab_h, 0.1), Vector3(0, 0.825 + cab_h / 2, z))

	# Bumpers and grille
	_box(root, dark, Vector3(WIDTH + 0.06, 0.22, 0.28), Vector3(0, 0.34, half))
	_box(root, dark, Vector3(WIDTH + 0.06, 0.22, 0.28), Vector3(0, 0.34, -half))
	_box(root, dark, Vector3(0.9, 0.16, 0.06), Vector3(0, 0.68, half + 0.02))

	for side: float in [-1.0, 1.0]:
		# Square headlights, wide taillights, mirrors, neon side skirts
		_box(root, head_mat, Vector3(0.38, 0.17, 0.06), Vector3(side * 0.66, 0.68, half + 0.02))
		_box(root, tail_mat, Vector3(0.58, 0.14, 0.06), Vector3(side * 0.58, 0.72, -half - 0.02))
		_box(root, dark, Vector3(0.18, 0.12, 0.22), Vector3(side * 0.99, 0.95, b.cabin_front - 0.1))
		_box(root, neon_mat, Vector3(0.05, 0.07, b.length - 1.5), Vector3(side * 0.93, 0.30, 0))
		for z in [half - 0.78, -half + 0.78]:
			_wheel(root, dark, rim_mat, Vector3(side * 0.88, 0.34, z), side, rim_style)

	if data.wing:
		for x in [-0.6, 0.6]:
			_box(root, dark, Vector3(0.08, 0.34, 0.14), Vector3(x, 0.99, -half + 0.25))
		_box(root, paint, Vector3(WIDTH - 0.05, 0.07, 0.38), Vector3(0, 1.19, -half + 0.22))
		_box(root, neon_mat, Vector3(WIDTH - 0.05, 0.03, 0.05), Vector3(0, 1.19, -half + 0.01))

	# License plates with the driver's name on them
	_plate(root, String(data.driver), Vector3(0, 0.50, -half - 0.16), PI, plate_look)
	_plate(root, String(data.driver), Vector3(0, 0.40, half + 0.16), 0.0, plate_look)

	_underglow(root, neon, b.length)
	return root


static func glow_material(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func _box(parent: Node3D, mat: Material, size: Vector3, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)


## One wheel: a tyre plus a rim. `style` picks the rim design: stock, wide, turbine, spinner or ring (garage.json).
static func _wheel(parent: Node3D, tire: Material, rim: Material, pos: Vector3, side: float, style := "stock") -> void:
	var rim_radius := 0.19
	var rim_sides := 6
	if style == "wide":
		rim_radius = 0.255
		rim_sides = 12
	elif style == "turbine":
		rim_radius = 0.23
		rim_sides = 8
	elif style == "ring":
		rim_radius = 0.255
		rim_sides = 20
	for part in [[0.34, 0.28, tire, 0.0, 16], [rim_radius, 0.04, rim, 0.15, rim_sides]]:
		_disc(parent, part[0], part[1], part[2], pos + Vector3(side * part[3], 0, 0), part[4])
	var dark_face := StandardMaterial3D.new()
	dark_face.albedo_color = Color(0.03, 0.03, 0.05)
	var outer := side * 0.17
	match style:
		"turbine":
			_disc(parent, rim_radius - 0.05, 0.045, dark_face, pos + Vector3(outer, 0, 0), 8)     # a dark dish with the bright rim around it
		"ring":
			_disc(parent, rim_radius - 0.045, 0.045, dark_face, pos + Vector3(outer, 0, 0), 20)    # hollow centre: a thin glowing ring
		"spinner":
			for angle in [0.0, PI / 2.0]:                                                          # a cross of bright spokes
				var spoke := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(0.03, rim_radius * 2.0, 0.045)
				box.material = rim
				spoke.mesh = box
				spoke.position = pos + Vector3(outer, 0, 0)
				spoke.rotation.x = angle
				parent.add_child(spoke)


static func _disc(parent: Node3D, radius: float, height: float, mat: Material, pos: Vector3, sides: int) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.z = PI / 2
	parent.add_child(mi)


## A licence plate with the driver's name. `look` = {base, frame, text} as colour text; empty = the stock plate.
static func _plate(parent: Node3D, driver: String, pos: Vector3, turn: float, look := {}) -> void:
	var plate := Node3D.new()
	plate.position = pos
	plate.rotation.y = turn
	parent.add_child(plate)

	var back := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.16, 0.3)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(String(look.get("base", "#d1d1bd")))
	quad.material = mat
	back.mesh = quad
	plate.add_child(back)

	var frame_colour := String(look.get("frame", ""))
	if frame_colour != "":
		# A thin glowing frame around the plate: four little bars.
		var glow := glow_material(Color(frame_colour), 3.0)
		for bar in [[Vector2(1.24, 0.04), Vector2(0, 0.17)], [Vector2(1.24, 0.04), Vector2(0, -0.17)],
				[Vector2(0.04, 0.38), Vector2(0.60, 0)], [Vector2(0.04, 0.38), Vector2(-0.60, 0)]]:
			_box(plate, glow, Vector3(bar[0].x, bar[0].y, 0.02), Vector3(bar[1].x, bar[1].y, 0.006))

	var label := Label3D.new()
	label.text = driver.to_upper()
	label.font = load("res://assets/fonts/retro.fnt")
	label.font_size = 48
	# Shrink long names so they always fit on the plate (each letter is 36 px wide).
	label.pixel_size = minf(0.0042, 1.06 / (driver.length() * 36.0))
	label.modulate = Color(String(look.get("text", "#050d40")))
	label.outline_size = 0
	label.position.z = 0.012
	plate.add_child(label)


static func _underglow(parent: Node3D, color: Color, length: float) -> void:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.9, length + 2.2)
	quad.orientation = PlaneMesh.FACE_Y
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/underglow.gdshader")
	mat.set_shader_parameter("color", color)
	quad.material = mat
	mi.mesh = quad
	mi.position.y = 0.06
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.5
	light.omni_range = 5.5
	light.position.y = 0.3
	parent.add_child(light)
