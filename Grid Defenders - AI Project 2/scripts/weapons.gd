class_name Weapons
extends RefCounted
## Every pilot's own weapon: what the shots look like, how they fly, how they are fired and how hard they hit.
## All 17 are in TABLE, keyed by pilot id. The mission and free fly use it like this:
##   var gun := Weapons.Gun.new(pilot_id, ship)           one per ship (pass true as third argument for a wingman)
##   for s in gun.step(delta, trigger_held, fire_gap):     every frame; gives the shots that leave the gun this frame
##       lasers.append(gun.launch(world, s, aim, carry, owner))
##   Weapons.move(l, delta, enemies)                       every frame for each shot (weave, spin, grow, steer)
##   Weapons.touches(l, enemy)                             did the shot reach this enemy?
##   Weapons.impact(world, l, enemy, enemies, hurt)        the hit effect, plus splash and chain damage
## `world` is the node shots and effects are put in. The mission uses its rail, so smoke and sparks keep up with the squad.
##
## Fair play: every weapon does about 2 damage per fire_gap (the same as the old twin laser), before the ship's
## firepower stat sets fire_gap. "rate" stretches the gap, "n" x "burst" shots leave per trigger pull, "dmg" is
## damage per shot:  n x burst x dmg / rate  is 2. It is a little under for weapons with a bonus (homing, splash,
## chain, a hit area that grows) and a little over for the short-range scatter gun, which misses a lot far away.
## power(id) gives that number; tests/flow_test.gd checks every weapon stays between 1.4 and 2.2.
##
## Table keys:
##   name, blurb          shown on the squad select screen (also in data/characters.json)
##   c1, c2, edge         main color, second color, dark outline color
##   shape                which shot model to build (see build_shot)
##   look                 instead of shape, flash and boom: the reworked glowing shots, flashes and hits (see shot_fx.gd)
##   pattern              twin: one shot from every muzzle     alt: muzzles take turns     center: from between them
##                        fan: n shots spread out evenly       scatter: n shots, random spread
##   n, burst, burst_gap  shots per trigger; triggers per pull and seconds between them
##   dmg, rate            damage per shot; fire gap multiplier (2.0 = half as often)
##   speed, life          how fast the shot flies ahead of the ship, and for how many seconds
##   spread               radians between fan shots / the widest scatter
##   hit                  extra hit radius         pierce: how many extra enemies one shot can pass through
##   splash [r, dmg, most]   also hurts up to `most` enemies this close to the one that was hit
##   chain [r, dmg]       jumps to one more enemy this close
##   wobble [kind, size, speed]   wave: side to side   cork: corkscrew   drift: lazy wander (bubbles)
##   spin, tumble         roll around the flight line / tumble end over end (radians a second)
##   grow [start, per second, max]   scale over time (ring pulses, bubbles)
##   accel [start speed, gain per second]   rockets start slow
##   stun                 seconds an enemy that was hit cannot fire (bosses shrug it off)
##   homing               how hard the shot steers at the nearest enemy in front of it
##   trail                seconds between smoke puffs left behind
##   sfx, vol, pitches    sound name in audio.gd, volume, and a pitch per shot of a burst
##   boom                 hit effect: spark, flak, rocket, stone, zap, ring
##   flash, size          muzzle flash size; how big the shot is drawn (1 = normal)
##   wing_n, wing_burst   a wingman's smaller volley

