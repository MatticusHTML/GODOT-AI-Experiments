class_name Breakable
extends Node3D
## A building or a prop in the new town. It is one mesh until something hits it. Then it is swapped for its pieces, the pieces
## that were hit fly off, and whatever rested on them comes down a moment later.

const L_SMALL := 16                      # things the camera looks past

var game: Game
var model: TownModel
var small := false                       # a sprinting marble can knock this over
var solo := ""                           # "tree", "car" or "": things that move as one piece
var tint := Color.WHITE
var paint := -1.0
var broken := 0
var total := 1
var lights: Array[Light3D] = []
var on_break := Callable()
var on_open := Callable()

var _mi: MeshInstance3D
var _body: StaticBody3D
var _shape: CollisionShape3D
var _nodes: Array[MeshInstance3D] = []
var _shapes: Array[CollisionShape3D] = []
var _gone: PackedByteArray = []
var _holds: PackedInt32Array = []        # how many pieces still hold each piece up
var _squash := 0


func setup(g: Game, n: String, color := Color.WHITE, paint_value := -1.0) -> void:
	game = g
	model = TownModel.get_model(n)
	tint = color
	paint = paint_value
	if n.begins_with("Tree"):
		solo = "tree"
	elif n.begins_with("Car"):
		solo = "car"
	total = 1 if solo != "" else maxi(model.parts.size(), 1)
	small = model.radius < 1.7 and solo == "" and n != "gravestone" and n != "lamp" and n != "pole"
	_mi = MeshInstance3D.new()
	_mi.mesh = model.whole
	_dress(_mi)
	add_child(_mi)
	_body = StaticBody3D.new()
	_body.collision_layer = L_SMALL if small or n in ["fence", "plankfence", "Hedge", "lamp", "pole"] else WorldBuilder.L_CHUNK
	_body.collision_mask = 0
	_body.physics_material_override = WorldBuilder._phys_material()
	_shape = CollisionShape3D.new()
	if solo == "tree":
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.38
		cyl.height = 5.0
		_shape.shape = cyl
		_shape.position.y = 2.3
		_body.collision_layer = L_SMALL
	elif solo == "car" or small:
		var b := BoxShape3D.new()
		b.size = model.box.size * (Vector3(0.94, 0.9, 0.96) if solo == "car" else Vector3(0.8, 1.0, 0.8))
		_shape.shape = b
		_shape.position = model.box.get_center()
	else:
		_shape.shape = model.whole_shape
	_body.add_child(_shape)
	add_child(_body)
	if model.base != null:
		var bm := MeshInstance3D.new()
		bm.mesh = model.base
		_dress(bm)
		add_child(bm)
		var bb := StaticBody3D.new()
		bb.collision_layer = WorldBuilder.L_WORLD
		bb.collision_mask = 0
		var bs := CollisionShape3D.new()
		bs.shape = model.base_shape
		bb.add_child(bs)
		add_child(bb)


func _dress(m: MeshInstance3D) -> void:
	m.layers = 2                         # the red marks are painted on the ground only
	m.set_instance_shader_parameter("tint", tint)
	if paint >= 0.0:
		m.set_instance_shader_parameter("paint", paint)


func set_power(v: float) -> void:
	if _mi != null:
		_mi.set_instance_shader_parameter("power", v)
	for n in _nodes:
		if n != null:
			n.set_instance_shader_parameter("power", v)
	for l in lights:
		if is_instance_valid(l):
			l.visible = v > 0.05


func _open() -> void:
	_mi.queue_free()
	_mi = null
	var count := model.parts.size()
	_nodes.resize(count)
	_shapes.resize(count)
	_gone.resize(count)
	_holds.resize(count)
	var layer := _body.collision_layer
	_body.queue_free()
	_shape = null
	# the pieces share a few bodies: taking a piece out of a small body is quick, out of a big one it is not
	var bodies: Array[StaticBody3D] = []
	for i in count:
		var p := model.parts[i]
		_holds[i] = p.below.size()
		var m := MeshInstance3D.new()
		m.mesh = p.mesh
		_dress(m)
		add_child(m)
		_nodes[i] = m
		if p.kind != 4:
			if bodies.size() <= i / 10:
				var sb := StaticBody3D.new()
				sb.collision_layer = layer
				sb.collision_mask = 0
				sb.physics_material_override = WorldBuilder._phys_material()
				bodies.append(sb)
			var cs := CollisionShape3D.new()
			cs.shape = p.shape
			bodies[-1].add_child(cs)
			_shapes[i] = cs
	for sb in bodies:
		add_child(sb)                    # only now, so each one is put together once
	if on_open.is_valid():
		on_open.call()


