## One chess piece: a stickman built out of simple 3D shapes, with joints so it can walk and swing.
## No model files are needed. Every hat, cloak and sword is assembled in code below.
## The stickman faces +Z and stands on y = 0.
class_name Stickman
extends Node3D

var piece_type: int
var team: int
var height := 1.2

var walking := false
var cheering := false

var rig: Node3D
var hips: Node3D
var torso: Node3D
var head: Node3D
var shoulder_l: Node3D
var shoulder_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var hand_l: Node3D
var hand_r: Node3D
var hip_l: Node3D
var hip_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
var horse_legs: Array[Node3D] = []

# Resting angles. The animation adds movement on top of these.
var rest := {}
var mounted := false
var attack_offset := 0.0

var _t := 0.0
var _walk_blend := 0.0

var body_mat: Material
var cloth_mat: Material
var metal_mat: Material
var accent_mat: Material
var glow_mat: Material
var steel_mat: Material

static var _materials := {}
static var _red: StandardMaterial3D


static func _mat(color: Color, metallic := 0.0, rough := 0.7, emission := Color.BLACK, energy := 0.0, rim := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.6
	return m


static func team_materials(p_team: int) -> Dictionary:
	if _materials.has(p_team):
		return _materials[p_team]
	var set_: Dictionary
	if p_team == ChessRules.WHITE:
		set_ = {
			"body": _mat(Color(0.93, 0.89, 0.78), 0.0, 0.55, Color(1.0, 0.85, 0.55), 0.12, 0.5),
			"cloth": _mat(Color(0.96, 0.94, 0.88), 0.0, 0.9, Color(1.0, 0.9, 0.7), 0.08),
			"metal": _mat(Color(1.0, 0.74, 0.28), 0.85, 0.28, Color(1.0, 0.65, 0.2), 0.18),
			"accent": _mat(Color(0.72, 0.07, 0.06), 0.0, 0.7),
			"glow": _mat(Color(1.0, 0.9, 0.55), 0.0, 0.4, Color(1.0, 0.78, 0.32), 3.5),
			"steel": _mat(Color(0.85, 0.88, 0.92), 0.9, 0.22),
		}
	else:
		set_ = {
			"body": _mat(Color(0.02, 0.018, 0.03), 0.0, 0.9, Color.BLACK, 0.0, 0.6),
			"cloth": _mat(Color(0.032, 0.022, 0.05), 0.0, 1.0, Color(0.2, 0.06, 0.4), 0.06, 0.35),
			"metal": _mat(Color(0.16, 0.14, 0.2), 0.85, 0.38, Color(0.35, 0.12, 0.65), 0.2, 0.7),
			"accent": _mat(Color(0.3, 0.08, 0.5), 0.0, 0.6, Color(0.5, 0.15, 0.95), 0.7),
			"glow": _mat(Color(0.75, 0.45, 1.0), 0.0, 0.4, Color(0.65, 0.2, 1.0), 5.0),
			"steel": _mat(Color(0.3, 0.28, 0.38), 0.9, 0.3, Color(0.45, 0.2, 0.9), 0.35),
		}
	_materials[p_team] = set_
	return set_


static func create(p_type: int, p_team: int) -> Stickman:
	var s := Stickman.new()
	s.piece_type = p_type
	s.team = p_team
	s._build()
	return s


func _build() -> void:
	var mats := team_materials(team)
	body_mat = mats.body
	cloth_mat = mats.cloth
	metal_mat = mats.metal
	accent_mat = mats.accent
	glow_mat = mats.glow
	steel_mat = mats.steel
	_t = randf() * 10.0
	rotation.y = PI if team == ChessRules.WHITE else 0.0

	rig = _node(self, Vector3(0, 0.05, 0))
	# The round stand under every piece, with a glowing team-colored ring.
	_part(self, _cyl(0.4, 0.43, 0.05, 32), metal_mat, Vector3(0, 0.025, 0))
	_part(self, _torus(0.37, 0.405), glow_mat, Vector3(0, 0.055, 0), Vector3.ZERO, Vector3(1, 0.3, 1))

	match piece_type:
		ChessRules.PAWN: _build_pawn()
		ChessRules.KNIGHT: _build_knight()
		ChessRules.BISHOP: _build_bishop()
		ChessRules.ROOK: _build_rook()
		ChessRules.QUEEN: _build_queen()
		ChessRules.KING: _build_king()

	rest = {
		shoulder_l: shoulder_l.rotation, shoulder_r: shoulder_r.rotation,
		elbow_l: elbow_l.rotation, elbow_r: elbow_r.rotation,
		hip_l: hip_l.rotation, hip_r: hip_r.rotation,
		knee_l: knee_l.rotation, knee_r: knee_r.rotation,
	}


func _is_white() -> bool:
	return team == ChessRules.WHITE


## The basic stick figure. s = size, thick = how chunky the limbs are.
func _humanoid(parent: Node3D, s: float, thick: float, hip_height: float) -> void:
	var r := 0.038 * s * thick
	hips = _node(parent, Vector3(0, hip_height, 0))
	torso = _node(hips, Vector3.ZERO)
	var torso_len := 0.38 * s
	_part(torso, _capsule(r * 1.25, torso_len + r * 2), body_mat, Vector3(0, torso_len * 0.5, 0))
	head = _node(torso, Vector3(0, torso_len + 0.13 * s, 0))
	var hr := 0.115 * s
	_part(head, _sphere(hr), body_mat)
	for side in [-1.0, 1.0]:
		_part(head, _sphere(0.02 * s), glow_mat, Vector3(side * 0.042 * s, 0.015 * s, hr * 0.93))

	var arms: Array = []
	var legs: Array = []
	for side in [1.0, -1.0]:
		var sh := _node(torso, Vector3(side * (r * 1.3 + 0.035 * s), torso_len * 0.93, 0))
		sh.rotation.z = side * 0.28
		_part(sh, _capsule(r, 0.22 * s + r), body_mat, Vector3(0, -0.11 * s, 0))
		var el := _node(sh, Vector3(0, -0.22 * s, 0))
		_part(el, _capsule(r, 0.2 * s + r), body_mat, Vector3(0, -0.1 * s, 0))
		var ha := _node(el, Vector3(0, -0.21 * s, 0))
		_part(ha, _sphere(r * 1.45), body_mat)
		arms.append([sh, el, ha])
		var hp := _node(hips, Vector3(side * 0.06 * s * thick, 0, 0))
		hp.rotation.z = side * 0.09
		var leg_len := hip_height * 0.5
		_part(hp, _capsule(r, leg_len + r), body_mat, Vector3(0, -leg_len * 0.5, 0))
		var kn := _node(hp, Vector3(0, -leg_len, 0))
		_part(kn, _capsule(r, leg_len + r), body_mat, Vector3(0, -leg_len * 0.5, 0))
		_part(kn, _box(Vector3(r * 2.2, r * 1.6, r * 4.2)), body_mat if not _is_white() else metal_mat, Vector3(0, -leg_len + r * 0.6, r * 1.3))
		legs.append([hp, kn])
	# Index 0 is the figure's left (+X when facing +Z), index 1 is its right.
	shoulder_l = arms[0][0]; elbow_l = arms[0][1]; hand_l = arms[0][2]
	shoulder_r = arms[1][0]; elbow_r = arms[1][1]; hand_r = arms[1][2]
	hip_l = legs[0][0]; knee_l = legs[0][1]
	hip_r = legs[1][0]; knee_r = legs[1][1]


## Bend the right arm forward so it holds something upright in front of the body.
func _grip_right() -> Node3D:
	elbow_r.rotation.x = -PI / 2
	var g := _node(hand_r, Vector3.ZERO)
	g.rotation.x = PI / 2
	return g


func _grip_left() -> Node3D:
	elbow_l.rotation.x = -PI / 2
	var g := _node(hand_l, Vector3.ZERO)
	g.rotation.x = PI / 2
	return g


func _hood(s: float, point: float) -> void:
	var hr := 0.115 * s
	var hood := _node(head, Vector3(0, 0.02 * s, -0.035 * s))
	_part(hood, _cyl(0.0, hr * 1.38, hr * 2.6 + point, 20), cloth_mat, Vector3(0, hr * 0.55 + point * 0.5, -0.02 * s), Vector3(-0.28, 0, 0))
	_part(hood, _torus(hr * 1.0, hr * 1.28), cloth_mat, Vector3(0, -0.01 * s, 0.035 * s), Vector3(PI / 2 - 0.2, 0, 0))


func _cape(s: float, length: float, flare: float, mat: Material) -> void:
	var top := 0.34 * s
	_part(torso, _cyl(0.1 * s, flare, length, 20, false), mat, Vector3(0, top - length * 0.5, -0.045 * s), Vector3(0.1, 0, 0))


func _robe(s: float, hip_height: float, flare: float, mat: Material) -> void:
	_part(hips, _cyl(0.07 * s, flare, hip_height * 0.94, 24, false), mat, Vector3(0, -hip_height * 0.45, 0))


func _crown(radius: float, points: int, spike: float, mat: Material, y: float) -> Node3D:
	var c := _node(head, Vector3(0, y, 0))
	_part(c, _cyl(radius * 1.05, radius, 0.06, 24, false), mat)
	for i in points:
		var a := TAU * i / points
		_part(c, _cyl(0.0, radius * 0.28, spike, 6), mat, Vector3(sin(a) * radius, 0.03 + spike * 0.5, cos(a) * radius))
		if _is_white():
			_part(c, _sphere(radius * 0.13), glow_mat, Vector3(sin(a) * radius, 0.04 + spike, cos(a) * radius))
	return c


func _halo(radius: float, y: float) -> void:
	_part(head, _torus(radius * 0.88, radius), glow_mat, Vector3(0, y, -0.02), Vector3(-0.2, 0, 0))


func _cross(parent: Node3D, size: float, pos: Vector3, mat: Material) -> void:
	_part(parent, _box(Vector3(size * 0.24, size, size * 0.2)), mat, pos)
	_part(parent, _box(Vector3(size * 0.72, size * 0.24, size * 0.2)), mat, pos + Vector3(0, size * 0.16, 0))


func _build_pawn() -> void:
	var s := 0.95
	height = 1.12
	_humanoid(rig, s, 1.0, 0.42)
	if _is_white():
		# Helmet, spear and a round shield.
		var dome := SphereMesh.new()
		dome.radius = 0.135
		dome.height = 0.135
		dome.is_hemisphere = true
		_part(head, dome, metal_mat, Vector3(0, 0.03, 0))
		_part(head, _box(Vector3(0.024, 0.11, 0.03)), metal_mat, Vector3(0, 0.0, 0.125))
		_robe(s, 0.3, 0.17, cloth_mat)
		var g := _grip_right()
		_part(g, _cyl(0.017, 0.017, 1.05, 8), metal_mat, Vector3(0, 0.12, 0))
		_part(g, _cyl(0.0, 0.05, 0.17, 8), steel_mat, Vector3(0, 0.72, 0))
		var sg := _grip_left()
		_part(sg, _cyl(0.17, 0.17, 0.035, 28), cloth_mat, Vector3(0, 0, 0.06), Vector3(PI / 2, 0, 0))
		_part(sg, _torus(0.155, 0.185), metal_mat, Vector3(0, 0, 0.06), Vector3(PI / 2, 0, 0))
		_cross(sg, 0.22, Vector3(0, -0.02, 0.085), accent_mat)
	else:
		_hood(s, 0.04)
		_cape(s, 0.66, 0.26, cloth_mat)
		var g := _grip_right()
		_part(g, _cyl(0.02, 0.02, 0.11, 8), metal_mat)
		_part(g, _box(Vector3(0.12, 0.025, 0.03)), metal_mat, Vector3(0, 0.065, 0))
		_part(g, _cyl(0.0, 0.035, 0.32, 4), steel_mat, Vector3(0, 0.235, 0), Vector3.ZERO, Vector3(1, 1, 0.35))


func _build_rook() -> void:
	var s := 1.12
	height = 1.42
	_humanoid(rig, s, 1.7, 0.47)
	# A castle tower for a helmet, battlements and all.
	var tower := _node(head, Vector3(0, 0.02, 0))
	_part(tower, _cyl(0.17, 0.16, 0.24, 24, false), metal_mat, Vector3(0, 0.09, 0))
	_part(tower, _cyl(0.205, 0.175, 0.07, 24), metal_mat, Vector3(0, 0.245, 0))
	for i in 6:
		var a := TAU * i / 6
		_part(tower, _box(Vector3(0.09, 0.1, 0.055)), metal_mat, Vector3(sin(a) * 0.17, 0.33, cos(a) * 0.17), Vector3(0, a, 0))
	_part(tower, _box(Vector3(0.16, 0.03, 0.03)), glow_mat, Vector3(0, 0.03, 0.165))
	if _is_white():
		_robe(s, 0.36, 0.25, cloth_mat)
		var sg := _grip_left()
		_part(sg, _box(Vector3(0.34, 0.66, 0.045)), cloth_mat, Vector3(0, -0.1, 0.1))
		_part(sg, _box(Vector3(0.38, 0.05, 0.06)), metal_mat, Vector3(0, 0.25, 0.1))
		_part(sg, _box(Vector3(0.38, 0.05, 0.06)), metal_mat, Vector3(0, -0.45, 0.1))
		_cross(sg, 0.4, Vector3(0, -0.12, 0.135), accent_mat)
		var g := _grip_right()
		_part(g, _cyl(0.025, 0.025, 0.55, 8), metal_mat, Vector3(0, 0.15, 0))
		_part(g, _sphere(0.11), steel_mat, Vector3(0, 0.48, 0))
		for i in 8:
			var a := TAU * i / 8
			_part(g, _cyl(0.0, 0.03, 0.09, 6), metal_mat, Vector3(sin(a) * 0.135, 0.48, cos(a) * 0.135), Vector3(PI / 2, a, 0))
	else:
		_cape(s, 0.86, 0.38, cloth_mat)
		var g := _grip_right()
		_part(g, _cyl(0.025, 0.025, 0.95, 8), metal_mat, Vector3(0, 0.2, 0))
		for side in [-1.0, 1.0]:
			_part(g, _cyl(0.19, 0.19, 0.025, 3), steel_mat, Vector3(side * 0.14, 0.58, 0), Vector3(PI / 2, 0, side * PI / 2))
		_part(g, _sphere(0.055), glow_mat, Vector3(0, 0.58, 0))


func _build_bishop() -> void:
	var s := 1.1
	height = 1.55
	_humanoid(rig, s, 0.95, 0.53)
	if _is_white():
		# Mitre hat and a cross staff.
		var mitre := _node(head, Vector3(0, 0.07, 0))
		_part(mitre, _cyl(0.0, 0.145, 0.37, 24), cloth_mat, Vector3(0, 0.185, 0), Vector3.ZERO, Vector3(1, 1, 0.65))
		_part(mitre, _cyl(0.142, 0.135, 0.055, 24, false), metal_mat, Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1, 1, 0.68))
		_cross(mitre, 0.15, Vector3(0, 0.15, 0.085), metal_mat)
		_robe(s, 0.53, 0.29, cloth_mat)
		_cape(s, 0.8, 0.32, cloth_mat)
		_halo(0.19, 0.5)
		var g := _grip_right()
		_part(g, _cyl(0.02, 0.02, 1.3, 8), metal_mat, Vector3(0, 0.1, 0))
		_cross(g, 0.27, Vector3(0, 0.88, 0), glow_mat)
	else:
		_hood(s, 0.26)
		_robe(s, 0.53, 0.31, cloth_mat)
		_cape(s, 0.88, 0.37, cloth_mat)
		var g := _grip_right()
		_part(g, _cyl(0.022, 0.028, 1.28, 6), metal_mat, Vector3(0, 0.1, 0))
		_part(g, _torus(0.095, 0.125), metal_mat, Vector3(0, 0.86, 0), Vector3(PI / 2, 0, 0))
		_part(g, _sphere(0.082), glow_mat, Vector3(0, 0.86, 0))


