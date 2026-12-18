"""Mixes the sound and puts the finished commercial together.

  python commercial/assemble.py mix            -> the audio mix (work folder)
  python commercial/assemble.py video full     -> final mp4 from full.avi  (or "preview")
  python commercial/assemble.py logo           -> the animated logo mp4
  python commercial/assemble.py script         -> script.txt

Everything is placed from timeline.json, the same list the camera director filmed, so the
sound lines up with the picture. No metadata from any tool is carried into the outputs;
the mp4's title is the game's name and nothing else.
"""
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
COMMERCIAL = Path(__file__).resolve().parents[2] / "Commercial"   # the one place this folder is spelled out
assert COMMERCIAL.is_dir(), f"Commercial folder not found at {COMMERCIAL}"   # never create a mistyped sibling folder
BUILDS = COMMERCIAL
WORK = Path.home() / "AppData" / "Local" / "Temp" / "claude" / "s" / "516599926442" / "scratchpad" / "commercial_work"
GAME_SFX = ROOT / "assets" / "audio" / "sfx"
tl = json.loads((HERE / "timeline.json").read_text())
TOTAL = tl["total"]
DUCK_DB = -13.0   # how far the music sits below its full level while people talk
DUCK_IN = 0.6     # seconds the music takes to settle down before the first line
DUCK_OUT = 1.2    # seconds it takes to come back up after the last line


def run(cmd: list) -> None:
    subprocess.run([str(c) for c in cmd], check=True)


def mix() -> Path:
    inputs = []   # (file, start seconds, gain in dB, tempo)
    voice_inputs = []
    for line in tl["lines"]:
        voice_inputs.append((BUILDS / "voice_clips" / line["file"], line["start"], 0.0, line["tempo"]))
    sfx_inputs = []
    snd = BUILDS / "sound"
    sfx_inputs.append((snd / "logo_sting.wav", tl["sounds"]["logo_sting"], -5.0, 1.0))
    for t in tl["sounds"]["hit"]:
        sfx_inputs.append((snd / "hit.wav", t, -3.0, 1.0))
    sfx_inputs.append((GAME_SFX / "challenger.mp3", tl["sounds"]["challenger"], 0.0, 1.0))
    for s in tl["shots"]:
        if s["kind"] in ("citadel",) or s.get("flash"):
            pass
        sfx_inputs.append((snd / "whoosh.wav", max(s["t"] - 0.14, 0.2), -13.0, 1.0))
        for b in s.get("boost", []):
            if b[0] == 0:
                sfx_inputs.append((GAME_SFX / "boost.ogg", s["t"] + b[1], -7.0, 1.0))
        if s.get("fire_boss") or s.get("boss_burn"):
            sfx_inputs.append((GAME_SFX / "boss_boost.ogg", s["t"] + 0.1, -4.0, 1.0))
        if s.get("slow") and not s.get("boss"):   # the car-to-car scrape, not the Final Boss shot
            sfx_inputs.append((GAME_SFX / "crash.ogg", s["t"] + 0.9, -5.0, 1.0))
            sfx_inputs.append((GAME_SFX / "scrape.ogg", s["t"] + 1.0, -9.0, 1.0))

    files = [(BUILDS / "sound" / "music.wav", 0.0, 0.0, 1.0)] + voice_inputs + sfx_inputs
    cmd = ["ffmpeg", "-y", "-loglevel", "error"]
    for f, *_ in files:
        cmd += ["-i", f]
    parts = []
    names = []
    for i, (f, start, gain, tempo) in enumerate(files):
        chain = f"[{i}:a]aresample=48000,aformat=channel_layouts=stereo"
        if tempo != 1.0:
            chain += f",atempo={tempo}"
        chain += f",volume={gain}dB,adelay={int(start * 1000)}|{int(start * 1000)}[a{i}]"
        parts.append(chain)
        names.append(f"[a{i}]")
    n_vo = len(voice_inputs)
    vo = "".join(names[1:1 + n_vo])
    fx = "".join(names[1 + n_vo:])
    parts.append(f"{vo}amix=inputs={n_vo}:normalize=0:dropout_transition=0,apad=whole_dur={TOTAL}[vo]")
    parts.append(f"{fx}amix=inputs={len(sfx_inputs)}:normalize=0:dropout_transition=0,apad=whole_dur={TOTAL}[sfx]")
    # The music drops ONCE when the first person speaks, stays low and steady through the whole
    # conversation (no rising in the short gaps between speakers), and comes back up after the last line.
    first = min(l["start"] for l in tl["lines"])
    last = max(l["start"] + l["dur"] for l in tl["lines"])
    dip = 10 ** (DUCK_DB / 20)
    down = f"clip((t-{first - DUCK_IN:.3f})/{DUCK_IN},0,1)"    # 0 -> 1 as the dip happens, finishing as they start
    up = f"clip((t-{last + 0.1:.3f})/{DUCK_OUT},0,1)"           # 0 -> 1 as the music returns after the last line
    parts.append(f"[a0]volume=0.8,atrim=0:{TOTAL},apad,volume='1-(1-{dip:.5f})*({down}-{up})':eval=frame[duck]")
    parts.append(f"[vo][duck][sfx]amix=inputs=3:normalize=0,atrim=0:{TOTAL},"
                 f"afade=t=out:st={TOTAL - 0.35}:d=0.35,"
                 f"loudnorm=I=-14:TP=-2.0:LRA=11[out]")
    out = WORK / "mix.wav"
    cmd += ["-filter_complex", ";".join(parts), "-map", "[out]", "-ar", "48000", "-map_metadata", "-1", out]
    run(cmd)
    return out


