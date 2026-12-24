# Grid Defenders (rough draft)

An on-rails space shooter. You fly for the Grid, Earth's defense squadron, with three wingmen who talk to you
over the radio. This first round has the 16-pilot selector, a main menu, two missions and a free fly mode.

## Play

Double-click **`Play.bat`**. (It uses Godot 4.8 from `Desktop\Matthew HQ\GODOT\4.8`. If Godot moves, open `Play.bat` in
Notepad and fix the path on line 3. You can also open the project in Godot and press F5.)

| Key | What it does |
|---|---|
| WASD or arrows (or left stick) | Steer |
| Space or J (pad A) | Fire |
| Shift or K (pad RB) | Boost |
| Ctrl or L (pad LB) | Brake |
| Q / E | Barrel roll (bats enemy shots away) |
| Esc or P (pad Start) | Pause |

## What's in it

- **Main menu**: Command Deck, the winner of 4 designs. The other three (Arcade Blast, Hangar Bay, Deep Space) are no
  longer in the game, but their code and art are kept. Pictures of all four: `design/menus/`.
- **Pilot Roster** (from the main menu): all 16 pilots with portrait, personality type, personality, background,
  both voice lines (press 1 and 2 to hear them), and their ship. Star the ones you like; "Copy picks" copies the list.
- **Pick-8 sheet** outside the game: open `design/CHARACTERS.html` in your browser. Tick 8, then "Copy my picks".
- **Mission 1: Earthfall.** Starts high up on the **Grid Defenders tower**: a guarded headquarters over the city, where
  the four ships sit in clamps on top of pillars 90 m above the street and dive off the edge. Then you fight the
  **Vhorr Brood** (living alien ships) along a city avenue, over suburbs, farmland and a river, and into a second city:
  swarms, dive-bombing dragonflies, acid spitters, a Broodmaw carrier that hatches more of them, crawling ground
  beasts, spore towers, bone spires to dodge, and their flying queen, the **Hive Tyrant** (shoot its 4 glowing sacs).
- **Mission 2: Reclaim the Moon.** Takeoff from the deck of the carrier Bastion, high over the
  craters, then take the Moon back from the
  **Null Concord** (black glass machines with red eyes): cube swarms, snipers, a Monolith carrier, hover tanks,
  tripod walkers, laser gates you fly through, and **the Arbiter** (shoot its 4 red cores). Unlocks after Mission 1.
- **Buildings break (both missions):** shoot a building, crash into one or drop an enemy on one and it loses chunks; when
  a floor has too little left to stand on, everything above it comes down. Flying into a building costs shield.
  The aliens wreck buildings too. How tough they are: `chunk_hp` in `scripts/wreck.gd`.
- **The new Earth and Moon:** `scripts/earth_city.gd` and `scripts/moon_scenery.gd` place everything on terrain maps in
  `assets/land/`. The buildings are in `assets/city/` and `assets/moon/`, the tower and the carrier in `assets/hq/`. All of
  it is built by the scripts in `tools/level_overhaul/`. They need a decent graphics card (70 to 190 frames a second at
  1080p on an RTX 3060 Ti). To fly the older, lighter levels, start the game with `-- --old-land`.
- **Enemy radio:** both factions break into your squad channel and taunt you. Grid Control talks you through launch,
  the ground war and the boss. Your squad talks back (and trash-talks the enemy).
- **Overhaul Report.bat:** the big overhaul on one page: all 16 ships and 32 enemy units with their baked paint,
  Earth's new scenery, the 16 weapons, three lore ideas for every pilot, and the self-review.
- **Old Earth scenery (only with `--old-land`):** the squad flies down a valley with hills, lakes, farms, towns, a city and a highway
  with traffic (`scripts/earth_scenery.gd`). The 57 Earth models are in `assets/earth3d/` (built by
  `tools/blender/earth_props.py`, pictures in `design/earth/`).
- **Weapons:** every pilot's ship fires its own weapon, with its own shape, color, movement, sound and hit effect
  (`scripts/weapons.gd`). Zuzu, Byte and Redline have the reworked glowing blasters (`scripts/shot_fx.gd`). The weapon's name and description show on Squad Select. Wingmen fire a smaller volley.
- **Painted ships and enemies:** every model has baked textures (`tools/blender/paint_ships.py`; the unpainted
  sources are in `tools/blender/ship_sources/` and `tools/blender/unit_sources/`).
- **Remade Hive Tyrant and Zuzu's fishbowl ship:** rebuilt with far more polygons and an idle loop (wings, legs,
  tentacles, Zuzu the goldfish swimming in the bowl and watching what goes on). Two versions were made: A painted in Blender only, B painted with OpenAI
  images. **B won and is the one in the game** (picked 2026-12-21). `A-B Compare.bat` shows before / A / B side by side;
  `Play (A version).bat` and `Play (old models).bat` in `Alternate Plays/` play the game with the others (the old ones are kept as `*_OLD.glb`).
  Page: `design/ab_test/index.html` (Blender scripts in `tools/blender/ab_test/`).
