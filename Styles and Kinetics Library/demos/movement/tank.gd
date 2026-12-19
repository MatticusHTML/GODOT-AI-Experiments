extends Node2D
## TANK CONTROLS. The hull turns slowly and drives like a vehicle (forward/back plus rotate), the turret
## aims on its own at the mouse with a limited turn speed, so you can drive one way and shoot another.
## Weight comes from: slow acceleration, hull that rotates in place, turret lag, big recoil, and tracks in the dirt.
##
## NEEDS: lib/kit.gd  lib/shake_camera.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader
## REUSE: copy the inner class `Tank`. Hull and turret are drawn by code, swap in sprites if you like.

const ARENA := Rect2(-1300, -800, 2600, 1600)

var tank: Tank
var cam: ShakeCamera2D
var hud: Label
var tracks: Tracks
var shells: Array = []   # [pos, vel, life]
var targets_down := 0
var _targets := 0

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 3, Color("#3a2f22"), Color("#5a4630"), Color("#8a6f4a"))
	tracks = Tracks.new()
	tracks.z_index = -1
	add_child(tracks)
	var fill := Color("#4a3a28")
	var edge := Color("#a88a5a")
	Kit.platform(self, Rect2(ARENA.position.x - 60, ARENA.position.y - 60, ARENA.size.x + 120, 60), fill, edge)
	Kit.platform(self, Rect2(ARENA.position.x - 60, ARENA.end.y, ARENA.size.x + 120, 60), fill, edge)
	Kit.platform(self, Rect2(ARENA.position.x - 60, ARENA.position.y, 60, ARENA.size.y), fill, edge)
	Kit.platform(self, Rect2(ARENA.end.x, ARENA.position.y, 60, ARENA.size.y), fill, edge)
	for r in [Rect2(-500, -200, 140, 400), Rect2(300, -450, 400, 120), Rect2(350, 250, 300, 140)]:
		Kit.platform(self, r, Color("#5b4a35"), Color("#c9a96a"))
	# crates and barrels to shove and blow up
	for i in 26:
		var c := Crate.new()
		c.position = Vector2(randf_range(-1100, 1100), randf_range(-650, 650))
		c.barrel = randf() < 0.45
		add_child(c)
		_targets += 1
	tank = Tank.new()
	tank.demo = self
	tank.position = Vector2(-900, 0)
	add_child(tank)
	cam = ShakeCamera2D.new()
	cam.target = tank
	cam.follow_speed = 5.0
	cam.base_zoom = 0.9
	cam.position = tank.position
	add_child(cam)
	hud = Kit.hud_label(self, Vector2(18, 14), 16)

func fire_shell(pos: Vector2, dir: Vector2) -> void:
	shells.append([pos, dir * 1300.0, 1.2])

func _process(delta: float) -> void:
	cam.follow_offset = (Kit.mouse(self) - tank.global_position) * 0.12
	hud.text = "targets down %d    speed %d" % [targets_down, int(tank.velocity.length())]
	for i in range(shells.size() - 1, -1, -1):
		var s: Array = shells[i]
		var q := PhysicsRayQueryParameters2D.create(s[0], s[0] + s[1] * delta, 3)
		q.exclude = [tank.get_rid()]
		var hit := get_world_2d().direct_space_state.intersect_ray(q)
		s[0] += s[1] * delta
		s[2] -= delta
		if not hit.is_empty():
			var col: Object = hit["collider"]
			explode(hit["position"], 130.0, 1400.0)
			if col is Crate:
				(col as Crate).blow_up()
			shells.remove_at(i)
		elif s[2] <= 0.0:
			shells.remove_at(i)
	queue_redraw()

func explode(at: Vector2, radius: float, power: float) -> void:
	Kit.burst(self, at, Color("#ffb347"), 26, 380.0, 0.5, 6.0, 0.0)
	Kit.burst(self, at, Color("#3a2f22"), 14, 160.0, 0.9, 9.0, 0.0)
	Kit.ring(self, at, Color("#ffe9a8"), radius, 0.25, 6.0)
	Synth.play(self, "boom", -4.0, 1.3)
	tank.cam_shake(clampf(1.0 - at.distance_to(tank.global_position) / 900.0, 0.15, 0.9))
	for n in get_children():
		if n is Crate:
			var d: Vector2 = (n as Crate).global_position - at
			if d.length() < radius:
				(n as Crate).apply_central_impulse(d.normalized() * power * (1.0 - d.length() / radius))

