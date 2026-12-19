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
- `scripts/track_defs.gd`: line 91 `RIVAL_BOOST_SHARE` 0.667; line 93 `BOSS_BOOST_SHARE` 1.0; `STUNS_PER_RACE` 2 and the stun windows/gap (see the comments in `track_defs.gd`); line 114 Boss pace 0.97 (was 0.985); lines 18/41/64 rival base pace 0.84 / 0.885 / 0.925.
- `scripts/car.gd` lines 11 to 14: boost +22 % top speed, accel 16, drain 0.38/s (full tank ~2.6 s), refill 0.07/s (~14 s).
- `scripts/driver_traits.gd`: line 15 form limit 4 %, line 20 pace limit 5 %, lines 35 to 51 personalities (Boss and bot at 49/51), line 54 who has which.
- `scripts/boost_audio.gd` lines 17 to 29: all volume, distance, cooldown and "max 2 at once" numbers.
- Boss with a very good bot (0.99): Dan +1.07 s (wins 29/30), Kaz -0.31 s (10/30), Moose -3.78 s. Boost time about 15 s per race in about 17 short bursts.
- Race 1 to 3 before vs after (30 races per row, same bot): rivals got somewhat harder. Examples: race 1 Moose win rate at bot 0.90/0.95/0.99 went 17/87/100 % to 17/77/97 %; race 2 Moose 0/63/100 % to 0/73/87 %; race 3 Moose at 0.99 went 33 % to 0 %, Dan at 0.90 17 % to 10 %. Full tables: `tests/results/before_track_*.json` and `after1_track_*.json`.
- Isolating the rivals' change only (race 1, new code but old-style rivals, `rivals=old` in `tests/balance_sim.gd`; `tests/results/oldrivals_track_0.json`): margin to the best rival shrinks about 1.2 to 1.8 s; Moose 63/100/100 % becomes 17/77/97 %. Races 2 and 3 of this comparison were NOT finished.

## Still to do

1. ~~**Rename to NEON RACERS**~~ DONE 2026-12-18 (see "Rename and start-up sequence" below). Old text: (project name and menu title). Everything is already built and tested in a copy: see `notes/neon_racers_intro_wip/`. Places: `project.godot` `config/name`, `export_presets.cfg` lines 34 to 36 (company, product, description; keep `export_path` as is), `README.md` title, the menu logo (see below). The next release package is to be called "Neon Racers" (question for Matticus still open: exact exe and zip name). Do NOT rename or rebuild until he says "package it".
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

## Garage (added 2026-12-18)

