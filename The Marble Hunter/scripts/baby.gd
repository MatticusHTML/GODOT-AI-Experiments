class_name Baby
extends Node3D
## One of the giant babies. It is not a physics body: it is a ghost that smashes what it touches.
## Only its hands kill. A grab or a pounce catches the marble. The shockwave, the arm sweep, the toy block and the crawl
## only daze it. Everything is announced with a pose, a sound and a red mark on the ground.

enum State { SLEEP, INTRO, HUNT, GRAB_UP, GRAB, LIFT, CHOMP, LAUGH, RECOVER, POUND_UP, POUND, SWEEP_UP, SWEEP, LEAP_UP, LEAP, THROW_UP, THROW, CRAWL_UP, CRAWL, IDLE }

# --- Tuning: change these to make the game easier or harder ---
const START_SPEED := 6.8                 # walking speed at the start (a marble rolls at 11.5, the old monster began at 6.0)
const MAX_SPEED := 10.6
const SPEED_GAIN_PER_SEC := 0.026
const TURN_RATE := 2.1
const GRAB_RANGE := 9.0
const GRAB_WINDUP := 0.62
const CATCH_RADIUS := 2.2
const LEAP_WINDUP := 0.85
const LEAP_TIME := 0.72
const LEAP_CATCH := 2.7
const POUND_WINDUP := 0.80
const WAVE_SPEED := 13.0
const WAVE_REACH := 17.0
const SWEEP_WINDUP := 0.62
const SWEEP_TIME := 0.50
const SWEEP_REACH := 9.0
const THROW_WINDUP := 0.95
const CRAWL_WINDUP := 0.80
const CRAWL_SPEED := 19.0
const CRAWL_TIME := 1.7
const SPECIAL_PAUSE := 3.4               # seconds between two special attacks of the same baby

signal seized(marble: Marble)
signal crushed(marble: Marble)

var game: Game
var who := "giggles"
var state := State.HUNT
var state_t := 0.0
var target: Marble
var held: Marble
var heading := 0.0
var speed_now := 0.0
var voice := 1.0                         # pitch of its sounds
var rig: BabyRig
var first := false
var log_attacks := {}                    # how often each attack was used (for the tests)

var _retarget := 0.0
var _special := 3.0
var _did := false
var _aim := Vector3.ZERO
var _from := Vector3.ZERO
var _smash_t := 0.0
var _side := 1                           # which hand does the work
var _swept := {}
var _giggle := 5.0
var _block: Node3D
var _last := ""
var _t := 0.0


func _ready() -> void:
	rig = BabyRig.new()
	add_child(rig)
	rig.setup(who)
	rig.ground = game.ground_at
	rig.stepped.connect(_on_step)
	heading = rotation.y
	voice = {"giggles": 1.06, "peekaboo": 1.0, "lullaby": 0.94}.get(who, 1.0)
	_t = randf() * 10.0
	position.y = game.ground_at(position.x, position.z)
	_idle_hands()
	rig.snap()
	rig.update(0.001)


func set_state(s: State) -> void:
	state = s
	state_t = 0.0
	_did = false


func _wp(v: Vector3) -> Vector3:
	return global_transform * v


func _hand(i: int, local: Vector3, speed := 26.0) -> void:
	rig.hand_goal[i] = _wp(local)
	rig.hand_speed[i] = speed


func forward() -> Vector3:
	return -global_transform.basis.z


func chase_speed() -> float:
	return minf(START_SPEED + game.elapsed * SPEED_GAIN_PER_SEC, MAX_SPEED)


func _physics_process(delta: float) -> void:
	if game == null:
		return
	state_t += delta
	_t += delta
	_special = maxf(_special - delta, 0.0)
	_giggle -= delta
	rig.velocity = Vector3.ZERO
	rig.airborne = false
	rig.crawl = 0.0
	rig.ease_speed = 7.0
	match state:
		State.SLEEP: _idle_hands()
		State.INTRO: _do_intro()
		State.HUNT: _do_hunt(delta)
		State.GRAB_UP: _do_grab_up(delta)
		State.GRAB: _do_grab(delta)
		State.LIFT: _do_lift()
		State.CHOMP: _do_chomp()
		State.LAUGH: _do_laugh()
		State.RECOVER: _do_recover(delta)
		State.POUND_UP: _do_pound_up(delta)
		State.POUND: _do_pound()
		State.SWEEP_UP: _do_sweep_up(delta)
		State.SWEEP: _do_sweep()
		State.LEAP_UP: _do_leap_up(delta)
		State.LEAP: _do_leap()
		State.THROW_UP: _do_throw_up(delta)
		State.THROW: _do_throw()
		State.CRAWL_UP: _do_crawl_up(delta)
		State.CRAWL: _do_crawl(delta)
		State.IDLE:
			speed_now = 0.0
			_idle_hands()
	rotation.y = heading
	if state != State.LEAP:
		position.y = lerpf(position.y, game.ground_at(position.x, position.z), 1.0 - exp(-12.0 * delta))
	rig.update(delta)


