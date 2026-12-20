# Grid Defenders (rough draft)

An on-rails space shooter. You fly for the Grid, Earth's defense squadron, with three wingmen who talk to you
over the radio. This first round has the 16-pilot selector, 4 main menu designs, two missions and a free fly mode.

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
| Tab, Shift+Tab or 1-4 on the main menu | Flip between the 4 menu designs |

## What's in it

- **Main menu**, 4 designs: Command Deck, Arcade Blast, Hangar Bay, Deep Space. Your choice is remembered.
  Pictures of all four: `design/menus/`.
- **Pilot Roster** (from the main menu): all 16 pilots with portrait, personality type, personality, background,
  both voice lines (press 1 and 2 to hear them), and their ship. Star the ones you like; "Copy picks" copies the list.
- **Pick-8 sheet** outside the game: open `design/CHARACTERS.html` in your browser. Tick 8, then "Copy my picks".
- **Mission 1: Lunar Gate.** Moon far side, turrets, rocks, towers, rings, a chased wingman or three, and the Warden.
  Fly through all 5 rings for a "hidden route" note (the real forks come later).
- **Mission 2: Atlantic Wall.** Sunset over the ocean, sea platforms, pylons, and the Tidecrusher. Unlocks after Mission 1.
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
| `data/chatter.json` | The squad radio script: 11 lines for each pilot |
| `assets/` | Portraits, ship pictures, 3D ships, menu backgrounds, 32 voice clips + 176 radio lines, 2 songs, icon |
| `scripts/` | The game code (each screen is built in code; `mission.gd` is the on-rails flying) |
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
