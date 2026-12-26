class_name AttackCommander
extends Commander
## The AI attacks. The plan has four steps:
##   move up  -> two groups walk to two different ways in
##   breach   -> one side plants, both sides report "ready"
##   assault  -> blow the wall, flash, push in from both sides at once
##   hack     -> one hacks, the rest guards

var step := "move up"
var main_wall: WallSection        ## where group A blows a hole
var second_door: WallSection      ## where group B comes in
var side := 1.0                   ## the side of main_wall we stand on
var group_a: Array[Operator] = []
var group_b: Array[Operator] = []
var _spots := {}                  ## operator -> waiting spot
var _planted_at := -1.0
var _started := 0.0
var _go_time := 0.0
var _flash_thrown := false
var _clear_since := -1.0
var _tries := 0
var _drone_saw := {}              ## rooms the drone already told us about


func start() -> void:
	var people := team()
	group_a = [people[1], people[2], people[0]]
	group_b = [people[3], people[4]]
	_pick_entries()
	think("Plan: %s go through the %s. %s come in at the %s." % [names(group_a), main_wall.describe(), names(group_b), second_door.describe()])
	# the drone rolls ahead and tells everybody who is home
	for u in battle.team(me, true):
		if u.is_drone():
			for p: Vector3 in [Vector3(13, 0, 9.5), Vector3(12.6, 0, 7.0), Vector3(12.4, 0, 4.6)]:
				u.go_to(p, false, Vector3.INF, true)


func spotted(by: Operator, enemy: Operator) -> void:
	super(by, enemy)
	var room := house.room_name_at(enemy.position)
	if by.is_drone() and not enemy.is_drone() and not _drone_saw.has(room):
		_drone_saw[room] = true
		think("My drone sees %s in the %s." % [enemy.data["name"], room])


## Score all the ways into the server room.
func _pick_entries() -> void:
	var best := -INF
	for s in house.sections:
		if s.kind != "wall" or s.state == WallSection.State.BRICK or not s.touches("S"):
			continue
		var points := randf_range(0.0, 3.0)
		if s.is_outside_wall():
			points += 1.5                          # no need to fight through the house
		if s.shown_state == WallSection.State.STEEL:
			points -= 1.0                          # possible, but slower and louder
		for e: Operator in known:
			if e.alive and known[e]["at"].distance_to(s.position) < 3.0:
				points -= 1.5                      # somebody is waiting there
		if points > best:
			best = points
			main_wall = s
	side = 1.0 if main_wall.room_b != "S" else -1.0
	best = -INF
	for s in house.sections:
		if s.kind != "door" or not s.touches("S"):
			continue
		var points := s.position.distance_to(main_wall.position) + randf_range(0.0, 2.0)   # come from another angle
		if points > best:
			best = points
			second_door = s
	_planted_at = -1.0
	_flash_thrown = false
	_spots.clear()
	var i := 0
	for u in group_a:
		if i == 0:
			_spots[u] = main_wall.spot(side, 0.75)
		else:
			_spots[u] = house.free_spot(main_wall.spot(side, 0.9 + 0.5 * i, (2.6 + 0.8 * i) * (1.0 if i % 2 else -1.0)))
		i += 1
	var door_side := 1.0 if second_door.room_b != "S" else -1.0
	i = 0
	for u in group_b:
		_spots[u] = house.free_spot(second_door.spot(door_side, 1.3, 1.6 if i == 0 else -1.6))
		i += 1


func _plan() -> void:
	match step:
		"move up":
			_move_up()
		"assault", "hack":
			_assault()