# ------------------------------------------------------------------ moving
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
			d -= 7.0
		for b in game.babies:
			if b != self and b.target == m:
				d += 16.0                # spread out when there are other marbles to chase
		if d < best_d:
			best_d = d
			best = m
	target = best


func _to_target() -> Vector3:
	if target == null or not is_instance_valid(target):
		return forward() * 10.0
	var v := target.global_position - global_position
	v.y = 0.0
	return v


func _face(dir: Vector3, rate: float, delta: float) -> float:
	var diff := angle_difference(heading, atan2(-dir.x, -dir.z))
	heading += clampf(diff, -rate * delta, rate * delta)
	return diff


func _move(delta: float, v: float) -> void:
	var f := Vector3(-sin(heading), 0, -cos(heading))
	var push := Vector3.ZERO
	for b in game.babies:
		if b != self:
			var o := global_position - b.global_position
			o.y = 0.0
			if o.length() < 9.0:
				push += o.normalized() * (9.0 - o.length()) * 0.5
	var step := f * v + push
	var lim := game.arena + 5.0
	position.x = clampf(position.x + step.x * delta, -lim, lim)
	position.z = clampf(position.z + step.z * delta, -lim, lim)
	rig.velocity = step


func _idle_hands() -> void:
	var a := sin(_t * 2.1) * 0.35
	var run := clampf(speed_now / 8.0, 0.0, 1.0)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_hand(i, Vector3(s * (2.7 - run * 0.5), 3.9 + run * 1.5 + a * s, -1.6 - run * 1.9), 22.0)
		rig.palm[i] = Vector3(-s * 0.25, -1.0, 0.1).normalized()
		rig.fist[i] = 0.25 + 0.3 * sin(_t * 3.1 + i * 2.0)


func _on_step(pos: Vector3) -> void:
	Sound.play_at("stomp", pos, 0.0 if state != State.CRAWL else -4.0, voice * randf_range(0.88, 1.08), 34.0)
	game.shake_from(pos, 0.28, 40.0)
	game.smash(pos, 2.4, 8.0, true)
	for m in game.alive_marbles():
		var d := m.global_position - pos
		d.y = 0.0
		if d.length() < 3.2 and m.global_position.y < pos.y + 2.5:
			m.apply_central_impulse((d.normalized() + Vector3.UP * 0.6) * 5.0)
	if state != State.CRAWL:
		game.dust(pos, 0.5)


func _body_smash(delta: float, r := 2.7) -> void:
	_smash_t += delta
	if _smash_t > 0.05:
		_smash_t = 0.0
		game.smash(global_position + forward() * 1.0, r, 7.0 + speed_now * 0.6, true)


# ------------------------------------------------------------------ the hunt
func _do_intro() -> void:
	_idle_hands()
	var on := state_t > 0.35 and state_t < 2.7
	rig.jaw = 1.0 if on else 0.15
	rig.lean = -0.22 if on else 0.1
	rig.look_pitch = 0.30 if on else 0.0
	if on:
		for i in 2:
			_hand(i, Vector3((-1.0 if i == 0 else 1.0) * 4.6, 7.3 + sin(state_t * 30.0) * 0.12, -1.4), 30.0)
			rig.palm[i] = Vector3.FORWARD
			rig.fist[i] = 0.1
		game.cam.add_shake(0.012 if first else 0.004)
	if not _did and state_t > 0.35:
		_did = true
		if first:
			Sound.scream(rig.head_pos())
		else:
			Sound.play_at("wake", rig.head_pos(), 0.0, voice, 70.0)
	if state_t > 3.1:
		rig.look_pitch = 0.0
		set_state(State.HUNT)


