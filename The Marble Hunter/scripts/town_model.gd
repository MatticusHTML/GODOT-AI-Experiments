class_name TownModel
extends RefCounted
## One Blender model, taken apart: the whole mesh, the part that never breaks, and all the pieces it can break into,
## plus which piece rests on which. Loaded once and shared by every copy in the town.

class Part:
	var mesh: Mesh
	var box: AABB
	var kind := 0                       # 0 wall, 1 roof, 2 floor, 3 thing, 4 no collision, 5 stays up by itself
	var below: PackedInt32Array = []    # the pieces it rests on
	var above: PackedInt32Array = []    # the pieces resting on it
	var grounded := false
	var glass := false
	var shape: Shape3D

static var _cache := {}

var name := ""
var whole: Mesh
var whole_shape: Shape3D
var base: Mesh
var base_shape: Shape3D
var parts: Array[Part] = []
var box: AABB
var radius := 1.0


static func get_model(n: String) -> TownModel:
	if not _cache.has(n):
		_cache[n] = TownModel.new()
		(_cache[n] as TownModel)._load(n)
	return _cache[n]


func _load(n: String) -> void:
	name = n
	var baked: Resource = load("res://assets/town/shapes/%s.res" % n)      # made by tools/bake_shapes.gd
	var scene := (load("res://assets/town/models/%s.glb" % n) as PackedScene).instantiate()
	for c in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (c as MeshInstance3D).mesh
		var glass := false
		for i in mesh.get_surface_count():
			var sm := mesh.surface_get_material(i)
			if sm != null and not (sm is ShaderMaterial) and sm.resource_name != "":
				glass = glass or sm.resource_name == "window" or sm.resource_name == "stained"
				mesh.surface_set_material(i, Mats.of(sm.resource_name))
		var nm := String(c.name)
		if nm == "Whole":
			whole = mesh
		elif nm == "Base":
			base = mesh
			base_shape = baked.get_meta("base")
		elif nm.begins_with("C_"):
			var p := Part.new()
			p.mesh = mesh
			p.kind = int(nm.split("_")[1])
			p.box = mesh.get_aabb()
			p.glass = glass
			p.shape = baked.get_meta("parts")[parts.size()]
			parts.append(p)
	scene.free()
	box = whole.get_aabb()
	radius = maxf(Vector2(box.position.x, box.position.z).length(), Vector2(box.end.x, box.end.z).length())
	if parts.size() > 1:
		_link()
	whole_shape = baked.get_meta("whole")


func _link() -> void:
	for i in parts.size():
		var a := parts[i]
		a.grounded = a.box.position.y < 0.35 or a.kind == 5
		if a.grounded:
			continue
		var grown := a.box.grow(0.12)
		for j in parts.size():
			var b := parts[j]
			if i == j or b.kind == 4 or not grown.intersects(b.box):
				continue
			# b holds a up when its middle is clearly lower, or when it is a wall right under a roof or a floor
			if b.box.get_center().y < a.box.get_center().y - 0.25 and b.box.position.y < a.box.position.y + 0.3:
				a.below.append(j)
				b.above.append(i)
