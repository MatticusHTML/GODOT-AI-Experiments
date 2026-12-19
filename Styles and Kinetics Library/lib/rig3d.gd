class_name Rig3D
extends Node3D
## A little rigged character made entirely by code: a Skeleton3D (hips, spine, head, arms, legs, optional tail and hair),
## ONE skinned mesh (every vertex weighted to a bone) and an AnimationPlayer with idle, walk, run, punch, crouch, wave.
## The 4.8 skeleton demos use it so they need no model files. It is also a handy "how do I make a skinned mesh in code"
## example: see _tube() and build().
##
## REUSE: copy this file. Then
##   var rig := Rig3D.build(self, {"tail": 6, "hair": true})
##   rig.player.play("walk")          rig.skeleton.find_bone("head")        rig.bone_global("hand.L")
## The character faces +Z, its left side is +X. Bones have identity rest rotations, so a pose rotation IS the rotation.

var skeleton: Skeleton3D
var body: MeshInstance3D
var player: AnimationPlayer
var gpos := {}                         # bone name -> rest position in skeleton space
var _defs: Array = []                  # [name, parent, offset, tip, radius, color]
var shirt := Color("#ff5d8f")
var skin_col := Color("#ffd9a8")
var pants := Color("#3a3f9e")
var accent := Color("#38e8ff")
var hair_col := Color("#2a1448")

## options: tail (segment count, 0 = none), hair (bool), shirt (Color)
static func build(parent: Node, options := {}) -> Rig3D:
	var r := Rig3D.new()
	if options.has("shirt"):
		r.shirt = options["shirt"]
	parent.add_child(r)
	r._make(options.get("tail", 0), options.get("hair", false))
	return r

func bone_global(bone_name: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin

func _def(n: String, parent: String, off: Vector3, tip: Vector3, radius: float, col: Color) -> void:
	_defs.append([n, parent, off, tip, radius, col])

func _make(tail_segments: int, hair: bool) -> void:
	# --- bone table: name, parent, offset from the parent's head, where this bone's visible segment ends, radius, color
	_def("hips", "", Vector3(0, 0.95, 0), Vector3(0, 0.12, 0), 0.17, pants)
	_def("spine", "hips", Vector3(0, 0.12, 0), Vector3(0, 0.22, 0), 0.16, shirt)
	_def("chest", "spine", Vector3(0, 0.22, 0), Vector3(0, 0.26, 0), 0.19, shirt)
	_def("neck", "chest", Vector3(0, 0.28, 0), Vector3(0, 0.10, 0), 0.06, skin_col)
	_def("head", "neck", Vector3(0, 0.10, 0), Vector3(0, 0.18, 0), 0.13, skin_col)
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var x: float = side[1]
		_def("shoulder." + s, "chest", Vector3(x * 0.12, 0.2, 0), Vector3(x * 0.08, 0, 0), 0.07, shirt)
		_def("upperarm." + s, "shoulder." + s, Vector3(x * 0.08, 0, 0), Vector3(x * 0.30, 0, 0), 0.055, skin_col)
		_def("forearm." + s, "upperarm." + s, Vector3(x * 0.30, 0, 0), Vector3(x * 0.27, 0, 0), 0.05, skin_col)
		_def("hand." + s, "forearm." + s, Vector3(x * 0.27, 0, 0), Vector3(x * 0.11, 0, 0), 0.058, skin_col)
		_def("thigh." + s, "hips", Vector3(x * 0.10, -0.05, 0), Vector3(0, -0.45, 0), 0.08, pants)
		_def("shin." + s, "thigh." + s, Vector3(0, -0.45, 0), Vector3(0, -0.42, 0), 0.062, pants)
		_def("foot." + s, "shin." + s, Vector3(0, -0.42, 0), Vector3(0, 0, 0.17), 0.058, accent)
	var prev := "hips"
	for i in tail_segments:
		var n := "tail%d" % (i + 1)
		_def(n, prev, Vector3(0, 0, -0.12 if i == 0 else -0.15), Vector3(0, 0, -0.15), lerpf(0.055, 0.016, float(i) / maxf(1.0, tail_segments - 1.0)), accent)
		prev = n
	if hair:
		for strand in [-0.07, 0.0, 0.07]:
			var hp := "head"
			for j in 3:
				var n := "hair%s%d" % ["L" if strand > 0.01 else ("R" if strand < -0.01 else "M"), j + 1]
				_def(n, hp, Vector3(strand, 0.17, -0.09) if j == 0 else Vector3(0, -0.13, 0), Vector3(0, -0.13, 0), 0.028 - j * 0.005, hair_col)
				hp = n
	# --- skeleton
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	add_child(skeleton)
	for d in _defs:
		skeleton.add_bone(d[0])
	for d in _defs:
		var i := skeleton.find_bone(d[0])
		if d[1] != "":
			skeleton.set_bone_parent(i, skeleton.find_bone(d[1]))
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, d[2]))
		gpos[d[0]] = d[2] + (gpos[d[1]] if d[1] != "" else Vector3.ZERO)
	skeleton.reset_bone_poses()
	# --- one skinned mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for d in _defs:
		var bi := skeleton.find_bone(d[0])
		var a: Vector3 = gpos[d[0]]
		_tube(st, a, a + (d[3] as Vector3), d[4], d[4] * 0.9, bi, d[5])
	# eyes, on the head bone
	var head_pos: Vector3 = gpos["head"]
	var hi := skeleton.find_bone("head")
	for sx in [-1.0, 1.0]:
		_tube(st, head_pos + Vector3(sx * 0.05, 0.12, 0.105), head_pos + Vector3(sx * 0.05, 0.12, 0.105), 0.028, 0.028, hi, Color.WHITE)
		_tube(st, head_pos + Vector3(sx * 0.05, 0.12, 0.128), head_pos + Vector3(sx * 0.05, 0.12, 0.128), 0.014, 0.014, hi, Color("#10061f"))
	var mesh := st.commit()
	body = MeshInstance3D.new()
	body.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.65
	body.material_override = mat
	skeleton.add_child(body)
	body.skin = skeleton.create_skin_from_rest_transforms()
	body.skeleton = NodePath("..")
	# --- animations
	player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	add_child(player)
	player.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	_build_animations(lib, tail_segments)
	player.add_animation_library("", lib)

