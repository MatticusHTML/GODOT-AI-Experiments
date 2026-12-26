class_name Operator
extends Node3D
## One soldier (or one drone). It follows its list of orders, keeps its eyes open,
## and shoots back by itself. It does NOT decide where to go: you or the AI commander do that.

signal died(who: Operator)

var battle: Battle
var data := {}
var team := 0             ## 0 = you, 1 = the AI
var side := "attack"      ## "attack" or "defend"
var slot := 0
var hp := 100.0
var alive := true
var gear := {}            ## what is left: {"flash": 2, ...}
var facing := 0.0         ## where the body looks, in radians
var orders: Array[Dictionary] = []

var target: Operator = null
var seen_enemies: Array[Operator] = []
var stunned := 0.0
var moving := false
var running := false
var work := 0.0           ## progress of the job at hand, in seconds
var work_total := 0.0
var last_hurt := -99.0    ## when we were last hit (battle time)
var last_shot := -99.0
var watch := Vector3.INF  ## a point to keep looking at when idle
var shown := true         ## drawn on screen? (enemies are hidden until seen)
var shown_until := 0.0

var look: OperatorLook
var _path := PackedVector3Array()
var _step := 0
var _path_goal := Vector3.INF
var _reaction := 0.0
var _burst_left := 0
var _shot_wait := 0.0
var _ammo := 30
var _reload := 0.0
var _feet := 0.0
var _calm := 0.0          ## seconds since the last enemy was in sight
var _smash: WallSection = null
var _turn_to := INF       ## somebody shot us from there
var _gun := {}
var _still := 9.0         ## seconds since our last step
var _held_angle := false  ## were we already looking there when they showed up?


func setup(p_battle: Battle, p_data: Dictionary, p_team: int, p_side: String, p_slot: int) -> void:
	battle = p_battle
	data = p_data
	team = p_team
	side = p_side
	slot = p_slot
	name = data["name"] + str(team)
	hp = data["hp"]
	gear = (data[side] as Dictionary).duplicate()
	_gun = GameData.WEAPONS[data["gun"]]
	_ammo = _gun["mag"]
	look = OperatorLook.new()
	add_child(look)
	look.setup(data)


func is_drone() -> bool:
	return data.get("drone", false)


func has_shield() -> bool:
	return data.get("shield", false)


func eyes() -> Vector3:
	return position + Vector3(0, 0.3 if is_drone() else 1.5, 0)


func forward() -> Vector3:
	return Vector3(sin(facing), 0, cos(facing))


func busy() -> bool:
	return not orders.is_empty()


# ---------------------------------------------------------------------- orders

## Give an order. queue = add it after the others instead of replacing them.
func order(o: Dictionary, queue := false) -> void:
	if not alive:
		return
	if not queue:
		clear_orders()
	orders.append(o)


func clear_orders() -> void:
	orders.clear()
	_stop_walking()
	work = 0.0
	work_total = 0.0


func go_to(p: Vector3, run := false, look_at_point := Vector3.INF, queue := false) -> void:
	order({"type": "move", "at": battle.house.free_spot(p), "run": run, "look": look_at_point}, queue)


func _finish_order() -> void:
	if not orders.is_empty():
		orders.pop_front()
	_stop_walking()
	work = 0.0
	work_total = 0.0


func _stop_walking() -> void:
	_path = PackedVector3Array()
	_path_goal = Vector3.INF
	_step = 0
	_smash = null
	moving = false
	running = false


# ------------------------------------------------------------------ every frame

func tick(delta: float) -> void:
	if not alive:
		return
	moving = false
	running = false
	if stunned > 0.0:
		stunned -= delta
		look.play("No", 1.6)
		_apply_turn()
		return
	_shot_wait -= delta
	_still += delta
	if _reload > 0.0:
		_reload -= delta
		if _reload <= 0.0:
			_ammo = _gun["mag"]
	_pick_target()
	var fighting := _fight(delta)
	if not fighting:
		_calm += delta
		# after a fight, wait a moment before walking on
		if _calm > 0.45 or side == "" or not busy():
			_do_orders(delta)
		else:
			look.play("Idle_Shoot", 0.0)
	_apply_turn()


func _apply_turn() -> void:
	look.rotation.y = lerp_angle(look.rotation.y, facing, 0.35)


func _turn(delta: float, to: Vector3, speed := 7.0) -> float:
	var d := to - position
	if Vector2(d.x, d.z).length() < 0.05:
		return 0.0
	var want := atan2(d.x, d.z)
	facing = rotate_toward(facing, want, speed * delta)
	return absf(angle_difference(facing, want))


