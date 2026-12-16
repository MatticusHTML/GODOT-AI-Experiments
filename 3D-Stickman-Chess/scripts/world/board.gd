## The marble chessboard itself, plus the glowing square highlights.
class_name Board3D
extends Node3D

var _marks: Array[MeshInstance3D] = []
var _mark_mats := {}
var _cursor: MeshInstance3D
var _t := 0.0


## Where the top-center of a square is in the 3D world.
static func square_to_world(sq: int) -> Vector3:
	return Vector3((sq & 7) - 3.5, 0.0, 3.5 - (sq >> 3))


static func world_to_square(p: Vector3) -> int:
	var file := int(floor(p.x + 4.0))
	var rank := int(floor(4.0 - p.z))
	if file < 0 or file > 7 or rank < 0 or rank > 7:
		return -1
	return rank * 8 + file


func _ready() -> void:
	var light_mat := _marble("marble_light", Color(0.9, 0.87, 0.8))
	var dark_mat := _marble("marble_dark", Color(0.6, 0.57, 0.68))
	var tile := BoxMesh.new()
	tile.size = Vector3(1, 0.16, 1)
	for sq in 64:
		var mi := MeshInstance3D.new()
		mi.mesh = tile
		mi.material_override = dark_mat if ((sq & 7) + (sq >> 3)) % 2 == 0 else light_mat
		mi.position = square_to_world(sq) + Vector3(0, -0.08, 0)
		add_child(mi)

	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(9.3, 0.15, 9.3)
	var frame := MeshInstance3D.new()
	frame.mesh = frame_mesh
	frame.material_override = Castle.stone("marble_dark", Color(0.4, 0.36, 0.45), 0.3)
	frame.position.y = -0.1
	add_child(frame)

	# A solid floor for broken pieces to land on.
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(9.3, 0.4, 9.3)
	shape.shape = box
	shape.position.y = -0.2
	body.add_child(shape)
	add_child(body)

	for i in 8:
		for side in [-1.0, 1.0]:
			_label(char(97 + i), Vector3(i - 3.5, -0.02, side * 4.33), 0.0 if side > 0 else PI)
			_label(str(i + 1), Vector3(side * 4.33, -0.02, 3.5 - i), 0.0 if side < 0 else PI)

	_mark_mats = {
		"selected": _mark_material(Color(1.0, 0.78, 0.2, 0.55)),
		"move": _mark_material(Color(0.25, 0.95, 0.6, 0.75)),
		"capture": _mark_material(Color(1.0, 0.16, 0.1, 0.6)),
		"last": _mark_material(Color(0.35, 0.6, 1.0, 0.25)),
		"check": _mark_material(Color(1.0, 0.05, 0.05, 0.75)),
		"cursor": _mark_material(Color(0.5, 0.9, 1.0, 0.85)),
	}
	_cursor = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.43
	ring.outer_radius = 0.5
	ring.rings = 4
	ring.ring_segments = 4
	_cursor.mesh = ring
	_cursor.material_override = _mark_mats.cursor
	_cursor.rotation.y = PI / 4
	_cursor.scale = Vector3(1.33, 0.2, 1.33)
	_cursor.visible = false
	add_child(_cursor)


func _marble(tex_name: String, tint: Color) -> StandardMaterial3D:
	var m := Castle.stone(tex_name, tint, 0.34)
	m.roughness = 0.32
	m.metallic = 0.1
	return m


func _mark_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	return m


func _label(text: String, pos: Vector3, yaw: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.0038
	l.modulate = Color(0.85, 0.72, 0.42)
	l.outline_size = 0
	l.position = pos
	l.rotation = Vector3(-PI / 2, yaw, 0)
	add_child(l)


func clear_marks() -> void:
	for m in _marks:
		m.queue_free()
	_marks.clear()


## kind is one of: selected, move, capture, last, check
func mark(sq: int, kind: String) -> void:
	var mi := MeshInstance3D.new()
	if kind == "move":
		var dot := CylinderMesh.new()
		dot.top_radius = 0.17
		dot.bottom_radius = 0.17
		dot.height = 0.02
		mi.mesh = dot
	else:
		var quad := BoxMesh.new()
		quad.size = Vector3(0.98, 0.012, 0.98)
		mi.mesh = quad
	mi.material_override = _mark_mats[kind]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = square_to_world(sq) + Vector3(0, 0.012 if kind == "last" else 0.022, 0)
	add_child(mi)
	_marks.append(mi)


func show_cursor(sq: int) -> void:
	_cursor.visible = sq >= 0
	if sq >= 0:
		_cursor.position = square_to_world(sq) + Vector3(0, 0.04, 0)


func _process(delta: float) -> void:
	_t += delta
	var check_mat: StandardMaterial3D = _mark_mats.check
	check_mat.albedo_color.a = 0.5 + 0.3 * sin(_t * 5.0)
