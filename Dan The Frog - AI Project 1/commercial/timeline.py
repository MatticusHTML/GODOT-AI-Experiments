"""The edit: when everything happens in the commercial. Run it to write commercial/timeline.json.

The director (director.gd) films this list, and assemble.py mixes the sound from it, so the
picture and the sound always agree. All times are in seconds. Cuts land on the music's beat:
the track is 120 BPM, with a beat every 0.5 s starting at 0.06 s (the big drop is beat 8).

Each shot is a dictionary. The important keys:
  kind   what to film: "race", "free", "studio", "ui", "citadel", "frames"
  t, dur when it starts and how long it lasts (beats are converted for you, see b())
  cam    where the camera goes (see director.gd, "place_camera", for what each key does)
  tag    a short caption that slides in at the top right
Edit a shot and re-run the director; nothing else needs touching.
"""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
TEMPO = 1.10          # the three acted voices are played this much faster, to tighten their pauses
BEAT = 0.5
OFFSET = 0.06         # the first beat of the music


def b(n: float) -> float:
    """Time of beat number n."""
    return round(OFFSET + BEAT * n, 3)


script = json.loads((HERE / "script.json").read_text(encoding="utf-8"))
words = json.loads((HERE / "words.json").read_text(encoding="utf-8"))
lengths = json.loads((HERE / "timings.json").read_text(encoding="utf-8"))

# ---- When each voice line starts (seconds). Some deliberately overlap, like real banter.
STARTS = {"b1": 4.60, "d1": 8.95, "v1": 16.55, "r1": 21.95, "d2": 27.75, "v2": 36.70,
          "r2": 41.40, "b2": 45.70, "d3": 50.00, "b3": 53.30, "d4": 55.80, "b4": 59.00}

lines = []
for line in script["lines"]:
    cast = script["cast"][line["who"]]
    tempo = 1.0 if cast["eight_bit"] else TEMPO
    text = line["say"]
    for tag in set(__import__("re").findall(r"\[[^\]]*\]", text)):
        text = text.replace(tag, "")
    lines.append({
        "id": line["id"], "who": line["who"], "name": cast["name"], "color": cast["color"],
        "portrait": cast["portrait"], "start": STARTS[line["id"]], "tempo": tempo,
        "dur": round(lengths[line["id"]] / tempo, 3), "text": " ".join(text.split()),
        "file": f"{line['id']}_{line['who']}.wav",
        "words": [[w, round(STARTS[line["id"]] + s / tempo, 2)] for w, s, e in words[line["id"]]],
    })


# ---- The shots ---------------------------------------------------------------------------------------
# Camera offsets are measured from the car: x = to its right, y = up, z = in front of it.
CHASE = {"follow": 0, "off": [0, 2.3, -7.0], "look": [0, 1.0, 4.0], "fov": 72, "lag": 0.06}

shots = []


def shot(start_beat: float, beats: float, **kw) -> None:
    shots.append({"t": b(start_beat), "dur": round(BEAT * beats, 3), **kw})


# World tour while the Boss says "Three worlds. Twenty-four drivers. Nobody has ever beaten me."
shot(10, 2, kind="race", level=0, player="kaeru", at=0.22, speed=52, skill=0.95, trail=2, tag="NEON HARBOR",
     cam={"follow": 0, "off": [[2.5, 1.7, -5.5], [-2.5, 2.2, -8.0]], "look": [0, 1.0, 3.0], "fov": [70, 76], "lag": 0.05})
shot(12, 2, kind="race", level=1, player="kaeru", at=0.28, speed=48, skill=0.95, trail=2, tag="RIBBIT BAYOU",
     cam={"follow": 0, "off": [[1.4, 0.9, 7.5], [-1.4, 1.1, 6.0]], "look": [0, 0.7, 0], "fov": 70, "lag": 0.04})
shot(14, 2, kind="race", level=2, player="kaeru", at=0.33, speed=50, skill=0.95, trail=2, tag="FROGSTAR HIGHWAY",
     cam={"follow": 0, "off": [[8.5, 2.2, -2.5], [7.5, 2.6, 2.0]], "look": [0, 0.8, 2.0], "fov": 66, "lag": 0.04})
