class_name BossCars
## Four different cars for the Final Boss, built from simple shapes.
## Every one faces +Z and sits on the ground at y = 0, just like the normal cars.

## >>> Which car the Final Boss drives. Change this number to 1, 2, 3 or 4. <<<
##   1 = The Pallbearer        (coffin dragster)
##   2 = The Hellhopper        (demon car)
##   3 = The Abductor          (hover saucer)
##   4 = The Extinction Event  (six-wheel monster)
const BOSS_CAR_DESIGN := 2

const RED := Color("ff1f3d")
const PURPLE := Color("a020ff")
const GOLD := Color("ffb300")


static func build(data: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	match int(data.get("design", BOSS_CAR_DESIGN)):
		1: _pallbearer(root, data)
		3: _abductor(root, data)
		4: _extinction_event(root, data)
		_: _hellhopper(root, data)
	return root


# --- Materials and shapes -----------------------------------------------------------

static func _paint(color: Color, metallic := 0.75, roughness := 0.22) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.15
	return m


static func _glow(color: Color, energy := 4.5) -> StandardMaterial3D:
	return CarBuilder.glow_material(color, energy)


static func _box(parent: Node3D, mat: Material, size: Vector3, pos: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, mesh, mat, pos, turn)


## A cylinder, or a cone if `top` is 0.
static func _cyl(parent: Node3D, mat: Material, top: float, bottom: float, height: float, pos: Vector3, turn := Vector3.ZERO, sides := 16) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return _part(parent, mesh, mat, pos, turn)


static func _ball(parent: Node3D, mat: Material, size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	var mi := _part(parent, mesh, mat, pos, Vector3.ZERO)
	mi.scale = size
	return mi


static func _ring(parent: Node3D, mat: Material, inner: float, outer: float, pos: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 48
	mesh.ring_segments = 10
	return _part(parent, mesh, mat, pos, turn)


static func _part(parent: Node3D, mesh: PrimitiveMesh, mat: Material, pos: Vector3, turn: Vector3) -> MeshInstance3D:
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = turn
	parent.add_child(mi)
	return mi


static func _wheel(parent: Node3D, pos: Vector3, radius: float, width: float, rim: Color) -> Node3D:
	var wheel := Node3D.new()
	wheel.position = pos
	var out := signf(pos.x)
	_cyl(wheel, _paint(Color(0.03, 0.03, 0.035), 0.1, 0.8), radius, radius, width, Vector3.ZERO, Vector3(0, 0, 90), 20)
	_cyl(wheel, _glow(rim), radius * 0.58, radius * 0.58, 0.05, Vector3(out * width * 0.52, 0, 0), Vector3(0, 0, 90), 6)
	parent.add_child(wheel)
	return wheel


static func _flame(parent: Node3D, pos: Vector3, turn: Vector3, length: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/flame.gdshader")
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = length * 0.2
	mesh.height = length
	mesh.radial_segments = 10
	mesh.rings = 6
	mesh.material = mat
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = turn
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position.y = length / 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	parent.add_child(holder)


static func _finish(root: Node3D, data: Dictionary, color: Color, front: float, back: float, plate_y := 0.55) -> void:
	CarBuilder._plate(root, String(data.driver), Vector3(0, plate_y, back), PI)
	CarBuilder._plate(root, String(data.driver), Vector3(0, plate_y - 0.08, front), 0.0)
	CarBuilder._underglow(root, color, front - back)


# --- 1. The Pallbearer ----------------------------------------------------------------

static func _pallbearer(root: Node3D, data: Dictionary) -> void:
	var black := _paint(Color(0.025, 0.02, 0.03))
	var gold := _paint(GOLD, 1.0, 0.18)
	var red := _glow(RED, 5.0)
	# The coffin: wide at the shoulders, narrow at the head and the feet.
	_coffin(root, black, 0.32, 0.72, 1.0)
	_coffin(root, gold, 1.04, 0.07, 1.02)
	_coffin(root, black, 1.11, 0.2, 0.86)
	_box(root, gold, Vector3(0.16, 0.05, 1.7), Vector3(0, 1.34, -0.1))
	_box(root, gold, Vector3(0.82, 0.05, 0.16), Vector3(0, 1.34, 0.28))
	_box(root, _glow(PURPLE, 2.5), Vector3(0.5, 0.2, 0.5), Vector3(0, 1.32, -1.25))
	for side: float in [-1.0, 1.0]:
		# Mean little slit headlights
		_box(root, red, Vector3(0.34, 0.07, 0.08), Vector3(side * 0.3, 0.82, 2.62), Vector3(0, 0, side * 16))
		_box(root, red, Vector3(0.3, 0.1, 0.06), Vector3(side * 0.42, 0.85, -2.62))
		_box(root, red, Vector3(0.05, 0.07, 3.0), Vector3(side * 1.02, 0.4, 0.0))
		# Skinny front wheels, enormous rear wheels
		_wheel(root, Vector3(side * 0.92, 0.33, 1.95), 0.33, 0.22, GOLD)
		_wheel(root, Vector3(side * 1.22, 0.58, -1.75), 0.58, 0.55, GOLD)
		# Exhaust stacks breathing fire
		for n in 3:
			var z := -0.35 - n * 0.42
			_cyl(root, gold, 0.1, 0.1, 0.75, Vector3(side * 0.98, 1.2, z), Vector3(-25, 0, -side * 35), 10)
			_flame(root, Vector3(side * 1.2, 1.48, z - 0.15), Vector3(-35, 0, -side * 38), 1.05)
		# Wing struts
		_box(root, gold, Vector3(0.1, 1.35, 0.22), Vector3(side * 0.62, 1.7, -2.2), Vector3(-14, 0, 0))
	# The giant wing
	_box(root, black, Vector3(3.0, 0.1, 0.85), Vector3(0, 2.38, -2.4), Vector3(8, 0, 0))
	_box(root, red, Vector3(3.0, 0.06, 0.08), Vector3(0, 2.44, -2.84))
	for side: float in [-1.0, 1.0]:
		_box(root, gold, Vector3(0.08, 0.6, 0.95), Vector3(side * 1.52, 2.38, -2.4))
	_finish(root, data, RED, 2.78, -2.78)


## One layer of the coffin shape: a six-sided outline pushed up into a solid.
static func _coffin(parent: Node3D, mat: Material, bottom: float, height: float, size: float) -> void:
	var outline := PackedVector2Array([
		Vector2(-0.5, -2.6), Vector2(0.5, -2.6), Vector2(1.0, -0.9),
		Vector2(0.55, 2.6), Vector2(-0.55, 2.6), Vector2(-1.0, -0.9)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var top := bottom + height
	var n := outline.size()
	for i in n:
		var a := outline[i] * size
		var b := outline[(i + 1) % n] * size
		var p := [Vector3(a.x, bottom, a.y), Vector3(b.x, bottom, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(p[k])
	var tris := Geometry2D.triangulate_polygon(outline)
	for i in range(0, tris.size(), 3):
		for k in [0, 1, 2]:
			var q := outline[tris[i + k]] * size
			st.add_vertex(Vector3(q.x, top, q.y))
	st.generate_normals()
	var both_sides: StandardMaterial3D = mat.duplicate()
	both_sides.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = both_sides
	parent.add_child(mi)


# --- 2. The Hellhopper ----------------------------------------------------------------

static func _hellhopper(root: Node3D, data: Dictionary) -> void:
	var body := _paint(Color(0.2, 0.0, 0.02), 0.8, 0.18)
	var black := _paint(Color(0.02, 0.015, 0.02))
	var bone := _paint(Color(0.9, 0.86, 0.74), 0.0, 0.5)
	var red := _glow(RED, 5.0)
	_box(root, body, Vector3(2.0, 0.66, 4.7), Vector3(0, 0.66, 0))
	_box(root, black, Vector3(1.72, 0.58, 2.2), Vector3(0, 1.27, -0.55))
	_box(root, body, Vector3(1.78, 0.1, 1.7), Vector3(0, 1.6, -0.6))
	_box(root, body, Vector3(1.5, 0.22, 1.4), Vector3(0, 1.08, 1.55), Vector3(8, 0, 0))
	# The mouth: a glowing throat with two rows of teeth
	_box(root, _glow(Color("ff5a00"), 3.5), Vector3(1.55, 0.5, 0.1), Vector3(0, 0.58, 2.38))
	for i in 7:
		var x := -0.66 + i * 0.22
		_cyl(root, bone, 0.0, 0.1, 0.3, Vector3(x, 0.72, 2.46), Vector3(180, 0, 0), 6)
		_cyl(root, bone, 0.0, 0.1, 0.26, Vector3(x, 0.44, 2.46), Vector3.ZERO, 6)
	for side: float in [-1.0, 1.0]:
		# Angry eyes
		_box(root, _glow(Color("ffe600"), 6.0), Vector3(0.48, 0.13, 0.1), Vector3(side * 0.62, 1.02, 2.33), Vector3(0, 0, side * 22))
		_box(root, black, Vector3(0.6, 0.1, 0.18), Vector3(side * 0.62, 1.16, 2.33), Vector3(0, 0, side * 24))
		# Horns: three cones, each leaning a bit further, so they curve
		_cyl(root, bone, 0.15, 0.24, 0.7, Vector3(side * 0.82, 1.88, -0.2), Vector3(0, 0, -side * 35), 10)
		_cyl(root, bone, 0.08, 0.15, 0.6, Vector3(side * 1.13, 2.39, -0.2), Vector3(15, 0, -side * 14), 10)
		_cyl(root, bone, 0.0, 0.08, 0.55, Vector3(side * 1.19, 2.92, -0.08), Vector3(32, 0, side * 14), 10)
		# Flaming side pipes and neon claws down the doors
		_cyl(root, black, 0.13, 0.13, 2.4, Vector3(side * 1.1, 0.42, -0.3), Vector3(90, 0, 0), 10)
		_flame(root, Vector3(side * 1.1, 0.42, -1.5), Vector3(-90, 0, 0), 1.5)
		for k in 3:
			_box(root, red, Vector3(0.05, 0.07, 1.0), Vector3(side * 1.02, 0.55 + k * 0.17, 0.45 - k * 0.2), Vector3(-24, 0, 0))
		_box(root, red, Vector3(0.55, 0.15, 0.06), Vector3(side * 0.6, 0.88, -2.38), Vector3(0, 0, -side * 18))
		# Spiked wheels
		for z: float in [1.5, -1.55]:
			var wheel := _wheel(root, Vector3(side * 1.08, 0.48, z), 0.48, 0.42, RED)
			for s in 6:
				var turn := s * 60.0
				_cyl(wheel, bone, 0.0, 0.08, 0.42, Vector3(side * 0.42, 0, 0) + Vector3(0, cos(deg_to_rad(turn)), sin(deg_to_rad(turn))) * 0.27, Vector3(0, 0, -side * 90), 6)
	# A spine of spikes over the roof and down the back
	for i in 6:
		var z := 0.0 - i * 0.42
		var y := 1.82 if z > -1.4 else 1.2
		_cyl(root, bone, 0.0, 0.13, 0.55 - i * 0.04, Vector3(0, y, z), Vector3(-25, 0, 0), 6)
	_finish(root, data, RED, 2.56, -2.4)


# --- 3. The Abductor ------------------------------------------------------------------

static func _abductor(root: Node3D, data: Dictionary) -> void:
	var hull := _paint(Color(0.03, 0.02, 0.06), 0.9, 0.12)
	var purple := _glow(PURPLE, 5.0)
	var hover := Spinner.new()
	hover.bob = 0.14
	root.add_child(hover)
	_ball(hover, hull, Vector3(3.5, 0.95, 4.6), Vector3(0, 0.95, 0))
	_ring(hover, purple, 1.68, 1.8, Vector3(0, 0.95, 0)).scale = Vector3(1, 0.6, 1.31)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.3, 1.0, 0.38)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.4
	glass.roughness = 0.05
	glass.emission_enabled = true
	glass.emission = PURPLE
	glass.emission_energy_multiplier = 0.7
	_ball(hover, glass, Vector3(1.9, 1.5, 2.1), Vector3(0, 1.55, 0.25))
	# Something is in there, and it is looking at you
	_ball(hover, _paint(Color(0.1, 0.5, 0.05)), Vector3(0.95, 0.75, 0.8), Vector3(0, 1.58, 0.25))
	for side: float in [-1.0, 1.0]:
		_ball(hover, _glow(RED, 7.0), Vector3(0.26, 0.2, 0.16), Vector3(side * 0.24, 1.7, 0.62))
	# Running lights around the rim
	for i in 14:
		var a := TAU * i / 14.0
		var color := GOLD if i % 2 == 0 else RED
		_ball(hover, _glow(color, 6.0), Vector3.ONE * 0.2, Vector3(sin(a) * 1.62, 1.12, cos(a) * 2.14))
	# Two rings orbiting at different angles
	var orbit_a := Spinner.new()
	orbit_a.spin = Vector3(0, 1.9, 0)
	orbit_a.position.y = 1.25
	_ring(orbit_a, _glow(RED, 5.0), 2.45, 2.55, Vector3.ZERO, Vector3(16, 0, 8))
	hover.add_child(orbit_a)
	var orbit_b := Spinner.new()
	orbit_b.spin = Vector3(0, -1.3, 0)
	orbit_b.position.y = 1.25
	_ring(orbit_b, _glow(GOLD, 4.0), 2.75, 2.82, Vector3.ZERO, Vector3(-20, 0, 12))
	hover.add_child(orbit_b)
	# Tentacles of light trailing out the back
	var sway := ShaderMaterial.new()
	sway.shader = load("res://assets/shaders/tentacle.gdshader")
	for i in 7:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.03
		mesh.bottom_radius = 0.17
		mesh.height = 3.2
		mesh.radial_segments = 7
		mesh.rings = 14
		var mi := _part(hover, mesh, sway, Vector3((i - 3) * 0.4, 0.85 + 0.18 * (i % 2), -3.45), Vector3(-90, 0, 0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_finish(root, data, PURPLE, 2.38, -2.38, 0.9)


# --- 4. The Extinction Event ------------------------------------------------------------

static func _extinction_event(root: Node3D, data: Dictionary) -> void:
	var body := _paint(Color(0.045, 0.015, 0.075), 0.8, 0.2)
	var black := _paint(Color(0.02, 0.02, 0.025))
	var chrome := _paint(Color(0.75, 0.78, 0.85), 1.0, 0.1)
	var red := _glow(RED, 5.0)
	_box(root, body, Vector3(2.15, 0.78, 5.1), Vector3(0, 1.05, 0))
	_box(root, black, Vector3(1.95, 0.72, 1.75), Vector3(0, 1.8, -0.55))
	_box(root, body, Vector3(2.02, 0.12, 1.85), Vector3(0, 2.21, -0.55))
	# An engine far too big for the hood
	_box(root, chrome, Vector3(1.05, 0.72, 1.3), Vector3(0, 1.78, 1.35))
	_box(root, black, Vector3(0.82, 0.42, 0.95), Vector3(0, 2.33, 1.4))
	_box(root, _glow(GOLD, 6.0), Vector3(0.68, 0.26, 0.1), Vector3(0, 2.35, 1.92))
	for side: float in [-1.0, 1.0]:
		for k in 4:
			var z := 0.92 + k * 0.29
			_cyl(root, chrome, 0.085, 0.085, 0.75, Vector3(side * 0.82, 2.0, z), Vector3(0, 0, -side * 55), 8)
			_flame(root, Vector3(side * 1.12, 2.21, z), Vector3(0, 0, -side * 55), 0.75)
		_box(root, red, Vector3(0.45, 0.2, 0.1), Vector3(side * 0.72, 1.2, 2.58))
		_box(root, red, Vector3(0.5, 0.16, 0.08), Vector3(side * 0.7, 1.25, -2.58))
		_box(root, _glow(PURPLE, 4.0), Vector3(0.06, 0.09, 4.5), Vector3(side * 1.1, 0.78, 0))
		for z: float in [1.75, -0.55, -1.95]:
			_wheel(root, Vector3(side * 1.28, 0.62, z), 0.62, 0.5, GOLD)
		# Roof spotlights
		_box(root, _glow(Color.WHITE, 5.0), Vector3(0.28, 0.16, 0.12), Vector3(side * 0.62, 2.36, 0.35))
	# Battering ram
	_box(root, chrome, Vector3(2.35, 0.18, 0.18), Vector3(0, 0.78, 2.72))
	for i in 5:
		_cyl(root, chrome, 0.0, 0.12, 0.55, Vector3(-1.0 + i * 0.5, 0.78, 3.05), Vector3(90, 0, 0), 6)
	# A halo, because it believes it is the good guy
	var halo := Spinner.new()
	halo.spin = Vector3(0, 1.1, 0)
	halo.bob = 0.16
	halo.position = Vector3(0, 3.2, -0.55)
	_ring(halo, _glow(GOLD, 6.0), 1.15, 1.35, Vector3.ZERO, Vector3(12, 0, 6))
	root.add_child(halo)
	_finish(root, data, PURPLE, 2.64, -2.64, 0.95)
