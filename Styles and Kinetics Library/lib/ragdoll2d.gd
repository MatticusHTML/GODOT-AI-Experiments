class_name Ragdoll2D
extends Node2D
## A floppy 2D ragdoll made of 11 RigidBody2D parts held together by PinJoint2D joints with angle limits
## (elbows and knees only bend the right way). Cartoon look is drawn by code, no art files.
##
## REUSE: copy this file. Then:
##   var rd := Ragdoll2D.spawn(self, Vector2(400, 100))       # add one to any node
##   rd.hit.connect(func(strength, pos, part): ...)           # called on big impacts: shake the camera here
##   rd.torso  /  rd.head  /  rd.parts                        # the bodies, push them with apply_impulse
##   rd.total_mass                                            # handy when you drag one with a spring force
## The ragdoll sits at the world origin of its parent; the parts carry the real positions.
## Collision: parts are on layer 2 and see layers 1 (world) and 2 (everything else that moves).

signal hit(strength: float, pos: Vector2, part: RigidBody2D)

const SKINS := ["#ffd9a8", "#f2b98c", "#c98d62", "#8a5a3c", "#ffe9c4"]
const SHIRTS := ["#ff5d8f", "#38e8ff", "#ffd23f", "#7dff9b", "#b57bff", "#ff8a3d", "#ffffff"]
const PANTS := ["#3a3f9e", "#2b2f45", "#7a3b5c", "#2f6f6a", "#5a4a2e"]

var parts := {}
var head: Part
var torso: Part
var total_mass := 0.0
var shirt := Color("#ff5d8f")
var pants := Color("#3a3f9e")
var skin := Color("#ffd9a8")
var hair_kind := 0
var hit_threshold := 380.0
var dizzy := 0.0           # seconds of X-eyes after a hard hit
var grabbed := false       # set by whatever is dragging it (face goes "oh no")
var scale_factor := 1.0
var _origin := Vector2.ZERO
var _rot := 0.0
var _limits: Array = []
var limit_freq := 52.0     # how hard the joint limits push back (rad/s of the spring)
var joint_friction := 7.0  # how floppy the joints are (higher = stiffer limbs)

## Create a ragdoll with its feet-first standing pose centered at pos (hip position).
static func spawn(parent: Node, pos: Vector2, s := 1.0, shirt_col := Color(0, 0, 0, 0), rot := 0.0) -> Ragdoll2D:
	var rd := Ragdoll2D.new()
	rd.scale_factor = s
	rd.skin = Color(SKINS[randi() % SKINS.size()])
	rd.shirt = shirt_col if shirt_col.a > 0.0 else Color(SHIRTS[randi() % SHIRTS.size()])
	rd.pants = Color(PANTS[randi() % PANTS.size()])
	rd.hair_kind = randi() % 4
	rd._origin = pos
	rd._rot = rot
	parent.add_child(rd)
	rd._build()
	return rd

func _p(v: Vector2) -> Vector2:
	return _origin + (v * scale_factor).rotated(_rot)