# --------------------------------------------------------------------- fighting

func _pick_target() -> void:
	var best: Operator = null
	var best_score := INF
	for e in seen_enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var score := position.distance_to(e.position)
		if e == target:
			score -= 3.0           # don't flip between targets all the time
		if e.is_drone():
			score += 14.0          # people first, toys later
		if e.stunned > 0.0:
			score += 2.0
		if e.has_shield() and e.stunned <= 0.0 and absf(angle_difference(e.facing, atan2(position.x - e.position.x, position.z - e.position.z))) < 1.1:
			score += 5.0           # bullets bounce off that shield, look for someone better
		if score < best_score:
			best_score = score
			best = e
	if best != target:
		if best:
			_held_angle = absf(angle_difference(facing, atan2(best.position.x - position.x, best.position.z - position.z))) < deg_to_rad(28.0)
		target = best
		_burst_left = 0
		_reaction = 0.0


## Returns true while we are busy with an enemy.
func _fight(delta: float) -> bool:
	if target == null or is_drone():
		if _turn_to != INF and not is_drone():
			# hit from somewhere we can't see: spin around
			facing = rotate_toward(facing, _turn_to, 8.0 * delta)
			if absf(angle_difference(facing, _turn_to)) < 0.05:
				_turn_to = INF
		return false
	_turn_to = INF
	var first: Dictionary = orders[0] if busy() else {}
	if first.get("type", "") == "move" and first.get("run", false):
		return false               # told to run: legs first
	_calm = 0.0
	var off := _turn(delta, target.position, 9.0)
	var need := 0.36 if team == 0 else battle.enemy_reaction
	if _still > 1.0 and _held_angle:
		need *= 0.55               # whoever already holds the angle shoots first
	elif _still < 0.3:
		need += 0.16               # caught while walking
	if target.is_drone():
		need += 0.5
	if off < 0.2:
		_reaction += delta
	var ready := _reaction >= need and _reload <= 0.0
	if ready and _shot_wait <= 0.0:
		_shoot()
	if has_shield() and first.get("type", "") == "move":
		# the shield keeps walking while it shoots
		_follow_path(delta, first["at"], 0.6, false)
		look.play("Walk_Shoot", 0.8)
	else:
		look.play("Idle_Shoot", 1.5 if ready and _burst_left > 0 else 0.0)
	return true


func _shoot() -> void:
	if _ammo <= 0:
		_reload = _gun["reload"]
		battle.sfx.at("reload", position, -8.0)
		return
	if _burst_left <= 0:
		_burst_left = _gun["burst"]
	_burst_left -= 1
	_ammo -= 1
	_shot_wait = _gun["gap"] if _burst_left > 0 else maxf(_gun["gap"], 0.34)
	last_shot = battle.time
	look.muzzle_flash()
	battle.sfx.at(_gun["sound"], position, 0.0 if shown else -4.0)
	var from := position + Vector3(0, 1.1, 0) + forward() * 0.5
	var spread: float = _gun["spread"] * (1.35 if has_shield() and busy() else 1.0) * (1.0 if team == 0 else battle.enemy_spread)
	for i in int(_gun["pellets"]):
		# aim somewhere between belt and head: low bullets hit the sofa they hide behind
		var aim := target.position + Vector3(0, 0.2 if target.is_drone() else randf_range(0.45, 1.45), 0)
		var dir := (aim - from).normalized()
		dir = dir.rotated(Vector3.UP, deg_to_rad(randfn(0.0, spread * 0.6)))
		battle.bullet(self, from, dir, _gun["damage"])
	battle.noise(self, position, 30.0, "shots")


## Called when a bullet or a blast reaches us. from = where it came from.
func take_hit(damage: float, from: Vector3, by: Operator, is_blast := false) -> void:
	if not alive:
		return
	var angle := atan2(from.x - position.x, from.z - position.z)
	if has_shield() and not is_blast and stunned <= 0.0 and absf(angle_difference(facing, angle)) < deg_to_rad(68.0):
		battle.effects.sparks(position + Vector3(0, 1.0, 0) + forward() * 0.6, Color("ffe9a8"))
		battle.sfx.at("shield", position, -4.0)
		return
	hp -= damage
	last_hurt = battle.time
	if target == null:
		_turn_to = angle
	if not is_drone():
		battle.effects.blood(position + Vector3(0, 1.1, 0), team)
		battle.sfx.at("hurt", position, -6.0)
	if hp <= 0.0:
		_die(from, by)
	else:
		battle.on_hurt(self, from)


