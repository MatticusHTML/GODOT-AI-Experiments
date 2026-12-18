class_name Track
extends Node3D
## Turns a list of straights and turns (see track_defs.gd) into a centerline:
## a long row of points, STEP meters apart. Everything else in the race
## (walls, rival steering, positions, the finish line) is measured against it.

const STEP := 2.0       # meters between centerline points
const START_INDEX := 30 # the start line is 60 m from the very beginning of the road
const RUNOFF := 100     # points of extra road after the finish line, to slow down on

var def: Dictionary
var points := PackedVector3Array()   # position of each centerline point
var forwards := PackedVector3Array() # which way the road goes at that point (flat)
var rights := PackedVector3Array()   # which way is "right" at that point
var curvature := PackedFloat32Array() # 0 = straight, bigger = tighter corner
var half_width := 8.0
var finish_index := 0


func build(track_def: Dictionary) -> void:
	def = track_def
	half_width = def.width / 2.0
	var pos := Vector3.ZERO
	var heading := 0.0  # radians, 0 = facing +Z

	for seg in def.segments:
		var length: float
		var turn_per_meter := 0.0
		if seg[0] == "S":
			length = seg[1]
		else:
			var angle := deg_to_rad(float(seg[1]))
			length = absf(angle) * seg[2]
			turn_per_meter = -angle / length  # turning right makes the heading smaller
		var steps := maxi(1, roundi(length / STEP))
		for i in steps:
			_add_point(pos, heading, absf(turn_per_meter))
			heading += turn_per_meter * length / steps
			pos += Vector3(sin(heading), 0, cos(heading)) * STEP
	_add_point(pos, heading, 0.0)

	# The last RUNOFF points are after the finish line.
	finish_index = points.size() - RUNOFF
	_add_hills()


func _add_point(pos: Vector3, heading: float, curve: float) -> void:
	points.append(pos)
	var f := Vector3(sin(heading), 0, cos(heading))
	forwards.append(f)
	rights.append(Vector3(-f.z, 0, f.x))
	curvature.append(curve)


## Gentle rolling hills, flat at the start and at the finish.
func _add_hills() -> void:
	for i in points.size():
		var t := float(i) / points.size()
		var fade := smoothstep(0.04, 0.15, t) * (1.0 - smoothstep(0.85, 0.95, t))
		var s := i * STEP
		var p := points[i]
		p.y = def.hills * fade * (1.0 + 0.7 * sin(s / 137.0) + 0.3 * sin(s / 53.0))
		points[i] = p


func count() -> int:
	return points.size()


## Index of the centerline point closest to `pos`. `hint` is where it was last frame,
## so we only need to search a little way either side.
func closest_index(pos: Vector3, hint: int) -> int:
	var best := hint
	var best_d := INF
	for i in range(maxi(0, hint - 25), mini(points.size(), hint + 25)):
		var dx := points[i].x - pos.x
		var dz := points[i].z - pos.z
		var d := dx * dx + dz * dz
		if d < best_d:
			best_d = d
			best = i
	return best


## How far right (+) or left (-) of the centerline `pos` is, in meters.
func lateral(pos: Vector3, index: int) -> float:
	return (pos - points[index]).dot(rights[index])


## Distance driven along the track, in meters. Negative before the start line.
func distance_along(pos: Vector3, index: int) -> float:
	return (index - START_INDEX) * STEP + (pos - points[index]).dot(forwards[index])


func race_length() -> float:
	return (finish_index - START_INDEX) * STEP


func height_at(pos: Vector3, index: int) -> float:
	var along := (pos - points[index]).dot(forwards[index]) / STEP
	var other := clampi(index + (1 if along > 0 else -1), 0, points.size() - 1)
	return lerpf(points[index].y, points[other].y, clampf(absf(along), 0.0, 1.0))


func heading_at(index: int) -> float:
	return atan2(forwards[index].x, forwards[index].z)
