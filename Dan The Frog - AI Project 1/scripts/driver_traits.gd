class_name DriverTraits
extends RefCounted
## Who each computer driver is as a racer, so races feel less samey.
##
## Two things make a rival different from race to race:
##   1. FORM: a roll made once at the start of every race. Some days a driver is off the pace, some days they are
##      on fire. It is bounded, so nobody is ever hopeless or unbeatable (see FORM_MAX).
##   2. PERSONALITY: a small lasting bias per driver (an "archetype"), taken from the personalities we gave them
##      in the banter lines. A reckless driver is a little faster but crashes more; a careful one is steadier
##      but a little slower; an inconsistent one has wild swings in form.
## The Final Boss is NOT given a form roll or mistakes: he is always the same, always menacing (see BOSS).
## The player's own car, when the computer drives it (tests, the commercial), is a plain "bot": no form, no mistakes.

## The biggest change a race's form can make to a driver's pace: plus or minus 4 %.
const FORM_MAX := 0.04
## Form is a bell curve around "normal". This is how wide the bell is (before the personality widens or narrows it),
## so most races land within about +-2 % and the +-4 % limit is only reached on a really good or bad day.
const FORM_SIGMA := 0.02
## A driver's total pace change (form + personality) can never go beyond plus or minus 5 %.
const PACE_MAX := 0.05
## After the race starts, drivers get this many seconds before their first mistake (so the start is clean).
const NO_MISTAKES_BEFORE := 7.0
## A rival's mistake is a short slip: running wide, braking late, lifting off, brushing a wall.
## This is the usual number of seconds between slips for an average driver; the personality scales it.
const MISTAKE_GAP_MIN := 25.0
const MISTAKE_GAP_MAX := 55.0

## What each archetype means.
##   pace      = lasting pace bonus (+0.012 = 1.2 % faster)
##   spread    = how wild the form roll is (1.0 normal, 0.35 very steady, 1.6 up and down)
##   mistakes  = how often they slip (1.0 normal, 2.0 twice as often, 0.35 rarely)
##   boost_start    = how full their tank must be before they start a boost (0.3 = jumps on it, 0.7 = waits for a big one)
##   boost_straight = how many meters of clear straight they want ahead before boosting (the tracks' straights are 30 to 260 m, most under 110)
##   boost_cooldown = seconds they wait between boosts
const ARCHETYPES := {
	"reckless":     {"pace": 0.012,  "spread": 1.0,  "mistakes": 2.0,  "boost_start": 0.30, "boost_straight": 70.0,  "boost_cooldown": 1.8},
	"careful":      {"pace": -0.012, "spread": 0.5,  "mistakes": 0.35, "boost_start": 0.50, "boost_straight": 105.0, "boost_cooldown": 3.5},
	"inconsistent": {"pace": 0.0,    "spread": 1.6,  "mistakes": 1.3,  "boost_start": 0.40, "boost_straight": 85.0,  "boost_cooldown": 2.6},
	"steady":       {"pace": -0.004, "spread": 0.35, "mistakes": 0.5,  "boost_start": 0.40, "boost_straight": 90.0,  "boost_cooldown": 2.6},
	"erratic":      {"pace": 0.008,  "spread": 1.4,  "mistakes": 1.7,  "boost_start": 0.35, "boost_straight": 80.0,  "boost_cooldown": 2.0},
	"methodical":   {"pace": 0.0,    "spread": 0.6,  "mistakes": 0.45, "boost_start": 0.55, "boost_straight": 95.0,  "boost_cooldown": 2.2},
	"flashy":       {"pace": 0.004,  "spread": 1.1,  "mistakes": 1.3,  "boost_start": 0.35, "boost_straight": 80.0,  "boost_cooldown": 2.0},
	"calm":         {"pace": 0.004,  "spread": 0.5,  "mistakes": 0.5,  "boost_start": 0.45, "boost_straight": 90.0,  "boost_cooldown": 2.4},
	"fierce":       {"pace": 0.010,  "spread": 0.9,  "mistakes": 1.2,  "boost_start": 0.35, "boost_straight": 75.0,  "boost_cooldown": 1.9},
}