func _build_queen() -> void:
	var s := 1.2
	height = 1.72
	_humanoid(rig, s, 0.88, 0.6)
	_robe(s, 0.6, 0.35, cloth_mat)
	_part(hips, _torus(0.075, 0.11), metal_mat, Vector3(0, 0.02, 0))
	if _is_white():
		_crown(0.13, 7, 0.14, metal_mat, 0.1)
		_halo(0.25, 0.42)
		# Angel wings, one fan of feathers per side.
		for side in [-1.0, 1.0]:
			var wing := _node(torso, Vector3(side * 0.07, 0.34, -0.09))
			wing.rotation.y = side * 0.45
			for i in 6:
				var feather := _node(wing, Vector3.ZERO)
				feather.rotation.z = -side * (0.45 + i * 0.3)
				var length := 0.62 - i * 0.065
				_part(feather, _capsule(0.052, length), cloth_mat, Vector3(0, length * 0.5, -i * 0.006), Vector3.ZERO, Vector3(1, 1, 0.28))
		var g := _grip_right()
		_part(g, _cyl(0.018, 0.018, 0.72, 8), metal_mat, Vector3(0, 0.15, 0))
		_part(g, _sphere(0.085), glow_mat, Vector3(0, 0.57, 0))
	else:
		_crown(0.135, 9, 0.25, metal_mat, 0.1)
		_part(head, _cyl(0.14, 0.27, 0.62, 20, false), cloth_mat, Vector3(0, -0.2, -0.085), Vector3(0.14, 0, 0))
		_cape(s, 1.02, 0.43, cloth_mat)
		var g := _grip_right()
		_part(g, _sphere(0.105), glow_mat, Vector3(0, 0.25, 0))
		_part(g, _torus(0.155, 0.175), accent_mat, Vector3(0, 0.25, 0), Vector3(0.5, 0, 0.3))
		_part(g, _torus(0.155, 0.175), accent_mat, Vector3(0, 0.25, 0), Vector3(-0.5, 0, -0.6))


