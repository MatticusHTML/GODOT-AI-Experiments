# NEXT STEPS (written 2026-12-18)

This folder has a `.gdignore`, so Godot ignores it and it never ships in the game.

## Where things stand

**Playable now, and what was verified**
- Launchers (all in this folder): `Play.bat`, `Try Final Boss.bat`, `Try Final Boss as Dan.bat`, `Try Boost Effects.bat`. Each was checked to land on the right screen on the new code.
- Built and tested (scratch copies, never the real save folder): Final Boss stun (1 s, once per race, 30 to 70 % through, safe stretch only) with 5 taunts (+2 for Dan), "BOSS BOOST" text removed, rivals get 2/3 of the player's boost tank, the Boss gets the full tank, rival "form" +-4 % and 9 personalities, small AI slips, boost sound that comes from the car that boosts (rival volume lowered, at most 2 at once, master limiter), Mika's new portrait.
- Checks that passed with 0 failures: flow 39, features 61, input 10, polish 72, results 23, boss 78, themes 26, camera 4, shortcut 2/2, stun 41, boost AI 33, boost audio 31. race_test finished all 3 races. The headless boot of the real project is clean.
- A rendered picture of the stun was looked at (red edges, STUNNED, Boss picture top-right).

**Not verified**
- Boost volumes were measured, never listened to. Retune `RIVAL_VOLUME_DB` (scripts/boost_audio.gd line 18, now -12; lower = quieter), `PLAYER_VOLUME_DB` line 17, `BOSS_VOLUME_DB` line 19.
- Races 1 to 3 were tuned by bots only. No person has felt them yet.
- The stun sound and taunt voice were not heard in a real window.
- `soak_test` (long soak) was stopped before it finished.

## The numbers (for tweaking)
- `scripts/track_defs.gd`: line 91 `RIVAL_BOOST_SHARE` 0.667; line 93 `BOSS_BOOST_SHARE` 1.0; lines 95 to 101 stun (1.0 s, earliest 0.30, latest 0.70, never after 0.85); line 114 Boss pace 0.97 (was 0.985); lines 18/41/64 rival base pace 0.84 / 0.885 / 0.925.
- `scripts/car.gd` lines 11 to 14: boost +22 % top speed, accel 16, drain 0.38/s (full tank ~2.6 s), refill 0.07/s (~14 s).
- `scripts/driver_traits.gd`: line 15 form limit 4 %, line 20 pace limit 5 %, lines 35 to 51 personalities (Boss and bot at 49/51), line 54 who has which.
- `scripts/boost_audio.gd` lines 17 to 29: all volume, distance, cooldown and "max 2 at once" numbers.
- Boss with a very good bot (0.99): Dan +1.07 s (wins 29/30), Kaz -0.31 s (10/30), Moose -3.78 s. Boost time about 15 s per race in about 17 short bursts.
- Race 1 to 3 before vs after (30 races per row, same bot): rivals got somewhat harder. Examples: race 1 Moose win rate at bot 0.90/0.95/0.99 went 17/87/100 % to 17/77/97 %; race 2 Moose 0/63/100 % to 0/73/87 %; race 3 Moose at 0.99 went 33 % to 0 %, Dan at 0.90 17 % to 10 %. Full tables: `tests/results/before_track_*.json` and `after1_track_*.json`.
- Isolating the rivals' change only (race 1, new code but old-style rivals, `rivals=old` in `tests/balance_sim.gd`; `tests/results/oldrivals_track_0.json`): margin to the best rival shrinks about 1.2 to 1.8 s; Moose 63/100/100 % becomes 17/77/97 %. Races 2 and 3 of this comparison were NOT finished.

## Still to do

1. **Rename to NEON RACERS** (project name and menu title). Everything is already built and tested in a copy: see `notes/neon_racers_intro_wip/`. Places: `project.godot` `config/name`, `export_presets.cfg` lines 34 to 36 (company, product, description; keep `export_path` as is), `README.md` title, the menu logo (see below). The next release package is to be called "Neon Racers" (question for Matticus still open: exact exe and zip name). Do NOT rename or rebuild until he says "package it".
   - Keep the save folder: the work-in-progress `project.godot` sets `config/use_custom_user_dir=true` and `custom_user_dir_name="The Neon Frog Racer"`, so renaming does not lose anyone's settings.
