class_name BoostFx
extends Node3D
## What a car looks like while it is boosting. Every Car gets one of these.
##
## The effect is made of four layers that can be switched on and off separately:
##   FLAMES = exhaust flames in the car's neon color
##   SPEED  = speed lines at the screen edges, a zoom kick and a little extra bloom
##   SHOCK  = a ring and a burst of sparks at the moment the boost kicks in
##   GHOSTS = see-through copies of the car echoing behind it
## The player gets the layers in `player_layers`. Rivals get flames only.
## The Final Boss gets his own, much meaner version.

const FLAMES := 1
const SPEED := 2
const SHOCK := 4
const GHOSTS := 8

## >>> Which layers your boost uses. Add them together with |  <<<
## "Try Boost Effects.bat" lets you see each option before changing this.
const DEFAULT_LAYERS := SPEED

static var player_layers: int = DEFAULT_LAYERS

var car: Car
var boss := false
var strength := 0.0        # fades 0 -> 1 when boosting starts and back down when it stops
var was_boosting := false
var rear := -2.2
var color := Color.WHITE

var flames := Node3D.new()
var ghosts: Array[Node3D] = []
var history: Array[Transform3D] = []
var overlay: ColorRect = null
var light: OmniLight3D = null
var base_bloom := -1.0


func setup(owner_car: Car) -> void:
	car = owner_car
	boss = car.data.get("boss", false)
	color = Color(String(car.data.get("flame", car.data.neon)))   # the Garage can pick a boost flame colour for your car
	rear = -2.75 if boss else -CarBuilder.BODIES[car.data.body].length / 2.0
	_build_flames()
	if car.is_player:
		_build_overlay()


func _build_flames() -> void:
	flames.visible = false
	add_child(flames)
	if boss:
		# Six jets: dark red, purple and gold, much bigger than anyone else's.
		var tones := [Color("ff1f3d"), Color("a020ff"), Color("ffb300")]
		for n in 6:
			var side := -1.0 if n < 3 else 1.0
			var at := Vector3(side * (0.35 + 0.33 * (n % 3)), 0.55 + 0.22 * (n % 3), rear)
			_jet(at, tones[n % 3], 4.6 - 0.7 * (n % 3))
		light = OmniLight3D.new()
		light.light_color = Color("ff2b2b")
		light.omni_range = 16.0
		light.position = Vector3(0, 1.3, 2.9)  # his headlights
		light.visible = false
		add_child(light)
	else:
		for x: float in [-0.48, 0.48]:
			_jet(Vector3(x, 0.38, rear - 0.05), color, 2.3)


func _jet(at: Vector3, tone: Color, length: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/boost_flame.gdshader")
	mat.set_shader_parameter("color", tone)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = length * 0.13
	mesh.height = length
	mesh.radial_segments = 10
	mesh.rings = 6
	mesh.material = mat
	var holder := Node3D.new()
	holder.position = at
	holder.rotation_degrees.x = -90  # point the flame out of the back
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position.y = length / 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	flames.add_child(holder)


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/speed_lines.gdshader")
	mat.set_shader_parameter("color", color.lerp(Color.WHITE, 0.45))
	overlay.material = mat
	overlay.visible = false
	layer.add_child(overlay)


func _has(layer_bit: int) -> bool:
	if car.is_player:
		return player_layers & layer_bit != 0
	if boss:
		return layer_bit == FLAMES or layer_bit == SHOCK
	return layer_bit == FLAMES


func _physics_process(delta: float) -> void:
	var on := car.boosting
	# Quick to light up, a bit slower to die down.
	strength = move_toward(strength, 1.0 if on else 0.0, delta * (9.0 if on else (1.8 if boss else 3.5)))
	if on and not was_boosting and _has(SHOCK):
		_shockwave()
	was_boosting = on

	flames.visible = _has(FLAMES) and strength > 0.02
	if flames.visible:
		flames.scale = Vector3(1, 1, 1)
		for jet: Node3D in flames.get_children():
			jet.scale = Vector3.ONE * (0.25 + 0.75 * strength)
	if light:
		light.visible = strength > 0.02
		light.light_energy = strength * (7.0 + 5.0 * sin(Time.get_ticks_msec() * 0.035))
	if car.is_player:
		_update_screen(delta)
		_update_ghosts()


func _update_screen(_delta: float) -> void:
	var amount := strength if _has(SPEED) else 0.0
	overlay.visible = amount > 0.01
	overlay.material.set_shader_parameter("amount", amount)
	car.fov_kick = 7.0 * amount
	var env := get_viewport().find_world_3d().environment
	if env:
		if base_bloom < 0.0:
			base_bloom = env.glow_bloom
		env.glow_bloom = base_bloom + 0.07 * amount


func _shockwave() -> void:
	var size := 2.0 if boss else 1.0
	var tone := Color("ff1f3d") if boss else color
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = tone
	torus.material = mat
	ring.mesh = torus
	ring.position = Vector3(0, 0.35, 0)
	ring.scale = Vector3(1.5, 0.5, 1.5) * size
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var grow := ring.create_tween().set_parallel()
	grow.tween_property(ring, "scale", Vector3(7.5, 0.5, 7.5) * size, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	grow.tween_property(mat, "albedo_color:a", 0.0, 0.55)
	grow.chain().tween_callback(ring.queue_free)

	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.amount = 48 if boss else 20
	sparks.lifetime = 0.7
	sparks.local_coords = true
	sparks.direction = Vector3(0, 0.5, -1)
	sparks.spread = 55.0
	sparks.initial_velocity_min = 7.0 * size
	sparks.initial_velocity_max = 16.0 * size
	sparks.gravity = Vector3(0, -14, 0)
	var spark := BoxMesh.new()
	spark.size = Vector3(0.08, 0.08, 0.34) * size
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ffb300") if boss else color.lerp(Color.WHITE, 0.35)
	spark.material = glow
	sparks.mesh = spark
	sparks.position = Vector3(0, 0.45, rear)
	add_child(sparks)
	sparks.emitting = true
	get_tree().create_timer(1.2, false).timeout.connect(sparks.queue_free)


func _update_ghosts() -> void:
	if not _has(GHOSTS) or strength < 0.02:
		for ghost in ghosts:
			ghost.visible = false
		history.clear()
		return
	if ghosts.is_empty():
		for n in 3:
			var ghost: Node3D = car.get_node("Model").duplicate()
			var mat := ShaderMaterial.new()
			mat.shader = load("res://assets/shaders/ghost.gdshader")
			mat.set_shader_parameter("color", Color(color, 0.17 - n * 0.05))
			for part: GeometryInstance3D in ghost.find_children("*", "GeometryInstance3D", true, false):
				if part is Label3D or (part is MeshInstance3D and part.mesh is QuadMesh):
					part.visible = false  # skip the plates and the underglow
				else:
					part.material_override = mat
			for lamp: Light3D in ghost.find_children("*", "Light3D", true, false):
				lamp.visible = false
			ghost.top_level = true
			add_child(ghost)
			ghosts.append(ghost)
	history.push_front(car.global_transform)
	if history.size() > 24:
		history.pop_back()
	for n in ghosts.size():
		var back := (n + 1) * 3
		ghosts[n].visible = history.size() > back
		if ghosts[n].visible:
			ghosts[n].global_transform = history[back]
