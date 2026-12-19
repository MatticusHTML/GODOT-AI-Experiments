class_name Car
extends Node3D
## One race car (player or rival). Something else decides the controls
## (throttle, brake, steer, nitro_held); this script does the driving physics.

signal scraped  # touching a guardrail

const RAIL_MARGIN := 1.05  # how close the car's center can get to a rail

# --- Boost numbers. Every car (player, rival and Final Boss) uses the same boost; only the tank size differs. ---
const BOOST_TOP_MULT := 1.22     # top speed while boosting is 22 % higher
const BOOST_ACCEL := 16.0        # extra acceleration (m/s per second) while boosting
const BOOST_DRAIN := 0.38        # tank used per second of boosting (a full tank of 1.0 lasts about 2.6 s)
const BOOST_RECHARGE := 0.07     # tank refilled per second when NOT boosting (about 14 s for a full tank)

var data: Dictionary
var is_player := false

# Controls, set every frame by the player input or the computer.
var throttle := 0.0    # 0..1
var brake := 0.0       # 0..1
var steer := 0.0       # -1 left .. +1 right
var nitro_held := false

# Stats, worked out from the car's 1-10 ratings in cars.json.
var top_speed := 75.0  # meters per second
var accel := 25.0
var turn_rate := 2.0
var grip := 7.5
var tire_scrub := 0.0  # speed lost while sliding sideways (only some Garage tyres have any: the loose "drift" compounds)

# Current state.
var speed := 0.0       # meters per second, negative = reversing
var yaw := 0.0         # which way the nose points
var move_angle := 0.0  # which way the car is actually moving (lags behind = drift)
var nitro := 1.0       # boost in the tank, 0..boost_share
var boost_share := 1.0 # size of the tank and speed it refills, compared to a normal car
var boosting := false
var fov_kick := 0.0    # extra camera zoom-out asked for by the boost effect
var index := 0         # closest track point
var distance := 0.0    # meters driven past the start line
var finished := false
var finish_time := 0.0


func setup(car_data: Dictionary, player: bool) -> void:
	data = car_data
	is_player = player
	top_speed = 58.0 + data.speed * 2.6
	accel = 14.0 + data.accel * 1.7
	turn_rate = 1.45 + data.handling * 0.075
	grip = 4.5 + data.handling * 0.45
	_apply_garage_options()
	add_child(CarBuilder.build(data))
	if Settings.trail_mode != Trail.Mode.OFF:
		var trail := Trail.new()
		trail.setup(self, Settings.trail_mode, data)
		add_child(trail)
	var fx := BoostFx.new()
	fx.setup(self)
	add_child(fx)
	var boost_sound := BoostAudio.new()  # rivals' and the Boss's boost sounds come from their car; yours is centred
	boost_sound.setup(self)
	add_child(boost_sound)


## The player's Garage choices (only present in the data of the player's own car, see Garage.styled):
## a small engine bonus per boss beaten, and the tyre compound's handling.
func _apply_garage_options() -> void:
	var tier: int = int(data.get("engine_tier", 0))
	if tier > 0:
		top_speed *= 1.0 + Garage.data.engine.top_speed_per_tier * tier
		accel *= 1.0 + Garage.data.engine.accel_per_tier * tier
	if data.has("tire"):
		var tire: Dictionary = Garage.tire_params(String(data.tire))
		grip *= float(tire.grip)
		turn_rate *= float(tire.turn)
		tire_scrub = float(tire.scrub)
		top_speed *= float(tire.get("top", 1.0))   # loose tyres carry a little more speed, tight ones a little less: the trade-off is even on lap time


## Puts the car at a spot in the world, stopped. Used by Free Drive.
func place_at(spot: Vector3, facing: float) -> void:
	position = spot
	yaw = facing
	move_angle = facing
	speed = 0.0
	rotation = Vector3(0, yaw, 0)


func place(track: Track, track_index: int, side_offset: float) -> void:
	index = track_index
	position = track.points[index] + track.rights[index] * side_offset
	yaw = track.heading_at(index)
	move_angle = yaw
	speed = 0.0
	distance = track.distance_along(position, index)
	_update_visual(track)


## One frame of driving on a race track.
func step(delta: float, track: Track) -> void:
	drive(delta)
	index = track.closest_index(position, index)
	_hit_guardrails(delta, track)
	distance = track.distance_along(position, index)
	_update_visual(track)


## Speed, steering and movement, without any walls. Races and Free Drive both use this.
func drive(delta: float) -> void:
	_update_speed(delta)

	# Steering only works while rolling, and gets heavier at high speed.
	var ratio := clampf(absf(speed) / top_speed, 0.0, 1.0)
	var rate := turn_rate * clampf(absf(speed) / 12.0, 0.0, 1.0) * lerpf(1.0, 0.66, ratio)
	var direction := 1.0 if speed >= 0.0 else -1.0
	yaw -= steer * rate * direction * delta

	# The direction of travel catches up with the nose. Less grip = more drift.
	move_angle = lerp_angle(move_angle, yaw, 1.0 - exp(-grip * delta))
	if tire_scrub > 0.0:   # loose tyres: sliding sideways costs a little speed
		speed -= speed * tire_scrub * absf(sin(yaw - move_angle)) * delta
	position += Vector3(sin(move_angle), 0, cos(move_angle)) * speed * delta


func _update_speed(delta: float) -> void:
	var top := top_speed
	var push := accel
	boosting = nitro_held and nitro > 0.02 and throttle > 0.0
	if boosting:
		top *= BOOST_TOP_MULT
		push += BOOST_ACCEL
		nitro = maxf(0.0, nitro - BOOST_DRAIN * delta)
	else:
		nitro = minf(boost_share, nitro + BOOST_RECHARGE * boost_share * delta)

	if throttle > 0.0 and speed < top:
		var fade := 1.0 - pow(maxf(speed, 0.0) / top, 2.0)
		speed += push * throttle * fade * delta
	if brake > 0.0:
		speed -= (48.0 if speed > 0.0 else 14.0) * brake * delta
		speed = maxf(speed, -16.0)
	if throttle == 0.0 and brake == 0.0:
		speed = move_toward(speed, 0.0, 9.0 * delta)
	if speed > top:
		speed = move_toward(speed, top, 16.0 * delta)


func _hit_guardrails(delta: float, track: Track) -> void:
	var side := track.lateral(position, index)
	var limit := track.half_width - RAIL_MARGIN
	if absf(side) <= limit:
		return
	# Put the car back inside the rail.
	position -= track.rights[index] * (side - signf(side) * limit)
	var road := track.heading_at(index)
	if cos(yaw - road) < 0.0:
		road += PI  # the car is facing backwards
	# Hitting at a steep angle costs more speed than brushing along the rail.
	var impact := absf(sin(move_angle - road))
	speed *= 1.0 - clampf(impact * 0.45, 0.0, 0.4) - 0.25 * delta
	move_angle = road if speed >= 0.0 else move_angle
	yaw = lerp_angle(yaw, road, 1.0 - exp(-7.0 * delta))
	if absf(speed) > 8.0:
		scraped.emit()


func _update_visual(track: Track) -> void:
	position.y = track.height_at(position, index)
	var ahead := mini(index + 1, track.count() - 1)
	var slope := (track.points[ahead].y - track.points[index].y) / Track.STEP
	var facing := cos(yaw - track.heading_at(index))
	rotation = Vector3(-atan(slope) * facing, yaw, 0)


func kmh() -> int:
	return roundi(absf(speed) * 3.6)
