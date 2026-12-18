# The Neon Frog Racer

A retro neon night racing game made in Godot 4.8. 24 drivers, 3 races, one frog.

## How to play

**Easiest:** double-click `Play.bat`.

**Or from the editor:** open Godot 4.8, click *Import*, pick the `project.godot` in this folder, then press **F5**.

Pick a car, press **Start Engine**, and be first across the finish line. Win all three races to beat the game. If you lose a race you can retry it.

Or pick **Free Drive** on the menu: no timer, just a village, a big oval and other drivers cruising around. How many drivers, and the **Trail Lights**, are in Settings.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Accelerate | W or Up arrow | Right trigger |
| Brake / reverse | S or Down arrow | Left trigger |
| Steer | A D or Left Right arrows | Left stick |
| Boost | Space or Shift | A |
| Put the car back on track | R | Y |
| Pause | Esc | Start |

## Where things live

| Folder | What's in it |
|---|---|
| `scenes/` | One small scene per screen: menu, car select, race, settings, win screen |
| `scripts/` | All the game code, commented |
| `assets/data/cars.json` | Every car and driver: name, colors, stats. Edit it to rebalance a car |
| `assets/portraits/` | Driver pictures |
| `assets/audio/` | Music and sound effects |
| `assets/shaders/` | Road, neon grid, city windows, CRT filter |
| `tools/` | Development scripts, see `tools/README.md`. Not part of the game |

## Easy things to tweak

- **Redesign a track:** `scripts/track_defs.gd`. Each track is a list of straights and turns.
- **Make the rivals easier or harder:** change `rival_skill` for a track in the same file (higher = faster).
- **Change a car's stats or colors:** `assets/data/cars.json`.