shot(16, 2, kind="citadel", clock=[0.20, 0.42], tag="")

# Dan: "Dude! Twenty-four boxy little cars, and every single one has a name plate!"
shot(18, 3, kind="ui", scene="car_select", cars=["kaeru", "yurei", "tora", "hikari", "samurai", "oni", "akuma", "koi"],
     tag="24 DRIVERS", flash=True)
shot(21, 2, kind="studio", car="samurai", spin=0, cam={"off": [[6.5, 1.5, 6.0], [-4.0, 1.2, 7.5]], "look": [0, 0.7, 0], "fov": 40, "orbit": [0, 55]})
shot(23, 2, kind="studio", car="oni", cam={"off": [[-3.5, 0.7, 7.0], [3.5, 0.9, 6.0]], "look": [0, 0.8, 0], "fov": 42})
shot(25, 2, kind="studio", car="tora", plate=True, tag="NAME PLATES",
     cam={"off": [[0.0, 0.85, -6.4], [0.0, 0.78, -5.6]], "look": [0, 0.62, -2.4], "fov": 32})
shot(27, 2, kind="studio", car="hikari", plate=True,
     cam={"off": [[1.2, 0.85, -6.4], [-0.6, 0.78, -5.6]], "look": [0, 0.62, -2.4], "fov": 32})
shot(29, 2, kind="studio", car="kaeru", plate=True,
     cam={"off": [[0.0, 0.9, -6.6], [0.0, 0.74, -5.4]], "look": [0, 0.62, -2.4], "fov": 32})
shot(31, 2, kind="studio", car="kaeru", cam={"off": [[5.5, 1.3, 6.5], [-5.5, 1.5, 6.0]], "look": [0, 0.7, 0], "fov": 40, "orbit": [0, 60]},
     flash=True)

# Vera: "Hit the boost. Light the night. The trail follows you everywhere."
shot(33, 3, kind="race", level=0, player="yurei", neon="a020ff", at=0.01, speed=40, skill=0.96, trail=2, tag="WARP BOOST", boost=[[0, 0.3, 2.9]],
     lineup=[[0, 0.0, 40], [30, -3.0, 40], [44, 3.0, 40], [56, -2.0, 40]],
     cam={"follow": 0, "off": [[0, 1.8, -4.8], [0, 1.6, -4.0]], "look": [0, 0.9, 4.0], "fov": [66, 86], "lag": 0.05})
shot(36, 3, kind="race", level=0, player="yurei", neon="a020ff", at=0.04, speed=58, skill=0.96, trail=2, tag="TRAIL LIGHTS", boost=[[0, 0.0, 3.0]],
     lineup=[[0, 0.0, 58], [34, -3.0, 58], [48, 3.0, 58], [60, 0.0, 58]],
     cam={"follow": 0, "off": [[2.2, 0.45, -4.4], [-2.2, 0.5, -4.4]], "look": [0, 0.5, -1.0], "fov": 62, "lag": 0.02})
shot(39, 3, kind="ui", scene="settings", trail=0, trail_cycle=[0.25, 0.95, 1.65], tag="LIVE PREVIEW")
shot(42, 2, kind="race", level=0, player="yurei", neon="a020ff", at=0.07, speed=56, skill=0.96, trail=2, boost=[[0, 0.0, 1.0]],
     lineup=[[0, 0.0, 56], [34, -3.0, 56], [48, 3.0, 56], [60, 0.0, 56]],
     cam={"follow": 0, "off": [[1.6, 0.9, 8.0], [-1.2, 1.1, 6.8]], "look": [0, 0.7, 0.0], "fov": 62, "lag": 0.03})

# Rocco: "Four cars! One road! ZERO MERCY! Hey Dan, eat my exhaust, buddy!"
shot(44, 3, kind="race", level=0, player="tora", rivals=["kaeru", "oni", "samurai"], at=0.40, speed=52, skill=0.97, trail=2, tag="4-CAR RACES",
     lineup=[[0, -2.8, 52], [-3, 2.8, 52], [-9, -2.8, 51], [-13, 2.8, 51]],
     cam={"follow": 0, "off": [[7.5, 1.1, 0.5], [6.5, 1.3, -2.5]], "look": [-1.5, 0.8, 0.5], "fov": 58, "lag": 0.03})
