# Stickman Chess

3D couch co-op chess for two players on one PC. The Shadows vs the Holy Warriors, in an old castle basement. Made in Godot 4.8.

## How to play

Double-click `Play.bat`.

Or open Godot 4.8, click **Import**, pick this folder, and press **F5**.

| Action | Mouse and keyboard | Controller |
| --- | --- | --- |
| Pick a piece, then a square | Left click, or arrows + Enter | D-pad + A |
| Cancel a pick | Click it again, or Backspace | B |
| Undo | U | Y |
| Look around | Right-drag, scroll to zoom | |
| Camera back to current player | C | |
| Pause / menu | Esc | Start |
| Fullscreen | F11 | |

The Shadows (black) always move first.

## Where things live

```
3D-Stickman-Chess/
  project.godot            Godot's project file
  Play.bat                 Double-click to play
  scenes/main.tscn         The one scene. Almost everything is built by the scripts
  scripts/
    chess/chess_rules.gd   The rules of chess. No graphics in here
    pieces/stickman.gd     What every stickman looks like and how they move
    world/castle.gd        The basement: walls, torches, banners, fog
    world/board.gd         The board and the glowing squares
    game/main.gd           Turns, clicks, captures, undo, game over
    game/camera_rig.gd     The camera
    game/audio.gd          Music and sound effects
    game/victory_line.gd   What the game says when someone wins
    ui/ui.gd               Menus and on-screen text
  assets/
    audio/                 Music, ambience and sounds (made with ElevenLabs)
    textures/              Stone, marble, banners, window (made with OpenAI images)
  tests/test_rules.gd      Automatic checks that the chess rules are correct
```

## Easy things to tweak

- Who moves first: `START_FEN` in `scripts/chess/chess_rules.gd` (the `b` means black).
- Team colors: `team_materials` in `scripts/pieces/stickman.gd`.
- How high the camera sits: `GAME_PITCH` in `scripts/game/camera_rig.gd`.
- Swap any sound: replace the .mp3 in `assets/audio/` with another one of the same name.

No API keys are stored in this project. The game does not go online.
