extends Node3D
## The Keys, live: spawns everyone, runs heat (deputies), shops, the gym and beach, pickups, dying and waking up
## at the clinic, and the little things your partner says.

var scenery: Scenery
var hud: Hud
var player: Player
var partner: Npc
var heat := 0
var cast := {}                 # id -> Npc
var pickups: Array = []        # {node, amount, label}
var _heat_cool := 0.0
var _heat_hit_cool := 0.0
var _kill_cool := 0.0
var _cop_spawn := 0.0
var _lod_t := 0.0
var _island := -2
var _dead_t := -1.0
var _bark_t := 20.0
var _rob_cool := {}
var _interact: Dictionary = {}
var _shop_here := ""
var _rng := RandomNumberGenerator.new()
var _chest_taken := false
var auto_test := "--test" in OS.get_cmdline_user_args()   # test runs: never grab the mouse

const PALETTE := [Color(0.9, 0.25, 0.25), Color(0.25, 0.55, 0.95), Color(0.95, 0.85, 0.3), Color(0.3, 0.8, 0.5),
	Color(0.95, 0.95, 0.95), Color(0.15, 0.15, 0.18), Color(0.95, 0.5, 0.75), Color(0.4, 0.85, 0.9), Color(1.0, 0.55, 0.2), Color(0.55, 0.35, 0.8)]
const SKINS := [Color(1.0, 0.84, 0.68), Color(1.0, 0.8, 0.62), Color(0.96, 0.74, 0.56), Color(0.86, 0.62, 0.44), Color(0.68, 0.46, 0.32), Color(0.48, 0.32, 0.23)]
const IDLES := ["idle", "idle", "idle", "look", "look", "arms", "tired", "dance"]
const SHIRTS := [Color(1, 0.4, 0.4), Color(0.4, 0.8, 1), Color(1, 0.9, 0.4), Color(0.5, 0.9, 0.5), Color(1, 0.6, 0.85),
	Color(0.95, 0.95, 0.95), Color(0.3, 0.3, 0.35), Color(1, 0.6, 0.2), Color(0.6, 0.45, 0.9), Color(0.2, 0.75, 0.7)]


func _ready() -> void:
	_rng.randomize()
	scenery = Scenery.new()
	add_child(scenery)
	scenery.build()
	hud = Hud.new()
	hud.world = self
	add_child(hud)
	hud.minimap.world = self
	hud.bigmap.world = self
	Talk.subtitle.connect(hud.show_subtitle)
	_spawn_player()
	_spawn_partner()
	_spawn_cast()
	_spawn_peds()
	_spawn_cars()
	_spawn_critters()
	_spawn_pickups()
	if not auto_test and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Audio.stop_music()
	hud.show_banner("MANGO KEY")
	var hints: Array[String] = [
		"WASD to move, Shift to run, mouse to look around.",
		"E talks to people, Q opens a shop. Rosa's and the Kwik Stick sell food and drinks.",
		"Watch FOOD and DRINK under the map. Run dry and you start losing health.",
		"Left click attacks, right click aims a gun. 1 to 6 switch weapons. Earl at the dock sells more.",
		"F gets you in a car, or pulls the driver out. Esc for the menu, M for the map.",
	]
	hud.queue_hints(hints)
	get_tree().create_timer(1.5).timeout.connect(func(): Talk.say(partner.cast_id, "greet", null))


# ------------------------------------------------------------------ spawning

func _make_npc(look: Dictionary, nm: String, at: Vector3, role: String) -> Npc:
	var n := Npc.new()
	n.world = self
	n.role = role
	add_child(n)
	n.setup(look, nm)
	n.global_position = at
	n.home = at
	n.facing = _rng.randf() * TAU
	return n


func _spawn_player() -> void:
	player = Player.new()
	player.world = self
	add_child(player)
	player.setup({"shirt": Color(0.2, 0.55, 0.95), "pants": Color(0.2, 0.26, 0.45), "hat": "cap_back",
		"hat_color": Color(0.1, 0.1, 0.12), "glasses": false, "mustache": false, "stripes": true, "shoes": Color(0.95, 0.95, 0.95)}, "Dusty")
	player.global_position = MapData.SPAWN
	player.give_weapon("staff")
	player.equip("fists")
	player.cam_yaw = PI


func _partner_look(id: String) -> Dictionary:
	if id == "kay":
		return {"shirt": Color(1.0, 0.45, 0.75), "pants": Color(0.35, 0.75, 0.95), "hair": "high_pony", "hair_color": Color(0.98, 0.9, 0.55),
			"glasses": true, "glasses_color": Color(1, 0.85, 0.2), "female": true, "extra": "phone", "idle": "phone", "shoes": Color(1, 1, 1)}
	return {"shirt": Color(0.85, 0.1, 0.2), "pants": Color(0.1, 0.1, 0.14), "hair": "ponytail", "hair_color": Color(0.08, 0.05, 0.04),
		"hoops": true, "female": true, "skin": Color(0.86, 0.62, 0.44), "shoes": Color(0.1, 0.1, 0.1)}


