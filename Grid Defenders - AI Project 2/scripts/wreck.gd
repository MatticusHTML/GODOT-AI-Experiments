class_name Wreck
extends Node3D
## Buildings you can break. Each building stands as one mesh until something hits it; then it is swapped for its chunks
## (blocks of about 10 m, with floors and columns inside). A chunk that takes enough damage is blown out. When a storey has
## lost too much, or a chunk has nothing left to stand on, everything above comes down as heavy tumbling pieces.
##
## The mission calls  hit_shot()  for every shot,  hit_body()  for ships, and  topple()  for scripted collapses.

const MAX_LOOSE := 130           # falling pieces alive at once; the oldest ones go first
const DUST_MAX := 34

var m: Node3D                    # the mission
var buildings: Array = []        # {node, info, xf, inv, box, hp, broken, chunks, ...}
var by_row: Dictionary = {}      # int row -> Array of buildings
var loose: Array = []            # {body, t}
var falling: Array = []          # parts of buildings tilting over before they break up
var chunk_hp := 6.0
var debris_mat: ShaderMaterial
var smoke_mat: ShaderMaterial
var fire_mat: ShaderMaterial
var gravity := 24.0              # a bit more than real, so big things fall within sight
var airless := false             # the Moon: no billowing smoke, dust flies in clean arcs
var dust_tint := Color(0.62, 0.55, 0.48)
var ground_fn := Callable()      # height of the land at (x, z), where it is not flat
var _later: Array = []            # buildings to damage once they are nearer: [building, seed, share]
var broken_count := 0            # for the tests
var fallen_count := 0
var _floor: StaticBody3D
var _puffs: Array = []


func setup(mission: Node3D, floor_y: float) -> void:
	m = mission
	_floor = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var wb := WorldBoundaryShape3D.new()
	cs.shape = wb
	_floor.add_child(cs)
	_floor.position.y = floor_y
	_floor.collision_layer = 1
	_floor.collision_mask = 0
	add_child(_floor)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	_floor.physics_material_override = pm
	smoke_mat = _puff_mat(0.0)
	fire_mat = _puff_mat(1.0)


func ground_at(p: Vector3) -> float:
	return ground_fn.call(p.x, p.z) if ground_fn.is_valid() else _floor.position.y


func _puff_mat(fire: float) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://scripts/puff.gdshader")
	s.set_shader_parameter("sheet", load("res://assets/city/tex/smoke.png"))
	s.set_shader_parameter("fire", fire)
	return s


# ---------------------------------------------------------------- placing

func add(folder: String, name: String, pos: Vector3, yaw: float, parent: Node3D, vis := 0.0, shadows := true) -> Dictionary:
	var info := CityKit.model(folder, name)
	if info.is_empty() or info.whole == null:
		return {}
	var mi := MeshInstance3D.new()
	mi.mesh = info.whole
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis > 0.0:
		mi.visibility_range_end = vis
	parent.add_child(mi)
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	var xf := mi.transform
	var b := {"node": mi, "info": info, "xf": xf, "inv": xf.affine_inverse(), "box": xf * info.whole.get_aabb(), "broken": false, "alive": {}, "nodes": {},
		"hp": {}, "holder": parent, "gone": false, "fires": 0}
	buildings.append(b)
	if info.kind == "bridge":
		bridges = bridges.filter(func(o): return not o.gone)
		bridges.append(b)
	for r in range(int(floor(-b.box.end.z / 60.0)), int(floor(-b.box.position.z / 60.0)) + 1):
		if not by_row.has(r):
			by_row[r] = []
		by_row[r].append(b)
	return b


func near(z: float) -> Array:
	return by_row.get(int(floor(-z / 60.0)), [])


## Forget everything the squad has left behind (the nodes themselves go with their street row).
func drop_behind(z: float) -> void:
	var keep := []
	for b in buildings:
		if b.box.position.z > z or not is_instance_valid(b.node) or b.node.is_queued_for_deletion():
			b.gone = true
		else:
			keep.append(b)
	buildings = keep
	for r in by_row.keys():
		if -(r + 1) * 60.0 > z + 60.0:
			by_row.erase(r)


# ---------------------------------------------------------------- hits

