extends SceneTree
## The commercial's camera director. It plays the shot list in commercial/timeline.json using
## the REAL game: it loads the game's own scenes, lets bots drive, and puts a camera where the
## shot says. Run it through Godot's movie maker, see commercial/render.py:
##
##   godot --path <project> --write-movie out.avi --fixed-fps 30 --resolution 1920x1080 -s director.gd
##
## Nothing in the game itself knows this exists.

## >>> The Final Boss's portrait in the speech bubbles. Point this at another picture to re-render. <<<
const BOSS_PORTRAIT_FILE := "res://assets/portraits/final_boss.webp"

var tl: Dictionary
var fps := 30
var frame := 0
var total := 0.0

var game: Node
var settings: Node
var UI: GDScript
var CarBuilder: GDScript
var Scenery: GDScript
var Cruiser: GDScript
var RivalDriver: GDScript

var shotcam := Camera3D.new()
var layer := CanvasLayer.new()
var cover := TextureRect.new()
var flash := ColorRect.new()
var tag_box: Label
var speaker := PanelContainer.new()
var speaker_pic := TextureRect.new()
var speaker_name: Label
var speaker_text: Label
var frames_rect := TextureRect.new()
var frames_dir := ""

var shots: Array = []
var shot: Dictionary = {}
var shot_index := -1
var shot_t := 0.0            # seconds into the current shot
var stage := "idle"          # idle -> loading -> running
var scene: Node = null       # the scene the current shot is filming
var kind := ""
var load_wait := 0
var studio_car: Node3D = null
var ui_done := {}
var cam_pos_smooth := Vector3.ZERO
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	var path := "timeline.json"
	for a in args:
		if a.begins_with("--timeline="):
			path = a.trim_prefix("--timeline=")
		if a.begins_with("--frames="):
			frames_dir = a.trim_prefix("--frames=")
	tl = JSON.parse_string(FileAccess.get_file_as_string(path))
	fps = tl.fps
	total = tl.total
	shots = tl.shots
	game = root.get_node("Game")
	settings = root.get_node("Settings")
	UI = load("res://scripts/ui.gd")
	CarBuilder = load("res://scripts/car_builder.gd")
	Scenery = load("res://scripts/scenery.gd")
	Cruiser = load("res://scripts/cruiser.gd")
	RivalDriver = load("res://scripts/rival_driver.gd")
	rng.seed = 2026
	settings.trail_mode = 2
	_build_overlay()
	root.add_child(shotcam)
	shotcam.far = 4500.0
	stage = "idle"
	set_meta("ready", true)


func _build_overlay() -> void:
	layer.layer = 60  # above the game, below the CRT filter at 100
	root.add_child(layer)
	frames_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frames_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frames_rect.stretch_mode = TextureRect.STRETCH_SCALE
	frames_rect.visible = false
	layer.add_child(frames_rect)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.visible = false
	layer.add_child(cover)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)

	tag_box = UI.label("", 44, UI.YELLOW)
	tag_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tag_box.offset_left = -900
	tag_box.offset_right = -46
	tag_box.offset_top = 30
	tag_box.offset_bottom = 100
	tag_box.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layer.add_child(tag_box)

	speaker.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	speaker.offset_left = 60
	speaker.offset_right = -60
	speaker.offset_top = -150
	speaker.offset_bottom = -26
	speaker.visible = false
	layer.add_child(speaker)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	speaker.add_child(row)
	speaker_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	speaker_pic.custom_minimum_size = Vector2(104, 104)
	row.add_child(speaker_pic)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	speaker_name = UI.label("", 26, Color.WHITE)
	speaker_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.add_child(speaker_name)
	speaker_text = UI.label("", 27, Color.WHITE)
	speaker_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	speaker_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speaker_text.custom_minimum_size.x = 960
	words.add_child(speaker_text)


# --- The main loop: one pass per movie frame --------------------------------------------------------

func _process(_delta: float) -> bool:
	if stage == "idle" and not has_meta("ready"):
		return false
	var t := float(frame) / fps
	if t >= total:
		return true
	_update_shot_schedule(t)
	if stage == "running":
		shot_t = t - float(shot.t)
		_run_shot()
	_update_overlay(t)
	frame += 1
	return false