func _spawn_partner() -> void:
	var id: String = Game.partner
	partner = _make_npc(_partner_look(id), Talk.display_name(id), player.global_position + Vector3(1.8, 0, 0.8), "partner")
	partner.cast_id = id
	partner.team = "partner"
	partner.speaker = id
	partner.max_health = 150.0
	partner.health = 150.0
	partner.walk_speed = 3.0
	partner.run_speed = 8.4
	partner.give_weapon("pistol", 99999)
	partner.equip("pistol")


func apply_settings() -> void:
	if partner and partner.cast_id != Game.partner:
		var old := partner
		if old.in_car:
			(old.in_car as Car).remove_passenger()
		old.queue_free()
		_spawn_partner()
		get_tree().create_timer(0.6).timeout.connect(func(): Talk.say(partner.cast_id, "greet", null, true))
		hud.notify("%s is riding with you now." % Talk.display_name(Game.partner), Color(1, 0.6, 0.85))


func _spawn_cast() -> void:
	for c in MapData.CAST:
		var p: Vector2 = c["pos"]
		var role := "cop" if c["id"] == "deputy" else "cast"
		var n := _make_npc(c["look"], Talk.display_name(c["id"]), Vector3(p.x, MapData.TOP + 0.1, p.y), role)
		n.cast_id = c["id"]
		n.speaker = c["id"] if c["id"] != "deputy" else "deputy"
		n.shop = c.get("shop", "")
		n.gym = c.get("gym", false)
		var fd := MapData.front_dir(c["face"])
		n.home_facing = atan2(-fd.x, -fd.y)
		n.facing = n.home_facing
		n.island = MapData.island_at(p.x, p.y)
		if c["id"] in ["earl", "gary", "tank", "lou"]:
			n.brave = true
		if c["id"] == "earl":
			n.give_weapon("shotgun", 60)
			n.equip("shotgun")
		elif c["id"] == "gary":
			n.give_weapon("sword")
			n.equip("sword")
		elif c["id"] == "tank":
			n.strength = 1.8
			n.max_health = 180.0
			n.health = 180.0
		elif c["id"] == "deputy":
			n.give_weapon("pistol", 200)
			n.equip("pistol")
			n.add_to_group("cops")
		n.set_meta("chat_voice", n.speaker)
		cast[c["id"]] = n


func cast_node(id: String) -> Node3D:
	return cast.get(id, null)


func _random_look() -> Dictionary:
	var female := _rng.randf() < 0.5
	var look := {"shirt": SHIRTS[_rng.randi() % SHIRTS.size()], "pants": SHIRTS[_rng.randi() % SHIRTS.size()].darkened(0.3),
		"female": female, "stripes": _rng.randf() < 0.2, "belly": _rng.randf() < 0.15,
		"skin": SKINS[_rng.randi() % SKINS.size()]}
	var hats := ["none", "none", "cap", "cap_back", "bucket", "visor", "straw", "cowboy"]
	look["hat"] = hats[_rng.randi() % hats.size()]
	look["hat_color"] = PALETTE[_rng.randi() % PALETTE.size()]
	var hair_cols := [Color(0.1, 0.07, 0.05), Color(0.45, 0.3, 0.15), Color(0.95, 0.85, 0.5), Color(0.8, 0.35, 0.2), Color(0.75, 0.75, 0.75)]
	look["hair_color"] = hair_cols[_rng.randi() % hair_cols.size()]
	if female:
		look["hair"] = ["ponytail", "long", "bun", "high_pony"][_rng.randi() % 4]
		if look["hat"] in ["cowboy"]:
			look["hat"] = "visor"
	else:
		look["hair"] = ["none", "buzz", "buzz", "mohawk"][_rng.randi() % 4]
		look["mustache"] = _rng.randf() < 0.3
		look["beard"] = _rng.randf() < 0.15
	look["glasses"] = _rng.randf() < 0.35
	look["idle"] = IDLES[_rng.randi() % IDLES.size()]
	return look