func _do_hunt(delta: float) -> void:
	_pick_target(delta)
	if target == null:
		set_state(State.IDLE)
		return
	var to := _to_target()
	var d := to.length()
	var diff := _face(to, minf(TURN_RATE + game.elapsed * 0.003, 2.6), delta)
	var far := 1.0 + clampf((d - 17.0) / 28.0, 0.0, 0.85)       # catches up when everybody is far away
	speed_now = move_toward(speed_now, chase_speed() * far * clampf(1.0 - absf(diff) / 1.5, 0.3, 1.0), 10.0 * delta)
	_move(delta, speed_now)
	_body_smash(delta)
	_idle_hands()
	rig.lean = 0.10 + speed_now * 0.018
	rig.crouch = 0.0
	rig.twist = 0.0
	rig.look_yaw = clampf(diff, -0.8, 0.8)
	rig.look_pitch = -0.12 if d < 18.0 else 0.0
	rig.jaw = 0.12 + 0.12 * maxf(sin(_t * 2.0), 0.0)
	if _giggle <= 0.0:
		_giggle = randf_range(7.0, 14.0)
		Sound.play_at(["giggle_a", "giggle_b", "giggle_c"].pick_random(), rig.head_pos(), 0.0, voice, 34.0)
	if state_t > 0.45 and absf(diff) < 0.65:
		_choose(d, absf(diff))


func _choose(d: float, diff: float) -> void:
	var picks := []
	if d < GRAB_RANGE:
		if game.may_strike(self, target):
			picks.append(["grab", 5.0])
		if _special <= 0.0 or d < 5.0:
			picks.append(["pound", 3.0])
			picks.append(["sweep", 2.6])
	elif _special <= 0.0:
		if d < 10.5:
			picks.append(["sweep", 2.6])
		if d < 14.0:
			picks.append(["pound", 2.6])      # the ring still reaches this far
		if d < 23.0 and d > 10.0 and game.may_strike(self, target):
			picks.append(["leap", 3.6])
		if d > 16.0 and d < 36.0:
			picks.append(["throw", 1.5])
		if d > 12.0 and d < 32.0 and diff < 0.4:
			picks.append(["crawl", 2.6])
		if d > 23.0:
			_special = 0.6               # far away it mostly runs, and only now and then stops to throw
			if randf() < 0.72:
				return
	var sum := 0.0
	for p in picks:
		if p[0] == _last and p[0] != "grab":
			p[1] *= 0.25
		if not log_attacks.has(p[0]):
			p[1] *= 2.0                  # shows you everything it can do sooner or later
		sum += p[1]
	if sum <= 0.0:
		return
	var r := randf() * sum
	for p in picks:
		r -= p[1]
		if r <= 0.0:
			start(p[0])
			return


func start(what: String) -> void:
	_last = what
	log_attacks[what] = log_attacks.get(what, 0) + 1
	_side = 1 if randf() < 0.5 else 0
	if target != null:
		var l := to_local(target.global_position).x
		if absf(l) > 1.2:
			_side = 1 if l > 0.0 else 0
	match what:
		"grab": set_state(State.GRAB_UP)
		"pound": set_state(State.POUND_UP)
		"sweep": set_state(State.SWEEP_UP)
		"leap": set_state(State.LEAP_UP)
		"throw": set_state(State.THROW_UP)
		"crawl": set_state(State.CRAWL_UP)
	if what != "grab":
		_special = SPECIAL_PAUSE + randf_range(0.0, 1.4) - minf(game.elapsed * 0.006, 1.2)


func _voice(n: String, vol := 0.0) -> void:
	if not _did:
		_did = true
		Sound.play_at(n, rig.head_pos(), vol, voice * randf_range(0.95, 1.05), 36.0)


func _brake(delta: float) -> void:
	speed_now = move_toward(speed_now, 0.0, 22.0 * delta)
	if speed_now > 0.1:
		_move(delta, speed_now)
		_body_smash(delta)