const TABLE := {
	"ines": {"name": "Bulwark Cannons", "blurb": "Twin heavy slugs. Slow and loud, and each one hits twice as hard.",
		"c1": Color("#ffb02e"), "c2": Color("#fff1c9"), "edge": Color("#4a2a08"),
		"shape": "slug", "pattern": "twin", "n": 2, "dmg": 2, "rate": 2.0, "speed": 250.0, "size": 1.5,
		"sfx": "w_ines", "vol": -7.0, "flash": 1.5, "wing_n": 1},
	"juno": {"name": "Riptide Ribbons", "blurb": "Two teal bolts that weave across each other like surf.",
		"c1": Color("#19e0cf"), "c2": Color("#ff6f5e"), "edge": Color("#064a47"),
		"shape": "wave", "pattern": "twin", "n": 2, "dmg": 1, "rate": 1.0, "speed": 260.0,
		"wobble": ["wave", 1.1, 13.0], "sfx": "w_juno", "vol": -11.0, "flash": 1.0, "wing_n": 2},
	"ozzo": {"name": "Cairn Stones", "blurb": "One big glowing boulder at a time. No hurry. Hits like a landslide.",
		"c1": Color("#8dff5a"), "c2": Color("#7c8077"), "edge": Color("#1f3312"),
		"shape": "boulder", "pattern": "center", "n": 1, "dmg": 4, "rate": 2.0, "speed": 185.0, "life": 2.2,
		"hit": 0.9, "tumble": 5.0, "size": 1.25, "sfx": "w_ozzo", "vol": -6.0, "flash": 1.8, "boom": "stone", "wing_n": 1},
	"pixel": {"name": "Bit Blaster", "blurb": "A fast stream of glitchy pixel bolts: left, right, left, right.",
		"c1": Color("#ffd23f"), "c2": Color("#fff6c9"), "edge": Color("#2b2d42"),
		"look": "bit", "pattern": "alt", "n": 1, "dmg": 1, "rate": 0.5, "speed": 250.0, "size": 0.72,
		"sfx": "w_pixel", "vol": -14.0, "wing_n": 1, "wing_burst": 2, "burst_gap": 0.09},
	"sefa": {"name": "Suture Darts", "blurb": "Surgical needles that curve onto the target. She never misses a vein.",
		"c1": Color("#5dffb4"), "c2": Color("#ffffff"), "edge": Color("#0b5a3a"),
		"shape": "dart", "pattern": "twin", "n": 2, "dmg": 1, "rate": 1.2, "speed": 255.0,
		"homing": 2.2, "size": 1.3, "sfx": "w_sefa", "vol": -12.0, "flash": 0.8, "wing_n": 2},
	"vexra": {"name": "Afterglow Crescents", "blurb": "Spinning violet crescents that leave a trail of light. Stolen, obviously.",
		"c1": Color("#a45cff"), "c2": Color("#ffd76a"), "edge": Color("#2c0f66"),
		"shape": "crescent", "pattern": "alt", "n": 1, "dmg": 2, "rate": 1.0, "speed": 250.0,
		"hit": 0.5, "spin": 11.0, "sfx": "w_vexra", "vol": -11.0, "flash": 1.1, "boom": "ring", "wing_n": 1},
	"hattie": {"name": "Ack-Ack Flak", "blurb": "Old-school tracer rounds that burst in a puff of flak near anything hostile.",
		"c1": Color("#37c26b"), "c2": Color("#fff3c4"), "edge": Color("#14401f"),
		"shape": "tracer", "pattern": "twin", "n": 2, "dmg": 1, "rate": 1.25, "speed": 250.0,
		"hit": 1.6, "splash": [5.0, 1, 1], "size": 1.4, "sfx": "w_hattie", "vol": -10.0, "flash": 1.2, "boom": "flak", "wing_n": 2},
	"tomas": {"name": "Static Darts", "blurb": "Crackling lightning darts. The spark jumps to a second enemy nearby.",
		"c1": Color("#4f8dff"), "c2": Color("#eaf2ff"), "edge": Color("#10226b"),
		"shape": "zap", "pattern": "twin", "n": 2, "dmg": 1, "rate": 1.4, "speed": 270.0,
		"chain": [11.0, 1], "size": 1.25, "flicker": true, "sfx": "w_tomas", "vol": -12.0, "flash": 1.0, "boom": "zap", "wing_n": 1},
	"ylva": {"name": "Thunder Rockets", "blurb": "Fat rockets, one pod then the other. They start slow, roar off and blow up big.",
		"c1": Color("#8fd3ff"), "c2": Color("#5c6b7a"), "edge": Color("#1c3a5c"),
		"shape": "rocket", "pattern": "alt", "n": 1, "dmg": 4, "rate": 2.2, "speed": 330.0, "life": 2.0,
		"accel": [80.0, 520.0], "splash": [6.0, 1, 3], "trail": 0.07, "hit": 0.4, "size": 1.25,
		"sfx": "w_ylva", "vol": -7.0, "flash": 1.6, "boom": "rocket", "wing_n": 1},
	"nine": {"name": "Halo Pulse", "blurb": "Calm rings of light that grow as they fly, so they are hard to slip past.",
		"c1": Color("#5ff4ff"), "c2": Color("#ffffff"), "edge": Color("#0a4a78"),
		"shape": "ring", "pattern": "center", "n": 1, "dmg": 2, "rate": 1.2, "speed": 240.0,
		"grow": [0.7, 3.2, 3.4], "sfx": "w_nine", "vol": -10.0, "flash": 1.0, "boom": "ring", "wing_n": 1},
	"zuzu": {"name": "Bubble Stream", "blurb": "A wobbly stream of bubbling plasma. It looks silly. It pops hard.",
		"c1": Color("#ff9f43"), "c2": Color("#c8a2ff"), "edge": Color("#8a5ad6"),
		"look": "plasma", "pattern": "alt", "n": 1, "dmg": 1, "rate": 0.5, "speed": 215.0, "life": 1.9,
		"hit": 0.4, "wobble": ["drift", 0.4, 7.0], "grow": [0.5, 5.0, 1.0], "size": 0.72,
		"sfx": "w_zuzu", "vol": -13.0, "wing_n": 1, "wing_burst": 2, "burst_gap": 0.1},
	"rhys": {"name": "Redline Lance", "blurb": "One long crimson lance from the nose. Very fast, and it goes straight through.",
		"c1": Color("#ff2b3d"), "c2": Color("#fff0f0"), "edge": Color("#5c0610"),
		"look": "lance", "pattern": "center", "n": 1, "dmg": 2, "rate": 1.0, "speed": 420.0, "life": 1.1,
		"pierce": 1, "size": 0.72, "sfx": "w_rhys", "vol": -11.0, "wing_n": 1},
	"priya": {"name": "Prism Fan", "blurb": "Three color-coded bolts in a fan: pink down the middle, cyan left, gold right.",
		"c1": Color("#ff4f9a"), "c2": Color("#3fe0ff"), "c3": Color("#ffe14f"), "edge": Color("#4a0f2c"),
		"shape": "prism", "pattern": "fan", "n": 3, "dmg": 1, "rate": 1.5, "speed": 255.0, "spread": 0.03,
		"spin": 5.0, "sfx": "w_priya", "vol": -11.0, "flash": 1.1, "wing_n": 3},
	"grek": {"name": "Scrap Shot", "blurb": "A fistful of red-hot nuts and bolts. Messy, short-ranged, never jams.",
		"c1": Color("#b6e03a"), "c2": Color("#ff7a3c"), "edge": Color("#2e3a0c"),
		"shape": "nut", "pattern": "scatter", "n": 5, "dmg": 1, "rate": 2.3, "speed": 245.0, "life": 1.0,
		"spread": 0.026, "size": 1.2, "tumble": 10.0, "sfx": "w_grek", "vol": -8.0, "flash": 1.5, "wing_n": 3},
	"mars": {"name": "Dust Devil Drills", "blurb": "Four-round bursts of spinning drill bits that corkscrew in like a sandstorm.",
		"c1": Color("#ff7a1f"), "c2": Color("#ffd9a0"), "edge": Color("#5c2408"),
		"shape": "drill", "pattern": "alt", "n": 1, "burst": 4, "burst_gap": 0.045, "dmg": 1, "rate": 2.0, "speed": 260.0,
		"wobble": ["cork", 0.7, 16.0], "spin": 20.0, "sfx": "w_mars", "vol": -12.0, "pitches": [1.0, 1.06, 1.12, 1.18],
		"flash": 0.9, "wing_n": 1, "wing_burst": 3},
	"selk": {"name": "Resonance Shards", "blurb": "Three crystal shards, each one a note of a chord. They ring straight through the first thing they hit.",
		"c1": Color("#bdf3ff"), "c2": Color("#ffffff"), "edge": Color("#1f6f86"),
		"shape": "shard", "pattern": "alt", "n": 1, "burst": 3, "burst_gap": 0.06, "dmg": 1, "rate": 1.5, "speed": 265.0,
		"pierce": 1, "spin": 3.0, "sfx": "w_selk", "vol": -12.0, "pitches": [1.0, 1.26, 1.5],
		"flash": 0.9, "boom": "ring", "wing_n": 1, "wing_burst": 3},
	"typo": {"name": "Undo", "blurb": "Paired pulses that switch a ship's guns off for a moment. It is very sorry about it.",
		"c1": Color("#9fdcff"), "c2": Color("#ffffff"), "edge": Color("#14305c"),
		"look": "undo", "pattern": "twin", "n": 2, "dmg": 1, "rate": 1.15, "speed": 255.0, "size": 0.72,
		"stun": 1.6, "sfx": "w_typo", "vol": -11.0, "wing_n": 2},
}

