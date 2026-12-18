extends RefCounted
## Builds one SpriteFrames from <root>/frames.json (written by tools/process_lambda.py).
## walk_back has no art of its own: it is walk_forward played in reverse.
## Two sets exist: res://assets/lambda/ (v2, current) and res://assets/lambda_v1/ (the first pass).

const V2 := "res://assets/lambda/"
const V1 := "res://assets/lambda_v1/"


static func read_manifest(root: String = V2) -> Dictionary:
	var f := FileAccess.open(root + "frames.json", FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	return data if data is Dictionary else {}


static func build(manifest: Dictionary, root: String = V2) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim in manifest:
		if String(anim).begins_with("_"):
			continue
		var info: Dictionary = manifest[anim]
		var src: String = info.get("derived_from", anim)
		if not manifest.has(src):
			continue
		var count := int(manifest[src]["frames"])
		sf.add_animation(anim)
		sf.set_animation_speed(anim, float(info.get("fps", 10)))
		sf.set_animation_loop(anim, bool(info.get("loop", false)))
		var order: Array = range(count)
		if info.get("reverse", false):
			order.reverse()
		for i in order:
			var tex := load("%s%s/%s_%02d.png" % [root, src, src, i]) as Texture2D
			sf.add_frame(anim, tex)
	return sf


## Hit anchor of one frame (feet-pivot relative, in sprite pixels), or Vector2.INF when there is none.
## Frames without an anchor use the closest earlier frame that has one.
static func anchor(manifest: Dictionary, anim: String, frame: int) -> Vector2:
	var info: Dictionary = manifest.get(anim, {})
	var list = info.get("hit_anchor", null)
	if list == null:
		return Vector2.INF
	var j := mini(frame, list.size() - 1)
	while j >= 0 and list[j] == null:
		j -= 1
	if j < 0:
		return Vector2.INF
	return Vector2(float(list[j][0]), float(list[j][1]))


## Measured light centre of an effect frame, in its own image pixels.
static func fx_center(manifest: Dictionary, anim: String, frame: int) -> Vector2:
	var list = manifest.get(anim, {}).get("fx_center", null)
	if list == null:
		return Vector2(-1, -1)
	return Vector2(float(list[frame][0]), float(list[frame][1]))
