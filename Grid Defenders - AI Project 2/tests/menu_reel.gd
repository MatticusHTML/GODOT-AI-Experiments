extends SceneTree
## A short shareable clip of the 4 main menu designs, labeled 1-4 so friends can vote.
## Record:  Godot --write-movie menus.avi --resolution 1280x720 --fixed-fps 30 --path <project> -s tests/menu_reel.gd

var card: ColorRect
var title: Label
var sub: Label
var tag: Label


func _initialize() -> void:
	_run.call_deferred()


func wait(s: float) -> void:
	await create_timer(s).timeout


func label(size: int, parent: Node) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func fade(a: float, secs := 0.4) -> void:
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", a, secs)
	await tw.finished


func _run() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 30
	root.add_child(cl)
	tag = label(30, cl)
	tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	tag.offset_top = -64
	tag.offset_bottom = -20
	tag.offset_left = -640
	tag.offset_right = 640
	card = ColorRect.new()
	card.color = Color(0.02, 0.03, 0.07)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(card)
	title = label(54, card)
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	title.offset_left = -640
	title.offset_right = 640
	title.offset_top = -70
	sub = label(26, card)
	sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	sub.offset_left = -640
	sub.offset_right = 640
	sub.offset_top = 14
	sub.add_theme_color_override("font_color", Color(0.72, 0.8, 1.0))
	title.text = "GRID DEFENDERS"
	sub.text = "4 main menu designs. Which one do you like best?"
	change_scene_to_file("res://scenes/main_menu.tscn")
	await wait(3.0)
	var menu := current_scene
	menu.style_bar_label.get_parent().get_parent().visible = false   # hide the in-game design bar
	for i in 4:
		menu._show_style(i)
		var s: Dictionary = menu.STYLES[i]
		tag.text = "%d.  %s   (%s)" % [i + 1, s.name, s.mood]
		await fade(0.0)
		for k in menu.buttons.size():          # walk down the buttons so the hover looks show
			if is_instance_valid(menu.buttons[k]):
				menu.buttons[k].grab_focus()
			await wait(0.9)
		if is_instance_valid(menu.buttons[0]):
			menu.buttons[0].grab_focus()
		await wait(1.2)
		if i < 3:
			await fade(1.0, 0.3)
			title.text = "%d" % (i + 2)
			sub.text = menu.STYLES[i + 1].name
			await wait(0.6)
	tag.text = ""
	title.text = "Which one: 1, 2, 3 or 4?"
	sub.text = "1 Command Deck   2 Arcade Blast   3 Hangar Bay   4 Deep Space"
	await fade(1.0)
	await wait(3.0)
	print("DONE")
	quit()
