class_name Cruiser
extends RefCounted
## The brain of an NPC in Free Drive. It drives from dot to dot on the road graph
## (see FreeWorld). Each time it reaches a dot, it picks a connected dot at random.

var car: Car
var world: FreeWorld
var from := 0        # the dot it just left
var to := 0          # the dot it is driving to
var after := 0       # the dot it will head for next, chosen early so it can brake for turns
var lane := 3.5      # meters right of the middle of the road
var pace := 1.0      # some drivers are a bit faster than others
var oval_lane := 0.0

var stuck_time := 0.0
var check_timer := 0.0
var check_spot := Vector3.ZERO
var patience := 0.0  # counts up while waiting behind another car


func _init(npc: Car, map: FreeWorld, start: int) -> void:
	car = npc
	world = map
	pace = randf_range(0.88, 1.12)
	oval_lane = [-10.0, -3.5, 3.5, 10.0].pick_random()
	respawn(start)


## Put the car on the road at a dot, facing somewhere it can go.
func respawn(at: int) -> void:
	from = at
	to = _pick_next(-1, from)
	after = _pick_next(from, to)
	lane = _lane_for(from, to)
	var way := (world.nodes[to] - world.nodes[from]).normalized()
	var spot := world.nodes[from].lerp(world.nodes[to], 0.3) + Vector3(-way.z, 0, way.x) * lane
	car.place_at(spot, atan2(way.x, way.z))
	stuck_time = 0.0
	check_timer = 0.0
	check_spot = spot


func _pick_next(came_from: int, at: int) -> int:
	var choices: Array = Array(world.exits[at]).filter(func(n: int): return n != came_from)
	if choices.is_empty():
		return came_from  # dead end: turn around
	return choices.pick_random()


func _lane_for(a: int, b: int) -> float:
	if world.kinds[a] == FreeWorld.Kind.OVAL and world.kinds[b] == FreeWorld.Kind.OVAL:
		return oval_lane
	return 3.5


func drive(delta: float, everyone: Array[Car]) -> void:
	var a := world.nodes[from]
	var b := world.nodes[to]
	var way := (b - a).normalized()
	var target := b + Vector3(-way.z, 0, way.x) * lane
	var remaining := (target - car.position).dot(way)

	var on_oval := world.kinds[from] == FreeWorld.Kind.OVAL and world.kinds[to] == FreeWorld.Kind.OVAL
	var reach := 14.0 if on_oval and world.kinds[after] == FreeWorld.Kind.OVAL else 6.0
	if remaining < reach:
		from = to
		to = after
		after = _pick_next(from, to)
		lane = _lane_for(from, to)
		return

	# Steer at the target dot.
	var look := target - car.position
	var error := wrapf(atan2(look.x, look.z) - car.yaw, -PI, PI)
	car.steer = clampf(-error * 3.2, -1.0, 1.0)

	# How fast do we want to go on this kind of road?
	var wanted := 17.0
	if on_oval:
		wanted = 50.0
	elif world.kinds[from] == FreeWorld.Kind.LINK or world.kinds[to] == FreeWorld.Kind.LINK:
		wanted = 25.0
	wanted *= pace
	# Slow down in time if there is a corner coming.
	var next_way := (world.nodes[after] - b).normalized()
	if way.dot(next_way) < 0.85:
		wanted = minf(wanted, sqrt(81.0 + 2.0 * 26.0 * maxf(remaining - 6.0, 0.0)))
	if absf(error) > 0.7:
		wanted = minf(wanted, 10.0)

	wanted = _mind_traffic(delta, everyone, wanted)
	car.throttle = 1.0 if car.speed < wanted else 0.0
	car.brake = 1.0 if car.speed > wanted + 3.0 and car.speed > 2.0 else 0.0
	_check_stuck(delta)


## Simple manners: slow down for a car close in front. If we have waited too long,
## creep forward anyway so two cars can never wait for each other forever.
func _mind_traffic(delta: float, everyone: Array[Car], wanted: float) -> float:
	var nose := Vector3(sin(car.yaw), 0, cos(car.yaw))
	var see := 7.0 + car.speed * 0.55
	var limit := wanted
	for other in everyone:
		if other == car:
			continue
		var gap := other.position - car.position
		var ahead := gap.dot(nose)
		if ahead < 0.5 or ahead > see:
			continue
		if absf(gap.dot(Vector3(-nose.z, 0, nose.x))) > 2.6:
			continue
		limit = minf(limit, maxf(other.speed * 0.9, 0.0) + (ahead - 6.0) * 1.5)
	if limit < 3.0:
		patience += delta
		if patience > 2.0:
			return 6.0
	else:
		patience = maxf(patience - delta, 0.0)
	return maxf(limit, 0.0)


## If we have barely moved for a few seconds, or ended up facing nonsense, start over.
func _check_stuck(delta: float) -> void:
	check_timer += delta
	if check_timer < 1.0:
		return
	check_timer = 0.0
	if car.position.distance_to(check_spot) < 3.0:
		stuck_time += 1.0
	else:
		stuck_time = 0.0
	check_spot = car.position
	var lost := car.position.distance_to(world.nodes[to]) > 260.0 or not car.position.is_finite()
	if stuck_time >= 5.0 or lost:
		respawn(from)
