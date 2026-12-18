"""Free checks on EVERY clip (no network, no credits): exists, decodes, not silent, not clipped, length, loudness, no metadata tags.

  python build/local_check.py
Writes _checks/local_report.json and prints a per-driver summary plus anything flagged.
"""
import json
import re
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SR = 44100
TARGET = -19.4


def analyse(r: dict) -> dict:
    p = ROOT / r["file"]
    out = {"id": r["id"], "speaker": r["speaker"], "flags": []}
    if not p.exists():
        out["flags"].append("missing")
        return out
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(p), "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], capture_output=True).stdout
    x = np.frombuffer(raw, dtype=np.float32)
    if len(x) == 0:
        out["flags"].append("does not decode")
        return out
    ebu = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(p), "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True).stderr
    lufs = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", ebu)[-1])
    tags = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format_tags", "-of", "csv=p=0", str(p)], capture_output=True, text=True).stdout.strip()
    d = len(x) / SR
    peak = 20 * np.log10(max(float(np.abs(x).max()), 1e-9))
    rms = 20 * np.log10(max(float(np.sqrt(np.mean(x ** 2))), 1e-9))
    out.update(seconds=round(d, 2), peak=round(peak, 1), rms=round(rms, 1), lufs=round(lufs, 1))
    if d < 0.4: out["flags"].append("very short")
    if d > 5.5: out["flags"].append(f"long {d:.1f}s")
    if peak > -0.5: out["flags"].append("clipping risk")
    if rms < -45: out["flags"].append("silent")
    if abs(lufs - TARGET) > 1.0: out["flags"].append(f"loudness {lufs:.1f}")
    if tags: out["flags"].append("has metadata tags")
    return out


def main() -> None:
    rows = json.loads((ROOT / "lines.json").read_text(encoding="utf-8"))["lines"]
    with ThreadPoolExecutor(max_workers=4) as pool:
        res = list(pool.map(analyse, rows))
    (ROOT / "_checks").mkdir(exist_ok=True)
    (ROOT / "_checks" / "local_report.json").write_text(json.dumps(res, indent=1), encoding="utf-8")
    ok = [r for r in res if "lufs" in r]
    print(f"clips checked: {len(res)} | decoded and measured: {len(ok)}")
    print(f"loudness: mean {np.mean([r['lufs'] for r in ok]):.2f} LUFS, min {min(r['lufs'] for r in ok):.1f}, max {max(r['lufs'] for r in ok):.1f}")
    print(f"length: {min(r['seconds'] for r in ok):.2f} to {max(r['seconds'] for r in ok):.2f} s, mean {np.mean([r['seconds'] for r in ok]):.2f}")
    print(f"highest peak: {max(r['peak'] for r in ok):.1f} dBFS")
    flagged = [r for r in res if r["flags"]]
    print(f"flagged: {len(flagged)}")
    for r in flagged[:40]:
        print("  ", r["id"], r["flags"])


if __name__ == "__main__":
    main()
