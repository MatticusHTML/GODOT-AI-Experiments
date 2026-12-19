extends Node3D
## Free Drive: no timer, no finish line. You, the village, the oval and some company.

var world := FreeWorld.new()
var cars: Array[Car] = []      # cars[0] is always the player
var drivers: Array[Cruiser] = []
var player: Car
var hud := FreeHud.new()
var menu := RaceMenu.new()
var camera := ChaseCamera.new()
var engine_sound := AudioStreamPlayer.new()
var scrape_cooldown := 0.0
var bump_cooldown := 0.0


func _ready() -> void:
	var env := Scenery.environment(FreeScenery.PURPLE)
	env.environment.fog_density = 0.0013  # thinner than in races, so you can see across the oval
	add_child(env)
	add_child(Scenery.moon())
	world.build()
	add_child(world)

	player = _add_car(Garage.styled(Game.player_car), true)   # your Garage look and engine tier apply in Free Drive too
	player.place_at(Vector3(-43.5, 0, -165), 0.0)  # on a village street, facing the plaza
	player.scraped.connect(_on_player_scraped)
	_add_npcs(0 if Game.boost_lab else mini(Settings.npc_count, Game.cars.size() - 1))
	if Game.boost_lab:
		var lab := BoostLab.new()
		lab.setup(player)
		add_child(lab)

	add_child(camera)
	camera.snap_to(player)
	camera.far = 3500.0
	camera.make_current()
	add_child(hud)
	hud.build(self)
	menu.reset_car = reset_player
	add_child(menu)
	_setup_engine_sound()
	Music.play_race()


func _add_car(data: Dictionary, is_player: bool) -> Car:
	var car := Car.new()
	car.setup(data, is_player)
	add_child(car)
	cars.append(car)
	return car


## Picks random drivers from the roster and spreads them over the village and the oval.
func _add_npcs(count: int) -> void:
	var village: Array[int] = []
	var oval: Array[int] = []
	for i in world.nodes.size():
		if world.kinds[i] == FreeWorld.Kind.OVAL:
			oval.append(i)
		elif world.kinds[i] == FreeWorld.Kind.VILLAGE and world.nodes[i].distance_to(player.position) > 60.0:
			village.append(i)
	village.shuffle()
	oval.shuffle()
	var roster: Array = Game.pick_enemies(count)
	for n in roster.size():
		var list := village if n % 2 == 0 else oval
		var car := _add_car(roster[n], false)
		drivers.append(Cruiser.new(car, world, list[(n / 2) % list.size()]))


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
	_read_controls()
	for driver in drivers:
		driver.drive(delta, cars)
	for car in cars:
		var before := car.position
		car.drive(delta)
		world.collide(car, before)
	_bump_cars()
	for car in cars:
		car.rotation = Vector3(0, car.yaw, 0)

	var ratio := absf(player.speed) / player.top_speed
	engine_sound.pitch_scale = 0.6 + ratio * 0.95
	engine_sound.volume_db = lerpf(-14.0, -6.0, clampf(ratio, 0.0, 1.0))


func _read_controls() -> void:
	player.throttle = Input.get_action_strength("accelerate")
	player.brake = Input.get_action_strength("brake")
	player.steer = Input.get_axis("steer_left", "steer_right")
	var was_boosting := player.boosting
	player.nitro_held = Input.is_action_pressed("nitro")
	if player.nitro_held and not was_boosting and player.nitro > 0.2 \
			and Input.is_action_just_pressed("nitro"):
		BoostAudio.play_player()  # centred, a little quieter than before
	if Input.is_action_just_pressed("reset_car"):
		reset_player()


## Puts the player back on the nearest road, facing along it.
func reset_player() -> void:
	var at := world.nearest_node(player.position)
	var way := (world.nodes[world.exits[at][0]] - world.nodes[at]).normalized()
	player.place_at(world.nodes[at], atan2(way.x, way.z))
	camera.snap_to(player)


## Cars are treated as circles that push each other apart when they touch.
func _bump_cars() -> void:
	for i in cars.size():
		var a := cars[i]
		for j in range(i + 1, cars.size()):
			var b := cars[j]
			var between := b.position - a.position
			var gap_squared := between.length_squared()
			if gap_squared >= 6.25 or gap_squared < 0.000001:
				continue
			var gap := sqrt(gap_squared)
			var push := between / gap * (2.5 - gap) * 0.5
			var a_before := a.position
			var b_before := b.position
			a.position -= push
			b.position += push
			world.collide(a, a_before)  # a shove must not put anyone through a wall
			world.collide(b, b_before)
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
