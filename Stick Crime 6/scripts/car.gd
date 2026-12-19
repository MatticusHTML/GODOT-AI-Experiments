class_name Car
extends RigidBody3D
## An arcade car. Drives from throttle/steer (you or its own AI), dents where it gets hit, smokes, burns and blows up.
## Runs people over (they go flying). Faces -Z. Collision layer 3 (value 4).

const MODELS := {
	"sedan":       {"len": 4.3, "wid": 1.9, "hi": 0.75, "cab": 0.62, "speed": 31.0, "power": 11.0, "hp": 100.0},
	"pickup":      {"len": 4.8, "wid": 2.0, "hi": 0.85, "cab": 0.68, "speed": 27.0, "power": 10.0, "hp": 130.0},
	"convertible": {"len": 4.1, "wid": 1.85, "hi": 0.65, "cab": 0.0,  "speed": 35.0, "power": 13.0, "hp": 85.0},
	"cop":         {"len": 4.4, "wid": 1.95, "hi": 0.75, "cab": 0.62, "speed": 36.0, "power": 13.5, "hp": 140.0},
	"buggy":       {"len": 3.2, "wid": 1.7, "hi": 0.55, "cab": 0.0,  "speed": 26.0, "power": 12.0, "hp": 70.0},
}

var model := "sedan"
var paint := Color(0.9, 0.3, 0.3)
var spec := {}
var max_health := 100.0
var health := 100.0
var wrecked := false
var flooded := false
var driver: Actor = null
var passenger: Actor = null
var throttle := 0.0
var steer := 0.0
var handbrake := false
var world: Node

# AI
var ai := ""                       # "" (parked / you), "traffic", "chase"
var path: PackedVector3Array = []
var path_i := 0
var cruise := 11.0
var chase_target: Node3D = null
var siren_on := false
var _blocked := 0.0

var parts: Array[MeshInstance3D] = []
var _seat_d: Stickman
var _seat_p: Stickman
var _engine: AudioStreamPlayer3D
var _siren: AudioStreamPlayer3D
var _prev_vel := Vector3.ZERO
var _smoke: CPUParticles3D
var _fire: CPUParticles3D
var _burn := 0.0
var _hit_area: Area3D
var _hit_cool := {}
var _ground_ray: RayCast3D
var _light_bar: Array[MeshInstance3D] = []
var _bumper: MeshInstance3D
var _hood: MeshInstance3D
var _crash_line_cool := 0.0
var _crash_cool := 0.0          # one impact = one hit, even if the car bounces for a few frames


func setup(p_model: String, p_paint: Color) -> void:
	model = p_model
	paint = p_paint
	spec = MODELS[model]
	max_health = spec["hp"]
	health = max_health
	mass = 1200.0
	collision_layer = 4
	collision_mask = 1 | 4 | 2
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	linear_damp = 0.05
	angular_damp = 3.0
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = true
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.35, 0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.15
	pm.bounce = 0.05
	physics_material_override = pm
	add_to_group("cars")
	_build_shape()
	_build_look()
	_ground_ray = RayCast3D.new()
	_ground_ray.target_position = Vector3(0, -1.2, 0)
	_ground_ray.position = Vector3(0, 0.6, 0)
	_ground_ray.collision_mask = 1
	add_child(_ground_ray)
	_hit_area = Area3D.new()
	_hit_area.collision_layer = 0
	_hit_area.collision_mask = 2 | 8
	var hs := CollisionShape3D.new()
	var hb := BoxShape3D.new()
	hb.size = Vector3(spec["wid"] + 0.4, 1.6, spec["len"] + 1.2)     # a bit past the bumpers, so people go limp before the car touches them
	hs.shape = hb
	hs.position.y = 0.8
	_hit_area.add_child(hs)
	add_child(_hit_area)
	_engine = Audio.loop_player("engine", self)
	_engine.volume_db = -80.0
	if model == "cop":
		_siren = Audio.loop_player("siren", self)
		_siren.volume_db = -6.0


