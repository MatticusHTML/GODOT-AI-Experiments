class_name ShipSize
extends RefCounted
## How big every ship really is, so its pilot fits inside. The missions still fly the ships at their old size (about 4 to 6
## units long) until the mission rework: nothing in a mission uses this file yet. Scenes where people stand next to a ship do.
##   ShipSize.build("blair")          the flying ship at its true size
##   ShipSize.build("blair", true)    parked: no flames, and the version with a cockpit, landing gear and ladder if there is one
##                                    (nodes: Canopy turns around X to open, Pilot_Seat = the pilot's hips, Ground = the floor)

## True size = game size x this.                               length      fits
const TRUE := {
	"rhys": 2.5,        # 44 ft      Redline, 6'1"
	"pixel": 2.5,       # 21 ft wide Byte beams in, so there is no cockpit
	"zuzu": 2.5,        # 33 ft      the whole Shark Suit, 6'6", stands inside the bowl
	"typo": 1.25,       # 18 ft      Typo, 5'0"
	"conrad": 2.75,     # 40 ft      Conrad, 5'7" and wide, in the cabin behind the collar
	"celeste": 3.0,     # 44 ft      Celeste, 5'11", in the swan's head
	"blair": 2.5,       # 52 ft      Blair, 6'3"
	"pippa": 2.0,       # 34 ft      Pippa, 5'4", behind the goggles
	"wasp": 1.0,        # 8 ft       a drone, nobody inside
}


static func of(id: String) -> float:
	return TRUE.get(id, 1.0)


static func build(id: String, parked := false) -> Node3D:
	var hangar := "res://assets/ships3d/%s_hangar.glb" % id
	if parked and ResourceLoader.exists(hangar):
		var here := Node3D.new()
		here.name = "Ship_" + id
		here.add_child((load(hangar) as PackedScene).instantiate())      # these files are made at true size already
		var builder: GDScript = load("res://scripts/ship_builder.gd")
		if builder.get_script_method_list().any(func(m): return m.name == "tone_paint"):      # the Sterling ships tone their paint down a little
			for mi: MeshInstance3D in here.find_children("*", "MeshInstance3D", true, false):
				for i in mi.mesh.get_surface_count():
					builder.call("tone_paint", id, mi.mesh.surface_get_material(i))
		return here
	var ship := ShipBuilder.build(id)
	ship.scale = Vector3.ONE * of(id)
	if parked:
		for mi: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
			if mi.name.begins_with("FX_") or (id == "zuzu" and mi.name.begins_with("Zuzu")):      # Zuzu gets in with his suit on
				mi.visible = false
	return ship
