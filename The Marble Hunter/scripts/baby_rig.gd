class_name BabyRig
extends Node3D
## Moves the skeleton of a baby. Nothing here is a recorded animation: the feet are planted on the ground and step when they
## fall behind, the arms and legs bend to reach their targets (and stretch a little, which is meant to look wrong).
## Everything is in the space of this node: feet at y = 0, face toward -Z. Index 0 = left, 1 = right.

signal stepped(pos: Vector3)

const SH := [Vector3(-1.3, 6.2, 0.05), Vector3(1.3, 6.2, 0.05)]
const EL := [Vector3(-2.52, 5.15, 0.0), Vector3(2.52, 5.15, 0.0)]
const WR := [Vector3(-3.45, 4.02, -0.28), Vector3(3.45, 4.02, -0.28)]
const HP := [Vector3(-0.8, 3.6, 0.0), Vector3(0.8, 3.6, 0.0)]
const KN := [Vector3(-0.95, 2.12, -0.14), Vector3(0.95, 2.12, -0.14)]
const AN := [Vector3(-0.99, 0.6, 0.1), Vector3(0.99, 0.6, 0.1)]
const HIPS := Vector3(0, 3.6, 0)
const CHEST := Vector3(0, 4.7, 0)
const HEAD := Vector3(0, 6.9, 0)
const ARM_MAX := 6.6
const JAW := Vector3(0, 7.85, -0.2)
const S := ["L", "R"]

var ground := Callable()                 # (x, z) -> height
var velocity := Vector3.ZERO             # how the body moves over the ground

# what the pose should be; the rig eases toward it
var lean := 0.0                          # forward bend of the back (radians)
var twist := 0.0
var crouch := 0.0                        # how far the hips drop (meters)
var crawl := 0.0                         # 1 = on all fours
var look_yaw := 0.0
var look_pitch := 0.0
var jaw := 0.0
var airborne := false
var hand_goal := [Vector3.ZERO, Vector3.ZERO]    # wrists, world space
var hand_speed := [40.0, 40.0]
var fist := [0.2, 0.2]
var palm := [Vector3.DOWN, Vector3.DOWN]         # where the palms look, in this node's space
var ease_speed := 7.0

var holders: Array[Node3D] = []          # a point in each palm, for holding a marble
var skel: Skeleton3D
var mesh: MeshInstance3D

var _b := {}
var _rest := {}
var _v := {"lean": 0.0, "twist": 0.0, "crouch": 0.0, "crawl": 0.0, "yaw": 0.0, "pitch": 0.0, "jaw": 0.0, "f0": 0.2, "f1": 0.2}
var _hand := [Vector3.ZERO, Vector3.ZERO]
var _was := Vector3.ZERO
var _palm := [Vector3.DOWN, Vector3.DOWN]
var _foot := [Vector3.ZERO, Vector3.ZERO]
var _from := [Vector3.ZERO, Vector3.ZERO]
var _swing := [-1.0, -1.0]
var _dur := [0.3, 0.3]
var _sway := 0.0
var _crawl_phase := 0.0
var _crawl_beat := 0.0
var _t := 0.0


func setup(who: String) -> void:
	var scene := (load("res://assets/babies/%s.glb" % who) as PackedScene).instantiate()
	add_child(scene)
	skel = scene.find_children("*", "Skeleton3D", true, false)[0]
	mesh = scene.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.layers = 2                      # the marks on the ground are not painted onto the baby
	mesh.extra_cull_margin = 12.0
	for i in skel.get_bone_count():
		_b[skel.get_bone_name(i)] = i
		_rest[skel.get_bone_name(i)] = skel.get_bone_rest(i)
	for i in mesh.mesh.get_surface_count():
		mesh.set_surface_override_material(i, _material(who, mesh.mesh.surface_get_material(i).resource_name))
	for i in 2:
		var h := Node3D.new()
		add_child(h)
		holders.append(h)


