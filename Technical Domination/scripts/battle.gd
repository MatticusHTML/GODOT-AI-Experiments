class_name Battle
extends Node3D
## The referee. It knows who is alive, who sees whom, what explodes, and who won.

signal message(words: String, color: Color)        ## lines for the feed on screen
signal thought(words: String)                      ## what the AI commander is thinking
signal contact(who: Operator)                      ## your team spots somebody
signal round_over(you_won: bool, why: String)
signal phase_changed(phase: String)

const BLUE := Color("8fd8ff")
const RED := Color("ff7a6b")

var player_side := "attack"
var phase := "plan"            ## "plan", "prep", "action", "over"
var time := 0.0                ## seconds of game time since the start
var time_left := GameData.ROUND_TIME
var hack := 0.0                ## seconds of hacking done
var prep_speed := 1.0          ## building goes faster in the preparation phase
var enemy_reaction := 0.36     ## how long the AI needs before it shoots (higher = easier)
var enemy_spread := 1.0        ## how badly the AI aims (1 = like you)

var house: House
var effects: Effects
var sfx: Sfx
var fog: Fog
var commander: Commander       ## the AI running the red team
var helper: Commander          ## only in "watch" mode: a second AI that runs your team
var units: Array[Operator] = []
var charges: Array[Dictionary] = []
var mines: Array[Dictionary] = []
var sounds: Array[Dictionary] = []     ## things your team hears but can't see (for drawing)
var ghosts := {}                       ## enemy -> last place your team saw them
var thoughts: PackedStringArray = []
var deaths: PackedStringArray = []     ## who got whom, for the test tool

var _later: Array[Dictionary] = []
var _look_wait := 0.0
var _last_contact := -99.0


## skill: 0 = easy, 1 = normal, 2 = hard. Defenders get a bit more help: attacking has the surprise.
func set_skill(skill: int, side: String) -> void:
	var help: Array = [[0.55, 1.45], [0.36, 1.0], [0.26, 0.8]] if side == "defend" else [[0.36, 1.1], [0.24, 0.72], [0.16, 0.55]]
	enemy_reaction = help[skill][0]
	enemy_spread = help[skill][1]


func setup(side: String, watch_mode := false, skill := 1) -> void:
	player_side = side
	set_skill(skill, side)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	house = House.new()
	add_child(house)
	house.build()
	effects = Effects.new()
	add_child(effects)
	sfx = Sfx.new()
	add_child(sfx)
	fog = Fog.new()
	add_child(fog)
	fog.setup(self)
	var enemy_side := "defend" if side == "attack" else "attack"
	for i in 5:
		_spawn(GameData.BLUE_TEAM[i], 0, side, i)
	for i in 5:
		_spawn(GameData.RED_TEAM[i], 1, enemy_side, i)
	for u in units.duplicate():
		if u.gear.get("drone", 0) > 0:
			var d := _spawn(GameData.DRONE, u.team, u.side, 5)
			d.position = house.free_spot(u.position + Vector3(0.6, 0, -0.9))
	commander = _make_commander(1, enemy_side)
	if watch_mode:
		helper = _make_commander(0, side)


func _make_commander(number: int, side: String) -> Commander:
	var c: Commander = DefendCommander.new() if side == "defend" else AttackCommander.new()
	add_child(c)
	c.setup(self, number)
	return c


## The AI in charge of a team, or null if a human is.
func boss(number: int) -> Commander:
	return commander if number == 1 else helper


func _spawn(data: Dictionary, team: int, side: String, slot: int) -> Operator:
	var u := Operator.new()
	add_child(u)
	u.setup(self, data, team, side, slot)
	units.append(u)
	if side == "attack":
		u.position = house.free_spot(HouseMap.ATTACKER_START + Vector3((slot - 2) * 1.3, 0, 0.6 * (slot % 2)))
		u.facing = PI
	else:
		u.position = house.free_spot(HouseMap.SERVER_AT + Vector3((slot - 2) * 1.1, 0, 1.6 + 0.6 * (slot % 2)))
	u.look.rotation.y = u.facing
	u.shown = team == 0
	u.visible = u.shown
	return u