# ------------------------------------------------------------------ grab: one hand comes down
func _do_grab_up(delta: float) -> void:
	_brake(delta)
	_face(_to_target(), 3.4, delta)
	_voice("swat")
	var s := -1.0 if _side == 0 else 1.0
	_idle_hands()
	_hand(_side, Vector3(s * 2.4, 9.8, 0.4), 30.0)
	rig.palm[_side] = Vector3(0, -0.4, -1.0).normalized()
	rig.fist[_side] = 0.0
	rig.lean = -0.18
	rig.twist = -s * 0.25
	rig.jaw = 0.5
	if state_t >= GRAB_WINDUP:
		var p := global_position + forward() * 6.0
		if target != null and is_instance_valid(target):
			p = target.global_position + target.linear_velocity * 0.20
		var o := p - global_position
		o.y = 0.0
		if o.length() > 9.2:
			o = o.normalized() * 9.2
		_aim = global_position + o
		_aim.y = game.ground_at(_aim.x, _aim.z)
		game.mark("mark_ring", _aim, Vector2.ONE * CATCH_RADIUS * 2.3, 0.0, 0.34)
		game.add_threat("spot", _aim, CATCH_RADIUS, 0.3)
		set_state(State.GRAB)


func _reach(i: int, p: Vector3, speed: float, up := 0.75) -> void:
	# the wrist ends a little behind the spot, so the palm lands on it
	var back := (global_position - p)
	back.y = 0.0
	rig.hand_goal[i] = p + back.normalized() * 0.9 + Vector3.UP * up
	rig.hand_speed[i] = speed


func _do_grab(_delta: float) -> void:
	rig.ease_speed = 16.0
	var s := -1.0 if _side == 0 else 1.0
	_reach(_side, _aim, 62.0)
	rig.palm[_side] = Vector3.DOWN
	rig.lean = 0.85
	rig.crouch = 0.9
	rig.twist = s * 0.35
	if state_t > 0.24:
		_land_hand(_aim, CATCH_RADIUS, 4.0)


func _land_hand(p: Vector3, r: float, smash_r: float) -> void:
	game.smash(p + Vector3.UP * 1.2, smash_r, 13.0, false)
	game.dust(p, 1.0)
	game.shake_from(p, 0.75, 45.0)
	Sound.play_at("pound", p, -2.0, voice * randf_range(0.95, 1.1), 34.0)
	var best: Marble = null
	var bd := r
	for m in game.alive_marbles():
		var o := Vector2(m.global_position.x - p.x, m.global_position.z - p.z).length()
		if o < bd and m.global_position.y < p.y + 2.6:
			bd = o
			best = m
	for m in game.alive_marbles():
		if m == best:
			continue
		var o := m.global_position - p
		o.y = 0.0
		if o.length() < 6.0:
			m.apply_central_impulse((o.normalized() + Vector3.UP * 0.5) * 7.0)
	if best != null:
		held = best
		held.seize(rig.holders[_side])
		seized.emit(held)
		set_state(State.LIFT)
	else:
		set_state(State.RECOVER)


func _do_lift() -> void:
	speed_now = 0.0
	var s := -1.0 if _side == 0 else 1.0
	_hand(1 - _side, Vector3(-s * 2.9, 3.4, -0.8), 20.0)
	var m := to_local(rig.mouth())
	_hand(_side, m + Vector3(s * 0.7, -0.5 + maxf(0.6 - state_t, 0.0), -1.75), 11.0)
	rig.palm[_side] = Vector3(-s * 0.35, 0.65, 0.65).normalized()
	rig.fist[_side] = 0.75
	rig.lean = 0.0
	rig.crouch = 0.0
	rig.twist = 0.0
	rig.look_yaw = 0.0
	rig.look_pitch = -0.1
	rig.jaw = 0.2 + minf(state_t, 0.6)
	if state_t > 1.0:
		set_state(State.CHOMP)


func _do_chomp() -> void:
	var s := -1.0 if _side == 0 else 1.0
	var m := to_local(rig.mouth())
	var near := smoothstep(0.35, 0.62, state_t)
	_hand(_side, m + Vector3(s * 0.45, -0.35, lerpf(-1.75, -1.05, near)), 16.0)
	rig.fist[_side] = 0.8
	rig.jaw = 1.0 if state_t < 0.62 else 0.0
	rig.look_pitch = 0.12
	game.cam.add_shake(0.006)
	if state_t > 0.66:
		var q := held
		held = null
		if q != null and is_instance_valid(q):
			q.global_position = rig.mouth()
			game.crush_marble(q)
			crushed.emit(q)
		target = null
		set_state(State.LAUGH)