## What a pilot with no entry fires: the old green twin laser.
const DEFAULT := {"name": "Twin Laser", "blurb": "The standard Grid twin laser.",
	"c1": Color(0.3, 1.0, 0.5), "c2": Color(1, 1, 1), "edge": Color(0.05, 0.3, 0.1),
	"shape": "laser", "pattern": "twin", "n": 2, "dmg": 1, "rate": 1.0, "speed": 260.0, "sfx": "laser", "vol": -10.0,
	"flash": 1.0, "wing_n": 1}

static var _meshes: Dictionary = {}
static var _stone: StandardMaterial3D


static func of(id: String) -> Dictionary:
	return TABLE.get(id, DEFAULT)


static func name_of(id: String) -> String:
	return of(id).name


## Damage per fire_gap, the number the weapons are balanced on (the old twin laser is 2.0).
static func power(id: String) -> float:
	var w := of(id)
	return float(w.n) * float(w.get("burst", 1)) * float(w.dmg) / float(w.rate)


# ---------------------------------------------------------------- the gun on one ship

## Fires one ship's weapon: keeps the cooldown, the bursts, which muzzle is next, and the muzzle flashes.
class Gun extends RefCounted:
	var id := ""
	var w: Dictionary
	var ship: Node3D
	var wing := false
	var muzzles: Array = []         # the ship's Muzzle_* markers
	var flashes: Array = []         # one flash per muzzle: {node, t}
	var cd := 0.0
	var burst_left := 0
	var burst_t := 0.0
	var burst_i := 0
	var side := 0
	var fired := 0                  # shots fired so far
	var aim := Vector3.FORWARD      # where a wingman last aimed (the rest of a burst goes the same way)
	var sfx: Array = []             # [name, volume_db, pitch] on a frame the gun went off, else empty
	var light: OmniLight3D          # your own ship only: the muzzle flash lighting up the hull (weapons with a "look")
	var body: Node3D                # your own ship only: the part that jolts back a little per shot
	var body_z := 0.0
	var kick := 0.0

	func _init(pilot_id: String, ship_node: Node3D, as_wingman := false) -> void:
		id = pilot_id
		w = Weapons.of(pilot_id)
		ship = ship_node
		wing = as_wingman
		var fx: Node = ship.get_node_or_null("ShipFX") if ship else null
		if fx and fx.get("muzzles") != null:
			muzzles = fx.muzzles
		for m in muzzles:
			var f := Weapons.build_flash(w)
			f.visible = false
			m.add_child(f)
			flashes.append({"node": f, "t": 0.0})
			if w.has("look"):
				f.scale = Vector3.ONE * (0.7 if wing else 1.0)
		if w.has("look") and ship and not wing:
			light = ShotFX.build_light(w)
			ship.add_child(light)
			if fx:
				body = ship.get_child(0)
				body_z = body.position.z

	func _n() -> int:
		return int(w.get("wing_n", 1)) if wing else int(w.n)

	func _bursts() -> int:
		return int(w.get("wing_burst", 1)) if wing else int(w.get("burst", 1))

	## Call every frame. want = the trigger is held (or a wingman has a target). base_gap is the ship's fire gap.
	## Returns the shots that leave the gun this frame; give each one to launch().
	func step(delta: float, want: bool, base_gap: float) -> Array:
		sfx = []
		if light and light.visible:
			light.light_energy = move_toward(light.light_energy, 0.0, delta * 30.0)
			light.visible = light.light_energy > 0.0
		if body and kick > 0.0:
			kick = maxf(0.0, kick * (1.0 - minf(1.0, delta * 16.0)) - delta * 0.02)
			body.position.z = body_z + kick
		for f in flashes:
			if f.t > 0.0 and w.has("look"):
				ShotFX.step_flash(w, f, delta)
			elif f.t > 0.0:
				f.t -= delta
				f.node.visible = f.t > 0.0
				f.node.scale = Vector3.ONE * maxf(0.05, f.t / 0.07) * float(w.get("flash", 1.0)) * (0.7 if wing else 1.0)
		var out := []
		if burst_left > 0:
			burst_t -= delta
			if burst_t <= 0.0:
				burst_t += float(w.get("burst_gap", 0.05))
				burst_left -= 1
				burst_i += 1
				_volley(out)
		var tick := 1.0 / Engine.physics_ticks_per_second
		cd = maxf(cd - delta, -tick)
		if want and cd <= 0.0 and burst_left == 0:
			var gap := 0.0
			if wing:
				# a wingman's volley costs as much waiting as the damage it carries, so a wingman is as strong as before
				gap = base_gap * _n() * _bursts() * int(w.dmg)
			else:
				# the old laser fired on whole frames; keep that exact pace, then stretch it by the weapon's rate
				gap = ceilf(base_gap / tick - 0.001) * tick * float(w.rate)
			cd += gap
			burst_i = 0
			burst_left = _bursts() - 1
			burst_t = float(w.get("burst_gap", 0.05))
			_volley(out)
		return out

	func _volley(out: Array) -> void:
		var n := _n()
		var pattern: String = w.pattern
		if wing and pattern == "twin" and n == 1:
			pattern = "alt"
		for k in n:
			var s := {"m": -1, "yaw": 0.0, "pitch": 0.0, "k": k}
			match pattern:
				"twin":
					s.m = k % maxi(1, muzzles.size())
				"alt":
					s.m = side % maxi(1, muzzles.size())
					s.k = side
				"fan":
					s.yaw = (k - (n - 1) * 0.5) * float(w.get("spread", 0.04))
				"scatter":
					s.m = side % maxi(1, muzzles.size())
					var sp := float(w.get("spread", 0.04))
					s.yaw = randf_range(-sp, sp)
					s.pitch = randf_range(-sp, sp) * 0.7
			out.append(s)
		if pattern in ["alt", "scatter"]:
			side += 1
		var pitches: Array = w.get("pitches", [1.0])
		sfx = [w.sfx, float(w.vol), float(pitches[burst_i % pitches.size()])]

	## Where a shot starts: at its muzzle, or between the muzzles for m = -1.
	func origin(m: int) -> Vector3:
		if muzzles.is_empty():
			var side_x := 0.0 if m < 0 else (-0.9 if m % 2 == 0 else 0.9)
			return ship.global_transform * Vector3(side_x, 0, -2.2)
		if m >= 0:
			return muzzles[m % muzzles.size()].global_position
		var mid := Vector3.ZERO
		for mz in muzzles:
			mid += mz.global_position
		return mid / muzzles.size()

	## Builds one shot in `world`, lights the muzzle flash and returns the shot's entry for the lasers list.
	## carry is the ship's own velocity (the shot keeps it), owner_id is "player" or a wingman's id.
	func launch(world: Node, s: Dictionary, aim_dir: Vector3, carry: Vector3, owner_id: String) -> Dictionary:
		var m: int = s.m
		var k: int = s.k
		var from := origin(m)
		var right := aim_dir.cross(Vector3.UP)
		right = right.normalized() if right.length() > 0.01 else Vector3.RIGHT
		var up := right.cross(aim_dir).normalized()
		var dir := (aim_dir + right * tan(float(s.yaw)) + up * tan(float(s.pitch))).normalized()
		for i in flashes.size():
			if m < 0 or i == m % flashes.size():
				if w.has("look"):
					ShotFX.fire_flash(w, flashes[i])
					continue
				flashes[i].t = 0.07
				flashes[i].node.visible = true
				flashes[i].node.rotation.z = randf() * TAU
		if light:
			light.position = ship.global_transform.affine_inverse() * (from + dir * 0.3)
			light.light_energy = ShotFX.look(w).light
			light.visible = true
			kick = ShotFX.look(w).kick
		fired += 1
		# your own shots are drawn bigger than a wingman's; slow heavy weapons are drawn bigger still
		var size: float = (1.0 if wing else 1.4) * float(w.get("size", 1.0))
		var node := Weapons.build_shot(w, k)
		world.add_child(node)
		node.global_position = from
		node.look_at(from + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
		var spd: float = w.speed
		var l := {"node": node, "pos": from, "prev": from, "base": from, "dir": dir, "carry": carry,
			"spd": spd, "vel": dir * spd + carry, "life": float(w.get("life", 1.6)),
			"friendly": true, "owner": owner_id, "damage": int(w.dmg), "w": w, "t": 0.0, "k": k,
			"right": right, "up": up, "hit": float(w.get("hit", 0.0)), "pierce": int(w.get("pierce", 0)),
			"hit_ids": [], "size": size, "phase": 0.0, "world": world}
		if w.has("accel"):
			spd = w.accel[0]
			l.spd = spd
			l.vel = dir * spd + carry
		if w.has("wobble"):
			match str(w.wobble[0]):
				"wave":
					l.phase = PI * (k % 2)
				"cork":
					l.phase = PI * (k % 2) + fired * 0.9
				_:
					l.phase = randf() * TAU
					size *= randf_range(0.75, 1.3)
					l.size = size
		if w.has("tumble"):
			l.axis = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-0.3, 0.3)).normalized()
			node.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		if w.has("grow"):
			node.scale = Vector3.ONE * float(w.grow[0]) * size
		else:
			node.scale = Vector3.ONE * size
		return l