func _build_shape() -> void:
	var L: float = spec["len"]
	var W: float = spec["wid"]
	var H: float = spec["hi"]
	for x in [-W * 0.38, W * 0.38]:
		for z in [-L * 0.36, L * 0.36]:
			var cs := CollisionShape3D.new()
			var sp := SphereShape3D.new()
			sp.radius = 0.33
			cs.shape = sp
			cs.position = Vector3(x, 0.33, z)
			add_child(cs)
	var bs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(W, H, L)
	bs.shape = bx
	bs.position.y = 0.3 + H * 0.5
	add_child(bs)
	if spec["cab"] > 0.0:
		var cs2 := CollisionShape3D.new()
		var cb := BoxShape3D.new()
		cb.size = Vector3(W * 0.86, spec["cab"], L * 0.48)
		cs2.shape = cb
		cs2.position = Vector3(0, 0.3 + H + spec["cab"] * 0.5, L * 0.04)
		add_child(cs2)


func _part(size: Vector3, c: Color, pos: Vector3, dentable := true) -> MeshInstance3D:
	var mi := Stickman.box(size, c, self, pos)
	if dentable:
		mi.set_meta("base_pos", pos)
		parts.append(mi)
	return mi


func _build_look() -> void:
	var L: float = spec["len"]
	var W: float = spec["wid"]
	var H: float = spec["hi"]
	var base := 0.3
	var dark := Color(0.08, 0.08, 0.09)
	# body: front, middle, back as separate panels so dents show where you hit
	_hood = _part(Vector3(W, H, L * 0.3), paint, Vector3(0, base + H * 0.5, -L * 0.35))
	_part(Vector3(W, H, L * 0.4), paint, Vector3(0, base + H * 0.5, 0))
	_part(Vector3(W, H, L * 0.3), paint, Vector3(0, base + H * 0.5, L * 0.35))
	_bumper = _part(Vector3(W * 1.02, 0.22, 0.2), Color(0.75, 0.75, 0.78), Vector3(0, base + 0.15, -L * 0.5))
	_part(Vector3(W * 1.02, 0.22, 0.2), Color(0.75, 0.75, 0.78), Vector3(0, base + 0.15, L * 0.5))
	if model == "pickup":
		parts[2].visible = false
		_part(Vector3(0.12, H * 0.6, L * 0.3), paint, Vector3(-W * 0.45, base + H, L * 0.35))
		_part(Vector3(0.12, H * 0.6, L * 0.3), paint, Vector3(W * 0.45, base + H, L * 0.35))
		_part(Vector3(W, 0.12, L * 0.3), paint.darkened(0.3), Vector3(0, base + H * 0.6, L * 0.35))
	# cabin with dark glass
	var cab: float = spec["cab"]
	if cab > 0.0:
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.12, 0.2, 0.28, 0.55)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = 0.1
		var cabin := _part(Vector3(W * 0.86, cab, L * 0.44), paint, Vector3(0, base + H + cab * 0.5, L * 0.04))
		cabin.material_override = glass
		_part(Vector3(W * 0.88, 0.06, L * 0.4), paint, Vector3(0, base + H + cab, L * 0.05))
		for x in [-W * 0.42, W * 0.42]:
			for z in [-L * 0.17, L * 0.25]:
				_part(Vector3(0.06, cab, 0.08), paint, Vector3(x, base + H + cab * 0.5, z), false)
	else:
		# open top: a windscreen and roll bar
		var ws := StandardMaterial3D.new()
		ws.albedo_color = Color(0.6, 0.8, 0.9, 0.35)
		ws.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var screen := _part(Vector3(W * 0.84, 0.35, 0.04), paint, Vector3(0, base + H + 0.17, -L * 0.12))
		screen.material_override = ws
		screen.rotation.x = -0.3
		if model == "buggy":
			for x in [-W * 0.4, W * 0.4]:
				_part(Vector3(0.07, 0.9, 0.07), dark, Vector3(x, base + H + 0.45, L * 0.12), false)
			_part(Vector3(W * 0.85, 0.07, 0.07), dark, Vector3(0, base + H + 0.9, L * 0.12), false)
		# seats
		_part(Vector3(W * 0.8, 0.12, 0.6), Color(0.5, 0.3, 0.2), Vector3(0, base + H * 0.6, L * 0.05), false)
	# steering wheel
	var sw := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.13
	ring.outer_radius = 0.17
	ring.rings = 12
	ring.ring_segments = 6
	sw.mesh = ring
	sw.material_override = Stickman.mat(dark)
	sw.position = Vector3(-W * 0.22, base + H + 0.2, -0.22)
	sw.rotation.x = PI / 2 - 0.4
	add_child(sw)
	# wheels
	for x in [-W * 0.46, W * 0.46]:
		for z in [-L * 0.33, L * 0.33]:
			var w := Stickman.cyl(0.36, 0.28, dark, self, Vector3(x, 0.36, z))
			w.rotation.z = PI / 2
			Stickman.cyl(0.2, 0.3, Color(0.7, 0.7, 0.72), self, Vector3(x, 0.36, z)).rotation.z = PI / 2
	# lights
	for x in [-W * 0.35, W * 0.35]:
		var hl := Stickman.box(Vector3(0.3, 0.12, 0.05), Color(1, 0.97, 0.8), self, Vector3(x, base + H * 0.65, -L * 0.5 - 0.01))
		hl.material_override = Stickman.mat(Color(1, 0.97, 0.8), 0.2, true)
		var tl := Stickman.box(Vector3(0.28, 0.1, 0.05), Color(0.9, 0.05, 0.05), self, Vector3(x, base + H * 0.65, L * 0.5 + 0.01))
		tl.material_override = Stickman.mat(Color(0.9, 0.05, 0.05), 0.2, true)
	if model == "cop":
		var top := base + H + cab + 0.1
		_light_bar.append(Stickman.box(Vector3(0.45, 0.14, 0.25), Color(1, 0.1, 0.1), self, Vector3(-0.3, top, 0.1)))
		_light_bar.append(Stickman.box(Vector3(0.45, 0.14, 0.25), Color(0.1, 0.3, 1), self, Vector3(0.3, top, 0.1)))
		var door := Stickman.box(Vector3(W + 0.02, H * 0.5, L * 0.36), Color(0.95, 0.95, 0.95), self, Vector3(0, base + H * 0.5, 0))
		door.set_meta("base_pos", door.position)
		parts.append(door)
		var lbl := Label3D.new()
		lbl.text = "SHERIFF"
		lbl.font_size = 64
		lbl.pixel_size = 0.004
		lbl.modulate = Color(0.1, 0.2, 0.6)
		lbl.outline_size = 0
		lbl.position = Vector3(W * 0.5 + 0.03, base + H * 0.5, 0)
		lbl.rotation.y = PI / 2
		add_child(lbl)