func _update_shot_schedule(t: float) -> void:
	# The logo, then the shots, then the end card, are all just "what is on screen at time t".
	if t < tl.logo_end:
		_show_frames("intro", t, 0.0)
		return
	if t >= tl.end_card:
		_show_frames("endcard", t, float(tl.end_card))
		return
	frames_rect.visible = false
	var wanted := shot_index
	while wanted + 1 < shots.size() and t >= float(shots[wanted + 1].t) - 0.0001:
		wanted += 1
	if wanted != shot_index:
		shot_index = wanted
		shot = shots[shot_index]
		_begin_shot()
	if stage == "loading":
		load_wait -= 1
		if load_wait <= 0 or (scene != null and is_instance_valid(scene) and scene == current_scene):
			_setup_shot()
			stage = "running"
			cover.visible = false


func _show_frames(folder: String, t: float, t0: float) -> void:
	var n := int((t - t0) * fps)
	var path := "%s/%s/f%04d.png" % [frames_dir, folder, n]
	if FileAccess.file_exists(path):
		frames_rect.texture = ImageTexture.create_from_image(Image.load_from_file(path))
	frames_rect.visible = true
	cover.visible = false
	if stage == "running":
		_end_shot()
	stage = "idle"
	shot_index = -1 if folder == "intro" else shot_index


func _begin_shot() -> void:
	# Freeze the last picture over the screen while the next scene loads, so there is never a black frame.
	if root.get_texture() != null and frame > 0:
		cover.texture = ImageTexture.create_from_image(root.get_texture().get_image())
		cover.visible = true
	_end_shot()
	kind = shot.kind
	stage = "loading"
	load_wait = 6
	scene = null
	ui_done = {}
	Engine.time_scale = 1.0
	settings.trail_mode = int(shot.get("trail", 2))
	match kind:
		"race":
			_load_race()
		"free":
			_load_free()
		"studio":
			_load_studio()
		"ui":
			_load_ui()
		"citadel":
			game.boss_race = true
			game.free_drive = false
			change_scene_to_file("res://scenes/boss_intro.tscn")
			await process_frame
			scene = current_scene


func _end_shot() -> void:
	Engine.time_scale = 1.0


func _car(id: String) -> Dictionary:
	for c in game.cars:
		if c.id == id:
			return c
	return game.cars[0]


# --- Racing shots -----------------------------------------------------------------------------------

## Picks the random seed that makes the game choose the rivals we want.
func _seed_for(player: Dictionary, wanted: Array) -> int:
	for s in 4000:
		seed(s)
		var pool: Array = game.cars.filter(func(c): return c.id != player.id)
		pool.shuffle()
		var first: Array = pool.slice(0, 3).map(func(c): return c.id)
		if wanted.all(func(w): return first.has(w)):
			return s
	return 0


func _load_race() -> void:
	game.boss_race = shot.get("boss", false)
	game.free_drive = false
	game.level = int(shot.level)
	game.player_car = _car(shot.player)
	if shot.has("neon"):
		game.player_car["neon"] = String(shot.neon)  # filming copy only: a bolder trail colour
	seed(_seed_for(game.player_car, shot.get("rivals", [])))
	change_scene_to_file("res://scenes/race.tscn")
	_wait_for_scene()


func _wait_for_scene() -> void:
	await process_frame
	await process_frame
	scene = current_scene


func _setup_shot() -> void:
	scene = current_scene
	match kind:
		"race":
			_setup_race()
		"free":
			_setup_free()
		"studio":
			pass  # built already
		"ui":
			_setup_ui()
		"citadel":
			_setup_citadel()


func _setup_race() -> void:
	var race := scene
	_ensure_rivals(race, shot.get("rivals", []))
	race.hud.visible = false
	race.engine_sound.stop()
	race.state = 1
	race.countdown = 0.0
	race.hud.message.text = ""
	race.set_physics_process(false)  # we step the race ourselves, so we can steer events
	race.banter.enabled = false     # no driver chatter in the commercial (the voices there are scripted)
	var track = race.track
	var idx := int(float(track.count()) * float(shot.at))
	idx = clampi(idx, Track_START(), track.count() - 120)
	var spots: Array = shot.get("lineup", [[0, -2.5, 50], [14, 2.5, 50], [28, -2.5, 50], [40, 2.5, 50]])
	for i in race.cars.size():
		var s: Array = spots[mini(i, spots.size() - 1)]
		race.cars[i].place(track, idx + int(s[0]), float(s[1]))
		race.cars[i].speed = float(s[2])
	race.autopilot = RivalDriver.new(race.player, float(shot.skill))
	race.autopilot.skill = float(shot.skill)
	if shot.get("boss", false):
		race.cars[1].nitro = race.cars[1].boost_share
	if shot.get("slow", 1.0) != 1.0:
		Engine.time_scale = float(shot.slow)
	if shot.get("results", false):
		var length: float = track.race_length()
		for i in race.cars.size():
			race.cars[i].place(track, track.finish_index - 6 - i * 16, [-2.0, 2.0, -2.0, 2.0][i])
			race.cars[i].speed = 55.0
	if shot.get("throne", false):
		race.cars[0].place(track, track.finish_index - 90, 2.0)
		race.cars[1].place(track, track.finish_index - 70, -2.0)
		race.cars[0].speed = 50.0
		race.cars[1].speed = 50.0
	shotcam.make_current()
	cam_pos_smooth = Vector3.ZERO