func crate_destroyed() -> void:
	targets_down += 1

func _draw() -> void:
	for s in shells:
		var v: Vector2 = (s[1] as Vector2).normalized()
		draw_line(s[0] - v * 30.0, s[0], Color("#ffd23f"), 6.0, true)
		draw_circle(s[0], 6.0, Color.WHITE)

func debug_state() -> Dictionary:
	return {"pos": tank.global_position.round(), "hull": snappedf(tank.hull_angle, 0.01), "turret": snappedf(tank.turret_angle, 0.01), "speed": snappedf(tank.velocity.length(), 1.0), "shells": shells.size(), "down": targets_down}

# =====================================================================================================
class Tracks extends Node2D:
	var segs: Array = []   # [a, b, life]
	func add(a: Vector2, b: Vector2) -> void:
		segs.append([a, b, 1.0])
		if segs.size() > 1200:
			segs.pop_front()
	func _process(dt: float) -> void:
		for s in segs:
			s[2] -= dt * 0.05
		while segs.size() > 0 and segs[0][2] <= 0.0:
			segs.pop_front()
		queue_redraw()
	func _draw() -> void:
		for s in segs:
			draw_line(s[0], s[1], Color(0.12, 0.08, 0.04, 0.5 * s[2]), 6.0)

class Crate extends RigidBody2D:
	var barrel := false
	var hp := 2
	func _ready() -> void:
		gravity_scale = 0.0
		linear_damp = 4.0
		angular_damp = 4.0
		mass = 2.0
		collision_layer = 2
		collision_mask = 3
		var cs := CollisionShape2D.new()
		if barrel:
			var c := CircleShape2D.new()
			c.radius = 22.0
			cs.shape = c
		else:
			var r := RectangleShape2D.new()
			r.size = Vector2(44, 44)
			cs.shape = r
		add_child(cs)
		rotation = randf() * TAU
	func blow_up() -> void:
		hp -= 1
		if hp > 0:
			Synth.play(self, "hit", -8.0)
			return
		Kit.burst(get_parent(), global_position, Color("#c9a96a") if not barrel else Color("#ff5d3d"), 20, 300.0, 0.6, 5.0, 0.0)
		get_parent().crate_destroyed()
		if barrel:
			get_parent().explode(global_position, 220.0, 2600.0)
		queue_free()
	func _draw() -> void:
		if barrel:
			draw_circle(Vector2.ZERO, 24.0, Color("#25103d"))
			draw_circle(Vector2.ZERO, 22.0, Color("#d8452a"))
			draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 20, Color("#ffd23f"), 3.0)
			draw_circle(Vector2.ZERO, 5.0, Color("#ffd23f"))
		else:
			draw_rect(Rect2(-24, -24, 48, 48), Color("#25103d"))
			draw_rect(Rect2(-21, -21, 42, 42), Color("#b88a4a"))
			draw_line(Vector2(-21, -21), Vector2(21, 21), Color("#7a5a2a"), 4.0)
			draw_line(Vector2(21, -21), Vector2(-21, 21), Color("#7a5a2a"), 4.0)
			draw_rect(Rect2(-21, -21, 42, 42), Color("#7a5a2a"), false, 3.0)

