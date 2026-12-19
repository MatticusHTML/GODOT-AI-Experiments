extends Node2D
## GRAPPLE SWING. Shoot a rope at any solid surface, swing like a pendulum, reel in and out, let go and fly.
## The whole trick is a "rope constraint": the player is free to move, but may never be farther from the anchor
## than the rope length. Each frame: if too far, push back to the circle and delete the outward part of the velocity.
## What is left is pure pendulum motion. Letting go keeps that velocity, which is where the fun speed comes from.
##
## NEEDS: lib/blob.gd  lib/kit.gd  lib/shake_camera.gd  lib/synth.gd  lib/kin_input.gd  shaders/backdrop.gdshader
## REUSE: copy the inner class `Player` (rope code is in `_physics_process` and `_try_attach`).

var player: Player
var cam: ShakeCamera2D
var hud: Label
var rings: Array[Node2D] = []
var collected := 0
var start := Vector2(-300, 520)

func _ready() -> void:
	KinInput.setup()
	Kit.backdrop(self, 0, Color("#0c0630"), Color("#5a1a8c"), Color("#38e8ff"))
	_build_level()
	player = Player.new()
	player.position = start
	player.demo = self
	add_child(player)
	cam = ShakeCamera2D.new()
	cam.target = player
	cam.look_ahead = 200.0
	cam.follow_speed = 5.0
	cam.position = start
	cam.base_zoom = 0.7
	add_child(cam)
	hud = Kit.hud_label(self, Vector2(18, 14), 15)

func _build_level() -> void:
	var fill := Color("#241a5a")
	var edge := Color("#38e8ff")
	Kit.platform(self, Rect2(-600, 600, 800, 200), fill, edge)                    # start ground
	Kit.platform(self, Rect2(3300, 600, 700, 200), fill, edge)                    # end ground
	# ceiling blocks to hang from (the rope sticks to anything solid)
	var blocks := [[-100, 80, 300, 60], [500, 0, 260, 60], [1000, 120, 200, 60], [1500, -40, 300, 60], [2050, 60, 240, 60],
		[2550, -60, 300, 60], [3000, 100, 240, 60]]
	for b in blocks:
		Kit.platform(self, Rect2(b[0], b[1], b[2], b[3]), Color("#33206b"), Color("#ff5d8f"))
	# little platforms to land on mid-way
	for b in [[700, 520, 180], [1700, 560, 200], [2300, 500, 160]]:
		Kit.platform(self, Rect2(b[0], b[1], b[2], 30), fill, Color("#ffd23f"))
	# rings to fly through
	for p in [Vector2(300, 300), Vector2(700, 200), Vector2(1250, 300), Vector2(1800, 200), Vector2(2200, 160), Vector2(2800, 240), Vector2(3150, 360)]:
		var r := Ring.new()
		r.position = p
		add_child(r)
		rings.append(r)
	Kit.label(self, "aim at the red blocks and click", Vector2(-420, 430), 18, Color(1, 1, 1, 0.55))

func _process(_dt: float) -> void:
	for r in rings.duplicate():
		if is_instance_valid(r) and r.global_position.distance_to(player.global_position) < 48.0:
			rings.erase(r)
			collected += 1
			Synth.play(self, "pickup", -4.0, 0.8 + collected * 0.08)
			Kit.burst(self, r.global_position, Color("#ffd23f"), 16, 280.0, 0.5, 4.0, 0.0)
			Kit.ring(self, r.global_position, Color("#ffd23f"), 70.0, 0.35)
			r.queue_free()
	if player.global_position.y > 1100.0:
		player.global_position = start
		player.velocity = Vector2.ZERO
		player.detach()
	hud.text = "rings %d/7    speed %d    rope %s" % [collected, int(player.velocity.length()), ("%d px" % int(player.rope_len)) if player.attached else "-"]

func debug_state() -> Dictionary:
	return {"pos": player.global_position.round(), "vel": player.velocity.round(), "attached": player.attached, "rope": snappedf(player.rope_len, 1.0), "rings": collected}

class Ring extends Node2D:
	var t := 0.0
	func _process(dt: float) -> void:
		t += dt
		queue_redraw()
	func _draw() -> void:
		draw_arc(Vector2.ZERO, 34.0 + sin(t * 3.0) * 2.0, 0.0, TAU, 32, Color("#ffd23f"), 6.0, true)
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 24, Color(1, 0.85, 0.25, 0.3), 3.0, true)