func begin() -> void:
	if player_side == "attack":
		commander.prepare_instantly()
		_set_phase("plan")
	elif helper:
		helper.prepare_instantly()
		_set_phase("plan")
	else:
		prep_speed = 2.2
		time_left = GameData.PREP_TIME
		_set_phase("prep")
	_look_around()
	fog.refresh()


## Planning is over: the clock starts.
func start_action() -> void:
	if phase in ["plan", "prep"]:
		prep_speed = 1.0
		time_left = GameData.ROUND_TIME
		_set_phase("action")
		commander.start()
		if helper:
			helper.start()


func _set_phase(p: String) -> void:
	phase = p
	phase_changed.emit(p)


func team(number: int, with_drones := false) -> Array[Operator]:
	var out: Array[Operator] = []
	for u in units:
		if u.team == number and (with_drones or not u.is_drone()):
			out.append(u)
	return out


func alive(number: int) -> Array[Operator]:
	return team(number).filter(func(u: Operator) -> bool: return u.alive)


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if phase == "plan":
		return
	time += delta
	if phase != "over":
		time_left -= delta
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.1
		_look_around()
	for u in units:
		if phase == "prep" and u.side == "attack":
			continue
		u.tick(delta)
	_give_room(delta)
	for i in range(_later.size() - 1, -1, -1):
		_later[i]["in"] -= delta
		if _later[i]["in"] <= 0.0:
			var f: Callable = _later[i]["do"]
			_later.remove_at(i)
			f.call()
	for i in range(sounds.size() - 1, -1, -1):
		sounds[i]["age"] += delta
		if sounds[i]["age"] > 1.1:
			sounds.remove_at(i)
	fog.refresh()
	if phase == "prep" and time_left <= 0.0:
		start_action()
	elif phase == "action":
		commander.tick(delta)
		if helper:
			helper.tick(delta)
		if time_left <= 0.0:
			_finish(player_side == "defend", "Time is up. The server is safe.")


## Nobody stands inside somebody else: friends gently push each other apart.
func _give_room(delta: float) -> void:
	for i in units.size():
		var a := units[i]
		if not a.alive or a.is_drone() or a.work > 0.0:
			continue
		for j in units.size():
			var b := units[j]
			if i == j or not b.alive or b.is_drone():
				continue
			var d := a.position - b.position
			var dist := d.length()
			if dist < 0.72:
				var way := d / dist if dist > 0.02 else Vector3(cos(i * 2.4), 0, sin(i * 2.4))
				var to := a.position + way * delta * 1.1
				if house.is_free(house.to_nav(to)) and house.is_free(house.to_nav(to + way * 0.2)):
					a.position = to


func later(seconds: float, what: Callable) -> void:
	_later.append({"in": seconds, "do": what})


# ----------------------------------------------------------------- eyes and ears

func _look_around() -> void:
	for a in units:
		var before := a.seen_enemies
		a.seen_enemies = []
		if not a.alive or a.stunned > 0.0:
			continue
		for b in units:
			if b.team != a.team and b.alive and sees(a, b):
				a.seen_enemies.append(b)
				if a.team == 0 and not before.has(b) and not b.is_drone() and phase == "action":
					if time - _last_contact > 5.0:
						contact.emit(a)
					_last_contact = time
				if boss(a.team):
					boss(a.team).spotted(a, b)
	# show enemies only while somebody on your team sees them
	for e in units:
		if e.team == 0:
			continue
		var visible_now := false
		for a in units:
			if a.team == 0 and a.alive and a.seen_enemies.has(e):
				visible_now = true
		if visible_now:
			e.shown_until = time + 0.35
			ghosts.erase(e)
		var show_it := time < e.shown_until or visible_now or (not e.alive and e.shown)
		if e.shown and not show_it and e.alive and not e.is_drone():
			ghosts[e] = {"at": e.position, "time": time}
		e.shown = show_it
		e.visible = show_it
	for e: Operator in ghosts.keys():
		if time - ghosts[e]["time"] > 14.0 or not e.alive:
			ghosts.erase(e)
	# steel plates and smashed doors stay unknown until your team looks at them
	for s in house.sections:
		if s.shown_state != s.state and team_sees_point(0, s.position):
			s.reveal()
	for m in mines:
		if not m["known"]:
			for a in units:
				if a.team != m["team"] and a.alive and not a.running and a.position.distance_to(m["at"]) < 4.5 \
						and house.clear_line(a.eyes(), m["at"] + Vector3(0, 0.3, 0)):
					m["known"] = true
					house.nav.set_point_solid(house.to_nav(m["at"]), true)   # everyone walks around it now
					if a.team == 0:
						say("%s spots a mine" % a.data["name"], BLUE)
		(m["node"] as Node3D).visible = m["known"] or m["team"] == 0


