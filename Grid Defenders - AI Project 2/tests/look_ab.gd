extends SceneTree
## In-game pictures of the remake test: Wobble's ship and the Hive Tyrant, as the game has them now (OLD) and as
## versions A (Blender only) and B (Blender + AI images). Needs a window (run it off-screen).
## Saves <PICTURES>/<version>_<shot>.png.  With CLIP=A or CLIP=B it only flies to the boss once (for --write-movie).

var pictures_dir := OS.get_environment("PICTURES")
var clip := OS.get_environment("CLIP")


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	if pictures_dir == "":
		return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pictures_dir, name])
	print("INFO  saved ", name)


func jump(ms: Node, to: float) -> void:
	while ms.ev_i < ms.events.size() and ms.events[ms.ev_i].at < to:
		ms.ev_i += 1
	ms.rail.position.z -= to - ms.dist
	ms.dist = to


func close_up(ms: Node, target: Node3D, offset: Vector3, name: String, fov := 40.0) -> void:
	paused = true
	ms.hud.visible = false
	ms.comm.visible = false
	var p: Vector3 = target.global_position
	var keep: Transform3D = ms.cam.global_transform
	ms.cam.global_position = p + offset
	ms.cam.look_at(p, Vector3.UP)
	ms.cam.fov = fov
	paused = false
	await create_timer(0.25).timeout     # let the idle loop move a little
	paused = true
	await shot(name)
	ms.cam.fov = 70.0
	ms.cam.global_transform = keep
	ms.hud.visible = true
	ms.comm.visible = true
	paused = false


func _run() -> void:
	await create_timer(0.5).timeout
	var game := root.get_node("Game")
	game.unlocked = 2
	game.set_squad("zuzu", ["rhys", "zuzu", "ines"])
	var versions := [clip] if clip != "" else ["OLD", "A", "B"]
	if clip != "":
		var cl := CanvasLayer.new()
		cl.layer = 40
		root.add_child(cl)
		var l := Label.new()
		l.text = {"OLD": "IN THE GAME:  NOW", "A": "IN THE GAME:  A (BLENDER ONLY)", "B": "IN THE GAME:  B (BLENDER + AI IMAGES)"}[clip]
		l.add_theme_font_size_override("font_size", 30)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 8)
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		l.offset_top = 92
		l.offset_left = -500
		l.offset_right = 500
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.add_child(l)
	for v in versions:
		load("res://scripts/ship_builder.gd").force_variant = v   # loaded late: autoloads must exist first
		load("res://scripts/units.gd")._cache.clear()
		game.mission_id = 1
		change_scene_to_file("res://scenes/mission.tscn")
		await create_timer(0.3).timeout
		var ms := current_scene
		ms.god = true
		ms.intro.skip()
		await create_timer(1.0).timeout
		ms.autopilot = true
		if clip != "":
			await create_timer(9.0).timeout
		if clip == "":
			await create_timer(4.0).timeout
			await shot("%s_flight" % v)
			await close_up(ms, ms.player_ship, Vector3(2.4, 1.6, 4.2), "%s_ship_chase" % v)
			await close_up(ms, ms.player_ship, Vector3(-3.2, 1.4, -4.0), "%s_ship_front" % v)
			await close_up(ms, ms.wingmen[1].node, Vector3(2.6, 0.9, -3.2), "%s_ship_wing" % v)
		jump(ms, 7290.0)
		await create_timer(7.5).timeout
		if clip != "":
			await create_timer(12.0).timeout
			break
		await shot("%s_boss" % v)
		var b: Node3D = ms.boss.node
		await close_up(ms, b, Vector3(26.0, 14.0, 34.0), "%s_boss_close" % v, 45.0)
		await close_up(ms, b, Vector3(-30.0, 22.0, -26.0), "%s_boss_top" % v, 45.0)
	print("DONE")
	quit()
