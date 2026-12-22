extends SceneTree
## Headless play-through: checks the data and art load, every screen opens, and the autopilot can
## finish Mission 1 and Mission 2 (with no damage) and fly around in Free Fly.

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


func _run() -> void:
	await create_timer(0.3).timeout
	var game := root.get_node("Game")
	check(game.characters.size() == 17, "17 characters loaded")
	var missing := []
	for c in game.characters:
		for n in [1, 2]:
			if load(game.voice_path(c.id, n)) == null:
				missing.append("%s voice %d" % [c.id, n])
		if game.portrait(c.id) == null:
			missing.append(c.id + " portrait")
		if game.ship_art(c.id) == null:
			missing.append(c.id + " ship art")
		var ship: Node3D = load("res://scripts/ship_builder.gd").build(c.id)
		var fx = ship.get_node_or_null("ShipFX")
		if fx == null or fx.flames.is_empty() or fx.muzzles.size() < 2:
			missing.append(c.id + " Blender ship (flames + muzzles)")
		ship.free()
		for moment in ["start", "warn", "kill", "tail", "hurry", "saved", "nice", "lead_hurt", "retreat", "boss", "win", "lead_down",
				"takeoff", "brood_sight", "null_sight", "trash_brood", "trash_null"]:
			if game.chatter_text(c.id, moment) == "":
				missing.append("%s chatter text %s" % [c.id, moment])
			if load(game.chatter_voice(c.id, moment)) == null:
				missing.append("%s chatter voice %s" % [c.id, moment])
	for m in ["menu_command", "menu_arcade", "menu_hangar", "menu_deep"]:
		if load("res://assets/menus/%s.webp" % m) == null:
			missing.append(m)
	for sid in game.speakers:
		if game.portrait(sid) == null:
			missing.append(sid + " portrait")
		for moment in game.speakers[sid].lines:
			if load(game.chatter_voice(sid, moment)) == null:
				missing.append("%s voice %s" % [sid, moment])
	var units = load("res://scripts/units.gd")
	for uid in units.UNITS:
		var un: Node3D = units.build(uid)
		if un == null or un.get_child_count() < 1:
			missing.append("unit " + uid)
		else:
			un.free()
	for b in ["hive_tyrant", "arbiter"]:
		var bn: Node3D = units.build(b)
		if units.markers(bn, "Core_").size() != 4:
			missing.append(b + " needs 4 Core_ markers")
		bn.free()
	check(missing.is_empty(), "all voices, 272 radio lines, 3 speakers, portraits, ship art, Blender ships, 32 enemy units and menu art load " + str(missing))
	check(units.of_faction("brood").size() >= 16 and units.of_faction("null").size() >= 16, "both factions have 16 units (10 ships, 3 land vehicles, 3 turrets)")
	check(load("res://assets/music/menu.ogg") != null and load("res://assets/music/mission.ogg") != null, "both songs load")

	# every pilot has their own weapon: it is named in characters.json, fires, builds its shots, and is fair
	var weapons = load("res://scripts/weapons.gd")
	var bad_weapons := []
	var weapon_names := {}
	for c in game.characters:
		var wp: Dictionary = weapons.TABLE.get(c.id, {})
		if wp.is_empty() or str(c.ship.get("weapon", {}).get("name", "")) != str(wp.get("name", "?")):
			bad_weapons.append(c.id + " has no weapon, or characters.json names it differently")
			continue
		weapon_names[wp.name] = true
		var wship: Node3D = load("res://scripts/ship_builder.gd").build(c.id)
		root.add_child(wship)
		var wgun = weapons.Gun.new(c.id, wship)
		var volley: Array = wgun.step(0.016, true, 0.1)
		if volley.is_empty() or wgun.sfx.is_empty() or not root.get_node("Audio")._sfx.has(wgun.sfx[0]):
			bad_weapons.append(c.id + " does not fire, or has no sound")
		for s in volley:
			var l: Dictionary = wgun.launch(root, s, Vector3.FORWARD, Vector3.ZERO, "player")
			weapons.move(l, 0.016, [])
			if l.node.get_child_count() < 1 or l.damage < 1 or l.pos.z >= l.prev.z:
				bad_weapons.append(c.id + " shot is empty, harmless or does not fly forward")
			l.node.free()
		var power: float = weapons.power(c.id)
		if power < 1.4 or power > 2.2:
			bad_weapons.append("%s damage per fire gap is %.2f (the old twin laser was 2)" % [c.id, power])
		wship.free()
	check(bad_weapons.is_empty() and weapon_names.size() == 17, "all 17 pilots have their own weapon: named, with a sound, builds its shots, fair damage " + str(bad_weapons))

	# an old save that remembers another menu design, and the old flip keys, must not bring that design back
	game.save_settings()
	var cfg := ConfigFile.new()
	cfg.load(game.SETTINGS_PATH)
	cfg.set_value("ui", "menu_style", 2)
	cfg.save(game.SETTINGS_PATH)
	game._load_settings()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await frames(10)
	var seen := [current_scene.bg.texture.resource_path.get_file()]
	for key in [KEY_TAB, KEY_1, KEY_2, KEY_3, KEY_4]:
		var press := InputEventKey.new()
		press.physical_keycode = key
		press.pressed = true
		Input.parse_input_event(press)
		await frames(4)
		seen.append(current_scene.bg.texture.resource_path.get_file())
	check(seen.all(func(x): return x == "menu_command.webp"), "Command Deck is the only main menu, whatever was saved or pressed " + str(seen))
	check(current_scene.buttons.size() == 5, "main menu has its 5 items")
	game.save_settings()
	cfg = ConfigFile.new()
	cfg.load(game.SETTINGS_PATH)
	check(not cfg.has_section_key("ui", "menu_style"), "the old menu choice is gone from the save")

	change_scene_to_file("res://scenes/roster.tscn")
	await frames(10)
	check(current_scene.tiles.size() == 17, "roster shows 17 pilots")

	game.unlocked = 1
	change_scene_to_file("res://scenes/briefing.tscn")
	await frames(10)
	check(current_scene.buttons.size() == 3 and "locked" in current_scene.buttons[1].text, "briefing: 3 choices, Mission 2 locked at first")

	# squad select: it opens empty, and filling, swapping and random fill keep the squad valid
	# (tests/squad_test.gd drives the same screen with real mouse and keyboard events)
	game.mission_id = 1
	change_scene_to_file("res://scenes/squad_select.tscn")
	await frames(10)
	var sq := current_scene
	check(sq.picks == ["", "", "", ""] and sq.launch_btn.disabled, "squad select opens empty, with launch locked")
	for id in ["rhys", "zuzu", "nine", "grek"]:
		sq.pick(id)
	check(sq.picks == ["rhys", "zuzu", "nine", "grek"], "squad select fills commander + 3 allies in order " + str(sq.picks))
	sq.set_active(1)
	sq.pick("rhys")
	check(sq.picks[0] == "zuzu" and sq.picks[1] == "rhys", "picking someone already in the squad swaps the spots")
	sq.random_fill()
	check(sq._complete() and sq.picks[0] == "zuzu" and not sq.picks.slice(1, 4).has("zuzu"), "random keeps the commander and gives a full squad")
	sq.picks = ["mars", "selk", "hattie", "pixel"]
	sq._refresh()
	sq.launch()
	await frames(10)
	check(game.pilot == "mars" and game.squad == ["selk", "hattie", "pixel"] and current_scene.name == "Mission", "launch saves the squad and starts the mission")

	for m in [1, 2]:
		game.mission_id = m
		if m == 2:
			game.set_squad("typo", ["ines", "ozzo", "vexra"])
		change_scene_to_file("res://scenes/mission.tscn")
		await frames(5)
		var ms := current_scene
		ms.autopilot = true
		ms.god = true
		var saw_boss := false
		var saw_chase := false
		var saw_intro: bool = ms.in_intro
		var n := 0
		while not ms.done and n < 60 * 420:
			await physics_frame
			n += 1
			if n == 60 * 30:
				check(not ms.in_intro and ms.dist > 200.0, "mission %d: the takeoff cutscene ends and the squad is flying" % m)
			if not ms.boss.is_empty():
				saw_boss = true
			for w in ms.wingmen:
				if not w.chased_by.is_empty():
					saw_chase = true
		print("INFO  mission %d: %.0f s, kills %d, hits %d/%d shots, rings %d/%d, lines said %d" % [m, n / 60.0, ms.kills, ms.hits, ms.shots * 2, ms.rings_passed, ms.rings_total, ms.comm.lines_said])
		check(ms.done, "mission %d reaches the results screen" % m)
		check(saw_boss and ms.boss.dead, "mission %d boss appears and is beaten" % m)
		check(saw_chase, "mission %d has a wingman chased" % m)
		check(ms.kills >= 10, "mission %d autopilot shot down 10+ enemies" % m)
		check(ms.rings_passed >= ms.rings_total - 1 and ms.rings_total > 0, "mission %d rings can be flown through" % m)
		check(ms.comm.lines_said >= 6, "mission %d radio chatter played" % m)
		check(game.unlocked >= m + 1, "mission %d unlocks the next one" % m)
		check(saw_intro, "mission %d starts with the takeoff cutscene" % m)
		var want: Array = ["ground", "turret", "carrier", "chaser", "boss_core"] + (["gate"] if m == 2 else [])
		var miss: Array = want.filter(func(k): return not ms.seen.has(k))
		check(miss.is_empty(), "mission %d has ground vehicles, turrets, a carrier, a chaser, the boss%s %s" % [m, " and laser gates" if m == 2 else "", str(miss)])
		var fac := "brood" if m == 1 else "null"
		var used: Array = units.of_faction(fac).filter(func(u): return ms.seen.has(u))
		print("INFO  mission %d used %d of %d %s units: %s" % [m, used.size(), units.of_faction(fac).size(), fac, str(used)])
		check(used.size() >= 15, "mission %d uses at least 15 of the 16 %s units" % [m, fac])
		check(ms.comm.enemy_lines >= 4, "mission %d: the enemy taunts the squad on the radio (%d lines)" % [m, ms.comm.enemy_lines])
		paused = false

	game.mission_id = 0
	change_scene_to_file("res://scenes/free_fly.tscn")
	await frames(5)
	var ff := current_scene
	ff.autopilot = true
	await frames(60 * 40)
	print("INFO  free fly: kills %d, rings %d" % [ff.kills, ff.rings_done])
	check(ff.kills >= 3, "free fly: targets can be shot")
	ff._toggle_pause()
	await frames(5)
	check(paused, "free fly pauses")
	ff._toggle_pause()
	await frames(5)
	check(not paused, "free fly resumes")

	print("DONE  failures=%d" % failures)
	quit()
