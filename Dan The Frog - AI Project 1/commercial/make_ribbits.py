"""Makes five frog-croak sound effects to choose from, plus one preview file that plays them in order.

  python commercial/make_ribbits.py [--only 3 5]      (skips clips that already exist)

These are real frog sounds, not a voice saying "ribbit". Each is generated once, trimmed of
silence, brought to the same loudness, and saved as a plain 16-bit WAV with no tags.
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

OUT = Path(__file__).resolve().parents[2] / "Commercial" / "ribbit_options"
RAW = Path.home() / "AppData" / "Local" / "Temp" / "claude" / "s" / "516599926442" / "scratchpad" / "ribbit_raw"  # untouched downloads (not for the repo)

# number: (file name, seconds, how it should sound)
OPTIONS = {
    1: ("deep_croak", 1.2, "One very low pitched, bass heavy frog croak, a large frog's guttural deep rrrrribbit, low frequency and chesty, dry and close, no background noise"),
    2: ("double_croak", 1.6, "A frog giving two quick croaks in a row, ribbit ribbit, medium pitch, real frog sound, dry, no background noise"),
    3: ("tree_frog", 0.9, "A tiny tree frog, one short high pitched chirpy croak, cute and bright, real frog sound, no background noise"),
    4: ("bullfrog", 1.6, "A huge bullfrog booming one very deep resonant bwooop call, real bullfrog sound, no background noise"),
    5: ("swamp_wet", 2.0, "A wet throaty swamp frog croak with a slight echo, one croak, humid and slimy, real frog sound"),
}
TARGET_MEAN_DB = -20.0   # every clip is brought to this average loudness
TRIM = ("silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.03,areverse,"
        "silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.06,areverse")
CLEAN = ["-fflags", "+bitexact", "-flags:a", "+bitexact", "-map_metadata", "-1", "-c:a", "pcm_s16le", "-ar", "44100", "-ac", "2"]


def mean_db(path: Path) -> float:
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(path), "-af", "volumedetect", "-f", "null", "-"],
                         capture_output=True, text=True).stderr
    return float([l for l in out.splitlines() if "mean_volume" in l][0].split(":")[1].replace("dB", ""))


def make(number: int) -> Path:
    name, seconds, prompt = OPTIONS[number]
    path = OUT / f"ribbit_{number}_{name}.wav"
    if path.exists():
        return path
    body = {"text": prompt, "duration_seconds": seconds, "model_id": "eleven_text_to_sound_v2", "prompt_influence": 0.6}
    req = urllib.request.Request("https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128",
                                 data=json.dumps(body).encode(),
                                 headers={"xi-api-key": get_key("elevenlabs"), "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as resp:
        audio = resp.read()
    with tempfile.TemporaryDirectory() as tmp:
        raw, trimmed = Path(tmp) / "raw.mp3", Path(tmp) / "trimmed.wav"
        raw.write_bytes(audio)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(raw), "-af", TRIM, *CLEAN, str(trimmed)], check=True)
        gain = TARGET_MEAN_DB - mean_db(trimmed)
        length = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(trimmed)],
                                      capture_output=True, text=True).stdout)
        # Loudness match, a safety limiter, and a 15 ms fade on the very end so it never clicks.
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(trimmed),
                        "-af", f"volume={gain:.2f}dB,alimiter=limit=0.84:level=disabled,afade=t=out:st={max(length - 0.015, 0):.3f}:d=0.015",
                        *CLEAN, str(path)], check=True)
        RAW.mkdir(parents=True, exist_ok=True)
        (RAW / f"ribbit_{number}_{name}.mp3").write_bytes(audio)  # kept outside the repo, so a re-level never needs another download
    return path


def preview(paths: list[Path]) -> None:
    """All five in a row, each followed by a short stretch of silence, in number order."""
    inputs, parts = [], []
    for i, p in enumerate(paths):
        inputs += ["-i", str(p)]
        parts.append(f"[{i}:a]apad=pad_dur=0.9[a{i}]")
    chain = ";".join(parts) + ";" + "".join(f"[a{i}]" for i in range(len(paths))) + f"concat=n={len(paths)}:v=0:a=1[out]"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *inputs, "-filter_complex", chain, "-map", "[out]", *CLEAN,
                    str(OUT / "ribbit_options_preview.wav")], check=True)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", type=int)
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    paths = []
    for n in OPTIONS:
        if args.only and n not in args.only:
            paths.append(OUT / f"ribbit_{n}_{OPTIONS[n][0]}.wav")
            continue
        try:
            paths.append(make(n))
            print(f"ok    {n}  {paths[-1].name}", flush=True)
        except urllib.error.HTTPError as e:
            print(f"FAIL  {n}  HTTP {e.code}", flush=True)  # status only
    if all(p.exists() for p in paths):
        preview(paths)
        print("ok    preview")


if __name__ == "__main__":
    main()
