class_name Trail
extends MeshInstance3D
## The light trail behind a car. Which kind depends on Settings.trail_mode:
##   LIGHT = two short red streaks from the tail lights
##   ON    = a Tron-style ribbon on the road, in the car's neon color
##
## It remembers where the car was for the last moment or two and draws a ribbon
## through those points. Old points fade out, so a trail never grows forever.

enum Mode { OFF, LIGHT, ON }

const MAX_POINTS := 48        # hard cap on how many points a trail can have
const LIGHT_SECONDS := 0.55   # how long a tail-light streak lasts
const ON_SECONDS := 2.4       # how long the ground ribbon lasts
const TAIL_COLOR := Color(1.0, 0.08, 0.16)

static var shared_material: ShaderMaterial

var car: Node3D
var mode: int = Mode.OFF
var color := Color.WHITE
var rear_z := -2.2            # where the back bumper is, in the car's own space
var lifetime := 1.0

# A ring buffer: fixed-size arrays that get reused, so nothing is created per frame.
var spots: Array[Transform3D] = []
var times := PackedFloat32Array()
var newest := -1
var used := 0
var clock := 0.0
var ribbon := ImmediateMesh.new()


func setup(owner_car: Node3D, trail_mode: int, data: Dictionary) -> void:
	car = owner_car
	mode = trail_mode
	lifetime = LIGHT_SECONDS if mode == Mode.LIGHT else ON_SECONDS
	color = TAIL_COLOR if mode == Mode.LIGHT else Color(String(data.neon))
	rear_z = -CarBuilder.BODIES[data.body].length / 2.0
	spots.resize(MAX_POINTS)
	times.resize(MAX_POINTS)
	top_level = true  # the trail stays where it was drawn instead of moving with the car
	mesh = ribbon
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shared_material == null:
		shared_material = ShaderMaterial.new()
		shared_material.shader = load("res://assets/shaders/trail.gdshader")
	material_override = shared_material


func _ready() -> void:
	global_transform = Transform3D.IDENTITY


func _physics_process(delta: float) -> void:
	clock += delta
	var now := car.global_transform
	if used > 0:
		var moved := now.origin.distance_to(spots[newest].origin)
		if moved > 8.0:
			used = 0  # the car was teleported (reset, respawn): start a fresh trail
		elif moved < 0.25:
			_draw(now)
			return
	# Spread the points out so MAX_POINTS always covers the whole lifetime.
	if used == 0 or clock - times[newest] >= lifetime / (MAX_POINTS - 2):
		newest = (newest + 1) % MAX_POINTS
		spots[newest] = now
		times[newest] = clock
		used = mini(used + 1, MAX_POINTS)
	_draw(now)


func _draw(now: Transform3D) -> void:
	ribbon.clear_surfaces()
	# Forget points that have faded out completely.
	while used > 0 and clock - times[(newest - used + 1 + MAX_POINTS) % MAX_POINTS] > lifetime:
		used -= 1
	if used < 1:
		return
	if mode == Mode.LIGHT:
		# Each tail light gets a flat ribbon and an upright one, so it shows from any angle.
		for x: float in [-0.58, 0.58]:
			_strip(now, Vector3(x - 0.27, 0.72, rear_z), Vector3(x + 0.27, 0.72, rear_z))
			_strip(now, Vector3(x, 0.6, rear_z), Vector3(x, 0.84, rear_z))
	else:
		_strip(now, Vector3(-0.75, 0.09, rear_z), Vector3(0.75, 0.09, rear_z))


## Draws one ribbon. `a` and `b` are its two edges, measured from the car.
func _strip(now: Transform3D, a: Vector3, b: Vector3) -> void:
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	ribbon.surface_set_color(Color(color, 1.0))
	ribbon.surface_set_uv(Vector2(0, 0))
	ribbon.surface_add_vertex(now * a)
	ribbon.surface_set_uv(Vector2(1, 0))
	ribbon.surface_add_vertex(now * b)
	for n in used:
		var i := (newest - n + MAX_POINTS) % MAX_POINTS
		var fade := clampf(1.0 - (clock - times[i]) / lifetime, 0.0, 1.0)
		ribbon.surface_set_color(Color(color, fade * fade))
		ribbon.surface_set_uv(Vector2(0, 0))
		ribbon.surface_add_vertex(spots[i] * a)
		ribbon.surface_set_uv(Vector2(1, 0))
		ribbon.surface_add_vertex(spots[i] * b)
	ribbon.surface_end()
