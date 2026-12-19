class_name Stickman
extends Node3D
## A cel-shaded stick figure on a real skeleton. Faces -Z. Feet at y = 0, head top near 1.93 m.
##
## The body is one skinned mesh: every piece (limb, shirt, head, hat) is glued to one bone, so the
## clips baked from the animation packs (assets/anim/stick_moves.res) move it like any rigged character.
## The owner sets `speed`, `state`, `aiming`, `attack_t`, `attack_len` and `attack_kind` every frame.

const INK := Color(0.07, 0.07, 0.09)
const BLACK := INK
const HEAD_R := 0.21
const RIG: PackedScene = preload("res://assets/anim/stick_rig.scn")
const MOVES: AnimationLibrary = preload("res://assets/anim/stick_moves.res")

# what the legs (and whole body) can be doing, what the arms can hold, and one-off moves for the upper body
const LOCO := ["idle", "look", "talk", "phone", "arms", "tired", "crouch", "dance", "cry", "walk", "jog", "run", "air", "swim", "float",
	"sit", "sit_talk", "drive", "dead", "dead2", "lie", "knock"]
const HOLD := ["aim", "gun", "blade"]
const ACTS := ["punch_a", "punch_b", "kick", "sword_a", "sword_b", "sword_c", "staff_a", "staff_b", "shoot", "reload",
	"hit_a", "hit_b", "hit_c", "drink", "eat", "use", "give", "surprise"]
