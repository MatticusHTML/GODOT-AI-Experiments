# tests  (not part of the game build)

Scripted checks for the game. This folder has a `.gdignore` (Godot does not import it) and `tests/*` is in the export's
exclude list, so none of it ships.

Run one headless on a COPY of the project (never your real save): see `run_tests.sh`.
- `balance_sim.gd`  many seeded bot races: win rate, finishing position, boss margin.
- `banter_test.gd`  driver voices: data, radio buses, simulated seeded races (spacing, limits, Off switch, Boss, pair lines, stun priority, settings), one race log.
- `bracket_test.gd`  the campaign bracket: 200 seeded campaigns (no repeats, player never a rival, fair spread, retry keeps rivals).
- `banter_look.gd`  real pictures of the corner box (needs a window; set PICTURES to a folder).
- `launch_test.gd`  where each launcher's flags land (`-- --victory`, `-- --boost-lab`, `-- --banter --driver=dan`, `-- --banter --boss`).
- `garage_test.gd`  the Garage: unlock rules, saves, per-car memory, tier only for the player, locked items, the screen (`-- --unlock-all` tests the flag).
- `garage_look.gd`  real pictures of every Garage tab, car select and a customised race (needs a window).
- `tire_sim.gd`  bot lap times for each tyre compound (the trade-off should be about even). `balance_sim.gd` takes `tier=1` for the engine upgrade.
- `stun_rate.gd`  how often both Boss stuns happen over 20 seeded races.
- `intro_test.gd`  the start-up sequence (INSERT COIN -> coin -> splash -> menu). Run with `--rendering-driver d3d12` and a window to also save pictures (PICTURES folder); `-- --skip-intro` checks the skip flag.
- `export_logo.gd`  saves the transparent logo to assets/ui/ (needs a window). Then undo the premultiplied colours (see notes/NEXT_STEPS.md).
- NOTE for off-screen renders on this PC: use `--rendering-driver d3d12`. Vulkan crashes at startup (screen-capture programs hook it).
- NOTE: scratch copies of the project must NOT share the real save folder (`custom_user_dir_name` in project.godot): the checks delete settings.cfg.
