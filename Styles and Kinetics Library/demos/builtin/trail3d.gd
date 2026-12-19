extends Node3D
## TRAIL3D. A built-in node (new in Godot 4.8) that leaves a ribbon behind whatever it is attached to.
## No scripting needed for the ribbon itself: add a Trail3D as a child of a moving node and it draws itself.
## Three classic uses, switch with 1 2 3. Every important property is live-tweakable (keys below) and printed on the
## left, with the real property name, so you can copy the numbers you like.
##
##   SWORD SWIPE      Trail3D on the tip of a swinging blade, additive color, tapers to nothing
##   PROJECTILE       billboard trails behind flying magic bolts
##   TIRE TRACKS      two Trail3D nodes lying on the ground behind the wheels, only recording while the car slides
##
## NODE:  Trail3D   (properties: emitting, limit_mode, lifetime, max_length, width, width_curve, color,
##        color_gradient, mesh_alignment, material_mode, tiling_mode, min_section_length)
## NEEDS: lib/kit3d.gd  lib/kit.gd  lib/shake_camera_3d.gd  lib/synth.gd  lib/kin_input.gd

var mode := 0
var orbit: Kit3D.Orbit
var hud: Label
var cfg := {"width": 0.5, "lifetime": 0.6, "max_length": 6.0, "limit_mode": 0, "alignment": 1, "gradient": true, "taper": true, "min_section": 0.05}
var trails: Array[Trail3D] = []
var blade_pivot: Node3D
var swing_t := -1.0
var bolts: Array = []   # [node, velocity]
var car: Node3D
var car_heading := 0.0
var car_vel := Vector3.ZERO
var car_slip := 0.0
var _bolt_t := 0.0
var _world: Node3D

func _ready() -> void:
	KinInput.setup()
	Kit3D.stage(self, Color("#30286e"), 60.0)
	orbit = Kit3D.orbit(self, Vector3(0, 1.2, 0), 7.0, 0.7, -0.35)
	orbit.follow_speed = 4.0
	hud = Kit.hud_label(self, Vector2(18, 14), 15)
	_set_mode(0)

# ------------------------------------------------------------------------------------------ building modes
func _set_mode(m: int) -> void:
	mode = m
	if _world:
		_world.queue_free()
	trails.clear()
	bolts.clear()
	_world = Node3D.new()
	add_child(_world)
	match m:
		0: _build_sword()
		1: _build_bolts()
		2: _build_car()
	_apply()

func _make_trail(parent: Node3D, color: Color, additive: bool) -> Trail3D:
	var t := Trail3D.new()
	t.color = color
	t.material_mode = Trail3D.MATERIAL_MODE_ADD if additive else Trail3D.MATERIAL_MODE_MIX
	parent.add_child(t)
	trails.append(t)
	return t

func _build_sword() -> void:
	blade_pivot = Node3D.new()
	blade_pivot.position = Vector3(0, 1.3, 0)
	_world.add_child(blade_pivot)
	# a simple sword: handle + guard + blade along +X
	var hilt := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.5, 0.09, 0.09)
	hilt.mesh = hm
	hilt.position = Vector3(0.9, 0, 0)
	hilt.material_override = Kit3D.material(Color("#8a5a3c"))
	blade_pivot.add_child(hilt)
	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.08, 0.5, 0.2)
	guard.mesh = gm
	guard.position = Vector3(1.18, 0, 0)
	guard.material_override = Kit3D.material(Color("#ffd23f"), 0.4, 0.3, 0.8)
	blade_pivot.add_child(guard)
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.9, 0.14, 0.03)
	blade.mesh = bm
	blade.position = Vector3(2.2, 0, 0)
	blade.material_override = Kit3D.material(Color("#cfe9ff"), 0.3, 0.15, 0.9)
	blade_pivot.add_child(blade)
	var tip_holder := Node3D.new()
	tip_holder.position = Vector3(3.1, 0, 0)    # the very tip of the blade
	blade_pivot.add_child(tip_holder)
	var t := _make_trail(tip_holder, Color("#7de3ff"), true)
	t.name = "SwordTrail"
	# a dummy to hit
	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.3
	pm.bottom_radius = 0.34
	pm.height = 1.6
	post.mesh = pm
	post.position = Vector3(0, 0.8, 0)
	post.material_override = Kit3D.material(Color("#8a5a3c"))
	_world.add_child(post)
	blade_pivot.position = Vector3(-0.0, 1.5, 0.0)
	blade_pivot.rotation_degrees = Vector3(0, 40, 0)
	swing_t = -1.0

func _build_bolts() -> void:
	_bolt_t = 0.0