## Can a see b? Distance, angle and walls all count.
func sees(a: Operator, b: Operator) -> bool:
	var d := b.position - a.position
	var dist := Vector2(d.x, d.z).length()
	if a.is_drone():
		if dist > 7.0:
			return false
	elif dist > GameData.SIGHT_RANGE:
		return false
	elif dist > GameData.FEEL_RANGE:
		if absf(angle_difference(a.facing, atan2(d.x, d.z))) > deg_to_rad(GameData.SIGHT_ANGLE):
			return false
		if b.is_drone() and dist > 5.0:
			return false
	return house.clear_line(a.eyes(), b.eyes(), 1)


func team_sees_point(number: int, p: Vector3) -> bool:
	for a in units:
		if a.team != number or not a.alive:
			continue
		var d := p - a.position
		d.y = 0.0
		var dist := d.length()
		if dist > (7.0 if a.is_drone() else GameData.SIGHT_RANGE):
			continue
		if not a.is_drone() and dist > 2.5 and absf(angle_difference(a.facing, atan2(d.x, d.z))) > deg_to_rad(GameData.SIGHT_ANGLE):
			continue
		# stop just short of the point, it may be a wall itself
		if house.clear_line(a.eyes(), Vector3(p.x, 1.5, p.z) - d.normalized() * 0.45):
			return true
	return false


## Something made a noise. Everybody of the other team in range hears it.
func noise(who: Operator, at: Vector3, reach: float, kind: String, section: WallSection = null) -> void:
	for u in units:
		if u.team == who.team or not u.alive or u.is_drone():
			continue
		if u.position.distance_to(at) < reach:
			if boss(u.team):
				boss(u.team).heard(u, kind, at, section)
			if u.team == 0 and not who.shown:
				for old in sounds:
					if old["who"] == who and old["age"] < 0.45:
						return
				var fuzzy := at + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
				sounds.append({"at": fuzzy, "kind": kind, "age": 0.0, "who": who})
			return


# ---------------------------------------------------------------------- shooting

func bullet(by: Operator, from: Vector3, dir: Vector3, damage: float) -> void:
	var end := from + dir * 30.0
	var wall := house.ray(from, end, 1 | 2)
	if not wall.is_empty():
		end = wall["position"]
	var hit: Operator = null
	var hit_d := from.distance_to(end)
	for u in units:
		if u.team == by.team or not u.alive:
			continue
		var c := u.position - from
		var ahead := Vector2(c.x, c.z).dot(Vector2(dir.x, dir.z).normalized())
		if ahead <= 0.0 or ahead > hit_d + 0.3:
			continue
		var p := from + dir * ahead
		var side_miss := Vector2(p.x - u.position.x, p.z - u.position.z).length()
		var tall := 0.35 if u.is_drone() else 1.75
		if side_miss < 0.36 and p.y > 0.0 and p.y < tall:
			hit = u
			hit_d = ahead
	if hit:
		end = from + dir * hit_d
		var close := clampf(1.25 - hit_d / 40.0, 0.7, 1.15)
		hit.take_hit(damage * close, by.position, by)
	elif not wall.is_empty():
		effects.dust(end)
		if randf() < 0.3:
			sfx.at("bullet_wall", end, -12.0)
	if by.shown or by.team == 0 or team_sees_point(0, end):
		effects.tracer(from, end, Color("ffe6a0") if by.team == 0 else Color("ffab8f"))


func on_hurt(who: Operator, from: Vector3) -> void:
	if boss(who.team):
		boss(who.team).hurt(who, from)


