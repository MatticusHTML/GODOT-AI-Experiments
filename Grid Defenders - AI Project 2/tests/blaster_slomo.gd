extends SceneTree
## Films one pilot's blaster in slow motion from every side, in the real mission over the Moon.
## Record:  PILOT=zuzu Godot --write-movie zuzu.avi --resolution 1920x1080 --fixed-fps 60 --path <project> -s tests/blaster_slomo.gd
##   PILOT    zuzu, pixel (Byte), rhys (Redline), or anyone else
##   SLOW     how slow (default 0.08 = about 12 times slower)
##   QUICK    1 = a short test, half a second or so per angle
## Prints "SEG <name> <first frame> <frames>" for every angle, for cutting and labels.

# name, seconds of film, camera, what it looks at, field of view. Positions count from the ship, or from the target if the name is "hit".
const SHOTS := [
	["front", 6.0, Vector3(0.0, 1.3, -17.0), Vector3(0, -0.25, -2.0), 24.0],
	["front_side", 6.0, Vector3(4.2, 1.8, -14.0), Vector3(0.5, -0.1, -3.5), 32.0],
	["gun", 5.0, Vector3(2.6, 0.9, -6.5), Vector3(0, 0, -2.0), 45.0],
	["side", 4.0, Vector3(11.0, 0.6, -4.5), Vector3(0, 0, -4.5), 50.0],
	["top", 4.0, Vector3(0.0, 14.0, -4.5), Vector3(0, 0, -4.5), 50.0],
	["behind", 4.0, Vector3(3.2, 2.2, 6.0), Vector3(0, 0, -12.0), 55.0],
	["hit", 5.0, Vector3(7.0, 3.0, 9.0), Vector3(0, 0, 1.5), 45.0],
]
const SHIP := Vector2(0, 1)
const TARGET := Vector3(0, 1, -45)

var ms: Node
var enemy: Dictionary
var cam: Camera3D
var ready := false
var shot := -1
var left := 0
var clock := 0.0            # game seconds
var blink_meta := -1.0
var blink_from := -1.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(7)
	var game := root.get_node("Game")
	game.unlocked = 2
	game.mission_id = 2
	game.set_squad(OS.get_environment("PILOT") if OS.has_environment("PILOT") else "zuzu", [])
	change_scene_to_file("res://scenes/mission.tscn")
	await create_timer(0.3).timeout
	ms = current_scene
	ms.god = true
	ms.intro.skip()
	while ms.in_intro:
		await create_timer(0.05).timeout
	ms.ev_i = ms.events.size()             # no level script: only the target below
	ms.rail.position.z -= 400.0 - ms.dist
	ms.dist = 400.0
	for w in ms.wingmen:
		w.node.queue_free()
	ms.wingmen.clear()
	for c in ms.get_children():
		if c is CanvasLayer:
			c.visible = false
	for c in ms.rail.get_children():
		if c is GPUParticles3D:
			c.visible = false              # the speed streaks look like shots in slow motion
	await create_timer(1.5).timeout
	ms.center_t = 0.0
	ms._spawn_air("tessera", "line", 1)
	enemy = ms.enemies[-1]
	enemy.hp = 9999
	enemy.pattern = "mines"                # this pattern never shoots; its mines are switched off below
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 1600.0
	ms.rail.add_child(cam)
	ready = true
	Input.action_press("fire")
	await create_timer(0.6).timeout        # so the first angle starts with shots already flying
	cam.make_current()
	Engine.time_scale = float(OS.get_environment("SLOW")) if OS.has_environment("SLOW") else 0.08
	_next()


func _next() -> void:
	shot += 1
	if shot >= SHOTS.size():
		print("DONE")
		quit()
		return
	left = int(float(SHOTS[shot][1]) * (10.0 if OS.get_environment("QUICK") == "1" else 60.0))
	print("SEG %s %d %d" % [SHOTS[shot][0], Engine.get_frames_drawn(), left])


func _process(delta: float) -> bool:
	if not ready or not is_instance_valid(ms):
		return false
	ms.p = SHIP
	ms.pv = Vector2.ZERO
	enemy.mine_t = 99.0
	enemy.rel = TARGET
	# the enemy's white blink is limited by counting physics frames, which do not slow down: hold it back in game time
	clock += delta
	var at: float = enemy.node.get_meta("blink_at", -1.0)
	if at != blink_meta:
		blink_from = clock
	if blink_from >= 0.0 and clock - blink_from < ShotFX.BLINK_GAP:
		at = float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
		enemy.node.set_meta("blink_at", at)
	blink_meta = at
	if shot < 0 or shot >= SHOTS.size():
		return false
	var s: Array = SHOTS[shot]
	var base: Vector3 = TARGET if s[0] == "hit" else Vector3(SHIP.x, SHIP.y, 0)
	cam.fov = s[4]
	cam.position = base + s[2]
	cam.look_at(ms.rail.to_global(base + s[3]), Vector3.FORWARD if s[0] == "top" else Vector3.UP)
	left -= 1
	if left <= 0:
		_next()
	return false
