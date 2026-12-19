class_name MiniMap
extends Control
## The round map in the corner (turns with the camera) and the big map (M / Tab, north up). Drawn from MapData.

var world: Node
var big := false
var scale_px := 0.5            # pixels per metre on the small map

const WATER := Color(0.16, 0.5, 0.62, 0.92)
const LAND := Color(0.55, 0.72, 0.45)
const SAND := Color(0.92, 0.85, 0.65)
const ROAD := Color(0.25, 0.25, 0.28)
const ICONS := {
	"kwik": ["food & drink", Color(1, 0.3, 0.3)], "conch": ["food", Color(1, 0.6, 0.2)],
	"bar": ["drinks", Color(0.3, 0.9, 0.6)], "bait": ["weapons", Color(0.95, 0.85, 0.2)],
	"gym": ["gym", Color(0.95, 0.95, 0.95)], "clinic": ["clinic", Color(0.35, 0.6, 1.0)],
	"motel": ["motel", Color(1, 0.6, 0.75)], "sheriff": ["sheriff", Color(0.5, 0.6, 1.0)],
}


func _process(_d: float) -> void:
	queue_redraw()


func _to_screen(p: Vector2, origin: Vector2, yaw: float, s: float, centre: Vector2) -> Vector2:
	var rel := (p - origin) * s
	return centre + rel.rotated(yaw) if not big else centre + rel


func _draw() -> void:
	if world == null or world.player == null:
		return
	var pl: Node3D = world.player.in_car if world.player.in_car else world.player
	var origin := Vector2(pl.global_position.x, pl.global_position.z)
	var yaw: float = world.player.cam_yaw if not big else 0.0
	var s := scale_px
	var centre := size * 0.5
	if big:
		# fit the whole chain of keys
		s = minf(size.x / 1150.0, size.y / 500.0)
		origin = Vector2(20, 60)
		draw_rect(Rect2(Vector2.ZERO, size), Color(WATER, 1.0))
	else:
		draw_circle(centre, size.x * 0.5, WATER)
	# islands: the sandy ring, then the grass
	for isl in MapData.ISLANDS:
		for layer in [[SAND, 0.0], [LAND, -14.0]]:
			var pts := PackedVector2Array()
			for i in 40:
				var a := TAU * i / 40.0
				var w := Vector2(isl["c"].x + cos(a) * (isl["rx"] + layer[1]), isl["c"].y + sin(a) * (isl["rz"] + layer[1]))
				pts.append(_to_screen(w, origin, yaw, s, centre))
			if isl["name"] == "Pelican Sandbar" and layer[0] == LAND:
				continue
			draw_colored_polygon(pts, layer[0])
	for br in MapData.BRIDGES:
		draw_line(_to_screen(Vector2(br.x, MapData.HIGHWAY_Z), origin, yaw, s, centre), _to_screen(Vector2(br.y, MapData.HIGHWAY_Z), origin, yaw, s, centre), Color(0.8, 0.78, 0.72), maxf(2.0, 12.0 * s))
	for road in MapData.ROADS:
		for i in road.size() - 1:
			draw_line(_to_screen(road[i], origin, yaw, s, centre), _to_screen(road[i + 1], origin, yaw, s, centre), ROAD, maxf(2.0, MapData.ROAD_W * s))
	for b in MapData.BUILDINGS:
		var bp := _to_screen(b["pos"], origin, yaw, s, centre)
		if ICONS.has(b["id"]):
			draw_circle(bp, 6.0 if not big else 8.0, Color(0.05, 0.05, 0.08))
			draw_circle(bp, 4.5 if not big else 6.5, ICONS[b["id"]][1])
			if big:
				draw_string(ThemeDB.fallback_font, bp + Vector2(10, 5), b["name"].capitalize() if b["name"] != "" else b["id"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		else:
			draw_rect(Rect2(bp - Vector2(3, 3), Vector2(6, 6)), Color(0.4, 0.4, 0.45))
	if big:
		for isl in MapData.ISLANDS:
			var c := _to_screen(isl["c"], origin, yaw, s, centre)
			# island names sit just below each island so they never cover the shop icons
			var below := c + Vector2(-100, isl["rz"] * s + 22)
			draw_string(ThemeDB.fallback_font, below, isl["name"].to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 200, 16, Color(1, 0.95, 0.75))
	# partner, deputies
	if world.partner and is_instance_valid(world.partner):
		var pp: Node3D = world.partner.in_car if world.partner.in_car else world.partner
		draw_circle(_to_screen(Vector2(pp.global_position.x, pp.global_position.z), origin, yaw, s, centre), 4.0, Color(1, 0.4, 0.8))
	var blink := fmod(Time.get_ticks_msec() / 300.0, 2.0) < 1.0
	for cop in get_tree().get_nodes_in_group("cops"):
		if cop is Actor and not (cop as Actor).dead and world.heat > 0:
			var cp := Vector2(cop.global_position.x, cop.global_position.z)
			draw_circle(_to_screen(cp, origin, yaw, s, centre), 4.0, Color(1, 0.2, 0.2) if blink else Color(0.2, 0.4, 1))
	# you: an arrow pointing where you face
	var me := _to_screen(origin, origin, yaw, s, centre) if not big else _to_screen(origin, Vector2(20, 60), 0.0, s, centre)
	if big:
		me = centre + (Vector2(pl.global_position.x, pl.global_position.z) - Vector2(20, 60)) * s
	var face: float = world.player.facing if world.player.in_car == null else world.player.in_car.global_rotation.y
	var ang := -face + yaw if not big else -face
	var tip := Vector2(0, -9).rotated(ang)
	var l := Vector2(-6, 6).rotated(ang)
	var r := Vector2(6, 6).rotated(ang)
	draw_colored_polygon(PackedVector2Array([me + tip, me + l, me + r]), Color(1, 1, 1))
	draw_polyline(PackedVector2Array([me + tip, me + l, me + r, me + tip]), Color(0, 0, 0), 1.5)
	if not big:
		draw_arc(centre, size.x * 0.5 - 1.0, 0, TAU, 48, Color(0, 0, 0, 0.8), 3.0)
		var north := centre + Vector2(0, -(size.x * 0.5 - 10)).rotated(yaw)
		draw_circle(north, 8.0, Color(0, 0, 0, 0.7))
		draw_string(ThemeDB.fallback_font, north + Vector2(-4.5, 5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