# ---------------------------------------------------------------- shots in flight

## Moves one shot for this frame: speed up, steer, weave, spin, grow, leave a trail.
static func move(l: Dictionary, delta: float, enemies: Array) -> void:
	var w: Dictionary = l.w
	var node: Node3D = l.node
	var size: float = l.size
	var t: float = l.t + delta
	l.t = t
	l.prev = l.pos
	if w.has("accel") and l.spd < float(w.speed):
		l.spd = minf(float(w.speed), l.spd + float(w.accel[1]) * delta)
		l.vel = l.dir * l.spd + l.carry
	if w.has("homing"):
		_steer(l, delta, enemies)
	l.base += l.vel * delta
	var pos: Vector3 = l.base
	if w.has("wobble"):
		var reach: float = float(w.wobble[1]) * minf(1.0, t * 5.0)
		var a: float = t * float(w.wobble[2]) + l.phase
		match str(w.wobble[0]):
			"wave":
				pos += l.right * sin(a) * reach
			"cork":
				pos += (l.right * cos(a) + l.up * sin(a)) * reach
			_:
				pos += l.right * sin(a) * reach + l.up * sin(a * 0.73 + l.phase) * reach * 0.7
	l.pos = pos
	node.global_position = pos
	if w.has("look"):
		ShotFX.grow_tail(l)
	if w.has("spin"):
		node.rotate_object_local(Vector3.FORWARD, float(w.spin) * delta)
	if w.has("tumble"):
		node.rotate(l.axis, float(w.tumble) * delta)
	if w.has("flicker"):
		node.rotate_object_local(Vector3.FORWARD, randf() * TAU)
		var s := randf_range(0.8, 1.25) * size
		node.scale = Vector3(s, s, size)
	if w.has("grow"):
		var g: float = minf(float(w.grow[2]), float(w.grow[0]) + float(w.grow[1]) * t)
		node.scale = Vector3.ONE * g * size
		if w.get("shape", "") == "ring":
			l.hit = g * 0.8
	if w.has("trail") and t > 0.12 and t < 1.0:
		var trail_t: float = float(l.get("trail_t", 0.0)) - delta
		if trail_t <= 0.0:
			trail_t = w.trail
			FX.puff(l.world, pos - l.dir * 1.8 * size, Color(0.62, 0.7, 0.8), randf_range(0.22, 0.34) * size, 0.3, 0.0)
		l.trail_t = trail_t
	if w.get("shape", "") == "rocket":
		var flame := node.get_node_or_null("Flame")
		if flame:
			flame.scale.y = randf_range(0.7, 1.3)


