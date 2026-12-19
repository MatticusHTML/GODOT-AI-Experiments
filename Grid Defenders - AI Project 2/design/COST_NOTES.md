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