func _die(from: Vector3, by: Operator) -> void:
	alive = false
	hp = 0.0
	orders.clear()
	moving = false
	if is_drone():
		battle.effects.sparks(position + Vector3.UP * 0.2, Color("ffd27a"))
		battle.sfx.at("drone_break", position)
		look.visible = false
	else:
		facing = atan2(from.x - position.x, from.z - position.z)
		look.rotation.y = facing
		look.play("Death", 1.0)
	battle.on_death(self, by)
	died.emit(self)


func stun(seconds: float) -> void:
	if alive and not is_drone():
		stunned = maxf(stunned, seconds)
		target = null
		work = 0.0


# ------------------------------------------------------------- doing the orders

func _do_orders(delta: float) -> void:
	if not busy():
		_idle(delta)
		return
	var o := orders[0]
	match o["type"]:
		"move":
			if _follow_path(delta, o["at"], 1.0, o.get("run", false)):
				var look_at_point: Vector3 = o.get("look", Vector3.INF)
				if look_at_point != Vector3.INF:
					watch = look_at_point
				_finish_order()
		"watch":
			watch = o["at"]
			_finish_order()
		"wait":
			o["secs"] -= delta
			_idle(delta)
			if o["secs"] <= 0.0:
				_finish_order()
		"hold_go":
			_idle(delta)   # battle.go() removes this order
		"charge", "thermite", "reinforce", "board":
			_wall_job(delta, o)
		"mine":
			if _follow_path(delta, o["at"], 1.0, false):
				if _work(delta, 1.4, o["at"] + forward()):
					battle.place_mine(self, position + forward() * 0.4)
					gear["mine"] -= 1
					_finish_order()
		"flash":
			_throw_flash(delta, o)
		"heal":
			var who: Operator = o["who"]
			if not is_instance_valid(who) or not who.alive or who.hp >= who.data["hp"]:
				_finish_order()
			elif position.distance_to(who.position) > 1.4:
				_follow_path(delta, who.position, 1.0, false)
			elif _work(delta, 1.8, who.position + forward() * 0.1):
				who.hp = minf(who.data["hp"], who.hp + 60.0)
				gear["heal"] -= 1
				battle.sfx.at("heal", position)
				battle.effects.text(who.position, "+60", Color("9dffb0"))
				_finish_order()
		"hack":
			var spot := battle.house.free_spot(HouseMap.SERVER_AT + Vector3(0, 0, 0.9))
			if _follow_path(delta, spot, 1.0, false):
				_turn(delta, HouseMap.SERVER_AT)
				look.hold_pose("Duck", 0.55)
				battle.hacking(self, delta)
		_:
			_finish_order()


## Nothing to do: keep the gun up and look around a little.
func _idle(delta: float) -> void:
	look.play("Idle_Shoot", 0.0)
	if watch != Vector3.INF:
		var sway := sin(battle.time * 0.7 + slot * 1.7) * 0.22
		var d := watch - position
		facing = rotate_toward(facing, atan2(d.x, d.z) + sway, 4.0 * delta)


## Kneel or hammer for some seconds. Returns true when done.
func _work(delta: float, seconds: float, face_point: Vector3, hammer := false) -> bool:
	_turn(delta, face_point, 10.0)
	work_total = seconds
	work += delta
	if hammer:
		look.play("Punch", 1.4)
	else:
		look.hold_pose("Duck", 0.55)
	if work >= seconds:
		work = 0.0
		work_total = 0.0
		return true
	return false


## Plant a charge, put up steel, or board up a door.
func _wall_job(delta: float, o: Dictionary) -> void:
	var s: WallSection = o["section"]
	var job: String = o["type"]
	if not o.has("side"):
		o["side"] = _best_side(s)
	var spot := battle.house.free_spot(s.spot(o["side"], 0.75))
	if not _follow_path(delta, spot, 1.0, o.get("run", false)):
		return
	var seconds: float = {"charge": GameData.PLANT_TIME, "thermite": GameData.HARD_PLANT_TIME,
		"reinforce": GameData.REINFORCE_TIME, "board": GameData.BOARD_TIME}[job]
	if work == 0.0:
		battle.sfx.at("drill" if job in ["reinforce", "thermite"] else "plant", position)
		battle.noise(self, s.position, 11.0 if job != "charge" else 7.0, job, s)
	var fast := battle.prep_speed if job in ["reinforce", "board"] else 1.0
	if not _work(delta * fast, seconds, s.position, job in ["reinforce", "board"]):
		return
	var kind := "reinforce" if job == "board" else job
	if gear.get(kind, 0) > 0 or job == "board":
		if job != "board":
			gear[kind] -= 1
		battle.wall_job_done(self, s, job, o["side"])
	_finish_order()
	if job in ["charge", "thermite"] and (not busy() or orders[0]["type"] == "hold_go"):
		# step aside first, away from the blast, and look at the wall
		var sideways := 1.0 if (position - s.position).dot(s.along) >= 0.0 else -1.0
		var safe := battle.house.free_spot(s.spot(o["side"], 1.6, sideways * 2.7))
		orders.push_front({"type": "move", "at": safe, "run": false, "look": s.position})


