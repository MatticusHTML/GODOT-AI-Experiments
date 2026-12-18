class_name FreeWorld
extends Node3D
## The Free Drive map: a small neon village surrounded by a big NASCAR-style oval.
## This script knows where everything is: it handles the walls (collide) and keeps
## the "road graph" the NPC drivers follow. FreeScenery draws it.

# The oval is a "stadium" shape: two straights joined by two half circles.
const STRAIGHT := 700.0        # length of each straight
const RADIUS := 330.0          # radius of the curves, measured to the middle of the road
const WIDTH := 32.0            # width of the oval road
const INNER := RADIUS - WIDTH / 2.0
const OUTER := RADIUS + WIDTH / 2.0

# The village is a grid of streets.
const STREETS := [-200.0, -120.0, -40.0, 40.0, 120.0, 200.0]
const STREET_WIDTH := 14.0
const FOUNTAIN_RADIUS := 10.5

const CAR_RADIUS := 1.3

# Four roads join the village to the oval: [village end, point where it meets the oval].
const LINKS := [
	[Vector3(200, 0, 40), Vector3(330, 0, 40)],            # east
	[Vector3(-200, 0, -40), Vector3(-330, 0, -40)],        # west
	[Vector3(40, 0, 200), Vector3(40, 0, 677.567)],        # north
	[Vector3(-40, 0, -200), Vector3(-40, 0, -677.567)],    # south
]
const GAP_HALF := 14.0  # half the width of the opening in the inner wall at each link

var houses: Array[Rect2] = []          # footprints of everything solid in the village (x, z)
var trees: Array[Vector3] = []

# Road graph: points, which points each one leads to, and what kind of road it is.
enum Kind { VILLAGE, LINK, OVAL }
var nodes: Array[Vector3] = []
var exits: Array[PackedInt32Array] = []
var kinds: Array[int] = []


func build() -> void:
	_plan_village()
	_build_graph()
	FreeScenery.build(self)


# --- Shapes --------------------------------------------------------------------------

## The nearest point on the line down the middle of the stadium.
static func spine_point(p: Vector3) -> Vector3:
	return Vector3(0, 0, clampf(p.z, -STRAIGHT / 2.0, STRAIGHT / 2.0))


## How far `p` is from that middle line. INNER..OUTER means "on the oval road".
static func oval_distance(p: Vector3) -> float:
	return Vector2(p.x, p.z - spine_point(p).z).length()


## A point on the middle of the oval road, `t` meters around it, in driving order.
static func oval_point(t: float) -> Vector3:
	t = fposmod(t, oval_length())
	var arc := PI * RADIUS
	if t < STRAIGHT:
		return Vector3(RADIUS, 0, STRAIGHT / 2.0 - t)
	t -= STRAIGHT
	if t < arc:
		var a := -t / RADIUS
		return Vector3(RADIUS * cos(a), 0, -STRAIGHT / 2.0 + RADIUS * sin(a))
	t -= arc
	if t < STRAIGHT:
		return Vector3(-RADIUS, 0, -STRAIGHT / 2.0 + t)
	t -= STRAIGHT
	var b := PI - t / RADIUS
	return Vector3(RADIUS * cos(b), 0, STRAIGHT / 2.0 + RADIUS * sin(b))


static func oval_length() -> float:
	return 2.0 * STRAIGHT + TAU * RADIUS


## Is `p` in one of the four openings in the inner wall?
static func in_gap(p: Vector3) -> bool:
	for link in LINKS:
		var a: Vector3 = link[0]
		var b: Vector3 = link[1]
		var along := (b - a).normalized()
		var rel := p - a
		if rel.dot(along) > 0.0 and absf(rel.dot(Vector3(-along.z, 0, along.x))) < GAP_HALF:
			return true
	return false


# --- Village layout ------------------------------------------------------------------

func _plan_village() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1986  # same village every time
	for bx in STREETS.size() - 1:
		for bz in STREETS.size() - 1:
			if bx == 2 and bz == 2:
				continue  # the middle block is the plaza
			var x0: float = STREETS[bx] + STREET_WIDTH / 2.0
			var z0: float = STREETS[bz] + STREET_WIDTH / 2.0
			var size: float = STREETS[bx + 1] - STREETS[bx] - STREET_WIDTH
			# Four buildings per block, one in each corner, with trees between them.
			for cx in 2:
				for cz in 2:
					var w := rng.randf_range(17.0, 23.0)
					var d := rng.randf_range(17.0, 23.0)
					var x := x0 + 4.0 if cx == 0 else x0 + size - 4.0 - w
					var z := z0 + 4.0 if cz == 0 else z0 + size - 4.0 - d
					houses.append(Rect2(x, z, w, d))
			trees.append(Vector3(x0 + size / 2.0, 0, z0 + 8.0))
			trees.append(Vector3(x0 + size / 2.0, 0, z0 + size - 8.0))


# --- Road graph ----------------------------------------------------------------------

func _add_node(p: Vector3, kind: int) -> int:
	nodes.append(p)
	exits.append(PackedInt32Array())
	kinds.append(kind)
	return nodes.size() - 1


