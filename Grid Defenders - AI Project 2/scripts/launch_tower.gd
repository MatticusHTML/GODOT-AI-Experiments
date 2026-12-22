class_name LaunchTower
extends Node3D
## Mission 1's launch: the Grid Defenders tower, the guarded compound around it, and the takeoff.
## Four ships rest on pillars at the ends of the tower's long arms. The clamps swing open, the pillars slide down into the
## arms so nothing touches the ships, the engines light, and the squad dives off the tower into the avenue.
## Models: tools/level_overhaul/hq.py. tests/launch_check.gd flies it and looks for anything touching a ship.

const PADS := [Vector3(-9.5, 0, -8), Vector3(-27, 0, 2), Vector3(27, 0, 2), Vector3(9.5, 0, -8)]    # player, then wingmen
const DECK := 84.0               # height of the arms above the street
const HEAD := 6.0                # the pillars' heads stand this far above the arms
const CLAMPS_AT := 3.4
const DROP_AT := 4.2
const GO_AT := 6.6

var m: Node3D
var base_y := 0.0
var cradles: Array = []          # {node, clamps: [node, side]}
var beams: Array = []
var radars: Array = []
var guns: Array = []
var parts: Array = []            # the solid meshes, for the clipping test
var _went := false
var _open := false


func setup(mission: Node3D) -> void:
	m = mission
	base_y = m.GROUND_Y
	position = Vector3(0, base_y, 0)
	for name in ["HQ_Tower", "HQ_Compound"]:
		parts.append(_mesh(self, CityKit.prop(name, "hq"), Transform3D()))
	for p: Vector3 in PADS:
		var c := _mesh(self, CityKit.prop("HQ_Cradle", "hq"), Transform3D(Basis(), Vector3(p.x, DECK + HEAD, p.z)))
		cradles.append({"node": c, "clamps": []})
		var l := OmniLight3D.new()
		l.light_color = Color(0.55, 0.85, 1.0)
		l.light_energy = 5.0
		l.omni_range = 13.0
		add_child(l)
		l.position = p + Vector3(0, DECK + 2.5, -1.0)
	# guns, radars and vehicles
	for side: float in [-1.0, 1.0]:
		for z in [-88.0, -8.0, 104.0]:
			guns.append(_hd("Grid_FlakGun", Vector3(side * 74.0, 0.25, z), PI if z < 90.0 else 0.0, 1.5))
		radars.append(_hd("Grid_Radar", Vector3(side * 40.0, 0.25, 60.0 if side < 0 else 68.0), 0.6, 1.5))
		for k in 4:
			_hd("Truck" if k % 2 else "Pickup", Vector3(side * (40.0 + k * 6.0), 0.3, 14.0), 0.0, 1.0)
		for k in 5:
			_mesh(self, CityKit.prop("Tree_Round"), Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3.ONE * 0.8), Vector3(side * 31.0, 0.2, -90.0 + k * 20.0)))
		for x in [-1.0, 1.0]:
			var ol := OmniLight3D.new()
			ol.light_color = Color(1.0, 0.8, 0.55)
			ol.light_energy = 4.0
			ol.omni_range = 30.0
			ol.distance_fade_enabled = true
			ol.distance_fade_begin = 260.0
			add_child(ol)
			ol.position = Vector3(side * 58.0, 9.0, -47.0 + x * 55.0)
	# soft lights up the front of the tower, so its name stands out against the evening
	for x in [-20.0, 20.0]:
		var sp := SpotLight3D.new()
		sp.light_color = Color(0.6, 0.8, 1.0)
		sp.light_energy = 26.0
		sp.spot_range = 90.0
		sp.spot_angle = 32.0
		add_child(sp)
		sp.look_at_from_position(global_position + Vector3(x, DECK + 1.5, 14.0), global_position + Vector3(x * 0.4, 128.0, 44.0), Vector3.UP)
	# searchlights sweeping the sky
	var cone := CylinderMesh.new()
	cone.top_radius = 9.0
	cone.bottom_radius = 0.7
	cone.height = 230.0
	cone.cap_top = false
	cone.cap_bottom = false
	var bm := ShaderMaterial.new()
	bm.shader = load("res://scripts/beam.gdshader")
	cone.material = bm
	for p in [Vector3(-90, 23, -104), Vector3(90, 23, -104), Vector3(-90, 23, 118), Vector3(90, 23, 118)]:
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.position = p
		var b := _mesh(pivot, cone, Transform3D(Basis(), Vector3(0, 115, 0)))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beams.append(pivot)


