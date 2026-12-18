"""Free, local quality check of the shipped banter clips (no speech-to-text, nothing paid):
for a random sample, compares loudness and peak of the original and the shipped clip, makes sure the clip decodes,
and that no tags or encoder names are left inside the file.   python check_shipped_audio.py <project folder> [sample size]"""
import json, random, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

BANTER = Path(__file__).resolve().parent.parent
PROJECT = Path(sys.argv[1]).resolve()
N = int(sys.argv[2]) if len(sys.argv) > 2 else 60


def measure(p: Path):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(p), "-af", "ebur128=peak=true", "-f", "null", "-"],
                       capture_output=True, text=True, creationflags=0x00004000)
    out = r.stderr
    lufs = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", out)[-1])
    peak = float(re.findall(r"Peak:\s+(-?[\d.]+) dBFS", out)[-1])
    return lufs, peak, r.returncode


rows = [r for r in json.loads((BANTER / "lines.json").read_text(encoding="utf-8"))["lines"] if r["trigger"] != "boss_stun"]
random.Random(11).shuffle(rows)
sample = rows[:N]
# make sure the 8-bit boss voice is in the sample too
sample += [r for r in rows if r["speaker"] == "boss"][:6]


def check(r):
    new = PROJECT / "assets" / "audio" / "banter" / r["speaker"] / (r["id"] + ".ogg")
    a = measure(BANTER / r["file"])
    b = measure(new)
    raw = new.read_bytes()
    clean = b"Lavf" not in raw and b"Lavc" not in raw and b"ffmpeg" not in raw.lower() and b"ENCODER" not in raw
    return r["id"], a, b, clean


worst_lufs = 0.0
bad = []
with ThreadPoolExecutor(max_workers=6) as pool:
    for id_, a, b, clean in pool.map(check, sample):
        d = b[0] - a[0]
        worst_lufs = max(worst_lufs, abs(d))
        if abs(d) > 0.5 or b[2] != 0 or not clean or b[1] > -0.5:
            bad.append((id_, round(d, 2), a[1], b[1], clean))
peaks = []
print("clips checked:", len(sample))
print("largest loudness change (LU):", round(worst_lufs, 2))
print("problems:", bad if bad else "none")
