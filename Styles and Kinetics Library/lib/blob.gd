class_name Blob
extends Node2D
## A cute procedurally drawn character (a rounded blob with eyes) that squashes and stretches.
## The origin is at its FEET, so scaling squashes it into the ground like it should.
##
## REUSE: copy this file. Add a Blob as a child of your character body, then:
##   blob.punch(Vector2(0.3, -0.3))   # a wobbly squash (x wide, y flat)
##   blob.look = Vector2(1, 0)        # where the eyes point
##   blob.stretch = Vector2(-0.1, 0.15)  # a steady lean (e.g. from speed), eased in for you


@export var color := Color("#ffd23f")
@export var outline := Color("#2a1448")
@export var size := Vector2(40, 44)
@export var eyes := true
var look := Vector2.RIGHT
var stretch := Vector2.ZERO          # steady offset added on top of the wobble
var _wob := Vector2.ZERO
var _wob_v := Vector2.ZERO
var _blink := 0.0
var _next_blink := 2.0
var tint_flash := 0.0                # 0..1 flash to white (hits)

func punch(amount: Vector2) -> void:
	_wob_v += amount * 22.0

func _process(delta: float) -> void:
	# damped spring on the wobble
	_wob_v += (-260.0 * _wob - 16.0 * _wob_v) * delta
	_wob += _wob_v * delta
	var target := Vector2.ONE + stretch + _wob
	scale = scale.lerp(target, Kit.smooth(30.0, delta))
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = 0.12
		_next_blink = randf_range(1.5, 4.0)
	_blink = maxf(0.0, _blink - delta)
	tint_flash = maxf(0.0, tint_flash - delta * 6.0)
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var r := minf(w, h) * 0.42
	var pts := _rounded_rect(Rect2(-w * 0.5, -h, w, h), r)
	var fill := color.lerp(Color.WHITE, tint_flash)
	draw_colored_polygon(pts, fill)
	# soft belly highlight
	var hl := _rounded_rect(Rect2(-w * 0.34, -h * 0.92, w * 0.5, h * 0.3), r * 0.5)
	draw_colored_polygon(hl, Color(1, 1, 1, 0.25))
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, outline, 3.0, true)
	if eyes:
		var ex := w * 0.2
		var ey := -h * 0.62
		var lx := clampf(look.x, -1.0, 1.0)
		var ly := clampf(look.y, -1.0, 1.0)
		for s in [-1.0, 1.0]:
			var c := Vector2(s * ex + lx * w * 0.07, ey + ly * h * 0.04)
			var open := 0.15 if _blink > 0.0 else 1.0
			draw_set_transform(c, 0.0, Vector2(1.0, open))
			draw_circle(Vector2.ZERO, w * 0.15, Color.WHITE)
			draw_circle(Vector2(lx * w * 0.05, ly * w * 0.05), w * 0.075, outline)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func _rounded_rect(rc: Rect2, radius: float) -> PackedVector2Array:
	var r := minf(radius, minf(rc.size.x, rc.size.y) * 0.5 - 0.01)
	var pts := PackedVector2Array()
	var corners := [
		[Vector2(rc.end.x - r, rc.position.y + r), -PI / 2.0],
		[Vector2(rc.end.x - r, rc.end.y - r), 0.0],
		[Vector2(rc.position.x + r, rc.end.y - r), PI / 2.0],
		[Vector2(rc.position.x + r, rc.position.y + r), PI],
	]
	for c in corners:
		var center: Vector2 = c[0]
		var a0: float = c[1]
		for i in range(7):
			var a := a0 + (PI / 2.0) * float(i) / 6.0
			pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts
