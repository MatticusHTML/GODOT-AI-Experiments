"""Records every line in commercial/script.json and writes the clips plus timings.

  python commercial/make_voices.py [--only d1 v2]     (skips clips that already exist)

Clips go to the commercial output folder (outside the game). Each line is tried ONCE.
Then every clip is cleaned up with ffmpeg: leading/trailing silence trimmed, volumes
matched, and all metadata removed. The Final Boss gets the same 8-bit treatment as in the game.
"""
import argparse
import json
import re
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from keys import get_key  # noqa: E402

HERE = Path(__file__).resolve().parent
COMMERCIAL = Path(__file__).resolve().parents[2] / "Commercial"   # the one place this folder is spelled out
assert COMMERCIAL.is_dir(), f"Commercial folder not found at {COMMERCIAL}"   # never create a mistyped sibling folder
OUT = COMMERCIAL / "voice_clips"

EIGHT_BIT = ",".join([
    "aresample=44100", "asetrate=44100*0.88", "aresample=44100", "atempo=1.06",
    "highpass=f=90", "lowpass=f=6200",
    "acrusher=bits=7:mode=log:aa=0.4:samples=3", "tremolo=f=42:d=0.22",
    "aecho=0.8:0.55:55:0.22", "alimiter=limit=0.9",
])
CLEAN = ",".join(["highpass=f=70", "acompressor=threshold=-20dB:ratio=3:attack=5:release=80",
                  "alimiter=limit=0.92"])
TRIM = "silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.05,areverse," \
       "silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.12,areverse"


def speak(voice: str, model: str, text: str) -> bytes:
    body = {"text": text, "model_id": model}
    if model != "eleven_v3":
        body["voice_settings"] = {"stability": 0.4, "similarity_boost": 0.75, "style": 0.45}
    req = urllib.request.Request(
        f"https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=mp3_44100_128",
        data=json.dumps(body).encode(),
        headers={"xi-api-key": get_key("elevenlabs"), "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*")
    args = ap.parse_args()
    script = json.loads((HERE / "script.json").read_text(encoding="utf-8"))
    OUT.mkdir(parents=True, exist_ok=True)
    timings = {}
    for line in script["lines"]:
        cast = script["cast"][line["who"]]
        path = OUT / f"{line['id']}_{line['who']}.wav"
        if (not args.only or line["id"] in args.only) and not path.exists():
            try:
                audio = speak(cast["voice"], cast["model"], line["say"])
            except urllib.error.HTTPError as e:
                print(f"FAIL  {line['id']}  HTTP {e.code}", flush=True)  # status only, never the message
                continue
            with tempfile.TemporaryDirectory() as tmp:
                raw = Path(tmp) / "in.mp3"
                raw.write_bytes(audio)
                chain = (EIGHT_BIT if cast["eight_bit"] else CLEAN)
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(raw), "-vn", "-map_metadata", "-1",
                                "-af", TRIM + "," + chain + ",loudnorm=I=-19:TP=-2:LRA=7", "-ar", "44100", "-ac", "1", str(path)], check=True)
            print(f"ok    {line['id']}", flush=True)
        if path.exists():
            seconds = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
                                           capture_output=True, text=True).stdout)
            timings[line["id"]] = round(seconds, 3)
    (HERE / "timings.json").write_text(json.dumps(timings, indent=1), encoding="utf-8")
    print("clip lengths:", timings)


if __name__ == "__main__":
    main()
