"""Records (or collects) every line of Commercial 2 and cleans it up. Each new line is tried ONCE.

  python commercial/v2/make_voices_v2.py [--only d2 v1]      (clips that already exist are skipped)

Raw takes live in Commercial/v2/voice_raw/, cleaned clips in Commercial/v2/voice_clips/ (outside the game).
Lines marked "banter" in script_v2.json reuse an existing game clip (free). Cleaning: silence trimmed, light
compression, volume matched (-19 LUFS like the game's own banter), and ALL metadata removed.
Prints only counts and ids, never keys or messages.
"""
import argparse, json, subprocess, sys, urllib.error, urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from keys import get_key  # noqa: E402

V2 = ROOT.parent / "Commercial" / "v2"
assert V2.is_dir(), V2
RAW, OUT = V2 / "voice_raw", V2 / "voice_clips"
RAW.mkdir(exist_ok=True); OUT.mkdir(exist_ok=True)
TRIM = "silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.05,areverse," \
       "silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.12,areverse"
CLEAN = "highpass=f=70,acompressor=threshold=-20dB:ratio=3:attack=5:release=80,alimiter=limit=0.92"


def speak(voice: str, text: str, settings: bool) -> bytes:
    body = {"text": text, "model_id": "eleven_v4"}
    if settings:   # the same settings the game's banter clips were recorded with
        body["voice_settings"] = {"stability": 0.4, "similarity_boost": 0.75, "style": 0.45}
    req = urllib.request.Request(f"https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=mp3_44100_128",
                                 data=json.dumps(body).encode(), headers={"xi-api-key": get_key("elevenlabs"), "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read()


def main() -> None:
    ap = argparse.ArgumentParser(); ap.add_argument("--only", nargs="*")
    args = ap.parse_args()
    script = json.loads((HERE / "script_v2.json").read_text(encoding="utf-8"))
    banter = {r["id"]: r for r in json.loads((ROOT / "banter" / "lines.json").read_text(encoding="utf-8"))["lines"]}
    timings, spent = {}, 0
    for line in script["lines"]:
        cast = script["cast"][line["who"]]
        raw = RAW / f"{line['id']}_{line['who']}.mp3"
        wav = OUT / f"{line['id']}_{line['who']}.wav"
        if "banter" in line:
            row = banter[line["banter"]]
            raw = ROOT / "banter" / row["file"]
        elif not raw.exists() and (not args.only or line["id"] in args.only):
            try:
                raw.write_bytes(speak(cast["voice"], line["say"], line["who"] != "host"))
                spent += len(line["say"]); print("recorded", line["id"], flush=True)
            except urllib.error.HTTPError as e:
                print("FAIL", line["id"], "HTTP", e.code, flush=True); continue
        if raw.exists() and (not wav.exists() or (args.only and line["id"] in args.only)):
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(raw), "-vn", "-map_metadata", "-1", "-af",
                            TRIM + "," + CLEAN + ",loudnorm=I=-19:TP=-2:LRA=7", "-ar", "44100", "-ac", "1", str(wav)], check=True)
        if wav.exists():
            sec = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(wav)], capture_output=True, text=True).stdout)
            timings[line["id"]] = round(sec, 3)
    (HERE / "timings_v2.json").write_text(json.dumps(timings, indent=1), encoding="utf-8")
    print("characters sent to the voice service this run:", spent)
    host = sum(t for i, t in timings.items() if i.startswith("h") and i[1:].isdigit())
    other = sum(timings.values()) - host
    print(f"speaking time: host {host:.1f} s, everyone else {other:.1f} s -> host share {100 * host / max(host + other, 0.01):.0f} %")


if __name__ == "__main__":
    main()
