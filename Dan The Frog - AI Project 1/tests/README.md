# tests  (not part of the game build)

Scripted checks for the game. This folder has a `.gdignore` (Godot does not import it) and `tests/*` is in the export's
exclude list, so none of it ships.

Run one headless on a COPY of the project (never your real save): see `run_tests.sh`.
- `balance_sim.gd`  many seeded bot races: win rate, finishing position, boss margin.
- `banter_test.gd`  driver voices: data, radio buses, simulated seeded races (spacing, limits, Off switch, Boss, pair lines, stun priority, settings), one race log.
- `bracket_test.gd`  the campaign bracket: 200 seeded campaigns (no repeats, player never a rival, fair spread, retry keeps rivals).
- `banter_look.gd`  real pictures of the corner box (needs a window; set PICTURES to a folder).
- `launch_test.gd`  where each launcher's flags land (`-- --victory`, `-- --boost-lab`, `-- --banter --driver=dan`, `-- --banter --boss`).
