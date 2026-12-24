class_name ShipDamage
extends Node
## Battle damage on the hero ships (Zuzu, Byte, Redline and Typo). Four looks, by how much health is left:
##   100 to 75  the normal ship        50 to 25  torn open: holes, sparks, smoke, loose cables
##    75 to 50  scuffed and scorched   25 to 0   barely flying: parts missing, fire, sputtering engines
## The pieces that change come from assets/ships3d/damage/<id>_dmg1..3.glb (made by tools/blender/damage/damage_ships.py):
##   a mesh with the name of a part of the ship replaces that part     DMG_*   extra parts (innards, torn rims, cables)
##   DMG_At_<part>_*  extra parts that hang on a moving part           Smoke_*, Spark_*, Fire_*  where the effects go
## It can go both ways: heal the ship and the older look comes back.

const SHIPS := ["zuzu", "pixel", "rhys", "typo"]
const DIR := "res://assets/ships3d/damage/"
const SPUTTER := [0.0, 0.08, 0.3, 0.6]                  # how badly the engine flames cut out
const LOST := {"zuzu": {3: ["Tail3_Seg4"]}, "typo": {3: ["FX_Flame_L", "Engine_Glow_L"]}}              # parts that are shot off (with everything hanging on them)
const FACE := [Color(0.3, 1.0, 0.45), Color(0.55, 1.0, 0.35), Color(1.0, 0.72, 0.15), Color(1.0, 0.25, 0.15)]
## Where Zuzu's bowl leaks (directions from the middle of the bowl; the cracks are in fishbowl_glass.gdshader).
const LEAKS := {2: [Vector3(-0.62, 0.45, 0.45)], 3: [Vector3(0.12, 0.25, 0.96), Vector3(-0.62, 0.45, 0.45)]}

var pilot := ""
var stage := 0
var model: Node3D
var fx: Node                                             # the ship's ShipFX
var looks: Array = [null, null, null, null]              # PackedScenes, loaded up front so nothing hitches mid-fight
var kept: Dictionary = {}                                # part name -> {node, mesh, over}
var paint_name := ""
var extras: Array[Node] = []
var sparks: Array[CPUParticles3D] = []
var spark_t := 0.6


## Get a ship ready to show damage. Returns null for ships that have no damaged versions.
static func attach(ship: Node3D, id: String) -> ShipDamage:
	var sfx := ship.get_node_or_null("ShipFX")
	if sfx == null or not SHIPS.has(id) or not ResourceLoader.exists(DIR + id + "_dmg1.glb"):
		return null
	var d := ShipDamage.new()
	d.name = "ShipDamage"
	d.pilot = id
	d.fx = sfx
	for c in ship.get_children():
		if c is Node3D:
			d.model = c
			break
	var look := id                                       # the damaged looks that belong to the model in use (--ab=PLAIN has its own)
	if ShipBuilder.ab_variant() != "" and ResourceLoader.exists("%s%s_%s_dmg1.glb" % [DIR, id, ShipBuilder.ab_variant()]):
		look = "%s_%s" % [id, ShipBuilder.ab_variant()]
	for n in [1, 2, 3]:
		d.looks[n] = load("%s%s_dmg%d.glb" % [DIR, look, n])
	ship.add_child(d)
	d._remember(d.model)
	return d


static func stage_of(health: float) -> int:
	if health > 0.75:
		return 0
	if health > 0.5:
		return 1
	return 2 if health > 0.25 else 3


## Show the look for this much health (0 to 1). Cheap to call every frame. loud = a small blast when it gets worse.
func set_health(health: float, loud := true) -> void:
	var want := stage_of(health)
	if want != stage:
		var worse := want > stage
		_show(want)
		if worse and loud:
			_blast()