func _spawn_bolt() -> void:
	var b := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	b.mesh = sm
	var col := Color.from_hsv(randf_range(0.0, 1.0), 0.7, 1.0)
	b.material_override = Kit3D.material(col, 3.0)
	b.position = Vector3(randf_range(-3, 3), 0.4, 3.0)
	_world.add_child(b)
	var t := _make_trail(b, col, true)
	t.mesh_alignment = Trail3D.MESH_ALIGNMENT_BILLBOARD
	var v := Vector3(randf_range(-4, 4), randf_range(7, 11), randf_range(-9, -5))
	bolts.append([b, v, t, 0.0])
	_apply()

func _build_car() -> void:
	car = Node3D.new()
	car.position = Vector3(0, 0.3, 4)
	_world.add_child(car)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.4, 2.2)
	body.mesh = bm
	body.position.y = 0.3
	body.material_override = Kit3D.material(Color("#ff3d8b"), 0.2, 0.3, 0.4)
	car.add_child(body)
	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.9, 0.32, 1.0)
	cab.mesh = cm
	cab.position = Vector3(0, 0.62, 0.1)
	cab.material_override = Kit3D.material(Color("#2a1a5e"), 0.0, 0.2, 0.6)
	car.add_child(cab)
	for sx in [-0.62, 0.62]:
		var wheel := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.28
		wm.bottom_radius = 0.28
		wm.height = 0.2
		wheel.mesh = wm
		wheel.rotation_degrees.z = 90
		wheel.position = Vector3(sx, 0.28, 0.7)
		wheel.material_override = Kit3D.material(Color("#14101f"))
		car.add_child(wheel)
		var wheel2 := wheel.duplicate()
		wheel2.position.z = -0.7
		car.add_child(wheel2)
		# the tire-track trails sit on the ground under the rear wheels and lie flat
		var anchor := Node3D.new()
		anchor.position = Vector3(sx, 0.02, 0.7)
		car.add_child(anchor)
		var t := _make_trail(anchor, Color(0.05, 0.04, 0.08, 0.9), false)
		t.mesh_alignment = Trail3D.MESH_ALIGNMENT_LOCAL   # LOCAL: the ribbon lies flat, its normal is the node's local Y (up)
		t.name = "Tire%s" % ("L" if sx > 0 else "R")
	car_heading = 0.0
	car_vel = Vector3.ZERO

# ---------------------------------------------------------------------------------------------- settings
func _apply() -> void:
	for t in trails:
		t.width = cfg["width"] * (0.6 if mode == 2 else 1.0)
		t.lifetime = cfg["lifetime"] * (8.0 if mode == 2 else 1.0)
		t.max_length = cfg["max_length"] * (3.0 if mode == 2 else 1.0)
		t.limit_mode = cfg["limit_mode"]
		if mode != 2:
			t.mesh_alignment = cfg["alignment"]
		t.min_section_length = cfg["min_section"]
		if cfg["taper"] and mode != 2:
			var c := Curve.new()
			c.add_point(Vector2(0, 1))
			c.add_point(Vector2(1, 0.0))
			t.width_curve = c
		else:
			t.width_curve = null
		if cfg["gradient"]:
			var g := Gradient.new()
			var base := t.color
			g.set_color(0, Color(base.r, base.g, base.b, 1.0))
			g.set_color(1, Color(base.r, base.g, base.b, 0.0))
			t.color_gradient = g
		else:
			t.color_gradient = null

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:
		KEY_1: _set_mode(0)
		KEY_2: _set_mode(1)
		KEY_3: _set_mode(2)
		KEY_Q: cfg["width"] = maxf(0.05, cfg["width"] - 0.1)
		KEY_E: cfg["width"] = minf(3.0, cfg["width"] + 0.1)
		KEY_Z: cfg["lifetime"] = maxf(0.1, cfg["lifetime"] - 0.15)
		KEY_X: cfg["lifetime"] = minf(5.0, cfg["lifetime"] + 0.15)
		KEY_C: cfg["limit_mode"] = 1 - cfg["limit_mode"]
		KEY_V: cfg["alignment"] = 1 - cfg["alignment"]
		KEY_B: cfg["gradient"] = not cfg["gradient"]
		KEY_N: cfg["taper"] = not cfg["taper"]
		KEY_M: cfg["min_section"] = 0.4 if cfg["min_section"] < 0.2 else 0.05
		KEY_SPACE:
			if mode == 0:
				swing_t = 0.0
				Synth.play(self, "whoosh", -4.0)
			elif mode == 1:
				for i in 5:
					_spawn_bolt()
				Synth.play(self, "laser", -8.0)
	_apply()