# A tapered capsule from a to b, every vertex 100% weighted to `bone`. With a == b it is a sphere.
func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, bone: int, col: Color, sides := 12) -> void:
	var axis := b - a
	var length := axis.length()
	axis = axis.normalized() if length > 0.0001 else Vector3.UP
	var ref := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	var rings: Array = []   # each ring: [positions[], normals[]]
	var steps := 4
	for i in range(steps + 1):                     # start cap, pole first
		var phi := PI * 0.5 * (1.0 - float(i) / steps)
		rings.append(_ring(a - axis * r0 * sin(phi), r0 * cos(phi), u, v, axis, -sin(phi), cos(phi), sides))
	for i in range(steps + 1):                     # end cap, equator first
		var phi := PI * 0.5 * float(i) / steps
		rings.append(_ring(b + axis * r1 * sin(phi), r1 * cos(phi), u, v, axis, sin(phi), cos(phi), sides))
	st.set_color(col)
	var bones := PackedInt32Array([bone, 0, 0, 0])
	var weights := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	for i in range(rings.size() - 1):
		var r_a: Array = rings[i]
		var r_b: Array = rings[i + 1]
		for k in sides:
			var k2 := (k + 1) % sides
			var p00: Vector3 = r_a[0][k]
			var p01: Vector3 = r_a[0][k2]
			var p10: Vector3 = r_b[0][k]
			var p11: Vector3 = r_b[0][k2]
			var n00: Vector3 = r_a[1][k]
			var n01: Vector3 = r_a[1][k2]
			var n10: Vector3 = r_b[1][k]
			var n11: Vector3 = r_b[1][k2]
			_tri(st, p00, p10, p11, n00, n10, n11, bones, weights)
			_tri(st, p00, p11, p01, n00, n11, n01, bones, weights)

func _ring(center: Vector3, radius: float, u: Vector3, v: Vector3, axis: Vector3, along: float, out: float, sides: int) -> Array:
	var pos: Array = []
	var nrm: Array = []
	for k in sides:
		var th := TAU * float(k) / sides
		var dir := u * cos(th) + v * sin(th)
		pos.append(center + dir * radius)
		nrm.append((dir * out + axis * along).normalized())
	return [pos, nrm]