## Homing shots turn toward the nearest enemy that is in front of them.
static func _steer(l: Dictionary, delta: float, enemies: Array) -> void:
	var seek_t: float = float(l.get("seek_t", 0.0)) - delta
	if seek_t <= 0.0:
		seek_t = 0.1
		var best: Dictionary = {}
		var best_d := 150.0
		for e in enemies:
			if e.hp <= 0 or not is_instance_valid(e.node):
				continue
			var to: Vector3 = e.node.global_position - l.base
			var d := to.length()
			if d < best_d and to.dot(l.dir) > d * 0.93:
				best_d = d
				best = e
		l.tgt = best
	l.seek_t = seek_t
	var tg: Dictionary = l.get("tgt", {})
	if tg.is_empty() or tg.hp <= 0 or not is_instance_valid(tg.node):
		return
	var want: Vector3 = (tg.node.global_position - l.base).normalized()
	var dir: Vector3 = l.dir.lerp(want, clampf(float(l.w.homing) * delta, 0.0, 1.0)).normalized()
	l.dir = dir
	l.vel = dir * l.spd + l.carry
	var node: Node3D = l.node
	node.look_at(node.global_position + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)


## True when the shot reached this enemy this frame. Checks the whole step the shot just flew, so fast shots
## cannot skip through a small enemy. Works for plain shots too (enemy shots a barrel roll batted back).
static func touches(l: Dictionary, e: Dictionary) -> bool:
	var c: Vector3 = e.node.global_position
	var r: float = e.radius + 0.6 + float(l.get("hit", 0.0))
	if not l.has("prev"):
		return c.distance_to(l.pos) < r
	if not l.hit_ids.is_empty() and l.hit_ids.has(e.node.get_instance_id()):
		return false
	var a: Vector3 = l.prev
	var ab: Vector3 = l.pos - a
	var along := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return c.distance_to(a + ab * along) < r


