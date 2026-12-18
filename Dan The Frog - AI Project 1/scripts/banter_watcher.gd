class_name BanterWatcher
extends Node
## Watches one race and tells the Banter autoload when something worth a comment happens:
## the cars lining up, someone taking the lead or passing someone, a crash into the wall, the last lap, the finish...
## It only DETECTS and describes. Whether a line actually plays (spacing, limits, who may talk) is Banter's decision.
##
## The race calls update() once per physics frame, so everything here runs on race time (it pauses with the race,
## and the fast simulated races used by the tests behave exactly like real ones).
##
## What each of the 32 kinds of line in the banter data is used for:
##   grid_start            a front-row rival and then your own driver, during the countdown
##   grid_greet            the Boss greets your driver by name on the grid (boss race)  (boss_grid_start: his generic version)
##   take_lead / lose_lead the driver who takes the lead / the driver who loses it
##   pass_driver           the passer says something to the exact driver they passed (a line for every pair of drivers)
##   pass / got_passed     a general version said by the passer / by the one who was passed (never both for one pass)
##   boost_use             a driver starts a boost (rare)
##   wall_hit              a driver scrapes a wall at speed
##   last_place            a driver has sat in last place for a while
##   comeback              a driver gained 2 or more places in about 10 seconds
##   final_stretch         the leader (or you) near the end
##   close_finish          the first two cars cross the line within about a second
##   race_win / race_lose  the winner gloats / your driver loses
##   boss race: boss_take_lead, boss_comeback, boss_lead, boss_taunt, boss_boost, boss_crash, boss_final_stretch,
##   player_passes_boss, boss_close_finish, boss_win / boss_win_vs / boss_win_vs_dan, boss_lose / boss_lose_vs / boss_lose_vs_dan
##   boss_stun             not here: the stun plays its own taunt (boss_stun.gd) and tells Banter to stand back

# --- How an event is recognised ---
const PASS_HOLD := 0.8              # the new order must hold this long (seconds) before it counts as a pass
const PASS_MAX_GAP := 40.0          # ...and the two cars must be within this many meters when it is confirmed
const QUIET_START := 6.0            # no pass chatter in the first seconds of the race (everyone is still sorting out the grid)
const AI_PASS_CHANCE := 0.6         # a pass between two computer drivers only gets a comment this often (yours always may)
const LAST_PLACE_AFTER := 30.0      # not before this race time
const LAST_PLACE_HOLD := 8.0        # a driver must have been last this long
const LAST_PLACE_REPEAT := 90.0     # and the same driver is not called "last" again for this long
const COMEBACK_PLACES := 2          # gaining this many places...
const COMEBACK_WINDOW := 10.0       # ...within this many seconds
const COMEBACK_REPEAT := 60.0
const FINAL_STRETCH_AT := 0.82      # share of the race
const BOSS_FINAL_STRETCH_AT := 0.80
const CLOSE_FINISH_SECONDS := 1.0   # gap at the line that counts as "close"
const WALL_DEBOUNCE := 6.0          # one wall comment per car per this many seconds
const WALL_MIN_SPEED := 25.0        # scrapes slower than this (m/s) are ignored
const GRID_AT := 3.4                # the grid lines start when the countdown reaches this
# --- How often the "sometimes" events speak up ---
const RIVAL_BOOST_CHANCE := 0.10
const PLAYER_BOOST_CHANCE := 0.05   # low: your driver should still be free to speak for the big moments
const BOSS_BOOST_CHANCE := 0.30
const BOSS_BOOST_REPEAT := 25.0
const RIVAL_WALL_CHANCE := 0.5
const PLAYER_WALL_CHANCE := 0.75
const BOSS_WALL_CHANCE := 0.8
const BOSS_LEAD_GAP := 40.0         # meters ahead of you that makes him gloat...
const BOSS_LEAD_HOLD := 10.0        # ...if it has lasted this many seconds
const BOSS_LEAD_REPEAT := 25.0
const BOSS_TAUNT_FIRST := Vector2(20.0, 32.0)    # a random time (race seconds) for his first taunt
const BOSS_TAUNT_EVERY := Vector2(30.0, 50.0)    # and then every so often
const BOSS_COMEBACK_AFTER := 8.0    # he was behind you at least this long before passing you: that is a "comeback"

const COUNTDOWN := 0                # race.state values
const RACING := 1

var race: Node
var enabled := true                    # the commercial's director and some tests switch the chatter off
var rng := RandomNumberGenerator.new()
var player_id := ""
var boss := false

