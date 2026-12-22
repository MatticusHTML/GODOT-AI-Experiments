class_name Land
extends Node3D
## Streams a baked landscape (assets/land/<name>_height.exr + _aux.png, made by tools/level_overhaul/*_land.py).
## The map lives in "path space": u = side offset from the flight path, d = meters flown. The ground is a grid of tiles whose
## vertices are lifted by the height map on the graphics card: fine tiles near the squad, coarser ones further away.
## Past the end of the map it runs back the other way, so a long boss fight never runs out of land.

const LAYER := 1 << 10           # render layer of the ground, so a light can leave it out
const TILE := 128.0
const STEPS := [1.0, 2.0, 4.0, 8.0, 16.0]
const SHIFT := 25.0
const BEND := 0.0011

var info: Dictionary
var img: Image
var mat: ShaderMaterial
var base_y := -11.0
var view := 2200.0
var half := 1080.0
var finest := 0                 # 0 = 1 m tiles near the squad, 1 = 2 m
var tiles: Dictionary = {}      # Vector2i -> MeshInstance3D
var meshes: Array = []
var _last := Vector2i(1 << 20, 0)
var _w := 0
var _h := 0
var _m := 1.0
var _u0 := 0.0
var _d0 := 0.0


static func path_x(z: float) -> float:
	return sin(-z * BEND) * SHIFT


func setup(land_name: String, material: ShaderMaterial, ground_y: float) -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://assets/land/%s.json" % land_name))
	var tex: Texture2D = load("res://assets/land/%s_height.exr" % land_name)
	img = tex.get_image()
	_w = img.get_width()
	_h = img.get_height()
	_m = info.m
	_u0 = info.u0
	_d0 = info.d0
	base_y = ground_y
	mat = material
	mat.set_shader_parameter("height_map", tex)
	mat.set_shader_parameter("aux_map", load("res://assets/land/%s_aux.png" % land_name))
	mat.set_shader_parameter("map_origin", Vector2(_u0, _d0))
	mat.set_shader_parameter("map_size", Vector2(_w * _m, _h * _m))
	mat.set_shader_parameter("base_y", base_y)
	for s in STEPS:
		meshes.append(_tile_mesh(s))


## One flat tile with a skirt hanging from its edges, which hides the hairline gaps between coarse and fine tiles.
func _tile_mesh(step: float) -> ArrayMesh:
	var n := int(TILE / step)
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in range(-1, n + 2):
		for i in range(-1, n + 2):
			var skirt := i < 0 or j < 0 or i > n or j > n
			v.append(Vector3(clampi(i, 0, n) * step, -1.0 if skirt else 0.0, clampi(j, 0, n) * step))
	var w := n + 3
	for j in n + 2:
		for i in n + 2:
			var a := j * w + i
			idx.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(0, -140, 0), Vector3(TILE, 560, TILE))
	return m


func fold(d: float) -> float:
	var last := _d0 + _h * _m - 40.0
	if d <= last:
		return d
	var span := last - 5400.0
	var t := fmod(d - last, 2.0 * span)
	return last - t if t < span else last - (2.0 * span - t)


## Height of the ground in the world at (x, z), blended between the four map points around it.
func height_at(x: float, z: float) -> float:
	var fx := clampf((x - path_x(z) - _u0) / _m - 0.5, 0.0, _w - 1.001)
	var fy := clampf((fold(-z) - _d0) / _m - 0.5, 0.0, _h - 1.001)
	var ix := int(fx)
	var iy := int(fy)
	fx -= ix
	fy -= iy
	var a := lerpf(img.get_pixel(ix, iy).r, img.get_pixel(mini(ix + 1, _w - 1), iy).r, fx)
	var b := lerpf(img.get_pixel(ix, mini(iy + 1, _h - 1)).r, img.get_pixel(mini(ix + 1, _w - 1), mini(iy + 1, _h - 1)).r, fx)
	return base_y + lerpf(a, b, fy)


func advance(cam_x: float, z: float) -> void:
	var here := Vector2i(int(floor(cam_x / 32.0)), int(floor(z / 32.0)))
	if here == _last:
		return
	_last = here
	var z0 := int(floor((z - view) / TILE))
	var z1 := int(floor((z + 320.0) / TILE))
	var x0 := int(floor((cam_x - half) / TILE))
	var x1 := int(floor((cam_x + half) / TILE))
	for key in tiles.keys():
		if key.y > z1 or key.y < z0 or key.x < x0 or key.x > x1:
			tiles[key].queue_free()
			tiles.erase(key)
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var dx := maxf(0.0, absf((ix + 0.5) * TILE - cam_x) - TILE * 0.5)
			var dz := maxf(0.0, absf((iz + 0.5) * TILE - z) - TILE * 0.5)
			var far := maxf(dx, dz)
			var lod := 0 if far < 190.0 else (1 if far < 380.0 else (2 if far < 760.0 else (3 if far < 1400.0 else 4)))
			lod = maxi(lod, finest)
			var key := Vector2i(ix, iz)
			var mi: MeshInstance3D = tiles.get(key)
			if mi == null:
				mi = MeshInstance3D.new()
				mi.position = Vector3(ix * TILE, 0, iz * TILE)
				mi.material_override = mat
				mi.layers = LAYER
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
				tiles[key] = mi
			if mi.mesh != meshes[lod]:
				mi.mesh = meshes[lod]
