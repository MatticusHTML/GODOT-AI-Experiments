extends SceneTree
## Films the battle damage: SHIP = zuzu, pixel or rhys, MISSION = 1 or 2. Run with --write-movie.
## SPEED=1 measures the frame time with a clean squad and with a wrecked one instead.
const BANDS := [[1.0, "100 to 75%", "GOOD AS NEW"], [0.62, "75 to 50%", "STARTING TO BREAK DOWN"], [0.37, "50 to 25%", "MORE DAMAGED"], [0.12, "25 to 0%", "CUTTING IT A LITTLE CLOSE"]]
var ms
var on := false
var a := 0.0
var cap: Label
var bar: ColorRect


func _initialize() -> void:
	_run.call_deferred()


func _view() -> void:
	if not on:
		return
	a += 1.0 / 60.0
	var s: Node3D = ms.player_ship
	ms.comm.visible = false
	var g := lerpf(0.45, 2.55, smoothstep(0.0, 1.0, a / 3.2))      # the same sweep for every look, so they compare
	ms.cam.global_position = s.global_position + Vector3(sin(g) * 5.0, 2.0, cos(g) * 5.0)
	ms.cam.look_at(s.global_position + Vector3(0, -0.35, 0), Vector3.UP)
	ms.cam.fov = 48.0


func _run() -> void:
	await create_timer(0.2).timeout
	var id := OS.get_environment("SHIP")
	var game := root.get_node("Game")
	game.unlocked = 2
	var mates := ["zuzu", "pixel", "rhys", "tomas"]
	mates.erase(id)
	game.set_squad(id, mates.slice(0, 3))
	game.mission_id = int(OS.get_environment("MISSION"))
	change_scene_to_file("res://scenes/mission.tscn")
	await create_timer(0.3).timeout
	ms = current_scene
	ms.god = true
	ms.intro.skip()
	await create_timer(2.5).timeout
	if OS.has_environment("SPEED"):
		ms.events = []
		for h in [1.0, 0.12]:
			ms.shield = ms.max_shield * h
			for w in ms.wingmen:
				w.hp = w.max_hp * h
			await create_timer(1.5).timeout
			var t0 := Time.get_ticks_usec()
			for i in 400:
				await process_frame
			print("SPEED %s health %d%%: %.2f ms a frame" % [id, h * 100, (Time.get_ticks_usec() - t0) / 400000.0])
		quit()
		return
	ms.hud.visible = false
	ms.comm.visible = false
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.55)
	back.position = Vector2(390, 612)
	back.size = Vector2(500, 74)
	layer.add_child(back)
	bar = ColorRect.new()
	bar.position = Vector2(410, 660)
	layer.add_child(bar)
	cap = Label.new()
	cap.position = Vector2(390, 618)
	cap.size = Vector2(500, 36)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_theme_font_override("font", game.font_display)
	cap.add_theme_font_size_override("font_size", 22)
	layer.add_child(cap)
	process_frame.connect(_view)
	on = true
	print("ROLL %d" % Engine.get_process_frames())
	for b in BANDS:
		ms.shield = ms.max_shield * b[0]
		a = 0.0
		cap.text = "%s   %s" % [b[1], b[2]]
		bar.size = Vector2(460.0 * b[0], 12)
		bar.color = Color(1.0, 0.25, 0.15).lerp(Color(0.35, 1.0, 0.45), clampf(b[0] * 1.3 - 0.2, 0, 1))
		await create_timer(3.2).timeout
	print("CUT %d" % Engine.get_process_frames())
	quit()
