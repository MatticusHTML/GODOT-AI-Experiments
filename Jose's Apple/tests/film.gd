extends SceneTree
## Records the preview film in three shots. Run with --write-movie and --fixed-fps 20 (see README).
const HERO := 76   # the apple the middle shot follows

var main: Node3D
var cam: Camera3D
var fps := 20.0

func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 32
	main = load("res://scenes/main.tscn").instantiate()
	main.auto_drop = false
	root.add_child(main)
	cam = main.get_node("Camera")
	cam.film = true
	_run()

func _frames(seconds: float) -> int:
	return int(seconds * fps)

func _front(x: float, y: float) -> int:
	# the hanging apple nearest to a spot on the front of the tree
	var best := -1
	var d := 1e9
	for i in main.apples.size():
		var h: Vector3 = main.apples[i].home
		var e := Vector2(h.x - x, h.y - y).length() - h.z * 0.6
		if main.apples[i].on and i != HERO and e < d:
			d = e
			best = i
	return best

func _run() -> void:
	# let the grass apples settle before the first kept frame (cut off when the GIF is made)
	_wide(0.0)
	for i in _frames(2.0):
		await process_frame
	# 1. the whole tree, apples dropping here and there
	var drops := {0.2: Vector2(-0.9, 2.2), 0.7: Vector2(1.2, 2.3), 1.2: Vector2(0.1, 2.9), 1.6: Vector2(-1.4, 1.8), 2.1: Vector2(0.8, 1.7), 2.5: Vector2(-0.4, 1.7), 2.9: Vector2(1.5, 1.9), 3.2: Vector2(-0.6, 2.6)}
	var n := _frames(3.7)
	for i in n:
		for t: float in drops:
			if int(t * fps) == i:
				main.drop(_front(drops[t].x, drops[t].y))
		_wide(float(i) / n)
		await process_frame
	# 2. one apple lets go in slow motion, and the camera rides down with it
	var home: Vector3 = main.apples[HERO].home + Vector3(0, -0.13, 0)
	var out := Vector3(home.x + 0.25, 0, home.z).normalized()
	var at := home
	var body: RigidBody3D
	cam.fov = 36.0
	Engine.time_scale = 0.6
	n = _frames(4.8)
	for i in n:
		if i == _frames(0.9):
			Engine.time_scale = 0.24
			body = main.drop(HERO)
		if body:
			at = at.lerp(body.position, 0.55)
			if body.position.y < 0.35:
				Engine.time_scale = move_toward(Engine.time_scale, 0.7, 0.03)
		var k := smoothstep(home.y, 0.2, at.y)
		cam.look_at_from_position(at + out * lerpf(1.15, 1.35, k) + Vector3(0, lerpf(0.10, 0.32, k), 0), at + Vector3(0, 0.03, 0))
		await process_frame
	# 3. a big shake and it rains apples
	Engine.time_scale = 0.75
	n = _frames(3.8)
	for i in n:
		var k := float(i) / n
		if i == _frames(0.4):
			main.shake = 1.4
		if i >= _frames(0.5) and i < _frames(2.3) and i % 2 == 0:
			main.drop(_front(main._rng.randf_range(-1.5, 1.6), main._rng.randf_range(1.4, 2.8)))
		cam.fov = 50.0
		cam.look_at_from_position(Vector3(2.0 - k * 0.35, 0.55, 3.9 - k * 0.25), Vector3(0.45, 1.25, 0.3))
		await process_frame
	quit()

func _wide(k: float) -> void:
	cam.fov = 40.0
	var a := lerpf(0.42, 0.24, k)
	cam.look_at_from_position(Vector3(sin(a) * 6.5, 1.55, cos(a) * 6.5), Vector3(0.05, 1.8, 0))
