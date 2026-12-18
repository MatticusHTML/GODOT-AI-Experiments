extends Node3D
## Title screen. A random car cruises the first track in the background.

var track := Track.new()
var car := Car.new()
var driver: RivalDriver
var camera := Camera3D.new()
var time := 0.0

static var shortcut_used := false


func _ready() -> void:
	Game.boss_race = false
	Game.boost_lab = false
	# "Try Boost Effects.bat" opens Free Drive with the effect switcher. Project only.
	if not shortcut_used and OS.has_feature("editor") and "--boost-lab" in OS.get_cmdline_user_args():
		shortcut_used = true
		Game.free_drive = true
		Game.boost_lab = true
		Game.goto("free_drive")
	# "Try Final Boss.bat" opens the game straight on the victory screen, for testing.
	# It only works when running from the project, never in the game you send to friends.
	if not shortcut_used and OS.has_feature("editor") and "--victory" in OS.get_cmdline_user_args():
		shortcut_used = true
		if "--dan" in OS.get_cmdline_user_args():
			for car in Game.cars:
				if car.id == "kaeru":
					Game.player_car = car
		Game.goto("win_screen")
	var def: Dictionary = TrackDefs.LEVELS[0]
	add_child(Scenery.environment(def.color_b))
	add_child(Scenery.moon())
	track.build(def)
	add_child(track)
	Scenery.build(track)

	car.setup(Game.cars.pick_random(), false)
	add_child(car)
	car.place(track, Track.START_INDEX, 0.0)
	driver = RivalDriver.new(car, 0.6)
	add_child(camera)
	camera.far = 2500.0
	camera.make_current()

	var layer := CanvasLayer.new()
	add_child(layer)
	var column := UI.centered_column(layer, 11)
	# The game's name is the neon-sign logo (the same piece the start-up splash uses), already lit.
	var logo := NeonLogo.new()
	logo.animated = false
	logo.custom_minimum_size = Vector2(600, 220)
	column.add_child(logo)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	column.add_child(gap)

	var start := _add_button(column, "START", UI.CYAN)
	start.pressed.connect(func():
		Game.level = 0
		Game.free_drive = false
		Game.goto("car_select"))
	_add_button(column, "FREE DRIVE", UI.CYAN).pressed.connect(func():
		Game.free_drive = true
		Game.goto("car_select"))
	_add_button(column, "SETTINGS", UI.PINK).pressed.connect(Game.goto.bind("settings"))
	_add_button(column, "CONTROLS", UI.PINK).pressed.connect(func(): ControlsScreen.open(self))
	_add_button(column, "QUIT", UI.PINK).pressed.connect(func(): get_tree().quit())
	start.grab_focus.call_deferred()
	Music.play_menu()
	if Game.menu_music_fade > 0.0:   # we arrived from the start-up sequence: ease the music in
		Music.fade_in(Game.menu_music_fade)
		Game.menu_music_fade = 0.0


func _add_button(column: VBoxContainer, text: String, color: Color) -> Button:
	var b := UI.button(text, color, 32)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(b)
	return b


func _physics_process(delta: float) -> void:
	time += delta
	driver.drive(delta, track)
	car.step(delta, track)
	if car.index > track.finish_index:
		car.place(track, Track.START_INDEX, 0.0)  # back to the start, forever
	# Slowly orbit around the cruising car.
	var angle := car.yaw + PI + sin(time * 0.25) * 1.1
	camera.position = car.position + Vector3(sin(angle) * 8.0, 3.2, cos(angle) * 8.0)
	camera.look_at(car.position + Vector3.UP * 2.0)