func on_death(who: Operator, by: Operator) -> void:
	sfx.at("fall", who.position)
	deaths.append("%s<%s" % [who.data["name"], by.data["name"] if by else "blast"])
	var killer: String = by.data["name"] if by else "The blast"
	if who.is_drone():
		if who.team == 0:
			say("%s broke your drone" % killer, RED)
	else:
		say("%s  >  %s" % [killer, who.data["name"]], BLUE if who.team == 1 else RED)
		if boss(who.team):
			boss(who.team).lost(who)
	if phase != "action":
		return
	if alive(1).is_empty():
		_finish(true, "The whole red team is down.")
	elif alive(0).is_empty():
		_finish(false, "Your whole team is down.")


func _finish(you_won: bool, why: String) -> void:
	if phase == "over":
		return
	_set_phase("over")
	commander.remember_round()
	round_over.emit(you_won, why)


# ------------------------------------------------------------- walls and gadgets

func wall_job_done(by: Operator, s: WallSection, job: String, from_side: float) -> void:
	match job:
		"reinforce":
			if s.state == WallSection.State.SOFT:
				s.change(WallSection.State.STEEL, by.team == 0)
				sfx.at("steel_done", s.position)
		"board":
			if s.state == WallSection.State.OPEN:
				s.change(WallSection.State.BOARDED, by.team == 0)
				sfx.at("boards_break", s.position, -6.0)
		"charge", "thermite":
			var hard := job == "thermite"
			var box := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.5, 0.7, 0.08) if not hard else Vector3(1.2, 1.1, 0.07)
			box.mesh = b
			box.material_override = House._flat(Color("c8552b") if hard else Color("3b4148"))
			add_child(box)
			box.position = s.spot(from_side, 0.2) + Vector3(0, 0.85, 0)
			box.rotation.y = 0.0 if s.along == Vector3.RIGHT else PI / 2.0
			var lamp := MeshInstance3D.new()
			var l := BoxMesh.new()
			l.size = Vector3(0.12, 0.12, 0.14)
			lamp.mesh = l
			lamp.material_override = Effects.glow(Color("ff3b2e"))
			box.add_child(lamp)
			charges.append({"section": s, "side": from_side, "hard": hard, "team": by.team, "by": by, "node": box})
			sfx.at("beep", s.position)
			if by.team == 0:
				say("%s: charge set on the %s" % [by.data["name"], s.describe()], BLUE)
			if boss(by.team):
				boss(by.team).charge_ready(by, s)


## The big moment: every charge of this team blows, and everybody who waited for GO moves.
func go(number: int) -> void:
	var mine := charges.filter(func(c: Dictionary) -> bool: return c["team"] == number)
	var delay := 0.15
	for c in mine:
		if c["hard"]:
			delay = 1.3      # thermite burns through the steel first
	for c in mine:
		charges.erase(c)
		var s: WallSection = c["section"]
		if c["hard"]:
			sfx.at("thermite", s.position)
			effects.burn(s, delay + 0.1)
			effects.light(s.position + Vector3(0, 1.2, 0), Color("ff9a3a"), 4.0, 5.0, 1.4)
		later(delay, _blow.bind(c))
	if number == 0:
		sfx.play("go")
		say("GO GO GO", Color("ffd84a"))
	for u in units:
		if u.team == number and u.busy() and u.orders[0]["type"] == "hold_go":
			later(delay + 0.35 if not mine.is_empty() else 0.0, func() -> void:
				if u.busy() and u.orders[0]["type"] == "hold_go":
					u._finish_order())


func _blow(c: Dictionary) -> void:
	var s: WallSection = c["section"]
	(c["node"] as Node3D).queue_free()
	var opened: bool = s.state != WallSection.State.BRICK and (s.state != WallSection.State.STEEL or c["hard"])
	var into: float = -c["side"]
	sfx.at("explosion", s.position, 2.0)
	effects.explosion(s.spot(into, 0.3), 1.0 if opened else 0.6)
	if opened:
		var room := s.room_on_side(into)
		var paint: Color = HouseMap.ROOMS[room]["paint"] if room != "" else Color("d8c7a8")
		effects.wall_chunks(s, into, paint)
		s.change(WallSection.State.OPEN if s.kind == "door" else WallSection.State.HOLE)
	else:
		say("Steel! The charge did nothing.", RED if c["team"] == 0 else BLUE)
		s.reveal()
	_blast(s.position, 3.0, 75.0, c["by"], s, into)
	for b in [commander, helper]:
		if b:
			(b as Commander).blast(s, opened, c["team"])
	shake(0.5)


