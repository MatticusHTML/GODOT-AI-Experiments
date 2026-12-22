class_name ShotFX
extends RefCounted
## The reworked blasters: slim shots with a white-hot core and a colored glow, a short muzzle flash that lights the hull,
## a little recoil, and real hits (sparks, a hairline shockwave, the enemy blinking white).
## A weapon uses this when its entry in weapons.gd has a "look"; the rest keep their simple mesh shots.
## So far: Zuzu ("plasma"), Byte ("bit"), Redline ("lance") and Typo ("undo"). To give another ship one, add its look here.
##
## LOOK keys:  glow                       the shot's color, deeper than on the squad screen because brightness washes it out
##             bolt, flash, hit, sparks   settings for blaster_bolt / _flash / _sparks.gdshader (see the comments there)
##             flash_secs, hit_secs       how long the muzzle flash and the hit last
##             count                      sparks per hit
##             light                      brightness of the flash on your own hull
##             kick                       how far the ship jolts back per shot

const LOOK := {
	"plasma": {
		"glow": Color(1.0, 0.5, 0.02),
		"bolt": {"kind": 2, "energy": 1.15, "radius": 0.44, "core": 0.17, "len": 2.6, "taper": 0.45, "fade": 1.3, "cover": 1.8, "min_px": 5.0},
		"flash": {"kind": 2, "energy": 2.0, "radius": 0.6},
		"hit": {"kind": 2, "energy": 2.0, "radius": 2.0},
		"sparks": {"kind": 2, "energy": 2.6, "speed": 13.0, "drag": 5.0, "fall": 10.0, "life": 0.5, "size": 0.15, "stretch": 0.035, "cone": 1.1},
		"flash_secs": 0.07, "hit_secs": 0.26, "count": 18, "light": 1.6, "kick": 0.05},
	"bit": {
		"glow": Color(1.0, 0.68, 0.04),
		"bolt": {"kind": 1, "energy": 1.5, "radius": 0.3, "core": 0.25, "len": 5.0, "taper": 0.8, "fade": 0.9, "cover": 0.9, "min_px": 3.5},
		"flash": {"kind": 1, "energy": 1.8, "radius": 0.6},
		"hit": {"kind": 1, "energy": 1.8, "radius": 1.8},
		"sparks": {"kind": 1, "energy": 2.4, "speed": 15.0, "drag": 6.0, "fall": 3.0, "life": 0.4, "size": 0.15, "stretch": 0.0, "cone": 1.2},
		"flash_secs": 0.05, "hit_secs": 0.2, "count": 16, "light": 1.4, "kick": 0.04},
	"lance": {
		"glow": Color(1.0, 0.03, 0.09),
		"bolt": {"kind": 0, "energy": 2.2, "radius": 0.3, "core": 0.14, "len": 15.0, "taper": 0.3, "fade": 1.0, "cover": 1.4, "min_px": 4.0},
		"flash": {"kind": 0, "energy": 2.4, "radius": 1.0},
		"hit": {"kind": 0, "energy": 2.4, "radius": 2.0},
		"sparks": {"kind": 0, "energy": 4.0, "speed": 30.0, "drag": 5.0, "fall": 12.0, "life": 0.42, "size": 0.09, "stretch": 0.035, "cone": 0.8},
		"flash_secs": 0.08, "hit_secs": 0.24, "count": 26, "light": 2.6, "kick": 0.16},
	"undo": {
		"glow": Color(0.05, 0.42, 1.0),
		"bolt": {"kind": 3, "energy": 1.9, "radius": 0.42, "core": 0.13, "len": 5.5, "taper": 0.5, "fade": 1.1, "cover": 1.3, "min_px": 4.5},
		"flash": {"kind": 3, "energy": 2.0, "radius": 0.7},
		"hit": {"kind": 3, "energy": 2.2, "radius": 2.3},
		"sparks": {"kind": 0, "energy": 2.4, "speed": 9.0, "drag": 6.0, "fall": 0.0, "life": 0.45, "size": 0.08, "stretch": 0.03, "cone": 1.4},
		"flash_secs": 0.09, "hit_secs": 0.34, "count": 12, "light": 1.8, "kick": 0.05},
}

const BLINK_GAP := 0.2        # an enemy blinks white at most this often, so a fast stream does not turn it solid white

static var _mats: Dictionary = {}
static var _cards: Dictionary = {}
static var _blink: StandardMaterial3D


static func look(w: Dictionary) -> Dictionary:
	return LOOK[w.look]