func _build_king() -> void:
	var s := 1.32
	height = 1.95
	_humanoid(rig, s, 1.25, 0.66)
	if _is_white():
		var crown := _crown(0.155, 6, 0.13, metal_mat, 0.115)
		_cross(crown, 0.26, Vector3(0, 0.25, 0), glow_mat)
		_part(crown, _cyl(0.02, 0.14, 0.14, 16), accent_mat, Vector3(0, 0.07, 0))
		_halo(0.29, 0.58)
		_robe(s, 0.5, 0.29, cloth_mat)
		_cape(s, 1.12, 0.48, cloth_mat)
		_part(torso, _torus(0.1, 0.165), metal_mat, Vector3(0, 0.45, 0))
		var g := _grip_right()
		_part(g, _cyl(0.028, 0.028, 0.2, 8), metal_mat)
		_part(g, _sphere(0.045), glow_mat, Vector3(0, -0.13, 0))
		_part(g, _box(Vector3(0.32, 0.045, 0.05)), metal_mat, Vector3(0, 0.12, 0))
		_part(g, _box(Vector3(0.095, 0.86, 0.022)), steel_mat, Vector3(0, 0.57, 0))
		_part(g, _cyl(0.0, 0.067, 0.14, 4), steel_mat, Vector3(0, 1.07, 0), Vector3(0, PI / 4, 0), Vector3(1, 1, 0.25))
	else:
		_hood(s, 0.0)
		_crown(0.185, 8, 0.27, metal_mat, 0.13)
		_robe(s, 0.66, 0.34, cloth_mat)
		_cape(s, 1.28, 0.52, cloth_mat)
		# A reaper's scythe.
		var g := _grip_right()
		_part(g, _cyl(0.025, 0.03, 1.7, 6), metal_mat, Vector3(0, 0.22, 0))
		var blade := _node(g, Vector3(0, 1.03, 0))
		var pts := [Vector3(0, 0, 0), Vector3(0, 0.07, 0.17), Vector3(0, 0.04, 0.35), Vector3(0, -0.07, 0.5), Vector3(0, -0.24, 0.6)]
		for i in 4:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var seg := _part(blade, _box(Vector3(0.022, 0.12 - i * 0.026, a.distance_to(b) + 0.03)), steel_mat, (a + b) * 0.5)
			seg.rotation.x = -atan2(b.y - a.y, b.z - a.z)
		_part(blade, _sphere(0.055), glow_mat)


