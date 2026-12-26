class_name HouseMap
## THE HOUSE, drawn with letters. Change a letter and the house changes.
##
## Every second character is a ROOM square (2 x 2 meters).
## The characters between two rooms are the WALL SECTION between them:
##   =  brick        (outside look) nothing gets through
##   -  soft wall    any breach charge opens it, defenders can put steel on it
##   d  door         w  window      (both can be boarded up)
##   (space)         no wall at all

const PLAN := [
	"+=+w+-+=+-+w+-+-+=+w+=+=+",
	"=K K K K-S S S S-B B B B-",
	"+ + + + + + + + + + + + +",
	"wK K K K-S S S SdB B B Bw",
	"+ + + + + + + + + + + + +",
	"=K K K K-S S S S-B B B B=",
	"+-+-+d+-+-+-+d+-+-+-+d+-+",
	"dH H H H H H H H H H H Hw",
	"+-+-+ + +-+-+ +-+d+-+-+-+",
	"=L L L L L-T-H-G G G G G=",
	"+ + + + + + + + + + + + +",
	"wL L L L L-TdH-G G G G G=",
	"+ + + + + +-+ + + + + + +",
	"-L L L L L-E E-G G G G Gd",
	"+ + + + + + + + + + + + +",
	"=L L L L LdE E=G G G G G=",
	"+=+w+=+w+=+d+=+=+w+-+-+=+",
]

## Letter -> room name, floor picture, wall paint, lamp color.
const ROOMS := {
	"K": {"name": "kitchen", "floor": "floor_tiles", "paint": Color("8fb3a0"), "lamp": Color("ffe9c4")},
	"S": {"name": "server room", "floor": "floor_dark", "paint": Color("5f7fae"), "lamp": Color("a9d4ff")},
	"B": {"name": "bedroom", "floor": "floor_wood", "paint": Color("b98a9c"), "lamp": Color("ffd2a6")},
	"H": {"name": "hallway", "floor": "floor_laminate", "paint": Color("c9b48a"), "lamp": Color("ffe2ae")},
	"L": {"name": "living room", "floor": "floor_laminate", "paint": Color("c98d62"), "lamp": Color("ffcf94")},
	"T": {"name": "bathroom", "floor": "floor_tiles", "paint": Color("86b6c4"), "lamp": Color("e8f6ff")},
	"E": {"name": "entry", "floor": "floor_laminate", "paint": Color("c9b48a"), "lamp": Color("ffe2ae")},
	"G": {"name": "garage", "floor": "floor_garage", "paint": Color("9a9a94"), "lamp": Color("f4f0dc")},
}

## The attackers win by hacking the server that stands here.
const SERVER_AT := Vector3(12.0, 0, 2.6)
const ATTACKER_START := Vector3(12.0, 0, 18.9)

