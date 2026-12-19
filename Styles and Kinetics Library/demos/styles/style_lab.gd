extends Control
## ART STYLE LAB. One little 3D scene (a cottage, trees, rocks and a bouncy critter) drawn in twelve different art styles.
## Left / Right flips through them. G shows ALL of them at once so you can compare. Drag to orbit, wheel to zoom.
##
## How it works: every style gets its own SubViewport with its OWN copy of the scene, built with that style's
## materials (toon, flat, neon...), then a full-screen post shader (shaders/post_style.gdshader) adds the
## screen-space part (palette, scanlines, hatching, halftone...). Look at `_material()` for the 3D half
## and `STYLES` for the post half.
##
## NEEDS: shaders/style_toon.gdshader  style_outline.gdshader  style_flat.gdshader  style_neon.gdshader
##        style_sun.gdshader  post_style.gdshader   lib/kit.gd  lib/synth.gd
## REUSE: each style is independent. Copy the shader files for the look you want; the notes at the top of
## each .gdshader say how to hook it up.

# A 16-color palette (this one is "Sweetie 16" by GrafxKid, free to use). Swap in any palette you like.
const PALETTE16 := ["#1a1c2c", "#5d275d", "#b13e53", "#ef7d57", "#ffcd75", "#a7f070", "#38b764", "#257179",
	"#29366f", "#3b5dc9", "#41a6f6", "#73eff7", "#f4f4f4", "#94b0c2", "#566c86", "#333c57"]
const GAMEBOY := ["#0f380f", "#306230", "#8bac0f", "#9bbc0f"]

# mode = which look post_style.gdshader applies. shrink = render small then scale up (chunky pixels).
const STYLES := [
	{"id": "plain", "name": "Plain (reference)", "desc": "Standard lit materials. The baseline to compare against.", "mode": 0, "shrink": 1},
	{"id": "pixel", "name": "Pixel Art", "desc": "Rendered tiny, locked to a 16-color palette with ordered dithering.", "mode": 1, "shrink": 4, "nearest": true},
	{"id": "gameboy", "name": "Game Boy", "desc": "Four shades of green. That is the whole palette.", "mode": 2, "shrink": 5, "nearest": true},
	{"id": "lowpoly", "name": "Low Poly", "desc": "Few triangles, flat shaded, every facet visible.", "mode": 0, "shrink": 1},
	{"id": "cel", "name": "Cel / Toon + Outlines", "desc": "Banded light, rim glow, and black outlines from an inverted hull.", "mode": 0, "shrink": 1},
	{"id": "neon", "name": "Neon Synthwave", "desc": "Dark bodies, glowing wire lines, a striped sun and heavy bloom.", "mode": 0, "shrink": 1},
	{"id": "sketch", "name": "Pencil Sketch", "desc": "Ink edges, cross-hatched shadows and paper grain.", "mode": 4, "shrink": 1},
	{"id": "paper", "name": "Paper Cut", "desc": "Flat layers, few colors, pale cut edges and a paper grain.", "mode": 5, "shrink": 1},
	{"id": "crt", "name": "Retro CRT", "desc": "Curved glass, scanlines, color fringing, glow and a vignette.", "mode": 3, "shrink": 2},
	{"id": "silhouette", "name": "Silhouette", "desc": "Pure black shapes against a glowing sky. Shape is everything.", "mode": 0, "shrink": 1},
	{"id": "halftone", "name": "Halftone Comic", "desc": "Ben-Day dots, flat pop colors and thick inks.", "mode": 6, "shrink": 1},
	{"id": "blueprint", "name": "Blueprint", "desc": "White edge lines over blue graph paper.", "mode": 7, "shrink": 1},
]

var cells: Array = []
var idx := 0
var gallery := false
var yaw := 0.7
var pitch := -0.28
var dist := 11.5
var spin := true
var t := 0.0
var title: Label
var desc: Label
var strip: Strip
var wipe: ColorRect
var _drag := false
var _drag_moved := 0.0