func _build_knight() -> void:
	height = 1.62
	mounted = true
	var horse := _node(rig, Vector3(0, 0, -0.03))
	var coat: Material = body_mat
	var barrel_y := 0.55
	_part(horse, _capsule(0.135, 0.68), coat, Vector3(0, barrel_y, 0), Vector3(PI / 2, 0, 0))
	for z in [0.22, -0.22]:
		for x in [0.095, -0.095]:
			var leg := _node(horse, Vector3(x, barrel_y - 0.03, z))
			_part(leg, _capsule(0.043, 0.54), coat, Vector3(0, -0.25, 0))
			_part(leg, _cyl(0.05, 0.062, 0.065, 10), metal_mat, Vector3(0, -0.49, 0))
			horse_legs.append(leg)
	var neck := _node(horse, Vector3(0, barrel_y + 0.06, 0.3))
	neck.rotation.x = 0.55
	_part(neck, _capsule(0.085, 0.48), coat, Vector3(0, 0.19, 0))
	var hhead := _node(neck, Vector3(0, 0.4, 0.02))
	hhead.rotation.x = 1.45
	_part(hhead, _capsule(0.082, 0.34), coat, Vector3(0, 0.1, 0))
	for x in [-1.0, 1.0]:
		_part(hhead, _sphere(0.025), glow_mat, Vector3(x * 0.072, 0.07, 0.03))
		_part(hhead, _cyl(0.0, 0.035, 0.11, 6), coat, Vector3(x * 0.05, -0.03, -0.09), Vector3(-1.3, 0, 0))
	for i in 6:
		_part(neck, _cyl(0.0, 0.045, 0.14, 6), cloth_mat if not _is_white() else metal_mat, Vector3(0, 0.02 + i * 0.07, -0.11), Vector3(-1.1, 0, 0))
	var tail := _node(horse, Vector3(0, barrel_y + 0.06, -0.33))
	tail.rotation.x = 0.55
	_part(tail, _cyl(0.035, 0.085, 0.42, 10), cloth_mat if not _is_white() else metal_mat, Vector3(0, -0.2, 0))
	# Saddle blanket.
	_part(horse, _cyl(0.158, 0.158, 0.33, 20, false), cloth_mat if not _is_white() else accent_mat, Vector3(0, barrel_y, -0.02), Vector3(PI / 2, 0, 0))

	var s := 0.9
	_humanoid(horse, s, 1.0, barrel_y + 0.16)
	# Sit the rider down: thighs out over the saddle, shins hanging.
	hip_l.rotation = Vector3(-1.05, 0, 0.75)
	hip_r.rotation = Vector3(-1.05, 0, -0.75)
	knee_l.rotation = Vector3(1.15, 0, -0.55)
	knee_r.rotation = Vector3(1.15, 0, 0.55)
	elbow_l.rotation.x = -1.2
	if _is_white():
		var dome := SphereMesh.new()
		dome.radius = 0.128
		dome.height = 0.128
		dome.is_hemisphere = true
		_part(head, dome, metal_mat, Vector3(0, 0.025, 0))
		_part(head, _cyl(0.0, 0.055, 0.3, 8), accent_mat, Vector3(0, 0.26, -0.07), Vector3(-0.7, 0, 0))
		_cape(s, 0.55, 0.26, cloth_mat)
		var g := _grip_right()
		g.rotation.x = PI / 2 + 0.35
		_part(g, _cyl(0.018, 0.03, 1.25, 8), metal_mat, Vector3(0, 0.3, 0))
		_part(g, _cyl(0.0, 0.05, 0.19, 8), steel_mat, Vector3(0, 1.01, 0))
		_part(g, _box(Vector3(0.012, 0.15, 0.26)), accent_mat, Vector3(0, 0.82, -0.14))
	else:
		_hood(s, 0.12)
		_cape(s, 0.66, 0.34, cloth_mat)
		var g := _grip_right()
		g.rotation.x = PI / 2 + 0.3
		_part(g, _cyl(0.022, 0.022, 0.14, 8), metal_mat)
		_part(g, _box(Vector3(0.2, 0.03, 0.04)), metal_mat, Vector3(0, 0.085, 0))
		_part(g, _box(Vector3(0.06, 0.66, 0.018)), steel_mat, Vector3(0, 0.43, 0))
		_part(g, _cyl(0.0, 0.043, 0.12, 4), glow_mat, Vector3(0, 0.82, 0), Vector3(0, PI / 4, 0), Vector3(1, 1, 0.3))


