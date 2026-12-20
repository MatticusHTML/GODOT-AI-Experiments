"""Records the one sample voice line for each proposed alien faction (design/alien_factions/factions.json).

  python tools/make_faction_voices.py              record every faction that has no .ogg yet
  python tools/make_faction_voices.py --reprocess  rebuild the .ogg files from the raw takes (no cost)

Stock ElevenLabs library voices, then an alien effect per faction (ffmpeg). Logged in design/spend_log.txt (job=factions).
Raw takes go to design/alien_factions/voice/raw/ (not in git). Run with Blender's Python (-I) on Arc-Box.
"""
import json
import sys
import tempfile
import time
import urllib.error
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import make_chatter as mc  # noqa: E402  (speak, run, blank_vendor, LOG)

ROOT = HERE.parent
DIR = ROOT / "design" / "alien_factions"
RAW = DIR / "voice" / "raw"
CAP = 600   # characters for this job

# alien effects, run on 44.1 kHz input
FX = {
    # a pitched-down double under the voice and a wet chitter of chorus
    "brood": "asplit[a][b];[b]asetrate=44100*0.8,aresample=44100,atempo=1.25[l];[a][l]amix=inputs=2:weights='0.75 0.8':normalize=0,"
             "chorus=0.6:0.8:30|45|60:0.4|0.35|0.3:0.3|0.45|0.6:2|2.6|3.3,aecho=0.8:0.45:45:0.3",
    # flat machine voice: robotised, bit-crushed, with a short metallic slap
    "null": "asplit[d][w];[w]afftfilt=real='hypot(re,im)*cos(0)':imag='hypot(re,im)*sin(0)':win_size=512:overlap=0.75,volume=0.9[r];"
            "[d][r]amix=inputs=2:weights='0.35 0.9':normalize=0,acrusher=bits=10:mix=0.3,aecho=0.8:0.6:12:0.45",
    # a crackly pirate radio
    "rustmaw": "highpass=f=180,lowpass=f=4800,acrusher=bits=9:mix=0.18,volume=1.15",
    # one voice becomes a choir: two shifted copies and a cathedral echo
    "eclipse": "asplit=3[a][b][c];[b]asetrate=44100*0.94,aresample=44100,atempo=1.0638[b2];"
               "[c]asetrate=44100*1.06,aresample=44100,atempo=0.9434[c2];[a][b2][c2]amix=inputs=3:weights='1 0.55 0.45':normalize=0,"
               "aecho=0.8:0.7:140|280|420:0.35|0.22|0.12",
}


def spent() -> int:
    total = 0
    if mc.LOG.exists():
        for row in mc.LOG.read_text(encoding="utf-8").splitlines():
            if "job=factions" in row and "FAILED" not in row:
                total += int(row.split("chars=")[1].split(" ")[0])
    return total


def ship(raw: Path, dest: Path, key: str) -> None:
    chain = mc.TRIM + "," + FX[key] + ",loudnorm=I=-17:TP=-1.5:LRA=11,alimiter=limit=0.89"
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "v.wav"
        mc.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(raw), "-ar", "44100",
                "-filter_complex", chain, "-ac", "1", "-ar", "44100", str(wav)])
        mc.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5",
                "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(dest)])
    mc.blank_vendor(dest)


def main() -> None:
    factions = json.loads((DIR / "factions.json").read_text(encoding="utf-8"))["factions"]
    RAW.mkdir(parents=True, exist_ok=True)
    for f in factions:
        key, v = f["key"], f["voice"]
        dest = DIR / "voice" / f"{key}.ogg"
        raw = RAW / f"{key}.mp3"
        if "--reprocess" in sys.argv:
            if raw.exists():
                ship(raw, dest, key)
                print("ok", key)
            continue
        if dest.exists():
            continue
        chars = len(v["line"])
        if spent() + chars > CAP:
            print("STOP cap", key)
            break
        try:
            audio, billed = mc.speak(v["id"], v["line"])
        except urllib.error.HTTPError as e:
            print("FAIL", key, e.code, e.read()[:200])
            break
        with mc.LOG.open("a", encoding="utf-8") as lf:
            lf.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S')} | job=factions | {key} | {mc.MODEL} | chars={chars} | "
                     f"billed={billed} | voice={v['name']}\n")
        raw.write_bytes(audio)
        ship(raw, dest, key)
        print(f"ok {key} chars={chars}", flush=True)
    print("DONE")


if __name__ == "__main__":
    main()
