"""The edit for Commercial 2. Run it to write commercial/v2/timeline_v2.json (the director films it, assemble_v2.py mixes it).

The voices set the pace: sections follow the script, and each section lasts as long as its lines do. Inside a section the
shots share the time by weight. Drivers' lines start a little before the previous line ends, like real cross-talk.
All times are seconds.
"""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
TEMPO = 1.10                 # every voice is played this much faster to tighten the pauses
OVERLAP = 0.22               # a driver chimes in this long before the previous line is over
GAP = 0.12                   # silence between lines that do not overlap
script = json.loads((HERE / "script_v2.json").read_text(encoding="utf-8"))
lengths = json.loads((HERE / "timings_v2.json").read_text(encoding="utf-8"))
words = {}   # (word timings are not needed: the subtitle types out evenly over the line)

# ---- Camera moves (copied from commercial 1, which looked good) ----
STUDIO_A = {"off": [[6.5, 1.5, 6.0], [-4.0, 1.2, 7.5]], "look": [0, 0.7, 0], "fov": 40, "orbit": [0, 55]}
STUDIO_B = {"off": [[-3.5, 0.7, 7.0], [3.5, 0.9, 6.0]], "look": [0, 0.8, 0], "fov": 42}
STUDIO_C = {"off": [[0.0, 0.85, -6.4], [0.0, 0.78, -5.6]], "look": [0, 0.62, -2.4], "fov": 32}
RACE_REAR = {"follow": 0, "off": [[0, 1.8, -4.8], [0, 1.6, -4.0]], "look": [0, 0.9, 4.0], "fov": [66, 86], "lag": 0.05}
RACE_LOW = {"follow": 0, "off": [[2.2, 0.45, -4.4], [-2.2, 0.5, -4.4]], "look": [0, 0.5, -1.0], "fov": 62, "lag": 0.02}
RACE_FRONT = {"follow": 0, "off": [[1.6, 0.9, 8.0], [-1.2, 1.1, 6.8]], "look": [0, 0.7, 0.0], "fov": 62, "lag": 0.03}
RACE_SIDE = {"follow": 0, "off": [[7.5, 1.1, 0.5], [6.5, 1.3, -2.5]], "look": [-1.5, 0.8, 0.5], "fov": 58, "lag": 0.03}
RACE_HIGH = {"follow": 0, "off": [[-7.0, 6.0, -10.0], [-9.0, 9.0, -4.0]], "look": [0, 1.0, 5.0], "fov": 62, "lag": 0.05}
RACE_CHASE = {"follow": 0, "off": [0, 2.3, -7.0], "look": [0, 1.0, 4.0], "fov": 70}

DAN_LOOK = {"body": "sunset", "glow": "lime", "flame": "lime", "plate": "gold", "rim": "ring", "rim_color": "mint"}
LOOKS = {
    "kaeru": DAN_LOOK,
    "tora": {"body": "crimson", "glow": "yellow", "plate": "chrome", "rim": "turbine"},
    "oni": {"body": "midnight", "glow": "hot_pink", "flame": "hot_pink", "plate": "pink", "rim": "spinner", "rim_color": "hot_pink"},
    "hikari": {"body": "champion", "glow": "cyan", "plate": "gold", "rim": "wide"},
    "samurai": {"body": "white", "glow": "violet", "plate": "cyan", "rim": "ring", "rim_color": "violet"},
    "yurei": {"body": "violet", "glow": "cyan", "flame": "hot_pink", "plate": "lime", "rim": "spinner"},
}


def race(level, cam, tag="", player="kaeru", at=0.1, speed=52, skill=0.96, **extra):
    shot = {"kind": "race", "level": level, "player": player, "at": at, "speed": speed, "skill": skill, "trail": 2, "cam": cam,
            "look": LOOKS[player], "lineup": [[0, 0.0, speed], [30, -3.0, speed], [44, 3.0, speed], [56, -2.0, speed]]}
    if tag:
        shot["tag"] = tag
    shot.update(extra)
    return shot