const UPPER := ["spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]
# how fast the clips really travel (measured from the pack's root-motion copies), to keep feet from sliding
const WALK_MPS := 0.97
const JOG_MPS := 5.36
const RUN_MPS := 8.25

static var _mats := {}
static var _toons := {}
static var _prims := {}
static var _tree_root: AnimationNodeBlendTree

var look := {}
var speed := 0.0
var state := "idle"           # idle walk run sit drive dead lie workout wade flail talk
var aiming := false
var attack_t := -1.0          # 0..1 while an attack plays, -1 otherwise
var attack_len := 0.4         # how long that attack lasts, in seconds
var attack_kind := "punch"    # punch swing staff shoot
var talking := false
var face_mood := 0            # 0 normal, 1 angry, 2 scared

var rig: Node3D
var sk: Skeleton3D
var tree: AnimationTree
var hand_r: Node3D            # sits in the right palm; weapons hang off it
var weapon_node: Node3D
var mouth: MeshInstance3D
var _brows: Array[MeshInstance3D] = []
var _face: Node3D
var _head_c := Vector3.ZERO
var _surf: Surf
var _loco := ""
var _hold := ""
var _hold_amount := 0.0
var _last_attack_t := -1.0
var _flip := false
var _dead_clip := "dead"
var _weapon_id := ""
var _wounds := 0
var _clock := 0.0


class Surf:
	var c := PackedColorArray()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var i := PackedInt32Array()


# ------------------------------------------------------------------ materials and simple shapes (used by the whole game)

static func mat(c: Color, rough := 0.85, emission := false) -> StandardMaterial3D:
	## A flat cel-shaded colour: one band of light, one band of shadow.
	var key := "%s_%s_%s" % [c.to_html(), rough, emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON if rough < 0.5 else BaseMaterial3D.SPECULAR_DISABLED
	if emission:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.5
	_mats[key] = m
	return m


static func toon(c: Color, painted := false) -> StandardMaterial3D:
	## The character material: cel shading plus a thin dark outline (a slightly bigger, inside-out black copy).
	## `painted` takes its colours from the mesh corners instead of one flat colour.
	var key := c.to_html() + ("_p" if painted else "")
	if _toons.has(key):
		return _toons[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.vertex_color_use_as_albedo = painted
	m.vertex_color_is_srgb = painted
	m.roughness = 1.0
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if not _toons.has("__outline"):
		var o := StandardMaterial3D.new()
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.albedo_color = Color(0.05, 0.04, 0.07)
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = 0.011
		_toons["__outline"] = o
	m.next_pass = _toons["__outline"]
	_toons[key] = m
	return m


static func cyl(r: float, h: float, c: Color, parent: Node3D, pos := Vector3.ZERO, r_top := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r if r_top < 0.0 else r_top
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func box(size: Vector3, c: Color, parent: Node3D, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func ball(r: float, c: Color, parent: Node3D, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------ the shared animation graph

static func _make_tree() -> AnimationNodeBlendTree:
	## legs/body clip -> speed -> (arms may hold a pose) -> (a one-off upper body move may play on top)
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeTransition.new()
	loco.xfade_time = 0.18
	bt.add_node("loco", loco)
	for k in LOCO.size():
		var a := AnimationNodeAnimation.new()
		a.animation = LOCO[k]
		bt.add_node("l_" + LOCO[k], a)
		loco.add_input(LOCO[k])
		bt.connect_node("loco", k, "l_" + LOCO[k])
	var hold := AnimationNodeTransition.new()
	hold.xfade_time = 0.12
	bt.add_node("hold", hold)
	for k in HOLD.size():
		var a2 := AnimationNodeAnimation.new()
		a2.animation = HOLD[k]
		bt.add_node("h_" + HOLD[k], a2)
		hold.add_input(HOLD[k])
		bt.connect_node("hold", k, "h_" + HOLD[k])
	var pick := AnimationNodeTransition.new()
	pick.xfade_time = 0.0
	pick.allow_transition_to_self = true
	bt.add_node("act_pick", pick)
	for k in ACTS.size():
		var a3 := AnimationNodeAnimation.new()
		a3.animation = ACTS[k]
		bt.add_node("a_" + ACTS[k], a3)
		pick.add_input(ACTS[k])
		bt.connect_node("act_pick", k, "a_" + ACTS[k])
	bt.add_node("speed", AnimationNodeTimeScale.new())
	bt.add_node("act_speed", AnimationNodeTimeScale.new())
	var mix := AnimationNodeBlend2.new()
	var act := AnimationNodeOneShot.new()
	act.fadein_time = 0.06
	act.fadeout_time = 0.16
	for node in [mix, act]:
		node.filter_enabled = true
		for bone in UPPER:
			node.set_filter_path(NodePath("Skeleton3D:" + bone), true)
	bt.add_node("hold_mix", mix)
	bt.add_node("act", act)
	bt.connect_node("speed", 0, "loco")
	bt.connect_node("hold_mix", 0, "speed")
	bt.connect_node("hold_mix", 1, "hold")
	bt.connect_node("act_speed", 0, "act_pick")
	bt.connect_node("act", 0, "hold_mix")
	bt.connect_node("act", 1, "act_speed")
	bt.connect_node("output", 0, "act")
	return bt


# ------------------------------------------------------------------ building the body

func _p(bone: String) -> Vector3:
	return sk.get_bone_global_rest(sk.find_bone(bone)).origin


static func _prim(kind: String, a: float, b: float, c: float) -> Array:
	var key := "%s_%.4f_%.4f_%.4f" % [kind, a, b, c]
	if _prims.has(key):
		return _prims[key]
	var m: PrimitiveMesh
	match kind:
		"capsule":
			var cm := CapsuleMesh.new()
			cm.radius = a
			cm.height = b
			cm.radial_segments = 8
			cm.rings = 3
			m = cm
		"orb":
			var sm := SphereMesh.new()
			sm.radius = a
			sm.height = a * 2.0
			sm.radial_segments = 16 if a > 0.1 else 10
			sm.rings = 9 if a > 0.1 else 5
			m = sm
		"tube":
			var tm := CylinderMesh.new()
			tm.bottom_radius = a
			tm.top_radius = c
			tm.height = b
			tm.radial_segments = 14
			tm.rings = 1
			m = tm
		"ring":
			var rm := TorusMesh.new()
			rm.inner_radius = a
			rm.outer_radius = b
			rm.rings = 12
			rm.ring_segments = 6
			m = rm
		_:
			var bm := BoxMesh.new()
			bm.size = Vector3(a, b, c)
			m = bm
	var arr := m.get_mesh_arrays()
	_prims[key] = arr
	return arr


func _add(arr: Array, xf: Transform3D, bone: String, c: Color) -> void:
	## Glue one shape to one bone. `xf` places it in the skeleton's rest pose (a T-pose facing +Z).
	if _surf == null:
		_surf = Surf.new()
	var s: Surf = _surf
	var base := s.v.size()
	var bi := sk.find_bone(bone)
	var nb := xf.basis.inverse().transposed()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for k in verts.size():
		s.v.append(xf * verts[k])
		s.n.append((nb * norms[k]).normalized())
		s.c.append(c)
		s.b.append(bi)
		s.b.append(0)
		s.b.append(0)
		s.b.append(0)
		s.w.append(1.0)
		s.w.append(0.0)
		s.w.append(0.0)
		s.w.append(0.0)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for k in idx.size():
		s.i.append(base + idx[k])


func _stick(a: Vector3, b: Vector3, r: float, bone: String, c: Color) -> void:
	## A rounded rod from a to b.
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	_add(_prim("capsule", r, a.distance_to(b) + r * 2.0, 0.0), Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), bone, c)


func _orb(at: Vector3, r: float, bone: String, c: Color, stretch := Vector3.ONE) -> void:
	_add(_prim("orb", r, 0.0, 0.0), Transform3D(Basis.from_scale(stretch), at), bone, c)


func _slab(size: Vector3, at: Vector3, bone: String, c: Color, turn := Basis()) -> void:
	_add(_prim("box", size.x, size.y, size.z), Transform3D(turn, at), bone, c)


func _tube(r: float, h: float, at: Vector3, bone: String, c: Color, r_top := -1.0, turn := Basis()) -> void:
	_add(_prim("tube", r, h, r if r_top < 0.0 else r_top), Transform3D(turn, at), bone, c)


func build(p_look: Dictionary) -> void:
	look = p_look
	for ch in get_children():
		ch.queue_free()
	weapon_node = null
	ragdolling = false
	_sim = null
	_rag_bodies.clear()
	_surf = null
	_brows.clear()
	_wounds = 0
	_loco = ""
	_hold = ""
	_hold_amount = 0.0
	_last_attack_t = -1.0
	_dead_clip = "dead" if randf() < 0.6 else "dead2"
	rig = Node3D.new()
	rig.rotation.y = PI                       # the skeleton faces +Z, the game's people face -Z
	rig.scale = Vector3.ONE * float(look.get("size", 1.0))
	add_child(rig)
	sk = RIG.instantiate() as Skeleton3D
	rig.add_child(sk)

	var ink: Color = look.get("line", INK)
	var skin: Color = look.get("skin", Color(1.0, 0.8, 0.62))
	var shirt: Color = look.get("shirt", Color.WHITE)
	var female: bool = look.get("female", false)
	var s1 := _p("spine_01")
	var s2 := _p("spine_02")
	var s3 := _p("spine_03")
	var neck := _p("neck_01")
	_head_c = _p("Head") + Vector3(0, 0.15, 0.01)
	var c := _head_c

	# torso: a shirt in two pieces so it bends at the waist
	var r_lo := 0.085 if female else 0.1
	var r_hi := 0.1 if female else 0.115
	_stick(Vector3(0, 1.06, -0.01), s2, r_lo, "spine_01", shirt)
	_stick(s2, Vector3(0, 1.39, -0.005), r_hi, "spine_03", shirt)
	if look.get("belly", false):
		_orb(Vector3(0, 1.09, 0.05), 0.19, "spine_01", shirt, Vector3(1.0, 1.1, 1.05))
	if look.get("stripes", false):
		var lite := shirt.lightened(0.55)
		_tube(r_lo + 0.006, 0.05, Vector3(0, 1.1, -0.008), "spine_01", lite)
		_tube(r_hi + 0.005, 0.05, Vector3(0, 1.22, -0.003), "spine_03", lite)
		_tube(r_hi + 0.006, 0.05, Vector3(0, 1.34, -0.005), "spine_03", lite)
	_stick(Vector3(0, 1.4, -0.008), _p("Head"), 0.028, "neck_01", ink)

	# head and face
	_orb(c, HEAD_R, "Head", skin)
	for side in [-1.0, 1.0]:
		_orb(c + Vector3(0.078 * side, 0.0, 0.192), 0.05, "Head", INK, Vector3(0.72, 1.0, 0.4))
		_orb(c + Vector3(0.078 * side + 0.014, 0.02, 0.208), 0.014, "Head", Color.WHITE)
	_dress_head(c, ink)

	# arms: shirt shoulders and sleeves, thin ink arms, mitten hands
	for sd in ["l", "r"]:
		var sh := _p("upperarm_" + sd)
		var el := _p("lowerarm_" + sd)
		var ha := _p("hand_" + sd)
		_stick(Vector3(0, sh.y - 0.02, sh.z + 0.05), sh, 0.05, "spine_03", shirt)
		_stick(sh, sh.lerp(el, 0.42), 0.048, "upperarm_" + sd, shirt)
		_stick(sh.lerp(el, 0.42), el, 0.028, "upperarm_" + sd, ink)
		_stick(el, ha, 0.028, "lowerarm_" + sd, ink)
		_orb(ha.lerp(_p("middle_01_" + sd), 0.6), 0.062, "hand_" + sd, skin)

	# legs: shorts (or bare ink), thin legs, sneakers
	var pants: Variant = look.get("pants", null)
	var hip_col: Color = pants if pants != null else ink
	if pants != null:
		_orb(Vector3(0, 0.955, -0.005), 0.115, "pelvis", hip_col, Vector3(1.3 if not female else 1.2, 0.95, 1.0))
	else:
		_stick(_p("thigh_l") + Vector3(0, 0.02, 0), _p("thigh_r") + Vector3(0, 0.02, 0), 0.03, "pelvis", hip_col)
	var shoe: Color = look.get("shoes", Color(0.93, 0.93, 0.9))
	for sd in ["l", "r"]:
		var th := _p("thigh_" + sd)
		var kn := _p("calf_" + sd)
		var ft := _p("foot_" + sd)
		var toe := _p("ball_" + sd)
		if pants != null:
			_stick(th, th.lerp(kn, 0.55), 0.06, "thigh_" + sd, pants)
			_stick(th.lerp(kn, 0.55), kn, 0.03, "thigh_" + sd, ink)
		else:
			_stick(th, kn, 0.03, "thigh_" + sd, ink)
		_stick(kn, ft, 0.03, "calf_" + sd, ink)
		_stick(ft + Vector3(0, -0.045, 0.0), toe + Vector3(0, 0.03, 0.0), 0.052, "foot_" + sd, shoe)
		_orb(toe + Vector3(0, 0.035, 0.03), 0.056, "foot_" + sd, Color(0.97, 0.97, 0.95))

	match look.get("extra", ""):
		"phone":
			var hl := _p("hand_l").lerp(_p("middle_01_l"), 0.6)
			_slab(Vector3(0.02, 0.07, 0.13), hl + Vector3(0.0, -0.03, 0.03), "hand_l", Color(0.1, 0.1, 0.13))
		"chain":
			_add(_prim("ring", 0.105, 0.13, 0.0), Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 1.37, 0.02)), "spine_03", Color(1, 0.82, 0.2))
		"badge":
			_slab(Vector3(0.055, 0.065, 0.02), Vector3(0.055, 1.31, r_hi + 0.004), "spine_03", Color(1, 0.85, 0.3))
		"apron":
			_slab(Vector3(0.2, 0.34, 0.02), Vector3(0, 1.14, r_hi + 0.012), "spine_02", Color(0.97, 0.97, 0.92))
		"towel":
			_add(_prim("ring", 0.09, 0.14, 0.0), Transform3D(Basis(), Vector3(0, 1.41, 0.0)), "spine_03", Color(1, 0.4, 0.4))

	# one skinned mesh with the colours painted on its corners, so a whole person is two draws (body + outline)
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _surf.v
	arrays[Mesh.ARRAY_NORMAL] = _surf.n
	arrays[Mesh.ARRAY_COLOR] = _surf.c
	arrays[Mesh.ARRAY_BONES] = _surf.b
	arrays[Mesh.ARRAY_WEIGHTS] = _surf.w
	arrays[Mesh.ARRAY_INDEX] = _surf.i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, toon(Color.WHITE, true))
	_surf = null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.skin = sk.create_skin_from_rest_transforms()
	sk.add_child(mi)
	mi.skeleton = mi.get_path_to(sk)

	# the bits that change on their own: mouth and brows on the head, the grip in the right hand
	var head_att := BoneAttachment3D.new()
	head_att.bone_name = "Head"
	sk.add_child(head_att)
	_face = Node3D.new()
	_face.transform = sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse()
	head_att.add_child(_face)
	mouth = MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.075, 0.016, 0.02)
	mouth.mesh = mm
	mouth.material_override = toon(INK)
	mouth.position = c + Vector3(0, -0.085, 0.192)
	_face.add_child(mouth)
	if look.get("hat", "none") in ["none", "headband", "visor"]:
		for side in [-1.0, 1.0]:
			var brow := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.075, 0.016, 0.02)
			brow.mesh = bm
			brow.material_override = toon(look.get("hair_color", INK).darkened(0.3))
			brow.position = c + Vector3(0.08 * side, 0.082, 0.19)
			brow.set_meta("side", side)
			_face.add_child(brow)
			_brows.append(brow)
	var hand_att := BoneAttachment3D.new()
	hand_att.bone_name = "hand_r"
	sk.add_child(hand_att)
	hand_r = Node3D.new()
	hand_r.transform = sk.get_bone_global_rest(sk.find_bone("hand_r")).affine_inverse() * Transform3D(Basis(), _p("hand_r").lerp(_p("middle_01_r"), 0.6))
	hand_att.add_child(hand_r)

	# the moves
	var ap := AnimationPlayer.new()
	ap.add_animation_library("", MOVES)
	rig.add_child(ap)
	if _tree_root == null:
		_tree_root = _make_tree()
	tree = AnimationTree.new()
	tree.tree_root = _tree_root
	rig.add_child(tree)
	tree.anim_player = tree.get_path_to(ap)
	tree.active = true
	tree.set("parameters/hold_mix/blend_amount", 0.0)
	if _weapon_id != "":
		set_weapon(_weapon_id)


