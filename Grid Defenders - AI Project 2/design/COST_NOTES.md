# Grid Defenders: what this round cost

| What | Route | Amount |
|---|---|---|
| 32 voice lines, one take each (eleven_v4) | ElevenLabs connector | 1,231 credits |
| Menu music, 90 s instrumental (eleven_music_v2_5) | ElevenLabs connector | 675 credits |
| Mission music, 90 s instrumental (bonus) | ElevenLabs connector | 675 credits |
| **ElevenLabs total** | balance after: 2,581 used of 121,080 | **2,581 credits** |
| 36 images: 16 portraits, 16 ship pictures, 4 menu backgrounds (medium quality) | OpenAI images API | **36 calls**, 4,435 input + 45,824 output tokens, no redos |

- Every image call is logged with its token counts in `design/image_log.txt`.
- The image cap was about 60 calls; 36 were used.
- Voice ids, generation ids and quoted credits are in `design/voice_jobs.json`.

## Notes

- Through the connector, speech came to about 0.5 credits per character. Neon Racers' plain-API rate was about 0.40, so for
  speech the connector was not cheaper this time. Music through the connector was half price.
- No paid calls were made while building or testing the game itself.

## Round 2 (2026-12-19): squad radio chatter

| What | Route | Amount |
|---|---|---|
| 176 chatter lines: 16 pilots x 11 moments, one take each (eleven_v4) | ElevenLabs plain API, `tools/make_chatter.py` | **8,469 characters** |

- Every request is in `design/spend_log.txt` (rows tagged `job=chatter`): 176 calls, no failures, no redos.
- Credits: the game's ElevenLabs key can't read the account balance (HTTP 401 on the subscription endpoint), and the
  API didn't return a per-call credit count. At the rate measured on Stick Crime 6 with the same model and route
  (about 0.51 credits per character) this comes to **about 4,300 credits**. Check the real number on the ElevenLabs
  usage page if it matters.
- Voices are the same stock library voices already used for each pilot, so no new voices were made.
- The script refuses to go past `CAP=9500` characters. Raw takes are kept in `design/raw_chatter/` (not in git), so
  the lines can be re-processed (`--reprocess`) without paying again.
- The 16 Blender ships were made by code in Blender: no paid generation.

### Round 2b (2026-12-20): "Lead is down" lines, and the silent-voice fix

| What | Route | Amount |
|---|---|---|
| 16 more lines, one per pilot, for when you get shot down (eleven_v4) | ElevenLabs plain API, `tools/make_chatter.py` | **881 characters** |

- About **450 credits** at the same 0.51 per character estimate. Round 2 total: 192 lines, 9,350 characters, about
  **4,750 credits**. No failures, no redos.
- Why the new lines were silent in game: the 176 radio clips had never been imported by Godot in this folder (the
  tests ran on a copy), so the game couldn't find them and only showed subtitles. They are imported now, and both
  Play .bat files now run Godot's quick import every time, so newly added sounds are picked up automatically.

## Round 3 (2026-12-20): Alien faction propositions

| What | Route | Amount |
|---|---|---|
| 4 concept paintings, 1536x1024, high quality (gpt-image-2.6-sunburst) | OpenAI images API | **4 calls**, 670 input + 5,488 output tokens, no redos |
| 4 faction voice lines (eleven_v4), stock library voices + ffmpeg effects | ElevenLabs plain API, `tools/make_faction_voices.py` | **253 characters** |
| 8 sample ships | Blender, built by code (`tools/blender/alien_ships.py`) | no cost |

- Images: at the listed rate of about $30 per million output tokens that is roughly **17 cents** for all four
  (estimate from the token counts above, not from the bill). Token counts: `design/alien_factions/_image_run.log` (local).