func _move_up() -> void:
	group_a = group_a.filter(func(u: Operator) -> bool: return u.alive)
	group_b = group_b.filter(func(u: Operator) -> bool: return u.alive)
	if _started == 0.0:
		_started = battle.time
	# the breacher plants. If he is gone, the next one takes over.
	var breacher: Operator = null
	for u in group_a + group_b:
		if u.gear.get("charge", 0) + u.gear.get("thermite", 0) > 0:
			breacher = u
			break
	var all_ready := true
	for u in team():
		if u == breacher and _planted_at < 0.0:
			all_ready = false
			if u.target or u.busy():
				continue
			var hard := main_wall.state == WallSection.State.STEEL     # up close you can feel the steel
			if hard and u.gear.get("thermite", 0) == 0:
				think("Steel on the %s and no thermite. New plan." % main_wall.describe())
				_tries += 1
				_pick_entries()
				return
			var kind := "thermite" if hard else ("charge" if u.gear.get("charge", 0) > 0 else "thermite")
			u.order({"type": kind, "section": main_wall, "side": side})
		elif u != breacher:
			if u.target == null and not send(u, _spots.get(u, main_wall.spot(side, 2.5)), main_wall.position if group_a.has(u) else second_door.position):
				all_ready = false
	var waited := battle.time - _planted_at
	if _planted_at > 0.0 and ((all_ready and waited > 1.0) or waited > 14.0):
		think("Everybody ready. GO!" if all_ready else "No time to wait. GO!")
		_launch()
	elif breacher == null or battle.time - _started > 75.0 or battle.time_left < 50.0:
		think("No more waiting. Everybody in through the %s!" % second_door.describe())
		_launch()


func charge_ready(by: Operator, _s: WallSection) -> void:
	_planted_at = battle.time
	think("%s: charge is set. Waiting for %s." % [by.data["name"], names(group_b) if not group_b.is_empty() else "nobody"])


func _launch() -> void:
	battle.go(me)
	step = "assault"
	_go_time = battle.time


func _assault() -> void:
	var people := team()
	if people.is_empty():
		return
	var since := battle.time - _go_time
	# flash first, through the new hole
	if not _flash_thrown and since > 1.5:
		_flash_thrown = true
		for u in people:
			if u.gear.get("flash", 0) > 0 and u.target == null:
				var at := main_wall.spot(-side, 2.6)
				var e := known_enemy(at, 20.0)
				if e and at.distance_to(known[e]["at"]) < 3.0:
					at = known[e]["at"]          # we know where they stand: throw it at their feet
				u.order({"type": "flash", "at": house.free_spot(at)})
				think("%s, flash it." % u.data["name"])
				break
	if since < 2.4:
		return
	var enemy_near := known_enemy(HouseMap.SERVER_AT, 3.5)
	if enemy_near:
		_clear_since = -1.0
	elif _clear_since < 0.0:
		_clear_since = battle.time
	var calm := battle.time - _clear_since if _clear_since > 0.0 else 0.0
	var hacker: Operator = null
	var someone_inside := false
	for u in people:
		if house.room_at(u.position) == "S":
			someone_inside = true
	if (someone_inside and calm > 1.6) or battle.time_left < 25.0:
		hacker = by_distance(HouseMap.SERVER_AT, people)[0]
		if step != "hack":
			step = "hack"
			think("Room is quiet. %s, get on the server. Others guard." % hacker.data["name"])
	var i := 0
	for u in people:
		i += 1
		if u.busy() and u.orders[0]["type"] == "flash":
			continue
		if u == hacker:
			if not u.busy() or u.orders[0]["type"] != "hack":
				u.order({"type": "hack"})
			continue
		if u.busy() and u.orders[0]["type"] == "hack":
			u.clear_orders()
		if u.target or since < 2.4 + 0.45 * i:
			continue
		var e := known_enemy(u.position, 6.0)
		if step == "hack":
			var angle := TAU * i / 5.0
			send(u, HouseMap.SERVER_AT + Vector3(cos(angle) * 2.2, 0, 1.2 + sin(angle)), HouseMap.SERVER_AT + Vector3(cos(angle), 0, sin(angle)) * 8.0)
		elif e:
			send(u, known[e]["at"], known[e]["at"])
		else:
			var inside: Array[Vector3] = [Vector3(-2, 0, 1.4), Vector3(1.4, 0, 2.2), Vector3(0, 0, 1.5), Vector3(2.4, 0, 0.6), Vector3(-0.8, 0, 2.6)]
			send(u, HouseMap.SERVER_AT + inside[i % 5], HouseMap.SERVER_AT + inside[(i + 2) % 5] * 2.0)


func hack_started(by: Operator) -> void:
	if by.team == me:
		think("Hack is running. Hold every door.")


func lost(who: Operator) -> void:
	super(who)
	if who.data["job"] == "Hard breacher" and step == "move up":
		_planted_at = _planted_at if not battle.charges.is_empty() else -1.0
		think("Breacher down. Someone else take the charge.")


func heard(_by: Operator, kind: String, _at: Vector3, s: WallSection) -> void:
	if kind == "reinforce" and s and s == main_wall:
		think("They are putting steel on our wall.")