func _spawn_peds() -> void:
	var counts := [16, 6, 7, 0]
	for isl_i in counts.size():
		var isl: Dictionary = MapData.ISLANDS[isl_i]
		for k in counts[isl_i]:
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * 0.75
			var at := Vector3(isl["c"].x + cos(a) * isl["rx"] * r, MapData.TOP + 0.2, isl["c"].y + sin(a) * isl["rz"] * r)
			if scenery._in_building(Vector2(at.x, at.z), 2.0):
				at.x += 20.0
			var look := _random_look()
			var n := _make_npc(look, "Local", at, "civ")
			n.island = isl_i
			n.brave = _rng.randf() < 0.3
			n.speaker = "scared_f" if look["female"] else "scared_m"
			n.set_meta("chat_voice", "chill_f" if look["female"] else "grumpy")
			if n.brave and _rng.randf() < 0.3:
				n.give_weapon(["staff", "sword", "pistol"][_rng.randi() % 3], 36)
				n.equip(n.weapons[-1])
				n.body.set_weapon("")   # keep it hidden until they fight
			n.timer = _rng.randf_range(0.0, 5.0)


func _spawn_car(model: String, color: Color, at: Vector3, yaw: float) -> Car:
	var c := Car.new()
	c.world = self
	add_child(c)
	c.setup(model, color)
	c.global_position = at
	c.rotation.y = yaw
	return c


func _spawn_cars() -> void:
	var parked := [
		["sedan", Color(0.85, 0.15, 0.15), Vector2(-78, -33), 0.0],
		["pickup", Color(0.3, 0.45, 0.7), Vector2(-46, -34), PI],
		["convertible", Color(0.95, 0.45, 0.7), Vector2(42, 50), PI / 2],
		["sedan", Color(0.95, 0.95, 0.9), Vector2(84, 50), -PI / 2],
		["sedan", Color(0.3, 0.75, 0.5), Vector2(112, -36), 0.0],
		["pickup", Color(0.6, 0.35, 0.2), Vector2(466, 40), PI / 2],
		["convertible", Color(0.2, 0.8, 0.85), Vector2(-430, 66), -PI / 2],
		["cop", Color(0.12, 0.13, 0.16), Vector2(482, -36), 0.0],
		["buggy", Color(1.0, 0.75, 0.1), Vector2(418, 2), PI],
		["buggy", Color(0.4, 0.9, 0.3), Vector2(-392, 72), 0.3],
		["sedan", Color(0.6, 0.5, 0.85), Vector2(-150, 40), 0.0],
	]
	for p in parked:
		_spawn_car(p[0], p[1], Vector3(p[2].x, MapData.TOP + 0.3, p[2].y), p[3])
	# traffic
	var plans := [[0, 0.1], [0, 0.35], [0, 0.6], [0, 0.85], [1, 0.05], [1, 0.3], [1, 0.55], [1, 0.8]]
	for plan in plans:
		var loop: Array = MapData.LOOPS[plan[0]]
		var path := PackedVector3Array()
		for v in loop:
			path.append(Vector3(v.x, MapData.TOP, v.z))
		var seg := int(plan[1] * path.size()) % path.size()
		var a := path[seg]
		var b := path[(seg + 1) % path.size()]
		var at := a.lerp(b, fmod(plan[1] * path.size(), 1.0))
		var yaw := atan2(-(b.x - a.x), -(b.z - a.z))
		var models := ["sedan", "sedan", "pickup", "convertible"]
		var car := _spawn_car(models[_rng.randi() % models.size()], PALETTE[_rng.randi() % PALETTE.size()], at + Vector3.UP * 0.3, yaw)
		car.path = path
		car.path_i = (seg + 1) % path.size()
		car.ai = "traffic"
		car.cruise = _rng.randf_range(10.0, 15.0)
		var look := _random_look()
		var d := _make_npc(look, "Driver", at, "civ")
		d.island = 0 if plan[0] == 0 else 0
		d.speaker = "scared_f" if look["female"] else "scared_m"
		d.set_meta("chat_voice", "chill_f" if look["female"] else "grumpy")
		d.brave = _rng.randf() < 0.3
		car.seat_driver(d)


func _spawn_critters() -> void:
	var plan := [
		["crab", Vector2(-30, 104), 8], ["crab", Vector2(-400, 102), 5], ["crab", Vector2(90, 245), 4],
		["flamingo", Vector2(-360, 40), 8], ["iguana", Vector2(-30, -60), 3], ["iguana", Vector2(120, 10), 2],
		["iguana", Vector2(400, -40), 2], ["gator", Vector2(505, 0), 3],
	]
	for p in plan:
		for k in p[2]:
			var c := Critter.new()
			c.world = self
			add_child(c)
			var at := Vector3(p[1].x + _rng.randf_range(-7, 7), MapData.TOP + 0.2 if p[1] != Vector2(90, 245) else 0.7, p[1].y + _rng.randf_range(-7, 7))
			if p[0] == "gator":
				at = Vector3(505 + cos(k * 2.1) * 9.0, MapData.TOP + 0.2, sin(k * 2.1) * 9.0)
			c.setup(p[0], at)
	for p2 in [Vector3(46, 0, -125), Vector3(90, 0, 245), Vector3(-300, 0, 120)]:
		var pel := Critter.new()
		pel.world = self
		add_child(pel)
		pel.setup("pelican", p2)
		pel._phase = _rng.randf() * TAU
	for d in [Vector3(0, 0, 190), Vector3(-220, 0, -160), Vector3(300, 0, 120)]:
		var dol := Critter.new()
		dol.world = self
		add_child(dol)
		dol.setup("dolphin", d)
		dol._phase = _rng.randf() * 7.0


