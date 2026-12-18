extends SceneTree
# Lets 23 NPCs cruise Free Drive for ten simulated minutes and reports how they behave.

var scene: Node = null
var frames := 0
var last := {}
var respawns := 0
var escaped := 0
var in_house := 0
var samples := 0
var oval_samples := 0
var moving_samples := 0
var jumps_at: Array = []


func _initialize() -> void:
	seed(5)


func _physics_process(_delta: float) -> bool:
	if scene == null:
		if root.get_child_count() == 0 or root.get_node_or_null("Game") == null:
			return false
		root.get_node("Settings").npc_count = 23
		root.get_node("Settings").trail_mode = 2
		scene = load("res://scenes/free_drive.tscn").instantiate()
		root.add_child(scene)
		return false
	frames += 1
	var world = scene.world
	for car in scene.cars:
		if car.is_player:
			continue
		if last.has(car) and car.position.distance_to(last[car]) > 7.0:
			respawns += 1
			if jumps_at.size() < 12:
				jumps_at.append("%.0fs from %v" % [frames / 60.0, Vector3(last[car]).round()])
		last[car] = car.position
		if frames % 15 == 0:
			samples += 1
			if car.speed > 3.0:
				moving_samples += 1
			var d: float = world.oval_distance(car.position)
			if d > world.OUTER:
				escaped += 1
			if d > world.INNER:
				oval_samples += 1
			for house in world.houses:
				if house.has_point(Vector2(car.position.x, car.position.z)):
					in_house += 1
					break
	if frames % (60 * 120) == 0:
		print("  %2d min | moving %.0f%% | on the oval %.0f%% | rescued so far: %d" % [frames / 3600, 100.0 * moving_samples / samples, 100.0 * oval_samples / samples, respawns])
		samples = 0
		oval_samples = 0
		moving_samples = 0
	if frames >= 60 * 600:
		print("NPC cars: ", scene.drivers.size())
		print("outside the outer wall: ", escaped)
		print("inside a building: ", in_house)
		print("rescued from being stuck, total: ", respawns)
		for line in jumps_at:
			print("   ", line)
		return true
	return false
