class_name WallSection
extends Node3D
## One 2 meter piece of wall, door or window. This is where "Siege" happens:
## a soft wall can turn into a steel wall (reinforced) or into a hole (breached).

enum State { BRICK, SOFT, STEEL, HOLE, OPEN, BOARDED }

const LONG := 2.0       ## how wide one section is
const THICK := 0.2
const SEEN_HEIGHT := 1.5  ## walls are drawn cut off, so you can look into the rooms
const REAL_HEIGHT := 3.0  ## but bullets and eyes meet a full height wall

var kind := "wall"            ## "wall", "door" or "window"
var state: State = State.SOFT
var shown_state: State = State.SOFT  ## what the player knows about it (steel is a surprise until seen)
var room_a := ""              ## room letter on the -normal side ("" = outside)
var room_b := ""              ## room letter on the +normal side
var along := Vector3.RIGHT    ## direction the wall runs
var normal := Vector3.BACK    ## direction through the wall
var house: House
var id := 0

var _body: StaticBody3D
var _sill: StaticBody3D       ## the low bit of wall under a window
var _look: Node3D


func setup(p_house: House, p_id: int, center: Vector3, horizontal: bool, p_kind: String, p_state: State, a: String, b: String) -> void:
	house = p_house
	id = p_id
	position = center
	kind = p_kind
	state = p_state
	shown_state = p_state
	room_a = a
	room_b = b
	if not horizontal:
		along = Vector3.BACK
		normal = Vector3.RIGHT
	_body = _make_box_body(REAL_HEIGHT, 1)
	if kind == "window":
		_sill = _make_box_body(0.75, 2)
	_apply()
	redraw()


## True if nobody can walk or look through right now.
func is_solid() -> bool:
	return state in [State.BRICK, State.SOFT, State.STEEL]


func is_outside_wall() -> bool:
	return room_a == "" or room_b == ""


func touches(room: String) -> bool:
	return room_a == room or room_b == room


## The room on the other side.
func other_room(room: String) -> String:
	return room_b if room_a == room else room_a


## +1 or -1: which side of the wall a point is on.
func side_of(point: Vector3) -> float:
	return 1.0 if (point - position).dot(normal) >= 0.0 else -1.0


## A spot to stand in front of the wall.
func spot(side: float, distance := 0.8, sideways := 0.0) -> Vector3:
	return position + normal * side * distance + along * sideways


## Can this side be reached at all? (Used to choose which side to stand on.)
func room_on_side(side: float) -> String:
	return room_b if side > 0.0 else room_a


func change(new_state: State, tell_player := true) -> void:
	state = new_state
	_apply()
	if tell_player:
		reveal()


## Make the picture match the truth.
func reveal() -> void:
	if shown_state != state:
		shown_state = state
		redraw()


## Plain words for the wall, used by the commander and the screen text.
func describe() -> String:
	var word: String = {"wall": "wall", "door": "door", "window": "window"}[kind]
	if is_outside_wall():
		var room: String = room_a if room_a != "" else room_b
		var room_name: String = HouseMap.ROOMS[room]["name"]
		if room == "E" and kind == "door":
			return "front door"
		var outward := normal * (1.0 if room_b == "" else -1.0)
		return "%s %s %s" % [room_name, _compass(outward), word]
	if room_a == room_b:
		return "%s %s" % [HouseMap.ROOMS[room_a]["name"], word]
	return "%s / %s %s" % [HouseMap.ROOMS[room_a]["name"], HouseMap.ROOMS[room_b]["name"], word]


func _compass(d: Vector3) -> String:
	if absf(d.x) > absf(d.z):
		return "east" if d.x > 0 else "west"
	return "south" if d.z > 0 else "north"


## Tell physics and path finding what this section is now.
func _apply() -> void:
	var blocks_eyes := is_solid() or state == State.BOARDED
	_body.collision_layer = 1 if blocks_eyes else 0
	if _sill:
		_sill.collision_layer = 0 if state == State.HOLE else 2
	house.update_nav(self)