- Voices: about **130 credits** at the usual 0.51 per character (the key can't read the balance). Logged in
  `design/spend_log.txt` as `job=factions`. Voices used: Ian (Brood), Rysa (Null Concord), "Villain - Harsh" (Rustmaw),
  Kristen (Eclipse Choir), all stock ElevenLabs library voices.

## Round 4 (2026-12-20): Vhorr Brood and Null Concord in the game

| What | Route | Amount |
|---|---|---|
| 108 radio lines: 80 pilot lines (takeoff, sighting each faction, trash talk for each), 8 Grid Control, 10 Hive, 10 Arbiter (eleven_v4) | ElevenLabs plain API, `tools/make_chatter.py` | **5,746 characters** |
| 3 radio portraits (the Hive, the Arbiter, Grid Control), 1024x1024 high (gpt-image-2.6-sunburst) | OpenAI images API | **3 calls**, 463 input + 5,268 output tokens, no redos |
| 24 new enemy units (Blender, by code) | Blender | no cost |

- Voices: about **2,900 credits** at the usual 0.51 per character. One line (`nine_brood_sight`) was paid once and only
  needed its file rebuilt after OneDrive held it, so nothing was paid twice. All radio lines so far: 300 lines,
  15,096 characters, about 7,700 credits. Stock voices: "Jacob L. - Military Commander" for Grid Control, Ian (Hive)
  and Rysa (Arbiter) with alien effects.
- Portraits: about **16 cents** at about $30 per million output tokens (estimate from the token counts).

## Round 5 (2026-12-20): visual upgrade test (Static, Redline, Byte)

| What | Route | Amount |
|---|---|---|
| 1 painted space sky panorama, 1536x1024 high (gpt-image-2.6-sunburst) | OpenAI images API | **1 call**, 115 input + 1,372 output tokens (about 4 cents) |
| Ship textures (panel lines, grime, crease shadows, seam bumps), baked in Blender | Blender Cycles, `tools/blender/paint_ships.py` | no cost |

## Round 6 (2026-12-20): the big overhaul (full painted roster, Earth, weapons, lore)

No paid calls. No ElevenLabs credits and no OpenAI images were used.

| What | Route | Amount |
|---|---|---|
| Paint for the other 13 pilot ships and all 32 enemy units | Blender Cycles bakes, `tools/blender/paint_ships.py` | no cost |
| 57 Earth models (buildings, vehicles, trees, roads, war damage) | Blender, `tools/blender/earth_props.py` | no cost |
| Earth terrain, towns, highway and traffic; 16 weapons with made-in-code sounds | Godot scripts | no cost |
| Lore ideas (3 per pilot) and the report page | written, `tools/make_report_page.py` | no cost |

## Round 7 (2026-12-21): remake test, Hive Tyrant and Wobble's fishbowl ship (A vs B)

| What | Route | Amount |
|---|---|---|
| Version B images: 2 concept paintings (1536x1024), 7 tileable swatches + 2 redos, 1 wing and 1 emblem with see-through backgrounds (1024 or 1536, all high, gpt-image-2.6-sunburst) | OpenAI images API, `tools/blender/ab_test/gen_images.sh` | **13 calls**, 1,844 input + 21,676 output tokens |
| Version A paint, both models' meshes, the idle animations and all the bakes | Blender (Cycles bakes on the GPU), `tools/blender/ab_test/` | no cost |

- At about $5 per million text input and $30 per million image output tokens, the 13 calls come to about **66 cents**
  (estimate from the token counts, not from the bill). Every call is in `design/ab_test/ai_images/spend_log.txt`.
- 2 of the 13 calls were redos: the first lilac and gunmetal swatches came back with a dark vignette and a fade to black,
  so they could not tile. The prompts were tightened and the redos worked. Rejected images: `ai_images/rejected/` on D:.
- No ElevenLabs credits were used.

## Round 8 (2026-12-21): Mission 1 Earth, three looks (A Blender, B OpenAI, C Stratum)

| What | Route | Amount |
|---|---|---|
| Version B: 20 tileable ground and building textures (1024x1024 high, gpt-image-2.6-sunburst) | OpenAI images API, `tools/blender/earth_test/gen_images.sh` | **20 calls**, 2,499 input + 35,120 output tokens, no redos |
| Version A textures (procedural), the higher-polygon props, terrain and shaders | Blender + Godot | no cost |
| Version C textures | Pat's Stratum 512x pack, converted locally | no cost (the pack is not ours: never committed) |

- About **$1.07** at $5 per million text input and $30 per million image output tokens (estimate from the token counts).
  Every call is in `design/earth_test/spend_log.txt`.

## Round 9 (2026-12-21): Zuzu redesign (the goldfish)

| What | Route | Amount |
|---|---|---|
| New pilot portrait, ship picture, ZUZU sticker, scale and fin textures, eye (6 image edits that used Matticus's reference pictures, high quality, gpt-image-2.6-sunburst) | OpenAI images API | **6 calls**, 9,398 input (8,277 of them image) + 10,152 output tokens, no redos |
| The animated goldfish model and its bakes | Blender | no cost |

- About **38 cents** ($5 per million text input, $8 per million image input, $30 per million image output tokens;
  estimate from the token counts). Every call is in `design/zuzu/spend_log.txt`.

- Later the same day (Zuzu texture pass): **1 more image edit**, a scale texture copied from the reference fish (about 7
  cents). The rest of that pass (sculpted body, thick fins, skeleton, repaint) was Blender work at no cost.

## Round 10 (2026-12-21): Earth and Moon level overhaul

| What | Route | Amount |
|---|---|---|
| Billboards, shop fronts, leaf cluster, smoke puffs, planet Earth (high quality, gpt-image-2.6-sunburst) | OpenAI images API | **5 calls**, 653 input + 8,012 output tokens, no redos |
| 29 breakable buildings, the tower, the carrier, props, both terrain maps | Blender + Python | no cost |

- About **24 cents** ($5 per million text input and $30 per million image output tokens; estimate from the token counts). Every call is in
  `design/level_overhaul/spend_log.txt`.

## Round 11 (2026-12-21): battle damage and 8 idea pilots

| What | Route | Amount |
|---|---|---|
| Damage textures: machinery and burnt metal (gpt-image-2.6-sunburst) | OpenAI images API | **2 calls**, 208 input + 3,512 output tokens |
| 8 idea pilots: portraits and ship pictures (medium quality) | OpenAI images API | **16 calls**, about 2,200 input + 20,648 output tokens, no redos |
| 8 idea pilots: 2 voice lines each (eleven_v4) | ElevenLabs API | **16 lines**, about 1,350 characters (about 700 credits) |
| Damaged versions of Zuzu, Byte and Redline | Blender | no cost |

- About **11 cents** for the damage textures and **63 cents** for the pilots (estimates from the token counts), plus about a cent
  to have the 16 voice lines transcribed as a check. The pilot calls are in `design/new_pilots/spend_log.txt`.

## Round 12 (2026-12-22): Typo joins the game

| What | Route | Amount |
|---|---|---|
| Hand-brushed white paint and the painted dandelion (high quality, gpt-image-2.6-sunburst) | OpenAI images API | **2 calls**, 244 input + 3,512 output tokens, no redos |
| 17 radio lines (eleven_v4) | ElevenLabs API | **17 lines**, 1,119 characters (about 560 credits) |
| Typo's ship, its three damaged versions | Blender | no cost |

- About **11 cents** for the images (estimate from the token counts), plus about a cent to have the 17 lines transcribed as a check.
  The image calls are in `design/typo/spend_log.txt`, the voice lines in `design/spend_log.txt`.

## Round 13 (2026-12-22): Byte's new voice

| What | Route | Amount |
|---|---|---|
| All 19 of Byte's lines in the voice Matticus picked (Larry, eleven_v4), plus 2 test takes | ElevenLabs API | **21 takes**, about 1,320 characters (about 670 credits, no extra fee on this voice) |

- About a cent more to have the takes transcribed as a check. The old recordings are in `design/old_voices/byte_kid/`.

## Round 14 (2026-12-22): Zuzu's new voice and Byte's new portrait

| What | Route | Amount |
|---|---|---|
| All 19 of Zuzu's lines, rewritten for the grumpy fish, in the voice Matticus picked (Poe, eleven_v4), 1 line twice | ElevenLabs API | **20 takes**, about 1,200 characters (about 610 credits, no extra fee on this voice) |
| Byte's portrait, painted from the 3D model (high quality, gpt-image-2.6-sunburst) | OpenAI images API | **1 call**, 2,639 input (2,350 of them image) + 1,756 output tokens, no redos |

- About **7 cents** for the portrait, plus about a cent to have the takes transcribed. The old Zuzu recordings and text are in
  `design/old_voices/zuzu_newcomer/`, the portrait call is in `design/byte/spend_log.txt`.

## Round 15 (2026-12-22): squad cross talk

| What | Route | Amount |
|---|---|---|
| 10 short conversations between Byte, Zuzu and Redline (`data/banter.json`) | ElevenLabs API (`tools/make_banter.py`) | **33 takes**, about 1,150 characters (about 590 credits), no redos |
| Byte's face screen picture | Drawn by a script (`design/byte/make_face.py`) | free; it replaced the portrait painted in round 14 |