2. **INSERT COIN start-up sequence and splash.** The spec Matticus approved:
   - The very first screen when the app launches is a themed INSERT COIN arcade screen (blinking neon sign, coin slot glow, CREDIT 00, grid and stars, CRT look). No "press any key" text.
   - Any key, controller button or click plays a locally synthesised coin sound (no paid generation) and CREDIT 01 appears.
   - Then the animated neon NEON RACERS logo splash. It can be skipped by click, key or button, but nothing on screen says so (it ignores input for the first 0.3 s).
   - Then the main menu. The sequence only plays at app launch, never when returning to the menu from a race.
   - A `--skip-intro` flag skips it. The three Try-*.bat launchers and the tests use it (the code also skips it for `--victory` and `--boost-lab`).
   - **State:** the code runs and its checks pass (16 PASS in `intro_test.gd`, `--skip-intro` works), saved in `notes/neon_racers_intro_wip/`. **Known bug to fix first:** in the first rendered pictures (`pictures/1_insert_coin.png`, `5_splash_all_lit.png`) the letters on the boot screen come out as solid blocks, while the same logo on the main menu (`8_main_menu.png`) looks right. Not yet diagnosed. Suspects: the pixel font texture not ready on the very first frames, or drawing text from the boot scene's own `_draw`. The picture of the main menu logo (neon sign, frog eyes, bar) looks good.
   - **Careful:** the banter work changed `game.gd`, `main_menu.gd`, `settings.gd`, `project.godot` and others after those copies were made, so MERGE the intro's few edits by hand; do not copy `changed_files/` over the live files.
   - To apply: compare `changed_files/` against the live files first (they were copied from the live project on 2026-12-17 and may be out of date), copy in `new_files/`, add `--skip-intro` to the three Try-*.bat launchers, run one `--import` pass (see rule 6), run the tests with `--skip-intro`.
   - Still to do for the logo: export a transparent PNG to `assets/ui/` and to `Commercial\logo\NEON_RACERS_logo.png` (needs the block bug fixed and a rendered window).
   - Menu music choice: silence on INSERT COIN and splash (own sounds only), the menu music fades in over 1.5 s when the menu appears.
3. **Finish the races 1 to 3 old-vs-new comparison** (races 2 and 3). Command: `tests/run_tests.sh sync`, then the balance simulator with `rivals=old` (see top of `tests/balance_sim.gd`). About 6 minutes per race with three processes at low priority.
4. **ElevenLabs connector discount test (after a top-up).** About 80 credits are left (resets 2027-01-15). The first short line after a top-up goes through the connector (`creative_generate_speech`); compare the credit change (read the balance with `account_get_usage`, and re-read a few minutes later because charges post late) against the API's about 0.40 credits per character. Rules and cost log: `banter/COST_NOTES.md`.
5. **Optional: re-render the commercial** to show Mika's new portrait. She appears only as a small tile in the car-select roster strip, about 9.1 to 10.6 s.
6. **Housekeeping**
   - The zip in `Builds\` is the OLD v1: no stun, no boss changes, no boost changes, no banter data. Nothing has been rebuilt or uploaded.
   - ~~Banter not in the game~~ DONE 2026-12-18: see "Banter and bracket" below.
   - `.gitignore` decision: `Commercial\` (174 MB) and `banter\` (162 MB) are untracked and not ignored. Nothing was committed or pushed.
   - **New script class names need one import pass before Play.bat works** (`Godot_v4.8-stable_win64_console.exe --headless --path . --import`). This has been done for the current classes; do it again after adding any new `class_name`.
   - Rules still in force: no AI/tool names anywhere player-visible; no API keys in files; keep `tools/ tests/ design_review/ commercial/ banter/ notes/` out of exports (all have `.gdignore`).

## Banter and bracket (added 2026-12-18)

**Built and live in the project:** driver voices in races 1 to 3 and the Boss race (2,065 clips, `assets/audio/banter/`, table `assets/data/banter.json`), the corner picture box, Settings rows DRIVER BANTER (on/off, the Boss ignores it) and BANTER volume, a radio bus for drivers and a clean bus for the Boss, a 3 dB slow music dip, `Try Banter.bat`, and the campaign bracket (races 1, 2, 3 each get their own 3 rivals, nine different drivers, fixed on retry, re-rolled when a new campaign starts at car select).
- **Files:** `scripts/banter.gd` (the director, autoload "Banter": all spacing and loudness numbers at the top, lines 15 to 45), `scripts/banter_watcher.gd` (watches the race: what each of the 31 kinds of line is used for is listed at its top; numbers lines 28 to 60), `scripts/banter_data.gd` (table and picking), `scripts/comm_box.gd`, `scripts/game.gd` lines 50 to 120 (bracket), `build/ship_banter.py` and `check_shipped_audio.py` in `banter/build/` (re-make the shipped clips; safe to re-run).
- **Not done / options:** Free Drive has no banter (option: NPC cruisers could speak when you pass them). No "halfway" lines exist in the data. A nearby driver's reaction to a crash was not built (needs third-person lines). The pre-race screen does not show the three rivals' portraits (there is no pre-race screen; the countdown goes straight from the car pick).
- **Not verified:** nobody has HEARD it. Levels are set by measurement: `BUS_GAIN_DB` (banter.gd line 15), the Settings slider default 0.8, music dip `MUSIC_DUCK_DB`. Normal races average about 7 lines because the 8 s quiet time caps a race at roughly 8; lower `GLOBAL_GAP` (line 27) if he wants more chatter.
- **If something breaks:** every replaced file was copied first to `notes/pre_banter_backup/` (copy it back to undo). Removing the `Banter=` line from `project.godot` alone is NOT enough: the race calls it.
- **Size:** the package grows from about 20 MB to 65 MB (exe about 115 MB -> about 160 MB). Nothing was rebuilt.