## The Final Boss: no form roll, no mistakes, no bias. He starts a boost as soon as he has a worthwhile burn
## (40 % of his tank is about 1 second) and the road ahead is straight enough.
const BOSS := {"pace": 0.0, "spread": 0.0, "mistakes": 0.0, "boost_start": 0.40, "boost_straight": 80.0, "boost_cooldown": 1.5}
## A computer-driven player car (tests, the commercial): drives cleanly and uses boost sensibly.
const BOT := {"pace": 0.0, "spread": 0.0, "mistakes": 0.0, "boost_start": 0.40, "boost_straight": 80.0, "boost_cooldown": 1.5}

## Which archetype each driver has (by roster id). These follow the personalities from the banter lines.
const ROSTER := {
	"kaeru": "inconsistent",   # Dan The Frog: excitable, goofy, up and down
	"yurei": "calm",           # Vera Night: cool and deadpan
	"tora": "reckless",        # Rocco Blaze: loud, all in
	"kaminari": "steady",      # Kaz Mori: earnest and reliable
	"raijin": "fierce",        # Mika Sato: hard stare, hard driving
	"oni": "flashy",           # Jax Vega: smug showboat
	"shogun": "steady",        # Big Lou: jolly, heavy and consistent
	"hikari": "flashy",        # Goldie Banks: the diva
	"samurai": "steady",       # Grandpa Jin: cheerful and steady
	"akuma": "fierce",         # Zara Venom: predator
	"denki": "erratic",        # Glitch: hacker, glitchy
	"tsubame": "calm",         # Rei Tanaka: laid-back DJ
	"hotaru": "erratic",       # Pip Okada: tiny, fast, a bundle of energy
	"kitsune": "calm",         # Yuki Frost: cool and teasing
	"tanuki": "careful",       # Moose Carter: grumpy trucker, no risks
	"ryusei": "methodical",    # Nova Lee: precise and focused
	"sakura": "methodical",    # Hana Kimura: sweet, but exact
	"gaijin": "flashy",        # Dex Malone: sunglasses and style
	"umi": "steady",           # Coral Diaz: chill
	"taifun": "methodical",    # Omar Aziz: disciplined
	"mecha": "erratic",        # Tess Volt: engine tinkerer, bold
	"shinobi": "steady",       # Ken Arashi: stoic
	"koi": "inconsistent",     # Lin Zhao: bored one minute, awake the next
	"fuji": "steady",          # Bjorn Hale: calm and friendly
}


## Everything the AI needs to know about one driver's personality (a copy, safe to change).
static func traits_for(car_data: Dictionary) -> Dictionary:
	if car_data.get("boss", false):
		return BOSS.duplicate()
	var name: String = ROSTER.get(String(car_data.get("id", "")), "steady")
	var t: Dictionary = ARCHETYPES[name].duplicate()
	t["archetype"] = name
	# A car that is much faster than it is nimble slips more often (speed rating minus handling rating).
	var risk := clampf(float(car_data.get("speed", 7)) - float(car_data.get("handling", 7)), -4.0, 5.0)
	t["mistakes"] = float(t["mistakes"]) * (1.0 + 0.06 * risk)
	return t


## This race's form for a driver: a bell-curve roll, never beyond plus or minus FORM_MAX.
static func roll_form(rng: RandomNumberGenerator, traits: Dictionary) -> float:
	return clampf(rng.randfn(0.0, FORM_SIGMA * float(traits.spread)), -FORM_MAX, FORM_MAX)


## How much faster (+) or slower (-) than their track's base pace a driver is this race. Always within +-PACE_MAX.
static func pace_change(form: float, traits: Dictionary) -> float:
	return clampf(form + float(traits.pace), -PACE_MAX, PACE_MAX)