func _chunk_at(b: Dictionary, p: Vector3, grow: float) -> Variant:
	var best: Variant = null
	var bd := 1e9
	var q: Vector3 = b.inv * p
	for k in b.info.chunks:
		if b.broken and not b.alive.has(k):
			continue
		var bx: AABB = b.info.chunks[k].box.grow(grow)
		if bx.has_point(q):
			var d := bx.get_center().distance_squared_to(q)
			if d < bd:
				bd = d
				best = k
	return best


## A shot moved from a to b. If that is inside a building it does damage and returns true.
func hit_shot(a: Vector3, b: Vector3, damage: float, color := Color(1, 0.7, 0.3)) -> bool:
	if not _worth_testing(b):
		return false
	for t in [0.33, 0.67, 1.0]:
		var p := a.lerp(b, t)
		for bd in near(p.z):
			if bd.gone or not bd.box.has_point(p):
				continue
			var k: Variant = _chunk_at(bd, p, 0.35)
			if k == null:
				continue
			damage_chunk(bd, k, damage, p, (b - a).normalized() * 9.0)
			if is_instance_valid(m) and p.distance_to(m.rail.global_position) < 260.0:
				_spark(p, color)
			return true
	return false


## Something solid (a ship) is at p. Breaks what it touches; returns true if it touched anything.
func hit_body(p: Vector3, radius: float, vel: Vector3, damage := 99.0) -> bool:
	for bd in near(p.z):
		if bd.gone or not bd.box.grow(radius).has_point(p):
			continue
		var k: Variant = _chunk_at(bd, p, radius)
		if k != null:
			damage_chunk(bd, k, damage, p, vel * 0.35)
			return true
	return false


func damage_chunk(b: Dictionary, k: Vector3i, amount: float, at: Vector3, push: Vector3) -> void:
	if b.gone:
		return
	if not b.broken:
		_shatter(b)
	if not b.alive.has(k):
		return
	b.hp[k] = b.hp.get(k, _tough(b)) - amount
	if b.hp[k] > 0.0:
		return
	_blow(b, k, push, at)
	if at.distance_to(m.rail.global_position) < 330.0:
		Audio.play("boom", -7.0, randf_range(0.6, 0.85))
	_settle(b, push)


func _tough(b: Dictionary) -> float:
	return chunk_hp * {"house": 0.6, "bridge": 0.7, "low": 0.8, "tower": 1.25}.get(b.info.kind, 1.0)


## Swap the whole building for its chunks.
func _shatter(b: Dictionary) -> void:
	b.broken = true
	broken_count += 1
	b.node.visible = false
	for k in b.info.chunks:
		var mi := MeshInstance3D.new()
		mi.mesh = b.info.chunks[k].mesh
		mi.transform = b.xf
		mi.cast_shadow = b.node.cast_shadow
		b.holder.add_child(mi)
		b.nodes[k] = mi
		b.alive[k] = true


## One chunk is knocked out: it becomes a tumbling piece, with a blast, dust and a fire left in the hole.
func _blow(b: Dictionary, k: Vector3i, push: Vector3, at: Vector3) -> void:
	b.alive.erase(k)
	var box: AABB = b.info.chunks[k].box
	var c: Vector3 = b.xf * box.get_center()
	var out: Vector3 = (c - b.xf * Vector3(0, box.get_center().y, 0)).normalized()
	_free_chunk(b, k, push * 0.5 + out * randf_range(4, 9) + Vector3(0, randf_range(1, 5), 0), 1.6)
	var s := box.size.length() * 0.5
	puff(at, s * 0.55, 0.55, true, Color(1, 0.75, 0.4), 4)
	puff(c, s * 0.8, 2.4, false, dust_tint, 5)
	_rubble(c, s, push * 0.25 + out * 6.0)
	if b.fires < 3 and b.info.kind != "bridge" and randf() < 0.75:
		b.fires += 1
		_fire(b.holder, c)


## Broken bits that spray out of a blast (they only fly and fade, they don't collide).
var _bit: Mesh


func _rubble(at: Vector3, size: float, push: Vector3) -> void:
	if at.distance_to(m.rail.global_position) > 320.0:
		return
	if _bit == null:
		_bit = _bit_mesh()
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 26
	p.lifetime = 2.4
	p.local_coords = false
	p.mesh = _bit
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.4
	p.direction = push.normalized() if push.length() > 0.1 else Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 20.0
	p.gravity = Vector3(0, -gravity, 0)
	p.angle_max = 360.0
	p.particle_flag_rotate_y = true
	p.angular_velocity_max = 400.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 1.3
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(2.6, false).timeout.connect(func(): if is_instance_valid(p): p.queue_free())


