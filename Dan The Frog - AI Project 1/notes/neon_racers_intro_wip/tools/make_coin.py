# Builds the 8-bit "coin in the slot" sound from scratch (square waves + a tiny noise click).
# Nothing is sampled or downloaded, so it is ours. Written as a plain WAV (no tags at all).
import sys, wave
import numpy as np

RATE = 22050                      # play it at a crunchy retro rate, then upsample to 44.1 k
gain = float(sys.argv[2]) if len(sys.argv) > 2 else 0.25

def square(freq, seconds, duty=0.5):
    t = np.arange(int(RATE * seconds)) / RATE
    return np.where((t * freq) % 1.0 < duty, 1.0, -1.0)

rng = np.random.default_rng(7)    # fixed seed so the file is always identical
# 1) the "clink": 12 ms of noise that dies away instantly, like metal touching metal
n = int(RATE * 0.012)
click = rng.uniform(-1, 1, n) * np.linspace(1, 0, n) ** 2 * 0.5
# 2) the classic two-note "bo-ding": B5 for a blink, then E6 held and fading
note1 = square(987.77, 0.075, 0.5) * 0.9
note2 = square(1318.51, 0.62, 0.25)
t2 = np.arange(len(note2)) / RATE
env2 = np.where(t2 < 0.16, 1.0, np.exp(-(t2 - 0.16) * 5.5))
note2 = note2 * env2
# 3) a quiet octave-up shimmer under the second note so it sparkles
shim = square(2637.0, 0.5, 0.5) * np.exp(-np.arange(int(RATE * 0.5)) / RATE * 9.0) * 0.18
sig = np.concatenate([click, note1, note2])
sig[len(click) + len(note1): len(click) + len(note1) + len(shim)] += shim
sig = sig / np.max(np.abs(sig)) * gain
# 8-bit feel: only 256 loudness steps
sig = np.round(sig * 127) / 127
sig = np.repeat(sig, 2)           # 22.05 k -> 44.1 k (each sample twice = crisp, no filtering)
pcm = (sig * 32767).astype("<i2")
with wave.open(sys.argv[1], "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE * 2)
    w.writeframes(pcm.tobytes())
print("seconds:", round(len(pcm) / (RATE * 2), 3))