func _spawn_pickups() -> void:
	for w in MapData.WALLETS:
		_add_cash(Vector3(w.x, MapData.TOP + 0.5, w.y), _rng.randi_range(30, 90), "wallet")


func _add_cash(at: Vector3, amount: int, kind := "cash") -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	if kind == "wallet":
		Stickman.box(Vector3(0.3, 0.08, 0.22), Color(0.45, 0.28, 0.12), root)
	else:
		Stickman.box(Vector3(0.32, 0.12, 0.16), Color(0.35, 0.75, 0.35), root)
	var lbl := Label3D.new()
	lbl.text = "$%d" % amount
	lbl.font_size = 48
	lbl.pixel_size = 0.008
	lbl.outline_size = 10
	lbl.modulate = Color(0.6, 1.0, 0.6)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position.y = 0.5
	lbl.visibility_range_end = 40.0
	root.add_child(lbl)
	pickups.append({"node": root, "amount": amount})


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if player == null:
		return
	_heat_hit_cool = maxf(0.0, _heat_hit_cool - delta)
	_kill_cool = maxf(0.0, _kill_cool - delta)
	_update_death(delta)
	if player.dead:
		return
	_update_interact()
	_update_island()
	_update_heat(delta)
	_update_pickups(delta)
	_update_partner_ride()
	_update_barks(delta)
	_lod_t -= delta
	if _lod_t <= 0.0:
		_lod_t = 0.5
		_update_lod()


func _update_interact() -> void:
	var p := player.global_position
	_interact = {}
	_shop_here = ""
	var prompt := ""
	if player.in_car:
		hud.set_prompt("")
		return
	var best_d := 3.2
	for id in cast:
		var n: Npc = cast[id]
		if n.dead or not is_instance_valid(n):
			continue
		var d := n.global_position.distance_to(p)
		if d < best_d:
			best_d = d
			_interact = {"kind": "talk", "node": n, "voice": n.get_meta("chat_voice", n.speaker)}
			prompt = "[E] Talk to %s" % n.get_display_name()
			if n.shop != "" and n.mode != "flee" and n.mode != "cower" and d < 3.2:
				_shop_here = n.shop
				prompt += "     [Q] " + MapData.SHOPS[n.shop]["title"]
	if _interact.is_empty():
		for g in MapData.GYM_GEAR:
			var gp := Vector3(g["pos"].x, MapData.TOP, g["pos"].y)
			if gp.distance_to(p) < 2.6:
				_interact = {"kind": "gym"}
				prompt = "[E] Work out (makes you hit harder and run longer)"
		for t in MapData.TOWELS:
			var tp := Vector3(t.x, MapData.TOP, t.y)
			if tp.distance_to(p) < 1.8:
				_interact = {"kind": "towel", "pos": tp}
				prompt = "[E] Lie in the sun (heals you)"
		var ch := Vector3(MapData.CHEST.x, 0.6, MapData.CHEST.y)
		if not _chest_taken and ch.distance_to(p) < 2.5:
			_interact = {"kind": "chest"}
			prompt = "[E] Open the old chest"
	if _interact.is_empty():
		for n2 in get_tree().get_nodes_in_group("actors"):
			if n2 is Npc and (n2 as Npc).role == "civ" and not (n2 as Npc).dead and (n2 as Npc).in_car == null and n2.global_position.distance_to(p) < 2.4:
				_interact = {"kind": "talk", "node": n2, "voice": n2.get_meta("chat_voice", "grumpy")}
				prompt = "[E] Say hi"
				break
	var car := _nearest_car(4.0)
	if car and not car.wrecked:
		prompt += ("     " if prompt != "" else "") + ("[F] Pull the driver out" if car.driver and car.driver != player else "[F] Get in")
	if player.activity == "workout":
		prompt = "Working out..."
	elif player.activity == "lie":
		prompt = "Sunbathing. Move to get up."
	hud.set_prompt(prompt)
	if player.controls_locked:
		return
	if Input.is_action_just_pressed("interact") and not _interact.is_empty():
		_do_interact()
	if Input.is_action_just_pressed("shop") and _shop_here != "":
		var keeper: Npc = cast[MapData.SHOPS[_shop_here]["keeper"]]
		Talk.say(keeper.cast_id, "shop", keeper)
		var gun: bool = Weapons.get_info(player.weapon)["kind"] == "gun"
		hud.open_shop(_shop_here, gun and _shop_here != "bait" and _rob_cool.get(_shop_here, 0.0) < Time.get_ticks_msec() / 1000.0)
		if randf() < 0.4 and partner and not partner.in_car and partner.global_position.distance_to(p) < 12.0:
			get_tree().create_timer(1.6).timeout.connect(func(): Talk.say(partner.cast_id, "eat", null))


