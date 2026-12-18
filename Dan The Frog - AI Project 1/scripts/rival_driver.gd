class_name RivalDriver
extends RefCounted
## The brain of a computer-controlled car. Every frame it sets the car's
## throttle, brake and steering: aim at a point up the road, slow for corners.
## It also decides when to use boost, and (for rivals) how well it is driving today.
##
## Three kinds of driver use this brain:
##   a RIVAL in races 1 to 3: has a form roll for the race and a personality (see DriverTraits), makes small mistakes
##   the FINAL BOSS: fixed pace, no mistakes, always the same
##   a BOT (the player's car driven by the computer, for tests and the commercial): clean driving, no mistakes

# --- Boost use ---
const STRAIGHT_CURVATURE := 0.0005  # road with a curve below this counts as straight
const KEEP_BOOST_STRAIGHT := 40.0   # once boosting, carry on while at least this many meters of straight remain
const BOOST_BONUS_UP := 1.2         # how quickly the AI's target speed rises when a boost starts (per second)
const BOOST_BONUS_DOWN := 0.45      # and how quickly it eases back when the boost ends

var car: Car
var skill := 0.9      # 1.0 = drives the car flat out, lower = more cautious. This race's pace already includes form.
var lane := 0.0       # where on the road it likes to drive, in meters from center
var lane_timer := 0.0
var rubber_band := 1.0
var burning := false  # true while the driver is holding the boost button (the Final Boss's effects follow this)

var rng := RandomNumberGenerator.new()  # this driver's own luck; seeded when Game.ai_seed is set, so tests repeat
var traits: Dictionary = {}             # personality numbers from DriverTraits
var form := 0.0                         # this race's form roll (+0.03 = a hot day, -0.03 = an off day)
var is_bot := false                     # the player's car, driven by the computer
var is_boss := false                    # the Final Boss: consistent, no form, no mistakes

var boost_on := false                   # holding boost right now
var boost_cooldown_left := 0.0          # seconds before another boost may start
var clear_straight := 0.0               # meters of straight road ahead (looks about 200 m)
var boost_bonus := 1.0                  # smoothed 1.0 .. 1.22: how much higher the AI aims while boosting

var mistake := ""                       # "" or "wide", "late_brake", "lift", "wall_brush"
var mistake_left := 0.0
var mistake_timer := 0.0
var mistake_side := 1.0
var mistakes_made := 0                  # how many slips this race (tests look at this)
var race_clock := 0.0


func _init(target: Car, rival_skill: float, ai_seed: int = -1) -> void:
	car = target
	is_boss = bool(target.data.get("boss", false))
	is_bot = target.is_player
	if ai_seed >= 0:
		rng.seed = hash([ai_seed, String(target.data.get("id", ""))])  # same seed + same driver = same luck
	else:
		rng.randomize()
	if is_boss:
		traits = DriverTraits.BOSS.duplicate()
	elif is_bot:
		traits = DriverTraits.BOT.duplicate()
	else:
		traits = DriverTraits.traits_for(target.data)
	skill = rival_skill
	if not is_boss and not is_bot:
		form = DriverTraits.roll_form(rng, traits)
		skill = rival_skill * (1.0 + DriverTraits.pace_change(form, traits))
	_schedule_next_mistake(true)


func drive(delta: float, track: Track) -> void:
	race_clock += delta
	_update_mistake(delta, track)
	lane_timer -= delta
	if lane_timer <= 0.0:
		lane_timer = rng.randf_range(2.0, 5.0)
		lane = rng.randf_range(-0.5, 0.5) * track.half_width
	# A slip like running wide or brushing the wall just means aiming for a lane near the rail for a moment.
	var aim_lane := lane
	if mistake == "wide":
		aim_lane = mistake_side * (track.half_width - 2.4)
	elif mistake == "wall_brush":
		aim_lane = mistake_side * (track.half_width - 0.9)

	# Steer toward a point further up the road (further away when going faster).
	var look := int((12.0 + car.speed * 0.32) / Track.STEP)
	var i := mini(car.index + look, track.count() - 1)
	var target := track.points[i] + track.rights[i] * aim_lane
	var to := target - car.position
	var error := wrapf(atan2(to.x, to.z) - car.yaw, -PI, PI)
	car.steer = clampf(-error * 3.2, -1.0, 1.0)

	var wanted := _safe_speed(track, delta)
	if car.finished:
		wanted = 25.0
	car.throttle = 1.0 if car.speed < wanted else 0.0
	if mistake == "lift":
		car.throttle = 0.0  # lifting off for a moment
	car.brake = 1.0 if car.speed > wanted + 5.0 else 0.0
	_decide_boost(delta)


