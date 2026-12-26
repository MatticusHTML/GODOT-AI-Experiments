extends Node3D
## Start here. Shows the menu, starts a round, shows the result.

static var next_side := ""        ## set this and reload the scene to jump straight into a round
static var watch := false
static var skill := 1             ## 0 easy, 1 normal, 2 hard

var battle: Battle
var control: PlayerControl
var hud: Hud
var _layer := CanvasLayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	Engine.time_scale = 1.0
	Engine.max_fps = 60               # keeps the graphics card cool
	_light_the_night()
	add_child(_layer)
	if next_side == "":
		_start_round("attack", true)  # the AI plays against itself behind the menu
		hud.visible = false
		control.enabled = false
		control.zoom = 30.0
		control.set_speed(PlayerControl.Speed.LIVE)
		_show_menu()
	else:
		_start_round(next_side, watch)


func _start_round(side: String, ai_only: bool) -> void:
	battle = Battle.new()
	add_child(battle)
	battle.setup(side, ai_only, skill)
	control = PlayerControl.new()
	add_child(control)
	control.setup(battle)
	hud = Hud.new()
	_layer.add_child(hud)
	hud.setup(battle, control)
	battle.round_over.connect(_on_round_over)
	battle.begin()
	var music := AudioStreamPlayer.new()
	var bed: AudioStreamWAV = load("res://assets/sounds/tension.wav")
	bed.loop_mode = AudioStreamWAV.LOOP_FORWARD
	bed.loop_end = int(bed.get_length() * bed.mix_rate)
	music.stream = bed
	music.volume_db = -20.0
	add_child(music)
	music.play()
	if not ai_only:
		control.select_slot(0)
	if battle.phase == "prep":
		control.set_speed(PlayerControl.Speed.LIVE)
	else:
		control.speed = PlayerControl.Speed.PAUSE
		get_tree().paused = true


func _light_the_night() -> void:
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, -35, 0)
	moon.light_color = Color("9db8ff")
	moon.light_energy = 0.75
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 60.0
	add_child(moon)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b111c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("93a6cf")
	env.ambient_light_energy = 0.6
	world.environment = env
	add_child(world)


# ---------------------------------------------------------------- menu and result

func _play(side: String, ai_only := false) -> void:
	next_side = side
	watch = ai_only
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _show_menu() -> void:
	var box := _screen(Color(0.02, 0.035, 0.06, 0.62))
	_label(box, "TECHNICAL DOMINATION", 84, Color.WHITE, true)
	_label(box, "5 against 5. One house. Pause, plan, breach.", 26, Color("bcdcff"))
	_gap(box, 22)
	_menu_button(box, "ATTACK", "Get in and hack the server", Color("ffb347"), _play.bind("attack"))
	_menu_button(box, "DEFEND", "Put up steel, set traps, hold the server", Color("6fb7ff"), _play.bind("defend"))
	_menu_button(box, "WATCH", "The AI plays both teams", Color("9aa7ba"), _play.bind("attack", true))
	_gap(box, 6)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	var group := ButtonGroup.new()
	for i in 3:
		var b := _menu_button(row, ["Easy", "Normal", "Hard"][i], "", Color("c9d3e2"), func() -> void: skill = i)
		b.custom_minimum_size = Vector2(150, 38)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == skill
	_gap(box, 6)
	_label(box, "First demo. Name, looks and rules are all placeholders.", 17, Color("8b98ab"))


func _on_round_over(you_won: bool, why: String) -> void:
	if not hud.visible:
		await get_tree().create_timer(3.0, true, false, true).timeout
		_play("")                     # restart the show behind the menu
		return
	await get_tree().create_timer(1.6, true, false, true).timeout
	Engine.time_scale = 1.0
	control.enabled = false
	var box := _screen(Color(0.02, 0.035, 0.06, 0.74))
	_label(box, "YOU WIN" if you_won else "YOU LOSE", 80, Color("7dff8e") if you_won else Color("ff6a5a"), true)
	_label(box, why, 26, Color.WHITE)
	_gap(box, 10)
	_label(box, "WHAT THE ENEMY COMMANDER WAS THINKING", 18, Color("ff8d7e"))
	for t in battle.thoughts.slice(maxi(0, battle.thoughts.size() - 9)):
		_label(box, t, 19, Color("ffd9d3"))
	_gap(box, 14)
	var other := "defend" if battle.player_side == "attack" else "attack"
	_menu_button(box, "AGAIN", "Same side, new enemy plan", Color("ffb347"), _play.bind(battle.player_side))
	_menu_button(box, "SWAP SIDES", other.capitalize() + " this time", Color("6fb7ff"), _play.bind(other))
	_menu_button(box, "MENU", "", Color("9aa7ba"), _play.bind(""))


func _screen(shade: Color) -> VBoxContainer:
	var back := ColorRect.new()
	back.color = shade
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(middle)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	middle.add_child(box)
	return box


func _label(box: Control, words: String, px: int, c: Color, bold := false) -> void:
	var l := Label.new()
	l.text = words
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", load("res://assets/fonts/BarlowCondensed-%s.ttf" % ("Bold" if bold else "Medium")))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	box.add_child(l)


func _gap(box: Control, h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size.y = h
	box.add_child(g)


func _menu_button(box: Control, words: String, small: String, c: Color, do: Callable) -> Button:
	var b := Button.new()
	b.text = words + ("   " + small if small != "" else "")
	b.custom_minimum_size = Vector2(460, 48)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", load("res://assets/fonts/BarlowCondensed-SemiBold.ttf"))
	b.add_theme_font_size_override("font_size", 24)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(c, 0.18 if state == "normal" else 0.45)
		s.border_color = c
		s.border_width_left = 5
		s.set_corner_radius_all(3)
		b.add_theme_stylebox_override(state, s)
	b.pressed.connect(do)
	box.add_child(b)
	return b
