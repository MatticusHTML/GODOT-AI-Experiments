"""Turns the raw downloaded audio into the files the game uses.

  python tools/ship_audio.py voices     design/raw_voice/<id>_<n>.mp3 -> assets/voices/<id>_<n>.ogg
  python tools/ship_audio.py music menu mission   design/raw_music/<name>.mp3 -> assets/music/<name>.ogg (seamless loop)

Voices: silence trimmed, level matched (about -18 LUFS), character effects added (robot / synth / crystal from
data/characters.json), mono 32 kHz Ogg Vorbis.
Every file: all tags stripped, and the encoder's own name inside the Ogg header blanked, so nothing about how it
was made ships with the game. Safe to run again (files are rebuilt).
"""
import json
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
FX = {
    # a robot voice mixed with the dry voice so it stays easy to understand
    "robot": "asplit[d][w];[w]afftfilt=real='hypot(re,im)*cos(0)':imag='hypot(re,im)*sin(0)':win_size=256:overlap=0.75,"
             "volume=0.8[r];[d][r]amix=inputs=2:weights='0.7 0.6':normalize=0,acrusher=bits=12:mix=0.25",
    # soft machine shimmer: a light chorus and a short slap echo
    "synth": "chorus=0.6:0.9:40|55:0.35|0.3:0.25|0.35:1.5|2.1,aecho=0.8:0.5:35:0.22",
    "typo": "asplit[d][w];[w]afftfilt=real='hypot(re,im)*cos(0)':imag='hypot(re,im)*sin(0)':win_size=256:overlap=0.75,"
            "volume=0.8[r];[d][r]amix=inputs=2:weights='0.85 0.35':normalize=0,aecho=0.8:0.4:22:0.2",
    # glassy, ringing space for the crystal being
    "crystal": "chorus=0.5:0.9:25|35:0.4|0.35:0.6|0.8:3|3.7,aecho=0.85:0.6:70|140|210:0.35|0.25|0.15",
}
TRIM = ("silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.05,areverse,"
        "silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.08,areverse")


def run(cmd):
    subprocess.run(cmd, check=True, creationflags=0x00004000)  # below-normal priority: keeps the PC smooth


def ogg_crc(data):
    c = 0
    for b in data:
        c ^= b << 24
        for _ in range(8):
            c = ((c << 1) ^ 0x04C11DB7) if c & 0x80000000 else (c << 1)
            c &= 0xFFFFFFFF
    return c


def blank_vendor(path):
    """Blank the encoder name in the Vorbis comment header (same length) and fix that page's checksum."""
    data = bytearray(path.read_bytes())
    pos, pages = 0, []
    while pos < len(data):
        assert data[pos:pos + 4] == b"OggS"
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
            data[c + 4:c + 4 + clen] = b"c=" + b" " * (clen - 2)   # blank every comment, keep the layout
            c += 4 + clen
        data[start + 22:start + 26] = b"\0\0\0\0"
        struct.pack_into("<I", data, start + 22, ogg_crc(bytes(data[start:end])))
        path.write_bytes(bytes(data))
        return
    raise RuntimeError("no comment header in " + str(path))


def encode_ogg(src_wav, dst, channels, rate, quality):
    dst.parent.mkdir(parents=True, exist_ok=True)
    run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(src_wav), "-ac", str(channels),
         "-ar", str(rate), "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1",
         "-fflags", "+bitexact", "-flags:a", "+bitexact", str(dst)])
    blank_vendor(dst)


def voices():
    chars = {c["id"]: c for c in json.loads((ROOT / "data" / "characters.json").read_text(encoding="utf-8"))}
    raw = ROOT / "design" / "raw_voice"
    with tempfile.TemporaryDirectory() as tmp:
        for src in sorted(raw.glob("*.mp3")):
            cid = src.stem.rsplit("_", 1)[0]
            fx = chars[cid]["voice"].get("fx")
            chain = TRIM + ",highpass=f=70"
            if fx:
                chain += "," + FX[fx]
            chain += ",loudnorm=I=-18:TP=-1.5:LRA=11,alimiter=limit=0.89"
            mid = Path(tmp) / (src.stem + ".wav")
            run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(src), "-filter_complex", chain,
                 "-ac", "1", "-ar", "32000", str(mid)])
            dst = ROOT / "assets" / "voices" / (src.stem + ".ogg")
            encode_ogg(mid, dst, 1, 32000, 4)
            print("ok", dst.name, flush=True)


def music(name="menu"):
    src = ROOT / "design" / "raw_music" / (name + ".mp3")
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "m.wav"
        run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(src),
             "-af", "loudnorm=I=-20:TP=-1.5:LRA=11", "-ac", "2", "-ar", "44100", "-c:a", "pcm_s16le", str(wav)])
        with wave.open(str(wav)) as w:
            rate = w.getframerate()
            a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).reshape(-1, 2).astype(np.float32)
        # Seamless loop: drop the first X seconds, and blend the last X seconds into the (dropped) opening,
        # so the loop's end flows straight into where the loop starts again.
        x = int(4.0 * rate)
        head, body = a[:x], a[x:].copy()
        t = np.linspace(0.0, 1.0, x, dtype=np.float32)[:, None]
        body[-x:] = body[-x:] * np.cos(t * np.pi / 2) + head * np.sin(t * np.pi / 2)
        out = Path(tmp) / "loop.wav"
        with wave.open(str(out), "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(rate)
            w.writeframes(np.clip(body, -32768, 32767).astype(np.int16).tobytes())
        dst = ROOT / "assets" / "music" / (name + ".ogg")
        encode_ogg(out, dst, 2, 44100, 5)
        print("ok", dst.name, f"{len(body) / rate:.1f}s loop", flush=True)


if __name__ == "__main__":
    if sys.argv[1] == "voices":
        voices()
    else:
        for n in sys.argv[2:] or ["menu"]:
            music(n)
