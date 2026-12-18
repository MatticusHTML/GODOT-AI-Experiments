"""Sound effects for the Lambda preview, from the ElevenLabs sound-effects API. ONE call per clip.

  python tools/gen_sfx.py          # every clip that is missing (max 10 in total)

Clips are cached in assets/audio/<name>.mp3; existing files are skipped so re-runs cost nothing.
No retries: the first failure stops the run. The key comes from keys.py and is never printed.
"""
import json
import re
import urllib.error
import urllib.request
from pathlib import Path

from keys import get_key

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "audio"

CLIPS = {
    "whoosh": ("fast martial arts punch swing, sharp air whoosh, short", 0.7),
    "punch": ("punchy fist hit impact, tight body thud, arcade fighting game", 0.6),
    "kick": ("heavy kick impact with a snappy whip crack, arcade fighting game", 0.7),
    "psi_bolt": ("sci-fi psychic energy charging up with a rising hum, then firing a bright crackling energy beam", 1.8),
    "flash": ("bright energy burst impact, crackling light explosion with sparkle tail", 1.2),
    "drone": ("small hovering drone deploying from a holographic console, soft beeps and a gentle electric hum", 1.8),
    "block": ("metallic energy shield clang, solid block impact with a shimmer", 0.7),
    "ko_thud": ("heavy body falling and hitting the floor, deep thud with a short slide", 1.0),
    "victory": ("short triumphant sci-fi synth sting, confident and cool, ends cleanly", 2.2),
    "footstep": ("single boot heel footstep on a hard stone floor, crisp", 0.5),
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    log_path = ROOT / "tools" / "sfx_calls.json"
    log = json.loads(log_path.read_text()) if log_path.exists() else {"calls": 0, "seconds": 0.0, "clips": []}
    key = None
    for name, (text, secs) in CLIPS.items():
        out = OUT / f"{name}.mp3"
        if out.exists():
            print(f"skip  {name}")
            continue
        if log["calls"] >= 10:
            print("STOP  10 sound calls already made")
            break
        key = key or get_key("elevenlabs")
        body = json.dumps({"text": text, "duration_seconds": secs, "prompt_influence": 0.6}).encode()
        req = urllib.request.Request(
            "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128", data=body,
            headers={"xi-api-key": key, "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                data = resp.read()
        except urllib.error.HTTPError as e:
            msg = re.sub(r"sk_[A-Za-z0-9]+", "***", e.read().decode(errors="replace"))[:300]
            print(f"FAIL  {name}  HTTP {e.code}  {msg}")
            break
        except Exception as e:
            print(f"FAIL  {name}  {type(e).__name__}")
            break
        out.write_bytes(data)
        log["calls"] += 1
        log["seconds"] += secs
        log["clips"].append(name)
        log_path.write_text(json.dumps(log, indent=2))
        print(f"ok    {name}  {len(data) // 1024} KB")


if __name__ == "__main__":
    main()
