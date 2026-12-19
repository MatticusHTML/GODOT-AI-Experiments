"""Mixes the sound and puts Commercial 2 together. Everything is placed from timeline_v2.json (the same list the camera
director filmed), so sound and picture always line up. No metadata from any tool is carried into the outputs.

  python commercial/v2/assemble_v2.py mix              -> the audio mix (work folder)
  python commercial/v2/assemble_v2.py video full       -> "Neon Racers - Commercial 2.mp4"  (or "preview")
  python commercial/v2/assemble_v2.py script           -> script.txt
  python commercial/v2/assemble_v2.py loudness         -> loudness and peak of the finished mix

The music rule from the last commercial: full for the intro, it dips ONCE when the first voice starts, stays low and
steady through every line (no rising in the short gaps), and comes back up only after the last line.
"""
import json, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
COMMERCIAL = ROOT.parent / "Commercial"
V2 = COMMERCIAL / "v2"
CLIPS = V2 / "voice_clips"
SND = COMMERCIAL / "sound"
GAME_SFX = ROOT / "assets" / "audio" / "sfx"
WORK = Path.home() / "AppData" / "Local" / "Temp" / "claude" / "s" / "516599926442" / "scratchpad" / "commercial2_work"
tl = json.loads((HERE / "timeline_v2.json").read_text(encoding="utf-8"))
TOTAL = tl["total"]
DUCK_DB = -13.0      # how far the music sits below its full level while people talk
DUCK_IN = 0.6        # seconds the music takes to settle before the first line
DUCK_OUT = 1.2       # seconds it takes to come back after the last line
TITLE = "Neon Racers"


def run(cmd: list) -> None:
    subprocess.run([str(c) for c in cmd], check=True)


def mix() -> Path:
    voices = [(CLIPS / l["file"], l["start"], 0.0, l["tempo"]) for l in tl["lines"]]
    fx = []
    s = tl["sounds"]
    fx.append((GAME_SFX / "coin.wav", s["coin"], -4.0, 1.0))
    fx.append((GAME_SFX / "go.ogg", s["boot_ding"], -12.0, 1.0))
    for t in s["boot_whoosh"]:
        fx.append((GAME_SFX / "boost.ogg", t, -16.0, 1.0))
    fx.append((SND / "logo_sting.wav", s["card_sting"], -5.0, 1.0))
    for shot in tl["shots"]:
        if shot["kind"] in ("boot", "card", "tease", "garage"):
            continue
        fx.append((SND / "whoosh.wav", max(shot["t"] - 0.14, 0.2), -13.0, 1.0))
        for b in shot.get("boost", []):
            fx.append((GAME_SFX / "boost.ogg", shot["t"] + b[1], -8.0, 1.0))
        if shot.get("flash"):
            fx.append((SND / "hit.wav", shot["t"], -4.0, 1.0))
    # the dark teaser: one low rumble-ish hit, then silence
    tease = [x for x in tl["shots"] if x["kind"] == "tease"][0]
    fx.append((SND / "hit.wav", tease["t"] + 0.6, -8.0, 0.8))

    # music: two copies joined with a smooth crossfade, so it lasts longer than the ad
    music = WORK / "music_long.wav"
    run(["ffmpeg", "-y", "-loglevel", "error", "-i", SND / "music.wav", "-i", SND / "music.wav", "-filter_complex",
         "[0][1]acrossfade=d=2.5:c1=qsin:c2=qsin", "-ar", "48000", music])

    files = [(music, 0.0, 0.0, 1.0)] + voices + fx
    cmd = ["ffmpeg", "-y", "-loglevel", "error"]
    for f, *_ in files:
        cmd += ["-i", f]
    parts, names = [], []
    for i, (f, start, gain, tempo) in enumerate(files):
        chain = f"[{i}:a]aresample=48000,aformat=channel_layouts=stereo"
        if tempo != 1.0:
            chain += f",atempo={tempo}"
        chain += f",volume={gain}dB,adelay={int(start * 1000)}|{int(start * 1000)}[a{i}]"
        parts.append(chain)
        names.append(f"[a{i}]")
    n_vo = len(voices)
    parts.append("".join(names[1:1 + n_vo]) + f"amix=inputs={n_vo}:normalize=0:dropout_transition=0,apad=whole_dur={TOTAL}[vo]")
    parts.append("".join(names[1 + n_vo:]) + f"amix=inputs={len(fx)}:normalize=0:dropout_transition=0,apad=whole_dur={TOTAL}[sfx]")
    first = min(l["start"] for l in tl["lines"])
    last = max(l["start"] + l["dur"] for l in tl["lines"])
    dip = 10 ** (DUCK_DB / 20)
    down = f"clip((t-{first - DUCK_IN:.3f})/{DUCK_IN},0,1)"
    up = f"clip((t-{last + 0.1:.3f})/{DUCK_OUT},0,1)"
    parts.append(f"[a0]volume=0.8,atrim=0:{TOTAL},apad,volume='1-(1-{dip:.5f})*({down}-{up})':eval=frame[duck]")
    parts.append(f"[vo][duck][sfx]amix=inputs=3:normalize=0,atrim=0:{TOTAL},afade=t=out:st={TOTAL - 0.4}:d=0.4,"
                 f"loudnorm=I=-14:TP=-2.0:LRA=11,alimiter=limit=0.89[out]")
    rough = WORK / "mix2_rough.wav"
    cmd += ["-filter_complex", ";".join(parts), "-map", "[out]", "-ar", "48000", "-map_metadata", "-1", rough]
    run(cmd)
    # Second step: measure, then set the level exactly (-14 LUFS), with the peak held under -1 dBFS.
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(rough), "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True)
    measured = float([l for l in r.stderr.split("Summary:")[-1].splitlines() if "I:" in l][0].split()[1])
    out = WORK / "mix2.wav"
    run(["ffmpeg", "-y", "-loglevel", "error", "-i", rough, "-af", f"volume={-14.0 - measured:.2f}dB,alimiter=limit=0.86:level=disabled",
         "-ar", "48000", "-map_metadata", "-1", out])
    return out


