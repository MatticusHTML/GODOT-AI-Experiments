class_name Flicker
extends OmniLight3D
## A street lamp that buzzes and sometimes goes dark for a moment.

var base := 2.0
var _t := 0.0
var _dark := 0.0


func _ready() -> void:
	base = light_energy
	_t = randf() * 10.0


func _process(delta: float) -> void:
	_t += delta
	if _dark > 0.0:
		_dark -= delta
		light_energy = base * 0.04
		return
	var n := sin(_t * 13.0) * sin(_t * 7.3) * 0.5 + 0.5
	light_energy = base * (0.82 + 0.18 * n)
	if randf() < 0.0015:
		_dark = randf_range(0.08, 0.45)
