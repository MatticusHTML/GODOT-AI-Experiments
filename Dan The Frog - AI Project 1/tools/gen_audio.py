"""Generates the game's music and sound effects with the ElevenLabs API.

  python tools/gen_audio.py --only click               # one sound effect
  python tools/gen_audio.py --kind sfx                 # all missing sound effects
  python tools/gen_audio.py --kind music               # all missing music tracks

Music comes from POST /v1/music, sound effects from POST /v1/sound-generation.
Files that already exist are skipped. Each file is tried ONCE, with no retries.
"""
import argparse
import json
import subprocess
import tempfile
import urllib.error
import urllib.request
from pathlib import Path

from keys import get_key

ROOT = Path(__file__).resolve().parents[1]
MUSIC_DIR = ROOT / "assets" / "audio" / "music"
SFX_DIR = ROOT / "assets" / "audio" / "sfx"

# name: (seconds, prompt)
MUSIC = {
    "menu_1": (75, "1990s eurodance EDM for an arcade racing game main menu. Instrumental, 132 BPM, bright synth stabs, four-on-the-floor kick, rave piano, energetic and catchy."),
    "menu_2": (75, "1990s trance EDM for a neon racing game menu. Instrumental, 138 BPM, supersaw arpeggios, gated pads, driving bassline, euphoric night city feeling."),
    "menu_3": (75, "1990s techno house EDM for a retro video game menu. Instrumental, 128 BPM, acid 303 bassline, breakbeat fills, orchestra hits, futuristic and fun."),
    "race_1": (95, "R&B hip-hop instrumental for night street racing. 92 BPM, deep 808 bass, crisp snares, smooth Rhodes chords, confident head-nod groove."),
    "race_2": (95, "90s R&B hip-hop beat for a neon highway race. Instrumental, 98 BPM, new jack swing drums, funky synth bass, silky pads, talkbox melody."),
    "race_3": (95, "Dark late-night R&B trap soul instrumental for a racing game. 140 BPM half-time, booming 808s, rolling hi-hats, moody electric piano, atmospheric synths."),
}

# name: (seconds, loop, prompt)
SFX = {
    "click": (0.6, False, "Short retro arcade menu button click, crisp 8-bit synth blip"),
    "engine": (5.0, True, "Steady Japanese inline-four sports car engine running at constant mid-high RPM, heard from behind the car, no gear changes, no music"),
    "scrape": (1.5, False, "Car body scraping hard along a metal highway guardrail, grinding metal and sparks"),
    "crash": (1.2, False, "Two cars bumping into each other at speed, punchy metal thud with plastic crunch"),
    "beep": (0.6, False, "Single racing game countdown beep, low retro synth tone, clean"),
    "go": (1.0, False, "Racing game GO signal, single bright high-pitched retro synth beep, triumphant"),
    "boost": (2.0, False, "Nitrous boost in a sports car, pressurized hiss into a powerful turbo whoosh"),
    "win": (4.0, False, "Victory sting for a 90s arcade racing game, triumphant rising synth fanfare"),
    "lose": (3.0, False, "Defeat sting for a 90s arcade racing game, descending sad synth notes"),
}


def post(url: str, body: dict, key: str) -> bytes:
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode(),
        headers={"xi-api-key": key, "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=300) as resp:
        return resp.read()


def save_ogg(mp3_bytes: bytes, out: Path, quality: int) -> None:
    """Godot loops OGG cleanly, so convert the API's MP3 to OGG Vorbis."""
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "in.mp3"
        src.write_bytes(mp3_bytes)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", str(src),
             "-vn", "-c:a", "libvorbis", "-q:a", str(quality), str(out)],
            check=True,
        )


def make(name: str, key: str, seconds_override: float | None) -> str:
    if name in MUSIC:
        seconds, prompt = MUSIC[name]
        if seconds_override:
            seconds = seconds_override
        out = MUSIC_DIR / f"{name}.ogg"
        url = "https://api.elevenlabs.io/v1/music?output_format=mp3_44100_128"
        body = {"prompt": prompt, "music_length_ms": int(seconds * 1000),
                "model_id": "music_v2_5", "force_instrumental": True}
        quality = 4
    else:
        seconds, loop, prompt = SFX[name]
        out = SFX_DIR / f"{name}.ogg"
        url = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"
        body = {"text": prompt, "duration_seconds": seconds, "loop": loop,
                "model_id": "eleven_text_to_sound_v2", "prompt_influence": 0.5}
        quality = 3

    if out.exists():
        return f"skip  {name} (already exists)"
    try:
        audio = post(url, body, key)
    except urllib.error.HTTPError as e:
        detail = json.loads(e.read().decode() or "{}").get("detail", {})
        status = detail.get("status") if isinstance(detail, dict) else "validation_error"
        return f"FAIL  {name}  HTTP {e.code} {status}"
    except Exception as e:
        return f"FAIL  {name}  {type(e).__name__}"
    save_ogg(audio, out, quality)
    return f"ok    {name}  {out.stat().st_size // 1024} KB"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--kind", choices=["music", "sfx"])
    ap.add_argument("--only", nargs="*", help="names to generate, e.g. click race_1")
    ap.add_argument("--seconds", type=float, help="override music length (for a short test)")
    args = ap.parse_args()

    names = list(MUSIC) + list(SFX)
    if args.kind:
        names = list(MUSIC if args.kind == "music" else SFX)
    if args.only:
        names = [n for n in names if n in args.only]

    MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    key = get_key("elevenlabs")
    for name in names:
        print(make(name, key, args.seconds), flush=True)


if __name__ == "__main__":
    main()
