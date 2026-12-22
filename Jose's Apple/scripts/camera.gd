extends Camera3D
## Slowly circles the tree. Drag with the mouse to look around, wheel to zoom, Space or a click to shake.

@export var farthest := 11.0  ## how far the wheel can zoom out

var yaw := 0.35
var pitch := 0.06
var distance := 6.6
var film := false  ## true while a recording script moves the camera
var _drag := 0.0

@onready var orchard: Node3D = get_parent()


func _process(delta: float) -> void:
	if film:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		yaw += delta * 0.05
	var focus := Vector3(0, 1.85 + orchard.lift, 0)
	var p := focus + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	p.y = maxf(p.y, orchard.ground_height(p.x, p.z) + 0.25)
	look_at_from_position(p, focus)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= e.relative.x * 0.006
		pitch = clampf(pitch + e.relative.y * 0.005, -0.25, 1.1)
		_drag += e.relative.length()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(2.6, distance * 0.92)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(farthest, distance * 1.08)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_drag = 0.0
			elif _drag < 6.0:
				orchard.shake_tree()
	elif e.is_action_pressed("ui_accept"):
		orchard.shake_tree()
