class_name Intro
extends Node
## The takeoff cutscene at the start of a mission.
##   Mission 1: the squad rests on four pillars, 90 m up on the arms of the Grid Defenders tower. The clamps swing open, the
##              pillars slide away, and the squad dives off the tower into the avenue (scripts/launch_tower.gd).
##   Mission 2: the squad sits on the deck of the carrier Bastion above the Moon, lifts off the deck and launches.
## Grid Control clears the launch, you say your takeoff line, a wingman says theirs. Fire, Enter or Esc skips it.
## Everything is placed in the mission's world; the rail starts moving partway through, so the base falls behind.

var LENGTH := 9.5
var ROLL_AT := 5.6            # the rail (and the squad) starts moving here
var tower: LaunchTower        # Mission 1's launch site, in the new look

var m: Node3D                 # the mission
var t := 0.0
var site: Node3D              # the launch base or carrier (stays where it is in the world)
var ships: Array = []         # {node, pad: Vector3, slot: Vector3, is_player, w}
var deck_y := 0.0
var rolling := false
var done := false
var bars: Array = []
var hint: Label
var pad_lights: Array = []    # materials that blink in sequence
var puffed := false
var _layer: CanvasLayer


func start(mission: Node3D, layer: CanvasLayer) -> void:
	m = mission
	_layer = layer
	site = Node3D.new()
	site.name = "LaunchSite"
	m.add_child(site)
	if m.mission == 1 and m.new_look:
		LENGTH = 13.5
		ROLL_AT = 7.2
		tower = LaunchTower.new()
		site.add_child(tower)
		tower.setup(m)
	elif m.mission == 1:
		deck_y = m.GROUND_Y + 0.9
		_build_base()
	elif m.new_look:
		# the carrier Bastion (tools/level_overhaul/moon_base.py), hanging high over the Moon
		deck_y = -3.2
		LENGTH = 11.0
		site.position.y = m.rail.position.y
		var c := MeshInstance3D.new()
		c.mesh = CityKit.prop("Carrier", "hq")
		c.position = Vector3(0, deck_y - 0.9, 0)
		site.add_child(c)
	else:
		deck_y = -3.2
		_build_carrier()
	# every ship starts parked under its formation slot
	ships.append({"node": m.player, "slot": Vector3.ZERO, "is_player": true})
	for w in m.wingmen:
		ships.append({"node": w.node, "slot": w.home, "is_player": false, "w": w})
	for s in ships:
		var slot: Vector3 = s.slot
		s["pad"] = Vector3(slot.x, deck_y, slot.z + 6.0)
		if m.mission == 2 and m.new_look:
			s.pad.y = deck_y - 0.72 - LaunchTower.ship_box(m.player_ship if s.is_player else s.node).position.y
		if tower:
			s.pad = tower.rest(ships.find(s), m.player_ship if s.is_player else s.node)
		s.node.position = s.pad
		if s.has("w"):
			s.w.pos = s.pad
	for sh in [m.player_ship] + m.wingmen.map(func(w): return w.node):
		ShipBuilder.set_thrust(sh, 0.0)
	# letterbox and a skip hint
	for top in [true, false]:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.anchor_right = 1.0
		if top:
			r.offset_bottom = 70
		else:
			r.anchor_top = 1.0
			r.anchor_bottom = 1.0
			r.offset_top = -70
		layer.add_child(r)
		bars.append(r)
	hint = UI.mono("FIRE / ENTER: SKIP", 12, Color(1, 1, 1, 0.45))
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -190
	hint.offset_top = -44
	layer.add_child(hint)
	m.hud.visible = false
	# the radio: Grid Control clears the launch, then you, then your squad leader
	m.comm.say("control", Game.chatter_text("control", "m%d_launch" % m.mission),
		Game.chatter_voice("control", "m%d_launch" % m.mission), 0.4, 3, 20.0)
	m.comm.say(Game.pilot, Game.chatter_text(Game.pilot, "takeoff"), Game.chatter_voice(Game.pilot, "takeoff"), 0.4, 2, 20.0)
	if m.wingmen.size() > 0:
		var lead: String = m.wingmen[0].id
		m.comm.say(lead, Game.chatter_text(lead, "takeoff"), Game.chatter_voice(lead, "takeoff"), 0.4, 2, 20.0)
	_place_camera()


func skip() -> void:
	if not done:
		t = LENGTH


func step(delta: float) -> void:
	if done:
		return
	t += delta
	var ignite := smoothstep(1.0, 2.2, t)
	var lift := smoothstep(2.2, 5.8, t)
	if tower:
		ignite = smoothstep(4.2, 6.2, t)
		tower.step(t)
	for s in ships:
		var n: Node3D = s.node
		var pos: Vector3 = s.pad.lerp(s.slot, lift)
		# a little bob as the engines catch, and the ships settle into formation
		pos.y += sin(t * 9.0 + s.slot.x) * 0.06 * ignite * (1.0 - lift)
		if m.mission == 2 and m.new_look:        # straight up off the deck first, so no tail scrapes it when the nose rises
			pos.y += 1.6 * smoothstep(1.0, 2.4, t) * (1.0 - lift)
		var ship: Node3D = m.player_ship if s.is_player else n
		if tower:
			tower.fly(s, ships.find(s), n, ship, t, LENGTH, delta, ignite)
			continue
		n.position = pos
		if s.has("w"):
			s.w.pos = pos
		ShipBuilder.set_thrust(ship, ignite * (1.0 + 0.8 * (1.0 - absf(lift - 0.5) * 2.0)) * (1.6 if rolling else 1.0))
		ship.rotation = Vector3(0.12 * lift * (1.0 - lift) * 4.0, 0.0, 0.0)
	if t > (5.2 if tower else 1.4) and not puffed:
		puffed = true
		for s in ships:
			if not tower:
				FX.explode(site, s.node.global_position + Vector3(0, -0.6, 0), 0.7, Color(0.55, 0.55, 0.58))
		Audio.play("boost", -2.0, 0.7)
	for i in pad_lights.size():
		var mat: StandardMaterial3D = pad_lights[i]
		var phase := fmod(t * 3.0 - i * 0.25, 2.0)
		mat.emission_energy_multiplier = 3.0 if phase < 0.5 else 0.6
	rolling = t >= ROLL_AT
	_place_camera()
	if t >= LENGTH:
		finish()


func finish() -> void:
	if done:
		return
	done = true
	t = LENGTH
	for s in ships:
		s.node.position = s.slot
		if s.has("w"):
			s.w.pos = s.slot
	m.player_ship.rotation = Vector3.ZERO
	if tower:
		tower.stop()
	for b in bars:
		b.queue_free()
	hint.queue_free()
	m.hud.visible = true
	m._end_intro()


# ---------------------------------------------------------------- camera: three shots, blended

func _place_camera() -> void:
	var cam: Camera3D = m.cam
	if tower:
		tower.film(cam, t, LENGTH)
		return
	var g := deck_y
	var shots: Array
	if m.mission == 1:
		shots = [
			[0.0, Vector3(26, g + 2.5, 26), Vector3(0, g + 1.5, -6)],        # wide and low across the pads
			[3.0, Vector3(18, g + 5.0, 18), Vector3(0, g + 3.0, -6)],
			[5.4, Vector3(8, 4.0, 22), Vector3(0, 1.0, -8)],                   # crane up as they climb
			[LENGTH, Vector3(0, 3.0, 14), Vector3(0, 1.0, -40)],               # settle into the chase view
		]
	elif m.new_look:
		shots = [
			[0.0, Vector3(-74, g + 20.0, -92), Vector3(0, g - 1.0, -6)],     # along the carrier's flank, its name lit up
			[3.2, Vector3(-40, g + 9.0, -52), Vector3(0, g + 0.5, 2)],
			[6.0, Vector3(-12, g + 6.0, 24), Vector3(0, 0.5, -12)],
			[LENGTH, Vector3(0, 3.0, 14), Vector3(0, 1.0, -40)],
		]
	else:
		shots = [
			[0.0, Vector3(-30, g + 9.0, -26), Vector3(0, g + 0.5, 4)],       # from the carrier's tower, down the deck
			[3.0, Vector3(-16, g + 5.0, -14), Vector3(0, g + 1.5, 2)],
			[5.4, Vector3(-6, 3.5, 20), Vector3(0, 0.5, -10)],
			[LENGTH, Vector3(0, 3.0, 14), Vector3(0, 1.0, -40)],
		]
	var a: Array = shots[0]
	var b: Array = shots[-1]
	for i in shots.size() - 1:
		if t >= shots[i][0] and t <= shots[i + 1][0]:
			a = shots[i]
			b = shots[i + 1]
			break
	var k := smoothstep(0.0, 1.0, clampf((t - a[0]) / maxf(0.01, b[0] - a[0]), 0.0, 1.0))
	var pos: Vector3 = (a[1] as Vector3).lerp(b[1], k)
	var look: Vector3 = (a[2] as Vector3).lerp(b[2], k)
	cam.position = pos
	cam.look_at(m.rail.global_position + look, Vector3.UP)


