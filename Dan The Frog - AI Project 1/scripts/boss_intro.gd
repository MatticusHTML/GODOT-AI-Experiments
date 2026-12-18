extends Node3D
## The Final Boss's monologue. The camera flies over his whole track while he talks
## (subtitles included), then comes back down to him on the starting grid.
## Enter / Space / gamepad A skips to the end. Press it again to race.

const GAP := 0.35  # seconds of silence between his lines

var track := Track.new()
var boss_car := Car.new()
var player_car := Car.new()
var camera := Camera3D.new()
var voice := AudioStreamPlayer.new()

var lines: Array[String] = []
var streams: Array[AudioStream] = []
var starts: Array[float] = []   # when each line begins, in seconds
var total := 0.0
var clock := 0.0
var current_line := -1
var done := false               # true once he has finished (or been skipped)

var subtitle: Label
var skip_button: Button
var race_button: Button
var fade := ColorRect.new()
var env: Environment
var fog_on_the_ground := 0.0

# The flyover: a straight, steady drift from the start of the lair to the end of it.
const FLY_HEIGHT := 210.0   # how high the camera flies, in meters
const FLY_TILT := 42.0      # how far it looks down, in degrees
var fly_forward := Vector3.FORWARD  # the overall direction from start to finish
var fly_right := Vector3.RIGHT
var fly_from := 0.0                 # how far along that direction the flight begins...
var fly_to := 0.0                   # ...and ends
var fly_drift := PackedFloat32Array()  # gentle sideways drift, so the road stays in frame


func _ready() -> void:
	var def: Dictionary = TrackDefs.BOSS
	var world_env := Scenery.environment_for(def)
	env = world_env.environment
	fog_on_the_ground = env.fog_density
	add_child(world_env)
	add_child(Scenery.moon())
	track.build(def)
	add_child(track)
	Scenery.build(track)
	_plan_flight()

	boss_car.setup(Game.boss().car, false)
	add_child(boss_car)
	boss_car.place(track, Track.START_INDEX - 6, -3.6)
	player_car.setup(Game.player_car, true)
	add_child(player_car)
	player_car.place(track, Track.START_INDEX - 6, 3.6)

	add_child(camera)
	camera.far = 4500.0
	camera.fov = 70
	camera.make_current()

	var voice_lines: Dictionary = Game.boss().voice
	var n := 1
	while voice_lines.has("line_%d" % n):
		var key := Game.boss_line("line_%d" % n)  # Dan the Frog gets his own version
		lines.append(voice_lines[key])
		var stream: AudioStream = load("res://assets/audio/boss/%s.ogg" % key)
		streams.append(stream)
		starts.append(total + 0.8)
		total += stream.get_length() + GAP
		n += 1
	total += 0.8

	voice.bus = "SFX"
	add_child(voice)
	_build_screen()
	Music.stop()
	_move_camera()


func _build_screen() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)

	# Movie-style black bars
	var top := ColorRect.new()
	top.color = Color.BLACK
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 58
	root.add_child(top)
	var bottom := ColorRect.new()
	bottom.color = Color.BLACK
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -58
	root.add_child(bottom)

	var title := UI.label(String(TrackDefs.BOSS.name).to_upper(), 30, UI.YELLOW)
	title.position = Vector2(26, 16)
	root.add_child(title)

	# His portrait and what he's saying, along the bottom
	var box := UI.panel(Color("ff1f3d"))
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 40
	box.offset_right = -40
	box.offset_top = -268
	box.offset_bottom = -70
	root.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	box.add_child(row)
	var portrait := TextureRect.new()
	portrait.texture = Game.portrait(Game.boss().car)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.custom_minimum_size = Vector2(172, 172)
	row.add_child(portrait)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var who := UI.label("FINAL BOSS", 28, Color("ff1f3d"))
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.add_child(who)
	subtitle = UI.label("", 25)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.custom_minimum_size.x = 960
	subtitle.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	words.add_child(subtitle)

	skip_button = UI.button("SKIP  [ENTER / A]", UI.PINK, 18)
	skip_button.custom_minimum_size.x = 0
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip_button.offset_left = -300
	skip_button.offset_right = -20
	skip_button.offset_top = 8
	skip_button.offset_bottom = 50
	skip_button.pressed.connect(skip)
	root.add_child(skip_button)

	race_button = UI.button("PRESS START TO RACE", UI.YELLOW, 40)
	race_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	race_button.offset_left = -430
	race_button.offset_right = 430
	race_button.offset_top = 110
	race_button.offset_bottom = 186
	race_button.visible = false
	race_button.focus_mode = Control.FOCUS_NONE
	race_button.pressed.connect(start_race)
	root.add_child(race_button)


func _process(delta: float) -> void:
	clock += delta
	if not done:
		_speak()
		if clock >= total:
			_finish()
	else:
		race_button.modulate.a = 0.75 + 0.25 * sin(clock * 5.0)
	_move_camera()


