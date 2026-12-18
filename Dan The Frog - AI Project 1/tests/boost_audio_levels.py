"""Measures the boost sounds offline (no game, no ears) and works out the level that reaches the listener.

  python tests/boost_audio_levels.py

Reads the sound files' real peak and loudness with ffmpeg, reads the volume/distance numbers from scripts/boost_audio.gd
(so it never goes out of date), and applies Godot's inverse-distance rule: every doubling of distance is 6 dB quieter,
the sound is at its set volume at `unit size` meters (never louder than that, because max_db is 0), and silent past max distance.
"""
import math
import re
import subprocess
from pathlib import Path

GAME = Path(__file__).resolve().parent.parent
src = (GAME / "scripts" / "boost_audio.gd").read_text(encoding="utf-8")
num = lambda name: float(re.search(rf"const {name} := (-?[\d.]+)", src).group(1))
K = {n: num(n) for n in ("PLAYER_VOLUME_DB", "RIVAL_VOLUME_DB", "BOSS_VOLUME_DB", "RIVAL_UNIT_SIZE", "RIVAL_MAX_DISTANCE", "BOSS_UNIT_SIZE", "BOSS_MAX_DISTANCE", "MAX_RIVAL_SOUNDS")}


def measure(name: str) -> dict:
    path = GAME / "assets" / "audio" / "sfx" / name
    out = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128=peak=true,volumedetect", "-f", "null", "-"], capture_output=True, text=True).stderr
    return {"peak": float(re.findall(r"Peak:\s+(-?[\d.]+) dBFS", out)[-1]), "lufs": float(re.findall(r"I:\s+(-?[\d.]+) LUFS", out)[-1]),
            "seconds": float(re.search(r"time=(\d+):(\d+):([\d.]+)", out).group(3)) + 60 * float(re.search(r"time=(\d+):(\d+):([\d.]+)", out).group(2))}


def at_distance(volume_db: float, unit: float, max_distance: float, d: float):
    """Level change from distance: 0 dB inside the unit size, -20 log10(d / unit) beyond it, silent past max distance."""
    if d > max_distance:
        return None
    return volume_db + min(0.0, -20.0 * math.log10(max(d, 0.01) / unit))


boost, roar = measure("boost.ogg"), measure("boss_boost.ogg")
print(f"boost.ogg       peak {boost['peak']:6.1f} dBFS   loudness {boost['lufs']:6.1f} LUFS   {boost['seconds']:.1f} s")
print(f"boss_boost.ogg  peak {roar['peak']:6.1f} dBFS   loudness {roar['lufs']:6.1f} LUFS   {roar['seconds']:.1f} s")
print()
print("Peak level reaching the listener (dBFS of the sound alone; add other sounds on top):")
print(f"  YOUR boost, centred:           {boost['peak'] + K['PLAYER_VOLUME_DB']:6.1f}   (the old setting was {boost['peak'] - 4.0:5.1f}: now {abs(-7.0 + 4.0):.0f} dB quieter)")
print(f"  {'distance':>9} | {'a rival':>9} | {'the Boss':>9}")
for d in (3, 6, 12, 25, 50, 80, 110, 160, 220, 260):
    r = at_distance(K["RIVAL_VOLUME_DB"], K["RIVAL_UNIT_SIZE"], K["RIVAL_MAX_DISTANCE"], d)
    b = at_distance(K["BOSS_VOLUME_DB"], K["BOSS_UNIT_SIZE"], K["BOSS_MAX_DISTANCE"], d)
    print(f"  {d:7d} m | {('%6.1f' % (boost['peak'] + r)) if r is not None else '  silent'} | {('%6.1f' % (roar['peak'] + b)) if b is not None else '  silent'}")
print(f"  (the Boss roar's old setting was a centred {roar['peak'] + 1.0:.1f}: his roar is now {1.0 - K['BOSS_VOLUME_DB']:.0f} dB quieter at close range)")

# Worst case: everything at once, close to the camera, all peaks lining up (they never really do).
rival_close = boost["peak"] + at_distance(K["RIVAL_VOLUME_DB"], K["RIVAL_UNIT_SIZE"], K["RIVAL_MAX_DISTANCE"], 6)
boss_close = roar["peak"] + at_distance(K["BOSS_VOLUME_DB"], K["BOSS_UNIT_SIZE"], K["BOSS_MAX_DISTANCE"], 6)
you = boost["peak"] + K["PLAYER_VOLUME_DB"]
stun = roar["peak"] - 9.0
lin = lambda db: 10 ** (db / 20)
total = int(K["MAX_RIVAL_SOUNDS"]) * lin(rival_close) + lin(boss_close) + lin(you) + lin(stun)
print()
print(f"Worst case, all at once, 6 m from the camera, peaks perfectly aligned: {int(K['MAX_RIVAL_SOUNDS'])} rivals + the Boss + your boost + the stun sting")
print(f"  summed peak {20 * math.log10(total):.1f} dBFS before the engine, music and the SFX/Master volume sliders ({'clips: lower the numbers' if total > 1 else 'headroom of %.1f dB' % -(20 * math.log10(total))})")
print("  In practice the peaks do not line up and the sounds are staggered by the cooldowns and the cap, so real peaks are lower.")
print("  Safety net: the master output has a hard limiter with its ceiling at -1 dBFS (scripts/settings.gd), so even this worst case cannot clip.")
