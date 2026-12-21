extends Node3D
## Side-by-side viewer for the remake test: the model from before (OLD), version A (made in Blender only) and
## version B (Blender + textures from the OpenAI image generator, picked 2026-12-21 and now the one in the game). Open it with "A-B Compare.bat".
##
## Keys: 1 = Hive Tyrant, 2 = Wobble's fishbowl ship, F = one at a time (OLD / A / B / all three), T = sky,
##       Space = stop turning, drag = turn, wheel = zoom, Esc = quit.
## For recordings: -- --auto=tyrant|wobble --view=all|OLD|A|B --sky=earth|space --seconds=12 --angle=deg

const MODELS := {"tyrant": "Hive Tyrant (Mission 1 boss)", "wobble": "Wobble's ship (Zuzu)"}
const VERSIONS := ["OLD", "A", "B"]
const CAPTION := {"OLD": "BEFORE THE REMAKE", "A": "A:  BLENDER ONLY", "B": "B:  BLENDER + AI IMAGES (IN THE GAME)"}

var model_id := "tyrant"
var view := "all"
var sky_mode := "earth"
var spin := true
var spin_angle := 2.4
var zoom := 1.0
var quit_after := -1.0
var shot_path := ""
var t := 0.0
var slots: Array = []          # {pivot, version, size}
var cam: Camera3D
var env: Environment
var labels: Array[Label] = []
var title: Label
var dragging := false
# a script can drive the camera (tests/ab_reel.gd): it looks at rig_focus (a node name, or "" for the middle)
# from rig_dist (times the model size) at rig_elev degrees up
var rig := false
var rig_focus := ""
var rig_dist := 1.0
var rig_elev := 12.0
var rig_side := 0.0
var spin_speed := 0.35


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() < 2:
			continue
		match kv[0]:
			"auto": model_id = kv[1]
			"view": view = kv[1].to_upper() if kv[1] != "all" else "all"
			"sky": sky_mode = kv[1]
			"seconds": quit_after = float(kv[1])
			"angle": spin_angle = deg_to_rad(float(kv[1]))
			"shot": shot_path = kv[1]
	_build_world()
	_build_ui()
	_load_models()


func _build_world() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_hdr_threshold = 0.9
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 1.35
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, -30, 0)
	rim.light_color = Color(0.55, 0.7, 1.0)
	rim.light_energy = 0.6
	rim.light_specular = 1.5
	add_child(rim)
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.far = 4000.0
	add_child(cam)
	_apply_sky()


func _apply_sky() -> void:
	var sky := Sky.new()
	if sky_mode == "space":
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load("res://assets/sky/space.jpg")
		pano.energy_multiplier = 1.1
		sky.sky_material = pano
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.35, 0.38, 0.5)
		env.ambient_light_energy = 0.6
	else:
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(0.2, 0.42, 0.78)
		sm.sky_horizon_color = Color(0.72, 0.84, 0.7)
		sm.ground_horizon_color = Color(0.55, 0.65, 0.5)
		sm.ground_bottom_color = Color(0.12, 0.2, 0.12)
		sky.sky_material = sm
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.9
	env.background_mode = Environment.BG_SKY
	env.sky = sky


func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	title.position = Vector2(24, 14)
	cl.add_child(title)
	for i in 3:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.add_child(l)
		labels.append(l)
	var help := Label.new()
	help.text = "1 Hive Tyrant   2 Wobble's ship   F one at a time   T sky   Space stop turning   drag turn   wheel zoom   Esc quit"
	help.add_theme_font_size_override("font_size", 15)
	help.add_theme_color_override("font_outline_color", Color.BLACK)
	help.add_theme_constant_override("outline_size", 5)
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.position = Vector2(24, -34)
	help.name = "Help"
	cl.add_child(help)
	if quit_after > 0:
		help.visible = false
	if "--nolabels" in OS.get_cmdline_user_args():
		cl.visible = false


func _make(version: String) -> Node3D:
	if model_id == "tyrant":
		return Units.build("hive_tyrant", false, version)
	return ShipBuilder.build("zuzu", version)