static func _material(who: String, part: String) -> Material:
	var m := StandardMaterial3D.new()
	match part:
		"Skin":
			m.albedo_texture = load("res://assets/babies/%s_color.webp" % who)
			m.normal_enabled = true
			m.normal_texture = load("res://assets/babies/%s_normal.webp" % who)
			m.roughness_texture = load("res://assets/babies/%s_rough.webp" % who)
			m.metallic_specular = 0.28
			m.rim_enabled = true
			m.rim = 0.35
			m.rim_tint = 0.6
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission = Color.BLACK
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			m.emission = Color(0.24, 0.23, 0.27)
		"Hair":
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.75
			m.rim_enabled = true
			m.rim = 0.4
		"Tooth":
			m.albedo_color = Color(0.80, 0.72, 0.52)
			m.roughness = 0.25
		"Claw":
			m.albedo_color = Color(0.10, 0.08, 0.08)
			m.roughness = 0.3
		"Eye":
			m.albedo_color = Color(1.0, 0.35, 0.12)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.30, 0.10)
			m.emission_energy_multiplier = 7.0
	return m


## Put everything in place at once (after placing the baby somewhere).
func snap() -> void:
	for i in 2:
		_foot[i] = _nominal(i)
		_swing[i] = -1.0
		_hand[i] = hand_goal[i]
		_palm[i] = palm[i]
	_v["lean"] = lean
	_v["crouch"] = crouch
	_v["crawl"] = crawl
	_v["jaw"] = jaw
	_was = global_position


func _gy(p: Vector3) -> float:
	return ground.call(p.x, p.z) if ground.is_valid() else 0.0


func _nominal(i: int) -> Vector3:
	var p := global_transform * Vector3(-1.0 if i == 0 else 1.0, 0, 0.1)
	p.y = _gy(p)
	return p


func hand_pos(i: int) -> Vector3:
	return holders[i].global_position


func mouth() -> Vector3:
	return skel.global_transform * (skel.get_bone_pose(_b["Head"]) * Vector3(0, 0.75, -1.9))


func head_pos() -> Vector3:
	return skel.global_transform * (skel.get_bone_pose(_b["Head"]) * Vector3(0, 1.6, 0))


