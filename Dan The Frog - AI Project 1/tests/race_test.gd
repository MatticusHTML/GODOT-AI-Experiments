extends SceneTree
# Headless test: an AI drives the player's car through all three races.

var level := 0
var race: Node = null
var frames := 0
var game: Node
var max_lateral := 0.0


func _initialize() -> void:
	seed(7)


func _start_level() -> void:
	game.level = level
	race = load("res://scenes/race.tscn").instantiate()
	root.add_child(race)
	var t = race.track
	race.autopilot = load("res://scripts/rival_driver.gd").new(race.player, 0.97)
	var worst := INF
	for i in range(0, t.count(), 3):
		for j in range(i + 90, t.count(), 3):
			worst = minf(worst, Vector2(t.points[i].x - t.points[j].x, t.points[i].z - t.points[j].z).length())
	print("L%d %s | length %.0f m | closest non-neighbour road %.1f m (road width %.1f)" % [level + 1, t.def.name, t.race_length(), worst, t.half_width * 2])
	frames = 0
	max_lateral = 0.0


func _physics_process(_delta: float) -> bool:
	if game == null:
		game = root.get_node("Game")
		game.player_car = game.cars[12]
		_start_level()
		return false
	frames += 1
	for car in race.cars:
		max_lateral = maxf(max_lateral, absf(race.track.lateral(car.position, car.index)))
	if race.state == 2 or frames > 60 * 400:
		var line := ""
		for car in race.standings():
			line += "  %s%s %.1fs" % [car.data.driver, "*" if car.is_player else "", car.finish_time]
			if not car.finished:
				line += " (%.0f m)" % car.distance
		print("   %s | max sideways %.1f m |%s" % ["finished" if race.state == 2 else "TIMED OUT", max_lateral, line])
		race.free()
		paused = false
		level += 1
		if level > 2:
			return true
		_start_level()
	return false
