class_name BossStun
extends CanvasLayer
## The Final Boss's move: he STUNS you, twice per boss race (STUNS_PER_RACE).
##
## Each stun has its own window of the race (STUN_WINDOWS), so they are spaced apart. When a stun is due and the
## road is safe, all your controls stop working for STUN_DURATION seconds. Your car just rolls on.
## You get a red screen-edge pulse with a glitch flicker, the word STUNNED, a low roar, and the Boss mocks you
## with a voice line in a little picture box in the corner (a different line each time). The Boss himself is not affected.
## Both stuns happen again on every retry.
##
## The numbers (how many, how long, when) are at the top of scripts/track_defs.gd. The safe-road rules are below.

# --- What counts as a safe moment ---
const ROLL_SECONDS := 1.8        # the car, rolling straight on, must stay on the road this long (stun + a moment to recover)
const WALL_MARGIN := 2.5         # ... staying at least this many meters inside both walls the whole way
const START_WALL_MARGIN := 3.5   # and be at least this far from a wall right now
const MIN_SPEED := 20.0          # not while crawling or stopped
const FINISH_BUFFER := 120.0     # not within this many meters of the finish line
const COAST_DECEL := 9.0         # how fast a coasting car slows (the same number as car.gd uses for "no throttle")
const STING_DB := -9.0           # the stun sound: the boss roar, mixed low

var race: Node
var enabled := true       # tests and the commercial can switch it off
var active := false       # true while you are stunned
var done := false         # true once every stun of this race has happened
var time_left := 0.0
var triggers: Array[float] = []   # for each stun: the share of the race when it becomes "due" (random, picked at the start)
var stuns_done := 0               # how many have happened so far this race
var last_stun_ended := -1000.0    # race time when the last stun ended (for the spacing rule)
var stunned_at_progress := -1.0   # how far along the race the most recent stun began
var taunt_path := ""              # which voice line the most recent stun used (tests look at this)
var taunt_paths: Array[String] = []   # every taunt used so far this race, in order

## The "due" moment of the first stun. Tests set this to make a stun come early.
var trigger_at: float:
	get:
		return triggers[0] if not triggers.is_empty() else 1.0
	set(value):
		if not triggers.is_empty():
			triggers[0] = value

var pulse := ColorRect.new()
var label: Label
var comm := CommBox.new()
var clock := 0.0
var glow := 0.0


func setup(race_node: Node) -> void:
	race = race_node
	layer = 2
	var rng := RandomNumberGenerator.new()
	if Game.ai_seed >= 0:
		rng.seed = hash([Game.ai_seed, "stun"])
	else:
		rng.randomize()
	for n in mini(TrackDefs.STUNS_PER_RACE, TrackDefs.STUN_WINDOWS.size()):
		var window: Vector2 = TrackDefs.STUN_WINDOWS[n]
		triggers.append(rng.randf_range(window.x, window.y))

	pulse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/danger_edges.gdshader")
	pulse.material = mat
	pulse.visible = false
	add_child(pulse)

	label = UI.label("STUNNED", 120, Color("ff1f3d"))
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.visible = false
	add_child(label)
	add_child(comm)


## Called every physics frame by the race while it is being raced.
func update(delta: float) -> void:
	clock += delta
	if active:
		time_left -= delta
		if time_left <= 0.0:
			active = false
			last_stun_ended = race.race_time
	elif enabled and not done and race.state == race.State.RACING and not race.player.finished:
		var progress: float = race.player.distance / race.track.race_length()
		if progress >= maxf(triggers[stuns_done], TrackDefs.STUN_NEVER_BEFORE) and progress <= TrackDefs.STUN_NEVER_AFTER \
				and race.race_time - last_stun_ended >= TrackDefs.STUN_MIN_GAP and is_safe_spot():
			_start(progress)
	_show(delta)


func _start(progress: float) -> void:
	active = true
	stuns_done += 1
	done = stuns_done >= triggers.size()
	time_left = TrackDefs.STUN_DURATION
	stunned_at_progress = progress
	Banter.interrupt_for_stun()   # any driver line stops; the stun taunt owns the corner box for a few seconds
	Sfx.play("boss_boost", STING_DB)  # the sting: the boss roar, low (an existing sound; nothing new was made)
	_taunt()


## Is it safe to take the controls away right now? Roll the car forward along the way it is moving, slowing down
## as it would while coasting, and check it stays on the road, away from the walls, for ROLL_SECONDS.
func is_safe_spot() -> bool:
	var player: Car = race.player
	var track: Track = race.track
	if player.speed < MIN_SPEED:
		return false
	var index := player.index
	if absf(track.lateral(player.position, index)) > track.half_width - START_WALL_MARGIN:
		return false
	var direction := Vector3(sin(player.move_angle), 0.0, cos(player.move_angle))
	var pos := player.position
	var speed := player.speed
	var travelled := 0.0
	var t := 0.0
	while t < ROLL_SECONDS:
		speed = maxf(speed - COAST_DECEL * 0.1, 0.0)
		pos += direction * speed * 0.1
		travelled += speed * 0.1
		index = track.closest_index(pos, index)
		if absf(track.lateral(pos, index)) > track.half_width - WALL_MARGIN:
			return false
		t += 0.1
	return track.race_length() - player.distance > travelled + FINISH_BUFFER


## The Boss mocks you. Dan gets his own two frog jokes; everyone else gets one of five. Never the same line twice in a
## row, so the two stuns of one race (and the first stun of a retry) always differ.
func _taunt() -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/boss_stun.json"))
	var pool: Array = lines.dan if Game.player_car.id == "kaeru" else lines.generic
	var options := pool.filter(func(p): return p != Game.last_stun_line)
	if options.is_empty():
		options = pool
	taunt_path = options[randi() % options.size()]
	taunt_paths.append(taunt_path)
	Game.last_stun_line = taunt_path
	comm.show_line(Game.portrait(Game.boss().car), Color("ff1f3d"), true, load(taunt_path), 0.0, 2.0, "BanterBoss")


## The red edge pulse with a quick flicker, and the word STUNNED. Only while stunned.
func _show(delta: float) -> void:
	glow = move_toward(glow, 1.0 if active else 0.0, delta * (10.0 if active else 3.0))
	pulse.visible = glow > 0.01
	var flicker := 0.7 + 0.3 * sin(clock * 11.0)
	if active and fmod(clock, 0.18) < 0.045:
		flicker *= 0.35  # a quick glitch dropout
	pulse.material.set_shader_parameter("amount", glow * flicker)
	label.visible = active
	if active:
		label.modulate = Color(1, 1, 1, 0.65 + 0.35 * flicker)
		label.position.x = randf_range(-5.0, 5.0) if fmod(clock, 0.18) < 0.045 else 0.0