func update(delta: float) -> void:
	_t += delta
	var k := 1.0 - exp(-ease_speed * delta)
	for q in [["lean", lean], ["twist", twist], ["crouch", crouch], ["yaw", look_yaw], ["pitch", look_pitch], ["f0", fist[0]], ["f1", fist[1]]]:
		_v[q[0]] = lerpf(_v[q[0]], q[1], k)
	_v["crawl"] = move_toward(_v["crawl"], crawl, delta * 3.2)
	_v["jaw"] = lerpf(_v["jaw"], jaw, 1.0 - exp(-14.0 * delta))
	var sp := Vector2(velocity.x, velocity.z).length()
	_steps(delta, sp)
	var cr: float = smoothstep(0.0, 1.0, _v["crawl"])
	# hips: between the feet, dropping when a leg would not reach, swaying from side to side like a toddler
	var fl := [to_local(_foot[0]), to_local(_foot[1])]
	var lift := 0.0
	var want := 0.0
	for i in 2:
		lift += (fl[i] as Vector3).y * 0.5
		if _swing[i] >= 0.0:
			want += (1.0 if i == 0 else -1.0) * sin(_swing[i] * PI)
	_sway = lerpf(_sway, want, 1.0 - exp(-9.0 * delta))
	var run := clampf(sp / 7.0, 0.0, 1.0)
	var hips := HIPS + Vector3(_sway * 0.28, -_v["crouch"] - run * 0.25 + absf(_sway) * 0.16 + minf(lift, 0.8) * 0.3, 0)
	if airborne:
		hips.y = HIPS.y - _v["crouch"]
	hips = hips.lerp(Vector3(sin(_crawl_phase) * 0.18, 2.55 + absf(cos(_crawl_phase)) * 0.2, 1.1), cr)
	var hb := Basis.from_euler(Vector3(lerpf(-_v["lean"] * 0.45, -0.95, cr), _v["twist"] * 0.35, _sway * 0.07 + sin(_crawl_phase) * 0.06 * cr))
	var cb := Basis.from_euler(Vector3(lerpf(-_v["lean"], -1.28, cr) + sin(_t * 1.7) * 0.015, _v["twist"], -_sway * 0.10 - sin(_crawl_phase) * 0.08 * cr))
	var chest := hips + hb * (CHEST - HIPS)
	_pose("Hips", hips, hb)
	_pose("Chest", chest, cb)
	var head := chest + cb * (HEAD - CHEST)
	var tilt := sin(_t * 0.9) * 0.10 + sin(_t * 2.3) * 0.03
	var nb := Basis.from_euler(Vector3(_v["pitch"] + lerpf(-_v["lean"] * 0.25, 0.05, cr), _v["twist"] * 0.6 + _v["yaw"], tilt - _sway * 0.05))
	_pose("Head", head, nb)
	_pose("Jaw", head + nb * (JAW - HEAD), nb * Basis(Vector3.RIGHT, -_v["jaw"] * 0.72))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		# legs
		var hip: Vector3 = hips + hb * (HP[i] - HIPS)
		var ankle: Vector3 = fl[i] + Vector3(0, 0.6, 0.05)
		var pitch := 0.0
		if _swing[i] >= 0.0:
			pitch = -sin(_swing[i] * PI) * 0.7
		if airborne:
			ankle = hips + Vector3(side * 1.1, -2.2, 1.4 + 0.3 * side)
			pitch = -0.9
		var c := cos(_crawl_phase + (PI if i == 0 else 0.0))
		var s := sin(_crawl_phase + (PI if i == 0 else 0.0))
		ankle = ankle.lerp(Vector3(side * 1.15, 0.75 + _gl(Vector3(side * 1.15, 0, 3.0)) + maxf(s, 0.0) * 0.5, 3.0 - c * 0.9), cr)
		pitch = lerpf(pitch, -1.5, cr)
		var knee := _bend(hip, ankle, HP[i], KN[i], AN[i], Vector3(side * 0.25, 0.0, -1.0).lerp(Vector3(side * 0.35, -1.0, -0.4), cr), Vector3(side * 0.1, 0, -1), "Thigh" + S[i], "Shin" + S[i])
		_pose("Foot" + S[i], knee, Basis.from_euler(Vector3(pitch, side * -0.12, 0)))
		# arms
		var goal: Vector3 = hand_goal[i]
		if cr > 0.5:
			var hc := cos(_crawl_phase + (0.0 if i == 0 else PI))
			var hs := sin(_crawl_phase + (0.0 if i == 0 else PI))
			var lp := Vector3(side * 1.75, 0, -3.6 - hc * 1.5)
			lp.y = _gl(lp) + 0.45 + maxf(hs, 0.0) * 1.1
			goal = to_global(lp)
			_hand[i] = goal
		_hand[i] += global_position - _was     # the hands travel with the body
		_hand[i] = _hand[i].move_toward(goal, hand_speed[i] * delta)
		_palm[i] = (_palm[i] as Vector3).lerp(palm[i], 1.0 - exp(-10.0 * delta)).normalized()
		var sh: Vector3 = chest + cb * (SH[i] - CHEST)
		var w := to_local(_hand[i])
		if (w - sh).length() > ARM_MAX:      # an arm stretches to about twice its length, not more
			w = sh + (w - sh).normalized() * ARM_MAX
			_hand[i] = to_global(w)
		var end := _bend(sh, w, SH[i], EL[i], WR[i], (cb * Vector3(side * 0.9, -0.55, 0.7)).lerp(Vector3(side * 1.0, 0.2, 0.7), cr), Vector3(side * 0.35, -0.3, 0.9), "Arm" + S[i], "Fore" + S[i])
		_hand_pose(i, side, end, (end - sh).normalized(), _v["f%d" % i] * (1.0 - cr))
	_was = global_position


func _gl(p: Vector3) -> float:
	var w := to_global(Vector3(p.x, 0, p.z))
	return _gy(w) - global_position.y