class Tank extends CharacterBody2D:
	# ---- the feel -------------------------------------------------------------------------------
	const MAX_SPEED := 230.0
	const REVERSE_SPEED := 130.0
	const ACCEL := 420.0
	const BRAKE_DECEL := 900.0
	const HULL_TURN := 1.55          # rad/s, hull rotation
	const HULL_TURN_MOVING := 1.1    # turns slower while driving fast
	const TURRET_TURN := 3.6         # rad/s, the turret lags the mouse a little
	const RELOAD := 0.7
	const RECOIL := 5.0
	# ---------------------------------------------------------------------------------------------
	var demo
	var hull_angle := 0.0
	var turret_angle := 0.0
	var reload := 0.0
	var recoil := 0.0
	var _track_acc := 0.0
	var _speed := 0.0

	func _ready() -> void:
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(68, 46)
		cs.shape = sh
		add_child(cs)
		collision_mask = 3

	func cam_shake(a: float) -> void:
		demo.cam.add_trauma(a)

	func _physics_process(dt: float) -> void:
		var drive := Input.get_axis("kin_down", "kin_up")     # +1 forward
		var turn := Input.get_axis("kin_left", "kin_right")
		# --- hull: rotation first, slower when moving fast
		var turn_rate := lerpf(HULL_TURN, HULL_TURN_MOVING, clampf(absf(_speed) / MAX_SPEED, 0.0, 1.0))
		hull_angle += turn * turn_rate * dt * (1.0 if _speed >= -5.0 else -1.0 if drive != 0.0 else 1.0)
		# --- speed along the hull
		var target := drive * (MAX_SPEED if drive > 0.0 else REVERSE_SPEED)
		if drive != 0.0 and signf(drive) == signf(_speed) or _speed == 0.0:
			_speed = move_toward(_speed, target, ACCEL * dt)
		else:
			_speed = move_toward(_speed, target, BRAKE_DECEL * dt)
		velocity = Vector2.from_angle(hull_angle) * _speed
		var col := move_and_collide(velocity * dt)
		if col:
			var other := col.get_collider()
			if other is RigidBody2D:
				(other as RigidBody2D).apply_central_impulse(-col.get_normal() * absf(_speed) * 3.0)
				_speed *= 0.6
			else:
				_speed *= 0.2
		# --- turret chases the mouse at a limited speed
		var want := (Kit.mouse(self) - global_position).angle()
		turret_angle = rotate_toward(turret_angle, want, TURRET_TURN * dt)
		reload = maxf(0.0, reload - dt)
		recoil = maxf(0.0, recoil - dt * 8.0)
		if Input.is_action_pressed("kin_fire") and reload <= 0.0:
			reload = RELOAD
			recoil = 1.0
			var dir := Vector2.from_angle(turret_angle)
			var muzzle := global_position + dir * 64.0
			demo.fire_shell(muzzle, dir)
			Kit.burst(get_parent(), muzzle, Color("#ffd23f"), 10, 300.0, 0.25, 5.0, 0.0, 30.0, dir)
			Kit.burst(get_parent(), muzzle, Color(0.3, 0.25, 0.2, 0.6), 6, 100.0, 0.8, 9.0, 0.0, 60.0, dir)
			demo.cam.add_trauma(0.4)
			demo.cam.kick(-dir * 18.0)
			global_position -= dir * RECOIL * 2.0
			Synth.play(self, "boom", -2.0, 1.1)
		# --- tracks in the dirt
		_track_acc += absf(_speed) * dt + absf(turn) * 40.0 * dt
		if _track_acc > 10.0:
			_track_acc = 0.0
			var f := Vector2.from_angle(hull_angle)
			var r := f.rotated(PI * 0.5)
			for side in [-1.0, 1.0]:
				var p: Vector2 = global_position + r * side * 20.0 - f * 8.0
				demo.tracks.add(p, p - f * 12.0)
		rotation = 0.0

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var out := Color("#1a1209")
		var f := Vector2.from_angle(hull_angle)
		draw_set_transform(Vector2.ZERO, hull_angle, Vector2.ONE)
		# tracks
		for side in [-1.0, 1.0]:
			draw_rect(Rect2(-36, side * 21 - 8, 72, 16), out)
			draw_rect(Rect2(-34, side * 21 - 6, 68, 12), Color("#3a342c"))
			var off := fmod(_speed * 0.05 * Engine.get_frames_drawn() * 0.016, 8.0)
			for i in 9:
				draw_line(Vector2(-34 + i * 8 + fposmod(off, 8.0), side * 21 - 6), Vector2(-34 + i * 8 + fposmod(off, 8.0), side * 21 + 6), Color("#6a6254"), 2.0)
		# hull
		draw_rect(Rect2(-33, -19, 66, 38), out)
		draw_rect(Rect2(-30, -16, 60, 32), Color("#5e8f4a"))
		draw_rect(Rect2(-30, -16, 60, 7), Color("#78ad62"))
		draw_rect(Rect2(-30, 4, 60, 12), Color("#4a7439"))
		draw_set_transform(Vector2.ZERO, turret_angle, Vector2.ONE)
		# barrel (slides back on recoil)
		var back := recoil * 10.0
		draw_rect(Rect2(10 - back, -5, 46, 10), out)
		draw_rect(Rect2(12 - back, -3, 42, 6), Color("#8a9a7a"))
		draw_rect(Rect2(52 - back, -6, 7, 12), out)
		# turret
		draw_circle(Vector2.ZERO, 21.0, out)
		draw_circle(Vector2.ZERO, 18.0, Color("#6fa05a"))
		draw_circle(Vector2(-4, -4), 6.0, Color(1, 1, 1, 0.2))
		draw_circle(Vector2(-6, 0), 5.0, Color("#4a7439"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
