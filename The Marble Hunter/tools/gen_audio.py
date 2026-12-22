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
from concurrent.futures import ThreadPoolExecutor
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
    # --- the 2026-12-21 rehaul ---
    "jump": (0.6, False, "Small glass marble hopping up, one soft springy pop with a tiny glass ping, cute, short, clean, quiet"),
    "land": (0.5, False, "A single glass marble landing on pavement, one light glassy tap, short, dry"),
    "boost": (0.9, False, "Short soft airy whoosh with a delicate glassy shimmer, a marble speeding up, smooth, gentle, no impact"),
    "bonk": (0.6, False, "A glass marble knocked hard by something heavy, dull glass clonk, short"),
    "pound": (1.6, False, "Two giant fists slamming the ground at once, deep heavy earth thud with a short low rumble"),
    "wave": (1.6, False, "A shockwave rolling outward through the ground, low rippling rumble passing by, no explosion"),
    "sweep": (1.2, False, "A gigantic arm sweeping low across the ground, deep heavy air whoosh, no impact"),
    "leap": (1.4, False, "Huge heavy creature jumping high into the air, strained baby grunt pitched low and a big rush of air"),
    "block": (1.4, False, "A huge hollow wooden toy block crashing on the road and tumbling twice, deep wooden knocks"),
    "crawl": (2.0, True, "Giant baby crawling very fast on a road, heavy bare palms and knees slapping quickly, thumping rhythm"),
    "giggle_a": (2.4, False, "Creepy baby giggle, slowed down, breathy, distant, unsettling, dry recording"),
    "giggle_b": (2.4, False, "Sinister toddler snicker, low pitched and raspy, playful but wrong, dry recording"),
    "giggle_c": (2.4, False, "Eerie baby cooing that turns into a low gurgling chuckle, horror, dry recording"),
    "wake": (3.5, False, "An old music box winds up and plays four slow broken notes, then a deep breath in the dark, horror sting, quiet"),
    "splinter": (1.3, False, "Wooden fence boards snapping and splintering, dry cracks"),
    "window": (1.2, False, "A house window breaking, glass falling on a wooden floor"),
    "tree": (1.8, False, "A tree trunk cracking and falling over with rustling leaves"),
    "metal": (1.2, False, "A car body crushed, crunching metal and a small glass tinkle"),
    "alarm": (5.0, False, "A car alarm honking down the street at night, distant, echoing"),
    "hydrant": (4.0, True, "Water spraying out of a broken fire hydrant, steady hiss and splashing"),
    "tick": (0.5, False, "One tiny wooden toy click, user interface tick, very short, soft"),
    "choose": (1.0, False, "Glass marble dropping into a velvet pouch with a warm little chime, menu confirm"),
    "magic": (2.6, False, "Magic sparkle swirl, glassy twinkling rising and settling with one soft music box note, mysterious"),
}

MUSIC = {
    "menu_music": (72000, "Spooky slow lullaby for a horror game title screen. A detuned antique music box plays a simple sad melody in A minor in 3/4 at 72 bpm, soft celesta echoes, a very quiet low cello drone, faint breathy choir pads far away, gentle vinyl hiss. Sparse, calm, eerie, childlike, quiet dynamics from start to end, no drums, no loud hits, no vocals, no sudden changes, ends the way it begins so it can loop."),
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


def make_music(name: str, key: str) -> str:
    ms, prompt = MUSIC[name]
    out = OUT_DIR / f"{name}.mp3"
    if out.exists():
        return f"skip  {name} (already exists)"
    try:
        audio = request("https://api.elevenlabs.io/v1/music?output_format=mp3_44100_128", key,
                        {"prompt": prompt, "music_length_ms": ms, "model_id": "music_v1"})
    except urllib.error.HTTPError as e:
        return f"FAIL  {name}  HTTP {e.code} {e.read().decode(errors='replace')[:200]}"
    except Exception as e:
        return f"FAIL  {name}  {type(e).__name__}"
    out.write_bytes(audio)
    return f"ok    {name}  {len(audio) // 1024} KB  ({ms // 1000}s, credits: {last_cost or 'not reported'})"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", help="names to make, e.g. crunch laugh")
    ap.add_argument("--list", action="store_true", help="show the sounds and exit")
    args = ap.parse_args()

    if args.list:
        for n, (s, loop, p) in SFX.items():
            print(f"{n:10} {s:5}s {'loop' if loop else '    '}  {p}")
        return

    names = [n for n in [*SFX, *MUSIC] if not args.only or n in args.only]
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    key = get_key()
    before = credits_used(key)
    with ThreadPoolExecutor(3) as pool:
        for line in pool.map(lambda n: make_music(n, key) if n in MUSIC else make(n, key), names):
            print(line, flush=True)
    after = credits_used(key)
    if before and after and before[0] is not None and after[0] is not None:
        print(f"credits used this run: {after[0] - before[0]}  (account total {after[0]} of {after[1]})")
    else:
        print("credits used: could not read the account balance with this key")


if __name__ == "__main__":
    main()
