"""Records the squad radio chatter in data/chatter.json with ElevenLabs (plain API, one take per line).

  python tools/make_chatter.py --balance      print the account's credits used / limit (no cost)
  python tools/make_chatter.py --probe        record only the FIRST missing line (a cost check)
  python tools/make_chatter.py                record every line that has no .ogg yet
  python tools/make_chatter.py --redo ID ...  delete and record those lines again (ID = <pilot>_<moment>)
  python tools/make_chatter.py --reprocess    rebuild every .ogg from the raw takes (no cost)

Every request is written to design/spend_log.txt. A hard character cap stops the job before it is passed.
The key is read at run time from outside the project (tools/keys.py) and never written anywhere.
Raw downloads are kept in design/raw_chatter/ (not in git, not shipped); the game gets small mono Ogg files
with no tags, processed the same way as the first 32 voice lines (tools/ship_audio.py).
Run it with any Python 3 (on Arc-Box: Blender's, with -I).
"""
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
sys.path.insert(0, str(HERE))
from keys import get_key  # noqa: E402

CAP = 21000                     # characters for the radio lines so far (about 10,700 credits at 0.51 per character)
MODEL = "eleven_v4"
LOG = ROOT / "design" / "spend_log.txt"
RAW = ROOT / "design" / "raw_chatter"
OUT = ROOT / "assets" / "voices" / "chatter"

# same character effects and trim as tools/ship_audio.py, so new lines match the old ones
FX = {
    "robot": "asplit[d][w];[w]afftfilt=real='hypot(re,im)*cos(0)':imag='hypot(re,im)*sin(0)':win_size=256:overlap=0.75,"
             "volume=0.8[r];[d][r]amix=inputs=2:weights='0.7 0.6':normalize=0,acrusher=bits=12:mix=0.25",
    "synth": "chorus=0.6:0.9:40|55:0.35|0.3:0.25|0.35:1.5|2.1,aecho=0.8:0.5:35:0.22",
    "crystal": "chorus=0.5:0.9:25|35:0.4|0.35:0.6|0.8:3|3.7,aecho=0.85:0.6:70|140|210:0.35|0.25|0.15",
    "typo": "asplit[d][w];[w]afftfilt=real='hypot(re,im)*cos(0)':imag='hypot(re,im)*sin(0)':win_size=256:overlap=0.75,"
            "volume=0.8[r];[d][r]amix=inputs=2:weights='0.85 0.35':normalize=0,aecho=0.8:0.4:22:0.2",
    # the enemies and Grid Control (input resampled to 44.1 kHz first)
    "hive": "aresample=44100,asplit[a][b];[b]asetrate=44100*0.8,aresample=44100,atempo=1.25[l];"
            "[a][l]amix=inputs=2:weights='0.75 0.8':normalize=0,"
            "chorus=0.6:0.8:30|45|60:0.4|0.35|0.3:0.3|0.45|0.6:2|2.6|3.3,aecho=0.8:0.45:45:0.3",
    "machine": "aresample=44100,asplit[d][w];[w]afftfilt=real='hypot(re,im)*cos(0)':imag='hypot(re,im)*sin(0)':"
               "win_size=512:overlap=0.75,volume=0.9[r];[d][r]amix=inputs=2:weights='0.35 0.9':normalize=0,"
               "acrusher=bits=10:mix=0.3,aecho=0.8:0.6:12:0.45",
    "control": "highpass=f=220,lowpass=f=4600,acrusher=bits=12:mix=0.1",
}
TRIM = ("silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.05,areverse,"
        "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.08,areverse")


def spent() -> int:
    """Characters this job has sent so far (rows tagged job=chatter)."""
    total = 0
    if LOG.exists():
        for row in LOG.read_text(encoding="utf-8").splitlines():
            m = re.search(r"\| chars=(\d+) \|", row)
            if m and "job=chatter" in row and "FAILED" not in row:
                total += int(m.group(1))
    return total


def log(line_id: str, chars: int, billed: str, note: str = "") -> None:
    LOG.parent.mkdir(parents=True, exist_ok=True)
    with LOG.open("a", encoding="utf-8") as f:
        f.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S')} | job=chatter | {line_id} | {MODEL} | chars={chars} | "
                f"billed={billed} | running_chars={spent() + chars} | cap={CAP} {note}\n")