var order: Array = []                  # the cars, in the order everyone has accepted (first place first)
var swap_time: Dictionary = {}         # "a>b" -> how long b has been ahead of a
var boost_was: Dictionary = {}         # car -> was it boosting last frame
var wall_last: Dictionary = {}         # car -> race time of the last wall comment
var place_log: Dictionary = {}         # car -> Array of [time, place], one sample a second
var last_sample := -1.0
var last_since: Dictionary = {}        # car -> how long it has been last
var last_called: Dictionary = {}       # "last:<car>" / "comeback:<car>" -> race time it was last said
var scheduled: Array = []              # [{at, ev}] events to send a little later
var grid_done := false
var final_done := false
var boss_final_done := false
var finish_done := false
var boss_behind_time := 0.0            # how long the Boss has been behind you
var boss_ahead_time := 0.0             # how long he has been well ahead
var boss_lead_said := -1000.0
var boss_boost_said := -1000.0
var next_taunt := 0.0


func setup(race_node: Node) -> void:
	race = race_node
	boss = Game.boss_race
	player_id = Game.player_car.id
	if Game.ai_seed >= 0:
		rng.seed = hash([Game.ai_seed, "banter"])
		Banter.data.rng.seed = hash([Game.ai_seed, "banter lines"])
	else:
		rng.randomize()
	Banter.begin_race(boss, player_id)
	order = race.standings()
	for car: Car in race.cars:
		boost_was[car] = false
		place_log[car] = []
		car.scraped.connect(_on_scraped.bind(car))
	next_taunt = rng.randf_range(BOSS_TAUNT_FIRST.x, BOSS_TAUNT_FIRST.y)


func _exit_tree() -> void:
	Banter.end_race()


## Called by the race every physics frame.
func update(delta: float) -> void:
	if not enabled:
		return
	Banter.tick(delta)
	for item: Dictionary in scheduled.duplicate():
		if Banter.clock >= item.at:
			scheduled.erase(item)
			Banter.request(item.ev)
	if race.state == COUNTDOWN:
		if not grid_done and race.countdown <= GRID_AT:
			_grid()
		return
	_check_passes(delta)
	_boost_edges()
	_check_places(delta)
	_check_progress()
	if boss:
		_boss_events(delta)
	_check_finish()


# ---------------------------------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------------------------------

func _id(car: Car) -> String:
	return car.data.id


func _boss_car() -> Car:
	return race.cars[1]


func _chance(p: float) -> bool:
	return rng.randf() < minf(p * Banter.chance_scale(), 1.0)


## Puts the options in a random order where heavier ones tend to come first: [[option, weight], ...] -> [option, ...]
func _ordered(weighted: Array) -> Array:
	var pool := weighted.duplicate()
	var result: Array = []
	while not pool.is_empty():
		var total := 0.0
		for item: Array in pool:
			total += item[1]
		var roll := rng.randf() * total
		for item: Array in pool:
			roll -= item[1]
			if roll <= 0.0 or item == pool[pool.size() - 1]:
				result.append(item[0])
				pool.erase(item)
				break
	return result


func _say(options: Array, priority: int, stale := Banter.STALE_AFTER, delay := 0.0, ignore_gap := false) -> void:
	Banter.request({"options": options, "priority": priority, "stale": stale, "delay": delay, "ignore_gap": ignore_gap})


func _say_later(after: float, options: Array, priority: int, stale := Banter.STALE_AFTER, delay := 0.0, ignore_gap := false) -> void:
	var ev := {"options": options, "priority": priority, "stale": stale, "delay": delay, "ignore_gap": ignore_gap}
	scheduled.append({"at": Banter.clock + after, "ev": ev})


func _opt(car_id: String, trigger: String, target := "") -> Dictionary:
	return {"car": car_id, "trigger": trigger, "target": target}


# ---------------------------------------------------------------------------------------------------
# The grid (during the countdown)
# ---------------------------------------------------------------------------------------------------

func _grid() -> void:
	grid_done = true
	if boss:
		var greet := _ordered([[_opt("final_boss", "grid_greet", player_id), 5.0], [_opt("final_boss", "boss_grid_start"), 2.0]])
		_say(greet, Banter.Priority.BOSS, 5.0, 0.0, true)
	else:
		var front: Car = race.cars[1 + rng.randi() % 2]    # one of the two cars on the front row
		_say([_opt(_id(front), "grid_start")], Banter.Priority.LEAD, 5.0, 0.0, true)
	# ...and your own driver answers.
	_say_later(0.2, [_opt(player_id, "grid_start")], Banter.Priority.LEAD, 5.0, 0.0, true)


# ---------------------------------------------------------------------------------------------------
# Passes and lead changes
# ---------------------------------------------------------------------------------------------------