func _tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	if (p1 - p0).cross(p2 - p0).length_squared() < 1e-12:
		return
	# Godot wants clockwise triangles seen from outside; flip when this one is counter-clockwise
	if (p1 - p0).cross(p2 - p0).dot(n0 + n1 + n2) > 0.0:
		var tp := p1
		p1 = p2
		p2 = tp
		var tn := n1
		n1 = n2
		n2 = tn
	for pair in [[p0, n0], [p1, n1], [p2, n2]]:
		st.set_bones(bones)
		st.set_weights(weights)
		st.set_normal(pair[1])
		st.add_vertex(pair[0])

# ----------------------------------------------------------------------------------------------------- animations
static func qx(deg: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, deg_to_rad(deg))
static func qy(deg: float) -> Quaternion:
	return Quaternion(Vector3.UP, deg_to_rad(deg))
static func qz(deg: float) -> Quaternion:
	return Quaternion(Vector3.BACK, deg_to_rad(deg))

func _track(a: Animation, bone: String, keys: Array, interp := Animation.INTERPOLATION_CUBIC) -> void:
	var tr := a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(tr, NodePath("Skeleton3D:" + bone))
	a.track_set_interpolation_type(tr, interp)
	for k in keys:
		a.rotation_track_insert_key(tr, k[0], k[1])

func _pos_track(a: Animation, bone: String, keys: Array) -> void:
	var tr := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(tr, NodePath("Skeleton3D:" + bone))
	a.track_set_interpolation_type(tr, Animation.INTERPOLATION_CUBIC)
	for k in keys:
		a.position_track_insert_key(tr, k[0], k[1])

# A looping track sampled from a function of the cycle phase (0..1).
func _cycle(a: Animation, bone: String, f: Callable, n := 8) -> void:
	var keys: Array = []
	for i in range(n + 1):
		var ph := float(i) / n
		keys.append([a.length * ph, f.call(ph)])
	_track(a, bone, keys)

func _cycle_pos(a: Animation, bone: String, f: Callable, n := 8) -> void:
	var keys: Array = []
	for i in range(n + 1):
		var ph := float(i) / n
		keys.append([a.length * ph, f.call(ph)])
	_pos_track(a, bone, keys)

func _new_anim(length: float, loop := true) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	return a

func _arms_down(a: Animation, swing: Callable = Callable(), elbow := 8.0) -> void:
	# swing(phase) returns the forward/back swing in degrees for the LEFT arm (the right arm gets the opposite)
	_cycle(a, "upperarm.L", func(ph: float): return qx(swing.call(ph) if swing.is_valid() else 0.0) * qz(-78.0))
	_cycle(a, "upperarm.R", func(ph: float): return qx(-swing.call(ph) if swing.is_valid() else 0.0) * qz(78.0))
	_cycle(a, "forearm.L", func(_ph: float): return qy(-elbow))
	_cycle(a, "forearm.R", func(_ph: float): return qy(elbow))

