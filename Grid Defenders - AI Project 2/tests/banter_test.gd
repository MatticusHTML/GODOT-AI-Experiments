extends SceneTree
## Squad cross talk: every line has a voice, only pilots who are flying together talk, the lines stay in order,
## an urgent call ends a conversation, and it really comes up in both missions. Runs headless.
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failed += 1


func _run() -> void:
	await create_timer(0.2).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	var bad := []
	for x in game.banter:
		for i in x.lines.size():
			if not game.by_id.has(x.lines[i][0]) or not ResourceLoader.exists(game.banter_voice(x.id, i + 1)):
				bad.append("%s %d" % [x.id, i + 1])
	check(game.banter.size() >= 10 and bad.is_empty(), "%d conversations, every line has a pilot and a voice %s" % [game.banter.size(), bad])
	for pair in [["zuzu", "rhys"], ["pixel", "rhys"], ["pixel", "zuzu"]]:
		var got: Array = game.banter_for(pair + ["ines"])
		check(got.size() == 3 and got.all(func(x): return x.lines.all(func(l): return l[0] in pair)), "%s: 3 conversations, only theirs" % [pair])
	check(game.banter_for(["pixel", "zuzu", "rhys", "typo"]).size() == game.banter.size(), "all three together can have every one")
	check(game.banter_for(["ines", "juno", "zuzu", "ozzo"]).is_empty(), "nobody talks to a pilot who is not there")

	# the radio itself
	var box = load("res://scripts/comm_box.gd").new()
	root.add_child(box)
	var talk := []
	for i in 3:
		talk.append({"id": ["zuzu", "rhys", "zuzu"][i], "text": "line %d" % i, "voice": ""})
	box.say_exchange(talk)
	var order := []
	for n in 900:
		if n == 20:
			box.say("control", "normal", "", 0.1, 2, 2.0)
		box._process(0.02)
		if not box.current.is_empty() and (order.is_empty() or order[-1] != box.current.text):
			order.append(box.current.text)
	check(order == ["line 0", "line 1", "line 2", "normal"], "lines play in order and a normal line waits " + str(order))
	order.clear()
	box.say_exchange(talk)
	for n in 900:
		if n == 60:
			box.say("control", "URGENT", "", 0.1, 3, 8.0)
		box._process(0.02)
		if not box.current.is_empty() and (order.is_empty() or order[-1] != box.current.text):
			order.append(box.current.text)
	check(order == ["line 0", "URGENT"], "an urgent call ends the conversation " + str(order))
	box.free()

	# Byte's live picture
	game.portrait("pixel")
	var faces := {}
	game.speaking = "pixel"
	await process_frame
	await process_frame
	for n in 40:
		OS.delay_msec(60)
		await process_frame
		faces[game._face] = true
	game.speaking = ""
	check(faces.size() >= 4 and faces.keys().all(func(f): return f == 0 or f >= 6), "Byte's picture talks %s" % [faces.keys()])

	# real missions
	var before := []
	for m in [1, 2]:
		paused = false
		game.mission_id = m
		game.set_squad("zuzu", ["pixel", "rhys", "typo"])
		change_scene_to_file("res://scenes/mission.tscn")
		await create_timer(0.3).timeout
		var ms = current_scene
		ms.autopilot = true
		ms.god = true
		var heard := []
		var last := ""
		var n := 0
		while not ms.done and n < 60 * 420:
			await physics_frame
			n += 1
			var c: Dictionary = ms.comm.current
			if c.has("talk") and c.text != last:
				last = c.text
				heard.append("%s: %s" % [c.id, c.text])
		print("INFO  mission %d: %d conversations started, %d heard to the end\n      %s" % [m, ms.talked.size(), ms.comm.talks_done, "\n      ".join(heard)])
		check(ms.talked.size() >= 2 and ms.comm.talks_done >= 1, "mission %d has cross talk" % m)
		for id in ms.talked:
			check(not before.has(id), "mission %d: %s is new" % [m, id])
		before = game.banter_heard.duplicate()
	print("banter_test: %d failed" % failed)
	quit(1 if failed else 0)
