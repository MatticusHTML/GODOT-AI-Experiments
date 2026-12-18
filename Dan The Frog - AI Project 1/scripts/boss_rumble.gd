class_name BossRumble
extends Node
## What YOU feel when the Final Boss boosts close to you: the camera shakes.
## (His roar now comes from his car, see boost_audio.gd. The red screen-edge pulse belongs to his stun, see boss_stun.gd.)

const SHAKE_RANGE := 130.0  # meters. Closer than this and the camera starts shaking.

var boss: Car
var player: Car
var camera: ChaseCamera
var strength := 0.0


func setup(boss_car: Car, player_car: Car, chase: ChaseCamera) -> void:
	boss = boss_car
	player = player_car
	camera = chase


func _physics_process(delta: float) -> void:
	var on := boss.boosting and not boss.finished and not player.finished
	strength = move_toward(strength, 1.0 if on else 0.0, delta * (8.0 if on else 1.4))
	var closeness := clampf(1.0 - boss.position.distance_to(player.position) / SHAKE_RANGE, 0.0, 1.0)
	camera.shake = strength * closeness * 0.13