func _join(a: int, b: int, both_ways := true) -> void:
	exits[a].append(b)
	if both_ways:
		exits[b].append(a)


func _build_graph() -> void:
	# A point at every village intersection, joined to its neighbours.
	var n := STREETS.size()
	for ix in n:
		for iz in n:
			_add_node(Vector3(STREETS[ix], 0, STREETS[iz]), Kind.VILLAGE)
	for ix in n:
		for iz in n:
			if ix + 1 < n:
				_join(ix * n + iz, (ix + 1) * n + iz)
			if iz + 1 < n:
				_join(ix * n + iz, ix * n + iz + 1)

	# Points around the oval, one way only (left turns, like NASCAR).
	var stops: Array[float] = []
	var arc := PI * RADIUS
	var junctions: Array[float] = [
		STRAIGHT / 2.0 - 40.0,                          # east link
		STRAIGHT + acos(-40.0 / RADIUS) * RADIUS,       # south link
		STRAIGHT + arc + STRAIGHT / 2.0 - 40.0,         # west link
		2.0 * STRAIGHT + arc + (PI - acos(40.0 / RADIUS)) * RADIUS,  # north link
	]
	var t := 0.0
	while t < oval_length() - 20.0:
		if junctions.all(func(j: float): return absf(j - t) > 18.0):
			stops.append(t)
		t += 45.0
	stops.append_array(junctions)
	stops.sort()
	var first := nodes.size()
	for s in stops:
		_add_node(oval_point(s), Kind.OVAL)
	for i in stops.size():
		_join(first + i, first + (i + 1) % stops.size(), false)

	# The four links between village and oval.
	for link in LINKS:
		var village_end := _nearest_of(link[0], Kind.VILLAGE)
		var oval_end := _nearest_of(link[1], Kind.OVAL)
		var middle := _add_node((link[0] as Vector3).lerp(link[1], 0.5), Kind.LINK)
		_join(village_end, middle)
		_join(middle, oval_end)


func _nearest_of(p: Vector3, kind: int) -> int:
	var best := -1
	var best_d := INF
	for i in nodes.size():
		if kinds[i] == kind and nodes[i].distance_squared_to(p) < best_d:
			best_d = nodes[i].distance_squared_to(p)
			best = i
	return best


func nearest_node(p: Vector3) -> int:
	var best := 0
	var best_d := INF
	for i in nodes.size():
		if nodes[i].distance_squared_to(p) < best_d:
			best_d = nodes[i].distance_squared_to(p)
			best = i
	return best


# --- Walls ---------------------------------------------------------------------------

## Keeps a car out of walls and buildings. Call it right after the car has moved,
## passing where the car was before it moved.
func collide(car: Car, before: Vector3) -> void:
	var p := car.position
	var m := CAR_RADIUS

	# Outer wall of the oval: nobody leaves.
	var d := oval_distance(p)
	if d > OUTER - m:
		var out := (p - spine_point(p)).normalized()
		p = spine_point(p) + out * (OUTER - m)
		_slide(car, -out)

	# Inner wall, except at the four openings. Stay on the side you came from.
	d = oval_distance(p)
	if not in_gap(p):
		var side := 1.0 if oval_distance(before) > INNER else -1.0
		if (d - INNER) * side < m:
			var out := (p - spine_point(p)).normalized()
			p = spine_point(p) + out * (INNER + side * m)
			_slide(car, out * side)

	# Buildings: push out through the nearest side.
	if absf(p.x) < 215.0 and absf(p.z) < 215.0:
		for house in houses:
			var box := house.grow(m)
			if not box.has_point(Vector2(p.x, p.z)):
				continue
			var left := p.x - box.position.x
			var right := box.end.x - p.x
			var near := p.z - box.position.y
			var far := box.end.y - p.z
			var least := minf(minf(left, right), minf(near, far))
			var normal: Vector3
			if least == left:
				normal = Vector3.LEFT
			elif least == right:
				normal = Vector3.RIGHT
			elif least == near:
				normal = Vector3.FORWARD
			else:
				normal = Vector3.BACK
			p += normal * least
			_slide(car, normal)
		var from_fountain := Vector3(p.x, 0, p.z)
		if from_fountain.length() < FOUNTAIN_RADIUS + m:
			var normal := from_fountain.normalized() if from_fountain.length() > 0.01 else Vector3.BACK
			p = normal * (FOUNTAIN_RADIUS + m)
			_slide(car, normal)

	car.position = p


## Turns "I drove into a wall" into "I scrape along the wall". `normal` points away from it.
func _slide(car: Car, normal: Vector3) -> void:
	var way := 1.0 if car.speed >= 0.0 else -1.0
	var moving := Vector3(sin(car.move_angle), 0, cos(car.move_angle)) * way
	var into := -moving.dot(normal)
	if into <= 0.0:
		return
	car.speed *= 1.0 - clampf(into * 0.55, 0.0, 0.65)
	var along := moving + normal * into
	if along.length() > 0.05:
		along = along.normalized() * way
		car.move_angle = atan2(along.x, along.z)
		car.yaw = lerp_angle(car.yaw, car.move_angle, 0.12)
	if absf(car.speed) > 8.0:
		car.scraped.emit()
