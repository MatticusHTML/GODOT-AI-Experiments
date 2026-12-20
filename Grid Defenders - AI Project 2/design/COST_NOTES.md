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
