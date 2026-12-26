class_name OperatorLook
extends Node3D
## The body of one operator: model, colors, gun in hand, animations.

const GUNS := ["AK", "GrenadeLauncher", "Knife_1", "Knife_2", "Pistol", "Revolver", "Revolver_Small", "RocketLauncher",
	"ShortCannon", "Shotgun", "Shovel", "SMG", "Sniper", "Sniper_2"]
const LOOPED := ["Idle", "Walk", "Walk_Shoot", "Run_Gun", "Idle_Shoot", "Punch", "No", "Wave", "Yes"]

var anim: AnimationPlayer
var muzzle := Vector3(0.12, 1.02, 0.95)   ## where bullets leave, in local space
var _now := ""
var _flash: MeshInstance3D
var _flash_left := 0.0


func setup(data: Dictionary) -> void:
	if data["model"] == "Drone":
		_build_drone(data["color"])
		return
	var model: Node3D = (load("res://assets/characters/Character_%s.gltf" % data["model"]) as PackedScene).instantiate()
	add_child(model)
	model.scale = Vector3.ONE * (0.94 if data.get("shield", false) else 0.87)
	anim = model.find_child("AnimationPlayer", true, false)
	anim.playback_default_blend_time = 0.12
	for a: String in LOOPED:
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var gun: String = GameData.WEAPONS[data["gun"]]["gun"]
	for g: String in GUNS:
		var n := model.find_child(g, true, false) as Node3D
		if n:
			n.visible = g == gun
	if data["model"] != "Enemy":
		_paint(model, data["color"])
	if data.get("shield", false):
		_build_shield(data["color"])
	if data.get("goggles", false):
		_build_goggles(model)
	_flash = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.13
	ball.height = 0.3
	ball.radial_segments = 8
	ball.rings = 4
	_flash.mesh = ball
	_flash.material_override = Effects.glow(Color("ffe08a"))
	_flash.position = muzzle
	_flash.visible = false
	add_child(_flash)
	play("Idle_Shoot", 0.0)


## Black tactical suit, with one accent color so you can tell them apart from above.
func _paint(model: Node3D, accent: Color) -> void:
	var colors := {"Character_Main": Color("30363f"), "Hazmat_Main": Color("30363f"), "Pants": Color("20242a"), "Grey": accent}
	if model.name.contains("Hazmat"):
		colors["Black"] = accent.darkened(0.15)     # gloves, boots and hoses
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if String(m.name) in GUNS:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
			if mat and colors.has(mat.resource_name):
				var painted := mat.duplicate() as StandardMaterial3D
				painted.albedo_color = colors[mat.resource_name]
				if mat.resource_name == "Grey":
					painted.emission_enabled = true
					painted.emission = accent
					painted.emission_energy_multiplier = 0.25
				m.set_surface_override_material(i, painted)


func _build_shield(accent: Color) -> void:
	var plate := House._flat(Color("2b3038"), 0.5, 0.45)
	_part(Vector3(-0.1, 0.72, 0.62), Vector3(0.86, 1.2, 0.06), plate)
	_part(Vector3(-0.1, 1.12, 0.655), Vector3(0.5, 0.22, 0.03), Effects.glow(Color("9fd8ff"), 0.6))
	_part(Vector3(-0.1, 0.55, 0.655), Vector3(0.7, 0.08, 0.02), Effects.glow(accent, 0.9))
	_part(Vector3(-0.1, 1.33, 0.62), Vector3(0.88, 0.04, 0.09), Effects.glow(accent, 0.9))
	muzzle = Vector3(0.42, 1.02, 0.95)


func _build_goggles(model: Node3D) -> void:
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var head := 0
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).begins_with("Head"):
			head = i
	var hold := BoneAttachment3D.new()
	hold.bone_name = skeleton.get_bone_name(head)
	skeleton.add_child(hold)
	anim.play("Idle")
	anim.seek(0.0, true)
	anim.advance(0.0)
	var bone := skeleton.global_transform * skeleton.get_bone_global_pose(head)
	for x: float in [-0.24, -0.09, 0.09, 0.24]:
		var eye := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.07
		tube.bottom_radius = 0.08
		tube.height = 0.2
		tube.radial_segments = 8
		eye.mesh = tube
		eye.material_override = Effects.glow(Color("6dff8a"), 0.9)
		hold.add_child(eye)
		var want := global_transform * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x, 1.56, 0.47 - absf(x) * 0.25))
		eye.transform = bone.affine_inverse() * want


func _build_drone(accent: Color) -> void:
	var dark := House._flat(Color("23272e"), 0.4, 0.5)
	_part(Vector3(0, 0.14, 0), Vector3(0.3, 0.12, 0.42), dark)
	_part(Vector3(0, 0.22, 0.08), Vector3(0.14, 0.08, 0.14), Effects.glow(accent, 1.0))
	for x: float in [-0.2, 0.2]:
		var wheel := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.17
		c.bottom_radius = 0.17
		c.height = 0.09
		c.radial_segments = 12
		wheel.mesh = c
		wheel.material_override = dark
		wheel.rotation.z = PI / 2.0
		wheel.position = Vector3(x, 0.17, 0)
		add_child(wheel)


func _part(at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = at
	add_child(m)
	return m


## Play an animation. speed 0 = hold the first frame (a pose).
func play(animation: String, speed := 1.0) -> void:
	var key := animation + ("!" if speed == 0.0 else "")
	if anim == null or _now == key:
		return
	_now = key
	anim.play(animation, -1, speed if speed > 0.0 else 0.001)


func hold_pose(animation: String, at: float) -> void:
	var key := animation + "@"
	if anim == null or _now == key:
		return
	_now = key
	anim.play(animation, 0.15, 0.001)
	anim.seek(at, false)


func muzzle_flash() -> void:
	if _flash:
		_flash.visible = true
		_flash.rotation.z = randf() * TAU
		_flash.scale = Vector3.ONE * randf_range(0.7, 1.25)
		_flash_left = 0.04


func _process(delta: float) -> void:
	if _flash and _flash.visible:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_flash.visible = false