func _aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is MeshInstance3D and c.visible and not c.name.begins_with("FX_"):
			var b: AABB = (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
		stack.append_array(c.get_children())
	return box


func _load_models() -> void:
	for s in slots:
		s.pivot.queue_free()
	slots.clear()
	for v in VERSIONS:
		var pivot := Node3D.new()
		add_child(pivot)
		var holder := Node3D.new()
		pivot.add_child(holder)
		var m := _make(v)
		holder.add_child(m)
		slots.append({"pivot": pivot, "holder": holder, "version": v})
	await get_tree().process_frame
	for s in slots:
		# center each model on its pivot
		s.pivot.rotation = Vector3.ZERO
		var box := _aabb(s.holder)
		s.holder.position = -box.get_center()
		s.size = box.size.length()
	_layout()


func _layout() -> void:
	if slots.is_empty():
		return
	var size: float = 0.0
	for s in slots:
		size = maxf(size, s.size)
	var shown := []
	for s in slots:
		s.pivot.visible = view == "all" or view == s.version or (view == "AB" and s.version != "OLD")
		if s.pivot.visible:
			shown.append(s)
	var gap := size * 0.95
	for i in shown.size():
		shown[i].pivot.position = Vector3((i - (shown.size() - 1) * 0.5) * gap, 0, 0)
	var dist := size * (1.75 if shown.size() == 3 else (1.3 if shown.size() == 2 else 1.05)) * zoom
	cam.position = Vector3(0, dist * 0.16, dist)
	cam.look_at(Vector3(0, size * 0.06, 0), Vector3.UP)
	title.text = MODELS[model_id]
	var w := get_viewport().get_visible_rect().size
	for i in 3:
		labels[i].visible = i < shown.size()
		if i < shown.size():
			labels[i].text = CAPTION[shown[i].version]
			labels[i].size = Vector2(w.x / shown.size(), 30)
			labels[i].position = Vector2(w.x / shown.size() * i, 54)


func _process(delta: float) -> void:
	t += delta
	if spin and not dragging:
		spin_angle += delta * spin_speed
	for s in slots:
		s.pivot.rotation = Vector3(0, spin_angle, 0)
	if rig:
		_place_rig()
	if quit_after > 0 and t >= quit_after:
		if shot_path != "":
			spin = false
			get_viewport().get_texture().get_image().save_png(shot_path)
			shot_path = ""
		get_tree().quit()


func model_size() -> float:
	var size := 0.0
	for s in slots:
		size = maxf(size, s.get("size", 0.0))
	return size


func _place_rig() -> void:
	var target := Vector3.ZERO
	var n := 0
	var missing := false
	for s in slots:
		if not s.pivot.visible:
			continue
		var f: Node3D = s.pivot.find_child(rig_focus, true, false) if rig_focus != "" else null
		if rig_focus != "" and f == null:
			missing = true      # the old model has no such part: stay back so the camera doesn't end up inside it
		target += f.global_position if f else s.pivot.global_position
		n += 1
	if n > 0:
		target /= n
	var e := deg_to_rad(rig_elev)
	var d := rig_dist * model_size() * (2.6 if missing else 1.0)
	cam.position = target + Vector3(sin(deg_to_rad(rig_side)) * cos(e), sin(e), cos(deg_to_rad(rig_side)) * cos(e)) * d
	cam.look_at(target, Vector3.UP)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1:
				model_id = "tyrant"
				_load_models()
			KEY_2:
				model_id = "wobble"
				_load_models()
			KEY_F:
				var order := ["all", "OLD", "A", "B"]
				view = order[(order.find(view) + 1) % order.size()]
				_layout()
			KEY_T:
				sky_mode = "space" if sky_mode == "earth" else "earth"
				_apply_sky()
			KEY_SPACE:
				spin = not spin
			KEY_ESCAPE:
				get_tree().quit()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			zoom = maxf(0.35, zoom * 0.9)
			_layout()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			zoom = minf(2.5, zoom * 1.1)
			_layout()
	elif e is InputEventMouseMotion and dragging:
		spin_angle += e.relative.x * 0.01
