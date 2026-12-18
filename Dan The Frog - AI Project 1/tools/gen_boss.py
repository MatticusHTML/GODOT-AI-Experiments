"""Makes the Final Boss's portrait, voice lines and victory fanfare.

  python tools/gen_boss.py --only portrait
  python tools/gen_boss.py --only line_1
  python tools/gen_boss.py                 # everything that is missing

Portrait: OpenAI images. Voice: ElevenLabs text-to-speech, then run through ffmpeg
to make it sound like an 8-bit villain. Sounds: ElevenLabs sound generation.
Files that already exist are skipped, and each file is tried ONCE (no retries).
The monologue text itself lives in assets/data/boss.json, so the game's subtitles
and the voice always come from the same words.
"""
import argparse
import base64
import io
import json
import subprocess
import tempfile
import urllib.error
import urllib.request
from pathlib import Path

from PIL import Image

from keys import get_key

ROOT = Path(__file__).resolve().parents[1]
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
VOICE_DIR = ROOT / "assets" / "audio" / "boss"
PORTRAIT = ROOT / "assets" / "portraits" / "final_boss.webp"

PORTRAIT_PROMPT = (
    "Character portrait for a retro 1990s arcade racing game driver select screen. "
    "Head and shoulders, centered, facing the viewer. Painted synthwave illustration, "
    "strong red and purple neon rim lighting, dark night background with soft neon bokeh, "
    "subtle film grain. No text, no letters, no logos, no border. "
    "An entirely fictional cartoonishly imposing supervillain, not resembling any real person "
    "or any existing film character: completely bald, huge broad shoulders, long angular face, "
    "a thin pointed black goatee, one eyebrow arched very high, smug scheming smirk, "
    "grey high-collared mandarin-style jacket, one index finger raised to his lips as if "
    "thinking 'hmm, how delicious', an enormous chunky ring with a glowing green gem on that finger."
)

VOICE_ID = "N2lVS1w4EtoT3dr4eOWO"  # "Callum - Husky Trickster", a stock ElevenLabs voice
EIGHT_BIT = ",".join([
    "aresample=44100",
    "asetrate=44100*0.88", "aresample=44100", "atempo=1.06",  # deeper
    "highpass=f=90", "lowpass=f=6200",
    "acrusher=bits=7:mode=log:aa=0.4:samples=3",              # crunchy, low sample rate
    "tremolo=f=42:d=0.22",                                    # a slight robotic buzz
    "aecho=0.8:0.55:55:0.22",                                 # evil lair echo
    "alimiter=limit=0.9",
])

# name: (seconds, prompt)
SFX = {
    "boss_boost": (2.0, "A monstrous car igniting a nitro boost: deep ominous engine roar with a low demonic growl and rumbling sub bass, dark and threatening, no music"),
    "fanfare": (6.0, "Triumphant 8-bit chiptune victory fanfare for beating the final boss of a retro arcade game, heroic square wave melody ending on a big major chord"),
}


def eleven(url: str, body: dict) -> bytes:
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode(),
        headers={"xi-api-key": get_key("elevenlabs"), "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read()


def to_ogg(mp3: bytes, out: Path, filters: str | None) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "in.mp3"
        src.write_bytes(mp3)
        cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", str(src), "-vn", "-map_metadata", "-1"]
        if filters:
            cmd += ["-af", filters, "-ac", "1"]
        subprocess.run(cmd + ["-c:a", "libvorbis", "-q:a", "4", str(out)], check=True)


def make_portrait() -> None:
    body = json.dumps({"model": "gpt-image-2.6-sunburst", "prompt": PORTRAIT_PROMPT,
                       "size": "1024x1024", "quality": "medium", "n": 1}).encode()
    req = urllib.request.Request(
        "https://api.openai.com/v1/images/generations", data=body,
        headers={"Authorization": "Bearer " + get_key("openai"), "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=240) as resp:
        data = json.load(resp)
    img = Image.open(io.BytesIO(base64.b64decode(data["data"][0]["b64_json"])))
    img.convert("RGB").resize((512, 512), Image.LANCZOS).save(PORTRAIT, "WEBP", quality=82, method=6)


def jobs() -> dict:
    boss = json.loads((ROOT / "assets" / "data" / "boss.json").read_text(encoding="utf-8"))
    out = {"portrait": (PORTRAIT, make_portrait)}
    for name, text in boss["voice"].items():
        path = VOICE_DIR / f"{name}.ogg"
        def make(path=path, text=text):
            audio = eleven(
                f"https://api.elevenlabs.io/v1/text-to-speech/{VOICE_ID}?output_format=mp3_44100_128",
                {"text": text, "model_id": "eleven_multilingual_v2",
                 "voice_settings": {"stability": 0.4, "similarity_boost": 0.75, "style": 0.45}},
            )
            to_ogg(audio, path, EIGHT_BIT)
        out[name] = (path, make)
    for name, (seconds, prompt) in SFX.items():
        path = SFX_DIR / f"{name}.ogg"
        def make(path=path, seconds=seconds, prompt=prompt):
            audio = eleven(
                "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128",
                {"text": prompt, "duration_seconds": seconds,
                 "model_id": "eleven_text_to_sound_v2", "prompt_influence": 0.5},
            )
            to_ogg(audio, path, None)
        out[name] = (path, make)
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", help="e.g. portrait line_1 fanfare")
    args = ap.parse_args()
    VOICE_DIR.mkdir(parents=True, exist_ok=True)
    for name, (path, make) in jobs().items():
        if args.only and name not in args.only:
            continue
        if path.exists():
            print(f"skip  {name} (already exists)", flush=True)
            continue
        try:
            make()
        except urllib.error.HTTPError as e:
            # Status only. Full error messages can echo part of a key.
            print(f"FAIL  {name}  HTTP {e.code}", flush=True)
            continue
        print(f"ok    {name}  {path.stat().st_size // 1024} KB", flush=True)


if __name__ == "__main__":
    main()
