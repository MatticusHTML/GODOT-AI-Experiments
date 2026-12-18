"""Checks the recorded banter: exists, plays, not silent, not clipped, length, loudness, words heard, no tags spoken.

  python build/check_audio.py [--only id id ...] [--files path ...]

Speech-to-text runs once per speaker on all that speaker's clips joined with gaps (a handful of requests in total),
then the words are matched back to each clip by time.  Writes _checks/report.json.
"""
import argparse
import json
import re
import subprocess
import sys
import tempfile
import urllib.request
import uuid
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT.parent / "tools"))
from keys import get_key  # noqa: E402

SR = 44100
GAP = 1.2


def words(s: str) -> list[str]:
    return re.findall(r"[a-z0-9']+", s.lower().replace("...", " "))


def load(path: Path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                         capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32)


def lufs(path: Path) -> float:
    out = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128", "-f", "null", "-"],
                         capture_output=True, text=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", out)[-1])


def transcribe(wav: Path) -> list[dict]:
    b = uuid.uuid4().hex
    def field(name, value):
        return f'--{b}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n{value}\r\n'.encode()
    body = b"".join([field("model_id", "scribe_v1"), field("timestamps_granularity", "word"), field("tag_audio_events", "false"),
                     field("language_code", "eng"),
                     f'--{b}\r\nContent-Disposition: form-data; name="file"; filename="a.wav"\r\nContent-Type: audio/wav\r\n\r\n'.encode(),
                     wav.read_bytes(), f"\r\n--{b}--\r\n".encode()])
    req = urllib.request.Request("https://api.elevenlabs.io/v1/speech-to-text", data=body,
                                 headers={"xi-api-key": get_key("elevenlabs"), "Content-Type": f"multipart/form-data; boundary={b}"})
    return [w for w in json.load(urllib.request.urlopen(req, timeout=300))["words"] if w.get("type") == "word"]


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--no-stt", action="store_true")
    args = ap.parse_args()
    data = json.loads((ROOT / "lines.json").read_text(encoding="utf-8"))
    rows = [r for r in data["lines"] if (ROOT / r["file"]).exists() and (not args.only or r["id"] in args.only)]
    report = {}
    for r in rows:
        p = ROOT / r["file"]
        x = load(p)
        dur = len(x) / SR
        peak = 20 * np.log10(max(float(np.abs(x).max()), 1e-9))
        rms = 20 * np.log10(max(float(np.sqrt(np.mean(x ** 2))), 1e-9))
        report[r["id"]] = {"speaker": r["speaker"], "seconds": round(dur, 2), "peak_db": round(peak, 1), "rms_db": round(rms, 1),
                           "lufs": round(lufs(p), 1), "flags": []}
        f = report[r["id"]]["flags"]
        if dur < 0.4: f.append("very short")
        if dur > 5.0: f.append("longer than 5 s")
        if peak > -0.5: f.append("clipping risk")
        if rms < -45: f.append("silent")

    if not args.no_stt:
        for speaker in {r["speaker"] for r in rows}:
            mine = [r for r in rows if r["speaker"] == speaker]
            parts, starts, t = [], [], 0.0
            for r in mine:
                x = load(ROOT / r["file"])
                starts.append(t)
                parts += [x, np.zeros(int(GAP * SR), dtype=np.float32)]
                t += len(x) / SR + GAP
            joined = np.concatenate(parts)
            with tempfile.TemporaryDirectory() as tmp:
                wav = Path(tmp) / "all.wav"
                subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", str(wav)],
                               input=joined.tobytes(), check=True)
                heard = transcribe(wav)
            for i, r in enumerate(mine):
                lo, hi = starts[i] - 0.3, starts[i] + len(load(ROOT / r["file"])) / SR + 0.6
                got = [w["text"].lower().strip(".,!?\"'") for w in heard if lo <= w["start"] < hi]
                gotset = set(words(" ".join(got)))
                want = words(r["subtitle_text"])
                hit = sum(1 for w in want if w in gotset)
                tags = {w for t in re.findall(r"\[([^\]]*)\]", r["text"]) for w in words(t)}
                spoken_tags = sorted(w for w in tags if w in gotset and w not in want)
                rec = report[r["id"]]
                rec["heard"] = " ".join(got)
                rec["word_recall"] = round(hit / max(len(want), 1), 2)
                if rec["word_recall"] < 0.7: rec["flags"].append("words not clearly heard")
                if spoken_tags: rec["flags"].append("TAG SPOKEN: " + ",".join(spoken_tags))

    out = ROOT / "_checks"
    out.mkdir(exist_ok=True)
    (out / "report.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
    bad = {k: v for k, v in report.items() if v["flags"]}
    for k, v in report.items():
        print(f"{k:34} {v['seconds']:5.2f}s peak {v['peak_db']:6.1f} lufs {v['lufs']:6.1f} recall {v.get('word_recall', '-')}  {v['flags'] or ''}  | {v.get('heard', '')}")
    print(f"\nclips checked: {len(report)}  flagged: {len(bad)}")


if __name__ == "__main__":
    main()
