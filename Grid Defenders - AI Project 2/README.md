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
- **Squad:** for now you fly as Riptide (Juno) with Anchor (Ines), Byte (Pixel) and Boulder (Ozzo). When a wingman
  yells for help, look for the red circle and shoot what is chasing them. If a wingman takes too much damage they go home.

## Folders

| Folder | What's there |
|---|---|
| `data/characters.json` | The 16 pilots: everything about them in one file |
| `assets/` | Portraits, ship pictures, menu backgrounds, 32 voice clips, 2 songs, icon |
| `scripts/` | The game code (each screen is built in code; `mission.gd` is the on-rails flying) |
| `design/` | Pick-8 sheet, menu pictures, screenshots, Suno prompts, Claude prompts, cost notes |
| `tools/` | Scripts that made the art and cleaned the audio, and rebuild the pick-8 sheet |
| `tests/` | Checks that play the whole game by themselves (see below) |

## Checks

From Git Bash in this folder:

```
tests/run_tests.sh sync    # copy the project to a scratch folder (your save is never touched)
tests/run_tests.sh flow    # plays both missions and free fly by itself, prints PASS/FAIL
PICTURES=some/folder tests/run_tests.sh look   # takes screenshots in a window off screen
```