func _process(delta: float) -> void:
	if rest.is_empty():
		return
	_t += delta
	_walk_blend = move_toward(_walk_blend, 1.0 if walking else 0.0, delta * 6.0)
	var w := _walk_blend
	var step := sin(_t * 10.0) * w
	var breathe := sin(_t * 1.8)

	torso.scale.y = 1.0 + breathe * 0.012
	head.rotation.y = sin(_t * 0.55) * 0.18 * (1.0 - w)

	var sr: Vector3 = rest[shoulder_r]
	var sl: Vector3 = rest[shoulder_l]
	sr.x += attack_offset
	if cheering:
		var pump := 0.5 + 0.5 * sin(_t * 6.0)
		sr.x += -1.6 - pump * 0.7
		sl.x += -2.2 - pump * 0.5
	if mounted:
		for i in horse_legs.size():
			var phase := 0.0 if i == 0 or i == 3 else PI
			horse_legs[i].rotation.x = sin(_t * 11.0 + phase) * 0.65 * w
		rig.position.y = 0.05 + absf(sin(_t * 11.0)) * 0.07 * w
	else:
		hip_l.rotation.x = rest[hip_l].x + step * 0.55
		hip_r.rotation.x = rest[hip_r].x - step * 0.55
		knee_l.rotation.x = rest[knee_l].x + maxf(0.0, -step) * 0.8
		knee_r.rotation.x = rest[knee_r].x + maxf(0.0, step) * 0.8
		rig.position.y = 0.05 + absf(cos(_t * 10.0)) * 0.035 * w
		sl.x -= step * 0.4
		sr.x += step * 0.15
	shoulder_l.rotation = sl
	shoulder_r.rotation = sr