func _mesh(parent: Node3D, mesh: Mesh, xf: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)
	mi.transform = xf
	return mi


func _hd(name: String, pos: Vector3, yaw: float, s: float) -> Node3D:
	var n: Node3D = load("res://assets/earth_hd/%s.glb" % name).instantiate()
	add_child(n)
	n.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos)
	for c in n.find_children("*", "MeshInstance3D", true, false):
		EarthStyle.texture_mesh("B", c.mesh)
	return n


## The box around a ship's solid parts, in the ship's own space.
static func ship_box(ship: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c in ship.find_children("*", "MeshInstance3D", true, false):
		if c.mesh == null or not c.is_visible_in_tree():
			continue
		var fx := false
		var n: Node = c
		while n != ship:
			if str(n.name).begins_with("ShipFX"):
				fx = true
			n = n.get_parent()
		if fx:
			continue
		var b: AABB = ship.global_transform.affine_inverse() * c.global_transform * c.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## Where ship i sits: its belly on the pillar's head. Also closes that pillar's clamps around it.
func rest(i: int, ship: Node3D) -> Vector3:
	var p: Vector3 = PADS[i]
	var box := ship_box(ship)
	var y := DECK + HEAD - box.position.y + 0.04
	var c: Dictionary = cradles[i]
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		add_child(pivot)
		var half := maxf(absf(box.position.x), absf(box.end.x))
		pivot.position = Vector3(p.x + side * (half + 1.05), DECK + HEAD - 4.4, p.z + 0.2)
		pivot.rotation.y = 0.0 if side > 0.0 else PI
		_mesh(pivot, CityKit.prop("HQ_Clamp", "hq"), Transform3D())
		c.clamps.append(pivot)
		# a small foot under each clamp, out from the pillar
		var foot := _mesh(self, _foot(half + 1.05), Transform3D(Basis(), Vector3(p.x + side * (half + 1.05) * 0.5, DECK + HEAD - 4.55, p.z + 0.2)))
		c["feet"] = c.get("feet", []) + [foot]
	return Vector3(p.x, base_y + y, p.z)


func _foot(length: float) -> Mesh:
	var b := BoxMesh.new()
	b.size = Vector3(length, 0.45, 0.6)
	b.material = CityKit.materials()["dark"]
	return b


func step(t: float) -> void:
	var open := smoothstep(CLAMPS_AT, CLAMPS_AT + 0.9, t)
	var down := smoothstep(DROP_AT, DROP_AT + 1.3, t)
	if t > CLAMPS_AT and not _open:
		_open = true
		Audio.play("roll", -4.0, 0.5)
	for c in cradles:
		c.node.position.y = DECK + HEAD - 5.6 * down
		for k in c.clamps.size():
			var pv: Node3D = c.clamps[k]
			pv.basis = Basis(Vector3.UP, 0.0 if k == 1 else PI) * Basis(Vector3.BACK, -open * 1.15)
			pv.position.y = DECK + HEAD - 4.4 - 1.3 * down
		for f in c.get("feet", []):
			f.position.y = DECK + HEAD - 4.55 - 1.3 * down
	for i in beams.size():
		var a := t * 0.35 + i * 1.7
		beams[i].rotation = Vector3(0.45 + 0.25 * sin(a), a * 0.4, 0.35 * cos(a * 0.8))
	for r in radars:
		r.rotation.y = t * 0.8


## One ship for one frame, in rail space. It rises a little as its pillar drops, then leans forward and dives into its place.
func fly(s: Dictionary, i: int, n: Node3D, ship: Node3D, t: float, length: float, delta: float, ignite: float) -> void:
	var late: float = [0.0, 0.32, 0.5, 0.18][i]
	var hover := smoothstep(DROP_AT + 0.3, GO_AT, t)
	var k := clampf((t - GO_AT - late) / (length - GO_AT - late - 0.2), 0.0, 1.0)
	var go := k * k * (3.0 - 2.0 * k)
	var pos: Vector3 = s.pad + Vector3(0, 1.6 * hover, 0)
	pos.y += sin(t * 3.1 + i * 1.9) * 0.16 * hover * (1.0 - go)
	# side to side first settles early, height follows the dive, and each ship surges ahead a little as it lets go
	var side := smoothstep(0.05, 0.75, k)
	pos.x = lerpf(pos.x, s.slot.x, side)
	pos.y = lerpf(pos.y, s.slot.y, go)
	pos.z = lerpf(pos.z, s.slot.z, go) - sin(PI * k) * [9.0, 5.0, 5.0, 12.0][i]
	var was: Vector3 = n.position
	n.position = pos
	if s.has("w"):
		s.w.pos = pos
	var v := (pos - was) / maxf(delta, 0.001)
	v.z -= m.SPEED * m.launch_ramp + 12.0
	var pitch := clampf(atan2(v.y, -v.z), -0.62, 0.3) if t > GO_AT else 0.05 * hover
	var roll := clampf(-v.x * 0.055, -0.9, 0.9) if t > GO_AT else 0.0
	ship.rotation = ship.rotation.lerp(Vector3(pitch, 0.0, roll), clampf(delta * 5.0, 0.0, 1.0))
	ShipBuilder.set_thrust(ship, ignite * (0.45 + 1.4 * smoothstep(GO_AT - 0.5, GO_AT + 0.6, t)))
	if t > GO_AT and not _went:
		_went = true
		Audio.play("boost", 0.0, 0.8)


## Three cuts: up at the tower and its name; close on the ships as the clamps open; then over the edge with them.
func film(cam: Camera3D, t: float, length: float) -> void:
	var o: Vector3 = m.rail.global_position
	var at: Vector3
	var to: Vector3
	var g := base_y
	cam.fov = 70.0
	if t < 3.2:
		var k := smoothstep(-0.8, 4.2, t)
		at = Vector3(64, g + 62, -92).lerp(Vector3(34, g + 97, -66), k)
		to = Vector3(0, g + 98, 30).lerp(Vector3(0, g + 101, 20), k)
		cam.fov = 62.0
	elif t < GO_AT:
		var k := (t - 3.2) / (GO_AT - 3.2)
		k = k * k * (3.0 - 2.0 * k) * 0.8 + k * 0.2
		at = Vector3(-24, g + 91.5, -28).lerp(Vector3(-14.0, g + 93.0, -26), k)
		to = Vector3(-7, g + 92.5, -4).lerp(Vector3(-1, g + 92.5, -4), k)
		cam.fov = 58.0
	else:
		var k := smoothstep(0.0, 1.0, (t - GO_AT) / (length - GO_AT))
		# hang on behind your own ship all the way down
		var me: Vector3 = m.player.position
		at = o + Vector3(me.x * lerpf(0.75, 0.55, k), me.y + lerpf(8.5, 3.0, smoothstep(0.0, 0.7, k)), me.z + lerpf(15.0, 14.0, k))
		to = o + Vector3(me.x * 0.6, me.y + lerpf(-14.0, 1.0, smoothstep(0.0, 0.8, k)), me.z - 40.0)
		cam.fov = lerpf(76.0, 70.0, k)
	cam.global_position = at
	cam.look_at(to, Vector3.UP)


func stop() -> void:
	m.cam.fov = 70.0
	get_tree().create_timer(9.0, false).timeout.connect(queue_free)