func _do_laugh() -> void:
	speed_now = 0.0
	if state_t > 0.55:
		_voice("laugh")
	for i in 2:
		_hand(i, Vector3((-1.0 if i == 0 else 1.0) * 3.5, 4.6 + sin(_t * 17.0 + i) * 0.35, -1.7), 20.0)
		rig.fist[i] = 0.5
	rig.lean = -0.14 + sin(_t * 17.0) * 0.03
	rig.look_pitch = 0.22 + sin(_t * 17.0) * 0.05
	rig.jaw = (0.55 + 0.4 * absf(sin(_t * 11.0))) if state_t > 0.55 else 0.15
	if state_t > 2.6:
		rig.look_pitch = 0.0
		set_state(State.HUNT)


func _do_recover(delta: float) -> void:
	speed_now = 0.0
	if state_t > 0.25:
		_idle_hands()
		_face(_to_target(), 1.2, delta)
	rig.lean = 0.25
	rig.crouch = 0.3
	rig.twist = 0.0
	rig.jaw = 0.3
	var pause: float = {"leap": 1.25, "crawl": 1.0, "throw": 0.25}.get(_last, 0.75)
	if state_t > pause:
		rig.crouch = 0.0
		set_state(State.HUNT)


# ------------------------------------------------------------------ pound: both fists, and a ring to jump over
func _do_pound_up(delta: float) -> void:
	_brake(delta)
	_face(_to_target(), 2.4, delta)
	_voice(["giggle_a", "giggle_b", "giggle_c"].pick_random(), 2.0)
	for i in 2:
		_hand(i, Vector3((-1.0 if i == 0 else 1.0) * 1.15, 11.4, 0.3), 30.0)
		rig.fist[i] = 1.0
		rig.palm[i] = Vector3.FORWARD
	rig.lean = -0.28
	rig.jaw = 0.9
	rig.look_pitch = 0.15
	if state_t >= POUND_WINDUP:
		_aim = _wp(Vector3(0, 0, -4.6))
		_aim.y = game.ground_at(_aim.x, _aim.z)
		set_state(State.POUND)


func _do_pound() -> void:
	rig.ease_speed = 16.0
	for i in 2:
		_reach(i, _aim + global_transform.basis.x * (-1.0 if i == 0 else 1.0) * 1.1, 70.0, 0.9)
		rig.palm[i] = Vector3.DOWN
		rig.fist[i] = 1.0
	rig.lean = 0.9
	rig.crouch = 1.1
	rig.look_pitch = 0.0
	if state_t > 0.18 and not _did:
		_did = true
		game.smash(_aim + Vector3.UP * 1.2, 5.0, 16.0, false)
		game.shake_from(_aim, 1.0, 55.0)
		game.dust(_aim, 1.4)
		Sound.play_at("pound", _aim, 0.0, voice, 40.0)
		Sound.play_at("wave", _aim, 0.0, 1.0, 36.0)
		game.wave(_aim, WAVE_REACH, WAVE_SPEED)
	if state_t > 0.75:
		set_state(State.RECOVER)


# ------------------------------------------------------------------ sweep: an arm across the ground, jump over it
func _sweep_angle(k: float) -> float:
	var s := -1.0 if _side == 0 else 1.0
	return s * lerpf(1.45, -1.45, k)


func _do_sweep_up(delta: float) -> void:
	_brake(delta)
	_face(_to_target(), 2.6, delta)
	_voice("swat", -3.0)
	var s := -1.0 if _side == 0 else 1.0
	_idle_hands()
	_hand(_side, Vector3(s * 5.4, 2.6, 2.0), 30.0)
	rig.palm[_side] = Vector3(-s, -0.2, 0).normalized()
	rig.fist[_side] = 0.1
	rig.lean = 0.55
	rig.crouch = 1.0
	rig.twist = -s * 0.75
	rig.jaw = 0.5
	if state_t < 0.05 and not has_meta("mk"):
		set_meta("mk", true)
		game.mark("mark_sweep", global_position, Vector2.ONE * SWEEP_REACH * 2.0, heading, SWEEP_WINDUP + 0.25, self)
	if state_t >= SWEEP_WINDUP:
		remove_meta("mk")
		_swept.clear()
		game.add_threat("jump", global_position, 5.5, 0.4)
		Sound.play_at("sweep", global_position + Vector3.UP * 2.0, 0.0, voice, 34.0)
		set_state(State.SWEEP)


