extends Node2D
## ARCADE RACER. Top-down car with two handling models you can swap live (T):
##   ARCADE     sideways grip is huge, so the car snaps where you point it; the handbrake drops grip for drifts,
##              and some of the grip you lose is turned back into forward speed (carry speed through corners)
##   REALISTIC  grip fades as you slide (tires saturate), steering is slower, speed bleeds in a slide
## The trick of arcade feel: split velocity into "forward" and "sideways" parts, then fight the sideways part.
## Extras: skid marks, tire smoke, boost, a camera that zooms out with speed, a drift score.
##
## NEEDS: lib/kit.gd  lib/shake_camera.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader
## REUSE: copy the inner class `Car` (handling is in Car._physics_process).

const ARENA := Rect2(-1800, -1100, 3600, 2200)

var car: Car
var cam: ShakeCamera2D
var hud: Label
var skids: Skids
var drift_score := 0.0
var drift_combo := 0.0
var best_drift := 0.0
var _drift_time := 0.0

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 4, Color("#0e0b1f"), Color("#1d1038"), Color("#ff3d8b"))
	skids = Skids.new()
	skids.z_index = -1
	add_child(skids)
	_build_world()
	car = Car.new()
	car.demo = self
	car.position = Vector2(0, 700)
	car.heading = -PI / 2.0
	add_child(car)
	cam = ShakeCamera2D.new()
	cam.target = car
	cam.look_ahead = 260.0
	cam.follow_speed = 5.0
	cam.max_offset = Vector2(20, 14)
	add_child(cam)
	hud = Kit.hud_label(self, Vector2(18, 14), 17)

func _build_world() -> void:
	var fill := Color("#1c1440")
	var edge := Color("#ff3d8b")
	Kit.platform(self, Rect2(ARENA.position.x - 60, ARENA.position.y - 60, ARENA.size.x + 120, 60), fill, edge)
	Kit.platform(self, Rect2(ARENA.position.x - 60, ARENA.end.y, ARENA.size.x + 120, 60), fill, edge)
	Kit.platform(self, Rect2(ARENA.position.x - 60, ARENA.position.y, 60, ARENA.size.y), fill, edge)
	Kit.platform(self, Rect2(ARENA.end.x, ARENA.position.y, 60, ARENA.size.y), fill, edge)
	# island in the middle of the loop, and a few barriers
	Kit.platform(self, Rect2(-500, -250, 1000, 500), Color("#2a1a5e"), Color("#38e8ff"))
	for r in [Rect2(-1200, 100, 120, 400), Rect2(1000, -700, 400, 100), Rect2(900, 450, 100, 300)]:
		Kit.platform(self, r, Color("#2a1a5e"), Color("#ffd23f"))
	# a slalom of cones that fly when hit
	for i in 10:
		_cone(Vector2(-1500 + i * 150, -700 + (i % 2) * 120))
	for i in 24:
		_cone(Vector2(randf_range(-1700, 1700), randf_range(-1000, 1000)))

func _cone(pos: Vector2) -> void:
	for r in [Rect2(-520, -270, 1040, 540)]:
		if r.has_point(pos):
			return
	var c := Cone.new()
	c.position = pos
	add_child(c)

func drift_tick(dt: float, slip: float, speed: float) -> void:
	if slip > 150.0 and speed > 220.0:
		_drift_time += dt
		drift_combo = minf(8.0, 1.0 + _drift_time * 0.8)
		drift_score += slip * dt * 0.12 * drift_combo
	elif _drift_time > 0.0:
		if drift_score > 60.0:
			Kit.pop_text(self, "DRIFT +%d" % int(drift_score), car.global_position + Vector2(0, -50), Color("#ffd23f"), 26)
			best_drift = maxf(best_drift, drift_score)
			Synth.play(self, "pickup", -6.0)
		drift_score = 0.0
		drift_combo = 1.0
		_drift_time = 0.0

func _process(delta: float) -> void:
	var sp := car.velocity.length()
	var z := lerpf(1.4, 0.8, clampf(sp / 950.0, 0.0, 1.0))
	cam.base_zoom = lerpf(cam.base_zoom, z, Kit.smooth(2.5, delta))
	hud.text = "%d km/h    %s  [T to switch]\ndrift %d  x%.1f    best %d\nboost %s" % [int(sp * 0.25), "ARCADE" if car.arcade else "REALISTIC", int(drift_score), drift_combo, int(best_drift), "|".repeat(int(car.boost_energy * 20.0))]

func debug_state() -> Dictionary:
	return {"pos": car.global_position.round(), "speed": snappedf(car.velocity.length(), 1.0), "heading": snappedf(car.heading, 0.01), "slip": snappedf(car.slip, 1.0), "arcade": car.arcade}