**Live:** GARAGE on the main menu (3 tabs: PAINT, WHEELS, ENGINE), each car remembers its own setup; `Play Everything Unlocked.bat` (flag `--unlock-all`: everything open for that session only, saved to a separate file, never touches the real unlocks; only works when started from the project).
- **Files:** `scripts/garage.gd` (autoload "Garage": unlock rules, saves, `styled()`), `scripts/garage_screen.gd`, `scenes/garage.tscn`, `assets/data/garage.json` (EVERY number: colours, plates, rims, tyres, engine tiers and what unlocks each). Hooks: `race.gd` (styled player car, records race and boss wins), `free_drive.gd`, `car_select.gd`, `car.gd` (`_apply_garage_options`), `car_builder.gd`, `boost_fx.gd`, `banter.gd` (your driver's frame follows your underglow if you picked one).
- **Unlocks:** stock free. Win race 1/2/3: 3 colours each + a neon plate (pink/cyan/lime) + a rim (wide/turbine/spinner). All 3 races: 7 more colours, chrome plate, neon-ring rim. Beat the Final Boss: champion paint, gold plate, engine tier 1 (+2 % top speed and +2 % acceleration, player only). Tyres: 5 compounds, all free.
- **Tyres** (`garage.json`, "tires": grip / turn / scrub / top): DRIFT 0.85/1.09/0.03/1.009, SLIDE 0.93/1.045/0.02/1.0055, STOCK 1/1/0/1, GRIP 1.15/0.97/0/0.994, TOURING 1.30/0.95/0/0.988. Bot lap-time spread between compounds (mid car): about 0.5 s on races 1 and 2, about 1.0 s on race 3 (`tests/tire_sim.gd`). Loose tyres win on straight tracks, tight ones on twisty ones.
- **Boss with engine tier 1** (20 bot races each): Dan, bot 0.99: 95 % wins (+0.89 s) -> 100 % (+1.15 s). Kaz, bot 0.99: 0 % (-0.67 s) -> 50 % (-0.15 s). Bot 0.95 still loses with every car (about -2 s to -5 s). Still hard.
- **Not verified:** nobody has driven the tyres by hand; the numbers are tuned with bots only. The Garage screen's gamepad navigation was not tried with a real pad.
- **Backups of replaced files:** `notes/pre_garage_backup/`.

## Rename and start-up sequence (added 2026-12-18)

**Live:** the game is "Neon Racers" (window title, export product/company/description, README, menu logo). The saved-settings folder name stays "The Neon Frog Racer" on purpose (`config/custom_user_dir_name` in `project.godot`), so nobody's settings or unlocks are lost. The exe/zip names were NOT changed and nothing was rebuilt: the next package is still to be named "Neon Racers" when he says "package it" (the `export_path` in `export_presets.cfg` line 11 still says The Neon Frog Racer).
- **Flow:** INSERT COIN (blinking sign, coin slot, CREDIT 00) -> any key / pad button / click: coin drops, `coin.wav` plays, CREDIT 01 -> about 4.6 s NEON RACERS splash (letters flicker on, light streaks, frog eyes, existing whoosh and ding sounds) -> fade into the main menu, whose music fades in over 1.5 s. Click/key/button skips the splash (ignored for the first 0.3 s, nothing on screen says so). It plays once per launch: coming back to the menu never replays it.
- **Skipping:** `--skip-intro` (all Try-*.bat use it; `--victory`, `--boost-lab` and `--banter` also skip it by themselves). `Play.bat` and `Play Everything Unlocked.bat` show it.
- **Files:** `scripts/boot.gd` (constants lines 12 to 23: timings), `scripts/neon_logo.gd` (reusable logo: timings lines 29 to 36), `scenes/boot.tscn`, `scripts/ui.gd` `warm_font()`, `assets/audio/sfx/coin.wav`, `assets/ui/neon_racers_logo.png` (also copied to `Commercial\logo\NEON_RACERS_logo.png`).
- **The block-letter bug:** text drawn with `draw_string` is only correct while some Label using the same font is alive. `UI.warm_font(parent)` keeps an invisible one off-screen. Anything new that draws the pixel font this way must call it.
- **Not verified:** the coin sound and splash sounds were measured, never heard (coin about -17 LUFS like the click sound). Gamepad skip not tried with a real pad.
- **Backups of replaced files:** `notes/pre_intro_backup/`.
- **The intro work-in-progress folder** `notes/neon_racers_intro_wip/` is now obsolete (everything in it is merged); it can be deleted.

## Commercial 2 (added 2026-12-18)

**Done:** `Commercial\v2\Neon Racers - Commercial 2.mp4` (1920x1080, 30 fps, 77.5 s, 120 MB, title tag "Neon Racers", no other metadata), the Host's portrait `Commercial\v2\host\host.webp`, `Commercial\v2\script.txt` (who says what, with times), the voice clips (`voice_clips\`, raw takes in `voice_raw\`). The old commercials were not touched.
- **Content:** INSERT COIN + logo (the real start-up, filmed from the game), roster with Garage looks, the three worlds + new rivals each race, warp boost and trail lights, driver banter with corner portraits, the Garage (real screen, tabs and picks), Free Drive (village, oval), settings and gamepad line, a one-second dark tease (red glint and blinking dot, no boss, no boss lines), and an end card (NEON RACERS, "FOUR CARS. ONE ROAD. ZERO CHILL.", COMING SOON; no prices, platforms or dates).
- **Speaking time:** The Host 39.9 s (59 %), everyone else 28.3 s (41 %); 21 lines, 7 drivers + 5 reused game banter clips. Sound: -14.0 LUFS, peak -1.5 dBFS; the music dips once when the first voice starts and stays low until after the last line.
- **Tools (not shipped):** `commercial/v2/` in the project: `script_v2.json`, `make_voices_v2.py`, `timeline_v2.py`, `director_v2.gd` (the camera director with new shot kinds), `render_v2.py` (films a scratch copy with its own save folder, Direct3D 12), `assemble_v2.py`. To redo: edit `script_v2.json` / `timeline_v2.py`, run `make_voices_v2.py` (only new lines cost credits), `timeline_v2.py`, `render_v2.py full` (about 35 minutes), `assemble_v2.py mix`, `video full`.
- **Not verified:** nobody has HEARD it. Checked by numbers (loudness, peak) and by viewing a still every 1.5 s. The Host's voice is the stock "David - Sports Arena Announcer" library voice (a different voice is one id in `script_v2.json`).
- **Cut:** Big Lou's line (to keep the ad under 78 s); his recording stays in `voice_raw`.

## Garage rework (2026-12-18, after his playtest feedback)

- **Flow:** main menu GARAGE -> `scenes/garage_select.tscn` (`scripts/garage_select.gd`: roster with portraits and names, turntable wearing the car's saved look, stats) -> pick a car (Enter / A / click) -> the editor `scenes/garage.tscn` (`scripts/garage_screen.gd`) for THAT car only. Back (Esc / pad B / the button) goes editor -> car pick -> main menu. Unlock rules, `garage.json`, per-car saves and both launchers are unchanged.
- **Fixed layout:** every box has an exact position and size (the rectangles are constants at the top of both scripts: `CAR_VIEW`, `PANEL`, `CONTENT`, `HINT`, tab and button sizes). Options only swap what is drawn INSIDE clipped, fixed-size boxes; long text is trimmed, the chosen option is shown by a bright frame (its text never changes), and each tab's controls are checked to fit their box. Window and stretch settings were not touched (1280x720, canvas_items) and nothing in the scripts resizes the window.
- **Proof:** `tests/garage_layout_test.gd` (rendered, needs a window and Direct3D 12) measures every box on both screens over all 24 cars, every tab and every option (382 measurements, nothing moved or resized), checks the window size, the back flow, keyboard arrows/Enter/Escape and the pad bindings.
- **Not verified:** a real gamepad was not used (the bindings were checked in the input map); the screens were judged from rendered frames, not by hand.
- Backups of the replaced files: `notes/pre_garage2_backup/`.
