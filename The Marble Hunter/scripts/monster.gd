class_name Monster
extends Node3D
## The giant eyeless toddler. Its body is built from simple shapes in code, and the
## walking, reaching, grabbing and laughing are all animated by script.
## The monster is not a physics body: it is a ghost that smashes what it touches.

enum State { INTRO, HUNT, WINDUP, SLAM, LIFT, CRUSH, LAUGH, RECOVER, IDLE }

# --- Tuning: change these to make the game easier or harder ---
const START_SPEED := 6.0          # walking speed at the start (player top speed is 11.5)
const MAX_SPEED := 10.0           # it slowly speeds up to this
const SPEED_GAIN_PER_SEC := 0.04
const TURN_RATE := 2.0            # radians per second (how fast it can turn to follow you)
const REACH_RANGE := 8.8          # how close before it swings its hand
const WINDUP_TIME := 0.62         # warning time before the hand comes down
const CATCH_RADIUS := 2.3         # how close to the hand's landing spot you must be to get caught
const ARM_REACH := 7.6            # farthest the hand can land from its shoulder (flat distance)
const STRIDE := 3.8
const BOUND := 56.0

signal seized(marble: Marble)
signal crushed(marble: Marble)

var game: Game
var state := State.INTRO
var state_t := 0.0
var target: Marble
var held: Marble
var heading := 0.0
var speed_now := 0.0
var phase := 0.0
var run_time := 0.0

var body: Node3D
var head: Node3D
var mouth: MeshInstance3D
var legs: Array[Node3D] = []
var feet: Array[Node3D] = []
var upper: Array[MeshInstance3D] = []
var fore: Array[MeshInstance3D] = []
var elbows: Array[MeshInstance3D] = []
var hands: Array[MeshInstance3D] = []
var hand_w: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var hand_goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var hand_speed: Array[float] = [40.0, 40.0]

var _shoulders: Array[Vector3] = [Vector3(-2.2, 4.0, 0.0), Vector3(2.2, 4.0, 0.0)]
var _prev_cos := 1.0
var _retarget := 0.0
var _smash_t := 0.0
var _mouth_open := 0.0
var _mouth_goal := 0.0
var _lean := 0.0
var _lean_goal := 0.0
var _head_x := 0.0
var _head_x_goal := 0.0
var _slam_world := Vector3.ZERO
var _did_sound := false
var _cracked := false


func _ready() -> void:
	_build()
	heading = rotation.y
	_set_state(State.INTRO)
	_snap_hands()