## Breaks whatever is within `radius` of `center`. flat: only the distance on the ground counts (a walking baby is tall).
func hit(center: Vector3, radius: float, power: float, flat: bool) -> int:
	if broken >= total:
		return 0
	var c := to_local(center)
	if Vector2(c.x, c.z).length() > radius + model.radius:
		return 0
	if solo != "" or model.parts.is_empty():
		var b := model.box if solo != "tree" else AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 6, 1.2))
		if _dist(b, c, flat) > radius:
			return 0
		_break_solo(center, power, flat)
		return 1
	var n := 0
	var list: PackedInt32Array = []
	for i in model.parts.size():
		if not _gone.is_empty() and _gone[i] == 1:
			continue
		if _dist(model.parts[i].box, c, flat) <= radius:
			list.append(i)
	if list.is_empty():
		return 0
	if _nodes.is_empty():
		_open()
	for i in list:
		if _gone[i] == 0:
			_drop(i, center, power)
			n += 1
	_after()
	return n


func _dist(b: AABB, c: Vector3, flat: bool) -> float:
	var q := c.clamp(b.position, b.end)
	if flat:
		return Vector2(q.x - c.x, q.z - c.z).length() if b.position.y < c.y + 11.0 else 1e9
	return q.distance_to(c)


func _drop(i: int, center: Vector3, power: float) -> void:
	_gone[i] = 1
	broken += 1
	var p := model.parts[i]
	var xf := _nodes[i].global_transform
	_nodes[i].queue_free()
	_nodes[i] = null
	if _shapes[i] != null:
		_shapes[i].queue_free()
		_shapes[i] = null
	game.add_debris(p.mesh, xf, p.box, center, power, tint, p.glass)
	for a in p.above:
		_holds[a] -= 1
		if _gone[a] == 0 and not model.parts[a].grounded and _holds[a] <= int(model.parts[a].below.size() * 0.4):
			_fall_soon(a)


func _fall_soon(i: int) -> void:
	await get_tree().create_timer(randf_range(0.08, 0.42), false).timeout
	if is_inside_tree() and _gone[i] == 0:
		_drop(i, global_position + Vector3(randf_range(-2, 2), 3.0, randf_range(-2, 2)), 1.2)
		game.count_broken(1)
		_after()


func _after() -> void:
	if broken > total * 0.25 and not lights.is_empty():
		var l := lights
		lights = []
		for q in l:
			if is_instance_valid(q):
				q.queue_free()
		for n in _nodes:
			if n != null:
				n.set_instance_shader_parameter("power", 0.0)
	if on_break.is_valid():
		on_break.call(float(broken) / total)


func _break_solo(center: Vector3, power: float, flat: bool) -> void:
	if solo == "car" and flat and _squash == 0:
		# the first foot only flattens it
		_squash = 1
		var tw := create_tween()
		tw.tween_property(_mi, "scale", Vector3(1.12, 0.42, 1.06), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		(_shape.shape as BoxShape3D).size.y = model.box.size.y * 0.42
		_shape.position.y = model.box.size.y * 0.21
		game.effect("car", global_position + Vector3.UP)
		if on_break.is_valid():
			on_break.call(1.0)
		return
	if _squash == 1 and flat:
		return
	broken = total
	var xf := _mi.global_transform
	_mi.queue_free()
	_mi = null
	_body.queue_free()
	_body = null
	for q in lights:
		if is_instance_valid(q):
			q.queue_free()
	if solo == "tree":
		game.add_tree(model.whole, xf, model.box, center, power)
		game.effect("tree", global_position + Vector3.UP * 2.0)
	else:
		game.add_debris(model.whole, xf, model.box, center, power, tint, false, paint)
	if on_break.is_valid():
		on_break.call(1.0)