# ---------------------------------------------------------------- the two launch sites

func _glow(c: Color, e := 2.0) -> StandardMaterial3D:
	var mat := FX.glow_mat(c, e).duplicate() as StandardMaterial3D
	return mat


func _box(size: Vector3, pos: Vector3, color: Color, metal := 0.3) -> MeshInstance3D:
	return ShipBuilder.part(site, ShipBuilder.box(size.x, size.y, size.z), ShipBuilder.mat(color, 0.0, metal, 0.6), pos)


func _build_base() -> void:
	var g: float = m.GROUND_Y
	# concrete apron under the pads, with runway lights
	_box(Vector3(70, 0.3, 70), Vector3(0, g + 0.1, -6), Color(0.38, 0.4, 0.42), 0.1)
	for i in 14:
		for side in [-1, 1]:
			var mat := _glow(Color(1.0, 0.75, 0.3), 2.5)
			pad_lights.append(mat)
			ShipBuilder.part(site, ShipBuilder.box(0.5, 0.2, 0.5), mat, Vector3(side * 33.0, g + 0.35, 26.0 - i * 4.6))
	# a launch pad under each ship: a dark disc with a glowing ring
	for s in [Vector3(0, 0, 6)] + m.wingmen.map(func(w): return w.home + Vector3(0, 0, 6)):
		var disc := CylinderMesh.new()
		disc.top_radius = 4.2
		disc.bottom_radius = 4.4
		disc.height = 0.3
		ShipBuilder.part(site, disc, ShipBuilder.mat(Color(0.16, 0.18, 0.22), 0.0, 0.5, 0.5), Vector3(s.x, g + 0.35, s.z))
		var tor := TorusMesh.new()
		tor.inner_radius = 3.6
		tor.outer_radius = 3.9
		tor.rings = 32
		tor.ring_segments = 4
		var lm := _glow(Color(0.3, 0.9, 1.0), 2.5)
		pad_lights.append(lm)
		ShipBuilder.part(site, tor, lm, Vector3(s.x, g + 0.55, s.z))
	# control tower, hangars and fuel tanks
	_box(Vector3(5, 22, 5), Vector3(-34, g + 11, -24), Color(0.62, 0.64, 0.68))
	_box(Vector3(9, 4, 9), Vector3(-34, g + 23, -24), Color(0.5, 0.53, 0.58))
	ShipBuilder.part(site, ShipBuilder.box(9.2, 1.4, 9.2), FX.glow_mat(Color(0.45, 0.8, 1.0), 2.0), Vector3(-34, g + 23.2, -24))
	for h in 3:
		var hangar := CylinderMesh.new()
		hangar.top_radius = 9.0
		hangar.bottom_radius = 9.0
		hangar.height = 22.0
		hangar.radial_segments = 16
		ShipBuilder.part(site, hangar, ShipBuilder.mat(Color(0.45, 0.48, 0.5), 0.0, 0.5, 0.6), Vector3(42, g, -10 - h * 24),
			Vector3(90, 0, 0))
		ShipBuilder.part(site, ShipBuilder.box(10, 0.8, 0.4), FX.glow_mat(Color(1.0, 0.8, 0.4), 2.0), Vector3(42, g + 7.5, 1.2 - h * 24))
	for i in 3:
		var tank := CylinderMesh.new()
		tank.top_radius = 3.0
		tank.bottom_radius = 3.0
		tank.height = 9.0
		ShipBuilder.part(site, tank, ShipBuilder.mat(Color(0.85, 0.86, 0.88), 0.0, 0.3, 0.4), Vector3(-30 + i * 7, g + 4.5, 34))
	# a Grid banner: three tall poles with team-colored lights
	for i in 3:
		_box(Vector3(0.4, 12, 0.4), Vector3(-14 + i * 14, g + 6, 32), Color(0.3, 0.3, 0.35))
		ShipBuilder.part(site, ShipBuilder.box(1.2, 1.2, 1.2), FX.glow_mat([Color(0.3, 0.6, 1.0), Color(1.0, 0.55, 0.2),
			Color(0.7, 0.4, 1.0)][i], 3.0), Vector3(-14 + i * 14, g + 12.4, 32))


