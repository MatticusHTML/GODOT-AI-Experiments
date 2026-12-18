"""Copies ONLY the banter clips the game really uses into the game's own assets (the rest of banter\\ never ships).

  python build/ship_to_game.py

Right now that is the Boss's stun taunts (stage S). Clips go to assets/audio/boss_stun/ and a small list goes to
assets/data/boss_stun.json (assets/data/*.json is packed into the exe; banter\\ is not). Both are safe to re-run.
"""
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT.parent
rows = [r for r in json.loads((ROOT / "lines.json").read_text(encoding="utf-8"))["lines"] if r["stage"] == "S"]
dest = GAME / "assets" / "audio" / "boss_stun"
dest.mkdir(parents=True, exist_ok=True)
lists = {"generic": [], "dan": []}
for r in rows:
    name = Path(r["file"]).name
    shutil.copy2(ROOT / r["file"], dest / name)
    lists["dan" if r.get("dan_only") else "generic"].append("res://assets/audio/boss_stun/" + name)
(GAME / "assets" / "data" / "boss_stun.json").write_text(json.dumps(lists, indent=1), encoding="utf-8")
print(f"copied {len(rows)} clips -> {dest.relative_to(GAME)}; generic {len(lists['generic'])}, Dan-only {len(lists['dan'])}")