func _build() -> void:
	var s := scale_factor
	# --- limbs and body, in drawing order (back arm, back leg, torso, front leg, front arm, head)
	var arm_back_u := _limb("arm_b_u", Vector2(0, -40), Vector2(-0.16, 1.0), 24, 5.0, skin.darkened(0.12), 0.6, "limb")
	var arm_back_l := _limb("arm_b_l", Vector2(0, -40) + Vector2(-0.16, 1.0).normalized() * 24, Vector2(-0.1, 1.0), 22, 4.5, skin.darkened(0.12), 0.45, "limb")
	var leg_back_u := _limb("leg_b_u", Vector2(0, 0), Vector2(-0.14, 1.0), 28, 6.5, pants.darkened(0.2), 1.2, "limb")
	var leg_back_l := _limb("leg_b_l", Vector2(0, 0) + Vector2(-0.14, 1.0).normalized() * 28, Vector2(-0.08, 1.0), 26, 5.5, pants.darkened(0.2), 1.0, "foot")
	torso = _limb("torso", Vector2(0, -46), Vector2(0, 1.0), 44, 11.0, shirt, 3.0, "torso")
	var leg_front_u := _limb("leg_f_u", Vector2(0, 0), Vector2(0.14, 1.0), 28, 6.5, pants, 1.2, "limb")
	var leg_front_l := _limb("leg_f_l", Vector2(0, 0) + Vector2(0.14, 1.0).normalized() * 28, Vector2(0.08, 1.0), 26, 5.5, pants, 1.0, "foot")
	var arm_front_u := _limb("arm_f_u", Vector2(0, -40), Vector2(0.16, 1.0), 24, 5.0, skin, 0.6, "limb")
	var arm_front_l := _limb("arm_f_l", Vector2(0, -40) + Vector2(0.16, 1.0).normalized() * 24, Vector2(0.1, 1.0), 22, 4.5, skin, 0.45, "hand")
	head = _limb("head", Vector2(0, -60), Vector2(0, 1.0), 0, 14.0, skin, 1.0, "head")
	# the head sits above the neck joint, centered a bit above it
	head.position = _p(Vector2(0, -60))
	head.rotation = _rot
	# --- exceptions so a ragdoll never fights itself
	var list: Array = parts.values()
	for i in list.size():
		for j in range(i + 1, list.size()):
			(list[i] as Part).add_collision_exception_with(list[j])
	# --- joints (position = world point where two parts meet)
	_joint(torso, head, _p(Vector2(0, -46)), -0.7, 0.7)
	_joint(torso, arm_back_u, _p(Vector2(0, -40)), -3.0, 3.0)
	_joint(arm_back_u, arm_back_l, _p(Vector2(0, -40) + Vector2(-0.16, 1.0).normalized() * 24), -2.5, 0.05)
	_joint(torso, arm_front_u, _p(Vector2(0, -40)), -3.0, 3.0)
	_joint(arm_front_u, arm_front_l, _p(Vector2(0, -40) + Vector2(0.16, 1.0).normalized() * 24), -2.5, 0.05)
	_joint(torso, leg_back_u, _p(Vector2(0, 0)), -1.7, 1.7)
	_joint(leg_back_u, leg_back_l, _p(Vector2(-0.14, 1.0).normalized() * 28), -0.05, 2.4)
	_joint(torso, leg_front_u, _p(Vector2(0, 0)), -1.7, 1.7)
	_joint(leg_front_u, leg_front_l, _p(Vector2(0.14, 1.0).normalized() * 28), -0.05, 2.4)
	for p in parts.values():
		total_mass += (p as Part).mass

## One body part: a capsule running from `from` along `dir` for `length` (in ragdoll-local units).
func _limb(pname: String, from: Vector2, dir: Vector2, length: float, radius: float, col: Color, mass_value: float, kind: String) -> Part:
	var s := scale_factor
	var p := Part.new()
	p.rd = self
	p.name = pname
	p.kind = kind
	p.col = col
	p.radius = radius * s
	p.length = length * s
	p.mass = mass_value * s * s
	p.collision_layer = 2
	p.collision_mask = 3
	p.linear_damp = 0.12
	p.angular_damp = 1.4
	p.contact_monitor = true
	p.max_contacts_reported = 3
	p.can_sleep = true
	var mat := PhysicsMaterial.new()
	mat.friction = 0.9
	mat.bounce = 0.12
	p.physics_material_override = mat
	var cs := CollisionShape2D.new()
	if kind == "head":
		var c := CircleShape2D.new()
		c.radius = radius * s
		cs.shape = c
		p.position = _p(from)
	else:
		var d := dir.normalized()
		var a := _p(from)
		var b := _p(from + d * length)
		var c := CapsuleShape2D.new()
		c.radius = radius * s
		c.height = maxf(length * s + radius * s, radius * s * 2.0 + 1.0)
		cs.shape = c
		p.position = (a + b) * 0.5
		p.rotation = (b - a).angle() - PI * 0.5
	p.add_child(cs)
	add_child(p)
	parts[pname] = p
	return p

func _joint(a: Part, b: Part, world_pos: Vector2, lo: float, hi: float) -> void:
	var j := PinJoint2D.new()
	j.position = world_pos
	j.softness = 0.0
	j.bias = 0.2
	j.disable_collision = true
	add_child(j)
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
	# NOTE: PinJoint2D's own angular limit does not work between two moving bodies (it only works against a
	# static body), so the limits are springs we apply ourselves in _physics_process.
	_limits.append([a, b, lo, hi])

func _on_hit(part: Part, strength: float, pos: Vector2) -> void:
	if strength > 950.0:
		dizzy = 1.6
	hit.emit(strength, pos, part)

func _process(delta: float) -> void:
	dizzy = maxf(0.0, dizzy - delta)

func _physics_process(_delta: float) -> void:
	for L in _limits:
		var a: Part = L[0]
		var b: Part = L[1]
		var rel := wrapf(b.rotation - a.rotation, -PI, PI)
		var rw := b.angular_velocity - a.angular_velocity
		var ie := a.inertia_eff * b.inertia_eff / (a.inertia_eff + b.inertia_eff)
		var excess := 0.0
		if rel > L[3]:
			excess = rel - L[3]
		elif rel < L[2]:
			excess = rel - L[2]
		var tq := -ie * joint_friction * rw
		if excess != 0.0:
			tq += -ie * limit_freq * limit_freq * excess - ie * 1.4 * limit_freq * rw
		if absf(tq) > 0.001:
			b.apply_torque(tq)
			a.apply_torque(-tq)

