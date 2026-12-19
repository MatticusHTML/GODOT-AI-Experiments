"""Records the voiced lines from data/dialogue.json with ElevenLabs (plain API, one take per line).

  python tools/make_voices.py --probe        record only the FIRST line (a cost check)
  python tools/make_voices.py                record every line that has no .ogg yet
  python tools/make_voices.py --redo ID ...  delete and record those lines again

Every request is written to design/spend_log.txt. A hard character cap stops the job before it is passed.
The key is read at run time from outside the project (tools/keys.py) and never written anywhere.
Raw downloads are kept in design/raw_voice/ (not shipped), the game gets small mono Ogg files with no tags.
"""
import json
import re
import struct
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE))
from keys import get_key  # noqa: E402

CAP = 7000                      # characters for the whole project (about 3,000 credits at the usual rate)
MODEL = "eleven_v4"
LOG = ROOT / "design" / "spend_log.txt"
RAW = ROOT / "design" / "raw_voice"
CAST = json.loads((HERE / "voice_cast.json").read_text(encoding="utf-8"))
TRIM = ("silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.04,areverse,"
        "silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.10,areverse")


def spent() -> int:
    total = 0
    if LOG.exists():
        for row in LOG.read_text(encoding="utf-8").splitlines():
            m = re.search(r"\| chars=(\d+) \|", row)
            if m:
                total += int(m.group(1))
    return total


def log(line_id: str, chars: int, billed: str, note: str = "") -> None:
    LOG.parent.mkdir(parents=True, exist_ok=True)
    with LOG.open("a", encoding="utf-8") as f:
        f.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S')} | {line_id} | {MODEL} | chars={chars} | billed={billed} | "
                f"running_chars={spent() + chars} | cap={CAP} {note}\n")


def speak(voice: str, text: str) -> tuple[bytes, str]:
    req = urllib.request.Request(
        f"https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=mp3_44100_128",
        data=json.dumps({"text": text, "model_id": MODEL}).encode(),
        headers={"xi-api-key": get_key("elevenlabs"), "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read(), resp.headers.get("x-character-count", "?")


def ogg_crc(data: bytes) -> int:
    c = 0
    for b in data:
        c ^= b << 24
        for _ in range(8):
            c = ((c << 1) ^ 0x04C11DB7) if c & 0x80000000 else (c << 1)
            c &= 0xFFFFFFFF
    return c


def blank_vendor(path: Path) -> None:
    """Blank the encoder name and comments in the Vorbis header (same length) and fix that page's checksum."""
    data = bytearray(path.read_bytes())
    pos = 0
    pages = []
    while pos < len(data):
        nseg = data[pos + 26]
        end = pos + 27 + nseg + sum(data[pos + 27:pos + 27 + nseg])
        pages.append((pos, end))
        pos = end
    for start, end in pages[:3]:
        i = data.find(b"\x03vorbis", start, end)
        if i < 0:
            continue
        vlen = struct.unpack_from("<I", data, i + 7)[0]
        v0 = i + 11
        data[v0:v0 + vlen] = b" " * vlen
        n = struct.unpack_from("<I", data, v0 + vlen)[0]
        c = v0 + vlen + 4
        for _ in range(n):
            clen = struct.unpack_from("<I", data, c)[0]
            data[c + 4:c + 4 + clen] = b"c=" + b" " * (clen - 2)
            c += 4 + clen
        struct.pack_into("<I", data, start + 22, 0)
        struct.pack_into("<I", data, start + 22, ogg_crc(bytes(data[start:end])))
        path.write_bytes(bytes(data))
        return


def ship(raw: Path, dest: Path, fx: str) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    chain = TRIM + ",highpass=f=70" + ("," + fx if fx else "") + ",loudnorm=I=-17:TP=-1.5:LRA=11,alimiter=limit=0.9"
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "v.wav"
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(raw), "-af", chain,
                        "-ac", "1", "-ar", "32000", str(wav)], check=True)
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(wav), "-c:a", "libvorbis",
                        "-q:a", "4", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(dest)],
                       check=True)
    blank_vendor(dest)


def res_path(p: str) -> Path:
    return ROOT / p.replace("res://", "")


def record(row: dict) -> bool:
    chars = len(row["text"])
    if spent() + chars > CAP:
        print(f"STOP  the cap would be passed by {row['id']} ({spent()} + {chars} > {CAP})", flush=True)
        return False
    cast = CAST[row["speaker"]]
    try:
        audio, billed = speak(cast["voice"], row["text"])
    except urllib.error.HTTPError as e:
        log(row["id"], chars, "FAILED", f"http={e.code}")
        print(f"FAIL  {row['id']}  HTTP {e.code} {e.read()[:200]!r}", flush=True)
        return False
    log(row["id"], chars, billed)
    RAW.mkdir(parents=True, exist_ok=True)
    raw = RAW / f"{row['id']}.mp3"
    raw.write_bytes(audio)
    ship(raw, res_path(row["file"]), cast.get("fx", ""))
    print(f"ok    {row['id']:22} chars={chars:3} billed={billed}  running={spent()}", flush=True)
    return True


def main() -> None:
    rows = json.loads((ROOT / "data" / "dialogue.json").read_text(encoding="utf-8"))["lines"]
    args = sys.argv[1:]
    if args[:1] == ["--redo"]:
        todo = [r for r in rows if r["id"] in args[1:]]
        for r in todo:
            res_path(r["file"]).unlink(missing_ok=True)
    else:
        todo = [r for r in rows if not res_path(r["file"]).exists()]
        if args[:1] == ["--probe"]:
            todo = todo[:1]
    need = sum(len(r["text"]) for r in todo)
    print(f"{len(todo)} lines, {need} characters to send; {spent()} sent so far; cap {CAP}", flush=True)
    for r in todo:
        if not record(r):
            break
        time.sleep(0.3)
    print("DONE", flush=True)


if __name__ == "__main__":
    main()
