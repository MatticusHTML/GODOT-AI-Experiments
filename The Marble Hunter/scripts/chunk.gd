class_name Chunk
extends RigidBody3D
## One breakable piece of the neighborhood: a bit of wall, a fence board, a tree...
## It starts frozen in place. When the monster hits it, it is released and tumbles.
## A piece that loses everything it was resting on also drops, so houses collapse.

var broken := false
var reach := 1.0          # roughly half the size of the piece
var half_h := 0.5         # used to decide what is resting on what
var supports := 0         # how many pieces it rests on
var dependents: Array[Chunk] = []   # pieces resting on this one
var mesh_node: MeshInstance3D
var age := 0.0
var _gone := false


func _ready() -> void:
	set_physics_process(false)


func shatter(impulse: Vector3, spin: Vector3) -> void:
	if broken:
		return
	broken = true
	remove_from_group("intact")
	add_to_group("debris")
	freeze = false
	sleeping = false
	apply_central_impulse(impulse)
	angular_velocity = spin
	set_physics_process(true)
	for d in dependents:
		if is_instance_valid(d):
			d.lose_support()


func lose_support() -> void:
	supports -= 1
	if supports <= 0 and not broken:
		await get_tree().create_timer(randf_range(0.08, 0.35)).timeout
		if is_instance_valid(self) and not broken:
			var wobble := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * mass * 0.5
			shatter(wobble, Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)))


## Makes the piece start shrinking away soon (used to keep the rubble count down).
func expire() -> void:
	age = maxf(age, 8.6)


func _physics_process(delta: float) -> void:
	age += delta
	if global_position.y < -30.0:
		queue_free()
		return
	if age > 9.0:
		if not _gone:
			_gone = true
			freeze = true
			collision_layer = 0
			collision_mask = 0
		var k := clampf(1.0 - (age - 9.0), 0.0, 1.0)
		mesh_node.scale = Vector3.ONE * k
		if k <= 0.0:
			queue_free()