func _steps(delta: float, sp: float) -> void:
	if crawl > 0.5 or _v["crawl"] > 0.5:
		_crawl_phase += delta * maxf(sp, 2.0) * 0.72
		_crawl_beat += delta * maxf(sp, 2.0) * 0.72
		if _crawl_beat > PI:
			_crawl_beat -= PI
			stepped.emit(global_transform * Vector3(1.6 if sin(_crawl_phase) > 0.0 else -1.6, 0, -3.0))
		for i in 2:
			_foot[i] = _nominal(i)
			_swing[i] = -1.0
		return
	if airborne:
		for i in 2:
			_foot[i] = _nominal(i)
			_swing[i] = -1.0
		return
	var l := clampf(2.3 + sp * 0.26, 2.3, 5.0)
	var f := Vector3(velocity.x, 0, velocity.z).normalized() if sp > 0.5 else Vector3.ZERO
	for i in 2:
		var home := _nominal(i)
		if _swing[i] >= 0.0:
			_swing[i] += delta / _dur[i]
			var t := minf(_swing[i], 1.0)
			var goal: Vector3 = home + velocity * (1.0 - t) * _dur[i] + f * l * 0.46
			goal.y = _gy(goal)
			var e := smoothstep(0.0, 1.0, t)
			_foot[i] = (_from[i] as Vector3).lerp(goal, e)
			_foot[i].y += sin(t * PI) * (0.5 + 0.09 * sp)
			if _swing[i] >= 1.0:
				_swing[i] = -1.0
				_foot[i] = goal
				stepped.emit(goal)
		else:
			var o: Vector3 = home - _foot[i]
			o.y = 0.0
			var other: float = _swing[1 - i]
			var due := o.dot(f) > l * 0.42 if sp > 0.5 else o.length() > 0.9
			var far := o.length() > l * 0.9
			if (due and (other < 0.0 or other > 0.8)) or (far and other < 0.0) or o.length() > l * 1.6:
				_swing[i] = 0.0
				_from[i] = _foot[i]
				_dur[i] = clampf(l * 0.62 / maxf(sp, 4.0), 0.18, 0.42)


func _pose(bone: String, pos: Vector3, rot: Basis, stretch := 1.0) -> void:
	var r: Transform3D = _rest[bone]
	var b := rot * r.basis
	if stretch != 1.0:
		var thin := 1.0 / sqrt(stretch)
		b = Basis(b.x * thin, b.y * stretch, b.z * thin)
	skel.set_bone_pose(_b[bone], Transform3D(b, pos))


static func _frame(y: Vector3, toward: Vector3) -> Basis:
	var x := toward.cross(y)
	if x.length() < 0.001:
		x = Vector3.RIGHT.cross(y)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## Two bones from a to t. Returns where the end really is. The bones get longer when the target is out of reach.
func _bend(a: Vector3, t: Vector3, r0: Vector3, r1: Vector3, r2: Vector3, pole: Vector3, rest_pole: Vector3, up: String, low: String) -> Vector3:
	var l1 := r0.distance_to(r1)
	var l2 := r1.distance_to(r2)
	var d := maxf(a.distance_to(t), 0.3)
	var dir := (t - a) / d
	var s := maxf(1.0, d / ((l1 + l2) * 0.985))
	var a1 := l1 * s
	var a2 := l2 * s
	d = maxf(d, absf(a1 - a2) + 0.05)
	var m := (a1 * a1 - a2 * a2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(a1 * a1 - m * m, 0.0))
	var side := pole - dir * pole.dot(dir)
	side = side.normalized() if side.length() > 0.01 else Vector3.UP
	var e := a + dir * m + side * h
	var end := a + dir * d
	_pose(up, a, _frame((e - a).normalized(), pole) * _frame((r1 - r0).normalized(), rest_pole).inverse(), s)
	_pose(low, e, _frame((end - e).normalized(), pole) * _frame((r2 - r1).normalized(), rest_pole).inverse(), s)
	return end


func _hand_pose(i: int, side: float, wrist: Vector3, arm: Vector3, curl: float) -> void:
	var hr: Transform3D = _rest["Hand" + S[i]]
	var fr: Transform3D = _rest["Fing" + S[i]]
	var tr: Transform3D = _rest["Thumb" + S[i]]
	var f0 := hr.basis.y.normalized()
	var p0 := Vector3(-side * 0.78, -0.6, 0.0)             # where the palm looks in the resting pose
	p0 = (p0 - f0 * p0.dot(f0)).normalized()
	var p1: Vector3 = _palm[i]
	var f1 := arm - p1 * arm.dot(p1) * 0.9                 # the fingers follow the arm, flattened onto the palm's plane
	f1 = f1.normalized() if f1.length() > 0.05 else Vector3.FORWARD
	p1 = (p1 - f1 * p1.dot(f1)).normalized()
	var rot := Basis(f1, p1, f1.cross(p1)) * Basis(f0, p0, f0.cross(p0)).inverse()
	_pose("Hand" + S[i], wrist, rot)
	var axis := f1.cross(p1).normalized()
	_pose("Fing" + S[i], wrist + rot * (fr.origin - hr.origin), Basis(axis, curl * 1.5) * rot)
	_pose("Thumb" + S[i], wrist + rot * (tr.origin - hr.origin), Basis(axis, curl * 0.9) * rot)
	holders[i].position = wrist + f1 * 0.95 + p1 * 0.75
