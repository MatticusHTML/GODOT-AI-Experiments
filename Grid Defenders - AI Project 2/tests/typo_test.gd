extends SceneTree
## Typo in the game: the "Undo" pulse really keeps enemies from firing, and pictures of Typo in the menus and in flight.
## Needs a window (run it off-screen). Saves to the PICTURES folder.
var pictures_dir := OS.get_environment("PICTURES")
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failed += 1


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])


func _run() -> void:
	await create_timer(0.3).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	var said: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/chatter.json")).lines.typo
	check(said.size() == 17, "Typo has all 17 radio lines")
	for m in said:
		check(ResourceLoader.exists("res://assets/voices/chatter/typo_%s.ogg" % m), "voice for " + m)
	change_scene_to_file("res://scenes/roster.tscn")
	await create_timer(0.8).timeout
	current_scene._select("typo")
	await create_timer(1.0).timeout
	await shot("typo_roster")
	game.set_squad("typo", ["zuzu", "pixel", "rhys"])
	change_scene_to_file("res://scenes/squad_select.tscn")
	await create_timer(0.8).timeout
	current_scene.pick("typo")
	await create_timer(1.0).timeout
	await shot("typo_squad")
	game.set_squad("typo", ["zuzu", "pixel", "rhys"])
	game.mission_id = 2
	change_scene_to_file("res://scenes/mission.tscn")
	await create_timer(0.3).timeout
	var ms = current_scene
	ms.god = true
	ms.intro.skip()
	while ms.in_intro:
		await create_timer(0.05).timeout
	ms.events = []
	for w in ms.wingmen:
		w.node.visible = false
	ms._spawn_air("cipher", "line", 1)
	var e: Dictionary = ms.enemies[-1]
	e.hp = 9999
	var weapons = load("res://scripts/weapons.gd")
	var gun = weapons.Gun.new("typo", ms.player_ship)
	var l: Dictionary = gun.launch(ms, gun.step(0.016, true, 0.1)[0], Vector3.FORWARD, Vector3.ZERO, "player")
	e.fire_t = 0.05
	weapons.impact(ms, l, e, ms.enemies, func(_a, _b, _c): pass)
	check(e.fire_t > 1.5, "a hit keeps the enemy from firing (%.2f s)" % e.fire_t)
	e.fire_t = 5.0
	l = gun.launch(ms, gun.step(2.0, true, 0.1)[0], Vector3.FORWARD, Vector3.ZERO, "player")
	weapons.impact(ms, l, e, ms.enemies, func(_a, _b, _c): pass)
	check(e.fire_t == 5.0, "a hit never makes an enemy fire sooner")
	Input.action_press("fire")
	for i in 3:
		await create_timer(0.4).timeout
		await shot("typo_fire%d" % i)
	print("typo_test: %d failed" % failed)
	quit(1 if failed else 0)