- **Poly Haven ship textures and true sizes:** the eight main ships (Redline, Byte, Zuzu, Typo and the Sterling family) and the Wasp
  drones have real sheet metal, leather and rubber detail under their paint (`tools/blender/polyhaven/`, list in `assets/ships3d/POLY_HAVEN.md`).
  The ships from before are kept as `*_PLAIN.glb`: `Alternate Plays/Play (plain ships).bat`. `scripts/ship_size.gd` holds how big every
  ship really is so its pilot fits inside; missions still use the old sizes. Pilots marked `"status": "maybe"` in
  `data/characters.json` are not on the main roster yet and get a small MAYBE tag, but they can still be played.
- **Mission 1 Earth look test:** the same Earth with more polygons (rounded buildings and cars, leafy tree crowns, boulders,
  a 6x denser terrain) in three textured versions: A made in Blender only, B with OpenAI images, C with Pat's Stratum
  512x pack. `Play (Earth A).bat`, `(Earth B)`, `(Earth C)` in `Alternate Plays/` fly Mission 1 with each; `Play.bat` has the new city instead. The
  Stratum pack can't be shared, so version C only works on the PC that has `assets_local/` (it is never committed).
  Code: `scripts/earth_style.gd`, `earth_terrain.gdshader`, `earth_road.gdshader`; Blender: `tools/blender/earth_test/`.
- **Lore ideas** (not in the game yet): `design/lore/LORE_IDEAS.md`.
- **Enemy Roster.bat:** a page with every enemy unit (32 in all) and a play button for every enemy radio line.
- **Alien faction propositions.bat:** the four factions that were proposed (the Brood and the Null won).
- **Free Fly Practice.** Fly anywhere above the Moon, shoot targets that come back, follow the gold ring around the loop.
- **Squad Select** (before Missions 1 and 2): pick the pilot you fly (LEAD) and 3 wingmen from all 16. The focused
  pilot's 3D ship turns on a pad with its stats (armor, speed, handling, firepower). Enter or click a portrait to fill the
  highlighted slot, click a slot or press 1-4 to choose which slot to fill, R for random wingmen. Your squad is remembered.
- **Ships:** all 16 pilots fly their own Blender-made ship (`assets/ships3d/`), with engine flames that flicker and
  stretch when you boost. Stats matter: armor sets your shield (and a wingman's health), handling your steering,
  firepower your fire rate, speed how long boost and brake last.
- **HUD:** top-left is you (portrait, shield, boost, kills, hits, accuracy, rings). Top-right is your squad: portrait,
  health, and OK / TAIL! / RTB. A little mic mark shows who is talking.
- **Squad radio:** when someone talks, a radio box opens at the bottom-left: square portrait with a light static
  effect, callsign in a mono font under it, subtitles beside it, and their voice. Every pilot has 12 voiced radio
  lines (192 in all): checking in, enemies ahead, a kill, "someone's on my tail", "hurry", thanks for the save,
  praise for your streak, "Lead, your shield is low", going home, the boss, the win, and "Lead is down" if you get shot down. You are always "Lead".
- **Wingmen in trouble:** when a wingman yells that someone is on their tail, look for the red circle marked
  "ON <callsign>" and shoot it. If a wingman takes too much damage they go home (RTB).

## Folders

| Folder | What's there |
|---|---|
| `data/characters.json` | The 16 pilots: everything about them in one file |
| `data/chatter.json` | The radio script: 17 lines for each pilot, plus Grid Control, the Hive and the Arbiter |
| `assets/` | Portraits, ship pictures, 3D ships (`ships3d/`) and enemies (`enemies3d/`), menu backgrounds, 32 voice clips + 300 radio lines, 2 songs, icon |
| `scripts/` | The game code (each screen is built in code; `mission.gd` is the on-rails flying, `units.gd` the enemies, `intro.gd` the takeoff) |
| `design/` | Pick-8 sheet, menu pictures, screenshots, Suno prompts, Claude prompts, cost notes |
| `tools/` | Scripts that made the art and cleaned the audio, rebuild the pick-8 sheet, and record the radio lines (`make_chatter.py`) |
| `tests/` | Checks that play the whole game by themselves (see below) |

## Checks

From Git Bash in this folder:

```
tests/run_tests.sh sync    # copy the project to a scratch folder (your save is never touched)
tests/run_tests.sh flow    # plays both missions and free fly by itself, prints PASS/FAIL
PICTURES=some/folder tests/run_tests.sh look   # takes screenshots in a window off screen
```
