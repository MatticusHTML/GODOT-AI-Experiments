# banter  (work folder, NOT part of the game build)

In-race banter: 2,065 spoken lines for 25 speakers (the Final Boss, Dan, Vera, Rocco, and all 21 other roster drivers),
and a page to audition every one of them.

- Open `Banter Preview.html` (or double-click `Preview Banter.bat`, here or at the project root).
  Search, filter by driver or moment, "Play all visible", radio filter, volume, a "redo" tick on each line.
- `lines.json` / `lines_readable.md`: every line with id, speaker, trigger, target, text, subtitle_text, file, characters, voice, stage.
  `speaker = the driver talking`. `target = the driver being passed / welcomed` (roster id).
- `audio/<speaker>/` the clips (mono mp3, all levelled to about -19.4 LUFS). `portraits/` the speakers' portraits.
- `_page_clips/` one small companion script per clip, so the page loads audio only when a line is played. Rebuild with
  `python build/make_page.py`; safe to delete (it is regenerated from `audio/`).
- `build/` the scripts: `lines*.py` (the lines), `make_audio.py` (records them, with a hard character cap),
  `local_check.py` (free checks on every clip), `check_audio.py` + `sample_check.py` (speech-to-text, costs credits),
  `make_page.py` + `page_template.html` (the page), `browser_check.mjs` (tests the page in a hidden browser).
- `spend_log.txt` characters sent and the account balance after each batch.
- `.gdignore` keeps Godot from importing any of this, and `export_presets.cfg` lists `banter/*` as excluded,
  so nothing here is packed into the game.

Voices: premade stock voices only. Four drivers (Pip, Nova, Hana, Coral) and Moose share a stock voice that is pitched or slowed
a little (see `cast[...].fx` in lines.json), because the stock voices ran out. Swapping any of them means re-recording that driver.

When the in-game system is built, only the lines the game actually uses get copied (or converted) into
`assets/audio/banter/` and listed in a data file there. Those are the only banter files that ship.
