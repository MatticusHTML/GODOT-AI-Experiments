extends SceneTree
## A 2-minute progress demo, recorded with Godot's movie maker (the game plays itself):
##   title card > the 16 pilots and picking a squad > Mission 1 takeoff > fighting the Brood with radio banter
##   > the Hive Tyrant boss > end card.
## Record: Godot --write-movie out.avi --resolution 1920x1080 --fixed-fps 30 --path <project> -s tests/demo_reel.gd

var overlay: CanvasLayer
var fade: ColorRect
var title: Label
var sub: Label
var caption: Label
var cap_t := 0.0


func _initialize() -> void:
	_run.call_deferred()


func wait(s: float) -> void:
	await create_timer(s).timeout


func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 50
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(overlay)
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(fade)
	var game := root.get_node("Game")
	title = Label.new()
	title.add_theme_font_override("font", game.font_display)
	title.add_theme_font_size_override("font_size", 92)
	title.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	title.offset_left = -700
	title.offset_right = 700
	title.offset_top = -90
	title.offset_bottom = 20
	overlay.add_child(title)
	sub = Label.new()
	sub.add_theme_font_override("font", game.font_mono)
	sub.add_theme_font_size_override("font_size", 24)
	sub.add_theme_color_override("font_color", Color(0.5, 1.0, 0.7))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	sub.offset_left = -700
	sub.offset_right = 700
	sub.offset_top = 30
	sub.offset_bottom = 80
	overlay.add_child(sub)
	caption = Label.new()
	caption.add_theme_font_override("font", game.font_mono)
	caption.add_theme_font_size_override("font_size", 22)
	caption.add_theme_color_override("font_color", Color(1, 1, 1))
	caption.add_theme_constant_override("outline_size", 8)
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.anchor_left = 0.0
	caption.anchor_right = 1.0
	caption.offset_top = 96
	caption.offset_bottom = 130
	caption.modulate.a = 0.0
	overlay.add_child(caption)


func fade_to(a: float, secs: float) -> void:
	var tw := fade.create_tween()
	tw.tween_property(fade, "color:a", a, secs)
	await tw.finished


func show_caption(text: String, secs := 3.5, top := 96.0) -> void:
	caption.text = text
	caption.offset_top = top
	caption.offset_bottom = top + 34
	var tw := caption.create_tween()
	tw.tween_property(caption, "modulate:a", 1.0, 0.4)
	tw.tween_interval(secs)
	tw.tween_property(caption, "modulate:a", 0.0, 0.6)


func jump(ms: Node, to: float) -> void:
	while ms.ev_i < ms.events.size() and ms.events[ms.ev_i].at < to:
		ms.ev_i += 1
	ms.rail.position.z -= to - ms.dist     # the world moves with it, so scenery and path stay lined up
	ms.dist = to


func _run() -> void:
	_build_overlay()
	var game := root.get_node("Game")
	game.unlocked = 2
	game.mission_id = 1
	game.set_squad("rhys", ["zuzu", "nine", "grek"])   # the picks below replace these, so you see the slots change

	# ---------------------------------------------------------------- title over the main menu
	change_scene_to_file("res://scenes/main_menu.tscn")
	title.text = "GRID DEFENDERS"
	sub.text = "PROGRESS DEMO  //  DECEMBER 2026"
	fade.color.a = 0.86
	await wait(3.6)
	var tw := title.create_tween()
	tw.parallel().tween_property(title, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(sub, "modulate:a", 0.0, 0.6)
	await fade_to(1.0, 0.6)

	# ---------------------------------------------------------------- the pilots and the squad pick
	change_scene_to_file("res://scenes/squad_select.tscn")
	await wait(0.3)
	var sq := current_scene
	await fade_to(0.0, 0.6)
	show_caption("16 PILOTS, 16 SHIPS BUILT IN BLENDER", 5.0, 22.0)
	for id in ["rhys", "zuzu", "nine", "hattie", "grek", "vexra", "selk", "tomas"]:
		sq.tiles[id].grab_focus()
		await wait(0.95)
	show_caption("PICK YOUR LEAD AND THREE WINGMEN", 9.0, 22.0)
	sq.set_active(0)
	sq.tiles["juno"].grab_focus()
	await wait(0.6)
	sq.pick("juno")
	await wait(3.6)
	sq.tiles["ines"].grab_focus()
	await wait(0.4)
	sq.pick("ines")
	await wait(3.4)
	sq.tiles["pixel"].grab_focus()
	await wait(0.4)
	sq.pick("pixel")
	await wait(4.0)
	sq.tiles["ylva"].grab_focus()
	await wait(0.4)
	sq.pick("ylva")
	await wait(3.0)
	await fade_to(1.0, 0.5)
	sq.launch()

	# ---------------------------------------------------------------- mission 1: takeoff
	await wait(0.3)
	var ms := current_scene
	ms.god = true
	await fade_to(0.0, 0.8)
	show_caption("MISSION 1: EARTHFALL  //  TAKEOFF", 4.0)
	while ms.in_intro:
		await wait(0.1)
	ms.autopilot = true
	await wait(2.0)
	show_caption("THE VHORR BROOD ARE FALLING ON EARTH", 4.0)

	# ---------------------------------------------------------------- the fight, with banter, as it plays
	var t0 := Time.get_ticks_msec()
	while ms.dist < 2900.0:
		await wait(0.25)
		if ms.dist > 1700.0 and ms.dist < 1760.0:
			show_caption("A WINGMAN WITH AN ENEMY ON THEIR TAIL: SHOOT IT OFF", 4.0)
		if ms.dist > 2650.0 and ms.dist < 2700.0:
			show_caption("BROODMAW CARRIER: IT HATCHES MORE OF THEM", 4.0)

	# ---------------------------------------------------------------- the boss
	await fade_to(1.0, 0.5)
	jump(ms, 6940.0)
	for e in ms.enemies:
		e.hp = 0
	await wait(0.4)
	await fade_to(0.0, 0.5)
	show_caption("BOSS: THE HIVE TYRANT  //  SHOOT ITS FOUR GLOWING SACS", 5.0)
	var n := 0
	while not (not ms.boss.is_empty() and ms.boss.dead) and n < 400:
		await wait(0.1)
		n += 1
	await wait(7.0)

	# ---------------------------------------------------------------- end card
	await fade_to(0.97, 1.0)
	title.text = "GRID DEFENDERS"
	sub.text = "NEXT: MISSION 2, RECLAIM THE MOON FROM THE NULL CONCORD"
	tw = title.create_tween()
	tw.parallel().tween_property(title, "modulate:a", 1.0, 0.6)
	tw.parallel().tween_property(sub, "modulate:a", 1.0, 0.6)
	await wait(4.5)
	await fade_to(1.0, 0.6)
	print("DEMO DONE")
	quit()
