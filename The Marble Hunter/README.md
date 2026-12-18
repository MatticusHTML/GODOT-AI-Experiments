# The Marble Hunter

A small, scary 3D game made in Godot 4.8. You are a glass marble. A giant toddler with no eyes
is hunting through a quiet neighborhood at night, and it smashes everything in its way.
Stay alive as long as you can. Three other marbles are running too.

## How to play

**Easiest:** double-click `Play.bat`.

**Or from the editor:** open Godot 4.8, click *Import*, pick the `project.godot` in this folder, then press **F5**.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Roll | W A S D | Left stick |
| Look around | Mouse, or the arrow keys | Right stick |
| Dash (every few seconds) | Space or Shift | A |
| Pause | Esc | |
| Restart | R | |

## Tips

- It cannot see, but it follows the nearest marble. Other marbles can buy you time.
- When it rears back its hand, you have a moment. Change direction, do not run straight.
- Its footsteps break fences, trees, cars and houses. Rubble can block you too.
- It gets a little faster the longer you survive.

## Where things live

| Folder | What's in it |
|---|---|
| `scenes/` | The title screen and the game scene (both are tiny, the work is done in scripts) |
| `scripts/` | All the game code, commented |
| `assets/audio/` | Sound effects and loops (MP3) |
| `tests/` | Command line checks (see below) |
| `tools/` | The script that made the sounds. The game never runs it |

Main scripts: `monster.gd` (the toddler), `marble.gd` (you and the runaways), `world_builder.gd`
(houses, props, ground), `game.gd` (smashing, shards, score), `chunk.gd` (one breakable piece).

## Easy things to tweak

- **Easier or harder monster:** the constants at the top of `scripts/monster.gd`
  (`START_SPEED`, `MAX_SPEED`, `TURN_RATE`, `WINDUP_TIME`, `CATCH_RADIUS`).
- **Your speed and dash:** the constants at the top of `scripts/marble.gd`.
- **More or fewer houses:** the `houses` list in `scripts/world_builder.gd`.

## Checks from the command line

```
Godot --headless --fixed-fps 120 --path . -s tests/smoke_test.gd -- still
Godot --headless --fixed-fps 120 --path . -s tests/smoke_test.gd -- bot
Godot --fixed-fps 60 --path . -s tests/screenshots.gd
```

## Remaking the sounds (optional)

`tools/gen_audio.py` reads its key at run time from an environment variable or from a key folder
outside this project. No keys are stored here. It skips files that already exist.
**Running it spends credits.**

```
python tools/gen_audio.py --only crunch
python tools/gen_audio.py
```