func _do_sweep() -> void:
	rig.ease_speed = 14.0
	var s := -1.0 if _side == 0 else 1.0
	var k := smoothstep(0.0, 1.0, state_t / SWEEP_TIME)
	var a := _sweep_angle(k)
	var dir := Vector3(sin(a), 0, -cos(a))
	var tip := _wp(dir * 7.4)
	tip.y = game.ground_at(tip.x, tip.z)
	rig.hand_goal[_side] = tip + Vector3.UP * 0.85
	rig.hand_speed[_side] = 90.0
	rig.palm[_side] = Vector3(-s * cos(a), 0, -s * sin(a)).normalized()
	rig.lean = 0.8
	rig.crouch = 1.2
	rig.twist = lerpf(-0.75, 0.75, k) * s
	var wd := global_transform.basis * dir
	for r in [3.5, 6.0, 8.2]:
		game.smash(global_position + wd * r + Vector3.UP * 0.7, 1.3, 11.0, false)
	for m in game.alive_marbles():
		if _swept.has(m):
			continue
		var o := m.global_position - global_position
		var up := m.global_position.y - game.ground_at(m.global_position.x, m.global_position.z)
		o.y = 0.0
		var along := o.dot(wd)
		if along > 1.5 and along < SWEEP_REACH and (o - wd * along).length() < 1.7 and up < 1.75:
			_swept[m] = true
			var push := (Vector3.UP.cross(wd) * s + wd * 0.5).normalized() * 15.0 + Vector3.UP * 6.0
			game.hurt(m, push)
	if state_t > SWEEP_TIME + 0.08:
		set_state(State.RECOVER)


# ------------------------------------------------------------------ leap: jumps on the marble
func _do_leap_up(delta: float) -> void:
	_brake(delta)
	_face(_to_target(), 3.0, delta)
	_voice(["giggle_a", "giggle_b", "giggle_c"].pick_random(), 2.0)
	for i in 2:
		_hand(i, Vector3((-1.0 if i == 0 else 1.0) * 3.2, 2.6, 2.4), 24.0)
		rig.fist[i] = 0.3
	rig.lean = 0.55
	rig.crouch = 1.7
	rig.look_pitch = 0.35
	rig.jaw = 0.4
	if state_t >= LEAP_WINDUP:
		var p := global_position + forward() * 14.0
		if target != null and is_instance_valid(target):
			p = target.global_position + target.linear_velocity * LEAP_TIME * 0.72
		var o := p - global_position
		o.y = 0.0
		o = o.normalized() * clampf(o.length(), 6.0, 24.0)
		_from = global_position
		_aim = global_position + o
		var lim := game.arena
		_aim.x = clampf(_aim.x, -lim, lim)
		_aim.z = clampf(_aim.z, -lim, lim)
		_aim.y = game.ground_at(_aim.x, _aim.z)
		heading = atan2(-o.x, -o.z)
		game.mark("mark_ring", _aim, Vector2.ONE * LEAP_CATCH * 2.4, 0.0, LEAP_TIME)
		game.add_threat("spot", _aim, LEAP_CATCH + 0.6, LEAP_TIME)
		Sound.play_at("leap", global_position, 0.0, voice, 36.0)
		game.dust(global_position, 1.0)
		rig.look_pitch = 0.0
		set_state(State.LEAP)


func _do_leap() -> void:
	rig.ease_speed = 14.0
	var k := minf(state_t / LEAP_TIME, 1.0)
	# the body lands 3.4 m short of the mark, the hands land on it
	var stop := _aim - Vector3(-sin(heading), 0, -cos(heading)) * 3.4
	var p := _from.lerp(stop, k)
	p.y = lerpf(_from.y, game.ground_at(stop.x, stop.z), k) + sin(k * PI) * 5.2
	position = p
	rig.airborne = k < 0.93
	rig.lean = lerpf(0.3, 0.95, k)
	rig.crouch = 0.4 if k < 0.9 else 1.3
	rig.jaw = 1.0
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		rig.palm[i] = Vector3(0, -0.8, -0.6).normalized()
		rig.fist[i] = 0.0
		if k < 0.72:
			_hand(i, Vector3(s * 2.5, 7.4, -4.4), 40.0)
		else:
			_reach(i, _aim + Vector3(cos(heading), 0, -sin(heading)) * s * 1.0, 75.0)
	if k >= 1.0:
		game.smash(global_position, 3.6, 12.0, true)
		game.shake_from(_aim, 1.0, 60.0)
		Sound.play_at("stomp", global_position, 3.0, 0.8, 40.0)
		_land_hand(_aim, LEAP_CATCH, 4.6)


