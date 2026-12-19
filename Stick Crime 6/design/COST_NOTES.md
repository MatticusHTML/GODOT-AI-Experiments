# What the Stick Crime 6 voice lines cost

Plan: Creator plan, 121,080 credits a month. The numbers come from `spend_log.txt` and from reading the account
balance with the ElevenLabs connector before the job and again later (charges can post a little late).

## The short version

- **84 lines, 3,685 characters, 1,893 credits.**
- **About 0.51 credits per character, about 22.5 credits per line** (an average line here is 44 characters,
  longer than the Neon Racers lines, so the per-line number is higher).
- Model: `eleven_v4` through the plain API (the connector gave no speech discount when we tested it for Neon Racers).
- Stock library voices only, so making voices cost **0**. No real people's voices, no celebrity voices.
- Balance (credits USED out of 121,080): **3,054 before, 4,947 after** (read again about an hour later, same number).

## Ledger

| Stage | What | Lines | Characters | Used before | Used after | Credits |
|---|---|---:|---:|---:|---:|---:|
| probe + full run | 16 voices, every cast member plus deputies and generic locals | 84 | 3,685 | 3,054 | 4,947 | 1,893 |

## For next time

- Budget about **0.5 credits per character** on this plan with `eleven_v4`.
- 100 more lines of the same length would be roughly 2,200 credits.
- The script refuses to go past its own cap (`CAP=7000` characters in `tools/make_voices.py`).
- Raw takes are kept in `design/raw_voice/` so a line can be re-processed (loudness, radio effect) without paying again.

## Art style concept pictures (OpenAI images API)

- 2026-12-19: **4 pictures** with `gpt-image-2.6-flare` (the newest Flare on the account), high quality, 1536x1024.
- Tokens from `design/image_log.txt`: 1,217 in, 5,412 out (1,353 out per picture). No redos.
- At the listed rate of about $30 per million output tokens (read from pricing sites, not from the bill), that is
  **about 17 cents in total, about 4 cents a picture**.
- Script: `tools/gen_concepts.py`. It tries each picture once and skips ones that already exist.

## Stickman rebuild (skeleton and cel shading)

- 2026-12-19: **no paid generation**. The moves come from the Universal Animation Library packs already in the asset
  library (CC0), baked into `assets/anim/` by `tools/bake_anims.gd`. The look is all code.