# =====================================================================================================
class Skids extends Node2D:
	var segs: Array = []   # [a, b, life]
	func add(a: Vector2, b: Vector2) -> void:
		segs.append([a, b, 1.0])
		if segs.size() > 900:
			segs.pop_front()
	func _process(dt: float) -> void:
		for s in segs:
			s[2] -= dt * 0.08
		while segs.size() > 0 and segs[0][2] <= 0.0:
			segs.pop_front()
		queue_redraw()
	func _draw() -> void:
		for s in segs:
			draw_line(s[0], s[1], Color(0, 0, 0, 0.55 * s[2]), 7.0)

class Cone extends RigidBody2D:
	func _ready() -> void:
		gravity_scale = 0.0
		linear_damp = 1.6
		angular_damp = 2.5
		mass = 0.5
		collision_layer = 2
		collision_mask = 3
		var cs := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 12.0
		cs.shape = sh
		add_child(cs)
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.4
		physics_material_override = pm
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 14.0, Color("#25103d"))
		draw_circle(Vector2.ZERO, 12.0, Color("#ff8a3d"))
		draw_circle(Vector2.ZERO, 7.0, Color.WHITE)
		draw_circle(Vector2.ZERO, 3.5, Color("#ff8a3d"))

class Car extends CharacterBody2D:
	# ---- the feel -------------------------------------------------------------------------------
	const ENGINE := 1100.0
	const MAX_SPEED := 760.0
	const BOOST_MAX := 1050.0
	const BRAKE := 1700.0
	const REVERSE_MAX := 260.0
	const ROLL_DRAG := 260.0
	const TURN_RATE := 2.9          # radians per second at full steering
	const GRIP_ARCADE := 3600.0     # how hard sideways speed is killed (px/s^2)
	const GRIP_HANDBRAKE := 360.0
	const GRIP_REAL := 1500.0
	const SLIP_RECOVERY := 0.55     # arcade: share of killed sideways speed turned into forward speed
	# ---------------------------------------------------------------------------------------------
	var demo
	var heading := 0.0
	var arcade := true
	var slip := 0.0
	var boost_energy := 1.0
	var boosting := false
	var braking := false
	var _last_pos := Vector2.ZERO
	var _smoke_t := 0.0
	var _boost_t := 0.0
	var _skid_on := false
	var _prev_l := Vector2.ZERO
	var _prev_r := Vector2.ZERO

	func _ready() -> void:
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(46, 24)
		cs.shape = sh
		add_child(cs)
		collision_mask = 3
		z_index = 2

	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_T:
			arcade = not arcade
			Synth.play(self, "tick")

	func _physics_process(dt: float) -> void:
		var fwd := Vector2.from_angle(heading)
		var right := fwd.rotated(PI * 0.5)
		var vf := velocity.dot(fwd)
		var vl := velocity.dot(right)
		var gas := Input.get_action_strength("kin_up")
		var brake := Input.get_action_strength("kin_down")
		var steer := Input.get_axis("kin_left", "kin_right")
		var hand := Input.is_action_pressed("kin_jump")
		braking = false
		# --- boost
		boosting = Input.is_action_pressed("kin_dash") and boost_energy > 0.02 and gas > 0.0
		if boosting:
			boost_energy = maxf(0.0, boost_energy - dt * 0.5)
		else:
			boost_energy = minf(1.0, boost_energy + dt * 0.12)
		var top := BOOST_MAX if boosting else MAX_SPEED
		# --- engine and brakes along the car's forward axis
		if gas > 0.0:
			var push := ENGINE * (2.6 if boosting else 1.0) * gas * clampf(1.0 - vf / top, 0.0, 1.0)
			vf += push * dt
		if brake > 0.0:
			if vf > 20.0:
				vf = maxf(0.0, vf - BRAKE * brake * dt)
				braking = true
			else:
				vf = maxf(-REVERSE_MAX, vf - ENGINE * 0.6 * brake * dt)
		if gas == 0.0 and brake == 0.0:
			vf = move_toward(vf, 0.0, ROLL_DRAG * dt)
		if vf > top:
			vf = move_toward(vf, top, 900.0 * dt)
		velocity = fwd * vf + right * vl     # keep the engine/brake result before we rotate the car
		# --- steering (needs speed to work, flips in reverse)
		var speed_gate := clampf(absf(vf) / 160.0, 0.0, 1.0)
		var turn := TURN_RATE * steer * speed_gate * (1.0 if vf >= -5.0 else -1.0)
		if arcade:
			turn *= 1.0 + (0.35 if hand else 0.0)
			turn *= lerpf(1.0, 0.7, clampf(vf / MAX_SPEED, 0.0, 1.0))   # a bit calmer at top speed
		else:
			turn *= lerpf(1.0, 0.45, clampf(vf / MAX_SPEED, 0.0, 1.0))
		heading += turn * dt
		# --- sideways grip, measured in the NEW heading, so a turn creates slip we then fight
		fwd = Vector2.from_angle(heading)
		right = fwd.rotated(PI * 0.5)
		vf = velocity.dot(fwd)
		vl = velocity.dot(right)
		var grip := GRIP_ARCADE if arcade else GRIP_REAL * (1.0 - 0.55 * clampf(absf(vl) / 380.0, 0.0, 1.0))
		if hand:
			grip = GRIP_HANDBRAKE if arcade else GRIP_REAL * 0.18
		var before := absf(vl)
		vl = move_toward(vl, 0.0, grip * dt)
		if arcade and not hand:
			vf += signf(vf if vf != 0.0 else 1.0) * (before - absf(vl)) * SLIP_RECOVERY
		slip = absf(vl)
		velocity = fwd * vf + right * vl
		# --- move; bounce off things
		var col := move_and_collide(velocity * dt)
		if col:
			var n := col.get_normal()
			var impact := absf(velocity.dot(n))
			velocity = velocity.bounce(n) * 0.45
			var other := col.get_collider()
			if other is RigidBody2D:
				(other as RigidBody2D).apply_central_impulse(-n * impact * 0.5 + fwd * 40.0)
				velocity *= 1.25
			if impact > 120.0:
				demo.cam.add_trauma(clampf(impact / 900.0, 0.1, 0.6))
				Synth.play(self, "thud" if not other is RigidBody2D else "hit", -6.0, 1.0)
				Kit.burst(get_parent(), col.get_position(), Color("#ffe9a8"), 8, 220.0, 0.3, 3.0, 0.0, 120.0, n)
			move_and_collide(velocity * dt * 0.5)
		rotation = heading
		# --- effects
		var sp := velocity.length()
		demo.drift_tick(dt, slip, sp)
		var drifting := slip > 170.0 and sp > 160.0
		var rl := global_position + (fwd * -16.0 + right * -10.0)
		var rr := global_position + (fwd * -16.0 + right * 10.0)
		if drifting:
			if _skid_on:
				demo.skids.add(_prev_l, rl)
				demo.skids.add(_prev_r, rr)
			_skid_on = true
			_smoke_t -= dt
			if _smoke_t <= 0.0:
				_smoke_t = 0.04
				Kit.burst(get_parent(), (rl + rr) * 0.5, Color(0.85, 0.85, 0.95, 0.5), 2, 50.0, 0.7, 6.0, 0.0, 180.0)
		else:
			_skid_on = false
		_prev_l = rl
		_prev_r = rr
		if boosting:
			_boost_t -= dt
			if _boost_t <= 0.0:
				_boost_t = 0.035
				Kit.burst(get_parent(), global_position - fwd * 26.0, Color("#ffb347"), 3, 260.0, 0.25, 5.0, 0.0, 12.0, -fwd)
			demo.cam.add_trauma(0.01)

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var out := Color("#1a0d33")
		# tires
		for p in [Vector2(14, -14), Vector2(14, 14), Vector2(-14, -14), Vector2(-14, 14)]:
			draw_rect(Rect2(p + Vector2(-8, -3.5), Vector2(16, 7)), Color("#14101f"))
		# body
		draw_rect(Rect2(-24, -13, 48, 26), out)
		draw_rect(Rect2(-22, -11, 44, 22), Color("#ff3d8b"))
		draw_rect(Rect2(-2, -9, 14, 18), Color("#2a1a5e"))     # windshield
		draw_rect(Rect2(-14, -9, 10, 18), Color("#ff6aa8"))    # roof
		draw_rect(Rect2(-22, -11, 44, 3), Color(1, 1, 1, 0.25))
		# lights
		draw_circle(Vector2(24, -8), 5.0, Color(1, 0.95, 0.7, 0.5))
		draw_circle(Vector2(24, 8), 5.0, Color(1, 0.95, 0.7, 0.5))
		draw_rect(Rect2(-24, -10, 3, 5), Color("#ff2020") if braking else Color("#7a1030"))
		draw_rect(Rect2(-24, 5, 3, 5), Color("#ff2020") if braking else Color("#7a1030"))
		if braking:
			draw_circle(Vector2(-26, 0), 10.0, Color(1, 0.1, 0.1, 0.3))
		if boosting:
			draw_polygon(PackedVector2Array([Vector2(-24, -6), Vector2(-24 - 30 - randf() * 16, 0), Vector2(-24, 6)]), PackedColorArray([Color("#ffd23f"), Color("#ff8a3d"), Color("#ffd23f")]))