func _best_side(s: WallSection) -> float:
	if s.is_outside_wall() and battle.house.room_at(position) == "":
		return 1.0 if s.room_b == "" else -1.0     # we are in the yard: do it from the yard
	var best := s.side_of(position)
	var a := battle.house.path_length(battle.house.find_path(position, s.spot(1.0, 0.75)))
	var b := battle.house.path_length(battle.house.find_path(position, s.spot(-1.0, 0.75)))
	if a > 0.0 and b > 0.0 and absf(a - b) > 0.5:
		best = 1.0 if a < b else -1.0
	return best


func _throw_flash(delta: float, o: Dictionary) -> void:
	var at: Vector3 = o["at"]
	var close := position.distance_to(at) < 9.0 and battle.house.clear_line(eyes(), at + Vector3(0, 0.6, 0))
	if not close:
		if _follow_path(delta, at, 1.0, false):
			_finish_order()
		return
	_stop_walking()
	if _turn(delta, at, 12.0) < 0.15 and _work(delta, 0.35, at, true):
		gear["flash"] -= 1
		battle.throw_flash(self, at)
		_finish_order()


# ---------------------------------------------------------------------- walking

## Walk along the path to "goal". Returns true when we are there.
func _follow_path(delta: float, goal: Vector3, speed_scale: float, run: bool) -> bool:
	if goal.distance_to(_path_goal) > 0.4:
		_path = battle.house.find_path(position, goal)
		_path_goal = goal
		_step = 1
		_smash = null
	if _path.is_empty():
		return true
	if _step >= _path.size():
		return true
	# a boarded door or window in the way? break it first
	if _smash:
		if _smash.state == WallSection.State.BOARDED:
			if _work(delta, GameData.SMASH_TIME, _smash.position, true):
				battle.smash(self, _smash)
				_smash = null
			elif fmod(work, 0.45) < delta:
				battle.sfx.at("smash", position)
				battle.noise(self, _smash.position, 12.0, "smash", _smash)
			return false
		_smash = null
		work = 0.0
		work_total = 0.0
	var next := _path[_step]
	var to := next - position
	to.y = 0.0
	if not is_drone():
		var ahead := position + to.normalized() * minf(0.75, to.length())
		var s := battle.house.section_near(ahead, 0.3)
		if s and s.state == WallSection.State.BOARDED:
			_smash = s
			return false
		if s and s.is_solid() and to.length() > 0.8 and s.side_of(position) != s.side_of(next):
			_path_goal = Vector3.INF     # the house changed while we walked: look for a new way
			return false
	var speed: float = data["speed"] * speed_scale * (1.75 if run else 1.0)
	var here := battle.house.section_near(position, 0.35)
	if here and here.kind == "window" and here.state != WallSection.State.HOLE and not is_drone():
		speed *= 0.45                   # climbing through
	var step := speed * delta
	moving = true
	running = run
	_still = 0.0
	if to.length() <= step:
		position = Vector3(next.x, 0, next.z)
		_step += 1
	else:
		position += to.normalized() * step
	var aim: Vector3 = orders[0].get("look", Vector3.INF) if busy() and orders[0]["type"] == "move" and not run else Vector3.INF
	if aim != Vector3.INF and position.distance_to(goal) < 4.5:
		_turn(delta, aim, 8.0)          # last meters: keep the gun on what matters
	elif to.length() > 0.05:
		_turn(delta, position + to, 8.0)
	look.play("Run_Gun" if run else "Walk_Shoot", 1.35 if run else 1.15 * speed_scale)
	_feet += step
	if _feet > (1.5 if run else 1.1):
		_feet = 0.0
		if not is_drone():
			battle.sfx.at("step", position, -10.0 if not run else -4.0)
		battle.noise(self, position, 5.0 if is_drone() else (9.0 if run else 3.5), "steps")
	battle.check_mines(self)
	return _step >= _path.size()


## The path that is left, for drawing it on screen.
func path_left() -> PackedVector3Array:
	var out := PackedVector3Array([position])
	for i in range(_step, _path.size()):
		out.append(_path[i])
	return out


func reload_left() -> float:
	return maxf(0.0, _reload)
