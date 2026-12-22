class_name Debris
extends RigidBody3D
## A loose piece of the town. Light enough for a marble to push. Shrinks away after a while.

var mesh_node: MeshInstance3D
var age := 0.0
var life := 9.0
var _size := Vector3.ONE


func expire() -> void:
	age = maxf(age, life - 0.4)


func _physics_process(delta: float) -> void:
	age += delta
	if global_position.y < -40.0:
		queue_free()
		return
	if age > life:
		if not freeze:
			freeze = true
			collision_layer = 0
			collision_mask = 0
			_size = mesh_node.scale
		var k := clampf(1.0 - (age - life) * 1.6, 0.0, 1.0)
		mesh_node.scale = _size * maxf(k, 0.001)
		if k <= 0.0:
			queue_free()
