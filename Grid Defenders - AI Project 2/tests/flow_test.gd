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
	check(game.characters.size() == 16, "16 characters loaded")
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
		for moment in ["start", "warn", "kill", "tail", "hurry", "saved", "nice", "lead_hurt", "retreat", "boss", "win", "lead_down"]:
			if game.chatter_text(c.id, moment) == "":
				missing.append("%s chatter text %s" % [c.id, moment])
			if load(game.chatter_voice(c.id, moment)) == null:
				missing.append("%s chatter voice %s" % [c.id, moment])
	for m in ["menu_command", "menu_arcade", "menu_hangar", "menu_deep"]:
		if load("res://assets/menus/%s.webp" % m) == null:
			missing.append(m)
	check(missing.is_empty(), "all voices, 192 chatter lines, portraits, ship art, Blender ships and menu art load " + str(missing))
	check(load("res://assets/music/menu.ogg") != null and load("res://assets/music/mission.ogg") != null, "both songs load")

	change_scene_to_file("res://scenes/main_menu.tscn")
	await frames(10)
	for i in 4:
		current_scene._show_style(i)
		await frames(20)
	check(current_scene.buttons.size() == 5, "main menu has its 5 items in all 4 designs")
	current_scene._show_style(0)

	change_scene_to_file("res://scenes/roster.tscn")
	await frames(10)
	check(current_scene.tiles.size() == 16, "roster shows 16 pilots")

	game.unlocked = 1
	change_scene_to_file("res://scenes/briefing.tscn")
	await frames(10)
	check(current_scene.buttons.size() == 3 and "locked" in current_scene.buttons[1].text, "briefing: 3 choices, Mission 2 locked at first")

	# squad select: pick a lead and 3 wingmen, swapping and random fill keep the squad valid
	game.mission_id = 1
	change_scene_to_file("res://scenes/squad_select.tscn")
	await frames(10)
	var sq := current_scene
	sq.set_active(0)
	sq.pick("rhys")
	sq.pick("zuzu")
	sq.pick("nine")
	sq.pick("grek")
	check(sq.picks == ["rhys", "zuzu", "nine", "grek"], "squad select fills lead + 3 wingmen in order " + str(sq.picks))
	sq.set_active(1)
	sq.pick("rhys")
	check(sq.picks[0] == "zuzu" and sq.picks[1] == "rhys", "picking someone already in the squad swaps the slots")
	sq.random_wingmen()
	check(sq._complete() and not sq.picks.slice(1, 4).has(sq.picks[0]), "random wingmen gives a full squad")
	sq.picks = ["mars", "selk", "hattie", "pixel"]
	sq._refresh()
	sq.launch()
	await frames(10)
	check(game.pilot == "mars" and game.squad == ["selk", "hattie", "pixel"] and current_scene.name == "Mission", "launch saves the squad and starts the mission")

	for m in [1, 2]:
		game.mission_id = m
		if m == 2:
			game.set_squad("juno", ["ines", "ozzo", "vexra"])
		change_scene_to_file("res://scenes/mission.tscn")
		await frames(5)
		var ms := current_scene
		ms.autopilot = true
		ms.god = true
		var saw_boss := false
		var saw_chase := false
		var n := 0
		while not ms.done and n < 60 * 420:
			await physics_frame
			n += 1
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