## The game picks its rivals at random. If it did not pick the ones this shot needs,
## swap the missing ones in for rivals we don't need.
func _ensure_rivals(race: Node, wanted: Array) -> void:
	for id in wanted:
		if race.cars.any(func(c): return c.data.id == id):
			continue
		for i in range(1, race.cars.size()):
			if not wanted.has(race.cars[i].data.id):
				for child in race.cars[i].get_children():
					child.queue_free()
				race.cars[i].setup(_car(id), false)
				break


func Track_START() -> int:
	return 30


func _physics_process(delta: float) -> bool:
	if stage != "running" or kind != "race" or scene == null or not is_instance_valid(scene):
		return false
	var race := scene
	if not race.has_method("_read_controls"):
		return false
	race._read_controls(delta)
	# Scripted boosts: [car, from second, to second] into the shot.
	for b in shot.get("boost", []):
		if shot_t >= float(b[1]) and shot_t <= float(b[2]):
			var who: Node = race.cars[_which(b[0], race.cars)]
			who.nitro_held = true
			who.nitro = who.boost_share
	if shot.get("boss_burn", false) or shot.get("fire_boss", false):
		var boss = race.cars[1]
		boss.nitro = boss.boost_share
	for car in race.cars:
		car.step(delta, race.track)
	race._bump_cars()
	race.race_time += delta
	if shot.get("results", false):
		race._check_finish(delta)
		if race.cars[0].finished and race.state == 1:
			race.time_since_first_finish = 99.0
		race._check_finish(delta)
	return false


# --- Free Drive shots ---------------------------------------------------------------------------------

func _load_free() -> void:
	game.boss_race = false
	game.boost_lab = false
	game.free_drive = true
	game.player_car = _car(shot.player)
	settings.npc_count = int(shot.npcs)
	seed(7 + shot_index)
	change_scene_to_file("res://scenes/free_drive.tscn")
	_wait_for_scene()


func _setup_free() -> void:
	var free := scene
	free.hud.visible = false
	free.engine_sound.stop()
	var world = free.world
	var spot: Vector3 = Vector3(-43.5, 0, -150)
	var node_near := Vector3(-40, 0, -120)
	match str(shot.at):
		"plaza":
			node_near = Vector3(-40, 0, -40)
		"oval":
			node_near = Vector3(330, 0, 120)
	var start: int = world.nearest_node(node_near)
	var cruise = Cruiser.new(free.player, world, start)
	free.drivers.append(cruise)
	free.player.speed = 14.0 if str(shot.at) != "oval" else 45.0
	shotcam.make_current()


# --- Showroom shots -----------------------------------------------------------------------------------

func _load_studio() -> void:
	var stage_node := Node3D.new()
	var env = Scenery.environment(Color("a020ff"))
	env.environment.fog_enabled = false
	env.environment.ambient_light_energy = 1.6
	env.environment.ambient_light_color = Color(0.7, 0.55, 0.95)
	stage_node.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, 35, 0)
	key.light_energy = 2.3
	stage_node.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-4, 4, -5)
	rim.light_color = Color("ff2b4f")
	rim.light_energy = 5.0
	rim.omni_range = 16.0
	stage_node.add_child(rim)

	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(500, 500)
	var grid := ShaderMaterial.new()
	grid.shader = load("res://assets/shaders/grid.gdshader")
	grid.set_shader_parameter("color", Color("b03cff"))
	plane.material = grid
	floor_mesh.mesh = plane
	floor_mesh.position.y = -0.02
	stage_node.add_child(floor_mesh)
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 4.2
	cyl.bottom_radius = 4.2
	cyl.height = 0.06
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color(0.02, 0.01, 0.05)
	disc_mat.metallic = 0.8
	disc_mat.roughness = 0.2
	cyl.material = disc_mat
	disc.mesh = cyl
	disc.position.y = -0.03
	stage_node.add_child(disc)
	# A ring of neon bars behind the car
	for n in 9:
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.35, 11.0, 0.35)
		box.material = load("res://scripts/car_builder.gd").glow_material([Color("ff2bd6"), Color("00e5ff"), Color("ffe14d")][n % 3], 2.2)
		bar.mesh = box
		var a := deg_to_rad(-70.0 + n * 17.5)
		bar.position = Vector3(sin(a) * 15.0, 5.0, -cos(a) * 15.0)
		stage_node.add_child(bar)

	var data := _car(shot.car)
	studio_car = CarBuilder.build(data)
	stage_node.add_child(studio_car)
	change_scene_to_node(stage_node)
	_wait_for_scene()
	shotcam.make_current()