shot(47, 3, kind="race", level=0, player="tora", rivals=["kaeru", "oni", "samurai"], at=0.47, speed=50, skill=0.97, trail=2, slow=0.45,
     lineup=[[0, -2.4, 50], [1, 2.6, 48], [-7, -2.4, 50], [-12, 2.6, 49]],
     cam={"follow": 0, "off": [[2.5, 2.6, -6.8], [-2.0, 2.4, -6.0]], "look": [0, 0.9, 2.5], "fov": 58, "lag": 0.03, "shake": 0.03})
shot(50, 3, kind="race", level=0, player="kaeru", rivals=["tora", "oni", "samurai"], at=0.12, speed=50, skill=0.97, trail=2, boost=[["tora", 0.0, 3.0]],
     tag="NITRO FLAMES",
     lineup=[[-22, 0.0, 50], [0, 0.0, 50], [-10, -3.0, 50], [-16, 3.0, 50]],
     cam={"follow": "tora", "off": [[1.6, 0.55, -3.5], [-1.2, 0.7, -4.4]], "look": [0, 0.55, -0.5], "fov": 60, "lag": 0.02})
shot(53, 2, kind="race", level=0, player="kaeru", at=0.00, speed=0, skill=0.95, results=True, tag="LIVE RESULTS",
     cam={"follow": 0, "off": [0, 2.3, -7.0], "look": [0, 1.0, 4.0], "fov": 70})

# Dan: "Hey! Ribbit Bayou is MY swamp! Giant mushrooms! Fireflies! And Free Drive has a whole village."
shot(55, 4, kind="race", level=1, player="kaeru", at=0.10, speed=46, skill=0.95, trail=2, tag="RIBBIT BAYOU",
     cam={"follow": 0, "off": [[0, 2.4, -7.5], [3.0, 3.8, -9.5]], "look": [0, 1.0, 4.0], "fov": 72, "lag": 0.06})
shot(59, 3, kind="race", level=1, player="kaeru", at=0.19, speed=46, skill=0.95, trail=2,
     cam={"follow": 0, "off": [[3.2, 0.8, 4.5], [3.0, 1.0, 1.0]], "look": [0, 0.8, 1.0], "fov": 64, "lag": 0.04})
shot(62, 3, kind="race", level=1, player="kaeru", at=0.43, speed=46, skill=0.95, trail=2, tag="GIANT MUSHROOMS",
     cam={"follow": 0, "off": [[0.0, 0.9, 6.5], [0.0, 1.4, 4.0]], "look": [0, 5.0, -3.0], "fov": 76, "lag": 0.04})
shot(65, 3, kind="free", player="kaeru", npcs=16, at="village", tag="FREE DRIVE",
     cam={"follow": 0, "off": [[2.0, 1.4, -6.0], [-2.0, 1.8, -7.5]], "look": [0, 1.0, 4.0], "fov": 72, "lag": 0.05})
shot(68, 3, kind="free", player="kaeru", npcs=16, at="plaza", cam={"orbit_center": [0, 6, 0], "radius": 30, "height": 7, "deg": [190, 280], "fov": 62})
shot(71, 2, kind="free", player="kaeru", npcs=23, at="oval", tag="THE FROG 500",
     cam={"follow": 0, "off": [[0, 70, -90], [30, 55, -60]], "look": [0, 0, 20], "fov": 60, "lag": 0.08}, flash=True)

# Vera: "A rainbow highway. In outer space. Naturally."
shot(73, 4, kind="race", level=2, player="yurei", at=0.08, speed=52, skill=0.95, trail=2, tag="FROGSTAR HIGHWAY",
     cam={"follow": 0, "off": [[0, 2.3, -7.5], [0, 3.0, -9.5]], "look": [0, 1.0, 4.0], "fov": 74, "lag": 0.06})