func _ready() -> void:
	KinInput.setup()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in STYLES.size():
		var c := Cell.new()
		c.lab = self
		c.style = STYLES[i]
		c.index = i
		add_child(c)
		cells.append(c)
	var top := Control.new()
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	strip = Strip.new()
	strip.lab = self
	strip.position = Vector2(0, 8)
	top.add_child(strip)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("outline_size", 8)
	title.position = Vector2(24, 36)
	top.add_child(title)
	desc = Label.new()
	desc.add_theme_font_size_override("font_size", 15)
	desc.add_theme_color_override("font_color", Color("#ffe9a8"))
	desc.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	desc.add_theme_constant_override("outline_size", 5)
	desc.position = Vector2(26, 78)
	top.add_child(desc)
	wipe = ColorRect.new()
	wipe.set_anchors_preset(Control.PRESET_FULL_RECT)
	wipe.color = Color(1, 1, 1, 0)
	wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(wipe)
	resized.connect(_layout)
	_layout()
	set_style(0, false)

func set_style(i: int, flash := true) -> void:
	idx = (i + STYLES.size()) % STYLES.size()
	if flash:
		wipe.color = Color(1, 1, 1, 0.55)
		create_tween().tween_property(wipe, "color:a", 0.0, 0.22)
		Synth.play(self, "tick", -4.0, 1.0 + idx * 0.05)
	_layout()

func set_gallery(on: bool) -> void:
	gallery = on
	Synth.play(self, "ok" if on else "back", -6.0)
	_layout()

func _layout() -> void:
	var sz := size
	if sz.x < 10.0:
		sz = get_viewport_rect().size
	for c in cells:
		c.visible = gallery or c.index == idx
		c.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if c.visible else SubViewport.UPDATE_DISABLED
		c.set_single(not gallery)
	if gallery:
		var cols := 4
		var rows := 3
		var gap := 10.0
		var top := 104.0
		var cw := (sz.x - gap * (cols + 1)) / cols
		var ch := (sz.y - top - gap * (rows + 1)) / rows
		for c in cells:
			var col: int = c.index % cols
			var row: int = c.index / cols
			c.position = Vector2(gap + col * (cw + gap), top + gap + row * (ch + gap))
			c.size = Vector2(cw, ch)
			c.show_label(true)
			c.selected = c.index == idx
		title.text = "ALL STYLES AT ONCE"
		desc.text = "click one to look closer     G to go back"
	else:
		var c: Cell = cells[idx]
		c.position = Vector2.ZERO
		c.size = sz
		c.show_label(false)
		title.text = "%d / %d    %s" % [idx + 1, STYLES.size(), STYLES[idx]["name"]]
		desc.text = STYLES[idx]["desc"]
	strip.queue_redraw()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_right") and not gallery:
		set_style(idx + 1)
	elif e.is_action_pressed("ui_left") and not gallery:
		set_style(idx - 1)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_G: set_gallery(not gallery)
			KEY_P: spin = not spin
			KEY_RIGHT, KEY_D: if gallery: set_style(idx + 1)
			KEY_LEFT, KEY_A: if gallery: set_style(idx - 1)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_drag = true
				_drag_moved = 0.0
			else:
				_drag = false
				if gallery and _drag_moved < 6.0:
					for c in cells:
						if c.visible and Rect2(c.position, c.size).has_point(e.position):
							idx = c.index
							gallery = false
							Synth.play(self, "ok", -6.0)
							_layout()
							break
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist = maxf(5.0, dist - 0.7)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist = minf(24.0, dist + 0.7)
	elif e is InputEventMouseMotion and _drag:
		_drag_moved += e.relative.length()
		yaw -= e.relative.x * 0.006
		pitch = clampf(pitch - e.relative.y * 0.004, -1.2, 0.1)

func _process(delta: float) -> void:
	t += delta
	if spin and not _drag:
		yaw += delta * 0.18
	for c in cells:
		if c.visible:
			c.animate(t)

func debug_state() -> Dictionary:
	return {"style": STYLES[idx]["id"], "idx": idx, "gallery": gallery, "cells": cells.size()}

# =====================================================================================================
class Strip extends Control:
	var lab
	func _draw() -> void:
		var n: int = lab.STYLES.size()
		var w := 54.0
		var gap := 6.0
		var total: float = n * (w + gap) - gap
		var x0: float = (lab.size.x - total) * 0.5
		for i in n:
			var r := Rect2(x0 + i * (w + gap), 0, w, 6)
			draw_rect(r, Color("#ffd23f") if i == lab.idx else Color(1, 1, 1, 0.3))