## Push the whole ragdoll (every part gets the same velocity change).
func fling(velocity: Vector2) -> void:
	for p in parts.values():
		(p as RigidBody2D).linear_velocity += velocity

func alive_bounds_ok(rect: Rect2) -> bool:
	return rect.has_point(torso.global_position)

# -------------------------------------------------------------------------------------------------
class Part extends RigidBody2D:
	var rd: Ragdoll2D
	var kind := "limb"
	var col := Color.WHITE
	var radius := 6.0
	var length := 20.0
	var _pv := Vector2.ZERO
	var _cool := 0.0
	var inertia_eff := 1.0

	func _ready() -> void:
		inertia_eff = maxf(0.5, mass * (length * length / 12.0 + radius * radius * 0.5))

	func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
		var v := state.linear_velocity
		var dv := (v - _pv).length()
		_pv = v
		_cool = maxf(0.0, _cool - state.step)
		if _cool <= 0.0 and dv > rd.hit_threshold and state.get_contact_count() > 0:
			_cool = 0.15
			rd._on_hit.call_deferred(self, dv, state.get_contact_collider_position(0))

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var outline := Color("#25103d")
		if kind == "head":
			_draw_head(outline)
			return
		var a := Vector2(0, -length * 0.5)
		var b := Vector2(0, length * 0.5)
		if kind == "torso":
			# torso is a fat rounded body, with a belt
			draw_line(a, b, outline, radius * 2.0 + 5.0)
			draw_circle(a, radius + 2.5, outline)
			draw_circle(b, radius + 2.5, outline)
			draw_line(a, b, col, radius * 2.0)
			draw_circle(a, radius, col)
			draw_circle(b, radius, col)
			draw_line(b + Vector2(-radius, -radius * 0.3), b + Vector2(radius, -radius * 0.3), col.darkened(0.35), 3.0)
			return
		draw_line(a, b, outline, radius * 2.0 + 5.0)
		draw_circle(a, radius + 2.5, outline)
		draw_circle(b, radius + 2.5, outline)
		draw_line(a, b, col, radius * 2.0)
		draw_circle(a, radius, col)
		draw_circle(b, radius, col)
		if kind == "foot":
			draw_circle(b + Vector2(radius * 0.5, 0), radius * 0.85, Color("#f4f4ff"))
		elif kind == "hand":
			draw_circle(b, radius * 1.15, rd.skin)

	func _draw_head(outline: Color) -> void:
		var r := radius
		draw_circle(Vector2.ZERO, r + 2.5, outline)
		# hair first (behind the face)
		match rd.hair_kind:
			1: # spikes
				for i in 5:
					var ang := -PI * 0.5 + (i - 2) * 0.42
					var base := Vector2(cos(ang), sin(ang)) * r
					var tip := Vector2(cos(ang), sin(ang)) * (r + 9.0)
					draw_line(base, tip, outline, 7.5)
					draw_line(base, tip, Color("#2a1448").lightened(0.2), 4.5)
			2: # cap
				draw_arc(Vector2.ZERO, r + 1.0, PI * 1.05, PI * 1.95, 14, rd.shirt.darkened(0.3), 6.0)
		draw_circle(Vector2.ZERO, r, rd.skin)
		if rd.hair_kind == 3: # mohawk
			draw_line(Vector2(0, -r), Vector2(0, -r - 8.0), outline, 8.0)
			draw_line(Vector2(0, -r), Vector2(0, -r - 8.0), rd.shirt, 5.0)
		var look := get_local_mouse_position()
		var off := look.normalized() * r * 0.13
		var ey := -r * 0.12
		var ex := r * 0.4
		if rd.dizzy > 0.0:
			for sx in [-1.0, 1.0]:
				var c := Vector2(sx * ex, ey)
				draw_line(c + Vector2(-3.5, -3.5), c + Vector2(3.5, 3.5), outline, 2.4)
				draw_line(c + Vector2(3.5, -3.5), c + Vector2(-3.5, 3.5), outline, 2.4)
			draw_circle(Vector2(0, r * 0.45), 3.2, outline)
		else:
			var wide := 1.25 if rd.grabbed else 1.0
			for sx in [-1.0, 1.0]:
				var c := Vector2(sx * ex, ey)
				draw_circle(c, r * 0.28 * wide, Color.WHITE)
				draw_circle(c + off, r * 0.14 * wide, outline)
			if rd.grabbed:
				draw_circle(Vector2(0, r * 0.45), 3.0, outline)
			else:
				draw_arc(Vector2(0, r * 0.15), r * 0.38, 0.35, PI - 0.35, 10, outline, 2.0)