func _check_passes(delta: float) -> void:
	for i in order.size():
		for j in range(i + 1, order.size()):
			var ahead: Car = order[i]
			var behind: Car = order[j]
			if ahead.finished or behind.finished:
				continue
			var key := "%d>%d" % [race.cars.find(ahead), race.cars.find(behind)]
			if behind.distance > ahead.distance:
				swap_time[key] = swap_time.get(key, 0.0) + delta
				if swap_time[key] >= PASS_HOLD:
					swap_time.erase(key)
					var gap := behind.distance - ahead.distance
					order.remove_at(j)
					order.insert(i, behind)
					if gap <= PASS_MAX_GAP and race.race_time >= QUIET_START:
						_on_pass(behind, ahead, i == 0)
					return    # one change per frame; the next frame carries on from the new order
			else:
				swap_time.erase(key)


func _on_pass(passer: Car, passed: Car, took_lead: bool) -> void:
	if boss:
		_on_boss_pass(passer, passed)
		return
	var involves_player := passer.is_player or passed.is_player
	if not involves_player and not _chance(AI_PASS_CHANCE):
		return
	var a := _id(passer)
	var b := _id(passed)
	if took_lead:
		var options := _ordered([[_opt(a, "take_lead"), 5.5], [_opt(b, "lose_lead"), 3.0], [_opt(a, "pass_driver", b), 1.5]])
		_say(options, Banter.Priority.LEAD)
	else:
		var options := _ordered([[_opt(a, "pass_driver", b), 4.5], [_opt(a, "pass"), 2.5], [_opt(b, "got_passed"), 3.0]])
		_say(options, Banter.Priority.PASS)


## One-on-one with the Boss: every pass is a lead change.
func _on_boss_pass(passer: Car, passed: Car) -> void:
	if passer == _boss_car():
		var options := [[_opt("final_boss", "pass_driver", player_id), 4.0], [_opt("final_boss", "boss_take_lead"), 3.0]]
		if boss_behind_time >= BOSS_COMEBACK_AFTER:
			options.append([_opt("final_boss", "boss_comeback"), 4.0])
		_say(_ordered(options), Banter.Priority.BOSS)
	else:
		var options := _ordered([[_opt("final_boss", "player_passes_boss"), 5.0], [_opt(player_id, "pass_driver", "final_boss"), 2.5],
				[_opt(player_id, "take_lead"), 1.0]])
		_say(options, Banter.Priority.BOSS)


# ---------------------------------------------------------------------------------------------------
# Boosts and walls
# ---------------------------------------------------------------------------------------------------

func _boost_edges() -> void:
	for car: Car in race.cars:
		var started: bool = car.boosting and not boost_was[car]
		boost_was[car] = car.boosting
		if not started or car.finished:
			continue
		if boss and car == _boss_car():
			if Banter.clock - boss_boost_said >= BOSS_BOOST_REPEAT and _chance(BOSS_BOOST_CHANCE):
				boss_boost_said = Banter.clock
				_say([_opt("final_boss", "boss_boost")], Banter.Priority.BOSS)
		elif _chance(PLAYER_BOOST_CHANCE if car.is_player else RIVAL_BOOST_CHANCE):
			_say([_opt(_id(car), "boost_use")], Banter.Priority.AMBIENT)


func _on_scraped(car: Car) -> void:
	if race.state != RACING or car.finished or car.speed < WALL_MIN_SPEED:
		return
	if Banter.clock - wall_last.get(car, -1000.0) < WALL_DEBOUNCE:
		return
	wall_last[car] = Banter.clock
	if boss and car == _boss_car():
		if _chance(BOSS_WALL_CHANCE):
			_say([_opt("final_boss", "boss_crash")], Banter.Priority.BOSS)
	elif _chance(PLAYER_WALL_CHANCE if car.is_player else RIVAL_WALL_CHANCE):
		_say([_opt(_id(car), "wall_hit")], Banter.Priority.AMBIENT)


# ---------------------------------------------------------------------------------------------------
# Last place and comebacks (races 1 to 3)
# ---------------------------------------------------------------------------------------------------

func _check_places(delta: float) -> void:
	if boss:
		return
	var t: float = race.race_time
	var count := order.size()
	for car: Car in race.cars:
		if not car.finished and order.find(car) == count - 1:
			last_since[car] = last_since.get(car, 0.0) + delta
		else:
			last_since[car] = 0.0
		if t >= LAST_PLACE_AFTER and last_since[car] >= LAST_PLACE_HOLD \
				and t - last_called.get("last:%d" % car.get_instance_id(), -1000.0) >= LAST_PLACE_REPEAT:
			last_called["last:%d" % car.get_instance_id()] = t
			if car.is_player or _chance(0.5):
				_say([_opt(_id(car), "last_place")], Banter.Priority.AMBIENT)
	if t - last_sample >= 1.0:
		last_sample = t
		for car: Car in race.cars:
			var log: Array = place_log[car]
			log.append([t, order.find(car)])
			while log.size() > 0 and t - log[0][0] > COMEBACK_WINDOW + 1.0:
				log.pop_front()
			if log.size() >= 2 and t >= 14.0 and not car.finished:
				var gained: int = log[0][1] - order.find(car)   # places are 0 for first, so a smaller number is better
				if gained >= COMEBACK_PLACES and t - last_called.get("comeback:%d" % car.get_instance_id(), -1000.0) >= COMEBACK_REPEAT:
					last_called["comeback:%d" % car.get_instance_id()] = t
					if car.is_player or _chance(0.6):
						_say([_opt(_id(car), "comeback")], Banter.Priority.PASS)