class Cell extends SubViewportContainer:
	var lab
	var style := {}
	var index := 0
	var vp: SubViewport
	var cam: Camera3D
	var light: DirectionalLight3D
	var creature: Node3D
	var crystals: Array = []
	var label: Label
	var selected := false
	var _low := false
	var _post: ShaderMaterial

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		stretch = true
		var sid: String = style["id"]
		_low = sid == "lowpoly"
		vp = SubViewport.new()
		vp.own_world_3d = true
		vp.handle_input_locally = false
		vp.msaa_3d = Viewport.MSAA_DISABLED if style.get("nearest", false) else Viewport.MSAA_2X
		add_child(vp)
		if style.get("nearest", false):
			texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var world := Node3D.new()
		vp.add_child(world)
		var env := _make_env(sid)
		var we := WorldEnvironment.new()
		we.environment = env
		world.add_child(we)
		light = DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-48, -35, 0)
		light.light_energy = 1.1
		light.shadow_enabled = true
		light.directional_shadow_max_distance = 40.0
		if sid == "neon":
			light.light_energy = 0.0
			light.shadow_enabled = false
		world.add_child(light)
		_build_diorama(world)
		cam = Camera3D.new()
		cam.fov = 45.0
		vp.add_child(cam)
		cam.current = true
		var mode: int = style["mode"]
		if mode != 0:
			_post = ShaderMaterial.new()
			_post.shader = load("res://shaders/post_style.gdshader")
			_post.set_shader_parameter("mode", mode)
			var pal: Array = lab.PALETTE16 if mode == 1 else lab.GAMEBOY
			var arr := PackedVector3Array()
			for i in 16:
				var col := Color(pal[mini(i, pal.size() - 1)])
				arr.append(Vector3(col.r, col.g, col.b))
			_post.set_shader_parameter("palette", arr)
			_post.set_shader_parameter("palette_size", pal.size())
			material = _post
		label = Label.new()
		label.text = style["name"]
		label.position = Vector2(8, 4)
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		label.add_theme_constant_override("outline_size", 5)
		label.visible = false
		add_child(label)

	func set_single(single: bool) -> void:
		var shrink: int = style["shrink"]
		stretch_shrink = shrink if single else maxi(1, shrink / 3)
		light.shadow_enabled = single and style["id"] != "neon"

	func show_label(on: bool) -> void:
		label.visible = on

	func animate(t: float) -> void:
		var target := Vector3(0, 1.3, 0)
		var y: float = lab.yaw
		var p: float = lab.pitch
		var d: float = lab.dist
		cam.position = target + Vector3(sin(y) * cos(p), -sin(p), cos(y) * cos(p)) * d
		cam.look_at(target)
		creature.position.y = absf(sin(t * 3.0)) * 0.35
		creature.rotation.y = sin(t * 1.1) * 0.7
		creature.scale = Vector3(1.0 + sin(t * 6.0) * 0.04, 1.0 - sin(t * 6.0) * 0.04, 1.0 + sin(t * 6.0) * 0.04)
		for i in crystals.size():
			var cr: Node3D = crystals[i]
			cr.position.y = 2.6 + sin(t * 1.5 + i * 2.0) * 0.25
			cr.rotation.y = t * (0.8 + i * 0.3)

	func _draw() -> void:
		if selected and lab.gallery:
			draw_rect(Rect2(Vector2.ZERO, size), Color("#ffd23f"), false, 4.0)

	# ---------------------------------------------------------------- environment
	func _make_env(sid: String) -> Environment:
		var env := Environment.new()
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.ambient_light_energy = 0.55
		match sid:
			"neon":
				env.background_mode = Environment.BG_COLOR
				env.background_color = Color("#09021a")
				env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				env.ambient_light_color = Color("#200840")
				env.glow_enabled = true
				env.glow_intensity = 1.4
				env.glow_bloom = 0.25
				env.glow_hdr_threshold = 0.8
				env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
				env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			"sketch", "paper", "blueprint", "halftone":
				env.background_mode = Environment.BG_COLOR
				env.background_color = {"sketch": Color("#f3efe4"), "paper": Color("#ffd9a0"), "blueprint": Color("#10306a"), "halftone": Color("#ffe14d")}[sid]
				env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				env.ambient_light_color = Color(0.8, 0.8, 0.9)
				env.ambient_light_energy = 0.7
			"silhouette":
				env = _sky_env(Color("#ff7a2e"), Color("#ffe3a0"), Color("#ffc46b"))
				env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			"lowpoly":
				env = _sky_env(Color("#6aa8ff"), Color("#ffd6e8"), Color("#8a9ad0"))
				env.fog_enabled = true
				env.fog_light_color = Color("#ffd6e8")
				env.fog_density = 0.004
			"crt":
				env = _sky_env(Color("#101a5a"), Color("#4a5ad0"), Color("#202a70"))
			_:
				env = _sky_env(Color("#3f8cff"), Color("#cfe6ff"), Color("#9ab0c8"))
		return env

	func _sky_env(top: Color, horizon: Color, ground: Color) -> Environment:
		var m := ProceduralSkyMaterial.new()
		m.sky_top_color = top
		m.sky_horizon_color = horizon
		m.ground_horizon_color = horizon
		m.ground_bottom_color = ground
		var sky := Sky.new()
		sky.sky_material = m
		var env := Environment.new()
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.4
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		return env

	# ---------------------------------------------------------------- materials: the 3D half of each style
	func _material(role: String, col: Color) -> Material:
		var sid: String = style["id"]
		match sid:
			"lowpoly":
				var m := ShaderMaterial.new()
				m.shader = load("res://shaders/style_flat.gdshader")
				m.set_shader_parameter("albedo", col)
				m.set_shader_parameter("facet_noise", 0.14)
				return m
			"cel", "pixel", "gameboy", "sketch", "halftone":
				var m := ShaderMaterial.new()
				m.shader = load("res://shaders/style_toon.gdshader")
				m.set_shader_parameter("albedo", col)
				m.set_shader_parameter("bands", 2 if sid == "sketch" else 3)
				m.set_shader_parameter("rim_amount", 0.0 if sid == "sketch" or sid == "gameboy" else 0.2)
				m.set_shader_parameter("spec_size", 0.06 if sid == "cel" else 0.0)
				if sid == "cel":
					var o := ShaderMaterial.new()
					o.shader = load("res://shaders/style_outline.gdshader")
					o.set_shader_parameter("thickness", 0.035)
					m.next_pass = o
				return m
			"neon":
				var m := ShaderMaterial.new()
				m.shader = load("res://shaders/style_neon.gdshader")
				var lines := {"ground": Color("#00e5ff"), "wall": Color("#ff2bd6"), "roof": Color("#ff2bd6"), "wood": Color("#ff8a1e"),
					"leaf": Color("#27ff7a"), "rock": Color("#9a5cff"), "creature": Color("#ffe14d"), "accent": Color("#ffffff"), "glow": Color("#ffffff"), "eye": Color("#ffffff")}
				m.set_shader_parameter("line_color", lines.get(role, Color("#ff2bd6")))
				m.set_shader_parameter("world_space", role == "ground")
				m.set_shader_parameter("grid", 1.0 if role == "ground" else 3.0)
				if role == "eye":
					m.set_shader_parameter("fill_color", Color("#ffffff"))
					m.set_shader_parameter("glow", 0.3)
				return m
			"silhouette":
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.albedo_color = Color("#0b0612") if role != "glow" else Color("#fff0b0")
				return m
			"paper":
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.albedo_color = col
				return m
			_:
				var m := StandardMaterial3D.new()
				m.albedo_color = col
				m.roughness = 0.75
				if role == "glow":
					m.emission_enabled = true
					m.emission = col
					m.emission_energy_multiplier = 1.5
				return m

	# ---------------------------------------------------------------- the little diorama (same in every style)
	func _add(parent: Node3D, mesh: Mesh, role: String, col: Color, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _material(role, col)
		mi.position = pos
		mi.rotation_degrees = rot
		mi.scale = scl
		parent.add_child(mi)
		return mi

	func _sph(r: float) -> SphereMesh:
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = 7 if _low else 32
		m.rings = 4 if _low else 16
		return m

	func _cyl(rt: float, rb: float, h: float) -> CylinderMesh:
		var m := CylinderMesh.new()
		m.top_radius = rt
		m.bottom_radius = rb
		m.height = h
		m.radial_segments = 6 if _low else 32
		m.rings = 1
		return m

	func _box(s: Vector3) -> BoxMesh:
		var m := BoxMesh.new()
		m.size = s
		return m

	func _build_diorama(world: Node3D) -> void:
		var sid: String = style["id"]
		# ground island
		_add(world, _cyl(6.0, 5.6, 0.7), "ground", Color("#6fbf5a"), Vector3(0, -0.35, 0))
		_add(world, _cyl(5.6, 3.2, 1.4), "rock", Color("#8a6a4a"), Vector3(0, -1.4, 0))
		_add(world, _box(Vector3(1.3, 0.05, 6.0)), "ground", Color("#d9b77a"), Vector3(0.6, 0.03, 2.2), Vector3(0, 12, 0))
		# cottage
		var house := Node3D.new()
		house.position = Vector3(-2.6, 0, -1.6)
		house.rotation_degrees.y = 25
		world.add_child(house)
		_add(house, _box(Vector3(2.4, 1.6, 2.0)), "wall", Color("#f1e3c8"), Vector3(0, 0.8, 0))
		var roof := PrismMesh.new()
		roof.size = Vector3(2.9, 1.2, 2.4)
		_add(house, roof, "roof", Color("#d9534f"), Vector3(0, 2.2, 0))
		_add(house, _box(Vector3(0.5, 0.9, 0.08)), "wood", Color("#8a5a3c"), Vector3(0.4, 0.45, 1.02))
		_add(house, _box(Vector3(0.5, 0.5, 0.08)), "glow", Color("#ffe27a"), Vector3(-0.6, 1.0, 1.02))
		_add(house, _box(Vector3(0.4, 0.9, 0.4)), "rock", Color("#9aa0a6"), Vector3(0.8, 2.5, -0.4))
		# trees
		for p in [Vector3(3.0, 0, -2.4), Vector3(-0.4, 0, -3.6), Vector3(3.8, 0, 0.8), Vector3(-4.2, 0, 1.6)]:
			var h := 0.9 + fmod(absf(p.x * 1.7 + p.z), 0.6)
			_add(world, _cyl(0.14, 0.2, 0.8), "wood", Color("#8a5a3c"), p + Vector3(0, 0.4, 0))
			_add(world, _cyl(0.0, 0.95, h * 1.6), "leaf", Color("#3f9d4a"), p + Vector3(0, 1.1 + h * 0.4, 0))
			_add(world, _cyl(0.0, 0.7, h * 1.3), "leaf", Color("#4fb85a"), p + Vector3(0, 1.9 + h * 0.5, 0))
		# rocks
		for r in [[Vector3(1.8, 0.25, -1.0), 0.45], [Vector3(-1.2, 0.2, 2.8), 0.35], [Vector3(4.2, 0.2, -0.8), 0.3], [Vector3(-3.6, 0.25, -3.4), 0.5]]:
			_add(world, _sph(r[1]), "rock", Color("#9aa0a6"), r[0], Vector3(0, 30, 0), Vector3(1.0, 0.7, 1.2))
		# the critter
		creature = Node3D.new()
		creature.position = Vector3(1.1, 0, 1.2)
		world.add_child(creature)
		_add(creature, _sph(0.7), "creature", Color("#ff9a3d"), Vector3(0, 0.8, 0), Vector3.ZERO, Vector3(1.0, 0.95, 1.0))
		_add(creature, _sph(0.42), "accent", Color("#ffe2b8"), Vector3(0, 0.62, 0.38), Vector3.ZERO, Vector3(1.0, 0.9, 0.6))
		for s in [-1.0, 1.0]:
			_add(creature, _sph(0.17), "eye", Color.WHITE, Vector3(s * 0.26, 1.05, 0.55))
			_add(creature, _sph(0.085), "wood", Color("#1a1030"), Vector3(s * 0.26, 1.04, 0.69))
			_add(creature, _cyl(0.0, 0.2, 0.55), "creature", Color("#ff9a3d"), Vector3(s * 0.38, 1.7, -0.02), Vector3(0, 0, -s * 18))
			_add(creature, _sph(0.2), "accent", Color("#ffe2b8"), Vector3(s * 0.32, 0.1, 0.2), Vector3.ZERO, Vector3(1, 0.6, 1.3))
		# floating crystals
		for i in 3:
			var cr := Node3D.new()
			cr.position = Vector3(-1.8 + i * 1.6, 2.6, 2.2 - i * 0.6)
			world.add_child(cr)
			_add(cr, _box(Vector3(0.5, 0.9, 0.5)), "glow", [Color("#7de3ff"), Color("#ff7de0"), Color("#ffe27a")][i], Vector3.ZERO, Vector3(0, 0, 35))
			crystals.append(cr)
		# the neon style gets a big striped sun behind everything
		if sid == "neon":
			var q := QuadMesh.new()
			q.size = Vector2(22, 22)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			var sm := ShaderMaterial.new()
			sm.shader = load("res://shaders/style_sun.gdshader")
			mi.material_override = sm
			mi.position = Vector3(0, 9, -30)
			world.add_child(mi)
