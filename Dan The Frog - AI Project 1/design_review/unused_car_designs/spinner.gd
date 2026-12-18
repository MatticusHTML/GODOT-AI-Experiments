class_name Spinner
extends Node3D
## Slowly spins and/or bobs whatever is inside it. Used for halos and hover cars.

@export var spin := Vector3.ZERO  # radians per second
@export var bob := 0.0            # meters up and down

var clock := 0.0
var home := 0.0


func _ready() -> void:
	home = position.y


func _process(delta: float) -> void:
	clock += delta
	rotation += spin * delta
	position.y = home + sin(clock * 2.2) * bob