def video(which: str) -> None:
    movie = WORK / f"{which}.avi"
    mixed = WORK / "mix.wav"
    out = BUILDS / ("The Neon Frog Racer - Commercial.mp4" if which == "full" else "preview.mp4")
    # The movie is "full range" colour; players expect the standard "TV range", so convert it.
    fix = "scale=in_range=pc:out_range=tv,format=yuv420p"
    scale = ["-vf", fix if which == "full" else "scale=1280:720," + fix]
    run(["ffmpeg", "-y", "-loglevel", "error", "-i", movie, "-i", mixed, "-map", "0:v", "-map", "1:a",
         *scale, "-c:v", "libx264", "-crf", "19", "-preset", "medium", "-r", "30", "-color_range", "tv",
         "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart",
         "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:v", "+bitexact", "-flags:a", "+bitexact",
         "-metadata", "title=The Neon Frog Racer", out])
    print("wrote", out, out.stat().st_size // 1024 // 1024, "MB")


def logo() -> None:
    snd = BUILDS / "sound"
    out = BUILDS / "logo" / "The Neon Frog Racer - Logo Intro.mp4"
    run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "30", "-i", WORK / "intro" / "f%04d.png",
         "-i", snd / "logo_sting.wav", "-i", snd / "hit.wav",
         "-filter_complex", "[1:a]aresample=48000,volume=-2dB,adelay=350|350[s];[2:a]aresample=48000,volume=-2dB,adelay=4060|4060[h];"
                            "[s][h]amix=inputs=2:normalize=0,atrim=0:5.0,afade=t=out:st=4.6:d=0.4[a]",
         "-map", "0:v", "-map", "[a]", "-c:v", "libx264", "-crf", "16", "-pix_fmt", "yuv420p",
         "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", "-map_metadata", "-1",
         "-fflags", "+bitexact", "-flags:v", "+bitexact", "-flags:a", "+bitexact",
         "-metadata", "title=The Neon Frog Racer", out])
    print("wrote", out, out.stat().st_size // 1024, "KB")


def script() -> None:
    rows = ["THE NEON FROG RACER - COMMERCIAL SCRIPT", "", f"Length: {TOTAL:.1f} seconds", ""]
    for line in tl["lines"]:
        rows.append(f"[{int(line['start'] // 60)}:{line['start'] % 60:05.2f}]  {line['name']}")
        rows.append(f"    {line['text']}")
        rows.append("")
    (BUILDS / "script.txt").write_text("\n".join(rows), encoding="utf-8")
    print("wrote script.txt")


if __name__ == "__main__":
    what = sys.argv[1]
    if what == "mix":
        print("wrote", mix())
    elif what == "video":
        video(sys.argv[2])
    elif what == "logo":
        logo()
    elif what == "script":
        script()