func _remember(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c.mesh:
			var over := []
			for s in c.get_surface_override_material_count():
				over.append(c.get_surface_override_material(s))
			kept[str(c.name)] = {"node": c, "mesh": c.mesh, "over": over}
			var m: Material = c.mesh.surface_get_material(0)
			if paint_name == "" and m and m.resource_name.to_lower().ends_with("_paint"):
				paint_name = m.resource_name
		_remember(c)


func _show(n: int) -> void:
	stage = n
	for e in extras:
		e.queue_free()
	extras.clear()
	sparks.clear()
	for k in kept:
		var node: MeshInstance3D = kept[k].node
		node.mesh = kept[k].mesh
		for s in kept[k].over.size():
			node.set_surface_override_material(s, kept[k].over[s])
	for st in LOST.get(pilot, {}):
		for part in LOST[pilot][st]:
			var p := model.find_child(part, true, false) as Node3D
			if p:
				p.visible = n < st
	fx.sputter = SPUTTER[n]
	if fx.face_mat:
		fx.face_mat.set_shader_parameter("hurt", float(n))
		fx.face_mat.set_shader_parameter("col", FACE[n])
	if fx.bowl_mat:
		fx.bowl_mat.set_shader_parameter("cracks", float(n))
	if n == 0:
		return
	var scene: Node3D = looks[n].instantiate()
	var found: Array[Node3D] = []
	_list(scene, found)
	var paint: Material
	for d in found:
		var nm := str(d.name)
		if d is MeshInstance3D and kept.has(nm):
			var live: MeshInstance3D = kept[nm].node
			live.mesh = d.mesh
			for s in mini(kept[nm].over.size(), d.mesh.get_surface_count()):
				live.set_surface_override_material(s, kept[nm].over[s])       # flames and glows keep their game materials
			var m: Material = d.mesh.surface_get_material(0)
			if m and m.resource_name.ends_with("_Damaged"):
				paint = m
		elif d is MeshInstance3D:
			_add_part(scene, d, nm)
	if paint:                                             # parts that kept their shape still get the burnt paint
		for k in kept:
			var node: MeshInstance3D = kept[k].node
			for s in node.mesh.get_surface_count():
				var m := node.mesh.surface_get_material(s)
				if m and m.resource_name == paint_name:
					node.set_surface_override_material(s, paint)
	for d in found:
		var nm := str(d.name)
		if nm.begins_with("Smoke_"):
			_hang(_smoke(n), _place(scene, d))
		elif nm.begins_with("Fire_"):
			_hang(_fire(), _place(scene, d))
		elif nm.begins_with("Spark_"):
			var p := _sparks()
			_hang(p, _place(scene, d))
			sparks.append(p)
	if fx.bowl_mat:
		for dir in LEAKS.get(n, []):
			_hang(_leak(dir), Transform3D(Basis(), dir.normalized() * 0.95 * 0.8))
	scene.free()


func _list(n: Node, out: Array[Node3D]) -> void:
	for c in n.get_children():
		if c is Node3D:
			out.append(c)
		_list(c, out)


## Where a node of the damage scene sits, seen from the scene's root.
func _place(scene: Node3D, n: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p is Node3D and p != scene:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func _hang(n: Node3D, at: Transform3D) -> void:
	n.transform = Transform3D(Basis(), at.origin)
	model.add_child(n)
	extras.append(n)


func _add_part(scene: Node3D, d: MeshInstance3D, nm: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = d.mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in d.mesh.get_surface_count():
		var m: Material = d.mesh.surface_get_material(s)
		if m and m.resource_name == "DMG_Innards":
			mi.set_surface_override_material(s, _burnt_mat("innards"))
		elif m and m.resource_name == "DMG_Torn":
			mi.set_surface_override_material(s, _burnt_mat("burnt"))
	var home: Node = model
	mi.transform = _place(scene, d)
	if nm.begins_with("DMG_At_"):
		var part := nm.trim_prefix("DMG_At_")
		home = model.find_child(part.substr(0, part.rfind("_")), true, false)
		mi.transform = Transform3D.IDENTITY
	if home == null:
		mi.free()
		return
	home.add_child(mi)
	extras.append(mi)


static var _mats: Dictionary = {}


## Machinery or torn metal that still glows where it was hit (scripts/damage_metal.gdshader).
static func _burnt_mat(tex: String) -> ShaderMaterial:
	if not _mats.has(tex):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/damage_metal.gdshader")
		m.set_shader_parameter("picture", load(DIR + tex + ".webp"))
		m.set_shader_parameter("metal", 0.35 if tex == "innards" else 0.65)
		_mats[tex] = m
	return _mats[tex]


# ---------------------------------------------------------------- effects

func _process(delta: float) -> void:
	if sparks.is_empty():
		return
	spark_t -= delta
	if spark_t <= 0.0:
		spark_t = randf_range(0.25, 1.1) if stage == 3 else randf_range(0.7, 2.0)
		var p: CPUParticles3D = sparks.pick_random()
		p.restart()


## A small blast at each new wound when the ship drops to a worse look.
func _blast() -> void:
	var at := model.global_position
	for e in extras:
		if e is CPUParticles3D:
			at = e.global_position
			break
	FX.explode(get_parent().get_parent(), at, 0.32 + 0.12 * stage)
	for p in sparks:
		p.restart()


static func _curve(points: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 4.0
	for p in points:
		c.add_point(p)
	return c


## Smoke streams straight back and is gone before it reaches the camera, so it never hides what you aim at.
static func _smoke(n: int) -> CPUParticles3D:
	var p := FX._burst(false, [0, 9, 15, 22][n], 1.0, [0.0, 0.7, 0.85, 1.0][n], Color.WHITE)
	_stream(p, 0.05, 6.0, 9.0)
	p.scale_amount_min = [0.0, 0.32, 0.45, 0.6][n]
	p.scale_amount_max = [0.0, 0.5, 0.75, 1.0][n]
	p.scale_amount_curve = _curve([Vector2(0, 0.3), Vector2(1, 2.0)])
	var dark: Color = [Color.WHITE, Color(0.75, 0.75, 0.8), Color(0.4, 0.39, 0.42), Color(0.2, 0.19, 0.21)][n]
	var a: float = [0.0, 0.35, 0.6, 0.8][n]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.45, 1.0])
	g.colors = PackedColorArray([Color(dark, 0.0), Color(dark, a), Color(dark, a * 0.6), Color(dark, 0.0)])
	p.color_ramp = g
	return p


static func _fire() -> CPUParticles3D:
	var p := FX._burst(true, 12, 1.0, 0.34, Color.WHITE)
	_stream(p, 0.07, 3.0, 5.5)
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.6
	p.scale_amount_curve = _curve([Vector2(0, 0.6), Vector2(0.3, 1.1), Vector2(1, 0.35)])
	return p


static func _stream(p: CPUParticles3D, r: float, lo: float, hi: float) -> void:
	p.one_shot = false
	p.explosiveness = 0.0
	p.preprocess = 0.6
	p.emission_sphere_radius = r
	p.direction = Vector3(0, 0.12, 1)
	p.spread = 7.0
	p.initial_velocity_min = lo
	p.initial_velocity_max = hi
	p.damping_min = 0.0
	p.damping_max = 0.0


static func _sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.018, 0.018, 0.16)
	b.material = FX.glow_mat(Color(1.0, 0.8, 0.35), 5.0)
	p.mesh = b
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 12
	p.lifetime = 0.42
	p.local_coords = true
	p.particle_flag_align_y = false
	p.direction = Vector3(0, 0.5, 1)
	p.spread = 55.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -5, 6)
	p.scale_amount_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.05)])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Water squirting out of a crack in Zuzu's bowl.
static func _leak(dir: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var s := SphereMesh.new()
	s.radius = 0.028
	s.height = 0.056
	s.radial_segments = 8
	s.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.9, 1.0, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.emission_enabled = true
	m.emission = Color(0.2, 0.55, 0.7)
	s.material = m
	p.mesh = s
	p.amount = 26
	p.lifetime = 0.55
	p.local_coords = true
	p.direction = dir
	p.spread = 9.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -4.0, 9.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
