extends Node3D
## Runs one race from the countdown to the results screen.

enum State { COUNTDOWN, RACING, OVER }

# Where the four cars line up: [track points behind the start line, meters right].
# The player is last, at the back, so there is someone to overtake.
const GRID := [[4, -3.6], [4, 3.6], [9, -3.6], [9, 3.6]]
const BOSS_GRID := [6, -3.6]  # in the 1 v 1 you line up side by side with him

var track := Track.new()
var cars: Array[Car] = []    # cars[0] is always the player
var drivers: Array[RivalDriver] = []
var player: Car
var hud := Hud.new()
var menu := RaceMenu.new()
var camera := ChaseCamera.new()
var engine_sound := AudioStreamPlayer.new()
var stun: BossStun = null
# ^ the Final Boss's one-time stun (boss race only). Null in races 1 to 3.
var banter := BanterWatcher.new()  # the drivers' voices: watches the race and asks the Banter autoload to speak

var state := State.COUNTDOWN
var countdown := 3.99
var shown_count := 4
var race_time := 0.0
var time_since_first_finish := 0.0
var scrape_cooldown := 0.0
var bump_cooldown := 0.0
var autopilot: RivalDriver = null  # used for automated testing: lets the computer drive the player car


func _ready() -> void:
	var def: Dictionary = TrackDefs.BOSS if Game.boss_race else TrackDefs.LEVELS[Game.level]
	add_child(Scenery.environment_for(def))
	add_child(Scenery.moon())
	track.build(def)
	add_child(track)
	Scenery.build(track)

	var line_up: Array = [Game.boss().car] if Game.boss_race else Game.rivals_for(Game.level).duplicate()
	line_up.push_front(Game.player_car)
	for i in line_up.size():
		var car := Car.new()
		car.setup(Garage.styled(line_up[i]) if i == 0 else line_up[i], i == 0)  # your car wears your Garage look; rivals never do
		add_child(car)
		var slot: Array = GRID[3 if i == 0 else i - 1]
		if Game.boss_race:
			slot = [BOSS_GRID[0], -BOSS_GRID[1] if i == 0 else BOSS_GRID[1]]
		car.place(track, Track.START_INDEX - slot[0], slot[1])
		cars.append(car)
		if i > 0:
			drivers.append(RivalDriver.new(car, def.rival_skill, Game.ai_seed))
			if not Game.boss_race:
				car.boost_share = TrackDefs.RIVAL_BOOST_SHARE  # rivals get two thirds of your boost tank (races 1 to 3)
				car.nitro = car.boost_share
	player = cars[0]
	player.scraped.connect(_on_player_scraped)
	if Game.boss_race:
		cars[1].boost_share = def.boss_boost_share
		cars[1].nitro = cars[1].boost_share

	add_child(camera)
	camera.snap_to(player)
	camera.make_current()
	add_child(hud)
	var title := "RACE %d/3  %s" % [Game.level + 1, String(def.name).to_upper()]
	if Game.boss_race:
		title = "1 V 1  " + String(def.name).to_upper()
	hud.build(self, title)
	if Game.boss_race:
		var rumble := BossRumble.new()  # the camera shakes when he boosts close to you
		rumble.setup(cars[1], player, camera)
		add_child(rumble)
		stun = BossStun.new()           # his one-time stun move
		stun.setup(self)
		add_child(stun)
	add_child(menu)
	banter.setup(self)
	add_child(banter)
	_setup_engine_sound()
	if Game.boss_race:
		Music.play_boss()
	else:
		Music.play_race()


func _setup_engine_sound() -> void:
	var path := "res://assets/audio/sfx/engine.ogg"
	if ResourceLoader.exists(path):
		var stream: AudioStreamOggVorbis = load(path)
		stream.loop = true
		engine_sound.stream = stream
	engine_sound.bus = "SFX"
	add_child(engine_sound)
	engine_sound.play()


func _physics_process(delta: float) -> void:
	scrape_cooldown -= delta
	bump_cooldown -= delta
	banter.update(delta)  # driver chatter: before the state checks, so the countdown lines work too
	if state == State.COUNTDOWN:
		_run_countdown(delta)
	else:
		race_time += delta
		if race_time > 1.2 and hud.message.text == "GO!":
			hud.message.text = ""
		if stun:
			stun.update(delta)  # may start the stun this frame; the controls below honour it
		_read_controls(delta)
		for car in cars:
			car.step(delta, track)
		_bump_cars()
		_check_finish(delta)

	var ratio := absf(player.speed) / player.top_speed
	engine_sound.pitch_scale = 0.6 + ratio * 0.95
	engine_sound.volume_db = lerpf(-14.0, -6.0, clampf(ratio, 0.0, 1.0))
	var wrong_way := state == State.RACING and not player.finished \
		and cos(player.yaw - track.heading_at(player.index)) < -0.35
	hud.update_hud(player, standings().find(player) + 1, wrong_way)