# ---- The sections: (section name, [(weight, shot), ...]) in order. Shot durations come from the lines. ----
SECTIONS = {
    "boot": [(1.0, {"kind": "boot", "press": 4.6})],
    # The shots follow the words: the Host talks over the first two cars, Dan's line is on Dan's car, Rocco's on Rocco's.
    "roster": [(1.7, {"kind": "studio", "car": "oni", "look": LOOKS["oni"], "cam": STUDIO_C, "tag": "24 DRIVERS", "flash": True}),
               (1.7, {"kind": "studio", "car": "hikari", "look": LOOKS["hikari"], "cam": STUDIO_B}),
               (2.1, {"kind": "studio", "car": "kaeru", "look": LOOKS["kaeru"], "cam": STUDIO_A}),
               (2.4, {"kind": "studio", "car": "tora", "look": LOOKS["tora"], "cam": STUDIO_B}),
               (1.7, {"kind": "studio", "car": "samurai", "look": LOOKS["samurai"], "cam": STUDIO_A})],
    # ...and the worlds: the Host names the three worlds, Dan's line is in the bayou, Vera's on the rainbow road.
    "worlds": [(2.4, race(0, RACE_REAR, "NEON HARBOR", at=0.12)),
               (2.4, race(0, RACE_SIDE, "NEW RIVALS EVERY RACE", at=0.40, rivals=["tora", "oni", "samurai"])),
               (5.0, race(1, RACE_FRONT, "RIBBIT BAYOU", at=0.30)),
               (4.9, race(2, RACE_HIGH, "FROGSTAR HIGHWAY", at=0.40, rivals=["tora", "oni", "samurai"]))],
    "boost": [(1.0, race(0, RACE_REAR, "WARP BOOST", player="yurei", at=0.02, speed=40, boost=[[0, 0.3, 4.0]])),
              (1.0, race(0, RACE_LOW, "TRAIL LIGHTS", player="yurei", at=0.05, speed=58, boost=[[0, 0.0, 4.0]])),
              (1.0, race(0, RACE_CHASE, "", player="tora", at=0.12, speed=54, boost=[["tora", 0.0, 4.0]], rivals=["kaeru", "oni", "samurai"]))],
    "banter": [(1.0, race(0, RACE_SIDE, "DRIVERS TALK", player="tora", at=0.45, speed=52, rivals=["kaeru", "oni", "samurai"])),
               (1.0, race(1, RACE_LOW, "", player="kaeru", at=0.20, speed=52)),
               (1.0, race(2, RACE_FRONT, "", player="kaeru", at=0.34, speed=52))],
    "garage": [(2.1, {"kind": "garage", "car": "kaeru", "look": {"body": "sunset"},
                      "steps": [[0.1, "tab", 0], [0.8, "set", "body", "hot_pink"], [1.5, "set", "glow", "cyan"], [2.2, "set", "flame", "violet"],
                                [2.9, "set", "plate", "gold"], [3.6, "tab", 1], [4.2, "set", "tire", "drift"], [4.8, "set", "rim", "ring"],
                                [5.4, "tab", 2]]}),
               (0.8, {"kind": "studio", "car": "kaeru", "look": {"body": "champion", "glow": "lime", "plate": "gold", "rim": "ring", "rim_color": "lime"},
                      "cam": STUDIO_C, "flash": True})],
    "free": [(1.0, {"kind": "free", "player": "kaeru", "npcs": 16, "at": "village", "tag": "FREE DRIVE", "cam": {"follow": 0, "off": [[2.0, 1.4, -6.0], [-2.0, 1.8, -7.5]], "look": [0, 1.0, 4.0], "fov": 72, "lag": 0.05}}),
             (1.0, {"kind": "free", "player": "kaeru", "npcs": 23, "at": "oval", "tag": "THE OVAL", "cam": {"follow": 0, "off": [[0, 70, -90], [30, 55, -60]], "look": [0, 0, 20], "fov": 60, "lag": 0.08}})],
    "controls": [(1.0, {"kind": "ui", "scene": "settings", "trail": 0, "trail_cycle": [0.25, 0.95, 1.65]}),
                 (1.0, race(1, RACE_CHASE, "KEYBOARD + GAMEPAD", player="yurei", at=0.5)),
                 (1.0, race(2, RACE_LOW, "", player="kaeru", at=0.6))],
    "tease": [(1.0, {"kind": "tease"})],
    "card": [(1.0, {"kind": "card", "tagline": "FOUR CARS. ONE ROAD. ZERO CHILL."})],
}
ORDER = ["boot", "roster", "worlds", "boost", "banter", "garage", "free", "controls", "tease", "card"]
MIN_SHOT = 1.0
TAIL = {"boot": 4.0, "card": 2.4, "tease": 0.3}      # extra seconds after the last line of a section (the logo plays out, the end card holds)
LEAD = {"boot": 1.6, "tease": 0.0}                  # seconds before a section's first line (the boot has a moment of music first)