func _do_interact() -> void:
	match _interact["kind"]:
		"talk":
			var n: Npc = _interact["node"]
			var voice: String = _interact["voice"]
			if n.role == "civ":
				if not Talk.say(voice, "chat", n):
					return
			else:
				Talk.say(voice, "chat", n)
			n.body.talking = true
			get_tree().create_timer(2.5).timeout.connect(func():
				if is_instance_valid(n):
					n.body.talking = false)
		"gym":
			player.start_workout()
		"towel":
			player.global_position = _interact["pos"] + Vector3.UP * 0.1
			player.lie_down()
		"chest":
			_chest_taken = true
			player.money += 300
			Audio.play("cash")
			hud.notify("+$300  Somebody's buried treasure. Finders keepers.", Color(0.6, 1, 0.6))


func _nearest_car(reach: float) -> Car:
	var best: Car = null
	var best_d := 999.0
	for c in get_tree().get_nodes_in_group("cars"):
		var car := c as Car
		var d := car.global_position.distance_to(player.global_position) - float(car.spec["len"]) * 0.45
		if d < reach and d < best_d:
			best_d = d
			best = car
	return best


func player_vehicle_key() -> void:
	if player.dead or player.controls_locked:
		return
	if player.in_car:
		var car: Car = player.in_car
		var fast := absf(car.speed()) > 9.0
		car.remove_driver()
		Audio.play_at("door", player.global_position, -4.0)
		if fast:
			player.take_damage(12.0, player.global_position + car.linear_velocity, null, 0.5, 6.0)
			hud.notify("You bailed out at speed. Ouch.")
		return
	var c := _nearest_car(4.0)
	if c == null:
		return
	if c.wrecked:
		hud.notify("That car is toast.")
		return
	if c.flooded:
		hud.notify("The engine is full of seawater.")
		return
	if c.driver:
		var d := c.remove_driver()
		c.ai = ""
		c.siren_on = false
		d.knock = (d.global_position - c.global_position).normalized() * 5.0 + Vector3.UP * 2.0
		d.take_damage(4.0, player.global_position, player, 0.3, 4.0)
		d.role = "civ" if d.role != "cop" else "cop"
		if d.role == "civ":
			d.mode = "fight" if d.brave else "flee"
			d.target = player
			d.timer = 8.0
		Talk.say("dusty", "carjack", null)
		add_heat(2 if c.model == "cop" else 1, "carjack")
	if c.passenger and c.passenger != partner:
		c.remove_passenger()
	c.seat_driver(player)
	Audio.play_at("door", c.global_position, -4.0)


func _update_island() -> void:
	var p := player.in_car.global_position if player.in_car else player.global_position
	var i := MapData.island_at(p.x, p.z, -12.0)
	if i != _island:
		if i >= 0:
			hud.show_banner(MapData.ISLANDS[i]["name"].to_upper())
		elif absf(p.z - MapData.HIGHWAY_Z) < 7.0:
			hud.show_banner("OVERSEAS HIGHWAY")
		_island = i


func _update_pickups(delta: float) -> void:
	var p := player.global_position
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		var n: Node3D = pk["node"]
		if not is_instance_valid(n):
			pickups.remove_at(i)
			continue
		n.rotation.y += delta * 2.0
		if player.in_car == null and n.global_position.distance_to(p) < 1.6:
			player.money += pk["amount"]
			Audio.play("pickup")
			hud.notify("+$%d" % pk["amount"], Color(0.6, 1, 0.6))
			n.queue_free()
			pickups.remove_at(i)


func _update_partner_ride() -> void:
	if partner == null:
		return
	if partner.in_car and partner.in_car != player.in_car:
		(partner.in_car as Car).remove_passenger()


func _update_barks(delta: float) -> void:
	_bark_t -= delta
	if _bark_t > 0.0:
		return
	_bark_t = _rng.randf_range(25.0, 45.0)
	if player.in_car and partner and partner.in_car == player.in_car and absf((player.in_car as Car).speed()) > 18.0:
		Talk.say(partner.cast_id, "car", null)


