class_name Weapons
extends RefCounted
## Every weapon's numbers in one place. Melee: damage per hit, reach in metres, arc in degrees.
## Guns: damage per bullet, rate = seconds between shots, clip, pellets per shot, spread in degrees.

const LIST := {
	"fists":   {"name": "Fists",        "kind": "melee", "anim": "punch", "damage": 9.0,  "reach": 1.4, "arc": 70.0,  "rate": 0.42, "knock": 3.0,  "bleed": 0.2, "sound": "punch", "price": 0},
	"staff":   {"name": "Bamboo Staff", "kind": "melee", "anim": "staff", "damage": 16.0, "reach": 2.4, "arc": 150.0, "rate": 0.6,  "knock": 7.0,  "bleed": 0.4, "sound": "wood",  "price": 40},
	"sword":   {"name": "Sword",        "kind": "melee", "anim": "swing", "damage": 34.0, "reach": 2.1, "arc": 100.0, "rate": 0.65, "knock": 4.0,  "bleed": 2.0, "sound": "hit",   "price": 120},
	"pistol":  {"name": "Pistol",       "kind": "gun",   "anim": "shoot", "damage": 24.0, "rate": 0.28, "clip": 12, "pellets": 1, "spread": 1.2, "range": 120.0, "knock": 2.0, "bleed": 1.0, "sound": "pistol",  "price": 250, "ammo_price": 30},
	"smg":     {"name": "SMG",          "kind": "gun",   "anim": "shoot", "damage": 13.0, "rate": 0.085, "clip": 30, "pellets": 1, "spread": 3.0, "range": 90.0, "knock": 1.0, "bleed": 0.8, "sound": "smg",     "price": 600, "ammo_price": 50, "auto": true},
	"shotgun": {"name": "Shotgun",      "kind": "gun",   "anim": "shoot", "damage": 11.0, "rate": 0.85, "clip": 6,  "pellets": 8, "spread": 6.5, "range": 45.0, "knock": 6.0, "bleed": 1.5, "sound": "shotgun", "price": 450, "ammo_price": 40},
}

const ORDER := ["fists", "staff", "sword", "pistol", "smg", "shotgun"]


static func get_info(id: String) -> Dictionary:
	return LIST.get(id, LIST["fists"])