t = 0.0
lines, shots = [], []
section_ranges = {}
prev_end = 0.0
for name in ORDER:
    mine = [l for l in script["lines"] if l["section"] == name]
    start = t
    first = True
    cursor = start + LEAD.get(name, 0.12)
    for line in mine:
        dur = lengths[line["id"]] / TEMPO
        if not first:
            cursor = max(cursor - OVERLAP if line["who"] != "host" else cursor + GAP, start)
        cast = script["cast"][line["who"]]
        lines.append({"id": line["id"], "who": line["who"], "name": cast["name"], "color": cast["color"], "portrait": cast["portrait"],
                      "start": round(cursor, 3), "tempo": TEMPO, "dur": round(dur, 3),
                      "text": __import__("re").sub(r"\[[^\]]*\]\s*", "", line["say"]), "file": f"{line['id']}_{line['who']}.wav"})
        cursor += dur
        first = False
    end = cursor + TAIL.get(name, 0.5)
    length = max(end - start, MIN_SHOT * len(SECTIONS[name]))
    if name == "boot":
        length = 9.0
    weights = [w for w, _ in SECTIONS[name]]
    s = start
    for (w, shot) in SECTIONS[name]:
        d = length * w / sum(weights)
        shots.append({"t": round(s, 3), "dur": round(d, 3), **shot})
        s += d
    section_ranges[name] = (round(start, 2), round(start + length, 2))
    t = start + length

# sound effects: the real coin and logo sounds in the boot, a whoosh at every cut, boosts as scripted
boot_press = [s for s in shots if s["kind"] == "boot"][0]
sounds = {
    "coin": round(boot_press["t"] + boot_press["press"] + 0.12, 3),
    "boot_ding": round(boot_press["t"] + boot_press["press"] + 1.1 + 2.4, 3),
    "boot_whoosh": [round(boot_press["t"] + boot_press["press"] + 1.1 + 2.5, 3), round(boot_press["t"] + boot_press["press"] + 1.1 + 3.4, 3)],
    "card_sting": [s for s in shots if s["kind"] == "card"][0]["t"],
}
timeline = {"fps": 30, "total": round(t, 2), "end_card": round(t + 10.0, 2), "logo_end": 0.0,
            "lines": lines, "shots": shots, "sounds": sounds}
(HERE / "timeline_v2.json").write_text(json.dumps(timeline, indent=1), encoding="utf-8")
print("total", timeline["total"], "s;", len(shots), "shots;", len(lines), "lines")
for name, (a, b) in section_ranges.items():
    print(f"  {name:9s} {a:6.2f} to {b:6.2f}")
host = sum(l["dur"] for l in lines if l["who"] == "host")
other = sum(l["dur"] for l in lines if l["who"] != "host")
print(f"speaking time (after speed-up): host {host:.1f} s, others {other:.1f} s, host share {100 * host / (host + other):.0f} %")