# ------------------------------------------------------------------ people in the car

func seat_driver(a: Actor) -> void:
	driver = a
	a.enter_car(self)
	if _seat_d:
		_seat_d.queue_free()
	_seat_d = _seated(a, -spec["wid"] * 0.22)
	_seat_d.state = "drive"


func seat_passenger(a: Actor) -> void:
	passenger = a
	a.enter_car(self)
	if _seat_p:
		_seat_p.queue_free()
	_seat_p = _seated(a, spec["wid"] * 0.22)


func _seated(a: Actor, x: float) -> Stickman:
	var s := Stickman.new()
	add_child(s)
	s.build(a.look)
	s.state = "sit"
	s.position = Vector3(x, 0.3 + float(spec["hi"]) - 0.7, 0.2)     # hips just under the top of the body, head and arms above
	s.scale = Vector3.ONE * 0.92
	return s


func exit_spot(side: float) -> Vector3:
	return global_position + global_basis.x * side * (spec["wid"] * 0.5 + 0.9) + Vector3.UP * 0.4


func remove_driver() -> Actor:
	var a := driver
	driver = null
	if _seat_d:
		_seat_d.queue_free()
		_seat_d = null
	if a:
		a.exit_car(exit_spot(-1.0))
	throttle = 0.0
	steer = 0.0
	return a