func _dress_head(c: Vector3, _ink: Color) -> void:
	var hc: Color = look.get("hair_color", Color(0.15, 0.1, 0.06))
	var hair: String = look.get("hair", "none")
	# every hairstyle but these starts with a cap of hair over the top and back of the head
	if hair in ["ponytail", "long", "bun", "high_pony", "buzz"]:
		_orb(c + Vector3(0, 0.036, -0.036), HEAD_R * (1.045 if hair != "buzz" else 1.02), "Head", hc)
	match hair:
		"ponytail":
			_orb(c + Vector3(0, 0.12, -0.23), 0.075, "Head", hc)
			_stick(c + Vector3(0, 0.1, -0.27), c + Vector3(0, -0.2, -0.36), 0.06, "Head", hc)
		"long":
			_orb(c + Vector3(0, -0.16, -0.1), 0.2, "Head", hc, Vector3(1.02, 1.3, 0.6))
		"bun":
			_orb(c + Vector3(0, 0.24, -0.07), 0.1, "Head", hc)
		"high_pony":
			_orb(c + Vector3(0, 0.22, -0.11), 0.085, "Head", hc)
			_stick(c + Vector3(0, 0.25, -0.16), c + Vector3(0, 0.08, -0.42), 0.055, "Head", hc)
		"mohawk":
			_stick(c + Vector3(0, 0.2, 0.1), c + Vector3(0, 0.18, -0.14), 0.045, "Head", hc)
	if look.get("mustache", false):
		_stick(c + Vector3(-0.06, -0.05, 0.2), c + Vector3(0.06, -0.05, 0.2), 0.02, "Head", look.get("hair_color", INK))
	if look.get("beard", false):
		_orb(c + Vector3(0, -0.125, 0.075), 0.15, "Head", look.get("hair_color", Color(0.7, 0.7, 0.7)), Vector3(1.0, 0.8, 0.9))
	if look.get("glasses", false):
		var gc: Color = look.get("glasses_color", Color(0.05, 0.05, 0.05))
		for side in [-1.0, 1.0]:
			_orb(c + Vector3(0.08 * side, 0.005, 0.195), 0.07, "Head", gc, Vector3(1.0, 0.8, 0.35))
		_stick(c + Vector3(-0.03, 0.02, 0.212), c + Vector3(0.03, 0.02, 0.212), 0.012, "Head", gc)
	if look.get("hoops", false):
		for side in [-1.0, 1.0]:
			_add(_prim("ring", 0.036, 0.05, 0.0), Transform3D(Basis(Vector3.BACK, PI / 2), c + Vector3(0.215 * side, -0.09, 0.0)), "Head", Color(1, 0.8, 0.2))
	var hat_c: Color = look.get("hat_color", Color(0.9, 0.2, 0.2))
	match look.get("hat", "none"):
		"cap", "cap_back":
			_orb(c + Vector3(0, 0.11, 0), HEAD_R * 1.07, "Head", hat_c, Vector3(1.0, 0.6, 1.0))
			var z := -0.27 if look["hat"] == "cap_back" else 0.27
			_slab(Vector3(0.27, 0.025, 0.2), c + Vector3(0, 0.085, z), "Head", hat_c)
		"cowboy":
			_tube(0.38, 0.035, c + Vector3(0, 0.14, 0), "Head", hat_c)
			_tube(0.18, 0.2, c + Vector3(0, 0.24, 0), "Head", hat_c, 0.15)
		"bucket":
			_tube(0.3, 0.035, c + Vector3(0, 0.12, 0), "Head", hat_c, 0.2)
			_tube(0.2, 0.16, c + Vector3(0, 0.2, 0), "Head", hat_c, 0.17)
		"visor":
			_tube(0.215, 0.055, c + Vector3(0, 0.1, 0), "Head", hat_c)
			_slab(Vector3(0.29, 0.025, 0.19), c + Vector3(0, 0.085, 0.27), "Head", hat_c)
		"cop":
			_tube(0.36, 0.03, c + Vector3(0, 0.135, 0), "Head", hat_c)
			_tube(0.175, 0.17, c + Vector3(0, 0.225, 0), "Head", hat_c, 0.13)
			_tube(0.178, 0.035, c + Vector3(0, 0.165, 0), "Head", INK)
			_slab(Vector3(0.06, 0.06, 0.02), c + Vector3(0, 0.21, 0.165), "Head", Color(1, 0.85, 0.3))
		"headband":
			_tube(0.212, 0.06, c + Vector3(0, 0.09, 0), "Head", hat_c)
		"straw":
			var straw := Color(0.93, 0.83, 0.5)
			_tube(0.4, 0.03, c + Vector3(0, 0.13, 0), "Head", straw)
			_tube(0.19, 0.15, c + Vector3(0, 0.2, 0), "Head", straw, 0.16)
			_tube(0.192, 0.035, c + Vector3(0, 0.16, 0), "Head", hat_c)