# ------------------------------------------------------------------ throw: a giant toy block
func _do_throw_up(delta: float) -> void:
	_brake(delta)
	_face(_to_target(), 2.6, delta)
	if _block == null and state_t > 0.12:
		_block = game.toy_block()
		_block.scale = Vector3.ONE * 0.05
	_voice(["giggle_a", "giggle_b", "giggle_c"].pick_random(), 2.0)
	for i in 2:
		_hand(i, Vector3((-1.0 if i == 0 else 1.0) * 1.7, 11.2, 0.5), 26.0)
		rig.palm[i] = Vector3(1.0 if i == 0 else -1.0, 0.25, 0.0).normalized()
		rig.fist[i] = 0.35
	rig.lean = -0.25
	rig.jaw = 0.6
	rig.look_pitch = 0.0
	if _block != null:
		_block.global_position = (rig.hand_pos(0) + rig.hand_pos(1)) * 0.5
		_block.rotation = Vector3(sin(_t * 9.0) * 0.1, heading, sin(_t * 7.0) * 0.1)
		_block.scale = Vector3.ONE * clampf(state_t * 2.4, 0.05, 1.15)
	if state_t >= THROW_WINDUP and _block != null:
		var fly := clampf(_to_target().length() / 26.0, 0.75, 1.35)
		var p := global_position + forward() * 18.0
		if target != null and is_instance_valid(target):
			p = target.global_position + target.linear_velocity * fly * 0.75
		p.x = clampf(p.x, -game.arena + 1.0, game.arena - 1.0)
		p.z = clampf(p.z, -game.arena + 1.0, game.arena - 1.0)
		p.y = game.ground_at(p.x, p.z)
		game.throw_block(_block, p, fly)
		_block = null
		Sound.play_at("swat", rig.head_pos(), 0.0, voice, 36.0)
		set_state(State.THROW)


func _do_throw() -> void:
	rig.ease_speed = 16.0
	for i in 2:
		_hand(i, Vector3((-1.0 if i == 0 else 1.0) * 1.9, 5.0, -5.2), 60.0)
		rig.fist[i] = 0.0
		rig.palm[i] = Vector3.DOWN
	rig.lean = 0.6
	rig.jaw = 0.8
	if state_t > 0.55:
		set_state(State.RECOVER)


# ------------------------------------------------------------------ crawl: a charge on all fours
func _do_crawl_up(delta: float) -> void:
	_brake(delta)
	_face(_to_target(), 2.8, delta)
	_voice("leap", -3.0)
	rig.crawl = 1.0
	rig.jaw = 0.8
	rig.look_pitch = 0.2 + 0.05 * sin(_t * 40.0)
	if state_t < 0.05 and not has_meta("mk"):
		set_meta("mk", true)
		game.mark("mark_lane", global_position, Vector2(7.0, CRAWL_SPEED * CRAWL_TIME), heading, CRAWL_WINDUP + 0.5, self, true)
	if state_t >= CRAWL_WINDUP:
		remove_meta("mk")
		_swept.clear()
		game.add_threat("lane", global_position, 3.5, CRAWL_TIME, forward(), CRAWL_SPEED * CRAWL_TIME)
		set_state(State.CRAWL)


func _do_crawl(delta: float) -> void:
	rig.crawl = 1.0
	rig.look_pitch = 0.0
	rig.jaw = 0.6 + 0.4 * sin(_t * 9.0)
	speed_now = move_toward(speed_now, CRAWL_SPEED, 60.0 * delta)
	_face(_to_target(), 0.55, delta)
	_move(delta, speed_now)
	_body_smash(delta, 3.1)
	if state_t < 0.1 and not _did:
		_did = true
		Sound.play_at("crawl", global_position, 0.0, voice, 34.0)
	for m in game.alive_marbles():
		if _swept.has(m):
			continue
		var o := to_local(m.global_position)
		if absf(o.x) < 2.6 and o.z < 3.0 and o.z > -5.6 and o.y < 4.5:
			_swept[m] = true
			var side := global_transform.basis.x * (signf(o.x) if absf(o.x) > 0.1 else 1.0)
			game.hurt(m, forward() * 11.0 + side * 9.0 + Vector3.UP * 7.5)
	var stop := maxf(absf(position.x), absf(position.z)) > game.arena + 1.0
	if state_t > CRAWL_TIME or stop:
		speed_now = 0.0
		set_state(State.RECOVER)
