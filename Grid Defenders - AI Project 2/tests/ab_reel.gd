extends SceneTree
## The remake test video: the Hive Tyrant and Wobble's ship as they are now (OLD), version A (Blender only) and
## version B (Blender + AI images), with turns, zoom-ins, close-ups and slow motion. Drives scenes/ab_compare.tscn.
## Record:  Godot --write-movie reel.avi --resolution 1280x720 --fixed-fps 30 --path <project> -s tests/ab_reel.gd

const SHOTS := {
	"tyrant": {"title": "THE HIVE TYRANT", "sub": "Mission 1 boss, remade with more polygons", "sky": "earth",
		"close": "Muzzle_R", "close_d": 0.36, "slow": "Sac_1", "slow_d": 0.42, "close_txt": "close-up: the head and crown",
		"slow_txt": "slow motion x0.25: wings, legs, sacs"},
	"wobble": {"title": "WOBBLE'S FISHBOWL SHIP", "sub": "Zuzu's ship: a see-through fishbowl with 8 mechanical tentacles",
		"sky": "space", "close": "Wobble", "close_d": 0.3, "slow": "", "slow_d": 0.62,
		"close_txt": "close-up: Wobble swimming in the bowl", "slow_txt": "slow motion x0.25: tentacles and thrusters"},
}
const NAMES := {"OLD": "NOW IN THE GAME", "A": "A: BLENDER ONLY", "B": "B: BLENDER + AI IMAGES"}

var v: Node
var card: ColorRect
var card_title: Label
var card_sub: Label
var cap: Label


func _initialize() -> void:
	_run.call_deferred()


func wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout


func label(size: int, parent: Node) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 7)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func overlay() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 20
	root.add_child(cl)
	cap = label(26, cl)
	cap.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	cap.offset_top = -70
	cap.offset_bottom = -30
	cap.offset_left = -600
	cap.offset_right = 600
	card = ColorRect.new()
	card.color = Color(0.02, 0.03, 0.07)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(card)
	card_title = label(58, card)
	card_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card_title.offset_left = -640
	card_title.offset_right = 640
	card_title.offset_top = -80
	card_sub = label(26, card)
	card_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card_sub.offset_left = -640
	card_sub.offset_right = 640
	card_sub.offset_top = 10
	card_sub.add_theme_color_override("font_color", Color(0.7, 0.78, 1.0))


func show_card(t: String, sub: String, secs: float) -> void:
	card_title.text = t
	card_sub.text = sub
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.4)
	await wait(secs)
	var tw2 := create_tween().set_ignore_time_scale(true)
	tw2.tween_property(card, "modulate:a", 0.0, 0.5)


## One shot: which versions show, what the camera looks at, zoom from d0 to d1 (times the model size), how long,
## how fast the models turn, the caption, and the speed of time (0.25 = slow motion).
func shot(view: String, focus: String, d0: float, d1: float, elev: float, secs: float, turn: float, caption: String, ts := 1.0) -> void:
	v.view = view
	v._layout()
	v.rig_focus = focus
	v.rig_elev = elev
	v.rig_dist = d0
	v.spin_speed = turn
	cap.text = caption
	Engine.time_scale = ts
	var tw := create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(v, "rig_dist", d1, secs)
	await wait(secs)
	Engine.time_scale = 1.0


func _run() -> void:
	overlay()
	v = load("res://scenes/ab_compare.tscn").instantiate()
	root.add_child(v)
	await process_frame
	for c in v.get_children():
		if c is CanvasLayer:
			for l in c.get_children():
				if l.name == "Help":
					l.visible = false
	v.rig = true
	await show_card("REMAKE TEST: A vs B", "A = made in Blender only.   B = Blender + textures from the OpenAI image generator.", 3.5)
	for m in ["tyrant", "wobble"]:
		var s: Dictionary = SHOTS[m]
		card.modulate.a = 1.0
		v.model_id = m
		v.sky_mode = s.sky
		v._apply_sky()
		await v._load_models()
		await show_card(s.title, s.sub, 2.5)
		await shot("all", "", 1.95, 1.6, 10.0, 7.0, 0.45, "left: now in the game     middle: A     right: B")
		for ver in ["OLD", "A", "B"]:
			await shot(ver, "", 1.25, 0.6, 16.0, 4.5, 0.5, NAMES[ver] + "   zoom in")
			await shot(ver, s.close, s.close_d * 1.2, s.close_d, 22.0, 5.0, 0.45, NAMES[ver] + "   " + s.close_txt)
			await shot(ver, s.slow, s.slow_d, s.slow_d * 0.9, 14.0, 4.5, 0.6, NAMES[ver] + "   " + s.slow_txt, 0.25)
			await shot(ver, "", 0.6, 1.3, 30.0, 3.0, 0.6, NAMES[ver] + "   zoom out")
		await shot("AB", "", 1.25, 0.85, 12.0, 7.0, 0.4, "A (left) vs B (right), side by side")
		await shot("AB", "", 0.95, 0.8, 6.0, 5.0, 0.4, "A vs B up close")
	card.modulate.a = 1.0
	card_title.text = "NOW IN THE ACTUAL GAME"
	card_sub.text = "Mission 1 flying Wobble's ship into the Hive Tyrant: first A, then B"
	await wait(2.5)
	print("DONE")
	quit()