func _run_countdown(delta: float) -> void:
	countdown -= delta
	var number := ceili(countdown)
	if number != shown_count and number > 0 and number <= 3:
		shown_count = number
		hud.message.text = str(number)
		Sfx.play("beep")
	if countdown <= 0.0:
		state = State.RACING
		hud.message.text = "GO!"
		Sfx.play("go")


func _read_controls(delta: float) -> void:
	if autopilot:
		autopilot.drive(delta, track)
	elif player.finished:
		# Past the finish line: coast to a stop.
		player.throttle = 0.0
		player.brake = 1.0 if player.speed > 12.0 else 0.0
		player.steer = 0.0
		player.nitro_held = false
	else:
		player.throttle = Input.get_action_strength("accelerate")
		player.brake = Input.get_action_strength("brake")
		player.steer = Input.get_axis("steer_left", "steer_right")
		var was_boosting := player.boosting
		player.nitro_held = Input.is_action_pressed("nitro")
		if player.nitro_held and not was_boosting and player.nitro > 0.2 \
				and Input.is_action_just_pressed("nitro"):
			BoostAudio.play_player()  # centred, a little quieter than before
		if Input.is_action_just_pressed("reset_car") and not (stun and stun.active):
			player.place(track, player.index, 0.0)

	if stun and stun.active:
		# The Final Boss's stun: nothing you press does anything while it lasts. The car just rolls on.
		player.throttle = 0.0
		player.brake = 0.0
		player.steer = 0.0
		player.nitro_held = false

	for driver in drivers:
		# A little "rubber banding" keeps the rivals close enough to be fun.
		var gap: float = driver.car.distance - player.distance
		driver.rubber_band = 0.95 if gap > 130.0 else (1.04 if gap < -160.0 else 1.0)
		driver.drive(delta, track)


## Cars are treated as circles that push each other apart when they touch.
func _bump_cars() -> void:
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			var a := cars[i]
			var b := cars[j]
			var between := b.position - a.position
			between.y = 0.0
			var gap := between.length()
			if gap >= 2.5 or gap < 0.001:
				continue
			var push := between / gap * (2.5 - gap) * 0.5
			a.position -= push
			b.position += push
			var closing := absf(a.speed - b.speed)
			var faster := a if a.speed > b.speed else b
			var slower := b if faster == a else a
			faster.speed -= closing * 0.12
			slower.speed += closing * 0.12
			if closing > 7.0 and bump_cooldown <= 0.0 and (a.is_player or b.is_player):
				bump_cooldown = 0.7
				Sfx.play("crash", -5.0)


func _on_player_scraped() -> void:
	if scrape_cooldown <= 0.0:
		scrape_cooldown = 1.0
		Sfx.play("scrape", -8.0)


func _check_finish(delta: float) -> void:
	var length := track.race_length()
	for car in cars:
		if not car.finished and car.distance >= length:
			car.finished = true
			car.finish_time = race_time
	if state == State.OVER:
		menu.update_results(standings())  # keep filling in times as rivals finish
		return

	var anyone_done := cars.any(func(c: Car): return c.finished)
	if not anyone_done:
		return
	time_since_first_finish += delta
	if time_since_first_finish == delta:
		var winner := standings()[0]
		hud.message.text = ""
		Sfx.play("win" if winner.is_player else "lose")
	# Show the results shortly after you finish, or a few seconds after a rival wins.
	var wait := 2.2 if player.finished else 6.0
	if time_since_first_finish >= wait:
		state = State.OVER
		engine_sound.stop()
		if standings()[0] == player:
			if Game.boss_race:
				Game.boss_time = player.finish_time
				Garage.record_boss_win("final_boss")   # unlocks the next engine tier and the champion paint and gold plate
			else:
				Game.best_times[Game.level] = player.finish_time
				Garage.record_race_win(Game.level)     # unlocks that race's colours, plates and rims
		menu.show_results(standings(), standings()[0] == player)


## All cars, first place first.
func standings() -> Array[Car]:
	var order: Array[Car] = cars.duplicate()
	order.sort_custom(func(a: Car, b: Car):
		if a.finished and b.finished:
			return a.finish_time < b.finish_time
		if a.finished != b.finished:
			return a.finished
		return a.distance > b.distance)
	return order
