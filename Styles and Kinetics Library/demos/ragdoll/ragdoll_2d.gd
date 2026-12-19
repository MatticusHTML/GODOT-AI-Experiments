extends Node2D
## RAGDOLL SANDBOX (2D). A toy room full of floppy buddies you can grab, throw, shoot and blow up.
##
## NEEDS: lib/ragdoll2d.gd  lib/kit.gd  lib/shake_camera.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader
## REUSE: the interesting parts are lib/ragdoll2d.gd (the body) and the "grab" section below (a spring force
## that drags any RigidBody2D by the point you clicked, so a held ragdoll dangles and swings naturally).

const ROOM := Rect2(0, 0, 1280, 720)
const FLOOR_Y := 660.0
const HIT_WORDS := ["OOF!", "BONK!", "OW!", "WHAM!", "BAM!", "THUD!", "YEET!", "SPLAT!"]
const CANNON := Vector2(1205, 626)
const MAX_RAGDOLLS := 24
const MAX_PROPS := 40

var cam: ShakeCamera2D
var gravity_area: Area2D
var gravity_mode := 0          # 0 normal, 1 moon, 2 flipped
var ragdolls: Array[Ragdoll2D] = []
var props: Array[RigidBody2D] = []
var grab_body: RigidBody2D
var grab_local := Vector2.ZERO
var grab_mass := 1.0
var grab_ragdoll: Ragdoll2D
var paddle: AnimatableBody2D
var cannon_angle := -0.6
var cannon_recoil := 0.0
var cannon_cooldown := 0.0
var hud: Label
var slowmo := false
var _hit_cool := 0.0
var _clean_t := 0.0
var _mouse := Vector2(640, 300)

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 4, Color("#150a35"), Color("#2a1050"), Color("#ff5d8f"))
	cam = ShakeCamera2D.new()
	cam.position = ROOM.get_center()
	add_child(cam)
	_build_room()
	hud = Kit.hud_label(self, Vector2(18, 14), 16)
	for i in 3:
		spawn_ragdoll(Vector2(300 + i * 260, 360 - i * 40), randf_range(-0.6, 0.6))

func _build_room() -> void:
	var fill := Color("#241a58")
	var edge := Color("#ff5d8f")
	Kit.platform(self, Rect2(-40, FLOOR_Y, 1360, 90), fill, edge)               # floor
	Kit.platform(self, Rect2(-60, -400, 60, 1200), fill, edge)                  # left wall
	Kit.platform(self, Rect2(1280, -400, 60, 1200), fill, edge)                 # right wall
	Kit.platform(self, Rect2(-40, -440, 1360, 60), fill, edge)                  # ceiling
	Kit.platform(self, Rect2(880, 430, 270, 20), fill, Color("#38e8ff"))        # shelf
	Kit.poly_body(self, PackedVector2Array([Vector2(0, FLOOR_Y), Vector2(350, FLOOR_Y), Vector2(0, 520)]), fill, Color("#ffd23f"))
	# bouncy pad on the floor (green)
	var pad := Kit.platform(self, Rect2(860, FLOOR_Y - 14, 170, 14), Color("#1f8f4f"), Color("#7dff9b"))
	var mat := PhysicsMaterial.new()
	mat.bounce = 1.15
	pad.physics_material_override = mat
	# the spinning paddle
	paddle = AnimatableBody2D.new()
	paddle.position = Vector2(640, 560)
	paddle.sync_to_physics = true
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(250, 16)
	cs.shape = sh
	paddle.add_child(cs)
	var pr := Polygon2D.new()
	pr.polygon = PackedVector2Array([Vector2(-125, -8), Vector2(125, -8), Vector2(125, 8), Vector2(-125, 8)])
	pr.color = Color("#ff8a3d")
	paddle.add_child(pr)
	var hub := Polygon2D.new()
	hub.polygon = _circle_pts(14.0)
	hub.color = Color("#ffd23f")
	paddle.add_child(hub)
	add_child(paddle)
	# gravity field covering the room (so we can flip it)
	gravity_area = Area2D.new()
	gravity_area.gravity_space_override = Area2D.SPACE_OVERRIDE_REPLACE
	gravity_area.gravity_direction = Vector2.DOWN
	gravity_area.gravity = 980.0
	gravity_area.collision_layer = 0
	gravity_area.collision_mask = 3
	var acs := CollisionShape2D.new()
	var ash := RectangleShape2D.new()
	ash.size = Vector2(4000, 4000)
	acs.shape = ash
	gravity_area.add_child(acs)
	gravity_area.position = ROOM.get_center()
	add_child(gravity_area)