## Boost, for everyone. It starts when there is a real straight ahead (not a pace test), the tank is full enough
## for this driver's style, the car is pointing straight, and the cooldown since the last boost is over.
## It carries on while the straight lasts and there is tank left.
func _decide_boost(delta: float) -> void:
	boost_cooldown_left = maxf(0.0, boost_cooldown_left - delta)
	if car.finished or car.boost_share <= 0.001:
		boost_on = false
	elif boost_on:
		if clear_straight < KEEP_BOOST_STRAIGHT or car.nitro <= 0.02 or absf(car.steer) > 0.45:
			boost_on = false
			var spread := 1.0 if (is_boss or is_bot) else rng.randf_range(0.8, 1.25)
			boost_cooldown_left = float(traits.boost_cooldown) * spread
	elif boost_cooldown_left <= 0.0 and car.speed > 25.0 and absf(car.steer) < 0.35 \
			and clear_straight >= float(traits.boost_straight) \
			and car.nitro >= float(traits.boost_start) * car.boost_share:
		boost_on = true
	burning = boost_on
	car.nitro_held = boost_on


## When the next slip comes. Reckless drivers slip more often, careful ones rarely; the Boss and bots never.
func _schedule_next_mistake(first: bool) -> void:
	var rate := float(traits.mistakes)
	if rate <= 0.01:
		mistake_timer = 1.0e9
		return
	mistake_timer = rng.randf_range(DriverTraits.MISTAKE_GAP_MIN, DriverTraits.MISTAKE_GAP_MAX) / rate
	if first:
		mistake_timer += DriverTraits.NO_MISTAKES_BEFORE


func _update_mistake(delta: float, track: Track) -> void:
	if mistake != "":
		mistake_left -= delta
		if mistake_left <= 0.0:
			mistake = ""
			_schedule_next_mistake(false)
		return
	if car.finished:
		return
	mistake_timer -= delta
	if mistake_timer > 0.0:
		return
	# Never in the last stretch: a slip right at the line would decide a race too cheaply.
	if car.distance > track.race_length() * 0.94:
		mistake_timer = 5.0
		return
	# Pick a slip that fits the road: braking late only makes sense with a corner coming.
	var kinds := ["late_brake", "wide", "lift"] if clear_straight < 110.0 else ["wall_brush", "lift", "wide"]
	mistake = kinds[rng.randi() % kinds.size()]
	mistake_side = 1.0 if rng.randf() < 0.5 else -1.0
	var lengths := {"wide": 2.0, "late_brake": 2.6, "lift": 0.7, "wall_brush": 1.3}
	mistake_left = float(lengths[mistake]) * rng.randf_range(0.8, 1.2)
	mistakes_made += 1


## Look at the corners coming up and work out how fast we can go right now
## and still be able to brake in time for each of them. Also measures the straight ahead.
func _safe_speed(track: Track, delta := 0.0) -> float:
	var pace := skill * rubber_band * (0.9 if mistake == "lift" else 1.0)
	# While boosting, aim higher: the car really does go faster (top speed x1.22), so the AI should use it.
	var want_bonus := Car.BOOST_TOP_MULT if car.boosting else 1.0
	boost_bonus = move_toward(boost_bonus, want_bonus, (BOOST_BONUS_UP if want_bonus > boost_bonus else BOOST_BONUS_DOWN) * delta)
	var best := car.top_speed * pace * boost_bonus
	var cornering := 78.0 * pace * pace
	var braking := 38.0 * (1.5 if mistake == "late_brake" else 1.0)  # a late brake assumes it can stop harder than it can
	clear_straight = 198.0
	var corner_seen := false
	for k in range(0, 100, 3):
		var j := mini(car.index + k, track.count() - 1)
		var curve := track.curvature[j]
		if curve < STRAIGHT_CURVATURE:
			continue
		if not corner_seen:
			clear_straight = k * Track.STEP  # meters until the first real corner
			corner_seen = true
		var corner_speed := sqrt(cornering / curve)
		var allowed := sqrt(corner_speed * corner_speed + 2.0 * braking * k * Track.STEP)
		best = minf(best, allowed)
	return best
