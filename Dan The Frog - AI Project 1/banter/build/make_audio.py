"""Records the banter lines. Every line is requested ONCE; a hard character cap stops the job if it would be exceeded.

  python build/make_audio.py --tests                 one line per voice (plus a Boss model comparison)
  python build/make_audio.py --all                   everything that does not exist yet
  python build/make_audio.py --stage A --probe       ONE line per new voice (a cheap voice check)
  python build/make_audio.py --stage A               all stage-A lines that do not exist yet
  python build/make_audio.py --stage B               all stage-B lines that do not exist yet
  python build/make_audio.py --redo id1 id2          delete + record those lines again (logged)

Clips are trimmed, cleaned, leveled to one shared loudness and saved as small mono mp3 files with
no metadata. The untouched downloads are kept OUTSIDE the project (scratchpad) in case a re-level is needed.
No key is ever written anywhere.
"""
import argparse
import json
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT.parent / "tools"))   # read-only: only get_key() is used
from keys import get_key  # noqa: E402

CAP = 70000          # whole-folder safety cap; the real brake is the account balance, checked after every batch
LOG = ROOT / "spend_log.txt"
RAW = Path.home() / "AppData" / "Local" / "Temp" / "claude" / "s" / "516599926442" / "scratchpad" / "banter_raw"
TARGET_LUFS = -19.0
MODEL_FILE = HERE / "model.txt"

# The same processing the game and the commercial use for the villain, and for everyone else.
EIGHT_BIT = ",".join([
    "aresample=44100", "asetrate=44100*0.88", "aresample=44100", "atempo=1.06",
    "highpass=f=90", "lowpass=f=6200",
    "acrusher=bits=7:mode=log:aa=0.4:samples=3", "tremolo=f=42:d=0.22",
    "aecho=0.8:0.55:55:0.22", "alimiter=limit=0.9",
])
CLEAN = ",".join(["highpass=f=70", "acompressor=threshold=-20dB:ratio=3:attack=5:release=80", "alimiter=limit=0.92"])
TRIM = ("silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.04,areverse,"
        "silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.10,areverse")


def spent() -> int:
    total = 0
    if LOG.exists():
        for row in LOG.read_text(encoding="utf-8").splitlines():
            m = re.match(r"^\S+ \| (\S+) \| (\S+) \| chars=(\d+)", row)
            if m:
                total += int(m.group(3))
    return total


def log(line_id: str, model: str, chars: int, billed: str, note: str = "") -> int:
    total = spent() + chars
    with LOG.open("a", encoding="utf-8") as f:
        f.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S')} | {line_id} | {model} | chars={chars} | billed={billed} | running_total={total} | cap={CAP} {note}\n")
    return total


def speak(voice: str, model: str, text: str) -> tuple[bytes, str]:
    body = {"text": text, "model_id": model}
    if model == "eleven_multilingual_v2":
        body["voice_settings"] = {"stability": 0.4, "similarity_boost": 0.75, "style": 0.45}
    req = urllib.request.Request(
        f"https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=mp3_44100_128",
        data=json.dumps(body).encode(),
        headers={"xi-api-key": get_key("elevenlabs"), "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read(), resp.headers.get("x-character-count", "?")


def lufs(path: Path) -> float:
    out = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128", "-f", "null", "-"],
                         capture_output=True, text=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", out)[-1])


def voice_fx(fx: dict | None) -> str:
    """A gentle pitch / tempo / wobble for the few drivers that have to share a stock voice."""
    if not fx:
        return ""
    parts = []
    if fx.get("pitch"):
        r = 2 ** (fx["pitch"] / 12)
        parts += [f"asetrate=44100*{r:.5f}", "aresample=44100", f"atempo={1 / r:.5f}"]
    if fx.get("tempo"):
        parts.append(f"atempo={fx['tempo']}")
    if fx.get("tremolo"):
        parts.append(f"tremolo=f={fx['tremolo'][0]}:d={fx['tremolo'][1]}")
    return "," + ",".join(parts) if parts else ""


def process(raw_mp3: Path, dest: Path, eight_bit: bool, fx: dict | None = None) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        shaped = Path(tmp) / "shaped.wav"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(raw_mp3), "-vn", "-map_metadata", "-1",
                        "-af", TRIM + "," + (EIGHT_BIT if eight_bit else CLEAN) + voice_fx(fx), "-ar", "44100", "-ac", "1", str(shaped)], check=True)
        gain = TARGET_LUFS - lufs(shaped)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(shaped), "-af",
                        f"volume={gain:.2f}dB,alimiter=limit=0.89:level=disabled",
                        "-c:a", "libmp3lame", "-b:a", "96k", "-ar", "44100", "-ac", "1",
                        "-map_metadata", "-1", "-id3v2_version", "0", "-write_id3v1", "0", "-fflags", "+bitexact", str(dest)], check=True)