func crash_bark(_jolt: float) -> void:
	if partner and partner.in_car == player.in_car and randf() < 0.7:
		Talk.say(partner.cast_id, "crash", null)
	else:
		Talk.say("dusty", "crash", null)


func _update_lod() -> void:
	var p := player.global_position if player.in_car == null else player.in_car.global_position
	for n in get_tree().get_nodes_in_group("actors"):
		if n == player or n == partner:
			continue
		var a := n as Actor
		if a.in_car:
			continue
		var far := a.global_position.distance_to(p) > 150.0
		a.process_mode = Node.PROCESS_MODE_DISABLED if far else Node.PROCESS_MODE_INHERIT
		a.visible = not far
		if a.dead and a._dead_time > 45.0 and a.global_position.distance_to(p) > 40.0:
			a.queue_free()


# ------------------------------------------------------------------ crime and the sheriff

func add_heat(amount: int, _why := "") -> void:
	var before := heat
	heat = clampi(heat + amount, 0, 5)
	_heat_cool = 0.0
	if before == 0 and heat > 0:
		hud.notify("The sheriff's on to you. Lose them!", Color(1, 0.4, 0.4))
		if partner and randf() < 0.8:
			Talk.say(partner.cast_id, "cops", null)
		else:
			Talk.say("dusty", "cops", null)


func noise(pos: Vector3, radius: float, source: Node) -> void:
	## Something loud or violent happened: locals nearby run.
	for n in get_tree().get_nodes_in_group("actors"):
		if n is Npc and n != source:
			var npc := n as Npc
			if npc.dead or npc.in_car or npc.process_mode == Node.PROCESS_MODE_DISABLED:
				continue
			if npc.global_position.distance_to(pos) < radius:
				npc.scare(pos)


func player_fired() -> void:
	if heat == 0:
		for n in get_tree().get_nodes_in_group("actors"):
			if n is Npc and not (n as Npc).dead and (n as Npc).role != "partner" and n.global_position.distance_to(player.global_position) < 35.0:
				add_heat(1, "shooting")
				return


func violence(attacker: Node, victim: Node) -> void:
	var by_player := attacker == player or (attacker is Car and (attacker as Car).driver == player)
	if not by_player or victim == partner:
		return
	if victim is Npc and (victim as Npc).role == "cop":
		if _heat_hit_cool <= 0.0:
			_heat_hit_cool = 3.0
			add_heat(1 if heat >= 2 else 2, "cop")
	elif _heat_hit_cool <= 0.0:
		_heat_hit_cool = 5.0
		add_heat(1, "assault")


func npc_died(n: Npc) -> void:
	var by_player := n.last_attacker == player or (n.last_attacker is Car and (n.last_attacker as Car).driver == player)
	if by_player and _kill_cool <= 0.0:
		_kill_cool = 4.0
		add_heat(1, "kill")
	var amount := _rng.randi_range(5, 45) if n.role == "civ" else _rng.randi_range(40, 120)
	_add_cash(n.global_position + Vector3(0.6, 0.4, 0.3), amount)


func player_hurt(_amount: float, _attacker: Node) -> void:
	pass


func partner_foe(p: Npc) -> Node3D:
	## Who your partner should shoot at: whoever is hurting you or them, or deputies when you have heat.
	var best: Node3D = null
	var best_d := 30.0
	for n in get_tree().get_nodes_in_group("actors"):
		if n == player or n == p or not (n is Npc):
			continue
		var npc := n as Npc
		if npc.dead or npc.in_car:
			continue
		var hostile := (npc.mode == "fight" and (npc.target == player or npc.target == p or npc.target == player.in_car))
		if npc.role == "cop" and heat > 0:
			hostile = true
		if (player.last_attacker == npc or p.last_attacker == npc) and npc.mode != "flee":
			hostile = true
		if not hostile:
			continue
		var d := npc.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = npc
	return best


func car_attacked(_car: Car, _attacker: Node) -> void:
	pass


func explosion_at(pos: Vector3, from_car: Car) -> void:
	for n in get_tree().get_nodes_in_group("damageable"):
		if n == from_car or not is_instance_valid(n):
			continue
		var d: float = (n as Node3D).global_position.distance_to(pos)
		if d < 7.0:
			var dmg := 70.0 * (1.0 - d / 7.0) + 10.0
			if n is Car:
				(n as Car).take_hit(dmg * 0.6, pos, from_car)
			else:
				if n is Actor and d < 5.5:
					var away: Vector3 = (n as Node3D).global_position - pos
					away.y = 0.0
					var push := 9.0 * (1.0 - d / 7.0) + 2.5
					(n as Actor).ragdoll(away.normalized() * push + Vector3.UP * (push * 0.6 + 2.5))
				n.take_damage(dmg, pos, from_car, 1.8, 10.0)
	noise(pos, 60.0, null)


