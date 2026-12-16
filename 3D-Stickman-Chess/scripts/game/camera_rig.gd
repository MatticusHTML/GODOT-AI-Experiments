## A camera that circles the board. Turns to face whichever player is up.
class_name CameraRig
extends Node3D

const GAME_PITCH := -0.96
const GAME_DISTANCE := 11.2

var yaw := PI
var pitch := GAME_PITCH
var distance := GAME_DISTANCE
var menu_orbit := true
var cam := Camera3D.new()

var _tween: Tween
var _shake := 0.0


func _ready() -> void:
	cam.fov = 52.0
	add_child(cam)
	cam.current = true


func face_team(team: int, seconds := 1.4) -> void:
	var target := PI if team == ChessRules.BLACK else 0.0
	# Take the short way around.
	target = yaw + wrapf(target - yaw, -PI, PI)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "yaw", target, seconds)
	_tween.tween_property(self, "pitch", GAME_PITCH, seconds)
	_tween.tween_property(self, "distance", GAME_DISTANCE, seconds)


func orbit(dx: float, dy: float) -> void:
	if _tween:
		_tween.kill()
	yaw -= dx
	pitch = clampf(pitch - dy, -1.45, -0.28)


func zoom(amount: float) -> void:
	if _tween:
		_tween.kill()
	distance = clampf(distance + amount, 6.0, 13.5)


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _process(delta: float) -> void:
	var y := yaw
	var p := pitch
	var d := distance
	if menu_orbit:
		yaw += delta * 0.07
		y = yaw
		p = -0.42
		d = 9.6
	var target := Vector3(0, 0.45, 0)
	var offset := Vector3(0, 0, d).rotated(Vector3.RIGHT, p).rotated(Vector3.UP, y)
	cam.position = target + offset
	cam.look_at(target)
	if _shake > 0.001:
		cam.position += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * _shake
		_shake = lerpf(_shake, 0.0, 1.0 - exp(-delta * 7.0))