def record(row: dict, cast: dict, model: str, dest: Path | None = None, tag: str = "") -> bool:
    chars = len(row["text"])
    if spent() + chars > CAP:
        print(f"STOP  cap would be exceeded by {row['id']} ({spent()} + {chars} > {CAP})", flush=True)
        return False
    voice = cast[row["speaker"]]
    text = row["text"] if model != "eleven_multilingual_v2" else row["subtitle_text"]   # the older model reads tags aloud
    chars = len(text)
    try:
        audio, billed = speak(voice["voice"], model, text)
    except urllib.error.HTTPError as e:
        detail = ""
        try:
            detail = str(json.loads(e.read()).get("detail", {}).get("status", ""))
        except Exception:
            pass
        log(row["id"], model, chars, "FAILED", f"http={e.code} {detail}")
        print(f"FAIL  {row['id']}  HTTP {e.code} {detail}", flush=True)
        return False
    log(row["id"], model, chars, billed, tag)
    RAW.mkdir(parents=True, exist_ok=True)
    raw = RAW / f"{row['id']}{tag}.{model}.mp3"
    raw.write_bytes(audio)
    process(raw, dest or (ROOT / row["file"]), voice["eight_bit"], voice.get("fx"))
    print(f"ok    {row['id']:34} {model}  chars={chars} billed={billed}  total={spent()}", flush=True)
    return True


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--tests", action="store_true")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--redo", nargs="*")
    ap.add_argument("--stage")
    ap.add_argument("--probe", action="store_true")
    ap.add_argument("--spread", action="store_true", help="record in round-robin order across speakers")
    ap.add_argument("--max-chars", type=int, default=0, help="stop this run before sending more than this many characters")
    ap.add_argument("--model", default=None)
    args = ap.parse_args()
    data = json.loads((ROOT / "lines.json").read_text(encoding="utf-8"))
    cast, rows = data["cast"], {r["id"]: r for r in data["lines"]}

    if args.tests:
        model = args.model or "eleven_v4"
        for lid in ("dan_take_lead_1", "vera_grid_start_1", "rocco_take_lead_1", "boss_boost_2", "boss_lead_1"):
            if not (ROOT / rows[lid]["file"]).exists():
                record(rows[lid], cast, model)
        # honest comparison for the Boss: the same line on the previous model (not used in the game)
        cmp_dest = ROOT / "_compare" / "boss_lead_1_older_model.mp3"
        if not cmp_dest.exists():
            record(rows["boss_lead_1"], cast, "eleven_multilingual_v2", dest=cmp_dest, tag="_cmp")
        return

    if args.redo:
        for lid in args.redo:
            f = ROOT / rows[lid]["file"]
            if f.exists():
                f.unlink()
        todo = args.redo
    else:
        todo = [i for i, r in rows.items() if not args.stage or r["stage"] == args.stage]
        if args.spread:      # round-robin across speakers, so stopping early leaves nobody with a big hole
            per = {}
            for i in todo:
                per.setdefault(rows[i]["speaker"], []).append(i)
            todo = [per[sp][k] for k in range(max(map(len, per.values()), default=0)) for sp in per if k < len(per[sp])]
        if args.probe:       # the first line of each speaker only
            seen, only = set(), []
            for i in todo:
                if rows[i]["speaker"] not in seen:
                    seen.add(rows[i]["speaker"]); only.append(i)
            todo = only
    model = args.model or (MODEL_FILE.read_text().strip() if MODEL_FILE.exists() else "eleven_v4")
    sent = 0
    for lid in todo:
        if (ROOT / rows[lid]["file"]).exists():
            continue
        if args.max_chars and sent + len(rows[lid]["text"]) > args.max_chars:
            print(f"STOP  this run's limit of {args.max_chars} characters reached")
            break
        sent += len(rows[lid]["text"])
        if not record(rows[lid], cast, model):
            if spent() + len(rows[lid]["text"]) > CAP:
                break
    print("characters logged so far:", spent(), "of", CAP)


if __name__ == "__main__":
    main()