def balance() -> str:
    req = urllib.request.Request("https://api.elevenlabs.io/v1/user/subscription",
                                 headers={"xi-api-key": get_key("elevenlabs")})
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            s = json.loads(resp.read())
        return f"used {s.get('character_count')} of {s.get('character_limit')} ({s.get('tier')})"
    except urllib.error.HTTPError as e:
        return f"balance not readable with this key (HTTP {e.code})"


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
    import struct
    data = bytearray(path.read_bytes())
    pos, pages = 0, []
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
        for attempt in range(6):   # OneDrive can hold a fresh file for a moment
            try:
                path.write_bytes(bytes(data))
                return
            except OSError:
                time.sleep(1.0 + attempt)
        raise OSError("could not rewrite " + str(path))


def run(cmd: list) -> None:
    subprocess.run(cmd, check=True, creationflags=0x00004000 if sys.platform == "win32" else 0)


def ship(raw: Path, dest: Path, fx: str) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    chain = TRIM + ",highpass=f=70" + ("," + FX[fx] if fx else "") + ",loudnorm=I=-18:TP=-1.5:LRA=11,alimiter=limit=0.89"
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "v.wav"
        run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(raw), "-filter_complex", chain,
             "-ac", "1", "-ar", "32000", str(wav)])
        run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(wav), "-ac", "1", "-ar", "32000",
             "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", "-fflags", "+bitexact",
             "-flags:a", "+bitexact", str(dest)])
    blank_vendor(dest)


def rows() -> list:
    chars = {c["id"]: c for c in json.loads((ROOT / "data" / "characters.json").read_text(encoding="utf-8"))}
    lines = json.loads((ROOT / "data" / "chatter.json").read_text(encoding="utf-8"))["lines"]
    out = []
    for pid, moments in lines.items():
        for moment, text in moments.items():
            out.append({"id": f"{pid}_{moment}", "text": text, "voice": chars[pid]["voice"]["id"],
                        "fx": chars[pid]["voice"].get("fx", "")})
    # Grid Control and the two enemy factions
    speakers = json.loads((ROOT / "data" / "chatter.json").read_text(encoding="utf-8")).get("speakers", {})
    for sid, s in speakers.items():
        for moment, text in s["lines"].items():
            out.append({"id": f"{sid}_{moment}", "text": text, "voice": s["voice"]["id"], "fx": s["voice"].get("fx", "")})
    return out


def record(row: dict) -> bool:
    chars = len(row["text"])
    if spent() + chars > CAP:
        print(f"STOP  the cap would be passed by {row['id']} ({spent()} + {chars} > {CAP})", flush=True)
        return False
    try:
        audio, billed = speak(row["voice"], row["text"])
    except urllib.error.HTTPError as e:
        log(row["id"], chars, "FAILED", f"http={e.code}")
        print(f"FAIL  {row['id']}  HTTP {e.code} {e.read()[:200]!r}", flush=True)
        return False
    except Exception as e:  # network trouble: log it and stop, nothing is billed for a failed call
        log(row["id"], chars, "FAILED", f"error={type(e).__name__}")
        print(f"FAIL  {row['id']}  {e}", flush=True)
        return False
    log(row["id"], chars, billed)
    RAW.mkdir(parents=True, exist_ok=True)
    raw = RAW / f"{row['id']}.mp3"
    raw.write_bytes(audio)
    ship(raw, OUT / f"{row['id']}.ogg", row["fx"])
    print(f"ok    {row['id']:22} chars={chars:3} billed={billed}  running={spent()}", flush=True)
    return True


def main() -> None:
    args = sys.argv[1:]
    all_rows = rows()
    if args[:1] == ["--balance"]:
        print(balance())
        return
    if args[:1] == ["--reprocess"]:
        for r in all_rows:
            raw = RAW / f"{r['id']}.mp3"
            if raw.exists():
                ship(raw, OUT / f"{r['id']}.ogg", r["fx"])
                print("ok", r["id"], flush=True)
        return
    if args[:1] == ["--redo"]:
        todo = [r for r in all_rows if r["id"] in args[1:]]
        for r in todo:
            (OUT / f"{r['id']}.ogg").unlink(missing_ok=True)
    else:
        todo = [r for r in all_rows if not (OUT / f"{r['id']}.ogg").exists()]
        if args[:1] == ["--probe"]:
            todo = todo[:1]
    need = sum(len(r["text"]) for r in todo)
    print(f"{len(todo)} lines, {need} characters to send; {spent()} sent so far; cap {CAP}", flush=True)
    print("balance before:", balance(), flush=True)
    for r in todo:
        if not record(r):
            break
        time.sleep(0.3)
    print("balance after:", balance(), flush=True)
    print("DONE", flush=True)


if __name__ == "__main__":
    main()