## Furniture: [file, x, z, turn in degrees, size, kind]
## kind: "low"  = you can shoot over it, but it stops low bullets (cover!)
##       "tall" = blocks bullets and eyes
##       "flat" = just for looks, you walk over it
const FURNITURE := [
	# kitchen
	["Kitchen_Oven", 0.8, 0.45, 0, 0.62, "low"], ["Kitchen_Sink", 1.45, 0.45, 0, 0.62, "low"],
	["Kitchen_Fridge", 7.3, 0.6, 0, 0.55, "tall"], ["Kitchen_1Drawers", 6.6, 0.45, 0, 0.62, "low"],
	["Table_RoundLarge", 3.6, 3.1, 0, 0.62, "low"], ["Chair_1", 2.9, 2.0, 0, 0.55, "flat"],
	["Chair_1", 4.4, 4.1, 180, 0.55, "flat"], ["Houseplant_3", 0.6, 5.4, 0, 0.9, "flat"],
	# server room
	["Props_Shelf", 9.6, 5.45, 180, 0.72, "tall"], ["Props_Shelf", 14.9, 5.45, 180, 0.72, "tall"],
	["SackTrench_Small", 10.2, 3.6, 90, 0.62, "low"], ["SackTrench_Small", 13.9, 3.5, 90, 0.62, "low"],
	["Crate", 12.0, 0.62, 0, 0.9, "low"], ["CardboardBoxes_2", 8.75, 2.9, 90, 0.9, "low"],
	["Debris_Papers_1", 11.4, 4.4, 30, 1.0, "flat"],
	# bedroom
	["Bed_King", 21.4, 1.5, 0, 0.62, "low"], ["NightStand_1", 23.3, 0.5, 0, 0.6, "low"],
	["Drawer_3", 17.1, 0.5, 0, 0.42, "low"], ["Carpet_2", 19.2, 3.4, 0, 0.8, "flat"],
	["Bookshelf", 16.6, 5.0, 90, 0.42, "tall"], ["Couch_Medium1", 22.4, 5.2, 180, 0.42, "low"],
	# hallway
	["Carpet_1", 9.0, 7.0, 90, 0.55, "flat"], ["Carpet_1", 18.5, 7.0, 90, 0.55, "flat"],
	["Houseplant_1", 23.4, 6.5, 0, 1.3, "flat"], ["Drawer_1", 5.6, 7.62, 180, 0.4, "low"],
	# living room
	["Couch_L", 6.2, 12.8, 180, 0.52, "low"], ["Carpet_2", 4.6, 11.6, 90, 1.0, "flat"],
	["Table_RoundSmall", 4.5, 11.3, 0, 0.6, "low"], ["Fireplace", 0.55, 9.0, 90, 0.5, "low"],
	["Drawer_1", 3.6, 8.55, 0, 0.6, "low"], ["Light_Stand1", 9.4, 8.7, 0, 0.58, "flat"],
	["Bookshelf", 9.6, 13.0, 270, 0.42, "tall"], ["Couch_Large1", 1.0, 13.3, 90, 0.42, "low"],
	["Houseplant_1", 0.7, 15.3, 0, 1.4, "flat"],
	# bathroom
	["Bathroom_Bathtub", 10.6, 8.9, 0, 0.42, "low"], ["Bathroom_Toilet", 11.5, 8.5, 0, 0.42, "low"],
	# entry
	["Carpet_Round", 12.0, 14.0, 0, 0.8, "flat"], ["CardboardBoxes_1", 13.4, 15.2, 0, 0.8, "low"],
	# garage
	["Bathroom_WashingMachine", 15.6, 8.6, 0, 0.6, "low"], ["CardboardBoxes_3", 23.0, 9.0, 0, 0.8, "tall"],
	["Debris_Tires", 14.9, 14.9, 0, 0.9, "low"], ["Crate", 19.2, 11.6, 10, 1.1, "low"],
	["Crate", 19.4, 12.8, 0, 1.1, "low"], ["ExplodingBarrel", 23.2, 15.1, 0, 0.9, "low"],
	["CardboardBoxes_2", 16.4, 11.4, 40, 1.0, "low"], ["Pallet", 21.6, 11.0, 0, 0.8, "flat"],
	["GasCan", 16.6, 8.5, 20, 0.6, "flat"],
	# outside
	["van", 8.2, 21.6, 78, 1.5, "tall"], ["TrashContainer", -1.6, 12.6, 90, 0.8, "low"],
	["Tree_1", -4.4, -3.6, 0, 0.8, "tree"], ["Tree_2", 28.4, 1.0, 0, 0.8, "tree"], ["Tree_3", 27.6, 18.0, 0, 0.7, "tree"],
	["Tree_2", -4.6, 8.5, 0, 0.7, "tree"], ["Tree_1", 17.0, -4.8, 40, 0.75, "tree"], ["Tree_3", -4.4, 18.4, 80, 0.7, "tree"],
	["Barrier_Single", 15.5, 20.0, 0, 0.8, "low"], ["TrafficCone", 11.6, 23.6, 0, 0.8, "flat"], ["TrafficCone", 4.6, 22.4, 0, 0.8, "flat"],
	["SackTrench", 26.4, 11.0, 90, 0.6, "low"], ["Crate", 5.0, -3.4, 15, 1.0, "low"], ["StreetLight", 20.6, 22.4, 270, 0.62, "tree"],
]