func remove_passenger() -> Actor:
	var a := passenger
	passenger = null
	if _seat_p:
		_seat_p.queue_free()
		_seat_p = null
	if a:
		a.exit_car(exit_spot(1.0))
	return a


func is_dead() -> bool:
	return wrecked


func speed() -> float:
	return linear_velocity.dot(-global_basis.z)


# ------------------------------------------------------------------ driving

func _physics_process(delta: float) -> void:
	_crash_line_cool = maxf(0.0, _crash_line_cool - delta)
	_crash_cool = maxf(0.0, _crash_cool - delta)
	if ai != "" and driver != null and not driver.dead:
		_think_ai(delta)
	elif driver == null:
		throttle = 0.0
		steer = 0.0
		handbrake = true
	var fwd := -global_basis.z
	var right := global_basis.x
	var v := linear_velocity
	var fs := v.dot(fwd)
	var ls := v.dot(right)
	var on_ground := _ground_ray.is_colliding()
	flooded = flooded or (global_position.y < -0.55)
	var can_drive := not wrecked and not flooded and driver != null
	if on_ground:
		var power: float = spec["power"]
		var top: float = spec["speed"]
		if can_drive and throttle > 0.05:
			if fs < top:
				apply_central_force(fwd * throttle * power * mass * (1.0 - clampf(fs / top, 0.0, 1.0) * 0.6))
			if fs < -0.5:
				apply_central_force(fwd * 14.0 * mass)
		elif can_drive and throttle < -0.05:
			if fs > 0.5:
				apply_central_force(-fwd * 16.0 * mass)
			elif fs > -9.0:
				apply_central_force(fwd * throttle * power * 0.6 * mass)
		else:
			apply_central_force(-fwd * fs * 0.6 * mass)
		var grip := 2.2 if handbrake and absf(fs) > 6.0 else 9.0
		apply_central_force(-right * ls * grip * mass)
		if handbrake:
			apply_central_force(-fwd * signf(fs) * minf(absf(fs) * 3.0, 9.0) * mass)
		var steer_amt := steer if can_drive else 0.0
		var yaw := -steer_amt * 2.1 * clampf(fs / 6.0, -1.0, 1.0) * (1.0 - clampf(absf(fs) / 60.0, 0.0, 0.45))
		if handbrake and absf(fs) > 6.0:
			yaw *= 1.6
		angular_velocity.y = lerpf(angular_velocity.y, yaw, minf(1.0, delta * 8.0))
	if flooded and global_position.y < -0.5:
		linear_velocity = linear_velocity * (1.0 - delta * 2.0)
	# people first: a person in the way goes flying and the car keeps going (and that isn't a crash)
	_run_over(delta)
	# crashes: a sudden loss of speed means we hit something
	var dv := (_prev_vel - linear_velocity)
	dv.y *= 0.3
	var jolt := dv.length()
	if jolt > 5.0 and _prev_vel.length() > 5.0 and _crash_cool <= 0.0:
		_crash_cool = 0.3
		var hit_dir := _prev_vel.normalized()
		# about 40 damage for a head-on wall hit at 80 km/h, so it takes a few big crashes to wreck
		var dmg := (jolt - 5.0) * 2.4
		take_hit(dmg, global_position + hit_dir * spec["len"] * 0.5 + Vector3.UP * 0.6, null, true)
		Audio.play_at("crash" if jolt > 9.0 else "bump", global_position, clampf(jolt - 6.0, -6.0, 6.0))
		if jolt > 7.0 and _crash_line_cool <= 0.0 and (driver == world.player if world else false):
			_crash_line_cool = 6.0
			world.crash_bark(jolt)
	_prev_vel = linear_velocity
	_update_fx(delta)