## A jagged lump of broken concrete.
func _bit_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := [Vector3(-0.5, -0.2, -0.3), Vector3(0.4, -0.35, -0.2), Vector3(0.55, 0.0, 0.35), Vector3(-0.25, -0.1, 0.5), Vector3(-0.35, 0.3, 0.05), Vector3(0.25, 0.4, 0.1), Vector3(0.1, 0.25, -0.45)]
	for f in [[0, 1, 6], [1, 2, 5], [1, 5, 6], [2, 3, 5], [3, 4, 5], [3, 0, 4], [0, 6, 4], [4, 6, 5], [0, 3, 2], [0, 2, 1]]:
		for i in [0, 2, 1]:
			st.set_uv(Vector2(v[f[i]].x, v[f[i]].z) * 2.0)
			st.set_color(Color.WHITE)
			st.add_vertex(v[f[i]])
	st.generate_normals()
	st.generate_tangents()
	st.set_material(CityKit.materials()["core"])
	return st.commit()


func _free_chunk(b: Dictionary, k: Vector3i, vel: Vector3, spin: float) -> void:
	var mi: MeshInstance3D = b.nodes.get(k)
	b.nodes.erase(k)
	if mi == null or not is_instance_valid(mi):
		return
	var box: AABB = b.info.chunks[k].box
	var body := RigidBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 3
	body.mass = clampf(box.get_volume() * 0.12, 5.0, 400.0)
	body.gravity_scale = gravity / 9.8
	body.angular_damp = 0.35
	body.linear_damp = 0.02
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = (box.size * 0.82).max(Vector3.ONE * 0.4)
	cs.shape = sh
	body.add_child(cs)
	add_child(body)
	var g: Transform3D = mi.global_transform
	var c := box.get_center()
	body.global_transform = Transform3D(g.basis, g * c)
	mi.get_parent().remove_child(mi)
	body.add_child(mi)
	mi.transform = Transform3D(Basis(), -c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.linear_velocity = vel
	body.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * spin
	loose.append({"body": body, "t": 0.0, "land": false, "size": box.size.length() * 0.5})
	while loose.size() > MAX_LOOSE:
		var o: Dictionary = loose.pop_front()
		if is_instance_valid(o.body):
			o.body.queue_free()


## After a chunk is lost: does the rest still stand?
func _settle(b: Dictionary, push: Vector3) -> void:
	if b.alive.is_empty():
		_gone(b)
		return
	var layer := {}
	var full := {}
	for k in b.info.chunks:
		full[k.y] = full.get(k.y, 0) + 1
	for k in b.alive:
		layer[k.y] = layer.get(k.y, 0) + 1
	var top := 0
	for y in full:
		top = maxi(top, y)
	if b.info.kind == "bridge":
		# a footbridge hangs between its ends: break it anywhere and both halves drop
		if b.alive.size() < b.info.chunks.size():
			_collapse(b, 0, push)
		return
	for y in range(0, top):
		if layer.get(y, 0) < full.get(y, 1) * 0.63 and _any_above(b, y):
			_collapse(b, y, push)
			return
	# pieces left hanging in the air come down too
	var seen := {}
	var open: Array = []
	for k in b.alive:
		if k.y == 0:
			open.append(k)
			seen[k] = true
	while not open.is_empty():
		var k: Vector3i = open.pop_back()
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if b.alive.has(k + d) and not seen.has(k + d):
				seen[k + d] = true
				open.append(k + d)
	for k in b.alive.keys():
		if not seen.has(k):
			b.alive.erase(k)
			_free_chunk(b, k, Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 0.6)


func _any_above(b: Dictionary, y: int) -> bool:
	for k in b.alive:
		if k.y > y:
			return true
	return false


## Everything from storey y up leans toward the weak side, sinks, and breaks into pieces from the bottom up.
func _collapse(b: Dictionary, y: int, push: Vector3, lean := Vector3.ZERO, speed := 1.0) -> void:
	fallen_count += 1
	var part := Node3D.new()
	b.holder.add_child(part)
	var pivot: Vector3 = Vector3.ZERO
	var missing := Vector3.ZERO
	var base := 1e9
	var list := []
	for k in b.info.chunks:
		var c: Vector3 = b.info.chunks[k].box.get_center()
		if k.y == y and not b.alive.has(k):
			missing += Vector3(c.x, 0, c.z)
		if b.alive.has(k) and k.y >= y:
			base = minf(base, b.info.chunks[k].box.position.y)
			list.append(k)
	if list.is_empty():
		return
	pivot = b.xf * Vector3(0, base, 0)
	part.global_position = pivot
	var dir: Vector3 = b.xf.basis * missing
	if lean != Vector3.ZERO:
		dir = lean
	elif dir.length() < 0.5:
		dir = Vector3(push.x, 0, push.z)
	dir = dir.normalized() if dir.length() > 0.01 else Vector3(1, 0, 0)
	list.sort_custom(func(p, q): return p.y < q.y)
	for k in list:
		b.alive.erase(k)
		var mi: MeshInstance3D = b.nodes.get(k)
		if mi and is_instance_valid(mi):
			mi.reparent(part, true)
	var h: float = b.info.size.y - base
	falling.append({"b": b, "node": part, "list": list, "axis": Vector3(0, 1, 0).cross(dir).normalized(), "ang": 0.0, "w": 0.05 * speed, "vy": 0.0, "t": 0.0,
		"h": h, "speed": speed, "dir": dir, "floor": ground_at(pivot)})
	if pivot.distance_to(m.rail.global_position) < 420.0:
		Audio.play("big_boom", -3.0, randf_range(0.55, 0.7))
	for i in 5:
		var a := TAU * i / 5.0
		puff(pivot + Vector3(cos(a), 0.2, sin(a)) * b.info.size.x * 0.4, 9.0, 2.6, false, dust_tint, 2)


func _gone(b: Dictionary) -> void:
	b.gone = true


## Bring a building down on purpose, leaning toward `dir` (the invasion does this ahead of the squad).
func topple(b: Dictionary, dir: Vector3, at_height := 0.12, speed := 1.6) -> void:
	if b.gone or b.is_empty():
		return
	if not b.broken:
		_shatter(b)
	var y := int(at_height * b.info.size.y / 11.0)
	var w: Vector3 = b.inv.basis * dir
	for k in b.alive.keys():
		var c: Vector3 = b.info.chunks[k].box.get_center()
		if k.y == y and c.x * w.x + c.z * w.z > -1.0:
			_blow(b, k, dir * 10.0, b.xf * c)
	_collapse(b, y, dir * 10.0, dir, speed)


## Shoot a few holes before the squad gets there (streets where the fighting already passed).
## It waits until the building is 480 m away, because a broken building is drawn as many pieces.
func pre_damage(b: Dictionary, rng: RandomNumberGenerator, share := 0.25) -> void:
	if not b.is_empty():
		_later.append([b, rng.randi(), share])


func _damage_now(b: Dictionary, rng: RandomNumberGenerator, share: float) -> void:
	_shatter(b)
	var top := 0
	for k in b.alive:
		top = maxi(top, k.y)
	var cut := top - rng.randi_range(0, maxi(1, top / 3))
	for k in b.alive.keys():
		var u := rng.randf()
		if (k.y > cut and u < 0.75) or (k.y > 0 and u < share * 0.4):
			b.alive.erase(k)
			b.nodes[k].queue_free()
			b.nodes.erase(k)
	for k in b.alive.keys():
		if k.y > 0 and not b.alive.has(k - Vector3i(0, 1, 0)):
			b.alive.erase(k)
			b.nodes[k].queue_free()
			b.nodes.erase(k)
	if not b.alive.is_empty():
		var ks: Array = b.alive.keys()
		for i in 2:
			var c: Vector3 = b.info.chunks[ks[rng.randi() % ks.size()]].box.get_center()
			_fire(b.holder, b.xf * (c + Vector3(0, 3, 0)), 1.5)


# ---------------------------------------------------------------- every frame

func step(delta: float) -> void:
	var rz: float = m.rail.global_position.z
	for i in _later.size():
		var w: Array = _later[i]
		var live: bool = not w[0].gone and not w[0].broken and is_instance_valid(w[0].node)
		if live and rz - w[0].box.get_center().z > 480.0:
			continue
		_later.remove_at(i)
		if live:
			var rng := RandomNumberGenerator.new()
			rng.seed = w[1]
			_damage_now(w[0], rng, w[2])
		break                    # one a frame
	for i in range(falling.size() - 1, -1, -1):
		var f: Dictionary = falling[i]
		if not is_instance_valid(f.node):
			falling.remove_at(i)
			continue
		f.t += delta
		f.w += delta * (0.10 + sin(f.ang) * 1.5) * f.speed
		f.ang += f.w * delta
		f.vy += gravity * 0.42 * delta * f.speed * clampf(f.t * 0.9, 0.0, 1.0)
		var n: Node3D = f.node
		n.global_basis = Basis(f.axis, f.ang)
		n.global_position.y -= f.vy * delta
		# the lowest pieces grind off against what is below; the rest rides down until it hits something
		var kept := []
		for k in f.list:
			var mi: MeshInstance3D = f.b.nodes.get(k)
			if mi == null or not is_instance_valid(mi):
				continue
			var box: AABB = f.b.info.chunks[k].box
			var c: Vector3 = mi.global_transform * box.get_center()
			var low: bool = c.y - box.size.y * 0.3 < f.floor + 2.0
			if low or f.t > 3.4 or f.ang > 1.15 or (f.t > 0.7 and randf() < delta * 0.35):
				var r := c - n.global_position
				var v: Vector3 = (f.axis * f.w).cross(r) + Vector3(0, -f.vy, 0)
				_free_chunk(f.b, k, v + Vector3(randf_range(-3, 3), randf_range(0, 3) if low else 0.0, randf_range(-3, 3)), 0.9)
				if randf() < 0.6:
					puff(c, box.size.length() * 0.62, 2.8, false, dust_tint, 1)
				if low:
					_neighbors(f.b, c, box.size.length() * 0.35)
			else:
				kept.append(k)
		f.list = kept
		if kept.is_empty():
			n.queue_free()
			falling.remove_at(i)
	for i in range(loose.size() - 1, -1, -1):
		var l: Dictionary = loose[i]
		if not is_instance_valid(l.body):
			loose.remove_at(i)
			continue
		l.t += delta
		var p: Vector3 = l.body.global_position
		if not l.land and l.t > 0.15 and p.y < ground_at(p) + l.size * 0.75:
			l.land = true
			puff(Vector3(p.x, ground_at(p) + 1.5, p.z), l.size * 1.25, 2.6, false, dust_tint, 2)
			if p.distance_to(m.rail.global_position) < 200.0:
				shake(clampf(l.size * 0.02, 0.0, 0.25))
		# nothing big may tumble through the camera, and a piece that hits your ship bursts
		var cam: Vector3 = m.cam.global_position
		if p.distance_to(cam) < l.size + 5.0 or p.distance_to(m.player.global_position) < l.size * 0.6 + 1.5:
			puff(p, l.size * 0.9, 1.0, false, dust_tint, 2)
			if p.distance_to(m.player.global_position) < l.size * 0.6 + 1.5 and m.bump_cd <= 0.0:
				m.bump_cd = 0.7
				m._hurt(8.0)
				shake(0.5)
			l.body.queue_free()
			loose.remove_at(i)
			continue
		if p.z > rz + 60.0 or l.t > 24.0:
			l.body.queue_free()
			loose.remove_at(i)


## A falling piece clips a building next door.
func _neighbors(from: Dictionary, p: Vector3, r: float) -> void:
	for o in near(p.z):
		if is_same(o, from) or o.gone or not o.box.grow(r).has_point(p):
			continue
		var k: Variant = _chunk_at(o, p, r)
		if k != null and randf() < 0.35:
			damage_chunk(o, k, 2.0, p, Vector3.DOWN * 4.0)
			return


func shake(amount: float) -> void:
	if "shake" in m:
		m.shake = minf(1.0, maxf(m.shake, amount))


# ---------------------------------------------------------------- smoke, fire and sparks

## A few soft billows that swell, drift and fade (or a fireball with fire = true).
func puff(at: Vector3, size: float, secs: float, fire: bool, tint: Color, n: int) -> void:
	if at.distance_to(m.rail.global_position) > 700.0:
		return
	_puffs = _puffs.filter(func(q): return is_instance_valid(q))
	if _puffs.size() > DUST_MAX:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = n * 2
	p.lifetime = secs
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.35
	p.direction = Vector3.UP
	p.spread = 180.0 if fire else 75.0
	p.gravity = Vector3(0, -1.6 if airless else 1.0, 0)
	p.initial_velocity_min = size * 0.25
	p.initial_velocity_max = size * 0.8
	p.damping_min = size * 0.2
	p.damping_max = size * 0.35
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -25.0
	p.angular_velocity_max = 25.0
	p.scale_amount_min = size * 0.8
	p.scale_amount_max = size * 1.5
	var c := Curve.new()
	c.add_point(Vector2(0, 0.35))
	c.add_point(Vector2(0.25, 0.85))
	c.add_point(Vector2(1, 1.25))
	p.scale_amount_curve = c
	p.color = tint
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.0)])
	p.color_ramp = g
	p.mesh = _quad(fire)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.emitting = true
	_puffs.append(p)
	get_tree().create_timer(secs + 0.3, false).timeout.connect(func(): if is_instance_valid(p): p.queue_free())


