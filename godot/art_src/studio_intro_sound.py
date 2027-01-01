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

# The shutter: thin steel slats that hit the rail one after another, fastest in the middle, and ring on together
MODES = np.array([640, 1130, 1710, 2380, 3150, 4070, 5230, 6600])  # of a steel strip: no two in tune with each other


def strike(n, pitch, bright, ring):
    """One piece of sheet metal is hit: a click and the strip's own tones, the high ones gone first."""
    t = np.arange(n) / sr
    out = band(rng.normal(size=n), 1800, 9000) * np.exp(-t / 0.0022) * 1.3 * bright
    for k, f in enumerate(MODES):
        f = f * pitch * rng.uniform(0.94, 1.06)
        loud = rng.uniform(0.5, 1.0) * (0.55 + 0.45 * np.sin(1.3 * k + 1)) * (bright if k > 3 else 1)
        out += loud * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / (ring / (1 + 0.35 * k)))
    return out * np.minimum(1, t / 0.0004)


roll = np.zeros((len(a) + sr, 2))
p = np.linspace(0, 1, 2000)
up = np.where(p < 0.5, (2 * p) ** 1.7 / 2, 1 - (2 - 2 * p) ** 1.7 / 2)  # ease() of the picture
for i, step in enumerate(np.linspace(0.012, 0.985, 30)):
    at = ROLL + LONG * np.interp(step, up, p) + rng.uniform(-0.004, 0.004)
    for late, loud in ((0.0, 1.0), (0.011, 0.5)):  # the left rail, then the right one
        n = int(0.16 * sr)
        k = int((at + late) * sr)
        hit = strike(n, 0.94 + 0.14 * step, rng.uniform(0.75, 1.1), 0.02) * loud * (1.0 if i % 3 == 0 else 0.7)
        side = 0.62 if late == 0 else 0.38
        roll[k:k + n] += hit[:, None] * (side, 1 - side)
# The box it rolls into shakes along
body = band(rng.normal(size=len(roll)), 110, 420)
going = np.sin(np.pi * np.clip((np.arange(len(roll)) / sr - ROLL) / LONG, 0, 1)) ** 0.7
beat = np.convolve(np.abs(roll).sum(axis=1), np.ones(600) / 600, 'same')
roll += (1.6 * body / np.abs(body).max() * going * beat / beat.max())[:, None]
# At the top: clang, and a smaller one as it drops back onto the catch
for at, loud, pitch in ((ROLL + LONG, 1.25, 0.42), (ROLL + LONG + 0.095, 0.6, 0.5)):
    n = int(0.5 * sr)
    k = int(at * sr)
    roll[k:k + n] += (strike(n, pitch, 0.8, 0.1) * loud)[:, None]
for late, loud in ((0.019, 0.16), (0.047, 0.08)):  # a small street
    k = int(late * sr)
    roll[k:] += roll[:-k] * loud
roll = np.tanh(roll[:len(a)] / np.abs(roll).max() * 1.8)
roll *= 0.42 / np.abs(roll).max()
roll *= (1 - 0.3 * ramp(WHISTLE - 0.05, WHISTLE + 0.1) * (1 - ramp(ROLL + LONG - 0.02, ROLL + LONG)))[:, None]  # the jump is heard above it
a += roll if ch == 2 else roll.mean(axis=1, keepdims=True)
with wave.open(sys.argv[2], "wb") as w:
    w.setnchannels(ch), w.setsampwidth(2), w.setframerate(sr)
    w.writeframes((np.clip(a, -1, 1) * 32767).astype(np.int16).tobytes())
