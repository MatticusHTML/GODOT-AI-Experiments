class_name BossCars
## The Final Boss's car: The Pallbearer, a coffin dragster built from simple shapes.
## It faces +Z and sits on the ground at y = 0, just like the normal cars.

const RED := Color("ff1f3d")
const PURPLE := Color("a020ff")
const GOLD := Color("ffb300")


static func build(data: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	_pallbearer(root, data)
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


# --- The Pallbearer ----------------------------------------------------------------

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