# =====================================================================================================
class Player extends CharacterBody2D:
	# ---- the feel -------------------------------------------------------------------------------
	const RUN_SPEED := 300.0
	const GRAVITY := 1500.0
	const JUMP_SPEED := 620.0
	const ROPE_RANGE := 900.0
	const PUMP := 780.0            # sideways push while swinging
	const REEL_SPEED := 340.0
	const ROPE_MIN := 70.0
	const RELEASE_BOOST := 1.08    # tiny speed bonus when you let go: makes it feel great
	# ---------------------------------------------------------------------------------------------
	var demo
	var blob: Blob
	var attached := false
	var anchor := Vector2.ZERO
	var rope_len := 300.0
	var shoot_t := 1.0             # 0..1 rope flying out animation
	var hook_pos := Vector2.ZERO

	func _ready() -> void:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(26, 38)
		cs.shape = sh
		cs.position = Vector2(0, -19)
		add_child(cs)
		blob = Blob.new()
		blob.color = Color("#ff9a3d")
		blob.size = Vector2(34, 40)
		add_child(blob)
		floor_snap_length = 6.0

	func center() -> Vector2:
		return global_position + Vector2(0, -20)

	func detach() -> void:
		attached = false

	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_try_attach()
			else:
				if attached:
					velocity *= RELEASE_BOOST
					attached = false
					Synth.play(self, "whoosh", -8.0, 1.3)
					blob.punch(Vector2(-0.2, 0.3))

	func _try_attach() -> void:
		var from := center()
		var to := from + (Kit.mouse(self) - from).normalized() * ROPE_RANGE
		var q := PhysicsRayQueryParameters2D.create(from, to, 1)
		q.exclude = [get_rid()]
		var hit := get_world_2d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			Synth.play(self, "tick", -6.0, 0.6)
			shoot_t = 0.0
			hook_pos = to
			attached = false
			return
		anchor = hit["position"]
		hook_pos = anchor
		attached = true
		shoot_t = 0.0
		rope_len = maxf(ROPE_MIN, from.distance_to(anchor))
		Synth.play(self, "shoot", -6.0, 0.7)
		Kit.burst(get_parent(), anchor, Color("#ffd23f"), 8, 160.0, 0.3, 3.0, 0.0, 120.0, hit["normal"])
		demo.cam.add_trauma(0.12)

	func _physics_process(dt: float) -> void:
		shoot_t = minf(1.0, shoot_t + dt * 12.0)
		var dir := Input.get_axis("kin_left", "kin_right")
		var vert := Input.get_axis("kin_up", "kin_down")
		var on_floor := is_on_floor()
		if attached:
			var c := center()
			# reel
			rope_len = clampf(rope_len + vert * REEL_SPEED * dt, ROPE_MIN, ROPE_RANGE)
			# pump the swing sideways
			velocity.x += dir * PUMP * dt
			velocity.y += GRAVITY * dt
			# THE ROPE: if we are past the length, snap back to the circle and remove the outward velocity
			var to := c - anchor
			var dist := to.length()
			if dist > rope_len:
				var n := to / dist
				global_position -= n * (dist - rope_len)
				var out := velocity.dot(n)
				if out > 0.0:
					velocity -= n * out
			if on_floor and Input.is_action_just_pressed("kin_jump"):
				velocity.y = -JUMP_SPEED
		else:
			if on_floor:
				velocity.x = move_toward(velocity.x, dir * RUN_SPEED, 2400.0 * dt)
			elif dir != 0.0 and (absf(velocity.x) < RUN_SPEED * 1.2 or signf(dir) != signf(velocity.x)):
				velocity.x = move_toward(velocity.x, dir * RUN_SPEED, 900.0 * dt)   # air steering, but never slows a fast fling
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			if on_floor and Input.is_action_just_pressed("kin_jump"):
				velocity.y = -JUMP_SPEED
				blob.punch(Vector2(-0.3, 0.4))
				Synth.play(self, "jump", -6.0)
		var was_floor := on_floor
		move_and_slide()
		if is_on_floor() and not was_floor and absf(velocity.y) < 1.0:
			blob.punch(Vector2(0.3, -0.35))
		if absf(velocity.x) > 15.0:
			blob.look.x = signf(velocity.x)
		blob.look.y = clampf(velocity.y / 600.0, -1.0, 1.0)
		if attached:
			# lean the body into the swing
			blob.rotation = lerp_angle(blob.rotation, clampf(velocity.x / 900.0, -0.5, 0.5), Kit.smooth(8.0, dt))
		else:
			blob.rotation = lerp_angle(blob.rotation, 0.0, Kit.smooth(10.0, dt))
		blob.stretch = Vector2(-0.1, 0.12) * clampf(velocity.length() / 900.0, 0.0, 1.0)

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(0, -20)
		var tip := c.lerp(to_local(hook_pos), shoot_t)
		if attached or shoot_t < 1.0:
			var a := to_local(anchor) if attached else tip
			var slack := 0.0
			if attached:
				slack = maxf(0.0, rope_len - c.distance_to(a))
			var pts := PackedVector2Array()
			var steps := 16
			for i in steps + 1:
				var t := float(i) / steps
				var p := c.lerp(tip if shoot_t < 1.0 else a, t)
				p.y += sin(t * PI) * minf(slack, 120.0) * 0.7   # sag when the rope is loose
				pts.append(p)
			draw_polyline(pts, Color("#25103d"), 6.0, true)
			draw_polyline(pts, Color("#ffe9a8"), 3.0, true)
			draw_circle(tip if shoot_t < 1.0 else a, 7.0, Color("#25103d"))
			draw_circle(tip if shoot_t < 1.0 else a, 4.5, Color("#ffd23f"))
		# aim hint
		var m := to_local(Kit.mouse(self))
		draw_arc(m, 8.0, 0.0, TAU, 16, Color(1, 1, 1, 0.4), 2.0)