func _circle_pts(r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 20:
		pts.append(Vector2(cos(i * TAU / 20.0), sin(i * TAU / 20.0)) * r)
	return pts

# ------------------------------------------------------------------------------------------ spawning
func spawn_ragdoll(pos: Vector2, rot := 0.0, s := 1.0) -> Ragdoll2D:
	if ragdolls.size() >= MAX_RAGDOLLS:
		var old: Ragdoll2D = ragdolls.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var rd := Ragdoll2D.spawn(self, pos, s, Color(0, 0, 0, 0), rot)
	rd.hit.connect(_on_ragdoll_hit)
	ragdolls.append(rd)
	return rd

func spawn_crate(pos: Vector2) -> void:
	var b := RigidBody2D.new()
	var w := randf_range(34.0, 64.0)
	var h := randf_range(34.0, 64.0)
	b.position = pos
	b.rotation = randf() * TAU
	b.mass = w * h / 900.0
	b.collision_layer = 2
	b.collision_mask = 3
	b.add_to_group("phys")
	var mat := PhysicsMaterial.new()
	mat.friction = 0.8
	mat.bounce = 0.15
	b.physics_material_override = mat
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(w, h)
	cs.shape = sh
	b.add_child(cs)
	var col := Color.from_hsv(randf_range(0.02, 0.12), 0.65, 0.85)
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([Vector2(-w, -h) / 2.0, Vector2(w, -h) / 2.0, Vector2(w, h) / 2.0, Vector2(-w, h) / 2.0])
	poly.color = col
	b.add_child(poly)
	var line := Line2D.new()
	line.points = PackedVector2Array([Vector2(-w, -h) / 2.0, Vector2(w, -h) / 2.0, Vector2(w, h) / 2.0, Vector2(-w, h) / 2.0, Vector2(-w, -h) / 2.0, Vector2(w, h) / 2.0])
	line.width = 3.0
	line.default_color = col.darkened(0.55)
	b.add_child(line)
	add_child(b)
	_track_prop(b)

func spawn_ball(pos: Vector2, r := -1.0, vel := Vector2.ZERO, heavy := false) -> RigidBody2D:
	var b := RigidBody2D.new()
	var rad := r if r > 0.0 else randf_range(14.0, 26.0)
	b.position = pos
	b.mass = rad * rad / 300.0 * (4.0 if heavy else 1.0)
	b.linear_velocity = vel
	b.collision_layer = 2
	b.collision_mask = 3
	b.continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY if heavy else RigidBody2D.CCD_MODE_DISABLED
	b.add_to_group("phys")
	var mat := PhysicsMaterial.new()
	mat.friction = 0.6
	mat.bounce = 0.55 if not heavy else 0.2
	b.physics_material_override = mat
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = rad
	cs.shape = sh
	b.add_child(cs)
	var col := Color("#444a6a") if heavy else Color.from_hsv(randf(), 0.6, 1.0)
	var poly := Polygon2D.new()
	poly.polygon = _circle_pts(rad)
	poly.color = col
	b.add_child(poly)
	var shine := Polygon2D.new()
	var sp := _circle_pts(rad * 0.3)
	for i in sp.size():
		sp[i] += Vector2(-rad * 0.3, -rad * 0.3)
	shine.polygon = sp
	shine.color = Color(1, 1, 1, 0.45)
	b.add_child(shine)
	var line := Line2D.new()
	var lp := _circle_pts(rad)
	lp.append(lp[0])
	line.points = lp
	line.width = 3.0
	line.default_color = col.darkened(0.55)
	b.add_child(line)
	add_child(b)
	_track_prop(b)
	return b

func _track_prop(b: RigidBody2D) -> void:
	props.append(b)
	if props.size() > MAX_PROPS:
		var old: RigidBody2D = props.pop_front()
		if is_instance_valid(old):
			old.queue_free()

# --------------------------------------------------------------------------------------------- effects
func _on_ragdoll_hit(strength: float, pos: Vector2, _part: RigidBody2D) -> void:
	if _hit_cool > 0.0:
		return
	_hit_cool = 0.07
	var k := clampf(strength / 1600.0, 0.0, 1.0)
	Kit.burst(self, pos, Color("#ffe9a8"), int(6 + 10 * k), 140.0 + 260.0 * k, 0.45, 3.5)
	Synth.play(self, "thud" if strength < 900.0 else "hit", -6.0 + 8.0 * k, 1.2 - 0.5 * k)
	if strength > 700.0:
		cam.add_trauma(0.12 + 0.35 * k)
		Kit.pop_text(self, HIT_WORDS[randi() % HIT_WORDS.size()], pos + Vector2(0, -30), Color.from_hsv(randf_range(0.0, 0.15), 0.8, 1.0), int(22 + 18 * k))
		Kit.ring(self, pos, Color("#ffe9a8"), 40.0 + 60.0 * k, 0.3)
	if strength > 1400.0:
		Kit.hit_stop(self, 0.05)

func explode(at: Vector2, radius := 340.0, power := 1000.0) -> void:
	for node in get_children():
		var b := node as RigidBody2D
		if b == null:
			continue
		var d := b.global_position - at
		var dist := d.length()
		if dist > radius:
			continue
		var fall := 1.0 - dist / radius
		var dir := d.normalized() if dist > 1.0 else Vector2.UP
		b.apply_central_impulse((dir + Vector2(0, -0.35)).normalized() * power * fall * maxf(b.mass, 0.3))
		b.apply_torque_impulse(randf_range(-1.0, 1.0) * 6000.0 * fall * b.mass)
	for rd in ragdolls:
		if is_instance_valid(rd):
			var d := rd.torso.global_position - at
			if d.length() < radius:
				rd.dizzy = 1.4
	Kit.ring(self, at, Color("#ffd23f"), radius, 0.45, 8.0)
	Kit.ring(self, at, Color("#ff5d8f"), radius * 0.6, 0.3, 6.0)
	Kit.burst(self, at, Color("#ffb347"), 40, 520.0, 0.7, 6.0, 300.0, 180.0)
	Kit.burst(self, at, Color("#ffffff"), 18, 300.0, 0.4, 4.0, 0.0, 180.0)
	cam.add_trauma(0.8)
	cam.punch(0.05)
	Synth.play(self, "boom")
	Kit.hit_stop(self, 0.07)

func fire_cannon(target: Vector2) -> void:
	if cannon_cooldown > 0.0:
		return
	cannon_cooldown = 0.28
	var origin := CANNON
	var dir := (target - origin).normalized()
	var tip := origin + dir * 64.0
	spawn_ball(tip, 13.0, dir * 1700.0, true)
	cannon_recoil = 1.0
	Kit.burst(self, tip, Color("#ffd23f"), 14, 360.0, 0.3, 5.0, 0.0, 35.0, dir)
	Kit.ring(self, tip, Color("#ffffff"), 40.0, 0.2, 4.0)
	cam.add_trauma(0.35)
	cam.kick(-dir * 14.0)
	Synth.play(self, "boom", -4.0, 1.5)

# ------------------------------------------------------------------------------------------------- input
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_mouse = Kit.mouse(self)
	elif e is InputEventMouseButton:
		_mouse = Kit.mouse(self)
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_try_grab(_mouse)
			else:
				_release()
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			fire_cannon(_mouse)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: spawn_ragdoll(_mouse, randf_range(-1.0, 1.0))
			KEY_2: _rain()
			KEY_3:
				for i in 5:
					spawn_crate(_mouse + Vector2(randf_range(-50, 50), randf_range(-50, 50)))
			KEY_4:
				for i in 6:
					spawn_ball(_mouse + Vector2(randf_range(-50, 50), randf_range(-50, 50)))
			KEY_E: explode(_mouse)
			KEY_G: _cycle_gravity()
			KEY_T:
				slowmo = not slowmo
				Engine.time_scale = 0.25 if slowmo else 1.0
			KEY_C: _clear()

func _rain() -> void:
	var tw := create_tween()
	for i in 8:
		tw.tween_callback(func(): spawn_ragdoll(Vector2(randf_range(120, 1160), 20), randf_range(-1.5, 1.5)))
		tw.tween_interval(0.18)

func _cycle_gravity() -> void:
	gravity_mode = (gravity_mode + 1) % 3
	match gravity_mode:
		0:
			gravity_area.gravity_direction = Vector2.DOWN
			gravity_area.gravity = 980.0
		1:
			gravity_area.gravity_direction = Vector2.DOWN
			gravity_area.gravity = 180.0
		2:
			gravity_area.gravity_direction = Vector2.UP
			gravity_area.gravity = 700.0
	for b in get_children():
		if b is RigidBody2D:
			(b as RigidBody2D).sleeping = false
	for rd in ragdolls:
		for p in rd.parts.values():
			(p as RigidBody2D).sleeping = false
	Synth.play(self, "zap")

func _clear() -> void:
	_release()
	for rd in ragdolls:
		if is_instance_valid(rd):
			rd.queue_free()
	ragdolls.clear()
	for b in props:
		if is_instance_valid(b):
			b.queue_free()
	props.clear()
	for n in get_children():
		if n is RigidBody2D:
			n.queue_free()

# ---------------------------------------------------------------------------------------------- grab
func _try_grab(at: Vector2) -> void:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = at
	q.collision_mask = 2
	q.collide_with_bodies = true
	var hits := get_world_2d().direct_space_state.intersect_point(q, 8)
	for h in hits:
		var b := h["collider"] as RigidBody2D
		if b == null:
			continue
		grab_body = b
		grab_local = b.to_local(at)
		b.sleeping = false
		grab_ragdoll = null
		grab_mass = b.mass
		if b is Ragdoll2D.Part:
			grab_ragdoll = (b as Ragdoll2D.Part).rd
			grab_ragdoll.grabbed = true
			grab_mass = grab_ragdoll.total_mass
		Synth.play(self, "tick", -2.0, 0.7)
		return

func _release() -> void:
	if grab_ragdoll and is_instance_valid(grab_ragdoll):
		grab_ragdoll.grabbed = false
	grab_body = null
	grab_ragdoll = null

func _physics_process(delta: float) -> void:
	_hit_cool = maxf(0.0, _hit_cool - delta)
	cannon_cooldown = maxf(0.0, cannon_cooldown - delta)
	cannon_recoil = maxf(0.0, cannon_recoil - delta * 6.0)
	paddle.rotation += 1.7 * delta
	if grab_body and is_instance_valid(grab_body):
		# THE GRAB: a spring + damper pulling the clicked point toward the mouse.
		# Scaled by the whole ragdoll's mass so you can lift it by one hand.
		var gp := grab_body.to_global(grab_local)
		var to := _mouse - gp
		var f := (to * 55.0 - grab_body.linear_velocity * 7.0) * grab_mass
		f = f.limit_length(grab_mass * 16000.0)
		grab_body.sleeping = false
		grab_body.apply_force(f, gp - grab_body.global_position)
	elif grab_body:
		_release()

func _process(delta: float) -> void:
	_clean_t += delta
	if _clean_t > 1.0:
		_clean_t = 0.0
		_cleanup()
	cannon_angle = (_mouse - CANNON).angle()
	var gm: String = ["normal gravity", "moon gravity", "FLIPPED gravity"][gravity_mode]
	hud.text = "%d ragdolls   %d props   %s%s" % [ragdolls.size(), props.size(), gm, "   SLOW-MO" if slowmo else ""]
	queue_redraw()

func _cleanup() -> void:
	for rd in ragdolls.duplicate():
		if not is_instance_valid(rd):
			ragdolls.erase(rd)
		elif not Rect2(-400, -800, 2080, 2000).has_point(rd.torso.global_position):
			rd.queue_free()
			ragdolls.erase(rd)
	for b in props.duplicate():
		if not is_instance_valid(b):
			props.erase(b)
		elif not Rect2(-400, -800, 2080, 2000).has_point(b.global_position):
			b.queue_free()
			props.erase(b)

func _draw() -> void:
	# cannon
	var o := CANNON
	var d := Vector2.from_angle(cannon_angle)
	var back := d * -cannon_recoil * 14.0
	draw_line(o + back, o + d * 62.0 + back, Color("#25103d"), 28.0)
	draw_line(o + back, o + d * 62.0 + back, Color("#6c7298"), 20.0)
	draw_circle(o, 26.0, Color("#25103d"))
	draw_circle(o, 21.0, Color("#444a6a"))
	draw_circle(o + Vector2(-5, -5), 6.0, Color(1, 1, 1, 0.3))
	# grab line
	if grab_body and is_instance_valid(grab_body):
		var gp := grab_body.to_global(grab_local)
		draw_line(gp, _mouse, Color("#ffd23f"), 3.0, true)
		draw_circle(gp, 6.0, Color("#ffd23f"))
		draw_arc(_mouse, 11.0, 0.0, TAU, 20, Color("#ffd23f"), 3.0)
	else:
		draw_arc(_mouse, 9.0, 0.0, TAU, 20, Color(1, 1, 1, 0.35), 2.0)

## For tests: small readout of what is happening.
func debug_state() -> Dictionary:
	var out := {"ragdolls": ragdolls.size(), "props": props.size(), "gravity_mode": gravity_mode}
	if ragdolls.size() > 0 and is_instance_valid(ragdolls[0]):
		var rd := ragdolls[0]
		out["r0_torso"] = rd.torso.global_position.round()
		out["r0_head_to_torso"] = rd.head.global_position.distance_to(rd.torso.global_position)
		out["r0_knee_f"] = snappedf((rd.parts["leg_f_l"] as RigidBody2D).rotation - (rd.parts["leg_f_u"] as RigidBody2D).rotation, 0.01)
		out["r0_elbow_f"] = snappedf((rd.parts["arm_f_l"] as RigidBody2D).rotation - (rd.parts["arm_f_u"] as RigidBody2D).rotation, 0.01)
	return out