var _quads: Dictionary = {}


func _quad(fire: bool) -> QuadMesh:
	if not _quads.has(fire):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.material = fire_mat if fire else smoke_mat
		_quads[fire] = q
	return _quads[fire]


## A steady fire with a column of smoke, tied to its street row.
func _fire(parent: Node3D, at: Vector3, size := 1.0) -> void:
	for hot in ([true] if airless else [true, false]):      # on the Moon leaking oxygen burns, but no smoke hangs around
		var p := CPUParticles3D.new()
		p.amount = 9 if hot else 14
		p.lifetime = 0.9 if hot else 5.0
		p.preprocess = 0.0 if hot else 1.0
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 2.0 * size
		p.direction = Vector3(0.2, 1, 0)
		p.spread = 14.0
		p.gravity = Vector3(1.0, 2.0, 0)
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 6.0
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.scale_amount_min = (2.4 if hot else 4.0) * size
		p.scale_amount_max = (4.2 if hot else 9.0) * size
		var c := Curve.new()
		c.add_point(Vector2(0, 0.8 if hot else 0.35))
		c.add_point(Vector2(1, 0.2 if hot else 1.6))
		p.scale_amount_curve = c
		p.color = Color(1, 0.8, 0.5) if hot else Color(0.13, 0.12, 0.13)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
		p.color_ramp = g
		p.mesh = _quad(hot)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_range_end = 700.0
		parent.add_child(p)
		p.global_position = at
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.5, 0.18)
	l.light_energy = 5.0
	l.omni_range = 20.0 * size
	l.distance_fade_enabled = true
	l.distance_fade_begin = 220.0
	l.distance_fade_length = 60.0
	parent.add_child(l)
	l.global_position = at + Vector3(0, 2, 0)