# --- Screens from the real game ----------------------------------------------------------------------------

func _load_ui() -> void:
	game.boss_race = false
	game.free_drive = false
	game.player_car = _car("kaeru")
	var scene_name := str(shot.scene)
	if scene_name == "challenger":
		scene_name = "win_screen"
	change_scene_to_file("res://scenes/%s.tscn" % scene_name)
	_wait_for_scene()


func _setup_ui() -> void:
	shotcam.current = false
	if str(shot.scene) == "car_select":
		await process_frame


func _setup_citadel() -> void:
	var intro := scene
	intro.set_process(false)
	for child in intro.get_children():
		if child is CanvasLayer:
			child.visible = false
	intro.camera.make_current()


func _run_shot() -> void:
	match kind:
		"race":
			place_camera(scene.cars)
		"free":
			place_camera(scene.cars)
		"studio":
			place_camera([studio_car])
		"ui":
			_run_ui()
		"citadel":
			var flight: float = scene.total * 0.66
			var u := clampf(shot_t / float(shot.dur), 0.0, 1.0)
			scene.clock = flight * lerpf(float(shot.clock[0]), float(shot.clock[1]), u)
			scene._move_camera()
			scene.fade.color.a = 0.0


func _run_ui() -> void:
	match str(shot.scene):
		"car_select":
			var ids: Array = shot.cars
			var which := mini(int(shot_t / (float(shot.dur) / ids.size())), ids.size() - 1)
			if not ui_done.has(which):
				ui_done[which] = true
				for b in scene.find_children("*", "Button", true, false):
					if b.tooltip_text.ends_with(_car_name(ids[which])):
						b.grab_focus()
		"settings":
			for k in range(shot.trail_cycle.size()):
				if shot_t >= float(shot.trail_cycle[k]) and not ui_done.has(k):
					ui_done[k] = true
					var label: String = ["LIGHT", "ON", "OFF"][k]
					for b in scene.find_children("*", "Button", true, false):
						if b.toggle_mode and b.text.replace(">", "").replace("<", "").strip_edges() == label:
							b.button_pressed = true
		"challenger":
			if shot_t >= float(shot.appear) and not ui_done.has("slam"):
				ui_done["slam"] = true
				for b in scene.find_children("*", "Button", true, false):
					if b.text == "FINAL CHALLENGER!":
						# Bigger than in the game, because this is the big moment of the ad.
						b.add_theme_font_size_override("font_size", 64)
						b.offset_left = -520
						b.offset_right = 520
						b.offset_top = 8
						b.offset_bottom = 118
						b.pivot_offset = Vector2(520, 55)
						b._appear()


## A car given as a number (its place in the line-up) or as a name like "tora".
func _which(who, cars: Array) -> int:
	if who is String:
		for i in cars.size():
			if cars[i].data.id == who:
				return i
		return 0
	return mini(int(who), cars.size() - 1)


func _car_name(id: String) -> String:
	return str(_car(id).car)


# --- The camera ----------------------------------------------------------------------------------------