static func _mat(w: Dictionary, part: String) -> ShaderMaterial:
	var key := "%s_%s" % [w.look, part]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/blaster_%s.gdshader" % ("flash" if part == "hit" else part))
	var set_up: Dictionary = look(w)[part]
	for k in set_up:
		m.set_shader_parameter(k, set_up[k])
	if part == "sparks":
		m.set_shader_parameter("hot_color", w.c2.lerp(Color.WHITE, 0.4))
		m.set_shader_parameter("cool_color", look(w).glow)
		m.set_shader_parameter("alt_color", w.c2 if w.look == "plasma" else look(w).glow)
	else:
		m.set_shader_parameter("core_color", Color.WHITE.lerp(w.c1, 0.15))
		m.set_shader_parameter("glow_color", look(w).glow)
		m.set_shader_parameter("rim_color", w.c2)
	if part == "hit":
		m.set_shader_parameter("hit", true)
	_mats[key] = m
	return m


## A mesh of n flat cards. The shaders put the corners where they belong (UV2.x tells a card its number).
static func _card_mesh(n: int) -> ArrayMesh:
	if _cards.has(n):
		return _cards[n]
	var verts := PackedVector3Array()
	var ids := PackedVector2Array()
	for i in n:
		for c in [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(-1, 0, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)]:
			verts.append(c)
			ids.append(Vector2(i, 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV2] = ids
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cards[n] = m
	return m


static func _card(w: Dictionary, part: String, n: int, reach: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _card_mesh(n)
	mi.material_override = _mat(w, part)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -reach, Vector3.ONE * reach * 2.0)     # the shader moves the corners, so say how far
	mi.set_instance_shader_parameter("seed", randf())
	return mi


## The model of one shot. It points down -Z, with its tip a little ahead of the root.
static func build_shot(w: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.add_child(_card(w, "bolt", 1, float(look(w).bolt.len) + 1.0))
	return root


## A new shot's tail only reaches back as far as the shot has flown, so it does not stick out behind the ship.
static func grow_tail(l: Dictionary) -> void:
	if l.get("tail", 0.0) >= 1.0:
		return
	l.tail = minf(1.0, l.t * l.spd / (float(look(l.w).bolt.len) * l.size))
	l.node.get_child(0).set_instance_shader_parameter("grown", l.tail)


# ---------------------------------------------------------------- at the muzzle

static func build_flash(w: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "MuzzleFlash"
	root.position = Vector3(0, 0, -0.12)
	root.add_child(_card(w, "flash", 1, 2.0))
	return root


## Restarts a muzzle flash. f is the gun's {node, t} entry.
static func fire_flash(w: Dictionary, f: Dictionary) -> void:
	f.t = look(w).flash_secs
	f.node.visible = true
	var card: MeshInstance3D = f.node.get_child(0)
	card.set_instance_shader_parameter("seed", randf())
	card.set_instance_shader_parameter("age", 0.0)


static func step_flash(w: Dictionary, f: Dictionary, delta: float) -> void:
	f.t -= delta
	f.node.visible = f.t > 0.0
	f.node.get_child(0).set_instance_shader_parameter("age", clampf(1.0 - f.t / float(look(w).flash_secs), 0.0, 1.0))


## The light a shot throws on the hull of your own ship. Starts dark; the gun turns it up on every shot.
static func build_light(w: Dictionary) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "MuzzleLight"
	l.light_color = w.c1
	l.omni_range = 3.5
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.visible = false
	return l


# ---------------------------------------------------------------- where it lands

## Everything you see when a shot lands. dir is the way the shot was flying.
static func impact(world: Node, w: Dictionary, at: Vector3, dir: Vector3, size: float, enemy: Node3D) -> void:
	var lk := look(w)
	var root := Node3D.new()
	world.add_child(root)
	root.global_position = at
	# the sparks spray along the node's +Z: back toward the shooter
	root.look_at(at + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	root.scale = Vector3.ONE * size
	var flash := _card(w, "hit", 1, 4.0)
	var sparks := _card(w, "sparks", int(lk.count), 8.0)
	root.add_child(flash)
	root.add_child(sparks)
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(a: float): flash.set_instance_shader_parameter("age", a), 0.0, 1.0, float(lk.hit_secs))
	var secs: float = lk.sparks.life
	tw.tween_method(func(a: float): sparks.set_instance_shader_parameter("age", a), 0.0, secs, secs)
	tw.chain().tween_callback(root.queue_free)
	blink(enemy)


## The enemy blinks white for a moment.
static func blink(enemy: Node3D) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var now := float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	if now - float(enemy.get_meta("blink_at", -1.0)) < BLINK_GAP:
		return
	enemy.set_meta("blink_at", now)
	if _blink == null:
		_blink = StandardMaterial3D.new()
		_blink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blink.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_blink.albedo_color = Color(1, 1, 1, 0.1)
	if not enemy.has_meta("blink_parts"):
		enemy.set_meta("blink_parts", _solid_parts(enemy))
	var parts: Array = enemy.get_meta("blink_parts")
	for mi in parts:
		if is_instance_valid(mi):
			mi.material_overlay = _blink
	var tw := enemy.create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(func():
		for mi in parts:
			if is_instance_valid(mi):
				mi.material_overlay = null)


static func _solid_parts(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D and not n.name.begins_with("FX_"):
		out.append(n)
	for c in n.get_children():
		out.append_array(_solid_parts(c))
	return out