## Show a weapon in the right hand. The meshes are built pointing along -Y with the handle toward +Z,
## then turned to follow the forearm (guns) or to stick out of the fist (blades and sticks).
func set_weapon(id: String) -> void:
	_weapon_id = id
	if weapon_node:
		weapon_node.queue_free()
		weapon_node = null
	if id == "" or id == "fists" or hand_r == null:
		return
	weapon_node = Node3D.new()
	hand_r.add_child(weapon_node)
	var fore := (_p("hand_r") - _p("lowerarm_r")).normalized()          # along the forearm
	var knuckles := (_p("index_01_r") - _p("pinky_01_r")).normalized()  # across the fist, little finger to thumb side
	var gun := id in ["pistol", "smg", "shotgun"]
	var point := fore if gun else (knuckles + fore * 0.3).normalized()
	var y := -point
	var z := -knuckles if gun else fore
	z = (z - y * z.dot(y)).normalized()
	weapon_node.transform = Transform3D(Basis(y.cross(z), y, z), Vector3.ZERO)
	var dark := Color(0.12, 0.12, 0.13)
	match id:
		"pistol":
			box(Vector3(0.04, 0.2, 0.07), dark, weapon_node, Vector3(0, -0.07, -0.02))
			box(Vector3(0.035, 0.05, 0.1), dark, weapon_node, Vector3(0, 0.0, 0.03))
		"smg":
			box(Vector3(0.05, 0.36, 0.09), dark, weapon_node, Vector3(0, -0.12, -0.02))
			box(Vector3(0.04, 0.05, 0.16), dark, weapon_node, Vector3(0, -0.06, 0.07))
		"shotgun":
			cyl(0.025, 0.75, dark, weapon_node, Vector3(0, -0.3, -0.03))
			box(Vector3(0.05, 0.3, 0.08), Color(0.45, 0.27, 0.12), weapon_node, Vector3(0, 0.12, 0.0))
		"sword":
			cyl(0.022, 0.2, Color(0.2, 0.12, 0.08), weapon_node, Vector3(0, 0.02, 0))
			box(Vector3(0.16, 0.025, 0.04), Color(0.85, 0.7, 0.25), weapon_node, Vector3(0, -0.09, 0))
			var blade := box(Vector3(0.02, 0.85, 0.06), Color(0.85, 0.88, 0.92), weapon_node, Vector3(0, -0.52, 0))
			blade.material_override = mat(Color(0.85, 0.88, 0.92), 0.2)
		"staff":
			var bam := Color(0.78, 0.72, 0.35)
			cyl(0.026, 1.8, bam, weapon_node, Vector3(0, -0.35, 0))
			for k in 6:
				cyl(0.031, 0.03, bam.darkened(0.35), weapon_node, Vector3(0, -1.15 + k * 0.32, 0))
		"bat":
			cyl(0.045, 0.75, Color(0.7, 0.5, 0.3), weapon_node, Vector3(0, -0.36, 0), 0.025)