# -------------------------------------------------------------------------------------------------- update
func _physics_process(dt: float) -> void:
	match mode:
		0:
			if swing_t >= 0.0:
				swing_t += dt
				var k := clampf(swing_t / 0.5, 0.0, 1.0)
				var ease_k := 1.0 - pow(1.0 - k, 3.0)
				blade_pivot.rotation_degrees = Vector3(12.0 * sin(k * PI), lerpf(40.0, -220.0, ease_k), 0.0)
				if k >= 1.0:
					swing_t = -1.0
			(trails[0] as Trail3D).emitting = swing_t >= 0.0
			orbit.focus = Vector3(0, 1.4, 0)
		1:
			_bolt_t -= dt
			if _bolt_t <= 0.0:
				_bolt_t = 0.5
				_spawn_bolt()
			for i in range(bolts.size() - 1, -1, -1):
				var bt: Array = bolts[i]
				var node: MeshInstance3D = bt[0]
				bt[1] += Vector3(0, -12.0, 0) * dt
				node.position += (bt[1] as Vector3) * dt
				bt[3] += dt
				if node.position.y < 0.15:
					node.position.y = 0.15
					bt[1] = Vector3((bt[1] as Vector3).x, absf((bt[1] as Vector3).y) * 0.6, (bt[1] as Vector3).z)
					Kit3D.burst(_world, node.position, Color.WHITE, 6, 3.0, 0.4, 0.06)
				if bt[3] > 3.0:
					# let the trail finish fading before the bolt node goes away
					node.visible = false
					(bt[2] as Trail3D).emitting = false
					if bt[3] > 3.0 + cfg["lifetime"] + 0.5:
						node.queue_free()
						trails.erase(bt[2])
						bolts.remove_at(i)
			orbit.focus = Vector3(0, 1.5, -1)
		2:
			_drive(dt)
			orbit.focus = car.position + Vector3(0, 0.6, 0)

func _drive(dt: float) -> void:
	var steer := Input.get_axis("kin_right", "kin_left")
	var gas := Input.get_axis("kin_down", "kin_up")
	var hand := Input.is_action_pressed("kin_jump")
	var fwd := Vector3(sin(car_heading), 0, cos(car_heading))
	var right := Vector3(fwd.z, 0, -fwd.x)
	var vf := car_vel.dot(fwd)
	var vl := car_vel.dot(right)
	vf += gas * 14.0 * dt
	vf = move_toward(vf, 0.0, 3.0 * dt) if gas == 0.0 else vf
	vf = clampf(vf, -6.0, 18.0)
	car_vel = fwd * vf + right * vl
	car_heading += steer * 2.2 * dt * clampf(vf / 5.0, -1.0, 1.0)
	fwd = Vector3(sin(car_heading), 0, cos(car_heading))
	right = Vector3(fwd.z, 0, -fwd.x)
	vf = car_vel.dot(fwd)
	vl = car_vel.dot(right)
	vl = move_toward(vl, 0.0, (4.0 if hand else 22.0) * dt)
	car_slip = absf(vl)
	car_vel = fwd * vf + right * vl
	car.position += car_vel * dt
	car.position.x = clampf(car.position.x, -25.0, 25.0)
	car.position.z = clampf(car.position.z, -25.0, 25.0)
	car.rotation.y = car_heading
	var recording := car_slip > 1.2 or hand
	for t in trails:
		t.emitting = recording or (Input.is_key_pressed(KEY_T))

func _process(_dt: float) -> void:
	var lines := PackedStringArray()
	lines.append(["1  SWORD SWIPE", "2  PROJECTILES", "3  TIRE TRACKS"][mode] + "     (keys 1 2 3)")
	lines.append("")
	lines.append("width            %.2f      Q / E" % cfg["width"])
	lines.append("lifetime         %.2f s    Z / X" % cfg["lifetime"])
	lines.append("limit_mode       %s   C" % ["LIFETIME", "MAX_LENGTH"][cfg["limit_mode"]])
	lines.append("mesh_alignment   %s   V" % (["LOCAL", "BILLBOARD"][cfg["alignment"]] if mode != 2 else "LOCAL (flat on the floor)"))
	lines.append("color_gradient   %s      B" % ("fade out" if cfg["gradient"] else "none"))
	lines.append("width_curve      %s   N" % ("taper" if cfg["taper"] else "none"))
	lines.append("min_section_len  %.2f      M" % cfg["min_section"])
	lines.append("")
	lines.append(["Space: swing the sword", "Space: fire 5 bolts (they also fire on their own)", "W S gas / reverse, A D steer, Space handbrake. Trails record while sliding (hold T to always record)"][mode])
	hud.text = "\n".join(lines)

## For tests and screenshots: move the camera.
func set_view(yaw: float, pitch: float, dist: float) -> void:
	orbit.yaw = yaw
	orbit.pitch = pitch
	orbit.dist = dist

func debug_state() -> Dictionary:
	var out := {"mode": mode, "trails": trails.size(), "car": car.position.snapped(Vector3.ONE * 0.1) if (mode == 2 and car) else null, "slip": snappedf(car_slip, 0.1)}
	if trails.size() > 0 and is_instance_valid(trails[0]):
		out["t0_emitting"] = trails[0].emitting
		out["t0_len"] = snappedf(trails[0].get_current_length(), 0.01)
	return out