func _skin(color: Color, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.emission_enabled = true
	m.emission = color * 0.35
	m.emission_energy_multiplier = 0.5
	return m


func _blob(parent: Node3D, pos: Vector3, scl: Vector3, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 32
	s.rings = 16
	m.mesh = s
	m.material_override = material
	m.position = pos
	m.scale = scl
	parent.add_child(m)
	return m


func _limb(parent: Node3D, radius: float, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius * 0.9
	c.height = 1.0
	c.radial_segments = 16
	m.mesh = c
	m.material_override = material
	parent.add_child(m)
	return m


func _build() -> void:
	var skin := _skin(Color(0.86, 0.72, 0.66))
	var skin_dark := _skin(Color(0.7, 0.55, 0.5))
	var diaper := _skin(Color(0.88, 0.87, 0.8), 0.9)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.02, 0.0, 0.0)
	black.roughness = 0.4
	var hair := StandardMaterial3D.new()
	hair.albedo_color = Color(0.08, 0.05, 0.04)

	# Legs hang from the root so leaning the body does not lift the feet.
	for s: float in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(s * 1.15, 3.0, 0.0)
		add_child(hip)
		var thigh := _limb(hip, 0.85, skin)
		thigh.scale = Vector3(1.0, 2.6, 1.0)
		thigh.position = Vector3(0.0, -1.3, 0.0)
		var foot := _blob(hip, Vector3(0.0, -2.5, -0.45), Vector3(1.0, 0.5, 1.5), skin)
		legs.append(hip)
		feet.append(foot)

	body = Node3D.new()
	body.position = Vector3(0.0, 3.2, 0.0)
	add_child(body)
	_blob(body, Vector3(0.0, 0.1, 0.0), Vector3(2.5, 1.7, 2.2), diaper)
	_blob(body, Vector3(0.0, 2.4, 0.0), Vector3(2.3, 2.6, 2.0), skin)

	head = Node3D.new()
	head.position = Vector3(0.0, 4.8, 0.0)
	body.add_child(head)
	_blob(head, Vector3(0.0, 1.3, 0.0), Vector3(2.0, 1.9, 1.9), skin)       # smooth head, no eyes
	_blob(head, Vector3(0.0, 1.0, -1.86), Vector3(0.28, 0.26, 0.3), skin_dark)  # little nose
	_blob(head, Vector3(-1.95, 1.2, 0.0), Vector3(0.3, 0.5, 0.4), skin)      # ears
	_blob(head, Vector3(1.95, 1.2, 0.0), Vector3(0.3, 0.5, 0.4), skin)
	for hx in [-0.5, 0.0, 0.55]:
		var tuft := _blob(head, Vector3(hx, 3.1, -0.2), Vector3(0.16, 0.55, 0.16), hair)
		tuft.rotation = Vector3(0.0, 0.0, hx * -0.9)
	mouth = _blob(head, Vector3(0.0, 0.35, -1.62), Vector3(0.9, 0.1, 0.3), black)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.75, 0.6, 0.7)
	glow.light_energy = 1.1
	glow.omni_range = 20.0
	glow.position = Vector3(0.0, 1.5, -3.0)
	head.add_child(glow)

	# Arms: two bendy segments each, solved every frame (see _solve_arm).
	for i in 2:
		var sh := _blob(body, _shoulders[i], Vector3(0.95, 0.95, 0.95), skin)
		sh.name = "Shoulder%d" % i
		upper.append(_limb(body, 0.62, skin))
		fore.append(_limb(body, 0.58, skin))
		elbows.append(_blob(body, Vector3.ZERO, Vector3(0.68, 0.68, 0.68), skin))
		var hand := _blob(body, Vector3.ZERO, Vector3(1.0, 0.85, 1.15), skin)
		for f in 3:
			_blob(hand, Vector3((f - 1) * 0.55, -0.15, -0.8), Vector3(0.3, 0.3, 0.45), skin)
		hands.append(hand)


func _set_state(s: State) -> void:
	state = s
	state_t = 0.0
	_did_sound = false


func _snap_hands() -> void:
	for i in 2:
		hand_goal[i] = _idle_goal(i)
		hand_w[i] = hand_goal[i]


# -------------------------------------------------------------------------
# Main loop
# -------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if game == null:
		return
	state_t += delta
	run_time += delta
	match state:
		State.INTRO:
			_do_intro(delta)
		State.HUNT:
			_do_hunt(delta)
		State.WINDUP:
			_do_windup(delta)
		State.SLAM:
			_do_slam(delta)
		State.LIFT:
			_do_lift(delta)
		State.CRUSH:
			_do_crush(delta)
		State.LAUGH:
			_do_laugh(delta)
		State.RECOVER:
			_do_recover(delta)
		State.IDLE:
			speed_now = move_toward(speed_now, 0.0, 10.0 * delta)
	_animate(delta)


func chase_speed() -> float:
	return minf(START_SPEED + run_time * SPEED_GAIN_PER_SEC, MAX_SPEED)


func _turn_rate() -> float:
	return minf(TURN_RATE + run_time * 0.004, 2.6)


func _forward() -> Vector3:
	return -global_transform.basis.z


func _move_forward(delta: float, v: float) -> void:
	var p := global_position + _forward() * v * delta
	p.x = clampf(p.x, -BOUND, BOUND)
	p.z = clampf(p.z, -BOUND, BOUND)
	global_position = p


func _pick_target(delta: float) -> void:
	_retarget -= delta
	if target != null and (not is_instance_valid(target) or not target.alive):
		target = null
	if _retarget > 0.0 and target != null:
		return
	_retarget = 0.4
	var best: Marble = null
	var best_d := 1.0e9
	for m in game.alive_marbles():
		var d := global_position.distance_to(m.global_position)
		if m == target:
			d -= 7.0     # stick with the current target a little
		if d < best_d:
			best_d = d
			best = m
	target = best


func _face(delta: float, rate: float) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	var to := target.global_position - global_position
	to.y = 0.0
	var want := atan2(-to.x, -to.z)
	var diff := angle_difference(heading, want)
	heading += clampf(diff, -rate * delta, rate * delta)
	rotation.y = heading
	return diff


func _do_intro(delta: float) -> void:
	_mouth_goal = 0.8 if state_t < 2.2 else 0.0
	_head_x_goal = 0.45 if state_t < 2.2 else 0.0
	if not _did_sound and state_t > 0.3:
		_did_sound = true
		Sound.play_at("wail", head.global_position, 6.0, 1.0, 80.0)
		game.cam.add_shake(0.25)
	if state_t > 3.2:
		_set_state(State.HUNT)


func _do_hunt(delta: float) -> void:
	_pick_target(delta)
	if target == null:
		_set_state(State.IDLE)
		return
	var diff := _face(delta, _turn_rate())
	var v := chase_speed() * clampf(1.0 - absf(diff) / 1.5, 0.3, 1.0)
	speed_now = move_toward(speed_now, v, 10.0 * delta)
	_move_forward(delta, speed_now)
	_step_anim(delta)
	_body_smash(delta)
	_mouth_goal = 0.0
	_lean_goal = -0.1
	_head_x_goal = 0.0
	var to := target.global_position - global_position
	to.y = 0.0
	if to.length() < REACH_RANGE and absf(diff) < 0.6 and state_t > 0.5:
		_set_state(State.WINDUP)


func _do_windup(delta: float) -> void:
	_face(delta, 3.5)
	speed_now = move_toward(speed_now, 0.0, 22.0 * delta)
	_move_forward(delta, speed_now)
	_step_anim(delta)
	if not _did_sound:
		_did_sound = true
		Sound.play_at("swat", global_position + Vector3(0, 8, 0), 3.0, 0.8, 60.0)
	hand_goal[1] = body.to_global(Vector3(2.6, 7.6, -1.2))
	hand_speed[1] = 26.0
	_lean_goal = 0.22
	_head_x_goal = 0.3
	_mouth_goal = 0.35
	if state_t >= WINDUP_TIME:
		_begin_slam()


func _begin_slam() -> void:
	_set_state(State.SLAM)
	var predicted := global_position
	if target != null and is_instance_valid(target):
		predicted = target.global_position + target.linear_velocity * 0.22
	var sh_w := body.to_global(_shoulders[1])
	var flat := Vector2(predicted.x - sh_w.x, predicted.z - sh_w.z)
	if flat.length() > ARM_REACH:
		flat = flat.normalized() * ARM_REACH
	_slam_world = Vector3(sh_w.x + flat.x, 0.6, sh_w.z + flat.y)
	hand_goal[1] = _slam_world
	hand_speed[1] = 85.0
	_lean_goal = -0.35
	_head_x_goal = -0.1


func _do_slam(delta: float) -> void:
	speed_now = move_toward(speed_now, 0.0, 30.0 * delta)
	if hands[1].global_position.distance_to(_slam_world) < 0.7 or state_t > 0.45:
		_impact()


func _impact() -> void:
	var hp := hands[1].global_position
	hp.y = 0.5
	game.smash(hp, 4.6, 14.0, false)
	game.spawn_dust(hp)
	game.knock_marbles(hp, 7.0, 7.0)
	var d := hp.distance_to(game.cam.global_position)
	game.cam.add_shake(clampf(1.2 - d / 40.0, 0.2, 0.9))
	Sound.play_at("stomp", hp, 4.0, 0.75, 60.0)
	var best: Marble = null
	var bd := CATCH_RADIUS
	for m in game.alive_marbles():
		var dd := Vector2(m.global_position.x - hp.x, m.global_position.z - hp.z).length()
		if dd < bd and m.global_position.y < 3.0:
			bd = dd
			best = m
	if best != null:
		held = best
		held.seize(hands[1])
		seized.emit(held)
		_set_state(State.LIFT)
		hand_speed[1] = 14.0
		_mouth_goal = 0.5
	else:
		_set_state(State.RECOVER)


func _do_lift(delta: float) -> void:
	speed_now = 0.0
	hand_goal[1] = head.to_global(Vector3(0.0, 0.5, -2.7))
	hand_speed[1] = 14.0
	_lean_goal = 0.1
	_head_x_goal = -0.15
	_mouth_goal = 0.55
	if hands[1].global_position.distance_to(hand_goal[1]) < 0.5 or state_t > 1.6:
		_set_state(State.CRUSH)


func _do_crush(delta: float) -> void:
	speed_now = 0.0
	var jitter := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.12
	hand_goal[1] = head.to_global(Vector3(0.0, 0.5, -2.7)) + jitter * (state_t * 3.0)
	hand_speed[1] = 40.0
	_mouth_goal = 0.3
	game.cam.add_shake(0.02)
	if state_t >= 0.8 and not _cracked:
		_cracked = true
		var m := held
		held = null
		if m != null and is_instance_valid(m):
			game.crush_marble(m)
			crushed.emit(m)
		target = null
		_set_state(State.LAUGH)
		_cracked = false


func _do_laugh(delta: float) -> void:
	speed_now = 0.0
	if not _did_sound:
		_did_sound = true
		Sound.play_at("laugh", head.global_position, 6.0, 1.0, 90.0)
	# Drop the hand out to the side, so it does not cover the laughing mouth.
	hand_goal[1] = body.to_global(Vector3(4.2, 1.6, -1.0))
	hand_speed[1] = 20.0
	_lean_goal = 0.28
	_head_x_goal = 0.55 + sin(state_t * 26.0) * 0.07
	_mouth_goal = 0.65 + absf(sin(state_t * 13.0)) * 0.35
	game.cam.add_shake(0.012)
	if state_t > 3.0:
		_set_state(State.HUNT)


func _do_recover(delta: float) -> void:
	speed_now = 0.0
	hand_speed[1] = 20.0
	_lean_goal = -0.12
	_mouth_goal = 0.2
	if state_t > 0.8:
		_set_state(State.HUNT)


# -------------------------------------------------------------------------
# Walking, smashing
# -------------------------------------------------------------------------

func _step_anim(delta: float) -> void:
	phase += speed_now / STRIDE * PI * delta
	var c := cos(phase)
	if _prev_cos * c < 0.0:
		_on_step(0 if sin(phase) > 0.0 else 1)
	_prev_cos = c


func _on_step(idx: int) -> void:
	var fp := feet[idx].global_position
	fp.y = 0.0
	Sound.play_at("stomp", fp, 0.0, randf_range(0.85, 1.1), 55.0)
	var d := fp.distance_to(game.cam.global_position)
	game.cam.add_shake(clampf(1.0 - d / 45.0, 0.0, 1.0) * 0.3)
	game.smash(fp, 2.8, 8.0, true)
	game.knock_marbles(fp, 3.4, 6.0)


func _body_smash(delta: float) -> void:
	_smash_t += delta
	if _smash_t > 0.05:
		_smash_t = 0.0
		game.smash(global_position + _forward() * 1.0, 3.0, 7.0 + speed_now * 0.6, true)


# -------------------------------------------------------------------------
# Animation: legs, body, head, mouth and the two bendy arms
# -------------------------------------------------------------------------

func _idle_goal(i: int) -> Vector3:
	var s := -1.0 if i == 0 else 1.0
	var swing := -sin(phase) * s * 1.8 * clampf(speed_now / 6.0, 0.0, 1.3)
	var up := 0.3 + 0.35 * absf(sin(phase)) * clampf(speed_now / 6.0, 0.0, 1.0)
	return body.to_global(Vector3(s * 3.1, up, swing))


func _animate(delta: float) -> void:
	var moving := clampf(speed_now / 6.0, 0.0, 1.3)
	legs[0].rotation.x = sin(phase) * 0.85 * moving
	legs[1].rotation.x = -sin(phase) * 0.85 * moving
	_lean = lerpf(_lean, _lean_goal, 1.0 - exp(-6.0 * delta))
	body.rotation.x = _lean
	body.rotation.z = sin(phase) * 0.07 * moving
	body.position.y = 3.2 + absf(sin(phase)) * 0.28 * moving
	_head_x = lerpf(_head_x, _head_x_goal, 1.0 - exp(-7.0 * delta))
	head.rotation.x = -_head_x
	# The head sways side to side like it is listening for marbles.
	var sway := sin(run_time * 1.3) * 0.18
	var aim := 0.0
	if target != null and is_instance_valid(target) and state != State.LAUGH:
		var to := target.global_position - global_position
		aim = clampf(angle_difference(heading, atan2(-to.x, -to.z)), -0.7, 0.7) * 0.6
	head.rotation.y = lerpf(head.rotation.y, sway + aim, 1.0 - exp(-5.0 * delta))
	_mouth_open = lerpf(_mouth_open, _mouth_goal, 1.0 - exp(-10.0 * delta))
	mouth.scale = Vector3(0.9 + _mouth_open * 0.3, 0.1 + _mouth_open * 0.75, 0.3)
	mouth.position.y = 0.35 - _mouth_open * 0.15

	# The left hand always follows the walk. The right hand does the attacks.
	hand_goal[0] = _idle_goal(0)
	if state in [State.INTRO, State.HUNT, State.IDLE]:
		hand_goal[1] = _idle_goal(1)
		hand_speed[1] = 40.0
	hand_speed[0] = 40.0
	for i in 2:
		hand_w[i] = hand_w[i].move_toward(hand_goal[i], hand_speed[i] * delta)
		_solve_arm(i)


func _place(seg: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var dist := d.length()
	if dist < 0.001:
		return
	var y := d / dist
	var ref := Vector3.FORWARD
	if absf(y.dot(ref)) > 0.9:
		ref = Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	seg.transform = Transform3D(Basis(x, y * dist, z), (a + b) * 0.5)


## Two bone arm. The bone length stretches with the reach so the elbow bends nicely.
func _solve_arm(i: int) -> void:
	var s := -1.0 if i == 0 else 1.0
	var sh := _shoulders[i]
	var h := body.to_local(hand_w[i])
	var to := h - sh
	var d := clampf(to.length(), 0.6, 10.4)
	var dir := to.normalized() if to.length() > 0.001 else Vector3.DOWN
	var bone := maxf(2.2, d * 0.56)
	var a := (bone * bone - bone * bone + d * d) / (2.0 * d)   # equal bones: a = d / 2
	var hh := sqrt(maxf(bone * bone - a * a, 0.0))
	var pole := Vector3(s * 1.0, -0.5, 0.9)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var e := sh + dir * a + pole * hh
	var end := sh + dir * d
	_place(upper[i], sh, e)
	_place(fore[i], e, end)
	elbows[i].position = e
	hands[i].position = end