func _update_heat(delta: float) -> void:
	var cops := get_tree().get_nodes_in_group("cops")
	if heat <= 0:
		_despawn_cops(cops)
		return
	# seen by a deputy? then the heat stays
	var target_pos := player.global_position if player.in_car == null else player.in_car.global_position
	var seen := false
	for c in cops:
		if c is Actor and not (c as Actor).dead and (c as Actor).global_position.distance_to(target_pos) < 40.0:
			seen = true
			break
		if c is Car and not (c as Car).wrecked and (c as Car).global_position.distance_to(target_pos) < 45.0:
			seen = true
			break
	if seen:
		_heat_cool = 0.0
	else:
		_heat_cool += delta
		if _heat_cool > 16.0:
			heat -= 1
			_heat_cool = 9.0
			if heat == 0:
				hud.notify("You lost them. Heat's off.", Color(0.6, 1, 0.6))
	_cop_spawn -= delta
	if _cop_spawn > 0.0:
		return
	_cop_spawn = 3.0
	var foot := 0
	var cars := 0
	for c in cops:
		if c is Actor and not (c as Actor).dead:
			foot += 1
		elif c is Car and not (c as Car).wrecked:
			cars += 1
	if foot < mini(1 + heat * 2, 10):
		_spawn_cop_on_foot(target_pos)
	if heat >= 3 and cars < mini(heat - 2, 2):
		_spawn_cop_car(target_pos)


func _land_point_near(center: Vector3, dmin: float, dmax: float) -> Vector3:
	for tries in 20:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(dmin, dmax)
		var p := center + Vector3(cos(a) * d, 0, sin(a) * d)
		if MapData.island_at(p.x, p.z, 10.0) >= 0 and not scenery._in_building(Vector2(p.x, p.z), 2.0):
			return Vector3(p.x, MapData.TOP + 0.3, p.z)
	return Vector3.INF


func _cop_look() -> Dictionary:
	return {"shirt": Color(0.75, 0.68, 0.5), "pants": Color(0.2, 0.25, 0.2), "hat": "cop", "hat_color": Color(0.3, 0.3, 0.2),
		"glasses": _rng.randf() < 0.5, "extra": "badge", "mustache": _rng.randf() < 0.4, "hair_color": Color(0.2, 0.15, 0.1)}


func _make_cop(at: Vector3) -> Npc:
	var c := _make_npc(_cop_look(), "Deputy", at, "cop")
	c.speaker = "deputy"
	c.cast_id = ""
	c.add_to_group("cops")
	c.walk_speed = 3.0
	c.run_speed = 7.6
	if heat >= 4:
		c.give_weapon("shotgun", 80)
		c.equip("shotgun")
	elif heat >= 2:
		c.give_weapon("pistol", 200)
		c.equip("pistol")
	c.island = maxi(0, MapData.island_at(at.x, at.z))
	return c


func _spawn_cop_on_foot(near: Vector3) -> void:
	var at := _land_point_near(near, 45.0, 70.0)
	if at == Vector3.INF:
		return
	_make_cop(at)


func _spawn_cop_car(near: Vector3) -> void:
	# start on the highway, some way off
	var x := near.x + (90.0 if _rng.randf() < 0.5 else -90.0)
	x = clampf(x, -490.0, 540.0)
	var at := Vector3(x, MapData.TOP + 0.4, MapData.HIGHWAY_Z + 2.2)
	var car := _spawn_car("cop", Color(0.12, 0.13, 0.16), at, PI / 2 if x > near.x else -PI / 2)
	car.add_to_group("cops")
	var d := _make_cop(at + Vector3.UP * 3.0)
	car.seat_driver(d)
	car.ai = "chase"
	car.chase_target = player
	car.siren_on = true
	car.set_meta("spawned", true)


func _despawn_cops(cops: Array) -> void:
	for c in cops:
		if not is_instance_valid(c):
			continue
		if c is Car:
			var car := c as Car
			car.siren_on = false
			if car.driver and car.ai == "chase":
				car.ai = ""
				var d := car.remove_driver()
				d.mode = "wander"
			if car.has_meta("spawned") and car.global_position.distance_to(player.global_position) > 120.0 and player.in_car != car:
				car.queue_free()
		elif c is Npc and (c as Npc).cast_id == "" and (c as Npc).global_position.distance_to(player.global_position) > 90.0:
			c.queue_free()