## Raise the weapon and bring it down. Returns the tween so the caller can wait for it.
func swing() -> Tween:
	var tw := create_tween()
	if mounted:
		tw.tween_property(rig, "rotation:x", -0.55, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "attack_offset", -2.0, 0.38)
		tw.tween_property(rig, "rotation:x", 0.12, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(self, "attack_offset", -0.3, 0.16)
	else:
		tw.tween_property(self, "attack_offset", -2.4, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(rig, "rotation:x", -0.22, 0.38)
		tw.tween_property(self, "attack_offset", -0.35, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(rig, "rotation:x", 0.3, 0.14)
	return tw


func recover() -> Tween:
	var tw := create_tween()
	tw.tween_property(self, "attack_offset", 0.0, 0.3)
	tw.parallel().tween_property(rig, "rotation:x", 0.0, 0.3)
	return tw


## How far along a ray this piece is hit, or INF if the ray misses it completely.
func ray_distance(from: Vector3, dir: Vector3) -> float:
	var best := INF
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not mi.has_meta("tri"):
			mi.set_meta("tri", mi.mesh.generate_triangle_mesh())
		var inv := mi.global_transform.affine_inverse()
		var hit: Dictionary = (mi.get_meta("tri") as TriangleMesh).intersect_ray(inv * from, (inv.basis * dir).normalized())
		if not hit.is_empty():
			best = minf(best, from.distance_to(mi.global_transform * (hit.position as Vector3)))
	return best


# ---- tiny helpers for making shapes ----

static func _node(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


static func _part(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = 20
	m.rings = 10
	return m


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 14
	m.rings = 4
	return m


static func _cyl(top: float, bottom: float, h: float, sides: int, caps := true) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = sides
	m.rings = 1
	m.cap_top = caps
	m.cap_bottom = caps
	return m


static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _torus(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 32
	m.ring_segments = 10
	return m
