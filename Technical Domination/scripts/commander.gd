class_name Commander
extends Node
## The brain of the AI team. This is plain game logic, not a chatbot:
## it only knows what its own people have SEEN or HEARD, and it hands out jobs.
##
## DefendCommander and AttackCommander build on this one.

const HABITS_FILE := "user://habits.json"

var battle: Battle
var me := 1               ## which team we run
var house: House
var jobs := {}            ## operator -> {"kind": ..., ...}
var known := {}           ## enemy -> {"at": place, "time": when we last saw them}
var habits := {"breach": {}}   ## what you did in earlier rounds
var use_habits := true
var _wait := 0.0


func setup(p_battle: Battle, number: int) -> void:
	battle = p_battle
	me = number
	use_habits = use_habits and number == 1
	house = battle.house
	if use_habits and FileAccess.file_exists(HABITS_FILE):
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(HABITS_FILE))
		if read is Dictionary and read.has("breach"):
			habits = read


func prepare_instantly() -> void:
	pass


func start() -> void:
	pass


func tick(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	for u in team():
		if u.stunned <= 0.0:
			_run_job(u)
	_plan()


## Jobs are carried out here (each commander adds its own).
func _run_job(_u: Operator) -> void:
	pass


## The big picture, a few times per second.
func _plan() -> void:
	pass


# --------------------------------------------- things that happen (called by Battle)

func spotted(_by: Operator, enemy: Operator) -> void:
	known[enemy] = {"at": enemy.position, "time": battle.time}


func heard(_by: Operator, _kind: String, _at: Vector3, _section: WallSection) -> void:
	pass


func hurt(_who: Operator, _from: Vector3) -> void:
	pass


func lost(who: Operator) -> void:
	jobs.erase(who)


func charge_ready(_by: Operator, _s: WallSection) -> void:
	pass


func blast(s: WallSection, opened: bool, by_team: int) -> void:
	if by_team != me and opened:
		var key := str(s.id)
		habits["breach"][key] = int(habits["breach"].get(key, 0)) + 1


func mine_went_off(_at: Vector3, _by_team: int) -> void:
	pass


func hack_started(_by: Operator) -> void:
	pass


## Write your habits to disk, so the next round the AI expects them.
func remember_round() -> void:
	if use_habits:
		var f := FileAccess.open(HABITS_FILE, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(habits))


# ------------------------------------------------------------------ small helpers

func think(words: String) -> void:
	battle.think(me, words)

func team() -> Array[Operator]:
	return battle.alive(me)


func names(list: Array) -> String:
	var out: PackedStringArray = []
	for u: Operator in list:
		out.append(u.data["name"])
	return ", ".join(out)


## The freshest enemy we know about (not older than max_age seconds), closest to "near".
func known_enemy(near: Vector3, max_age := 6.0) -> Operator:
	var best: Operator = null
	var best_d := INF
	for e: Operator in known:
		if not e.alive or e.is_drone() or battle.time - known[e]["time"] > max_age:
			continue
		var d := near.distance_to(known[e]["at"])
		if d < best_d:
			best_d = d
			best = e
	return best


func by_distance(p: Vector3, list: Array[Operator]) -> Array[Operator]:
	var out := list.duplicate()
	out.sort_custom(func(a: Operator, b: Operator) -> bool: return a.position.distance_to(p) < b.position.distance_to(p))
	return out


## Free standing spots inside a room, one per meter.
func spots_in(room: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for x in range(1, house.cols * 2):
		for z in range(1, house.rows * 2):
			var p := Vector3(x, 0, z)
			if house.room_at(p) == room and house.is_free(house.to_nav(p)):
				out.append(p)
	return out


## Send someone somewhere, unless they are already on their way.
func send(u: Operator, to: Vector3, look_at_point := Vector3.INF, run := false) -> bool:
	var goal := house.free_spot(to)
	if u.position.distance_to(goal) < 0.45:
		if look_at_point != Vector3.INF:
			u.watch = look_at_point
		return true
	if not u.busy() or u.orders[0]["type"] != "move" or goal.distance_to(u.orders[0]["at"]) > 0.4:
		if u.busy() and u.orders[0]["type"] != "move":
			return false       # let them finish what they are doing
		u.go_to(goal, run, look_at_point)
	return false


## Is there something at waist height next to this spot to hide behind?
func has_cover(p: Vector3, from: Vector3) -> bool:
	var d := (from - p).normalized()
	return not house.clear_line(p + Vector3(0, 0.6, 0), p + Vector3(0, 0.6, 0) + d * 1.3, 2)


func can_watch(p: Vector3, point: Vector3) -> bool:
	var a := p + Vector3(0, 1.5, 0)
	var b := Vector3(point.x, 1.5, point.z)
	return house.clear_line(a, b - (b - a).normalized() * 0.4, 1)
