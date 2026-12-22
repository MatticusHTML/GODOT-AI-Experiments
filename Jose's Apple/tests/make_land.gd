extends SceneTree
## Makes the flat land from scratch and OVERWRITES land/data. Only for starting over:
##   godot --path . -s tests/make_land.gd
const SIZE := 2          # regions on each side of the tree, so the land is SIZE * 2 * 128 m across
const SPACING := 0.5     # metres between points you can sculpt

func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 3, 6)
	world.add_child(cam)
	var t := Terrain3D.new()
	t.vertex_spacing = SPACING
	t.assets = _assets()
	world.add_child(t)
	t.set_camera(cam)
	for i in 3:
		await process_frame
	_material(t.material)
	for x in range(-SIZE, SIZE):
		for y in range(-SIZE, SIZE):
			t.data.add_region_blank(Vector2i(x, y), false)
	t.data.update_maps(Terrain3DRegion.TYPE_MAX, true, false)
	# flat everywhere, with a low rise that covers the tree's roots
	for i in range(-14, 15):
		for j in range(-14, 15):
			var p := Vector3(i * SPACING, 0, j * SPACING)
			t.data.set_height(p, 0.13 * exp(-(p.x * p.x + p.z * p.z) / 2.2) * smoothstep(7.0, 5.0, Vector2(p.x, p.z).length()))
	t.data.update_maps(Terrain3DRegion.TYPE_HEIGHT, true, false)
	_plant(t, 0, "grass.bin")
	_plant(t, 1, "daisies.bin")
	for r: Terrain3DRegion in t.data.get_regions_active():
		r.set_modified(true)
	t.data.save_directory("res://land/data")
	ResourceSaver.save(t.material, "res://land/land_material.tres")
	ResourceSaver.save(t.assets, "res://land/land_assets.tres")
	print("LAND regions ", t.data.get_region_count(), " centre ", t.data.get_height(Vector3.ZERO), " far ", t.data.get_height(Vector3(100, 0, 100)))
	quit()

func _material(m: Terrain3DMaterial) -> void:
	m.world_background = Terrain3DMaterial.FLAT
	m.auto_shader_enabled = true
	m.macro_variation_enabled = true
	m.set_shader_param("auto_base_texture", 2)
	m.set_shader_param("auto_overlay_texture", 0)
	m.set_shader_param("auto_slope", 1.0)
	m.set_shader_param("auto_height_reduction", 0.0)

func _assets() -> Terrain3DAssets:
	var a := Terrain3DAssets.new()
	var names := ["Grass", "Dirt", "Rock", "Sand"]
	var tiling := [0.32, 0.30, 0.16, 0.26]
	for i in 4:
		var x := Terrain3DTextureAsset.new()
		x.id = i
		x.name = names[i]
		x.albedo_texture = load("res://land/textures/%s_color.png" % names[i].to_lower())
		x.normal_texture = load("res://land/textures/%s_normal.png" % names[i].to_lower())
		x.uv_scale = tiling[i]
		x.detiling_rotation = 0.15
		if i == 0:
			x.albedo_color = Color(0.98, 0.90, 0.88)   # closer to the tall grass
		a.set_texture_asset(i, x)
	var plants := ["Tall grass", "Daisies"]
	for i in 2:
		var file: String = ["grass", "daisy"][i]
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/grass.gdshader")
		mat.set_shader_parameter("painted", true)
		mat.set_shader_parameter("flower", i == 1)
		var src: Node = load("res://assets/models/%s.glb" % file).instantiate()
		var found := src.find_children("*", "MeshInstance3D", true, false)
		var mi := MeshInstance3D.new()
		mi.name = plants[i].replace(" ", "")
		mi.mesh = found[0].mesh if found else src.mesh
		mi.material_override = mat
		var ps := PackedScene.new()
		ps.pack(mi)
		ResourceSaver.save(ps, "res://land/plant_%s.tscn" % file)
		var x := Terrain3DMeshAsset.new()
		x.id = i
		x.name = plants[i]
		x.scene_file = load("res://land/plant_%s.tscn" % file)
		x.material_override = mat
		x.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_OFF
		x.lod0_range = 70.0
		x.fade_margin = 8.0
		x.density = [18.0, 2.0][i]
		a.set_mesh_asset(i, x)
	return a

func _plant(t: Terrain3D, id: int, file: String) -> void:
	var d := FileAccess.get_file_as_bytes("res://assets/data/" + file).to_float32_array()
	var list: Array[Transform3D] = []
	var colors := PackedColorArray()
	for k in range(0, d.size(), 16):
		var o := Vector3(d[k + 3], 0, d[k + 11])
		if fract_at(k) < smoothstep(6.0, 15.0, o.length()):   # thins out towards the edge
			continue
		o.y = t.data.get_height(o) - 0.008
		list.append(Transform3D(Vector3(d[k], d[k + 4], d[k + 8]), Vector3(d[k + 1], d[k + 5], d[k + 9]), Vector3(d[k + 2], d[k + 6], d[k + 10]), o))
		colors.append(Color.WHITE)
	t.instancer.add_transforms(id, list, colors, true)
	print("LAND plants ", file, " ", list.size())
func fract_at(k: int) -> float:
	return fposmod(sin(k * 12.9898) * 43758.5453, 1.0)