# ---------------------------------------------------------------------------------------------------
# The last part of the race
# ---------------------------------------------------------------------------------------------------

func _check_progress() -> void:
	var length: float = race.track.race_length()
	var leader: Car = order[0]
	var progress := leader.distance / length
	if boss:
		if not boss_final_done and progress >= BOSS_FINAL_STRETCH_AT:
			boss_final_done = true
			_say([_opt("final_boss", "boss_final_stretch")], Banter.Priority.BOSS)
			if _chance(0.6):
				_say_later(1.0, [_opt(player_id, "final_stretch")], Banter.Priority.PASS, 4.0)
	elif not final_done and progress >= FINAL_STRETCH_AT:
		final_done = true
		var speaker: Car = race.player if order.find(race.player) <= 1 else leader
		_say([_opt(_id(speaker), "final_stretch")], Banter.Priority.PASS, 3.0)


func _check_finish() -> void:
	if finish_done:
		return
	var winner: Car = null
	for car: Car in race.cars:
		if car.finished:
			winner = car
			break
	if winner == null:
		return
	finish_done = true
	var standings: Array = race.standings()
	winner = standings[0]
	var second: Car = standings[1]
	var gap_seconds := 99.0
	if second.finished:
		gap_seconds = second.finish_time - winner.finish_time
	else:
		gap_seconds = (winner.distance - second.distance) / maxf(second.speed, 15.0)
	var close := gap_seconds < CLOSE_FINISH_SECONDS
	if boss:
		_boss_finish(winner, close)
		return
	var player_in_top_two := winner.is_player or second.is_player
	if close:
		_say([_opt(player_id if player_in_top_two else _id(winner), "close_finish")], Banter.Priority.LEAD, 8.0, 1.0, true)
	elif winner.is_player:
		_say([_opt(player_id, "race_win")], Banter.Priority.LEAD, 8.0, 1.0, true)
	else:
		var gloat := _opt(_id(winner), "race_win")
		var lose := _opt(player_id, "race_lose")
		_say([gloat, lose] if rng.randf() < 0.55 else [lose, gloat], Banter.Priority.LEAD, 8.0, 1.0, true)


func _boss_finish(winner: Car, close: bool) -> void:
	var boss_won := winner == _boss_car()
	var dan := player_id == "kaeru"
	var options: Array = []
	if close and rng.randf() < 0.5:
		options.append(_opt("final_boss", "boss_close_finish"))
	if boss_won:
		options.append(_opt("final_boss", "boss_win_vs_dan") if dan else _opt("final_boss", "boss_win_vs", player_id))
		options.append(_opt("final_boss", "boss_win"))
	else:
		options.append(_opt("final_boss", "boss_lose_vs_dan") if dan else _opt("final_boss", "boss_lose_vs", player_id))
		options.append(_opt("final_boss", "boss_lose"))
	_say(options, Banter.Priority.BOSS, 8.0, 0.8, true)
	# Then your own driver has the last word.
	if boss_won:
		if _chance(0.6):
			_say_later(0.4, [_opt(player_id, "race_lose")], Banter.Priority.LEAD, 10.0, 2.5, true)
	else:
		_say_later(0.4, [_opt(player_id, "race_win")], Banter.Priority.LEAD, 10.0, 2.5, true)


# ---------------------------------------------------------------------------------------------------
# The Boss's own chatter
# ---------------------------------------------------------------------------------------------------

func _boss_events(delta: float) -> void:
	if finish_done:
		return    # the race is decided: no more chatter, only the finish lines
	var gap: float = _boss_car().distance - race.player.distance   # positive: he is ahead
	boss_behind_time = boss_behind_time + delta if gap < 0.0 else 0.0
	boss_ahead_time = boss_ahead_time + delta if gap > BOSS_LEAD_GAP else 0.0
	var t: float = race.race_time
	if boss_ahead_time >= BOSS_LEAD_HOLD and t - boss_lead_said >= BOSS_LEAD_REPEAT:
		boss_lead_said = t
		if _chance(0.6):
			_say([_opt("final_boss", "boss_lead")], Banter.Priority.BOSS)
	if t >= next_taunt:
		next_taunt = t + rng.randf_range(BOSS_TAUNT_EVERY.x, BOSS_TAUNT_EVERY.y)
		_say([_opt("final_boss", "boss_taunt")], Banter.Priority.BOSS)