func _build_animations(lib: AnimationLibrary, tail_segments: int) -> void:
	var tau := TAU
	# ---- idle
	var idle := _new_anim(2.4)
	_arms_down(idle, func(ph: float): return sin(ph * tau) * 2.0)
	_cycle(idle, "chest", func(ph: float): return qx(1.5 * sin(ph * tau)))
	_cycle(idle, "head", func(ph: float): return qy(6.0 * sin(ph * tau)))
	_cycle_pos(idle, "hips", func(ph: float): return Vector3(0, 0.95 + 0.008 * sin(ph * tau * 2.0), 0))
	for i in tail_segments:
		_cycle(idle, "tail%d" % (i + 1), func(ph: float): return qy(10.0 * sin(ph * tau + i * 0.6)))
	lib.add_animation("idle", idle)
	# ---- walk and run share a shape
	for spec in [["walk", 1.0, 32.0, 38.0, 22.0, 6.0, 0.0, 14.0], ["run", 0.62, 52.0, 70.0, 50.0, 14.0, 12.0, 85.0]]:
		var a := _new_anim(spec[1])
		var leg_amp: float = spec[2]
		var knee: float = spec[3]
		var arm_amp: float = spec[4]
		var bob: float = spec[5]
		var lean: float = spec[6]
		var elbow: float = spec[7]
		_cycle(a, "thigh.L", func(ph: float): return qx(leg_amp * sin(ph * tau)))
		_cycle(a, "thigh.R", func(ph: float): return qx(-leg_amp * sin(ph * tau)))
		_cycle(a, "shin.L", func(ph: float): return qx(knee * maxf(0.0, -cos(ph * tau + 0.6)) + 4.0))
		_cycle(a, "shin.R", func(ph: float): return qx(knee * maxf(0.0, cos(ph * tau + 0.6)) + 4.0))
		_cycle(a, "foot.L", func(ph: float): return qx(-0.3 * leg_amp * sin(ph * tau)))
		_cycle(a, "foot.R", func(ph: float): return qx(0.3 * leg_amp * sin(ph * tau)))
		_arms_down(a, func(ph: float): return -arm_amp * sin(ph * tau), elbow)
		_cycle(a, "spine", func(ph: float): return qx(lean) * qy(6.0 * sin(ph * tau)))
		_cycle(a, "chest", func(ph: float): return qy(-8.0 * sin(ph * tau)))
		_cycle_pos(a, "hips", func(ph: float): return Vector3(0, 0.95 - bob * 0.01 * (0.5 + 0.5 * cos(ph * tau * 2.0)), 0))
		for i in tail_segments:
			_cycle(a, "tail%d" % (i + 1), func(ph: float): return qy(16.0 * sin(ph * tau * 1.0 - i * 0.7)))
		lib.add_animation(spec[0], a)
	# ---- punch (one shot, right arm)
	var pu := _new_anim(0.7, false)
	_track(pu, "upperarm.R", [[0.0, qz(78.0)], [0.14, qy(55.0) * qz(30.0)], [0.30, qy(90.0)], [0.46, qy(90.0)], [0.7, qz(78.0)]])
	_track(pu, "forearm.R", [[0.0, qy(8.0)], [0.14, qy(105.0)], [0.30, qy(0.0)], [0.46, qy(0.0)], [0.7, qy(8.0)]])
	_track(pu, "chest", [[0.0, Quaternion.IDENTITY], [0.14, qy(-28.0)], [0.30, qy(26.0)], [0.46, qy(20.0)], [0.7, Quaternion.IDENTITY]])
	_track(pu, "upperarm.L", [[0.0, qz(-78.0)], [0.2, qy(-40.0) * qz(-60.0)], [0.7, qz(-78.0)]])
	_track(pu, "forearm.L", [[0.0, qy(-8.0)], [0.2, qy(-90.0)], [0.7, qy(-8.0)]])
	lib.add_animation("punch", pu)
	# ---- crouch (held pose)
	var cr := _new_anim(1.2)
	_cycle(cr, "thigh.L", func(_ph: float): return qx(-72.0))
	_cycle(cr, "thigh.R", func(_ph: float): return qx(-72.0))
	_cycle(cr, "shin.L", func(_ph: float): return qx(112.0))
	_cycle(cr, "shin.R", func(_ph: float): return qx(112.0))
	_cycle(cr, "foot.L", func(_ph: float): return qx(-38.0))
	_cycle(cr, "foot.R", func(_ph: float): return qx(-38.0))
	_cycle(cr, "spine", func(ph: float): return qx(20.0 + 1.5 * sin(ph * tau)))
	_cycle(cr, "head", func(_ph: float): return qx(-15.0))
	_arms_down(cr, func(_ph: float): return 25.0, 40.0)
	_cycle_pos(cr, "hips", func(_ph: float): return Vector3(0, 0.66, 0))
	lib.add_animation("crouch", cr)
	# ---- wave (left arm up)
	var wv := _new_anim(1.0)
	_cycle(wv, "upperarm.L", func(_ph: float): return qz(118.0))
	_cycle(wv, "forearm.L", func(ph: float): return qz(-25.0 + 40.0 * sin(ph * tau)))
	_cycle(wv, "upperarm.R", func(_ph: float): return qz(78.0))
	_cycle(wv, "head", func(ph: float): return qz(5.0 * sin(ph * tau)))
	lib.add_animation("wave", wv)
	# The looping BASE animations must key every bone they share, or a bone keeps the last pose another animation left on it
	# (crouch legs staying bent in idle). Overlays like punch and wave stay partial on purpose so they can blend on top.
	var base_bones := ["thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R", "spine", "chest", "head", "upperarm.L", "upperarm.R", "forearm.L", "forearm.R"]
	for i in tail_segments:
		base_bones.append("tail%d" % (i + 1))
	for aname in ["idle", "walk", "run", "crouch"]:
		var an: Animation = lib.get_animation(aname)
		for b in base_bones:
			if an.find_track(NodePath("Skeleton3D:" + b), Animation.TYPE_ROTATION_3D) == -1:
				_track(an, b, [[0.0, Quaternion.IDENTITY], [an.length, Quaternion.IDENTITY]])