func _spark(at: Vector3, color: Color) -> void:
	FX.spark(self, at, color, 1.6)
	if randf() < 0.4:
		puff(at, 1.6, 0.8, false, dust_tint, 1)


## Shots over the open avenue can't hit a wall, so skip the search (unless a footbridge is near).
var lane_free := 0.0            # nothing stands closer to the flight path than this
var bridges: Array = []


func _worth_testing(p: Vector3) -> bool:
	if lane_free <= 0.0 or absf(p.x - Land.path_x(p.z)) > lane_free:
		return true
	for b in bridges:
		if not b.gone and b.box.grow(4.0).has_point(p):
			return true
	return false


## Something for a raider near p to shoot at: a random piece of a building that still stands.
func raid_target(p: Vector3) -> Vector3:
	var pool := []
	for r in [-1, 0, 1, 2]:
		for b in by_row.get(int(floor(-p.z / 60.0)) + r, []):
			if not b.gone and is_instance_valid(b.node) and b.box.get_center().distance_to(p) < 110.0 and not pool.has(b):
				pool.append(b)
	if pool.is_empty():
		return Vector3.INF
	var b: Dictionary = pool.pick_random()
	var ks: Array = b.alive.keys() if b.broken else b.info.chunks.keys()
	if ks.is_empty():
		return Vector3.INF
	return b.xf * b.info.chunks[ks.pick_random()].box.get_center()