func _physics_process(_delta: float) -> void:
	# cop cars: when close and you are on foot, the deputy gets out
	for c in get_tree().get_nodes_in_group("cops"):
		if c is Car:
			var car := c as Car
			car.chase_target = player.in_car if player.in_car else player
			if car.ai == "chase" and player.in_car == null and car.driver and car.global_position.distance_to(player.global_position) < 15.0 and absf(car.speed()) < 3.0:
				car.ai = ""
				var d := car.remove_driver()
				if d:
					d.mode = "fight"


# ------------------------------------------------------------------ shops

func buy(shop_id: String, item: Dictionary) -> void:
	var keeper: Npc = cast[MapData.SHOPS[shop_id]["keeper"]]
	if item.get("rob", false):
		_rob(shop_id, keeper)
		return
	if item.has("weapon") and player.weapons.has(item["weapon"]):
		hud.notify("You already have one.")
		return
	if player.money < item["price"]:
		hud.notify("Not enough cash.", Color(1, 0.5, 0.5))
		Talk.say("dusty", "broke", null)
		Audio.play("empty")
		return
	player.money -= item["price"]
	Audio.play("cash", -4.0)
	if item.has("weapon"):
		player.give_weapon(item["weapon"])
		player.equip(item["weapon"])
		hud.notify("Got a %s. Press %d to pull it out." % [item["name"], Weapons.ORDER.find(item["weapon"]) + 1], Color(1, 0.85, 0.4))
		return
	if item.get("ammo", false):
		var any := false
		for w in player.weapons:
			if Weapons.get_info(w)["kind"] == "gun":
				player.ammo[w] = player.ammo.get(w, 0) + int(Weapons.get_info(w)["clip"]) * 2
				any = true
		hud.notify("Ammo topped up." if any else "You have no guns yet. Earl keeps your money anyway.")
		return
	player.hunger = clampf(player.hunger + item.get("hunger", 0), 0, 100)
	player.thirst = clampf(player.thirst + item.get("thirst", 0), 0, 100)
	player.health = clampf(player.health + item.get("health", 0), 1, player.max_health)
	if item.get("stamina", 0) > 0:
		player.energy += item["stamina"]
		player.stamina = player.max_stamina
	if item.get("drunk", 0) > 0:
		player.drunk += item["drunk"]
	var drink: bool = item.get("thirst", 0) > item.get("hunger", 0)
	Audio.play("drink" if drink else "eat", -2.0)
	if randf() < 0.5:
		Talk.say("dusty", "drink" if drink else "eat", null)
	hud.notify("%s  (-$%d)" % [item["name"], item["price"]])


func _rob(shop_id: String, keeper: Npc) -> void:
	var take := _rng.randi_range(90, 240)
	player.money += take
	_rob_cool[shop_id] = Time.get_ticks_msec() / 1000.0 + 180.0
	Audio.play("cash")
	if keeper.cast_id == "deb":
		Talk.say("deb", "robbed", keeper, true)
	keeper.mode = "cower"
	keeper.timer = 10.0
	add_heat(2, "robbery")
	hud.notify("+$%d from the register. That'll bring the sheriff." % take, Color(1, 0.8, 0.4))


# ------------------------------------------------------------------ dying

func _update_death(delta: float) -> void:
	if player.dead and _dead_t < 0.0:
		_dead_t = 0.0
		var bill := mini(100, player.money)
		hud.show_death("The Stick Keys Clinic patched you up.  Bill: $%d" % bill)
		player.controls_locked = true
	if _dead_t >= 0.0:
		_dead_t += delta
		if _dead_t > 4.5:
			_dead_t = -1.0
			_respawn()


func _respawn() -> void:
	player.money -= mini(100, player.money)
	player.dead = false
	player.health = player.max_health
	player.hunger = maxf(player.hunger, 60.0)
	player.thirst = maxf(player.thirst, 60.0)
	player.drunk = 0.0
	player.collision_layer = 2
	player.collision_mask = 1 | 2 | 4
	player.add_to_group("damageable")
	player.body.build(player.look)
	player.body.set_weapon(player.weapon)
	player.global_position = MapData.CLINIC_DOOR
	player.velocity = Vector3.ZERO
	player.knock = Vector3.ZERO
	player.controls_locked = false
	player.cam_yaw = 0.0
	heat = 0
	_heat_cool = 0.0
	hud.hide_death()
	if partner:
		if partner.in_car:
			(partner.in_car as Car).remove_passenger()
		partner.global_position = MapData.CLINIC_DOOR + Vector3(2, 0, 1)
		partner.health = partner.max_health
		partner.mode = "idle"
		partner.body.state = "idle"