func _run_over(_delta: float) -> void:
	# use the speed from before this physics step: if the car already touched the person this step it lost speed
	var v := _prev_vel if _prev_vel.length() > linear_velocity.length() else linear_velocity
	var sp := v.length()
	if sp < 3.5:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var hit_any := false
	for b in _hit_area.get_overlapping_bodies():
		if b == self or not b.has_method("take_damage"):
			continue
		if b.has_method("is_dead") and b.is_dead():
			continue
		if _hit_cool.get(b, 0.0) > now:
			continue
		var rel: Vector3 = b.global_position - global_position
		if rel.dot(v) < 0.0:
			continue
		_hit_cool[b] = now + 1.0
		hit_any = true
		var dir := v.normalized()
		var dmg := sp * 3.6
		var actor := b as Actor
		if actor:
			# the person goes limp first, so their capsule is gone before the car reaches it
			actor.ragdoll(v * 0.85 + Vector3(0, 2.5 + sp * 0.22, 0) + dir.cross(Vector3.UP) * randf_range(-1.5, 1.5))
		b.take_damage(dmg, global_position, driver if driver else self, 1.4, 0.0, b.global_position + Vector3.UP)
		Audio.play_at("bump", b.global_position, 0.0, 0.8)
		Audio.play_at("hit", b.global_position, 2.0, 0.7)
		if world:
			world.noise(global_position, 30.0, driver)
		# a person is soft: a scuff on the bumper, not a crash
		take_hit(0.4, global_position - global_basis.z * spec["len"] * 0.5 + Vector3.UP * 0.5, null, true)
	if hit_any:
		linear_velocity = v * 0.97          # a thump you feel, but the car keeps rolling
		_prev_vel = linear_velocity
		_crash_cool = maxf(_crash_cool, 0.25)


func _update_fx(delta: float) -> void:
	var sp := absf(speed())
	if _engine:
		var running := driver != null and not wrecked and not flooded
		_engine.volume_db = lerpf(_engine.volume_db, (-10.0 + minf(sp, 20.0) * 0.25) if running else -80.0, minf(1.0, delta * 5.0))
		_engine.pitch_scale = 0.55 + clampf(sp / spec["speed"], 0.0, 1.2) * 1.3 + absf(throttle) * 0.1
		if running and not _engine.playing:
			_engine.play()
		elif not running and _engine.playing and _engine.volume_db < -60.0:
			_engine.stop()
	if _siren:
		if siren_on and not wrecked and driver != null:
			if not _siren.playing:
				_siren.play()
		elif _siren.playing:
			_siren.stop()
	if model == "cop" and _light_bar.size() == 2:
		var on := siren_on and fmod(Time.get_ticks_msec() / 250.0, 2.0) < 1.0
		_light_bar[0].material_override = Stickman.mat(Color(1, 0.1, 0.1), 0.2, siren_on and on)
		_light_bar[1].material_override = Stickman.mat(Color(0.1, 0.3, 1), 0.2, siren_on and not on)
	if health <= 0.0 and not wrecked:
		explode()
	elif health < max_health * 0.2 and not wrecked:
		_burn += delta
		health -= delta * 2.5
		if _fire == null:
			_fire = Fx.smoke_emitter(self, Color(1.0, 0.5, 0.1, 0.8), 14)
			_fire.position = Vector3(0, 1.1, -spec["len"] * 0.33)


# ------------------------------------------------------------------ AI

func _think_ai(delta: float) -> void:
	var target := Vector3.ZERO
	var want_speed := cruise
	if ai == "traffic":
		if path.is_empty():
			return
		target = path[path_i]
		var flat := Vector2(target.x - global_position.x, target.z - global_position.z)
		if flat.length() < 7.0:
			path_i = (path_i + 1) % path.size()
			target = path[path_i]
	elif ai == "chase" and is_instance_valid(chase_target):
		target = chase_target.global_position
		want_speed = spec["speed"] * 0.85
		if global_position.distance_to(target) < 12.0:
			want_speed = 0.0
	else:
		throttle = 0.0
		handbrake = true
		return
	var to := target - global_position
	to.y = 0.0
	var fwd := -global_basis.z
	fwd.y = 0.0
	var ang := fwd.signed_angle_to(to.normalized(), Vector3.UP)
	steer = clampf(-ang * 2.0, -1.0, 1.0)
	if absf(ang) > 0.5:
		want_speed = minf(want_speed, 7.0)
	# something in front? slow down and stop (traffic is polite, the sheriff less so)
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.8 + fwd * (float(spec["len"]) * 0.5 + 0.3)
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd.rotated(Vector3.UP, -steer * 0.3) * 9.0, 2 | 4)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit and ai == "traffic":
		want_speed = 0.0
		_blocked += delta
		if _blocked > 2.5 and fmod(_blocked, 3.0) < delta:
			Audio.play_at("horn", global_position, -2.0)
	else:
		_blocked = 0.0
	var fs := speed()
	throttle = clampf((want_speed - fs) * 0.4, -1.0, 1.0)
	handbrake = want_speed == 0.0 and fs < 1.0


