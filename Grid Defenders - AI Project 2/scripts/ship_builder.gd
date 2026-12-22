class_name ShipBuilder
extends RefCounted
## Builds simple low-poly 3D ships from basic shapes, so every character's ship has its own silhouette
## and colors in game. Ships face -Z (forward) and are about 4 units long.

## Which body plan each character's ship uses.
const ARCHETYPE := {
	"ines": "wedge", "juno": "dart", "ozzo": "slab", "pixel": "cube", "sefa": "bubble", "vexra": "crescent",
	"hattie": "vintage", "tomas": "flat", "ylva": "bomber", "nine": "ring", "zuzu": "bubble", "rhys": "needle",
	"priya": "wedge", "grek": "slab", "mars": "spiky", "selk": "fork", "typo": "dart",
}


static func mat(color: Color, emission := 0.0, metallic := 0.3, rough := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


static func part(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3, rot_deg := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func prism(x: float, y: float, z: float) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = Vector3(x, y, z)
	return p


static func cyl(r_top: float, r_bot: float, h: float, seg := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func sphere(r: float, seg := 12) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s


## A long pointed nose: a prism laid along Z, tip toward -Z.
static func nose(parent: Node3D, m: Material, length: float, width: float, height: float, z: float) -> void:
	part(parent, prism(width, length, height), m, Vector3(0, 0, z), Vector3(-90, 0, 0))


static func engine_glow(parent: Node3D, color: Color, pos: Vector3, r := 0.22) -> void:
	part(parent, cyl(r, r * 0.8, 0.3), mat(color, 4.0), pos, Vector3(90, 0, 0))


## Which version of the remade models to use: "" for the normal ones (the Hive Tyrant and Zuzu's ship are now B),
## "A" (Blender only), "B" (Blender + AI images) or "OLD" (before the remake). Set by starting the game with
## `-- --ab=A` (see "Alternate Plays/Play (A version).bat").
static var force_variant := ""          # set by test scripts to switch versions without restarting


static func ab_variant() -> String:
	if force_variant != "":
		return force_variant
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ab="):
			return a.substr(5).to_upper()
	return ""


## The model file to load: the A or B test version if one is asked for and exists, else the normal one.
static func pick_model(base: String, variant := "") -> String:
	var v := variant if variant != "" else ab_variant()
	if v != "":      # "OLD" = the model from before the remake, kept as <name>_OLD.glb where one was replaced
		var alt := base.trim_suffix(".glb") + "_" + v + ".glb"
		if ResourceLoader.exists(alt):
			return alt
	return base


## The Blender-made ship for a character (assets/ships3d/<id>.glb), with its engine flames animated.
## Falls back to the old code-built shape if the file is missing.
static func build(id: String, variant := "") -> Node3D:
	var path := pick_model("res://assets/ships3d/%s.glb" % id, variant)
	if ResourceLoader.exists(path):
		var ps: PackedScene = load(path)
		if ps:
			var root := Node3D.new()
			root.name = "Ship_" + id
			var model := ps.instantiate() as Node3D
			root.add_child(model)
			var fx := ShipFX.new()
			fx.name = "ShipFX"
			fx.pilot = id
			root.add_child(fx)
			fx.setup(model)
			return root
	return build_simple(id)


## The engine flames, glows and markers of a Blender ship. Flames flicker all the time and stretch with `thrust`
## (1 = cruising, about 1.8 = boosting, 0.5 = braking). Muzzle and engine markers are kept for guns and effects.
class ShipFX extends Node:
	var thrust := 1.0
	var sputter := 0.0                    # 0 = healthy engines, 1 = the flames keep cutting out (see ship_damage.gd)
	var _t := randf() * 10.0
	var flames: Array[Node3D] = []        # pivots at the back of each FX_ mesh, scaled along Z
	var glow_mats: Array[StandardMaterial3D] = []
	var glow_base: Array[float] = []
	var muzzles: Array[Node3D] = []
	var engines: Array[Node3D] = []
	var pilot := ""                       # whose ship this is (Byte's face screen talks when Byte talks)
	var face_mat: ShaderMaterial
	var bowl_mat: ShaderMaterial          # Zuzu's fishbowl glass (it cracks when he is hit)
	var talk := 0.0
	var eyes: Array[Node3D] = []          # Zuzu's eyeballs: they look at whatever is going on
	var eye_rest: Array[Basis] = []
	var gaze_target := Vector3.ZERO
	var gaze_dir := Vector3.FORWARD     # where both eyes point, in Zuzu's own space
	var gaze_t := 0.0

	func setup(model: Node3D) -> void:
		process_priority = 10          # after the AnimationPlayer, so the eyes are set on top of the idle animation
		var found: Array[MeshInstance3D] = []
		_collect(model, found)
		# remade models carry an idle loop (wings, legs, tentacles, the pilot swimming): play it, each copy out of step
		var ap := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if ap and not ap.get_animation_list().is_empty():
			var anim_name := _idle_loop(ap)
			ap.play(anim_name)
			ap.seek(randf() * ap.get_animation(anim_name).length, true)
		for mi in found:
			if mi.name.begins_with("Bowl_Glass"):
				_make_bowl_glass(mi)
			elif mi.name.begins_with("FX_"):
				_make_flame(mi)
			elif mi.name.begins_with("Zuzu_Eye_"):
				eyes.append(mi)
				eye_rest.append(mi.transform.basis)
				_zuzu_look(mi, true)
			elif mi.name.begins_with("Zuzu_"):
				_zuzu_look(mi, false)
			elif mi.name.begins_with("Screen_Face"):
				_make_face(mi)
			elif mi.name.begins_with("Engine_Glow") or mi.name.begins_with("Thruster_Glow"):
				for s in mi.mesh.get_surface_count():
					var m := mi.get_active_material(s)
					if m is StandardMaterial3D and m.emission_enabled:
						var dm: StandardMaterial3D = m.duplicate()
						mi.set_surface_override_material(s, dm)
						glow_mats.append(dm)
						glow_base.append(dm.emission_energy_multiplier)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	## The models come with one animation per moving part (one for each wing, leg, tentacle joint, the fish...).
	## An AnimationPlayer plays one at a time, so all of them are folded into a single looping "idle_all" (made once
	## per model, then shared by every copy).
	func _idle_loop(ap: AnimationPlayer) -> StringName:
		var names := ap.get_animation_list()
		if names.size() == 1:
			ap.get_animation(names[0]).loop_mode = Animation.LOOP_LINEAR
			return names[0]
		if ap.has_animation("idle_all"):
			return &"idle_all"
		var all := Animation.new()
		all.loop_mode = Animation.LOOP_LINEAR
		for n in names:
			var an := ap.get_animation(n)
			all.length = maxf(all.length, an.length)
			for t in an.get_track_count():
				if an.track_get_key_count(t) > 1:        # a part's own motion (the rest are one-key rest poses)
					an.copy_track(t, all)
		var lib := ap.get_animation_library(ap.get_animation_library_list()[0])
		lib.add_animation("idle_all", all)
		return &"idle_all"

	func _collect(n: Node, out_meshes: Array[MeshInstance3D]) -> void:
		for c in n.get_children():
			if c is MeshInstance3D:
				out_meshes.append(c)
			elif c is Node3D and c.name.begins_with("Muzzle"):
				muzzles.append(c)
			elif c is Node3D and c.name.begins_with("EngineGlow"):
				engines.append(c)
			_collect(c, out_meshes)

	func _make_flame(mi: MeshInstance3D) -> void:
		var aabb := mi.mesh.get_aabb()
		var parent := mi.get_parent() as Node3D
		var pivot := Node3D.new()
		pivot.name = "Pivot_" + mi.name
		# the flame starts at the engine (the front of its box) and points back (+Z)
		var back := mi.transform * Vector3(aabb.get_center().x, aabb.get_center().y, aabb.position.z)
		pivot.position = back
		parent.add_child(pivot)
		var keep := mi.transform
		mi.owner = null
		parent.remove_child(mi)
		pivot.add_child(mi)
		mi.transform = Transform3D(keep.basis, keep.origin - back)
		# brighter, see-through, unlit flames that add light instead of covering what is behind
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if m is StandardMaterial3D:
				var dm: StandardMaterial3D = m.duplicate()
				dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				dm.cull_mode = BaseMaterial3D.CULL_DISABLED
				var fc: Color = dm.emission if dm.emission_enabled else dm.albedo_color
				dm.albedo_color = Color(fc.r * 0.75, fc.g * 0.75, fc.b * 0.75)
				mi.set_surface_override_material(s, dm)
		flames.append(pivot)

	## Zuzu's skin and eyes get what a .glb can't carry: his own soft, warm skin shader (scripts/zuzu_skin.gdshader),
	## and a wet clear coat on the eyes.
	func _zuzu_look(mi: MeshInstance3D, eye: bool) -> void:
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as StandardMaterial3D
			if m == null:
				continue
			if eye:
				var d: StandardMaterial3D = m.duplicate()
				d.clearcoat_enabled = true
				d.clearcoat = 1.0
				d.clearcoat_roughness = 0.03
				mi.set_surface_override_material(s, d)
				continue
			var sm := ShaderMaterial.new()
			sm.shader = load("res://scripts/zuzu_skin.gdshader")
			sm.set_shader_parameter("tint", m.albedo_color)
			sm.set_shader_parameter("roughness_scale", m.roughness)
			if m.albedo_texture:
				sm.set_shader_parameter("skin", m.albedo_texture)
			if m.normal_texture:
				sm.set_shader_parameter("bumps", m.normal_texture)
			if m.roughness_texture:
				sm.set_shader_parameter("roughness_map", m.roughness_texture)
			mi.set_surface_override_material(s, sm)

	## Zuzu's fishbowl: clear water glass with a bright rim, so you can see in from every side.
	func _make_bowl_glass(mi: MeshInstance3D) -> void:
		var sm := ShaderMaterial.new()
		sm.shader = load("res://scripts/fishbowl_glass.gdshader")
		mi.material_override = sm
		bowl_mat = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	## A screen face: an animated pixel face drawn by a shader (scripts/pixel_face.gdshader).
	func _make_face(mi: MeshInstance3D) -> void:
		# the Blender face is a few pixel blocks; swap it for one flat screen the shader can draw anything on
		var aabb := mi.mesh.get_aabb()
		face_mat = ShaderMaterial.new()
		face_mat.shader = load("res://scripts/pixel_face.gdshader")
		var quad := QuadMesh.new()
		var grow := 1.45   # fill the screen glass around the old face
		quad.size = Vector2(aabb.size.x, aabb.size.y) * grow
		var screen := MeshInstance3D.new()
		screen.name = "Face_Screen"
		screen.mesh = quad
		screen.material_override = face_mat
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var center := aabb.get_center()
		screen.transform = mi.transform * Transform3D(Basis(), Vector3(center.x, center.y, aabb.position.z - 0.004))
		mi.get_parent().add_child(screen)
		mi.visible = false
		face_mat.set_shader_parameter("box_pos", Vector3(-quad.size.x * 0.5, -quad.size.y * 0.5, 0.0))
		face_mat.set_shader_parameter("box_size", Vector3(quad.size.x, quad.size.y, 1.0))
		face_mat.set_shader_parameter("seed", randf() * 50.0)

	## Zuzu keeps an eye on everything: the nearest enemy, you (the camera), or something off to one side.
	## He picks a new thing to look at every second or two. Both eyes always point the same way and never stray far
	## from straight ahead: eyes that wander apart, or roll back into his head, look cursed instead of cute.
	func _pick_gaze() -> void:
		gaze_t = randf_range(1.0, 2.6)
		var fish := eyes[0].get_parent().get_parent() as Node3D
		var me: Vector3 = fish.global_position
		var roll := randf()
		var target := Vector3.ZERO
		var found := false
		var scene := get_tree().current_scene
		var list = scene.get("enemies") if scene else null
		if list is Array and roll < 0.55:
			var best := 260.0
			for e in list:
				var n = e.get("node") if e is Dictionary else null
				if n is Node3D and is_instance_valid(n):
					var d: float = (n as Node3D).global_position.distance_to(me)
					if d < best:
						best = d
						target = (n as Node3D).global_position
						found = true
		var cam := get_viewport().get_camera_3d()
		if not found and cam and roll < 0.85:
			target = cam.global_position
			found = true
		if not found:
			target = me + fish.global_basis * Vector3(randf_range(-0.6, 0.6), randf_range(-0.25, 0.3), -1.0) * 5.0
		gaze_target = target

	func _update_eyes(delta: float) -> void:
		gaze_t -= delta
		if gaze_t <= 0.0:
			_pick_gaze()
		var fish := eyes[0].get_parent().get_parent() as Node3D
		if fish == null:
			return
		# the direction to look, in Zuzu's own space, held within 21 degrees of straight ahead (past that the iris slides under his lids)
		var to := gaze_target - fish.global_position
		var want := Vector3.FORWARD
		if to.length() > 0.001:
			want = (fish.global_basis.orthonormalized().inverse() * to).normalized()
			var ang := Vector3.FORWARD.angle_to(want)
			if ang > deg_to_rad(21.0):
				want = Vector3.FORWARD.slerp(want, deg_to_rad(21.0) / ang).normalized()
		gaze_dir = gaze_dir.slerp(want, minf(1.0, delta * 9.0)).normalized()
		var look := Basis.looking_at(gaze_dir, Vector3.UP)
		for eye in eyes:
			if is_instance_valid(eye):
				eye.global_basis = fish.global_basis * look

	func _process(delta: float) -> void:
		_t += delta
		if not eyes.is_empty():
			_update_eyes(delta)
		if face_mat:
			var game := get_node_or_null("/root/Game")
			var speaking: bool = game != null and game.speaking == pilot and pilot != ""
			talk = move_toward(talk, 1.0 if speaking else 0.0, delta * 5.0)
			face_mat.set_shader_parameter("talk", talk)
		var flick := 1.0 + sin(_t * 31.0) * 0.07 + sin(_t * 17.3) * 0.06 + randf_range(-0.05, 0.05)
		for i in flames.size():
			var f := flames[i]
			var ln := thrust * flick * (1.0 + 0.04 * sin(_t * 23.0 + i))
			if sputter > 0.0:       # a hurt engine coughs: every flame drops out now and then, each at its own time
				var cough := sin(_t * 9.0 + i * 2.1) + sin(_t * 15.7 + i * 4.3) + sin(_t * 4.1 + i)
				ln *= lerpf(1.0, 0.3, sputter * smoothstep(0.2, 1.2, cough))
			f.scale = Vector3(0.92 + 0.08 * flick, 0.92 + 0.08 * flick, ln)
		for i in glow_mats.size():
			glow_mats[i].emission_energy_multiplier = glow_base[i] * (0.8 + 0.25 * thrust * flick)


## Sets how hard a ship's engines are burning (see ShipFX.thrust). Safe on code-built ships too.
static func set_thrust(ship: Node3D, value: float) -> void:
	var fx := ship.get_node_or_null("ShipFX")
	if fx:
		fx.thrust = value


## Shows battle damage for how much health is left (0 to 1). Only the hero ships have damaged looks; others ignore it.
static func set_damage(ship: Node3D, id: String, health: float, loud := true) -> void:
	var dmg := ship.get_node_or_null("ShipDamage") as ShipDamage
	if dmg == null:
		if ship.has_meta("no_damage"):
			return
		dmg = ShipDamage.attach(ship, id)
		if dmg == null:
			ship.set_meta("no_damage", true)
			return
	dmg.set_health(health, loud)


## Builds the old simple ship for a character id from basic shapes. Returns a Node3D holding the meshes.
static func build_simple(id: String) -> Node3D:
	var c := Game.character(id)
	var cols: Array = c.get("ship", {}).get("colors", ["#888888", "#ffffff"])
	var a := Color(cols[0])
	var b := Color(cols[1])
	var root := Node3D.new()
	root.name = "Ship_" + id
	var hull := mat(a, 0.0, 0.4, 0.45)
	var trim := mat(b, 0.4, 0.2, 0.4)
	var glass := mat(Color(0.2, 0.7, 1.0, 1.0), 1.2, 0.0, 0.1)
	var glow := Color(0.4, 0.8, 1.0)
	match ARCHETYPE.get(id, "dart"):
		"dart":
			part(root, box(0.7, 0.45, 3.2), hull, Vector3(0, 0, 0.2))
			nose(root, hull, 1.6, 0.7, 0.45, -2.1)
			part(root, prism(3.6, 1.6, 0.12), trim, Vector3(0, 0, 0.3), Vector3(-90, 0, 180))  # swept wing
			part(root, prism(0.1, 1.0, 0.9), trim, Vector3(0, 0.6, 1.2), Vector3(0, 0, 0))
			part(root, sphere(0.3), glass, Vector3(0, 0.3, -0.5), Vector3.ZERO, Vector3(1, 0.7, 2))
			engine_glow(root, glow, Vector3(0, 0, 1.85), 0.25)
		"wedge":
			part(root, prism(3.4, 3.6, 0.5), hull, Vector3(0, 0, 0), Vector3(-90, 0, 0))
			part(root, box(1.2, 0.5, 1.4), trim, Vector3(0, 0.3, 0.6))
			part(root, box(0.2, 0.2, 1.6), trim, Vector3(-0.6, -0.3, -0.8))
			part(root, box(0.2, 0.2, 1.6), trim, Vector3(0.6, -0.3, -0.8))
			part(root, sphere(0.28), glass, Vector3(0, 0.55, 0.2), Vector3.ZERO, Vector3(1, 0.7, 1.6))
			engine_glow(root, glow, Vector3(-0.8, 0, 1.85))
			engine_glow(root, glow, Vector3(0.8, 0, 1.85))
		"slab":
			part(root, box(2.0, 0.9, 2.6), hull, Vector3(0, 0, 0))
			part(root, box(1.6, 0.7, 1.6), hull, Vector3(0, 0.7, 0.4), Vector3(0, 8, 0))
			part(root, box(2.6, 0.3, 1.0), trim, Vector3(0, -0.2, 0.2))
			part(root, cyl(0.15, 0.15, 1.6), trim, Vector3(-0.7, -0.1, -1.6), Vector3(90, 0, 0))
			part(root, cyl(0.15, 0.15, 1.6), trim, Vector3(0.7, -0.1, -1.6), Vector3(90, 0, 0))
			engine_glow(root, Color(0.5, 1.0, 0.4), Vector3(-0.6, 0, 1.4), 0.3)
			engine_glow(root, Color(0.5, 1.0, 0.4), Vector3(0.6, 0, 1.4), 0.3)
		"cube":
			part(root, box(1.4, 1.4, 1.4), hull, Vector3.ZERO)
			part(root, box(0.9, 0.6, 0.05), mat(Color(0.1, 1.0, 0.4), 2.0), Vector3(0, 0.1, -0.73))
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					part(root, cyl(0.2, 0.25, 0.5), trim, Vector3(sx * 0.8, sy * 0.8, 0.5), Vector3(90, 0, 0))
					engine_glow(root, glow, Vector3(sx * 0.8, sy * 0.8, 0.8), 0.15)
		"bubble":
			part(root, sphere(0.9), glass, Vector3(0, 0.2, -0.2))
			part(root, cyl(0.7, 0.5, 1.6), hull, Vector3(0, 0, 0.9), Vector3(90, 0, 0))
			part(root, prism(0.8, 0.9, 0.1), trim, Vector3(-0.9, 0, 0.6), Vector3(-90, 0, 90))
			part(root, prism(0.8, 0.9, 0.1), trim, Vector3(0.9, 0, 0.6), Vector3(-90, 0, -90))
			engine_glow(root, glow, Vector3(0, 0, 1.75), 0.35)
		"crescent":
			part(root, box(0.6, 0.4, 2.0), hull, Vector3.ZERO)
			part(root, prism(1.0, 2.6, 0.12), trim, Vector3(-1.3, 0, -0.3), Vector3(-90, 0, 30))
			part(root, prism(1.0, 2.6, 0.12), trim, Vector3(1.3, 0, -0.3), Vector3(-90, 0, -30))
			part(root, sphere(0.25), glass, Vector3(0, 0.25, -0.3), Vector3.ZERO, Vector3(1, 0.7, 2))
			engine_glow(root, Color(0.8, 0.5, 1.0), Vector3(0, 0, 1.1))
		"vintage":
			part(root, cyl(0.45, 0.35, 3.4), hull, Vector3(0, 0, 0), Vector3(90, 0, 0))
			part(root, sphere(0.45), hull, Vector3(0, 0, -1.7))
			part(root, box(4.0, 0.1, 0.8), hull, Vector3(0, 0, -0.1))
			part(root, box(1.6, 0.08, 0.5), trim, Vector3(0, 0, 1.5))
			part(root, box(0.08, 0.7, 0.6), trim, Vector3(0, 0.4, 1.5))
			part(root, cyl(0.22, 0.22, 1.2), trim, Vector3(-1.1, -0.1, 0), Vector3(90, 0, 0))
			part(root, cyl(0.22, 0.22, 1.2), trim, Vector3(1.1, -0.1, 0), Vector3(90, 0, 0))
			part(root, sphere(0.3), glass, Vector3(0, 0.38, -0.4), Vector3.ZERO, Vector3(1, 0.7, 1.5))
			engine_glow(root, Color(1.0, 0.6, 0.2), Vector3(-1.1, -0.1, 0.65), 0.18)
			engine_glow(root, Color(1.0, 0.6, 0.2), Vector3(1.1, -0.1, 0.65), 0.18)
		"flat":
			part(root, prism(3.0, 3.4, 0.25), hull, Vector3.ZERO, Vector3(-90, 0, 0))
			for i in 4:
				part(root, cyl(0.03, 0.03, 0.9), trim, Vector3(-0.9 + i * 0.6, 0.5, 0.6))
			part(root, cyl(0.35, 0.05, 0.2), trim, Vector3(0, 0.3, 0.3))
			engine_glow(root, glow, Vector3(0, 0, 1.75), 0.3)
		"bomber":
			part(root, box(1.4, 0.9, 3.2), hull, Vector3.ZERO)
			part(root, box(0.35, 0.35, 1.4), trim, Vector3(-0.45, 0, -2.2))
			part(root, box(0.35, 0.35, 1.4), trim, Vector3(0.45, 0, -2.2))
			part(root, box(3.2, 0.2, 1.2), hull, Vector3(0, 0, 0.4))
			part(root, cyl(0.35, 0.35, 1.8), trim, Vector3(-1.5, -0.2, 0.2), Vector3(90, 0, 0))
			part(root, cyl(0.35, 0.35, 1.8), trim, Vector3(1.5, -0.2, 0.2), Vector3(90, 0, 0))
			engine_glow(root, glow, Vector3(-0.4, 0, 1.7), 0.3)
			engine_glow(root, glow, Vector3(0.4, 0, 1.7), 0.3)
		"ring":
			var tor := TorusMesh.new()
			tor.inner_radius = 1.0
			tor.outer_radius = 1.4
			tor.rings = 24
			tor.ring_segments = 8
			part(root, tor, hull, Vector3.ZERO, Vector3(90, 0, 0))
			part(root, sphere(0.55), mat(b, 3.0), Vector3.ZERO)
			engine_glow(root, b, Vector3(0, 0, 0.6), 0.2)
		"needle":
			part(root, cyl(0.25, 0.4, 3.0), hull, Vector3(0, 0, 0.4), Vector3(90, 0, 0))
			nose(root, hull, 2.4, 0.5, 0.5, -2.3)
			part(root, prism(2.0, 1.0, 0.08), trim, Vector3(0, 0, 1.2), Vector3(-90, 0, 180))
			part(root, box(0.12, 0.05, 4.0), mat(b, 0.8), Vector3(0, 0.38, -0.4))
			engine_glow(root, Color(1.0, 0.4, 0.3), Vector3(0, 0, 1.95), 0.38)
		"spiky":
			part(root, box(0.9, 0.6, 2.8), hull, Vector3.ZERO)
			nose(root, hull, 1.2, 0.9, 0.6, -2.0)
			for s in [-1, 1]:
				part(root, prism(0.4, 2.2, 0.1), trim, Vector3(s * 1.2, 0, 0.2), Vector3(-90, 0, s * -70))
				part(root, prism(0.3, 0.9, 0.3), trim, Vector3(s * 0.5, 0.4, 0.6), Vector3(0, 0, s * -25))
			engine_glow(root, Color(1.0, 0.5, 0.2), Vector3(0, 0, 1.55), 0.3)
		"fork":
			var crystal := mat(a, 1.2, 0.0, 0.05)
			crystal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			crystal.albedo_color.a = 0.75
			part(root, box(0.25, 0.3, 3.0), crystal, Vector3(-0.55, 0, -0.6))
			part(root, box(0.25, 0.3, 3.0), crystal, Vector3(0.55, 0, -0.6))
			part(root, box(1.4, 0.35, 0.6), crystal, Vector3(0, 0, 0.9))
			part(root, sphere(0.4), mat(b, 3.0), Vector3(0, 0, 1.2))
	return root


## A dark angular enemy drone with a glowing red core.
static func enemy_drone() -> Node3D:
	var root := Node3D.new()
	var dark := mat(Color(0.12, 0.1, 0.13), 0.0, 0.6, 0.35)
	var red := mat(Color(1.0, 0.15, 0.1), 3.0)
	part(root, prism(2.4, 1.2, 0.3), dark, Vector3(0, 0, 0), Vector3(90, 0, 0))
	part(root, sphere(0.35, 8), red, Vector3(0, 0.1, 0))
	part(root, box(0.15, 0.15, 1.2), dark, Vector3(-0.9, -0.1, 0.2))
	part(root, box(0.15, 0.15, 1.2), dark, Vector3(0.9, -0.1, 0.2))
	return root


static func enemy_turret() -> Node3D:
	var root := Node3D.new()
	var dark := mat(Color(0.18, 0.16, 0.18), 0.0, 0.5, 0.5)
	part(root, cyl(1.2, 1.6, 1.0, 8), dark, Vector3(0, 0.5, 0))
	part(root, sphere(0.9, 8), dark, Vector3(0, 1.2, 0))
	part(root, cyl(0.15, 0.15, 2.0, 6), dark, Vector3(0, 1.4, 1.0), Vector3(90, 0, 0))
	part(root, sphere(0.3, 8), mat(Color(1.0, 0.2, 0.1), 3.0), Vector3(0, 1.6, -0.6))
	return root


static func rock(r: float) -> Node3D:
	var root := Node3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 7
	s.rings = 4
	part(root, s, mat(Color(0.35, 0.33, 0.32), 0.0, 0.0, 0.95), Vector3.ZERO,
		Vector3(randf() * 360, randf() * 360, 0), Vector3(randf_range(0.8, 1.3), randf_range(0.7, 1.1), randf_range(0.8, 1.3)))
	return root