func add_wound() -> void:
	## A red mark on the body where it got hurt (a few at most). It rides on the bone it hit.
	if _wounds >= 7 or not Game.blood or sk == null:
		return
	_wounds += 1
	var spots := [["spine_02", Vector3(randf_range(-0.07, 0.07), randf_range(0.0, 0.18), 0.1)],
		["spine_02", Vector3(randf_range(-0.07, 0.07), randf_range(-0.1, 0.05), 0.1)],
		["upperarm_l", Vector3(0.08, 0.0, 0.03)], ["upperarm_r", Vector3(-0.08, 0.0, 0.03)],
		["thigh_l", Vector3(0, randf_range(-0.2, -0.05), 0.05)], ["thigh_r", Vector3(0, randf_range(-0.2, -0.05), 0.05)],
		["Head", Vector3(randf_range(-0.1, 0.1), randf_range(0.2, 0.3), 0.17)]]
	var spot: Array = spots[randi() % spots.size()]
	var att := BoneAttachment3D.new()
	att.bone_name = spot[0]
	sk.add_child(att)
	var w := ball(randf_range(0.04, 0.065), Color(0.62, 0.02, 0.02), att)
	w.material_override = mat(Color(0.6, 0.02, 0.03), 0.25)
	w.position = sk.get_bone_global_rest(sk.find_bone(spot[0])).affine_inverse() * (_p(spot[0]) + spot[1])