func _make_box_body(height: float, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(LONG, height, THICK) if along == Vector3.RIGHT else Vector3(THICK, height, LONG)
	shape.shape = box
	shape.position.y = height / 2.0
	body.add_child(shape)
	add_child(body)
	return body


# ---------------------------------------------------------------- the picture

func redraw() -> void:
	if _look:
		_look.queue_free()
	_look = Node3D.new()
	add_child(_look)
	if along == Vector3.BACK:
		_look.rotation.y = -PI / 2.0  # now local X runs along the wall, local Z = -normal... see _box()
	match shown_state:
		State.BRICK, State.SOFT:
			_wall_piece(0.0, LONG, 0.0, SEEN_HEIGHT)
		State.STEEL:
			_draw_steel()
		State.HOLE:
			_draw_hole()
		State.OPEN, State.BOARDED:
			_draw_opening()


## Add a box. x runs along the wall, z goes through the wall.
func _box(center: Vector3, size: Vector3, mat: Material, tilt := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = center
	m.rotation.z = tilt
	_look.add_child(m)
	return m


## A piece of wall. Each side wears the paint of its own room.
func _wall_piece(x: float, width: float, bottom: float, top: float) -> void:
	var h := top - bottom
	var y := bottom + h / 2.0
	# after the turn above, local +Z points to -normal for walls that run along Z
	var room_plus: String = room_b if along == Vector3.RIGHT else room_a
	var room_minus: String = room_a if along == Vector3.RIGHT else room_b
	_box(Vector3(x, y, THICK * 0.25), Vector3(width, h, THICK * 0.5), house.wall_material(room_plus, shown_state == State.BRICK))
	_box(Vector3(x, y, -THICK * 0.25), Vector3(width, h, THICK * 0.5), house.wall_material(room_minus, shown_state == State.BRICK))
	var cap: Material = house.mat_cap_brick if shown_state == State.BRICK else house.mat_cap_soft
	_box(Vector3(x, top + 0.02, 0), Vector3(width, 0.04, THICK + 0.03), cap)


func _draw_steel() -> void:
	# two thick plates with ribs, bolts and a hazard stripe on top
	for z: float in [-0.13, 0.13]:
		_box(Vector3(0, 0.78, z), Vector3(LONG - 0.04, 1.56, 0.07), house.mat_steel)
		for i in 4:
			_box(Vector3(-0.75 + i * 0.5, 0.78, z * 1.35), Vector3(0.09, 1.56, 0.06), house.mat_steel_dark)
	_box(Vector3(0, 1.58, 0), Vector3(LONG - 0.02, 0.05, 0.36), house.mat_hazard)


func _draw_hole() -> void:
	# broken stubs left and right, torn studs and rubble on the floor
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 77 + 5
	for side: float in [-1.0, 1.0]:
		var x := side
		var top := SEEN_HEIGHT
		for i in 4:
			var w := rng.randf_range(0.07, 0.15)
			_wall_piece(x - side * w / 2.0, w, 0.0, top)
			x -= side * w
			top *= rng.randf_range(0.45, 0.8)
	for i in 12:
		var s := rng.randf_range(0.08, 0.24)
		var m := _box(Vector3(rng.randf_range(-0.9, 0.9), s * 0.25, rng.randf_range(-0.7, 0.7)), Vector3(s, s * 0.5, s * 0.8), house.mat_rubble)
		m.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))


func _draw_opening() -> void:
	var frame := house.mat_frame
	for x: float in [-0.9, 0.9]:
		_wall_piece(x, 0.2, 0.0, SEEN_HEIGHT)
		_box(Vector3(x * 0.87, SEEN_HEIGHT / 2.0, 0), Vector3(0.08, SEEN_HEIGHT + 0.03, THICK + 0.08), frame)
	if kind == "window":
		_wall_piece(0.0, 1.6, 0.0, 0.7)
		_box(Vector3(0, 0.76, 0), Vector3(1.6, 0.08, THICK + 0.16), frame)
	if shown_state == State.BOARDED:
		var low := 0.95 if kind == "window" else 0.25
		var count := 2 if kind == "window" else 4
		for i in count:
			for z: float in [-0.14, 0.14]:
				_box(Vector3(0, low + i * 0.36, z), Vector3(1.75, 0.24, 0.05), house.mat_board, 0.05 * (1 if i % 2 == 0 else -1))
		_box(Vector3(0, SEEN_HEIGHT + 0.0, 0), Vector3(1.6, 0.06, 0.3), house.mat_board)
	elif kind == "window":
		pass  # an open window is just the gap over the sill
