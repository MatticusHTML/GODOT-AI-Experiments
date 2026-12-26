class_name Fog
extends Node3D
## Shows what your team can see. Every operator sends out rays like a torch beam;
## the lit shape is painted on a small map, and the shader darkens the rest.

const AREA := Rect2(-8, -8, 40, 38)
const MAP := Vector2i(512, 486)

var battle: Battle
var _view: SubViewport
var _painter: Node2D
var _cover: MeshInstance3D
var _shapes: Array[Dictionary] = []


func setup(p_battle: Battle) -> void:
	battle = p_battle
	_view = SubViewport.new()
	_view.size = MAP
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.size = MAP
	_view.add_child(back)
	_painter = Node2D.new()
	_view.add_child(_painter)
	_painter.draw.connect(_paint)
	_cover = MeshInstance3D.new()
	var quad := QuadMesh.new()
	_cover.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/fog.gdshader")
	mat.set_shader_parameter("seen", _view.get_texture())
	mat.set_shader_parameter("area", Vector4(AREA.position.x, AREA.position.y, AREA.size.x, AREA.size.y))
	mat.render_priority = -100
	_cover.material_override = mat
	_cover.extra_cull_margin = 16384.0
	_cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cover)


## Work out the shape each operator can see.
func refresh() -> void:
	_shapes.clear()
	for u in battle.units:
		if u.team != 0 or not u.alive or u.stunned > 0.0:
			continue
		var all_around := u.is_drone()
		var reach := 7.0 if all_around else GameData.SIGHT_RANGE
		var half := PI if all_around else deg_to_rad(GameData.SIGHT_ANGLE)
		_shapes.append(_fan(u, half, reach, 90 if all_around else 80))
		if not all_around:
			_shapes.append(_fan(u, PI, GameData.FEEL_RANGE, 24))
	_painter.queue_redraw()


func _fan(u: Operator, half: float, reach: float, count: int) -> Dictionary:
	var points := PackedVector2Array([_to_map(u.position)])
	var colors := PackedColorArray([Color.WHITE])
	var from := u.eyes()
	for i in count + 1:
		var a := u.look.rotation.y - half + 2.0 * half * i / count
		var dir := Vector3(sin(a), 0, cos(a))
		var d := reach
		var hit := battle.house.ray(from, from + dir * reach, 1)
		if not hit.is_empty():
			d = minf(reach, from.distance_to(hit["position"]) + 0.45)   # light up the wall itself too
		points.append(_to_map(u.position + dir * d))
		var fade := 1.0 - smoothstep(reach * 0.55, reach, d) * 0.8
		colors.append(Color(fade, fade, fade))
	return {"points": points, "colors": colors}


func _paint() -> void:
	for s in _shapes:
		var points: PackedVector2Array = s["points"]
		var index := PackedInt32Array()
		for i in range(1, points.size() - 1):
			index.append_array([0, i, i + 1])
		RenderingServer.canvas_item_add_triangle_array(_painter.get_canvas_item(), index, points, s["colors"])


func _to_map(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - AREA.position) / AREA.size * Vector2(MAP)