## Call right after a shot damaged enemy e. Shows the hit effect and deals the weapon's splash or chain damage
## through hurt(enemy, amount, owner). Returns how many of those hits should not count toward accuracy
## (extra enemies, and anything after a piercing shot's first hit). The shot is used up when l.pierce is below 0.
static func impact(world: Node, l: Dictionary, e: Dictionary, enemies: Array, hurt: Callable) -> int:
	if not l.has("w"):
		l.pierce = -1
		return 0
	var w: Dictionary = l.w
	var at: Vector3 = l.pos
	var center: Vector3 = e.node.global_position
	var extra := 0 if l.hit_ids.is_empty() else 1
	l.hit_ids.append(e.node.get_instance_id())
	l.pierce -= 1
	var size: float = l.size
	if w.has("look"):
		# a fast shot is often past the enemy by now, so show the hit on the side it came from
		var on_path: Vector3 = l.prev + (at - l.prev) * clampf((center - l.prev).dot(at - l.prev) / maxf((at - l.prev).length_squared(), 0.0001), 0.0, 1.0)
		ShotFX.impact(world, w, on_path.lerp(center, 0.5) - l.dir * e.radius * 0.5, l.dir, size, e.node)
	else:
		_boom(world, w, at, size)
	if w.has("stun") and e.has("fire_t"):
		e.fire_t = maxf(e.fire_t, float(w.stun))
	if w.has("splash"):
		var left: int = w.splash[2]
		for o in enemies:
			if left > 0 and o.hp > 0 and not is_same(o, e) and o.get("kind", "") != "boss_core" \
					and o.node.global_position.distance_to(center) < float(w.splash[0]) + o.radius * 0.5:
				hurt.call(o, int(w.splash[1]), l.owner)
				extra += 1
				left -= 1
	if w.has("chain"):
		var best: Dictionary = {}
		var best_d: float = w.chain[0]
		for o in enemies:
			if o.hp <= 0 or is_same(o, e) or o.get("kind", "") == "boss_core":
				continue
			var d: float = o.node.global_position.distance_to(center) - o.radius * 0.5
			if d < best_d:
				best_d = d
				best = o
		if not best.is_empty():
			FX.arc(world, at, best.node.global_position, w.c2)
			FX.spark(world, best.node.global_position, w.c1, 1.0)
			hurt.call(best, int(w.chain[1]), l.owner)
			extra += 1
	return extra


## The hit effect of a weapon with simple mesh shots.
static func _boom(world: Node, w: Dictionary, at: Vector3, size: float) -> void:
	match str(w.get("boom", "spark")):
		"flak":
			FX.flak(world, at, w.c2, Color(0.2, 0.21, 0.2), 1.5 * size)
		"rocket":
			FX.puff(world, at, Color(1.0, 0.75, 0.4), 3.0 * size, 0.32, 3.0)
			FX.ring_pop(world, at, w.c1, 6.0 * size, 0.3)
		"stone":
			FX.puff(world, at, Color(0.5, 0.52, 0.48), 2.0 * size, 0.4, 0.0)
			FX.spark(world, at, w.c1, 1.6)
		"zap":
			FX.spark(world, at, w.c2, 1.2)
		"ring":
			FX.ring_pop(world, at, w.c1, 2.4 * size)
		_:
			FX.spark(world, at, w.c1, 0.9 + 0.3 * int(w.dmg))


# ---------------------------------------------------------------- shot models (simple glowing meshes)