func place_camera(targets: Array) -> void:
	var spec: Dictionary = shot.cam
	var u := clampf(shot_t / float(shot.dur), 0.0, 1.0)
	var e := smoothstep(0.0, 1.0, u)
	var dt := 1.0 / fps
	var pos: Vector3
	var aim: Vector3
	if spec.has("static"):
		# A fixed camera beside the road near the finish. It watches the cars pass, then tips up to the throne.
		var track = scene.track
		var here: int = track.finish_index - 30
		pos = track.points[here] + track.rights[here] * 14.0 + Vector3.UP * 2.4
		var tgt: Node3D = targets[int(spec.get("target", 0))]
		var last: int = track.count() - 1
		var throne_top: Vector3 = track.points[last] + track.forwards[last] * 210.0 + Vector3.UP * 190.0
		aim = (tgt.position + Vector3.UP * 1.2).lerp(throne_top, smoothstep(0.9, float(shot.dur) - 0.1, shot_t))
	elif spec.has("orbit_center"):
		var c: Array = spec.orbit_center
		var deg: Array = spec.deg
		var a := deg_to_rad(lerpf(float(deg[0]), float(deg[1]), u))
		var radius: float = float(spec.radius)
		pos = Vector3(c[0] + sin(a) * radius, float(spec.height), c[2] + cos(a) * radius)
		aim = Vector3(c[0], c[1], c[2])
	else:
		var target: Node3D = targets[_which(spec.get("follow", 0), targets)]
		var yaw: float = target.rotation.y
		var orbit = spec.get("orbit", [0, 0])
		yaw += deg_to_rad(lerpf(float(orbit[0]), float(orbit[1]), u)) if orbit is Array else deg_to_rad(float(orbit) * shot_t)
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var right := Vector3(-cos(yaw), 0, sin(yaw))
		var off: Array = spec.off
		var o: Array = off if not (off[0] is Array) else [lerpf(off[0][0], off[1][0], e), lerpf(off[0][1], off[1][1], e), lerpf(off[0][2], off[1][2], e)]
		var look: Array = spec.get("look", [0, 1, 0])
		pos = target.position + right * float(o[0]) + Vector3.UP * float(o[1]) + fwd * float(o[2])
		aim = target.position + right * float(look[0]) + Vector3.UP * float(look[1]) + fwd * float(look[2])
		if spec.has("lag") and cam_pos_smooth != Vector3.ZERO:
			var k := 1.0 - exp(-dt / maxf(float(spec.lag), 0.001))
			pos = cam_pos_smooth.lerp(pos, k)
		cam_pos_smooth = pos
	var sway := Vector3(sin(shot_t * 2.3), sin(shot_t * 3.1 + 1.0), cos(shot_t * 1.9)) * 0.012
	var shake: float = float(spec.get("shake", 0.0))
	if shake > 0.0:
		sway += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake
	shotcam.position = pos + sway
	shotcam.look_at(aim)
	var fov = spec.get("fov", 70)
	shotcam.fov = lerpf(float(fov[0]), float(fov[1]), e) if fov is Array else float(fov)
	shotcam.make_current()


# --- Speech bubbles, captions and flashes ------------------------------------------------------------------

func _update_overlay(t: float) -> void:
	# Who is talking right now? (If two overlap, show the one who started last.)
	var current: Dictionary = {}
	for line in tl.lines:
		if t >= float(line.start) and t <= float(line.start) + float(line.dur) + 0.25:
			current = line
	speaker.visible = not current.is_empty()
	# Over the end card the bubble shrinks to a single line so the logo stays clear.
	var compact := t >= float(tl.end_card)
	speaker.offset_top = -78 if compact else -150
	speaker_pic.visible = not compact
	speaker_name.visible = not compact
	if speaker.visible:
		var color := Color(String(current.color))
		speaker.add_theme_stylebox_override("panel", UI.box(color, Color(0.02, 0, 0.06, 0.9)))
		speaker_name.text = String(current.name)
		speaker_name.add_theme_color_override("font_color", color)
		speaker_pic.texture = _portrait(String(current.portrait))
		var sofar := clampf((t - float(current.start)) / (float(current.dur) * 0.92), 0.0, 1.0)
		speaker_text.text = ("%s: " % current.name if compact else "") + String(current.text)
		speaker_text.visible_ratio = sofar
	# The little caption at the top right
	var showing := ""
	if not shot.is_empty() and t >= float(tl.logo_end) and t < float(tl.end_card):
		var into := t - float(shot.t)
		showing = String(shot.get("tag", ""))
		tag_box.visible = showing != "" and into < float(shot.dur)
		tag_box.text = showing
		tag_box.modulate.a = clampf(into / 0.12, 0.0, 1.0)
		tag_box.offset_left = -900 + (1.0 - clampf(into / 0.18, 0.0, 1.0)) * 380.0
		tag_box.offset_right = -46 + (1.0 - clampf(into / 0.18, 0.0, 1.0)) * 380.0
	else:
		tag_box.visible = false
	# A white flash for a few frames on shots marked flash, and on the first beat after the logo
	var flash_alpha := 0.0
	if not shot.is_empty() and shot.get("flash", false) and t >= float(shot.t):
		flash_alpha = clampf(0.65 - (t - float(shot.t)) * 4.5, 0.0, 0.65)
	flash.color.a = flash_alpha


var portrait_cache := {}

func _portrait(id: String) -> Texture2D:
	if not portrait_cache.has(id):
		var path := BOSS_PORTRAIT_FILE if id == "final_boss" else "res://assets/portraits/%s.webp" % id
		var tex: Texture2D = null
		if path.begins_with("res://"):
			tex = load(path)
		else:
			tex = ImageTexture.create_from_image(Image.load_from_file(path))
		portrait_cache[id] = tex
	return portrait_cache[id]