# ------------------------------------------------------------------ damage

func take_hit(amount: float, pos: Vector3, attacker: Node, from_crash := false) -> void:
	if wrecked:
		return
	health -= amount
	if not from_crash:
		Fx.sparks(pos, Vector3.UP)
		Audio.play_at("clang", pos, -8.0, randf_range(0.8, 1.2))
	if attacker != null and world:
		world.car_attacked(self, attacker)
	_dent(pos, amount)
	if health < max_health * 0.45 and _smoke == null:
		_smoke = Fx.smoke_emitter(self, Color(0.3, 0.3, 0.3, 0.6), 10)
		_smoke.position = Vector3(0, 1.0, -spec["len"] * 0.35)
	if health < max_health * 0.4 and _bumper and _bumper.get_parent() == self:
		_drop_part(_bumper)
	if health < max_health * 0.3 and _hood:
		_hood.rotation.x = -0.35
		_hood.position.y += 0.15
		_hood = null


func _dent(pos: Vector3, amount: float) -> void:
	var local := to_local(pos)
	var best: MeshInstance3D = null
	var best_d := 999.0
	for p in parts:
		if not is_instance_valid(p) or p.get_parent() != self:
			continue
		var d := p.position.distance_to(local)
		if d < best_d:
			best_d = d
			best = p
	if best == null:
		return
	var push := clampf(amount * 0.008, 0.01, 0.12)
	var inward := (Vector3(0, best.position.y, 0) - best.position).normalized() * push
	best.position += inward + Vector3(0, -push * 0.4, 0)
	best.rotation += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * push * 1.5
	if best.material_override is StandardMaterial3D and not (best.material_override as StandardMaterial3D).transparency:
		var c := (best.material_override as StandardMaterial3D).albedo_color
		best.material_override = Stickman.mat(c.darkened(0.08))


func _drop_part(p: MeshInstance3D) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = (p.mesh as BoxMesh).size
	cs.shape = bs
	rb.add_child(cs)
	get_parent().add_child(rb)
	rb.global_transform = p.global_transform
	p.reparent(rb)
	p.position = Vector3.ZERO
	p.rotation = Vector3.ZERO
	rb.linear_velocity = linear_velocity * 0.6 + Vector3(randf_range(-2, 2), 3, randf_range(-2, 2))
	parts.erase(p)
	get_tree().create_timer(25.0).timeout.connect(rb.queue_free)


func explode() -> void:
	if wrecked:
		return
	wrecked = true
	health = 0.0
	siren_on = false
	Fx.explosion(global_position + Vector3.UP)
	Audio.play_at("explosion", global_position, 8.0)
	apply_central_impulse(Vector3(0, 6.0, 0) * mass)
	for p in parts:
		if is_instance_valid(p) and p.material_override is StandardMaterial3D and not (p.material_override as StandardMaterial3D).transparency:
			p.material_override = Stickman.mat(Color(0.1, 0.09, 0.08))
	if _fire == null:
		_fire = Fx.smoke_emitter(self, Color(1.0, 0.45, 0.1, 0.8), 14)
		_fire.position = Vector3(0, 1.1, 0)
	if _smoke:
		_smoke.amount = 16
	var d := remove_driver()
	var p2 := remove_passenger()
	for a in [d, p2]:
		if a:
			a.take_damage(60.0, global_position, self, 1.5, 9.0)
	if world:
		world.explosion_at(global_position, self)
	get_tree().create_timer(14.0).timeout.connect(func():
		if is_instance_valid(_fire):
			_fire.emitting = false)
