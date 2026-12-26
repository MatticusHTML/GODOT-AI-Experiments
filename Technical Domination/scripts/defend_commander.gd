class_name DefendCommander
extends Commander
## The AI defends: put steel on the walls that matter, spread out, listen, and react.

const ROOM := "S"      ## the server room

var threats := {}      ## wall section -> time we heard work on it
var _roamer: Operator
var _said := {}
var _collapse := false


## Before the round: steel, boards, mines and first positions.
func prepare_instantly() -> void:
	_put_up_steel()
	_board_doors()
	_lay_mines()
	_take_posts()
	for u in team():
		if jobs.has(u):
			u.position = house.free_spot(jobs[u]["at"])
			u.watch = jobs[u]["watch"]
			var d: Vector3 = u.watch - u.position
			u.facing = atan2(d.x, d.z)
			u.look.rotation.y = u.facing


## Score every soft wall of the server room, then put steel on the best ones.
func _put_up_steel() -> void:
	var list: Array[WallSection] = []
	var score := {}
	for s in house.sections:
		if s.state != WallSection.State.SOFT or not s.touches(ROOM):
			continue
		var points := randf_range(0.0, 2.2)              # so it is not the same every time
		if s.is_outside_wall():
			points += 2.0                                # attackers can walk right up to it
		elif s.touches("H"):
			points += 1.0
		points += 3.0 * float(habits["breach"].get(str(s.id), 0))   # you came through here before
		score[s] = points
		list.append(s)
	list.sort_custom(func(a: WallSection, b: WallSection) -> bool: return score[a] > score[b])
	var plates := 0
	for u in team():
		plates += u.gear.get("reinforce", 0)
	plates = mini(plates, 5)
	for i in mini(plates, list.size()):
		list[i].state = WallSection.State.STEEL
		list[i]._apply()       # you only see it once somebody looks at it
	think("Steel on %d walls. Weak spot left: %s." % [plates, list[plates].describe()])
	for s in list.slice(0, plates):
		if habits["breach"].get(str(s.id), 0) > 0:
			think("They blew the %s before. Not again." % s.describe())
			break


func _board_doors() -> void:
	var inside := house.sections.filter(func(s: WallSection) -> bool: return s.kind == "door" and s.state == WallSection.State.OPEN)
	inside.shuffle()
	for s: WallSection in inside.slice(0, 2):
		s.state = WallSection.State.BOARDED
		s._apply()


func _lay_mines() -> void:
	var ways := house.sections.filter(func(s: WallSection) -> bool:
		return s.kind != "wall" and s.is_outside_wall() and not s.touches(ROOM))
	ways.shuffle()
	var left := 0
	for u in team():
		left += u.gear.get("mine", 0)
	for s: WallSection in ways.slice(0, mini(left, 2)):
		var inward := 1.0 if s.room_b != "" else -1.0
		battle.place_mine(team()[0], house.free_spot(s.spot(inward, 1.0)))


## Three people hold the server room, one the room next door, one walks around.
func _take_posts() -> void:
	var people := team()
	if people.is_empty():
		return
	_roamer = people.back()
	var used: Array[Vector3] = []
	var watched := {}
	for u in people:
		if u == _roamer:
			var list := spots_in(["L", "G", "K", "B"].pick_random())
			var at: Vector3 = list.pick_random()
			jobs[u] = {"kind": "roam", "at": at, "watch": Vector3(12, 0, 7), "until": 0.0}
			continue
		var room: String = ROOM if u.slot < 3 else ["B", "K"][u.slot % 2]
		var best := _best_post(room, used, watched)
		jobs[u] = {"kind": "hold", "at": best["at"], "watch": best["watch"], "home": best["at"], "home_watch": best["watch"]}
		used.append(best["at"])
		watched[best["section"]] = watched.get(best["section"], 0) + 1


