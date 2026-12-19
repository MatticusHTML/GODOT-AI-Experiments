extends SceneTree
## Headless play-through: menu, walking, fighting, blood, guns, cars, crashes, shops, heat, dying, partner swap.
## Run with tests/run_tests.sh flow (on the scratch copy). Prints PASS / FAIL lines.

var fails := 0
var w


func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func wait(t: float) -> void:
	await create_timer(t).timeout


func civ_near(pos: Vector3, calm := false):
	var best = null
	var bd := 1e9
	for n in get_nodes_in_group("actors"):
		if n.get("role") == "civ" and not n.dead and n.in_car == null and not (calm and n.mode in ["flee", "cower", "fight"]):
			var d: float = n.global_position.distance_to(pos)
			if d < bd:
				bd = d
				best = n
	return best


func peace(w) -> void:
	## Clear the heat, send the extra deputies home and calm anyone who is fighting or fleeing.
	w.heat = 0
	for n in get_nodes_in_group("actors"):
		if n.get("role") == "cop" and n.get("cast_id") == "":
			n.queue_free()
		elif n.get("mode") in ["fight", "flee", "cower"] and n.has_method("_calm_down"):
			n._calm_down()


func _run() -> void:
	change_scene_to_file("res://scenes/main_menu.tscn")
	await wait(0.6)
	check(current_scene != null and current_scene.name == "MainMenu", "main menu loads")
	var mus: AudioStreamPlayer = root.get_node("Audio")._music
	var song_len: float = mus.stream.get_length() if mus.stream else 0.0
	check(mus.playing and mus.stream is AudioStreamOggVorbis and mus.stream.loop, "menu theme plays and loops (%.0f s long)" % song_len)
	change_scene_to_file("res://scenes/world.tscn")
	await wait(1.5)
	w = current_scene
	check(not mus.playing or mus.volume_db < -20.0, "menu theme fades out in game")
	check(w != null and w.player != null, "world loads with a player")
	check(w.partner != null and w.partner.cast_id == root.get_node("Game").partner, "partner spawned (%s)" % w.partner.cast_id)
	print("INFO  actors=%d cars=%d critters=%d" % [get_nodes_in_group("actors").size(), get_nodes_in_group("cars").size(), get_nodes_in_group("damageable").size()])
	var p = w.player
	check(p.is_on_floor() or p.global_position.y > 1.0, "player standing on the island (y=%.2f)" % p.global_position.y)

	# walking and running
	var start: Vector3 = p.global_position
	Input.action_press("move_forward")
	await wait(1.5)
	var walked: float = start.distance_to(p.global_position)
	Input.action_press("sprint")
	var s2: Vector3 = p.global_position
	await wait(1.5)
	var ran: float = s2.distance_to(p.global_position)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	check(walked > 2.5 and ran > walked * 1.6, "walks %.1f m, runs %.1f m in 1.5 s" % [walked, ran])
	check(p.stamina < p.max_stamina, "running uses stamina (%.0f)" % p.stamina)

	# partner follows
	await wait(2.0)
	check(w.partner.global_position.distance_to(p.global_position) < 8.0, "partner keeps up (%.1f m)" % w.partner.global_position.distance_to(p.global_position))

	# melee with the bamboo staff
	p.controls_locked = true
	var civ = civ_near(p.global_position)
	civ.global_position = p.global_position + Vector3(0, 0.2, -1.5)
	civ.process_mode = Node.PROCESS_MODE_INHERIT
	p.facing = 0.0
	p.equip("staff")
	var hp0: float = civ.health
	p.attack()
	await wait(0.6)
	check(civ.health < hp0, "bamboo staff hits a local (%.0f -> %.0f)" % [hp0, civ.health])
	var splats := 0
	for n in w.get_children():
		if n is MeshInstance3D and n.mesh is CylinderMesh and (n.mesh as CylinderMesh).height < 0.02:
			splats += 1
	check(splats > 0, "blood on the ground (%d splats)" % splats)
	check(w.heat >= 1, "hitting a local brings heat (%d)" % w.heat)

	# sword and pistol
	p.give_weapon("sword")
	p.equip("sword")
	await wait(0.8)
	var civ1 = civ_near(p.global_position + Vector3(0, 0, -20), true)
	civ1.process_mode = Node.PROCESS_MODE_INHERIT
	var hp1: float = civ1.health
	for attempt in 3:                     # they can dodge out of reach during the wind-up, so allow a retry
		civ1.global_position = p.global_position + Vector3(0, 0.2, -1.5)
		civ1.velocity = Vector3.ZERO
		p.facing = 0.0
		await wait(0.05)
		var swung: bool = p.attack()
		await wait(0.8)
		if civ1.health < hp1 or civ1.dead:
			break
		print("INFO  sword try %d missed: swung %s, player dead %s hp %.0f weapon %s, gap %.1f m, civ mode %s" % [attempt, swung, p.dead, p.health, p.weapon, civ1.global_position.distance_to(p.global_position), civ1.mode])
	check(civ1.health < hp1 or civ1.dead, "sword hits (%.0f -> %.0f)" % [hp1, civ1.health])
	var civ2 = civ_near(p.global_position + Vector3(0, 0, 30))
	civ2.global_position = p.global_position + Vector3(0, 0.2, -8)
	civ2.process_mode = Node.PROCESS_MODE_INHERIT
	await wait(0.1)
	p.give_weapon("pistol", 24)
	p.equip("pistol")
	var hp2: float = civ2.health
	for i in 4:
		p.aim_point = civ2.chest()
		p.attack_cool = 0.0
		p.attack()
		await wait(0.3)
	check(civ2.health < hp2 or civ2.dead, "pistol hits at 8 m (%.0f -> %.0f)" % [hp2, civ2.health])
	check(p.ammo["pistol"] == 20, "pistol uses ammo (%d left)" % p.ammo["pistol"])
	civ2.take_damage(500.0, p.global_position, p)
	await wait(1.0)
	check(civ2.dead and civ2.body.state == "dead", "locals can die")
	var cash := 0
	for pk in w.pickups:
		if is_instance_valid(pk["node"]) and pk["node"].global_position.distance_to(civ2.global_position) < 3.0:
			cash += 1
	check(cash > 0, "they drop cash")

	# deputies come
	await wait(5.0)
	var cops := 0
	for c in get_nodes_in_group("cops"):
		if c is CharacterBody3D and c.get("cast_id") == "":
			cops += 1
	check(cops > 0, "deputies spawn with heat (%d on foot, heat %d)" % [cops, w.heat])
	# clear the heat for the rest of the test
	w.heat = 0
	for c in get_nodes_in_group("cops"):
		if c.get("cast_id") == "":
			c.queue_free()
	p.controls_locked = false

	# shopping
	p.global_position = Vector3(-62, 1.7, -39.5)
	p.thirst = 20.0
	var money0: int = p.money
	w.buy("kwik", {"name": "Soda", "price": 3, "thirst": 35})
	check(p.money == money0 - 3 and p.thirst > 50.0, "buy a soda at the Kwik Stick ($%d, thirst %.0f)" % [p.money, p.thirst])
	await wait(0.5)
	w._update_interact()
	check(w._shop_here == "kwik", "Q shop prompt shows near Big Deb")
	w.buy("bait", {"name": "SMG", "price": 600, "weapon": "smg"})
	check(not p.weapons.has("smg"), "cannot buy what you cannot afford")

	# the gym (clear heat so deputies don't interrupt the set)
	w.heat = 0
	await wait(0.3)
	p.global_position = Vector3(-80, 1.7, 52.5)
	await wait(0.3)
	var str0: float = p.strength
	for attempt in 3:                     # a stray punch or bullet stops a set, so allow a retry
		peace(w)
		p.health = p.max_health
		p.start_workout()
		await wait(4.5)
		if p.strength > str0:
			break
	check(p.strength > str0, "gym raises strength (%.2f -> %.2f)" % [str0, p.strength])

	# cars: get in, drive, crash
	var car = null
	for c in get_nodes_in_group("cars"):
		if c.driver == null and c.model == "sedan" and c.global_position.distance_to(Vector3(84, 1.8, 50)) < 6.0:
			car = c
	check(car != null, "found the parked sedan at the motel")
	p.global_position = car.global_position + car.global_basis.x * -2.0 + Vector3.UP * 0.5
	await wait(0.3)
	w.player_vehicle_key()
	check(p.in_car == car, "F gets you in the car")
	await wait(1.5)
	check(w.partner.in_car == car, "partner hops in as passenger")
	Input.action_press("move_forward")
	await wait(2.5)
	var sp: float = absf(car.speed())
	check(sp > 8.0, "the car drives (%.1f m/s)" % sp)
	Input.action_release("move_forward")
	var h0: float = car.health
	# slam it into the motel wall at speed
	car.global_position = Vector3(62, 1.8, 50)
	car.rotation = Vector3(0, 0, 0)
	car.linear_velocity = Vector3(0, 0, -22)
	await wait(1.0)
	check(car.health < h0, "crashing damages the car (%.0f -> %.0f)" % [h0, car.health])
	car.take_hit(car.health + 5.0, car.global_position, null)
	await wait(1.5)
	check(car.wrecked, "a wrecked car explodes")
	check(p.in_car == null, "you get thrown out of an exploding car")
	await wait(1.0)
	print("INFO  after the blast: health %.0f, dead %s" % [p.health, p.dead])
	if p.dead:
		await wait(5.0)   # wait for the clinic respawn before going on
	w.heat = 0

	# running people over
	var car2 = null
	for c in get_nodes_in_group("cars"):
		if c.driver == null and not c.wrecked and c != car:
			car2 = c
			break
	p.health = p.max_health
	p.global_position = car2.global_position + Vector3(0, 0.5, 3.5)
	await wait(0.2)
	w.player_vehicle_key()
	var civ3 = civ_near(car2.global_position)
	civ3.process_mode = Node.PROCESS_MODE_INHERIT
	civ3.global_position = car2.global_position - car2.global_basis.z * 9.0 + Vector3.UP * 0.3
	var hp3: float = civ3.health
	var car_hp: float = car2.health
	for attempt in 3:                     # they can step out of the way, so allow a retry
		civ3.global_position = car2.global_position - car2.global_basis.z * 7.0 + Vector3.UP * 0.3
		car2.linear_velocity = -car2.global_basis.z * 16.0
		await wait(1.2)
		if civ3.health < hp3:
			break
		car2.linear_velocity = Vector3.ZERO
	check(civ3.health < hp3, "running someone over hurts them (%.0f -> %.0f)" % [hp3, civ3.health])
	check(civ3.body.ragdolling, "and throws them into a ragdoll")
	check(car2.health > car_hp - 2.0, "the car barely notices (%.1f -> %.1f)" % [car_hp, car2.health])
	w.player_vehicle_key()
	await wait(0.5)
	check(p.in_car == null, "F gets you out")

	# hunger and thirst hurt when empty (calm things down first: deputies from the run-over can shoot you)
	w.heat = 0
	if p.dead:
		await wait(5.0)
	await wait(1.0)
	p.health = p.max_health
	p.global_position = Vector3(0, 1.7, 0)
	p.hunger = 0.0
	var hp4: float = p.health
	await wait(2.5)
	check(p.health < hp4, "starving hurts (%.0f -> %.0f)" % [hp4, p.health])
	p.hunger = 80.0

	# dying and waking up at the clinic
	p.take_damage(999.0, p.global_position + Vector3(1, 0, 0), null)
	await wait(1.0)
	check(w.hud.death.visible, "FLATLINED screen shows")
	await wait(5.0)
	check(not p.dead and p.global_position.distance_to(Vector3(95, 1.7, -42)) < 4.0, "you wake up at the clinic")

	# swap partner
	var g = root.get_node("Game")
	var old: String = g.partner
	g.partner = "kay" if old == "sol" else "sol"
	w.apply_settings()
	await wait(0.5)
	check(w.partner.cast_id == g.partner, "partner swap works (%s -> %s)" % [old, w.partner.cast_id])
	g.partner = old

	# voices exist for every line
	var missing := 0
	var f := FileAccess.open("res://data/dialogue.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	for row in data["lines"]:
		if not ResourceLoader.exists(row["file"]):
			missing += 1
	check(missing == 0, "every line has a voice clip (%d lines, %d missing)" % [data["lines"].size(), missing])

	# let the world run for a while with everything going
	var t0 := Time.get_ticks_msec()
	await wait(8.0)
	print("INFO  8 s of play took %d ms real time (headless)" % (Time.get_ticks_msec() - t0))
	print("DONE  %d failed" % fails)
	quit()
