"""Makes the commercial's music track and sound hits. Each is tried ONCE; existing files are skipped.

  python commercial/make_sound.py [--only music hit]
"""
import argparse
import json
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from keys import get_key  # noqa: E402

COMMERCIAL = Path(__file__).resolve().parents[2] / "Commercial"   # the one place this folder is spelled out
assert COMMERCIAL.is_dir(), f"Commercial folder not found at {COMMERCIAL}"   # never create a mistyped sibling folder
OUT = COMMERCIAL / "sound"

MUSIC = ("Instrumental retro synthwave trailer music with a hip-hop beat drop, 120 BPM, 63 seconds. "
         "0 to 4 seconds: a dark cinematic riser and filtered pad building tension toward a huge drop. "
         "4 seconds: the drop, with a punchy 808 kick, snappy snare and claps, a deep rolling synth bass and bright 80s arpeggios, energetic and driving. "
         "Keep that groove through the middle with small fills every 8 beats. "
         "Around 42 seconds the track turns dark and menacing with a low brooding synth and heavy half-time drums. "
         "Around 52 seconds it explodes back into a heroic full-power finish and ends on one big final hit.")

SFX = {
    "logo_sting": (4.0, "A neon sign powering on: crackling electric buzz and flicker, a rising synth sweep, then a huge cinematic impact hit with a bright shimmering tail, retro 80s synthwave"),
    "whoosh": (0.9, "Fast cinematic whoosh transition, short airy swish, clean"),
    "hit": (1.6, "Deep cinematic impact boom with sub bass and a short reverb tail, trailer hit"),
    "ribbit": (0.9, "A single cartoon frog ribbit, cute and funny"),
}


def post(url: str, body: dict) -> bytes:
    req = urllib.request.Request(url, data=json.dumps(body).encode(),
                                 headers={"xi-api-key": get_key("elevenlabs"), "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=300) as resp:
        return resp.read()


def to_ogg_and_wav(mp3: bytes, name: str) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "in.mp3"
        src.write_bytes(mp3)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(src), "-vn", "-map_metadata", "-1",
                        "-ar", "44100", "-ac", "2", str(OUT / f"{name}.wav")], check=True)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*")
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = {"music": ("music", {"prompt": MUSIC, "music_length_ms": 63000, "model_id": "music_v2_5", "force_instrumental": True},
                      "https://api.elevenlabs.io/v1/music?output_format=mp3_44100_128")}
    for name, (seconds, text) in SFX.items():
        jobs[name] = (name, {"text": text, "duration_seconds": seconds, "model_id": "eleven_text_to_sound_v2", "prompt_influence": 0.5},
                      "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128")
    for name, (_, body, url) in jobs.items():
        if args.only and name not in args.only:
            continue
        if (OUT / f"{name}.wav").exists():
            print(f"skip  {name}")
            continue
        try:
            to_ogg_and_wav(post(url, body), name)
        except urllib.error.HTTPError as e:
            print(f"FAIL  {name}  HTTP {e.code}")  # status only
            continue
        print(f"ok    {name}")


if __name__ == "__main__":
    main()
