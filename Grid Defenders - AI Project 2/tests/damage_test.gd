extends SceneTree
## Battle damage on a hero ship, in the real mission: the look follows the health bar down and back up, for you and for
## wingmen, and leaves nothing behind. SHIP = zuzu, pixel, rhys or typo, MISSION = 1 or 2, PICTURES = folder for pictures.
var fails := 0
var pics := OS.get_environment("PICTURES")


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	fails += 0 if ok else 1


func shot(name: String) -> void:
	if pics == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [pics, name])


func parts(n: Node) -> int:
	var c := 1
	for k in n.get_children():
		c += parts(k)
	return c


func _run() -> void:
	await create_timer(0.3).timeout
	var id := OS.get_environment("SHIP") if OS.has_environment("SHIP") else "rhys"
	var m := int(OS.get_environment("MISSION")) if OS.has_environment("MISSION") else 1
	var game := root.get_node("Game")
	game.unlocked = 2
	var mates := ["zuzu", "pixel", "rhys", "tomas"]
	mates.erase(id)
	game.set_squad(id, mates.slice(0, 3))
	game.mission_id = m
	change_scene_to_file("res://scenes/mission.tscn")
	await create_timer(0.3).timeout
	var ms := current_scene
	ms.god = true
	ms.intro.skip()
	await create_timer(2.0).timeout
	ms.events = []
	var ship: Node3D = ms.player_ship
	check(ship.get_node_or_null("ShipDamage") != null, "%s has battle damage" % id)
	var dmg = ship.get_node("ShipDamage")
	check(dmg.stage == 0, "starts undamaged")
	var clean := parts(ship)
	var cam_home: Transform3D
	for step in [[1.0, 0], [0.76, 0], [0.75, 1], [0.6, 1], [0.5, 2], [0.3, 2], [0.25, 3], [0.05, 3]]:
		ms.shield = ms.max_shield * step[0]
		await create_timer(0.1).timeout
		check(dmg.stage == step[1], "%d%% health shows look %d" % [step[0] * 100, step[1]])
		if step[0] in [1.0, 0.6, 0.3, 0.05]:
			await create_timer(1.3).timeout
			await shot("dmg_%s_m%d_%d_game" % [id, m, step[1]])
			paused = true
			ms.hud.visible = false
			ms.comm.visible = false
			cam_home = ms.cam.global_transform
			for v in [["front", Vector3(3.6, 2.0, -4.6)], ["back", Vector3(-3.2, 2.4, 4.8)]]:
				ms.cam.global_position = ship.global_position + v[1]
				ms.cam.look_at(ship.global_position, Vector3.UP)
				ms.cam.fov = 45.0
				await create_timer(0.15).timeout
				await shot("dmg_%s_m%d_%d_%s" % [id, m, step[1], v[0]])
			ms.cam.fov = 70.0
			ms.cam.global_transform = cam_home
			ms.hud.visible = true
			ms.comm.visible = true
			paused = false
	ms.shield = ms.max_shield * 0.6
	await create_timer(0.1).timeout
	check(dmg.stage == 1, "healing to 60% goes back to look 1")
	ms.shield = ms.max_shield
	await create_timer(0.2).timeout
	check(dmg.stage == 0 and parts(ship) == clean, "full health looks brand new again (%d parts, %d before)" % [parts(ship), clean])
	for w in ms.wingmen:
		w.hp = w.max_hp * 0.2
	await create_timer(0.2).timeout
	for w in ms.wingmen:
		var d = w.node.get_node_or_null("ShipDamage")
		if w.id in ["zuzu", "pixel", "rhys", "typo"]:
			check(d != null and d.stage == 3, "wingman %s shows look 3 at 20%%" % w.id)
		else:
			check(d == null, "wingman %s has no damage looks and is fine" % w.id)
	await create_timer(1.0).timeout
	await shot("dmg_%s_m%d_wing" % [id, m])
	print("damage_test %s mission %d: %d failed" % [id, m, fails])
	quit(1 if fails else 0)