func height() -> float:
	return 1.93 * look.get("size", 1.0)


# ------------------------------------------------------------------ moving

func play_once(move: String, rate := 1.0) -> void:
	## A one-off move on the upper body (a punch, a flinch, a drink) over whatever the legs are doing.
	if tree == null or not ACTS.has(move):
		return
	tree.set("parameters/act_pick/transition_request", move)
	tree.set("parameters/act_speed/scale", rate)
	tree.set("parameters/act/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func flinch() -> void:
	if state == "dead" or attack_t >= 0.0:
		return
	play_once(["hit_a", "hit_b", "hit_c"][randi() % 3], 1.2)


func _move_len(move: String) -> float:
	return MOVES.get_animation(move).length


func _process(delta: float) -> void:
	if tree == null:
		return
	if ragdolling:
		# nothing animates the skeleton now, so poke it: the physics bones only reach the mesh when it updates
		sk.set_bone_pose_rotation(0, sk.get_bone_pose_rotation(0))
		return
	_clock += delta
	# what the whole body does
	var want: String = look.get("idle", "idle")
	var rate := 1.0
	match state:
		"dead":
			want = _dead_clip
		"lie":
			want = "lie"
		"sit":
			want = "sit_talk" if talking else "sit"
		"drive":
			want = "drive"
		"flail":
			want = "air"
		"workout":
			want = "crouch" if fmod(_clock, 1.3) < 0.65 else "idle"     # squats
		"talk":
			want = "talk"
		"walk", "run", "wade":
			if speed < 0.3:
				pass
			elif speed < 1.9:
				want = "walk"
				rate = clampf(speed / WALK_MPS, 0.7, 1.9)
			elif speed < 5.8:
				want = "jog"
				rate = clampf(speed / JOG_MPS, 0.62, 1.25)
			else:
				want = "run"
				rate = clampf(speed / RUN_MPS, 0.7, 1.25)
		_:
			if talking:
				want = "talk"
			elif face_mood == 2:
				want = "crouch"                                        # cowering
	if want != _loco:
		_loco = want
		tree.set("parameters/loco/transition_request", want)
	tree.set("parameters/speed/scale", rate)

	# what the arms hold
	var down := state == "dead" or state == "lie"
	var hold := ""
	if not down:
		if _weapon_id in ["pistol", "smg", "shotgun"]:
			hold = "aim" if aiming else "gun"
		elif _weapon_id == "sword":
			hold = "blade"
	if hold != "" and hold != _hold:
		_hold = hold
		tree.set("parameters/hold/transition_request", hold)
	_hold_amount = move_toward(_hold_amount, 1.0 if hold != "" else 0.0, delta * 7.0)
	tree.set("parameters/hold_mix/blend_amount", _hold_amount)

	# a fresh attack
	if attack_t >= 0.0 and (_last_attack_t < 0.0 or attack_t < _last_attack_t) and not down:
		_flip = not _flip
		var move := "punch_a"
		match attack_kind:
			"punch":
				move = "punch_a" if _flip else "punch_b"
			"swing":
				move = "sword_a" if _flip else "sword_b"
			"staff":
				move = "staff_a" if _flip else "staff_b"
			"shoot":
				move = "shoot"
		play_once(move, clampf(_move_len(move) / maxf(attack_len, 0.05), 0.9, 3.0))
	_last_attack_t = attack_t
	if down and _last_attack_t >= 0.0:
		tree.set("parameters/act/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)

	# the face
	if mouth:
		var open := (talking or state == "talk") and fmod(_clock * 6.0, 1.0) > 0.5
		mouth.scale.y = 4.0 if open else (2.6 if face_mood == 2 else 1.0)
		mouth.scale.x = 0.7 if face_mood == 2 else 1.0
	for brow in _brows:
		var side: float = brow.get_meta("side")
		brow.rotation.z = (-0.35 if face_mood == 1 else (0.3 if face_mood == 2 else 0.0)) * side


# ------------------------------------------------------------------ ragdoll

## The bones that get a physics body when the stickman goes limp:
## bone: [the bone (or point) the body reaches to, radius, mass, how far it swings (deg), how far it twists (deg)]
const RAG := {
	"pelvis":     ["spine_02", 0.14, 14.0, 0.0, 0.0],
	"spine_02":   ["neck_01", 0.13, 16.0, 35.0, 25.0],
	"Head":       ["@head", 0.2, 5.0, 40.0, 40.0],
	"upperarm_l": ["lowerarm_l", 0.06, 2.5, 80.0, 40.0],
	"upperarm_r": ["lowerarm_r", 0.06, 2.5, 80.0, 40.0],
	"lowerarm_l": ["@hand_l", 0.05, 1.8, 70.0, 20.0],
	"lowerarm_r": ["@hand_r", 0.05, 1.8, 70.0, 20.0],
	"thigh_l":    ["calf_l", 0.075, 8.0, 60.0, 20.0],
	"thigh_r":    ["calf_r", 0.075, 8.0, 60.0, 20.0],
	"calf_l":     ["@foot_l", 0.065, 4.5, 65.0, 10.0],
	"calf_r":     ["@foot_r", 0.065, 4.5, 65.0, 10.0],
}
const RAG_LAYER := 16                # its own layer: hits the ground, the scenery and cars, never other people

var ragdolling := false
var _sim: PhysicalBoneSimulator3D
var _rag_bodies: Array[PhysicalBone3D] = []


func _rag_end(bone: String, reach: String) -> Vector3:
	match reach:
		"@head":
			return _head_c + Vector3(0, 0.08, 0)
		"@hand_l", "@hand_r":
			var sd := reach.right(1)
			return _p("hand_" + sd).lerp(_p("middle_01_" + sd), 0.6)
		"@foot_l", "@foot_r":
			return _p("foot_" + reach.right(1))
	return _p(reach)


## Go fully limp: every main bone becomes a physics body joined to its neighbours, and the whole body
## takes off at `vel`. Legs get a bit more than the head, so a hit at shin height flips people over.
func ragdoll(vel: Vector3, spin := Vector3.ZERO) -> void:
	if sk == null:
		return
	if ragdolling:
		for b in _rag_bodies:
			if is_instance_valid(b):
				b.linear_velocity += vel
		return
	ragdolling = true
	if tree:
		tree.active = false
	_sim = PhysicalBoneSimulator3D.new()
	sk.add_child(_sim)
	_rag_bodies.clear()
	for bone in RAG:
		var spec: Array = RAG[bone]
		var bi := sk.find_bone(bone)
		if bi < 0:
			continue
		var rest := sk.get_bone_global_rest(bi)
		var a := rest.origin
		var b: Vector3 = _rag_end(bone, spec[0])
		var mid_local := rest.affine_inverse() * ((a + b) * 0.5)
		var dir_local := (rest.basis.inverse() * (b - a)).normalized()
		var length := a.distance_to(b)
		var pb := PhysicalBone3D.new()
		pb.name = "Rag_" + bone
		pb.bone_name = bone
		pb.body_offset = Transform3D(Basis(), mid_local)
		pb.mass = spec[2]
		pb.friction = 0.9
		pb.bounce = 0.05
		pb.linear_damp = 0.1
		pb.angular_damp = 1.5
		pb.collision_layer = RAG_LAYER
		pb.collision_mask = 1 | 4
		var cs := CollisionShape3D.new()
		if spec[0] == "@head":
			var sp := SphereShape3D.new()
			sp.radius = spec[1]
			cs.shape = sp
		else:
			var cap := CapsuleShape3D.new()
			cap.radius = spec[1]
			cap.height = maxf(length, spec[1] * 2.0 + 0.01)
			cs.shape = cap
			var y := dir_local
			var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
			cs.basis = Basis(x, y, x.cross(y))
		pb.add_child(cs)
		if bone != "pelvis":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.joint_offset = Transform3D(Basis(), -mid_local)        # the joint sits where the bone starts
			pb.set("joint_constraints/swing_span", spec[3])
			pb.set("joint_constraints/twist_span", spec[4])
		_sim.add_child(pb)
		_rag_bodies.append(pb)
	_sim.physical_bones_start_simulation()
	for pb in _rag_bodies:
		var legs: bool = pb.bone_name.begins_with("thigh") or pb.bone_name.begins_with("calf")
		var top: bool = pb.bone_name == "Head" or pb.bone_name == "spine_02"
		var k: float = 1.15 if legs else (0.85 if top else 1.0)
		pb.linear_velocity = Vector3(vel.x * k, vel.y * (0.9 if legs else 1.0), vel.z * k)
		pb.angular_velocity = spin


func ragdoll_center() -> Vector3:
	for b in _rag_bodies:
		if is_instance_valid(b) and b.bone_name == "pelvis":
			return b.global_position
	return global_position


func ragdoll_speed() -> float:
	var top := 0.0
	for b in _rag_bodies:
		if is_instance_valid(b):
			top = maxf(top, b.linear_velocity.length())
	return top


## Which way the body lies, pelvis to head (flat), so people get up facing that way.
func ragdoll_yaw(fallback: float) -> float:
	var head := Vector3.INF
	for b in _rag_bodies:
		if is_instance_valid(b) and b.bone_name == "Head":
			head = b.global_position
	if head == Vector3.INF:
		return fallback
	var d := head - ragdoll_center()
	if Vector2(d.x, d.z).length() < 0.2:
		return fallback
	return atan2(-d.x, -d.z)


func end_ragdoll() -> void:
	if not ragdolling:
		return
	ragdolling = false
	if _sim:
		_sim.physical_bones_stop_simulation()
		_sim.queue_free()
		_sim = null
	_rag_bodies.clear()
	for i in sk.get_bone_count():
		sk.reset_bone_pose(i)
	if tree:
		tree.active = true