def video(which: str) -> None:
    movie = WORK / f"{which}.avi"
    mixed = WORK / "mix2.wav"
    out = V2 / ("Neon Racers - Commercial 2.mp4" if which == "full" else "preview2.mp4")
    fix = "scale=in_range=pc:out_range=tv,format=yuv420p"     # the movie is "full range" colour; players expect "TV range"
    scale = ["-vf", fix if which == "full" else "scale=1280:720," + fix]
    run(["ffmpeg", "-y", "-loglevel", "error", "-i", movie, "-i", mixed, "-map", "0:v", "-map", "1:a", *scale,
         "-c:v", "libx264", "-crf", "19", "-preset", "medium", "-r", "30", "-color_range", "tv", "-c:a", "aac", "-b:a", "192k",
         "-movflags", "+faststart", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:v", "+bitexact", "-flags:a", "+bitexact",
         "-metadata", f"title={TITLE}", out])
    print("wrote", out, out.stat().st_size // 1024 // 1024, "MB")


def script() -> None:
    rows = ["NEON RACERS - COMMERCIAL 2 - SCRIPT", "", f"Length: {TOTAL:.1f} seconds", ""]
    for line in tl["lines"]:
        rows += [f"[{int(line['start'] // 60)}:{line['start'] % 60:05.2f}]  {line['name']}", f"    {line['text']}", ""]
    host = sum(l["dur"] for l in tl["lines"] if l["who"] == "host")
    other = sum(l["dur"] for l in tl["lines"] if l["who"] != "host")
    rows.append(f"Speaking time: The Host {host:.1f} s, everyone else {other:.1f} s ({100 * host / (host + other):.0f} % / {100 * other / (host + other):.0f} %)")
    (V2 / "script.txt").write_text("\n".join(rows), encoding="utf-8")
    print("wrote script.txt")


def loudness() -> None:
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(WORK / "mix2.wav"), "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True)
    summary = r.stderr.split("Summary:")[-1]
    print("\n".join(l.strip() for l in summary.splitlines() if any(k in l for k in ("I:", "Peak:", "LRA:"))))


if __name__ == "__main__":
    what = sys.argv[1]
    if what == "mix":
        print("wrote", mix())
    elif what == "video":
        video(sys.argv[2])
    elif what == "script":
        script()
    elif what == "loudness":
        loudness()
