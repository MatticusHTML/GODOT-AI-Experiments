"""
Turns the banter clips into the files the GAME ships.

  python ship_banter.py <project folder>        e.g.  python ship_banter.py ".."

For every line in banter/lines.json (the boss's 7 stun lines are skipped: the stun already has its own):
  * transcodes banter/audio/<speaker>/<id>.mp3  ->  <project>/assets/audio/banter/<speaker>/<id>.ogg
    (mono, 32 kHz, Ogg Vorbis ~48 kbps: clear speech at a fraction of the size, and loudness is left untouched)
  * strips every tag, and blanks the encoder's name inside the file header, so nothing about how it was made ships
  * writes <project>/assets/data/banter.json: a small table the game reads (NO line text, NO voice ids or tool names)

It is safe to run again: clips that already exist are skipped.
"""
import json, struct, subprocess, sys, zlib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
BANTER = HERE.parent                       # the banter/ folder
PROJECT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else BANTER.parent
OUT_AUDIO = PROJECT / "assets" / "audio" / "banter"
OUT_JSON = PROJECT / "assets" / "data" / "banter.json"
SAMPLE_RATE = 32000
BITRATE = "48k"
SKIP_TRIGGERS = {"boss_stun"}              # the stun taunts ship separately (assets/audio/boss_stun)


def crc_table():
    # Ogg's CRC is a plain CRC-32 with polynomial 0x04C11DB7, no reflection, init 0.
    table = []
    for i in range(256):
        r = i << 24
        for _ in range(8):
            r = ((r << 1) ^ 0x04C11DB7) if (r & 0x80000000) else (r << 1)
            r &= 0xFFFFFFFF
        table.append(r)
    return table


CRC = crc_table()


def ogg_crc(data: bytes) -> int:
    c = 0
    for b in data:
        c = ((c << 8) & 0xFFFFFFFF) ^ CRC[((c >> 24) & 0xFF) ^ b]
    return c


def blank_vendor(path: Path) -> float:
    """Replaces the encoder name in the Vorbis comment header with spaces (same length, so the file layout is
    unchanged), fixes that page's checksum, and returns the clip length in seconds."""
    data = bytearray(path.read_bytes())
    pos = 0
    pages = []
    while pos < len(data):
        assert data[pos:pos + 4] == b"OggS"
        nseg = data[pos + 26]
        body = sum(data[pos + 27: pos + 27 + nseg])
        end = pos + 27 + nseg + body
        pages.append((pos, end))
        pos = end
    # the comment header is the packet that starts with 0x03 "vorbis"; find it in the first pages
    for start, end in pages[:3]:
        i = data.find(b"\x03vorbis", start, end)
        if i < 0:
            continue
        vlen = struct.unpack_from("<I", data, i + 7)[0]
        v0 = i + 11
        data[v0:v0 + vlen] = b" " * vlen
        # the encoder also writes its own name as a comment ("encoder=...") - blank that too, keeping the length
        n_comments = struct.unpack_from("<I", data, v0 + vlen)[0]
        c = v0 + vlen + 4
        for _ in range(n_comments):
            clen = struct.unpack_from("<I", data, c)[0]
            if bytes(data[c + 4:c + 4 + 8]).lower() == b"encoder=":
                data[c + 4:c + 4 + clen] = b"c=" + b" " * (clen - 2)
            c += 4 + clen
        data[start + 22:start + 26] = b"\0\0\0\0"
        crc = ogg_crc(bytes(data[start:end]))
        struct.pack_into("<I", data, start + 22, crc)
        break
    else:
        raise RuntimeError("no comment header in " + str(path))
    last = pages[-1][0]
    granule = struct.unpack_from("<q", data, last + 6)[0]
    path.write_bytes(bytes(data))
    return granule / SAMPLE_RATE


def encode(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(src), "-vn", "-ac", "1", "-ar", str(SAMPLE_RATE),
           "-c:a", "libvorbis", "-b:a", BITRATE, "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(dst)]
    subprocess.run(cmd, check=True, creationflags=0x00004000)   # BELOW_NORMAL priority so the PC stays smooth


def main() -> None:
    data = json.loads((BANTER / "lines.json").read_text(encoding="utf-8"))
    cast = data["cast"]
    rows = [r for r in data["lines"] if r["trigger"] not in SKIP_TRIGGERS]
    jobs = []
    for r in rows:
        src = BANTER / r["file"]
        dst = OUT_AUDIO / r["speaker"] / (r["id"] + ".ogg")
        jobs.append((r, src, dst))

    def work(job):
        r, src, dst = job
        if not dst.exists():
            encode(src, dst)
            length = blank_vendor(dst)
        else:
            length = blank_vendor(dst)   # (safe to repeat: it only blanks names that are still there)
        return r, length

    out_lines = []
    with ThreadPoolExecutor(max_workers=6) as pool:
        for n, (r, length) in enumerate(pool.map(work, jobs)):
            # [speaker, trigger, target (or ""), id, seconds]
            out_lines.append([r["speaker"], r["trigger"], r.get("target") or "", r["id"], round(length, 2)])
            if n % 200 == 0:
                print(n, "of", len(jobs), flush=True)
    table = {
        "version": 1,
        "cast": {k: {"car": v["driver_id"], "color": v["color"], "boss": k == "boss", "crunch": bool(v.get("eight_bit"))}
                 for k, v in cast.items()},
        "lines": out_lines,
    }
    OUT_JSON.parent.mkdir(parents=True, exist_ok=True)
    OUT_JSON.write_text(json.dumps(table, separators=(",", ":")), encoding="utf-8")
    size = sum(p.stat().st_size for p in OUT_AUDIO.rglob("*.ogg"))
    print("clips:", len(out_lines), " audio MB:", round(size / 1e6, 1), " table KB:", round(OUT_JSON.stat().st_size / 1e3))


if __name__ == "__main__":
    main()
