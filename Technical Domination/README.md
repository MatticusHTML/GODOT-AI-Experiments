# Technical Domination (placeholder name)

A squad tactics game: Rainbow Six Siege walls, XCOM style control, but live, slow or paused.
You lead five operators. An AI commander leads the other five.
First demo, 2026-12-26. One house, 5v5, attack or defend.

## How to play it

**Quick way (Windows):** double click `Play.bat`. It looks for Godot 4.8 in the usual folders. The first start takes a minute.

**From the editor:**

1. Open Godot 4.8, click **Import** and pick `project.godot` in this folder. The first time takes a minute.
2. Press **F5**.
3. Pick ATTACK, DEFEND, or WATCH (AI against AI), and Easy / Normal / Hard.

**Attack:** hack the server in the blue room, or take out the whole red team.
**Defend:** you get one minute to put up steel, board up windows and lay mines. Then hold for three minutes.

| Key | What it does |
|---|---|
| Left click / drag a box | Pick operators (1 to 5 also works, 0 = everybody, 6 = drone) |
| Right click | Walk there. Hold and drag to choose where to look. Double click runs |
| Shift + any order | Add it to the end of the plan |
| H | This operator waits here until you say GO |
| G | GO! Everybody waiting moves, charges blow (in the prep minute: start now) |
| Q | Gadget: flash, thermite, mine, heal |
| E | Breach charge (attack) or put up steel (defend) |
| F | Board up a door or window (defend) |
| X | Forget the plan |
| Space | Pause / live |
| Tab | Slow motion / live |
| C | Turn "slow down when we see somebody" on or off |
| W A S D, mouse wheel, middle drag | Camera |
| F1 | Read what the enemy commander is thinking |

## Walls

- **Brick:** nothing gets through.
- **Soft wall:** any charge opens it.
- **Steel (yellow and black stripes):** only thermite gets through. Husk and Brick carry it.
- **Boards** on doors and windows: people smash them, which takes time and makes noise.

## Where things are

| File | What it is |
|---|---|
| `scripts/game_data.gd` | **Start here.** Every number: health, speed, guns, times |
| `scripts/house_map.gd` | The house, drawn with letters. Change a letter, get a new house |
| `scripts/wall_section.gd` | One piece of wall and what can happen to it |
| `scripts/house.gd` | Builds the house and finds paths through it |
| `scripts/operator.gd` | One soldier: seeing, shooting, walking, following a plan |
| `scripts/operator_look.gd` | The soldier's model and animations |
| `scripts/battle.gd` | The referee: bullets, explosions, who wins |
| `scripts/commander.gd` | What both AI commanders share: what they saw and heard |
| `scripts/attack_commander.gd`, `defend_commander.gd` | The AI's plans |
| `scripts/player_control.gd` | Your mouse and keys |
| `scripts/hud.gd`, `main.gd` | Screen info and menu |
| `scripts/fog.gd` | The dark parts nobody on your team can see |
| `tools/ai_test.gd` | Runs AI against AI rounds without a picture, for balance |
| `tools/film.gd` | Plays the game by moving the mouse, for videos |

## About the AI commander

It is normal game code, not a chatbot. It does not cheat: it only knows what its own people saw or heard.
It scores the ways into the house and picks one. It also remembers which side you like to come from
(saved in `user://habits.json`), so it slowly learns your habits.

The game is capped at 60 frames per second to go easy on the graphics card.
Credits for the art and sounds are in `CREDITS.md`.
