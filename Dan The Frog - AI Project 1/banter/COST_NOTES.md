# What the banter voice lines cost (so the next estimate is better)

Plan: Starter plan, 40,000 credits a month. All numbers below come from `spend_log.txt` and from reading the account balance
after each batch (the key can't read the balance, the account connector can). Where a number is an estimate, it says so.

## The short version

- **2,065 lines, 56,767 characters, about 23,100 credits in total** (wave 1: about 2,470; this wave: about 20,650 including the checks; the Mika redo about 25 more).
- **About 0.40 credits per character, about 10.7 credits per line** (an average line is 27 characters).
- Model: `eleven_v4` for every line. Stock voices only, so voice creation cost **0**.
- The balance went from 23,276 left (before wave 1) to **80 left** after the last job (the 7 Boss stun lines). The monthly allowance resets on 2027-01-15.

## Ledger: balance before and after each stage (credits USED, out of 40,000)

| Stage | What | Lines | Characters | Used before | Used after | Credits | Per char | Per line | Recording time |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| Wave 1 | first 177 lines (4 voices) + tests + checks | 177 | 5,471 (+28 compare) | 16,724 (from a screenshot) | 19,193 | ~2,469 | ~0.45 | ~13.9 | 5.2 min |
| A | 8 priority drivers' own lines | 240 | 6,922 | 19,193 | 21,742 | 2,549 | 0.368 | 10.6 | 8.7 min |
| B | pair lines + extra Boss lines | 81 | 2,497 | 21,742 | 22,969 | 1,227 | 0.491 | 15.1 | 2.8 min |
| C | the other 13 drivers' own lines | 338 | 8,564 | 22,969 | 26,264 | 3,295 | 0.385 | 9.7 | 11.0 min |
| D + E | pair lines + Boss vs everyone; one fresh line per trigger | 430 | 10,325 (D 3,661 / E 6,664) | 26,264 | 30,475 | 4,211 | 0.408 | 9.8 | 4.8 + 7.4 min |
| (check) | speech-to-text on 54 clips in one request | - | - | 30,475 | 30,530 | 55 | - | - | - |
| G | extra lines for the busiest triggers + Boss | 191 | 3,812 | 30,530 | 31,925 | 1,395 | 0.366 | 7.3 | 5.9 min |
| F | every driver passing every other driver | 455 | 16,299 | 31,925 | 38,534 | 6,609 | 0.405 | 14.5 | 16.0 min |
| H | fifth line for the busiest triggers | 153 | 2,849 | 38,534 | 39,573 | 1,039 | 0.365 | 6.8 | 3.9 min |
| (check) | speech-to-text spot check, 75 clips, 25 requests | - | - | 39,573 | 39,840 | 267 (193 showed at once, 74 posted late) | - | - | - |
| **This wave** | | **1,888** | **51,268** | **19,193** | **39,840** | **20,647** | **0.40** | **10.9** | **about 65 min** |
| redo | Mika, one line again with a new delivery tag | 1 | 35 | 39,840 | 39,855 | 15 (the one-clip check showed no extra charge) | 0.43 | 15 | 2 s |
| S | Boss stun taunts (5 generic + 2 Dan-only); **these 7 ship in the game** | 7 | 163 | 39,855 | 39,920 | 65 | 0.40 | 9.3 | 15 s |

Notes on reading the table:
- The balance reading sometimes trails the real charges by a little. Stage B looks expensive (0.49) and stage A cheap (0.37), but
  A and B together cost 3,776 for 9,419 characters (0.40). Trust the pairs and the total, not single small stages.
- Stage F was the biggest single cost, 6,609 credits (32% of the wave), for lines built from templates. See "what to do differently".
- Recording is serial, about 2 seconds a request, so a 450-line stage is about 15 minutes.
- Wave 1's higher rate (0.45) is because it also paid for four big speech-to-text checks (about 12 minutes of audio).
  Subtract about 250 credits and it lands near 0.40 too.

## Cost by driver (estimated: characters x 0.395, the average rate of this wave; actual per-driver billing is not available)

| Driver | Lines | Characters | Chars per line | Est. credits | Est. per line |
|---|---:|---:|---:|---:|---:|
| Final Boss | 233 | 6,830 | 29.3 | 2,698 | 11.6 |
| Dan The Frog | 75 | 2,296 | 30.6 | 907 | 12.1 |
| Vera Night | 75 | 2,003 | 26.7 | 791 | 10.5 |
| Rocco Blaze | 75 | 2,060 | 27.5 | 814 | 10.9 |
| Kaz Mori | 79 | 2,340 | 29.6 | 924 | 11.7 |
| Mika Sato | 79 | 1,781 | 22.5 | 703 | 8.9 |
| Jax Vega | 79 | 2,318 | 29.3 | 916 | 11.6 |
| Big Lou | 79 | 2,306 | 29.2 | 911 | 11.5 |
| Goldie Banks | 79 | 2,479 | 31.4 | 979 | 12.4 |
| Grandpa Jin | 79 | 2,348 | 29.7 | 927 | 11.7 |
| Zara Venom | 79 | 2,041 | 25.8 | 806 | 10.2 |
| Glitch | 79 | 1,975 | 25.0 | 780 | 9.9 |
| Rei Tanaka | 75 | 2,089 | 27.9 | 825 | 11.0 |
| Pip Okada | 75 | 2,054 | 27.4 | 811 | 10.8 |
| Yuki Frost | 75 | 2,052 | 27.4 | 811 | 10.8 |
| Moose Carter | 75 | 2,040 | 27.2 | 806 | 10.7 |
| Nova Lee | 75 | 1,850 | 24.7 | 731 | 9.7 |
| Hana Kimura | 75 | 2,329 | 31.1 | 920 | 12.3 |
| Dex Malone | 75 | 2,274 | 30.3 | 898 | 12.0 |
| Coral Diaz | 75 | 2,125 | 28.3 | 839 | 11.2 |
| Omar Aziz | 75 | 2,115 | 28.2 | 835 | 11.1 |
| Tess Volt | 75 | 2,130 | 28.4 | 841 | 11.2 |
| Ken Arashi | 75 | 1,205 | 16.1 | 476 | 6.3 |
| Lin Zhao | 75 | 1,661 | 22.1 | 656 | 8.7 |
| Bjorn Hale | 75 | 2,038 | 27.2 | 805 | 10.7 |

(The totals add up to the whole 2,065 lines including wave 1. Cost scales with characters, not with who is talking: Ken, who speaks
in one-word lines, is the cheapest; Goldie and Hana, with long theatrical lines, the dearest.)

## Voice creation and design

- **0 credits.** No custom voices were designed or cloned. All 25 speakers use premade stock voices that were already in the account
  (the voice slots used stayed at 1 of 10).
- Why not Voice Design: its tool needs the previews to be chosen by ear, and it charges for three previews each time it is run.
  Five drivers share a stock voice with a gentle pitch or tempo change instead (see `cast[...].fx` in `lines.json`).
  If a custom voice is wanted later, budget a few hundred characters of preview text per attempt, and re-record that driver's lines.

## Speech-to-text checks (the part that surprised me)

| Check | Requests | Audio | Credits |
|---|---:|---|---:|
| Wave 1, four whole-driver checks + tests | about 9 | about 12 min | about 250 (estimate) |
| One long request (54 clips of one driver) | 1 | about 3.2 min | 55 |
| Spot check (75 clips, 3 per driver) | 25 | about 4.6 min | 267 (193 showed at once, 74 more posted a few minutes later) |

- A single long request cost about 17 credits per minute of audio.
- The spot check was dearer than that rate predicts (267 vs about 78) because it was 25 separate requests: there seems to be a
  minimum charge of roughly 7 to 8 credits per request on top. **Send one big request, not one per speaker.**
- Checking every clip would have cost about 1,500 to 2,000 credits (more than the last two stages), so I checked a sample and ran
  every free check (decodes, silence, clipping, length, loudness, metadata) on all 2,065 clips instead.

## Model and settings

- Model `eleven_v4`, default voice settings, no tags read aloud in any checked clip. Output 128 kbps mp3, processed locally
  (trim, level to about -19.4 LUFS, 96 kbps mono mp3). The Boss also gets the 8-bit effect, free.
- The response did not report a per-request billed amount, so per-line numbers above are balance differences, not receipts.

## What I would do differently to save credits next time

1. **Spend on lines that will be heard most.** The busiest triggers (pass, got passed, lead, boost, wall hit) deserve the variants;
   rare ones (close finish, race lose) don't need 5 each.
2. **Stage F (pair lines) cost 32% of the wave** and its lines come from templates ("Nice shades, Dex"). Fewer, hand-written pair lines
   for the pairings most likely to meet would sound fresher for less. A cap of 2 or 3 pair lines per driver would have saved about 4,000 credits.
3. **Shorter lines cost less.** Credits scale with characters; a 14-character line costs about 6, a 31-character one about 12.
4. **Check in one or two big speech-to-text requests**, not one per speaker (minimum charge per request).
5. **Test the cost on a tiny batch before each big one** (this worked: it caught the real rate after the first estimate was off).
6. **Try the connector route for the discount.** The account tool says speech prices through the connector include a 50% launch
   discount (until Dec 31). The scripts here call the regular API, which may not get it. I did not test this. A one-line experiment
   (generate one line through the connector's speech tool and compare the balance change) would show whether it halves the cost.
7. Keep the balance reading in the loop, but know it **trails**: charges can post several minutes late (the spot check's last 74 credits
   showed up after I had already logged the 'final' balance). Read it again after a pause before trusting a low number.

## Standing rules from Matticus (read these before any new paid work)

1. **Log what every big job costs, right when it is done.** That means credits (balance before and after, read through the
   connector's account tool, and read it again after a few minutes because charges post late), characters, time, and my own
   work (roughly how many model tokens or how long). When the banter lines are put into the game ("injection"), add that
   step to the table below the moment it is finished, so the next estimate is better.
2. **Use the discount.** The account tool reports a **50% MCP launch discount on speech, music and sound effects (and on image and video
   generation) when it is done through the ElevenLabs connector, until Dec 31.** Everything in this folder was made through the plain
   API, which is full price. Before any new generation:
   - Generate ONE short line through the connector's speech tool (`creative_generate_speech`), and compare the balance change with the
     same line made through the API (about 0.40 credits per character). If it is about half, use the connector for the rest.
   - The connector makes one request at a time with a picker, so for a big batch compare convenience against the saving.
   - Nothing could be tested this time: the balance is down to 80 credits.
3. Never go below about 20 credits without being asked, and say how far each batch will go before starting it.

## Still to be logged: putting the lines into the game ("injection")

Not built yet. When it is, add rows here:

| Date | Step | Model tokens (estimate) | Voice credits | Notes |
|---|---|---|---|---|
| 2026-12-18 | convert the lines the game uses into `assets/audio/banter/` + `assets/data/banter.json` | small (one script, `build/ship_banter.py`) | 0 (uses existing clips) | 2,065 clips (the 7 stun lines ship separately), mono 32 kHz Ogg Vorbis 48 kbps, about 40 MB added (the package grows 20 MB -> 65 MB, so the exe goes from about 115 MB to about 160 MB). Transcode took about 70 s. Loudness stayed within 0.2 LU, no clipping. Tricky: the encoder writes its own name inside every file (twice), so `ship_banter.py` blanks both and fixes the Ogg checksum. Table has no line text and no voice ids. |
| 2026-12-18 | the in-race banter system (box, triggers, settings toggle, radio bus, bracket opponents) | roughly 150 to 200 thousand tokens of work, about 2.5 hours elapsed including waiting on test runs | 0 | New: `scripts/banter.gd`, `banter_data.gd`, `banter_watcher.gd`. Changed: comm_box, boss_stun, race, game, settings, settings_menu, main_menu, car_select. 34 banter checks + 13 bracket checks. Tricky: the silent test audio driver plays clips at lightning speed, so lines end on the race clock, not the audio clock; the 8 s quiet time rule caps a race at about 8 lines. |
| 2026-12-18 | the Garage (car customisation: paint/underglow/flame/plates/rims/tyres/engine tiers, unlocks, saves, screen, bracket-independent) | roughly 120 to 160 thousand tokens of work, about 3 hours elapsed (most of it waiting on bot simulations for the tyre tuning) | 0 | New: `scripts/garage.gd` (autoload), `garage_screen.gd`, `scenes/garage.tscn`, `assets/data/garage.json`, `Play Everything Unlocked.bat`, tests `garage_test/garage_look/tire_sim`. Changed: car_builder, car, boost_fx, race, free_drive, car_select, banter (frame colour), main_menu (GARAGE button), balance_sim (tier=). Tricky: tyres had to trade handling for speed without free lap time (about 0.5 s spread, 1.0 s on race 3), and a weak-handling car hit walls when the tight tyres cut its turn-in too much. Two stuns per boss race were added first (small). |
| 2026-12-18 | rename to NEON RACERS + INSERT COIN / coin sound / splash start-up sequence | roughly 80 to 100 thousand tokens of work, about 3 hours elapsed (the block-letter bug took the most time) | 0 | New: `scripts/boot.gd`, `neon_logo.gd`, `scenes/boot.tscn`, `assets/audio/sfx/coin.wav` (synthesised locally, 62 KB), `assets/ui/neon_racers_logo.png`, tests `intro_test/export_logo`. Changed: ui, game, music, sfx, main_menu, project.godot, export_presets.cfg, README, four Try-*.bat. Tricky: `draw_string` text came out as solid blocks unless a Label with the same font stays alive (fixed with `UI.warm_font`); off-screen renders crash in Vulkan with OBS/Bandicam installed, so renders use Direct3D 12. |
| | re-recording any line that sounds off | | about 0.4 per character | |

For reference, writing this wave's 2,065 lines and the scripts around them took roughly 25 to 30 thousand tokens of line text
(about 57 KB of text at about 4 characters per token is 14 thousand tokens for the lines alone, the rest is code and checks).
That is an estimate from text size, not a measured count.

## Commercial 2 (2026-12-18): The Host and the new ad

**Balance before:** 2,581 of 121,080 credits used (118,499 left; resets at the next monthly reset). **After the voices:** 3,054 used. **This job: 473 credits** (1,066 characters sent; the cap was 6,000).

**The connector-discount test (the standing rule):** the first new line, the Host's opener (77 characters with its mood tag), went through the connector: **38 credits (0.49 per character)**. A comparable line (66 characters) through the plain API with the same voice and model: **29 credits (0.44 per character)**. Result: **no saving through the connector for speech; it was about 12 % MORE per character** for this voice (a studio-quality library voice). The connector also needs a second call per line to fetch the file, so every other line went through the API. Re-test with the ordinary driver voices some day if it matters: only this one voice and one model were compared (a single sample each).

| Item | Route | Characters | Credits | Notes |
|---|---|---|---|---|
| Host line 1 | connector | 77 | 38 | the test; its audio was used |
| Host line 2 (first take) | API | 66 | 29 | the comparison take; later re-recorded with the batch, so a duplicate (about 29 credits wasted) |
| the other 16 new lines (9 Host, 7 drivers) | API | 923 | about 406 | one take each, none re-recorded because of a flaw. 6 more lines reuse existing banter clips (free) |
| Host portrait | OpenAI image model, 1 image (medium, 1024 px) | - | - | about 1,450 output tokens; roughly 6 US cents by the usual image pricing (an estimate, the bill was not read) |

**Voices:** The Host = library voice "David - Sports Arena Announcer" (a stock voice, nothing cloned or imitated). Drivers use their own game voices.
**Files:** `Commercial\v2\` (video, script, portrait, voice clips) and `commercial\v2\` in the project (director, timeline, mixer: not shipped).
