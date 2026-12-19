class_name Kit
extends RefCounted
## Small helpers the 2D demos share: platforms, text pops, particle bursts, hit stop, backdrops.
##
## REUSE: copy this file (and shaders/backdrop.gdshader if you use Kit.backdrop). Nothing else needed.

## Mouse position in world coordinates. Same as node.get_global_mouse_position(); the tests set Kit.test_mouse
## (a screen position) so scripted runs can aim without touching the real pointer.
static var test_mouse := Vector2(-99999, -99999)
static func mouse(node: CanvasItem) -> Vector2:
	if test_mouse.x > -90000.0:
		return node.get_canvas_transform().affine_inverse() * test_mouse
	return node.get_global_mouse_position()

## Mouse position in SCREEN pixels (for 3D picking). Honors Kit.test_mouse like Kit.mouse does.
static func screen_mouse(node: Node) -> Vector2:
	if test_mouse.x > -90000.0:
		return test_mouse
	return node.get_viewport().get_mouse_position()

## A solid rectangle (collision + a glowing look). rect is in the parent's coordinates.
static func platform(parent: Node, rect: Rect2, fill := Color("#2a2466"), edge := Color("#6ee7ff"), layer := 1) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = layer
	b.position = rect.get_center()
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = rect.size
	cs.shape = sh
	b.add_child(cs)
	var half := rect.size * 0.5
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	poly.color = fill
	b.add_child(poly)
	var line := Line2D.new()
	line.points = PackedVector2Array([Vector2(-half.x, half.y), -half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	line.width = 3.0
	line.default_color = edge
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	b.add_child(line)
	# thin bright top edge so platforms read from far away
	var top := Line2D.new()
	top.points = PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y)])
	top.width = 5.0
	top.default_color = edge.lightened(0.35)
	b.add_child(top)
	parent.add_child(b)
	return b

## A solid slanted polygon (world coordinates).
static func poly_body(parent: Node, points: PackedVector2Array, fill := Color("#2a2466"), edge := Color("#6ee7ff")) -> StaticBody2D:
	var b := StaticBody2D.new()
	var cs := CollisionPolygon2D.new()
	cs.polygon = points
	b.add_child(cs)
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = fill
	b.add_child(poly)
	var line := Line2D.new()
	var closed := points.duplicate()
	closed.append(points[0])
	line.points = closed
	line.width = 3.0
	line.default_color = edge
	b.add_child(line)
	parent.add_child(b)
	return b

static func label(parent: Node, text: String, pos: Vector2, size := 18, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", maxi(2, size / 6))
	parent.add_child(l)
	return l

## Text that pops up, floats and fades away ("+10", "CRIT!", "OOF").
static func pop_text(parent: Node, text: String, pos: Vector2, color := Color.WHITE, size := 26) -> void:
	var l := label(parent, text, pos, size, color)
	l.pivot_offset = l.size * 0.5
	l.position -= l.size * 0.5
	l.scale = Vector2(0.4, 0.4)
	l.z_index = 100
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector2(1.25, 1.25), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(l.queue_free)

## One-shot burst of little squares (dust, sparks, confetti).
static func burst(parent: Node, pos: Vector2, color := Color.WHITE, count := 14, speed := 220.0, life := 0.5, size := 4.0, gravity := 500.0, spread := 180.0, dir := Vector2.UP) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, gravity)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.4
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = g
	p.finished.connect(p.queue_free)
	p.z_index = 50
	parent.add_child(p)
	return p

## Freeze the whole game for a blink so hits feel heavy. Uses a timer that ignores the slowdown.
static func hit_stop(node: Node, duration := 0.06, time_scale := 0.04) -> void:
	if not node.is_inside_tree() or Engine.time_scale < 0.1:
		return
	var prev := Engine.time_scale
	Engine.time_scale = time_scale
	node.get_tree().create_timer(duration, true, false, true).timeout.connect(func(): Engine.time_scale = prev)

## An expanding ring (shockwaves, landings, pickups).
static func ring(parent: Node, pos: Vector2, color := Color.WHITE, radius := 60.0, time := 0.35, width := 4.0) -> void:
	var r := Ring.new()
	r.position = pos
	r.color = color
	r.max_radius = radius
	r.width = width
	r.z_index = 60
	parent.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "t", 1.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(r.queue_free)

class Ring extends Node2D:
	var t := 0.0:
		set(v):
			t = v
			queue_redraw()
	var color := Color.WHITE
	var max_radius := 60.0
	var width := 4.0
	func _draw() -> void:
		var c := color
		c.a = 1.0 - t
		draw_arc(Vector2.ZERO, max_radius * t, 0.0, TAU, 48, c, maxf(1.0, width * (1.0 - t)), true)

## Animated full-screen backdrop behind everything. Returns its ShaderMaterial (set "scroll" to your camera position).
## kind: 0 synthwave sunset + grid, 1 dusk hills + stars, 2 deep space, 3 studio dots, 4 dark grid
static func backdrop(parent: Node, kind := 0, top := Color("#12063a"), bottom := Color("#f2408c"), accent := Color("#38e8ff")) -> ShaderMaterial:
	var layer := CanvasLayer.new()
	layer.layer = -50
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/backdrop.gdshader")
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("top_color", top)
	mat.set_shader_parameter("bottom_color", bottom)
	mat.set_shader_parameter("accent", accent)
	rect.material = mat
	layer.add_child(rect)
	parent.add_child(layer)
	return mat

## Add a plain glowing HUD line in a CanvasLayer (for live numbers like speed, state).
static func hud_label(parent: Node, pos := Vector2(20, 20), size := 16) -> Label:
	var layer := CanvasLayer.new()
	layer.layer = 5
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("#cfe9ff"))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	layer.add_child(l)
	parent.add_child(layer)
	return l

## Move toward a value but never overshoot: classic acceleration helper.
static func approach(current: float, target: float, step: float) -> float:
	return move_toward(current, target, step)

## Frame-rate independent smoothing factor: lerp(a, b, Kit.smooth(10.0, delta)).
static func smooth(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)