shot(77, 3, kind="race", level=2, player="yurei", at=0.40, speed=52, skill=0.95, trail=2, boost=[[0, 0.3, 3.0]],
     cam={"follow": 0, "off": [[1.6, 0.8, 6.5], [-1.6, 1.0, 5.2]], "look": [0, 0.7, 0], "fov": [68, 80], "lag": 0.03})
shot(80, 3, kind="race", level=2, player="yurei", at=0.62, speed=52, skill=0.95, trail=2,
     cam={"follow": 0, "off": [[-7.0, 6.0, -10.0], [-9.0, 9.0, -4.0]], "look": [0, 1.0, 5.0], "fov": 62, "lag": 0.05})

# Rocco: "Win all three races and you get a shot at the champ! If you've got the guts!"
shot(83, 5, kind="ui", scene="challenger", appear=1.15, tag="")
shot(88, 2, kind="citadel", clock=[0.62, 0.66], tag="")

# Boss: "Come then. One road. Two cars. The loser gets sauteed."
shot(90, 3, kind="citadel", clock=[0.50, 0.64], tag="THE FINAL BOSS", flash=True)
shot(93, 3, kind="race", boss=True, level=0, player="kaeru", at=0.03, speed=0, skill=0.95, trail=2, fire_boss=True,
     lineup=[[10, -3.6, 0], [10, 3.6, 0]],
     cam={"follow": 1, "off": [[4.2, 1.0, 5.2], [-4.4, 1.6, 6.6]], "look": [0, 0.9, 0], "fov": 52, "lag": 0.03})
shot(96, 4, kind="race", boss=True, level=0, player="kaeru", at=0.15, speed=44, skill=0.95, trail=2,
     cam={"static": [30, 14, 560], "target": 1, "fov": 60}, tag="", throne=True)

# Dan: "Oh no. Oh no no no. BOOST!"
shot(100, 3, kind="race", boss=True, level=0, player="kaeru", at=0.02, speed=48, skill=0.95, trail=2, boss_burn=True,
     lineup=[[26, 0.0, 48], [14, 0.0, 48]],
     cam={"follow": 0, "off": [[1.2, 1.9, -5.8], [0.2, 1.6, -6.4]], "look": [0, 1.0, 5.0], "fov": 70, "lag": 0.04})
shot(103, 3, kind="race", boss=True, level=0, player="kaeru", at=0.03, speed=48, skill=0.95, trail=2, boss_burn=True, boost=[[0, 1.1, 3.0]],
     lineup=[[40, 0.0, 48], [26, 0.0, 48]],
     cam={"follow": 0, "off": [[0, 2.3, -6.5], [0, 2.1, -5.8]], "look": [0, 1.0, 4.0], "fov": [70, 84], "lag": 0.05})

# Boss: "Game over, tadpole."  (slow motion)
shot(106, 5, kind="race", boss=True, level=0, player="kaeru", at=0.04, speed=50, skill=0.95, trail=2, boss_burn=True, slow=0.4,
     lineup=[[30, 0.0, 48], [4, 0.0, 53]],
     cam={"follow": 1, "off": [[2.4, 0.7, 7.0], [-1.0, 0.8, 4.6]], "look": [0, 1.0, 0], "fov": [56, 62], "lag": 0.02})

END_CARD = b(111)   # the end card begins on this beat
TOTAL = round(END_CARD + 6.0, 3)

timeline = {"fps": 30, "total": TOTAL, "end_card": END_CARD, "logo_end": b(10), "lines": lines, "shots": shots,
            "sounds": {
                "logo_sting": 0.35, "hit": [b(8), END_CARD, 53.25],
                "challenger": b(83) + 1.15 + 0.05,
            }}
(HERE / "timeline.json").write_text(json.dumps(timeline, indent=1), encoding="utf-8")
print(f"{len(shots)} shots, {len(lines)} lines, total {TOTAL} s")
for line in lines:
    print(f"  {line['start']:6.2f} - {line['start'] + line['dur']:6.2f}  {line['name']:13} {line['text'][:70]}")
