extends SceneTree
## Proof test: can the Universal Animation Library clips drive a stickman?
## Reads the pack straight from the asset library (read only, nothing is copied or changed),
## builds a stick body on its skeleton out of rigid pieces, freezes ten clips mid-move and
## saves one picture.   PICTURES=folder  ANIM_GLB=path to UAL1.glb  ANIM_GLB2=path to UAL2.glb

var pictures_dir := OS.get_environment("PICTURES")
# [which pack, clip, how far through the clip to freeze it]
const SHOW := [
	[0, "Idle_Loop", 0.3], [0, "Walk_Loop", 0.35], [0, "Sprint_Loop", 0.2], [0, "Punch_Cross", 0.45], [0, "Pistol_Aim_Neutral", 0.5],
	[1, "Sword_Heavy_A", 0.5], [0, "Driving_Loop", 0.5], [1, "Idle_TalkingPhone_Loop", 0.5], [0, "Dance_Loop", 0.4], [0, "Death01", 0.95],
]


func _initialize() -> void:
	_run.call_deferred()


func load_pack(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(path, state)
	if err != OK:
		print("FAIL  could not read ", path, " (", err, ")")
		return null
	return doc.generate_scene(state) as Node3D


func find_type(n: Node, type: String) -> Node:
	if n.is_class(type):
		return n
	for c in n.get_children():
		var r := find_type(c, type)
		if r:
			return r
	return null


func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m


func piece(sk: Skeleton3D, bone: String, mesh: Mesh, xf: Transform3D, color: Color) -> void:
	## Hang a rigid mesh on one bone. `xf` is where it sits in the skeleton's rest pose.
	var i := sk.find_bone(bone)
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	sk.add_child(att)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.transform = sk.get_bone_global_rest(i).affine_inverse() * xf
	att.add_child(mi)


func limb(sk: Skeleton3D, a: String, b: String, radius: float, color: Color) -> void:
	## A rounded stick from bone a to bone b, carried by bone a.
	var pa := sk.get_bone_global_rest(sk.find_bone(a)).origin
	var pb := sk.get_bone_global_rest(sk.find_bone(b)).origin
	var y := (pb - pa).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = pa.distance_to(pb) + radius * 2.0
	cap.radial_segments = 8
	cap.rings = 3
	piece(sk, a, cap, Transform3D(Basis(x, y, x.cross(y)), (pa + pb) * 0.5), color)


func ball(sk: Skeleton3D, bone: String, at: Vector3, radius: float, color: Color) -> void:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 14
	s.rings = 8
	piece(sk, bone, s, Transform3D(Basis(), at), color)


func make_stick(sk: Skeleton3D, shirt: Color) -> void:
	var ink := Color(0.08, 0.08, 0.09)
	for pair in [["pelvis", "spine_01"], ["spine_03", "neck_01"], ["neck_01", "Head"]]:
		limb(sk, pair[0], pair[1], 0.035, ink)
	for s in ["l", "r"]:
		limb(sk, "spine_03", "clavicle_" + s, 0.035, shirt)
		limb(sk, "clavicle_" + s, "upperarm_" + s, 0.04, shirt)
		limb(sk, "upperarm_" + s, "lowerarm_" + s, 0.035, ink)
		limb(sk, "lowerarm_" + s, "hand_" + s, 0.032, ink)
		ball(sk, "hand_" + s, sk.get_bone_global_rest(sk.find_bone("middle_01_" + s)).origin, 0.06, Color(0.95, 0.95, 0.93))
		limb(sk, "pelvis", "thigh_" + s, 0.04, Color(0.75, 0.68, 0.5))
		limb(sk, "thigh_" + s, "calf_" + s, 0.037, ink)
		limb(sk, "calf_" + s, "foot_" + s, 0.034, ink)
		limb(sk, "foot_" + s, "ball_" + s, 0.05, Color(0.95, 0.95, 0.93))
	# a shirt: thicker tubes over the spine
	limb(sk, "spine_01", "spine_02", 0.1, shirt)
	limb(sk, "spine_02", "spine_03", 0.11, shirt)
	# the head
	var head := sk.get_bone_global_rest(sk.find_bone("Head")).origin
	ball(sk, "Head", head + Vector3(0, 0.12, 0.01), 0.17, Color(0.96, 0.96, 0.94))
	for ex in [-0.06, 0.06]:
		ball(sk, "Head", head + Vector3(ex, 0.14, 0.165), 0.022, ink)


func pose(src: Node3D, clip: String, at: float, where: Vector3, shirt: Color, holder: Node3D) -> bool:
	var inst := src.duplicate() as Node3D
	holder.add_child(inst)
	inst.position = where
	inst.rotation.y = deg_to_rad(28.0)
	var sk := find_type(inst, "Skeleton3D") as Skeleton3D
	var ap := find_type(inst, "AnimationPlayer") as AnimationPlayer
	var body := find_type(inst, "MeshInstance3D") as MeshInstance3D
	if body:
		body.visible = false          # hide the grey mannequin, keep only its bones
	make_stick(sk, shirt)
	if not ap.has_animation(clip):
		print("FAIL  no clip ", clip)
		return false
	ap.play(clip)
	ap.seek(ap.get_animation(clip).length * at, true)
	ap.pause()
	var lbl := Label3D.new()
	lbl.text = clip.replace("_Loop", "").replace("_", " ")
	lbl.font_size = 44
	lbl.outline_size = 12
	lbl.position = where + Vector3(0, -0.22, 0.6)
	holder.add_child(lbl)
	return true


func _run() -> void:
	await create_timer(0.3).timeout
	# an off-screen picture, wider than the game window, laid out like a sprite sheet (two rows of five)
	var vp := SubViewport.new()
	vp.size = Vector2i(2000, 1040)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var holder := Node3D.new()
	vp.add_child(holder)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.74, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.88, 0.92)
	e.ambient_light_energy = 0.75
	env.environment = e
	holder.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -25, 0)
	holder.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 6.3
	holder.add_child(cam)
	cam.position = Vector3(0, -0.55, 12)
	cam.current = true

	var packs: Array = []
	for path in [OS.get_environment("ANIM_GLB"), OS.get_environment("ANIM_GLB2")]:
		var src := load_pack(path)
		if src == null:
			quit()
			return
		var sk := find_type(src, "Skeleton3D") as Skeleton3D
		var ap := find_type(src, "AnimationPlayer") as AnimationPlayer
		print("INFO  %s: %d bones, %d clips, head bone at %.2f m" % [String(path).get_file(), sk.get_bone_count(), ap.get_animation_list().size(), sk.get_bone_global_rest(sk.find_bone("Head")).origin.y])
		packs.append(src)
	var shirts := [Color(0.15, 0.45, 0.95), Color(0.9, 0.2, 0.25), Color(0.95, 0.7, 0.1), Color(0.3, 0.75, 0.4), Color(0.7, 0.35, 0.85)]
	var ok := 0
	for i in SHOW.size():
		var col := i % 5
		var row := i / 5
		var where := Vector3((col - 2) * 2.35, 0.25 - row * 3.1, 0)
		var strip := MeshInstance3D.new()          # a little patch of ground under each one
		var bm := BoxMesh.new()
		bm.size = Vector3(2.1, 0.08, 2.0)
		strip.mesh = bm
		strip.material_override = mat(Color(0.5, 0.78, 0.42))
		strip.position = where + Vector3(0, -0.04, 0)
		holder.add_child(strip)
		if pose(packs[SHOW[i][0]], SHOW[i][1], SHOW[i][2], where, shirts[(i + row) % shirts.size()], holder):
			ok += 1
	for src in packs:
		src.free()
	print("%s  %d of %d clips posed on the stick body" % ["PASS" if ok == SHOW.size() else "FAIL", ok, SHOW.size()])
	await create_timer(0.5).timeout
	if pictures_dir != "":
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/anim_probe.png" % pictures_dir)
		print("INFO  saved anim_probe.png")
	print("DONE")
	quit()
