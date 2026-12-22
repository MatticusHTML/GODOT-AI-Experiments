"""Records the squad cross talk in data/banter.json with ElevenLabs, one take per line.

  python tools/make_banter.py                 record every line that has no .ogg yet
  python tools/make_banter.py --redo ID ...   record these exchanges again (ID = the exchange's id)

Uses the same voices, effects, spending cap and log as tools/make_chatter.py.
Files: assets/voices/banter/<exchange id>_<line number>.ogg, raw takes in design/raw_banter/ (not in git).
"""
import json
import sys

import make_chatter as m

RAW = m.ROOT / "design" / "raw_banter"
OUT = m.ROOT / "assets" / "voices" / "banter"


def main() -> None:
    chars = {c["id"]: c for c in json.loads((m.ROOT / "data" / "characters.json").read_text(encoding="utf-8"))}
    talks = json.loads((m.ROOT / "data" / "banter.json").read_text(encoding="utf-8"))["exchanges"]
    redo = sys.argv[2:] if sys.argv[1:2] == ["--redo"] else []
    RAW.mkdir(parents=True, exist_ok=True)
    for x in talks:
        for n, (who, text) in enumerate(x["lines"], 1):
            name = f"{x['id']}_{n}"
            if (OUT / f"{name}.ogg").exists() and x["id"] not in redo:
                continue
            if m.spent() + len(text) > m.CAP:
                sys.exit(f"STOP  the cap in make_chatter.py would be passed by {name}")
            audio, billed = m.speak(chars[who]["voice"]["id"], text)
            m.log("banter_" + name, len(text), billed)
            (RAW / f"{name}.mp3").write_bytes(audio)
            m.ship(RAW / f"{name}.mp3", OUT / f"{name}.ogg", chars[who]["voice"].get("fx", ""))
            print(f"ok    {name:22} {who:6} chars={len(text)}  running={m.spent()}", flush=True)
    print("DONE")


if __name__ == "__main__":
    main()