## Starts each voice line at the right moment and types out its subtitle.
func _speak() -> void:
	if current_line + 1 < lines.size() and clock >= starts[current_line + 1]:
		current_line += 1
		subtitle.text = lines[current_line]
		voice.stream = streams[current_line]
		voice.play()
	if current_line >= 0:
		var spoken := (clock - starts[current_line]) / (streams[current_line].get_length() * 0.88)
		subtitle.visible_ratio = clampf(spoken, 0.0, 1.0)


## Works out the flight path once, before he starts talking. The track has about a
## hundred corners, and following them makes the camera lurch. So instead we take the
## straight line from start to finish, and only drift sideways toward wherever the
## road is *on average* over the next several hundred meters.
func _plan_flight() -> void:
	var first := track.points[Track.START_INDEX]
	var last := track.points[track.finish_index]
	fly_forward = Vector3(last.x - first.x, 0, last.z - first.z).normalized()
	fly_right = Vector3(-fly_forward.z, 0, fly_forward.x)
	fly_from = first.dot(fly_forward) + 120.0
	fly_to = last.dot(fly_forward) - 260.0
	var raw := PackedFloat32Array()
	for k in 81:
		var here := lerpf(fly_from, fly_to, k / 80.0)
		var total_side := 0.0
		var weight := 0.0
		for i in range(0, track.count(), 3):
			var p := track.points[i]
			var w := exp(-pow((p.dot(fly_forward) - here) / 520.0, 2.0))
			total_side += p.dot(fly_right) * w
			weight += w
		raw.append(total_side / weight)
	# One more soft pass over the result, to take out any last wobble.
	fly_drift.resize(81)
	for k in 81:
		var sum := 0.0
		for j in range(-6, 7):
			sum += raw[clampi(k + j, 0, 80)]
		fly_drift[k] = sum / 13.0


## 0..1 in, 0..1 out: speeds up gently, holds one steady speed, slows down gently.
func _steady(x: float) -> float:
	var ramp := 0.12
	var top := 1.0 / (1.0 - ramp)
	x = clampf(x, 0.0, 1.0)
	if x < ramp:
		return top * x * x / (2.0 * ramp)
	if x > 1.0 - ramp:
		return 1.0 - top * (1.0 - x) * (1.0 - x) / (2.0 * ramp)
	return top * (x - ramp / 2.0)


## The camera is worked out from the clock alone: fly over the lair, then orbit him.
## The flight always takes the first two thirds of the monologue, however long that is.
func _move_camera() -> void:
	var flight := total * 0.66
	if clock < flight and not done:
		var t := _steady(clock / flight)
		var k := t * 80.0
		var i := mini(int(k), 79)
		var side := lerpf(fly_drift[i], fly_drift[i + 1], k - i)
		# Near the end, tip the camera up a little to reveal the throne.
		var tilt := deg_to_rad(lerpf(FLY_TILT, 24.0, smoothstep(0.78, 1.0, t)))
		var back := FLY_HEIGHT / tan(deg_to_rad(FLY_TILT))
		camera.position = fly_forward * (lerpf(fly_from, fly_to, t) - back) \
			+ fly_right * side + Vector3.UP * FLY_HEIGHT
		camera.look_at(camera.position + fly_forward * cos(tilt) + Vector3.DOWN * sin(tilt))
		env.fog_density = 0.0009  # thinner from up here, or you couldn't see the lair
		fade.color.a = smoothstep(flight - 0.7, flight, clock)
	else:
		# Down on the grid, circling slowly around the front of his car.
		env.fog_density = fog_on_the_ground
		var since := maxf(clock - flight, 0.0)
		var angle := boss_car.yaw - 0.95 + since * 0.11
		var reach := lerpf(13.0, 7.6, smoothstep(0.0, 9.0, since))
		var target := boss_car.position + Vector3.UP * 1.5
		camera.position = target + Vector3(sin(angle) * reach, 1.1, cos(angle) * reach)
		camera.look_at(target)
		fade.color.a = 0.0 if done else 1.0 - smoothstep(0.0, 0.8, since)


func skip() -> void:
	if done:
		return
	voice.stop()
	subtitle.text = lines[-1]
	subtitle.visible_ratio = 1.0
	clock = maxf(clock, total)
	_finish()


func _finish() -> void:
	done = true
	skip_button.visible = false
	race_button.visible = true


func start_race() -> void:
	Sfx.play("click")
	Game.goto("race")


func _unhandled_input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	var pressed: bool = event.is_action_pressed("ui_accept") \
		or (pad != null and pad.pressed and pad.button_index in [JOY_BUTTON_A, JOY_BUTTON_START])
	if pressed:
		if done:
			start_race()
		else:
			skip()
	elif event.is_action_pressed("ui_cancel"):
		Game.goto("main_menu")