## Find a good spot in a room: it sees a way in, has cover, and is not next to a wall that may explode.
func _best_post(room: String, used: Array[Vector3], watched: Dictionary) -> Dictionary:
	var best := {"at": HouseMap.SERVER_AT, "watch": Vector3(12, 0, 7), "section": null}
	var best_score := -INF
	var ways := house.sections.filter(func(s: WallSection) -> bool:
		return s.touches(room) and (s.kind != "wall" or s.state == WallSection.State.SOFT))
	for p in spots_in(room):
		for s: WallSection in ways:
			var d := p.distance_to(s.position)
			if d < 2.6 or d > 9.0 or not can_watch(p, s.position):
				continue
			var score := randf_range(0.0, 1.0)
			score += 3.0 if s.kind != "wall" else 1.0
			score -= 3.0 * watched.get(s, 0)
			if has_cover(p, s.position):
				score += 2.0
			for other: WallSection in ways:
				if other.kind == "wall" and p.distance_to(other.position) < 1.6:
					score -= 1.2
			for q in used:
				if p.distance_to(q) < 2.0:
					score -= 4.0
			# standing straight in front of a door is a bad idea, standing at an angle is good
			if absf((p - s.position).normalized().dot(s.along)) > 0.35:
				score += 1.0
			if score > best_score:
				best_score = score
				best = {"at": p, "watch": s.position, "section": s}
	return best


func start() -> void:
	if _roamer and _roamer.alive:
		think("%s roams the %s. The rest holds the server." % [_roamer.data["name"], house.room_name_at(jobs[_roamer]["at"])])


func _run_job(u: Operator) -> void:
	if not jobs.has(u):
		jobs[u] = {"kind": "hold", "at": u.position, "watch": HouseMap.SERVER_AT, "home": u.position, "home_watch": HouseMap.SERVER_AT}
	var job: Dictionary = jobs[u]
	if u.target and job["kind"] != "fall_back":
		return                         # busy shooting
	match job["kind"]:
		"hold":
			send(u, job["at"], job["watch"])
			if job.has("until") and battle.time > job["until"]:
				job["at"] = job["home"]
				job["watch"] = job["home_watch"]
				job.erase("until")
		"roam":
			if send(u, job["at"], job["watch"]) and battle.time > job["until"]:
				var rooms: Array = ["L", "G", "K", "B", "H", "E"]
				var p: Vector3 = spots_in(rooms.pick_random()).pick_random()
				job["at"] = p
				job["watch"] = HouseMap.ATTACKER_START if randf() < 0.5 else Vector3(12, 0, 7)
				job["until"] = battle.time + randf_range(5.0, 9.0)
		"check":
			if send(u, job["at"], job["at"]) or battle.time > job["until"]:
				_back_to_work(u)
		"hunt":
			var e: Operator = job["enemy"]
			if not is_instance_valid(e) or not e.alive or battle.time > job["until"]:
				_back_to_work(u)
			else:
				var at: Vector3 = known[e]["at"]
				if send(u, at, at) :
					_back_to_work(u)
		"fall_back":
			if send(u, job["at"], job["watch"], true) and battle.time > job["until"]:
				_back_to_work(u)
		"rush":
			send(u, job["at"], HouseMap.SERVER_AT)


func _back_to_work(u: Operator) -> void:
	if u == _roamer:
		jobs[u] = {"kind": "roam", "at": u.position, "watch": Vector3(12, 0, 7), "until": battle.time + 3.0}
	else:
		var best := _best_post(ROOM, [], {})
		jobs[u] = {"kind": "hold", "at": best["at"], "watch": best["watch"], "home": best["at"], "home_watch": best["watch"]}


func _plan() -> void:
	# a flank: when attackers are busy somewhere, the roamer comes from behind
	if _roamer and _roamer.alive and jobs.has(_roamer) and jobs[_roamer]["kind"] == "roam" and not _roamer.target:
		var e := known_enemy(HouseMap.SERVER_AT, 5.0)
		if e and _once("flank%d" % int(battle.time / 12.0)):
			jobs[_roamer] = {"kind": "hunt", "enemy": e, "until": battle.time + 14.0}
			think("%s is in the %s. %s, get behind them." % [e.data["name"], house.room_name_at(known[e]["at"]), _roamer.data["name"]])
	var people := team()
	if people.size() == 1 and _once("last"):
		think("%s is the last one. Stay close to the server and wait." % people[0].data["name"])
		jobs[people[0]] = {"kind": "hold", "at": _best_post(ROOM, [], {})["at"], "watch": HouseMap.SERVER_AT, "home": people[0].position, "home_watch": HouseMap.SERVER_AT}


