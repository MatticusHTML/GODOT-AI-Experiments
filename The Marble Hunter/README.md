# The Marble Hunter

A scary 3D game made in Godot 4.8. You are a glass marble in Hollow Pines, a quiet little town at night. The children
have woken up hungry, they are as tall as a house, and they want marbles. Stay alive as long as you can.

## How to play

**Easiest:** double-click `Play.bat`. The first time takes about a minute, because Godot prepares the new art.

**Or from the editor:** open Godot 4.8, click *Import*, pick the `project.godot` in this folder, then press **F5**.

1. Press **Play** and choose one of eight marbles. They all play the same, but each one looks different and leaves its own trail.
2. The magic picks three other marbles to run with you.
3. One baby is awake at the start. Another one wakes up **every minute** until there are three. The order is different every match.

**Beta Map** in the main menu is the original neighborhood from the first version.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Roll | W A S D | Left stick |
| Look around | Mouse, or the arrow keys | Right stick |
| Short sprint (recharges in about 2.5 seconds) | Shift | X or right trigger |
| Jump | Space | A |
| Pause | Esc | |
| Restart | R | |

## What the babies do

Red marks on the ground show where something is about to land. Only a **grab or a pounce that lands on you** ends the
run. Everything else throws you around and makes you dizzy for a second.

| Attack | What to do |
|---|---|
| Grab: one hand up, then down | Change direction, or sprint |
| Pounce: crouches, then jumps on you | Get out of the red circle |
| Pound: both fists, a ring runs over the ground | Jump over the ring |
| Arm sweep | Jump over the arm |
| Toy block: throws a giant block | Get out of the circle |
| Crawl charge: a long red lane | Leave the lane sideways |

## Options

The opening scream can be **full, half or off**. There are sliders for all sound, music, effects and mouse speed, three
graphics levels, and full screen.

## Where things live

| Folder | What's in it |
|---|---|
| `scenes/` | The menu and the match (both are tiny, the work is done in scripts) |
| `scripts/` | All the game code, commented |
| `shaders/` | Marble glass, ground, windows, sky, trails and so on |
| `assets/babies`, `assets/marbles`, `assets/town`, `assets/ui`, `assets/audio` | The art and the sound |
| `tests/` | Command line checks (see below) |
| `tools/` | Scripts that made the sounds, the town plan and the import settings. The game never runs them |

Main scripts: `game.gd` (the match), `baby.gd` (what a baby does), `baby_rig.gd` (how it moves), `marble.gd` (you and the
other marbles), `marble_kinds.gd` (the eight marbles), `town.gd` and `breakable.gd` (the new map and how it breaks),
`world_builder.gd` and `chunk.gd` (the Beta Map), `menu.gd` (intro, menu, marble select), `sound.gd` (all loudness levels).

## Easy things to tweak

- **Easier or harder babies:** the constants at the top of `scripts/baby.gd`.
- **Your speed, sprint and jump:** the constants at the top of `scripts/marble.gd`.
- **Time between babies:** `BABY_EVERY` in `scripts/game.gd`.
- **Loudness of any sound:** the `MIX` table at the top of `scripts/sound.gd`.

## Checks from the command line

```
Godot --headless --fixed-fps 60 --path . -s tests/smoke_test.gd -- still town
Godot --headless --fixed-fps 60 --path . -s tests/smoke_test.gd -- bot beta 7
Godot --headless --fixed-fps 60 --path . -s tests/smoke_test.gd -- long town
Godot --path . -s tests/speed.gd
py tools/measure_match.py path\to\Godot_console.exe
```

## Remaking things (optional)

- After changing a sound file: `py tools/measure_audio.py`. After adding pictures: `py tools/import_settings.py`.
- After changing a town model: `Godot --headless --path . -s tools/bake_shapes.gd`.
- After changing the town plan: `py tools/build_town.py`.
- `tools/gen_audio.py` makes sounds with ElevenLabs. It reads its key at run time from an environment variable or from a key
  folder outside this project. No keys are stored here. It skips files that already exist. **Running it spends credits.**
