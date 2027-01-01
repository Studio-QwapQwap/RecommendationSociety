"""The opening's sound for this game: the studio's own sound, with the frying pan taken out and a shop's shutter put in.

python studio_intro_sound.py <studio sound .wav, 16 bit> <out .wav>
The studio's sound is the one cut from the other game's opening; the result goes to assets/intro/studio_intro.ogg.
"""
import sys
import wave

import numpy as np

KICK, ROLL, LONG, WHISTLE, LAND = 0.15, 0.35, 1.15, 0.86, 1.62  # seconds, as in studio_intro.gd

with wave.open(sys.argv[1]) as w:
    sr, ch = w.getframerate(), w.getnchannels()
    a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, ch).astype(float) / 32768
rng = np.random.default_rng(7)


def band(x, lo, hi):
    f = np.fft.rfft(x, axis=0)
    fr = np.fft.rfftfreq(len(x), 1 / sr)
    g = 1 / (1 + (lo / np.maximum(fr, 1)) ** 6) / (1 + (fr / hi) ** 8)
    return np.fft.irfft((f.T * g).T, len(x), axis=0)


def ramp(t0, t1):
    return np.clip((np.arange(len(a)) / sr - t0) / (t1 - t0), 0, 1)


# The pan hisses from just after the kick until the landing; the whistle of the jump lies under it and stays
hiss = (ramp(0.28, 0.33) - ramp(LAND - 0.04, LAND))[:, None]
quiet = (ramp(0.30, 0.35) - ramp(WHISTLE - 0.06, WHISTLE))[:, None]
a = a * (1 - hiss) + band(a, 1, 2300) * hiss * (1 - quiet)

# The shutter: a slat hits the roll for every step it goes up, fastest in the middle
roll = np.zeros(len(a))
p = np.linspace(0, 1, 2000)
up = np.where(p < 0.5, (2 * p) ** 1.7 / 2, 1 - (2 - 2 * p) ** 1.7 / 2)  # ease() of the picture
for i, step in enumerate(np.linspace(0.015, 0.985, 24)):
    at = int((ROLL + LONG * np.interp(step, up, p)) * sr)
    n = int(0.07 * sr)
    t = np.arange(n) / sr
    hit = band(rng.normal(size=n), 350, 2600) * np.exp(-t / 0.011)
    for f, loud in ((410, 0.55), (873, 0.5), (1390, 0.35), (2210, 0.2)):
        hit += loud * np.sin(2 * np.pi * f * (1 + 0.02 * (i % 3)) * t + i) * np.exp(-t / 0.02)
    roll[at:at + n] += hit * (1.0 if i % 2 == 0 else 0.72)
rumble = band(rng.normal(size=len(a)), 70, 320)
roll += 1.5 * rumble / np.abs(rumble).max() * np.sin(np.pi * ramp(ROLL, ROLL + LONG)) ** 0.7
n = int(0.16 * sr)  # it stops at the top
t = np.arange(n) / sr
at = int((ROLL + LONG) * sr)
roll[at:at + n] += 1.3 * (np.sin(2 * np.pi * 150 * t) + 0.5 * np.sin(2 * np.pi * 520 * t)) * np.exp(-t / 0.035)
roll *= 0.30 / np.abs(roll).max()
roll *= 1 - 0.35 * ramp(WHISTLE - 0.05, WHISTLE + 0.1)  # the jump is heard above it
a += roll[:, None]
with wave.open(sys.argv[2], "wb") as w:
    w.setnchannels(ch), w.setsampwidth(2), w.setframerate(sr)
    w.writeframes((np.clip(a, -1, 1) * 32767).astype(np.int16).tobytes())