func heard(by: Operator, kind: String, at: Vector3, s: WallSection) -> void:
	if kind in ["charge", "thermite", "smash"] and s:
		if battle.time - threats.get(s, -99.0) < 7.0:
			return
		threats[s] = battle.time
		var word: String = {"charge": "Somebody is at", "thermite": "I hear drilling at", "smash": "They are smashing"}[kind]
		# the two closest people without a fight cover it, from a safe distance
		var free := by_distance(s.position, team().filter(func(u: Operator) -> bool: return u.target == null and u != _roamer))
		var going: Array[Operator] = []
		for u in free.slice(0, 2):
			if _cover_section(u, s):
				going.append(u)
		if going.is_empty():
			think("%s the %s." % [word, s.describe()])
		else:
			think("%s the %s. %s, cover it%s." % [word, s.describe(), names(going), " and stay off the wall" if kind != "smash" else ""])
	elif kind in ["steps", "shots"] and by.target == null and jobs.has(by):
		var job: Dictionary = jobs[by]
		if job["kind"] == "hold" and not job.has("until"):
			job["watch"] = at
			job["until"] = battle.time + 3.0
		elif job["kind"] == "roam":
			jobs[by] = {"kind": "check", "at": at, "until": battle.time + 7.0}
			if _once("steps%d" % int(battle.time / 15.0)):
				think("%s hears %s near the %s. Go look." % [by.data["name"], "steps" if kind == "steps" else "shooting", house.room_name_at(at)])


## Stand where you can see this wall, but not where the blast gets you.
func _cover_section(u: Operator, s: WallSection) -> bool:
	var old: Dictionary = jobs.get(u, {})
	if u.position.distance_to(s.position) > 3.4 and can_watch(u.position, s.position):
		# good spot already: don't move, just turn the gun
		jobs[u] = {"kind": "hold", "at": u.position, "watch": s.position, "home": old.get("home", u.position), "home_watch": old.get("home_watch", s.position), "until": battle.time + 14.0}
		return true
	var best := Vector3.INF
	var best_score := -INF
	var rooms := [ROOM]
	var here := house.room_at(u.position)
	if here != ROOM and here != "":
		rooms.append(here)
	for room: String in rooms:
		if not s.touches(room):
			continue
		for p in spots_in(room):
			var d := p.distance_to(s.position)
			if d < 3.6 or d > 9.0 or not can_watch(p, s.position):
				continue
			var score := -p.distance_to(u.position) + (2.5 if has_cover(p, s.position) else 0.0) + randf()
			for v: Operator in jobs:
				if v != u and v.alive and (jobs[v].get("at", Vector3.INF) as Vector3).distance_to(p) < 1.5:
					score -= 4.0
			if score > best_score:
				best_score = score
				best = p
	if best == Vector3.INF:
		return false
	jobs[u] = {"kind": "hold", "at": best, "watch": s.position, "home": old.get("home", best), "home_watch": old.get("home_watch", s.position), "until": battle.time + 14.0}
	return true


func blast(s: WallSection, opened: bool, by_team: int) -> void:
	super(s, opened, by_team)
	if by_team == me:
		return
	if opened:
		think("Breach! The %s is open. Eyes on the hole." % s.describe())
		for u in team():
			if u.stunned <= 0.0 and u != _roamer and u.position.distance_to(s.position) < 11.0:
				_cover_section(u, s)
	else:
		think("The steel at the %s held." % s.describe())


func mine_went_off(at: Vector3, by_team: int) -> void:
	if by_team == me:
		think("A mine went off in the %s. They are coming that way." % house.room_name_at(at))


func hurt(who: Operator, from: Vector3) -> void:
	# running away in the middle of a duel is how you lose it: only step back when nobody is in our sights
	if who.hp < 45.0 and (who.target == null or who.reload_left() > 0.8) and jobs.has(who) and jobs[who]["kind"] != "fall_back" and _once("back" + who.name):
		# find a spot the shooter can't see
		var best := Vector3.INF
		var best_d := INF
		for room: String in [ROOM, house.room_at(who.position), "H", "B"]:
			for p in spots_in(room):
				var d := p.distance_to(who.position)
				if d > 1.5 and d < best_d and not can_watch(p, from):
					best_d = d
					best = p
		if best != Vector3.INF and best_d < 3.2:
			jobs[who] = {"kind": "fall_back", "at": best, "watch": from, "until": battle.time + 4.0}
			who.go_to(best, true, from)
			think("%s is hurt. Fall back and hold." % who.data["name"])


func hack_started(_by: Operator) -> void:
	if not _collapse:
		_collapse = true
		think("They are on the server! Everybody in, now!")
	for u in team():
		jobs[u] = {"kind": "rush", "at": HouseMap.SERVER_AT + Vector3(randf_range(-1.5, 1.5), 0, 1.6)}


func _once(key: String) -> bool:
	if _said.has(key):
		return false
	_said[key] = true
	return true