static func _mesh(key: String, make: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = make.call()
	return _meshes[key]


static func _box(x: float, y: float, z: float) -> Mesh:
	return _mesh("box_%s_%s_%s" % [x, y, z], func():
		var b := BoxMesh.new()
		b.size = Vector3(x, y, z)
		return b)


static func _ball(r: float, seg := 8) -> Mesh:
	return _mesh("ball_%s_%s" % [r, seg], func():
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = seg
		s.rings = maxi(3, seg / 2)
		return s)


## A cylinder or cone. Turn it with rot (90, 0, 0) to lay it along the flight line: then "top" is the back end.
static func _cyl(top: float, bottom: float, h: float, seg := 8) -> Mesh:
	return _mesh("cyl_%s_%s_%s_%s" % [top, bottom, h, seg], func():
		var c := CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = bottom
		c.height = h
		c.radial_segments = seg
		c.rings = 1
		return c)


static func _torus(inner: float, outer: float, rings := 18, seg := 5) -> Mesh:
	return _mesh("torus_%s_%s_%s_%s" % [inner, outer, rings, seg], func():
		var t := TorusMesh.new()
		t.inner_radius = inner
		t.outer_radius = outer
		t.rings = rings
		t.ring_segments = seg
		return t)


static func _prism(x: float, y: float, z: float) -> Mesh:
	return _mesh("prism_%s_%s_%s" % [x, y, z], func():
		var p := PrismMesh.new()
		p.size = Vector3(x, y, z)
		return p)


## A flat crescent moon in the XY plane (it faces the camera as it flies away), horns pointing down.
static func _crescent() -> Mesh:
	return _mesh("crescent", func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps := 14
		var pts := []
		for i in steps + 1:
			var f := float(i) / steps
			var a := deg_to_rad(lerpf(-118.0, 118.0, f))
			var thick := 0.52 * sin(f * PI) + 0.02
			var rim := Vector3(sin(a), cos(a), 0.0)
			pts.append([rim * 1.25, rim * (1.25 - thick)])
		for i in steps:
			for v in [pts[i][0], pts[i + 1][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], pts[i][1]]:
				st.add_vertex(v)
		return st.commit())


static func _part(root: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot_deg := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## The dark outline around a part: the same mesh a bit bigger, drawn inside-out. It keeps a pale shot visible
## against a bright sky.
static func _hull(root: Node3D, mi: MeshInstance3D, color: Color, grow := Vector3(1.3, 1.3, 1.3)) -> void:
	_part(root, mi.mesh, FX.edge_mat(color), mi.position, mi.rotation_degrees, mi.scale * grow)


## A thin box from a to b (lightning zigzags).
static func _seg(root: Node3D, a: Vector3, b: Vector3, thick: float, mat: Material) -> void:
	var mi := _part(root, _box(1, 1, 1), mat, (a + b) * 0.5)
	mi.basis = Basis.looking_at(b - a, Vector3.UP) * Basis.from_scale(Vector3(thick, thick, a.distance_to(b)))


## The model of one shot. It points down -Z (forward); k is which shot of the volley it is (for color and side).
## Shots fly away from the camera, so what you mostly see is each shape from behind: its outline in X and Y.
static func build_shot(w: Dictionary, k := 0) -> Node3D:
	if w.has("look"):
		return ShotFX.build_shot(w)
	var root := Node3D.new()
	var c1: Color = w.c1
	var c2: Color = w.c2
	var edge: Color = w.edge
	var lay := Vector3(90, 0, 0)
	match str(w.shape):
		"slug":      # a fat amber shell with a dark band and a white-hot tip
			var body := _part(root, _cyl(0.34, 0.34, 2.0), FX.glow_mat(c1, 2.2), Vector3.ZERO, lay)
			_hull(root, body, edge, Vector3(1.3, 1.04, 1.3))
			_part(root, _cyl(0.38, 0.38, 0.3), FX.glow_mat(edge, 0.0), Vector3(0, 0, 0.45), lay)
			_part(root, _ball(0.3), FX.glow_mat(c2, 4.0), Vector3(0, 0, -1.0))
			_part(root, _ball(0.2), FX.glow_mat(c2, 4.0), Vector3(0, 0, 1.02))
		"wave":      # a teal drop with coral spray behind it
			var drop := _part(root, _ball(1.0), FX.glow_mat(c1, 2.2), Vector3.ZERO, Vector3.ZERO, Vector3(0.44, 0.32, 1.5))
			_hull(root, drop, edge, Vector3(1.3, 1.35, 1.08))
			_part(root, _ball(0.2), FX.glow_mat(c2, 3.0), Vector3(0, 0.05, 1.75))
			_part(root, _ball(0.13), FX.glow_mat(c2, 3.0), Vector3(0, -0.05, 2.4))
		"boulder":   # a lumpy river stone with glowing green seams
			if _stone == null:
				_stone = StandardMaterial3D.new()
				_stone.albedo_color = c2
				_stone.roughness = 1.0
				_stone.emission_enabled = true
				_stone.emission = Color(0.2, 0.26, 0.18)
			var rock := _part(root, _ball(0.95, 7), _stone, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.86, 1.1))
			_hull(root, rock, edge, Vector3(1.12, 1.12, 1.12))
			_part(root, _torus(0.9, 1.03, 14, 4), FX.glow_mat(c1, 3.0), Vector3.ZERO, Vector3(20, 0, 35), Vector3(1.0, 1.0, 1.08))
			_part(root, _torus(0.86, 0.99, 14, 4), FX.glow_mat(c1, 3.0), Vector3.ZERO, Vector3(80, 30, 0), Vector3(1.0, 1.0, 0.92))
		"dart":      # a white needle with a mint cross near the tail
			var needle := _part(root, _box(0.12, 0.12, 3.4), FX.glow_mat(c2, 3.5))
			_hull(root, needle, edge, Vector3(1.9, 1.9, 1.02))
			for bar_size in [Vector3(1.0, 0.22, 0.22), Vector3(0.22, 1.0, 0.22)]:
				var bar := _part(root, _box(bar_size.x, bar_size.y, bar_size.z), FX.glow_mat(c1, 2.4), Vector3(0, 0, 1.2))
				_hull(root, bar, edge, Vector3(1.0 + 0.2 / bar_size.x, 1.0 + 0.2 / bar_size.y, 1.3))
		"crescent":  # a violet crescent with a gold inner edge and two fading afterimages
			_part(root, _crescent(), FX.flat_mat(edge, 0.0), Vector3(0, 0, -0.05), Vector3.ZERO, Vector3.ONE * 1.16)
			_part(root, _crescent(), FX.flat_mat(c1, 2.2))
			_part(root, _crescent(), FX.flat_mat(c2, 3.0), Vector3(0, -0.1, 0.05), Vector3.ZERO, Vector3.ONE * 0.62)
			_part(root, _crescent(), FX.ghost_mat(c1, 0.4, true), Vector3(0, 0, 1.3), Vector3(0, 0, -28), Vector3.ONE * 0.95)
			_part(root, _crescent(), FX.ghost_mat(c1, 0.22, true), Vector3(0, 0, 2.6), Vector3(0, 0, -56), Vector3.ONE * 0.9)
		"tracer":    # a bright cream tracer dash in a green jacket, with a green tip
			var dash := _part(root, _cyl(0.2, 0.2, 2.8), FX.glow_mat(c2, 3.5), Vector3.ZERO, lay)
			_part(root, _cyl(0.36, 0.36, 2.2), FX.edge_mat(c1), Vector3(0, 0, -0.2), lay)
			_hull(root, dash, edge, Vector3(2.4, 0.9, 2.4))
			_part(root, _cyl(0.3, 0.0, 0.7), FX.glow_mat(c1, 2.6), Vector3(0, 0, -1.6), lay)
		"zap":       # a jagged blue bolt with a white spark that never sits still (see "flicker")
			var blue := FX.glow_mat(c1, 2.6)
			var pts := [Vector3(0, 0, 1.4), Vector3(0.42, 0.25, 0.45), Vector3(-0.42, -0.25, -0.45), Vector3(0, 0, -1.4)]
			for i in 3:
				_seg(root, pts[i], pts[i + 1], 0.2, blue)
			_part(root, _box(1.5, 0.11, 0.11), FX.glow_mat(c2, 4.0), Vector3(0, 0, 0.2), Vector3(0, 0, 20))
			_part(root, _box(0.11, 1.5, 0.11), FX.glow_mat(c2, 4.0), Vector3(0, 0, 0.2), Vector3(0, 0, 20))
			_part(root, _ball(0.24), FX.glow_mat(c1, 2.6), Vector3(0, 0, 0.2))
		"rocket":    # a grey rocket with a frost-blue nose and fins, and a flame out the back
			var tube := _part(root, _cyl(0.3, 0.3, 1.6), FX.glow_mat(c2, 0.5), Vector3.ZERO, lay)
			_hull(root, tube, edge, Vector3(1.3, 1.02, 1.3))
			_part(root, _cyl(0.3, 0.0, 0.7), FX.glow_mat(c1, 2.4), Vector3(0, 0, -1.15), lay)
			for fin_size in [Vector3(1.3, 0.09, 0.55), Vector3(0.09, 1.3, 0.55)]:
				var fin := _part(root, _box(fin_size.x, fin_size.y, fin_size.z), FX.glow_mat(c1, 2.2), Vector3(0, 0, 0.6))
				_hull(root, fin, edge, Vector3(1.0 + 0.12 / fin_size.x, 1.0 + 0.12 / fin_size.y, 1.1))
			var flame := _part(root, _cyl(0.0, 0.3, 1.2), FX.ghost_mat(Color(0.7, 0.88, 1.0), 0.8, true), Vector3(0, 0, 1.35), lay)
			flame.name = "Flame"
			_part(root, _ball(0.24), FX.glow_mat(Color(1.0, 0.75, 0.4), 3.0), Vector3(0, 0, 0.85))
		"ring":      # a ring of light around a bright bead (it grows in flight)
			_part(root, _torus(0.72, 1.06, 20, 5), FX.edge_mat(edge), Vector3.ZERO, lay)
			_part(root, _torus(0.8, 0.98, 20, 5), FX.glow_mat(c1, 3.0), Vector3.ZERO, lay)
			_part(root, _ball(0.16), FX.glow_mat(c2, 4.0))
		"prism":     # a spinning triangle: pink in the middle of the fan, cyan left, gold right
			var col: Color = [w.get("c2", c1), c1, w.get("c3", c1)][k % 3]
			var tri := _part(root, _prism(1.05, 0.95, 1.5), FX.glow_mat(col, 2.3))
			_hull(root, tri, col.darkened(0.7), Vector3(1.32, 1.32, 1.06))
			_part(root, _prism(0.4, 0.36, 0.3), FX.glow_mat(Color(1, 1, 1), 4.0), Vector3(0, -0.04, 0.72))
		"nut":       # a red-hot hex nut (every other one is rust orange)
			var col2: Color = c1 if k % 2 == 0 else c2
			_part(root, _torus(0.14, 0.62, 6, 4), FX.edge_mat(edge))
			_part(root, _torus(0.22, 0.52, 6, 4), FX.glow_mat(col2, 2.3))
		"drill":     # an orange drill bit with three sand-colored blades that whirl
			var bit := _part(root, _cyl(0.42, 0.0, 1.5), FX.glow_mat(c1, 2.4), Vector3.ZERO, lay)
			_hull(root, bit, edge, Vector3(1.3, 1.05, 1.3))
			for i in 3:
				var arm := Node3D.new()
				arm.rotation_degrees = Vector3(0, 0, 120.0 * i)
				root.add_child(arm)
				_part(arm, _box(0.7, 0.16, 0.16), FX.glow_mat(c2, 3.0), Vector3(0.45, 0.12, 0.8), Vector3(0, 0, 25))
		"shard":     # a tall ice crystal with a white heart
			var tall := Vector3(0.55, 1.0, 1.4)   # the cones lie along the flight line, so their Z scale is the crystal's height
			var front := _part(root, _cyl(0.5, 0.0, 1.3, 4), FX.glow_mat(c1, 2.6), Vector3(0, 0, -0.3), lay, tall)
			var back := _part(root, _cyl(0.0, 0.5, 0.7, 4), FX.glow_mat(c1, 2.6), Vector3(0, 0, 0.7), lay, tall)
			_hull(root, front, edge, Vector3(1.4, 1.0, 1.3))
			_hull(root, back, edge, Vector3(1.4, 1.0, 1.3))
			_part(root, _cyl(0.0, 0.5, 0.7, 4), FX.glow_mat(c2, 4.0), Vector3(0, 0, 0.95), lay, tall * 0.45)
		_:           # the old laser bolt
			_part(root, _box(0.18, 0.18, 3.2), FX.glow_mat(c1, 4.0))
	return root


## The flash at a muzzle when the gun goes off: a bright bead, a star and a lick of flame, in the weapon's colors.
static func build_flash(w: Dictionary) -> Node3D:
	if w.has("look"):
		return ShotFX.build_flash(w)
	var root := Node3D.new()
	root.name = "MuzzleFlash"
	root.position = Vector3(0, 0, -0.15)
	var c1: Color = w.c1
	var c2: Color = w.c2
	_part(root, _ball(0.3), FX.glow_mat(c2.lerp(Color.WHITE, 0.5), 4.0))
	_part(root, _box(1.0, 0.1, 0.1), FX.glow_mat(c1, 2.4))
	_part(root, _box(0.1, 1.0, 0.1), FX.glow_mat(c1, 2.4))
	_part(root, _cyl(0.2, 0.0, 1.0, 6), FX.glow_mat(c1, 2.4), Vector3(0, 0, -0.55), Vector3(90, 0, 0))
	return root