## Hurt and stun people near an explosion. Behind the wall you are safer.
func _blast(at: Vector3, reach: float, damage: float, by: Operator, s: WallSection = null, into := 0.0) -> void:
	for u in units:
		if not u.alive:
			continue
		var d := u.position.distance_to(at)
		var strong := 1.0
		if s and s.side_of(u.position) != into:
			strong = 0.35
		if d < reach * (1.0 if strong == 1.0 else 0.5):
			if strong == 1.0:
				u.stun(1.3)
			if u.team != by.team or d < 1.5:
				u.take_hit(damage * strong * (1.0 - d / (reach * 1.15)), at, by, true)


func smash(by: Operator, s: WallSection) -> void:
	effects.splinters(s)
	sfx.at("boards_break", s.position)
	s.change(WallSection.State.OPEN, by.team == 0 or by.shown)


func place_mine(by: Operator, at: Vector3) -> void:
	var node: Node3D = (load("res://assets/props/Landmine.gltf") as PackedScene).instantiate()
	add_child(node)
	node.position = Vector3(at.x, 0.02, at.z)
	node.scale = Vector3.ONE * 0.8
	node.visible = by.team == 0
	mines.append({"at": Vector3(at.x, 0, at.z), "team": by.team, "by": by, "known": false, "node": node})
	sfx.at("plant", at)


func check_mines(u: Operator) -> void:
	for m in mines:
		if m["team"] != u.team and not u.is_drone() and u.position.distance_to(m["at"]) < 0.75:
			mines.erase(m)
			house.nav.set_point_solid(house.to_nav(m["at"]), false)
			(m["node"] as Node3D).queue_free()
			sfx.at("explosion", m["at"])
			effects.explosion(m["at"], 0.7)
			_blast(m["at"], 2.4, 95.0, m["by"])
			for b in [commander, helper]:
				if b:
					(b as Commander).mine_went_off(m["at"], m["team"])
			shake(0.35)
			return


func throw_flash(by: Operator, at: Vector3) -> void:
	sfx.at("throw", by.position)
	var can: Node3D = (load("res://assets/props/Grenade.gltf") as PackedScene).instantiate()
	add_child(can)
	can.scale = Vector3.ONE * 0.45
	var from := by.position + Vector3(0, 1.4, 0)
	var fly := create_tween()
	fly.tween_method(func(t: float) -> void:
		can.position = from.lerp(at, t) + Vector3(0, sin(t * PI) * 1.1, 0)
		can.rotation.x = t * 9.0, 0.0, 1.0, 0.55)
	later(1.0, func() -> void:
		can.queue_free()
		sfx.at("flashbang", at)
		effects.flash_bang(at)
		for u in units:
			if u.alive and not u.is_drone() and u.position.distance_to(at) < 5.5 and house.clear_line(at + Vector3(0, 1.2, 0), u.eyes()):
				var looking := absf(angle_difference(u.facing, atan2(at.x - u.position.x, at.z - u.position.z))) < 1.9
				if u.team == by.team:
					u.stun(0.5)                       # friends know it is coming and look away
				else:
					u.stun(GameData.STUN_TIME if looking else GameData.STUN_TIME * 0.4))


func hacking(by: Operator, delta: float) -> void:
	if phase != "action":
		return
	if hack == 0.0:
		say("%s is hacking the server!" % by.data["name"], BLUE if by.team == 0 else RED)
		for b in [commander, helper]:
			if b:
				(b as Commander).hack_started(by)
	if fmod(hack, 1.2) < delta:
		sfx.at("hack", by.position, -6.0)
	hack += delta
	if hack >= GameData.HACK_TIME:
		_finish(by.team == 0, "The server is hacked.")


# ------------------------------------------------------------------ small helpers

func say(words: String, color := Color.WHITE) -> void:
	message.emit(words, color)


func think(number: int, words: String) -> void:
	if number == 0:
		return               # only the enemy commander is interesting
	var clock := "%d:%02d" % [int(time_left) / 60, int(time_left) % 60]
	thoughts.append(clock + "  " + words)
	thought.emit(words)


var shake_left := 0.0

func shake(strength: float) -> void:
	shake_left = maxf(shake_left, strength)
