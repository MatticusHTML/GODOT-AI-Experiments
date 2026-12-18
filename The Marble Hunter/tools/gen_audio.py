"""Makes the game's sound effects. The game itself never runs this.

  python tools/gen_audio.py --only crunch      # one sound (try this first)
  python tools/gen_audio.py                    # every sound that is still missing
  python tools/gen_audio.py --list             # show names, lengths and prompts

Files that already exist are skipped (delete one to remake it).
Each file is tried ONCE, with no retries, so a failure never silently burns credits.
Running this spends API credits; the script prints how many each call used.
"""
import argparse
import json
import urllib.error
import urllib.request
from pathlib import Path

from keys import get_key

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "assets" / "audio"
last_cost = None  # credits the service says the last call cost (from a response header)

# name: (seconds, loop, prompt)
SFX = {
    "crunch": (2.0, False, "A giant hand crushing a glass marble: one loud sharp crack, then glass shattering and tinkling shards falling, cinematic horror sound effect"),
    "break": (2.5, False, "A huge brick wall and wooden house collapsing, heavy bricks crashing and crumbling, timber splintering, deep dramatic impact and rumble"),
    "debris": (1.2, False, "Bricks, rubble and wood pieces tumbling and clattering on the ground after a collapse"),
    "stomp": (1.2, False, "A giant monster's heavy footstep, deep ground-shaking thud with a low rumble and rattling debris"),
    "laugh": (4.0, False, "A creepy giant toddler monster laughing, deep distorted baby giggle echoing, eerie horror, pitched low"),
    "wail": (3.0, False, "A terrifying giant baby monster wailing and screaming, distorted horror roar, echoing"),
    "swat": (1.0, False, "A massive arm swinging down through the air, deep whoosh followed by a heavy slam"),
    "ambience": (15.0, True, "Dark eerie suburban neighborhood at night, low horror drone, distant wind, faint creaks, unsettling quiet atmosphere"),
    "heartbeat": (3.0, True, "A slow heavy heartbeat, deep thump thump, tense horror, steady"),
    "gameover": (3.5, False, "Dark horror sting, descending dissonant strings and a deep low boom, game over"),
    "roll": (3.0, True, "A glass marble rolling on a hard pavement, smooth continuous rolling rumble, no voices"),
}


def request(url: str, key: str, body: dict | None = None) -> bytes:
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"xi-api-key": key, "Content-Type": "application/json"},
    )
    global last_cost
    with urllib.request.urlopen(req, timeout=300) as resp:
        last_cost = resp.headers.get("character-cost")
        return resp.read()


def credits_used(key: str):
    """Returns (used, limit) or None if the key may not read its account."""
    try:
        info = json.loads(request("https://api.elevenlabs.io/v1/user/subscription", key))
        return info.get("character_count"), info.get("character_limit")
    except Exception:
        return None


def make(name: str, key: str) -> str:
    seconds, loop, prompt = SFX[name]
    out = OUT_DIR / f"{name}.mp3"
    if out.exists():
        return f"skip  {name} (already exists)"
    url = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"
    body = {"text": prompt, "duration_seconds": seconds, "loop": loop,
            "model_id": "eleven_text_to_sound_v2", "prompt_influence": 0.5}
    try:
        audio = request(url, key, body)
    except urllib.error.HTTPError as e:
        try:
            detail = json.loads(e.read().decode() or "{}").get("detail", {})
        except Exception:
            detail = {}
        status = detail.get("status") if isinstance(detail, dict) else "validation_error"
        return f"FAIL  {name}  HTTP {e.code} {status}"
    except Exception as e:
        return f"FAIL  {name}  {type(e).__name__}"
    out.write_bytes(audio)
    return f"ok    {name}  {len(audio) // 1024} KB  ({seconds}s, credits: {last_cost or 'not reported'})"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", help="names to make, e.g. crunch laugh")
    ap.add_argument("--list", action="store_true", help="show the sounds and exit")
    args = ap.parse_args()

    if args.list:
        for n, (s, loop, p) in SFX.items():
            print(f"{n:10} {s:5}s {'loop' if loop else '    '}  {p}")
        return

    names = [n for n in SFX if not args.only or n in args.only]
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    key = get_key()
    before = credits_used(key)
    for name in names:
        print(make(name, key), flush=True)
    after = credits_used(key)
    if before and after and before[0] is not None and after[0] is not None:
        print(f"credits used this run: {after[0] - before[0]}  (account total {after[0]} of {after[1]})")
    else:
        print("credits used: could not read the account balance with this key")


if __name__ == "__main__":
    main()