func _build_carrier() -> void:
	# the carrier Bastion: a long armored deck floating above the Moon
	var top := deck_y - 0.9
	_box(Vector3(48, 6.0, 120), Vector3(0, top - 3.0, -10), Color(0.32, 0.35, 0.4), 0.5)
	_box(Vector3(40, 0.2, 116), Vector3(0, top + 0.1, -10), Color(0.2, 0.22, 0.26), 0.3)
	_box(Vector3(52, 2.0, 30), Vector3(0, top - 5.0, 30), Color(0.28, 0.3, 0.34), 0.5)
	# launch lanes: a row of lights down the deck under each ship that chase forward
	for lane in [Vector3.ZERO] + m.wingmen.map(func(w): return w.home):
		for i in 12:
			var mat := _glow(Color(0.4, 0.9, 1.0), 2.5)
			pad_lights.append(mat)
			ShipBuilder.part(site, ShipBuilder.box(0.6, 0.15, 1.6), mat, Vector3(lane.x, top + 0.25, lane.z + 8.0 - i * 6.0))
	# the island tower on the right edge, with lit windows
	_box(Vector3(7, 14, 22), Vector3(21, top + 7, 6), Color(0.4, 0.43, 0.48))
	ShipBuilder.part(site, ShipBuilder.box(7.2, 1.2, 18), FX.glow_mat(Color(0.5, 0.85, 1.0), 2.0), Vector3(21, top + 11, 6))
	_box(Vector3(1.0, 8, 1.0), Vector3(21, top + 18, 10), Color(0.3, 0.3, 0.35))
	# hull stripes and running lights along the sides
	for side in [-1, 1]:
		ShipBuilder.part(site, ShipBuilder.box(0.4, 0.6, 116), FX.glow_mat(Color(1.0, 0.55, 0.2), 2.0),
			Vector3(side * 24.2, top - 2.0, -10))
		for i in 10:
			ShipBuilder.part(site, ShipBuilder.box(0.4, 1.4, 2.4), FX.glow_mat(Color(0.6, 0.85, 1.0), 1.6),
				Vector3(side * 24.2, top - 4.0, 40 - i * 11))
	# big engines at the back
	for x in [-14, 0, 14]:
		var eng := CylinderMesh.new()
		eng.top_radius = 4.0
		eng.bottom_radius = 4.5
		eng.height = 6.0
		ShipBuilder.part(site, eng, ShipBuilder.mat(Color(0.25, 0.27, 0.3), 0.0, 0.6, 0.4), Vector3(x, top - 3.0, 52),
			Vector3(90, 0, 0))
		ShipBuilder.part(site, ShipBuilder.cyl(3.2, 3.2, 0.3), FX.glow_mat(Color(0.5, 0.8, 1.0), 4.0), Vector3(x, top - 3.0, 55.1),
			Vector3(90, 0, 0))
