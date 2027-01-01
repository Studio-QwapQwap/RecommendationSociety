"""The opening's sound for this game: a shop's shutter, a doorbell, a jump, a till and its printer, then the studio's own ending.

python studio_intro_sound.py <studio sound .wav, 16 bit> <out .wav>
The studio's sound is the one cut from the other game's opening: only the bang under the logo and the chime of the
wink are taken from it, so that both games end alike. The result goes to assets/intro/studio_intro.ogg.
"""
import sys
import wave

import numpy as np

# seconds, as in scripts/ui/studio_intro.gd
ROLL, ROLLED, JUMP, LAND, LIFT, PRESS, PRINT, PRINTED, WORDS, BANG, WINK = 0.1, 1.0, 1.1, 1.72, 1.95, 2.25, 2.6, 1.05, 4.3, 4.72, 5.35
LENGTH = 7.3
OLD_BANG, OLD_CHIME = 3.72, 6.45  # in the studio's sound

with wave.open(sys.argv[1]) as w:
    sr, ch = w.getframerate(), w.getnchannels()
    old = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, ch).astype(float) / 32768
rng = np.random.default_rng(7)
out = np.zeros((int(LENGTH * sr), 2))


def band(x, lo, hi):
    f = np.fft.rfft(x, axis=0)
    fr = np.fft.rfftfreq(len(x), 1 / sr)
    g = 1 / (1 + (lo / np.maximum(fr, 1)) ** 6) / (1 + (fr / hi) ** 8)
    return np.fft.irfft((f.T * g).T, len(x), axis=0)


def put(at, x, loud=1.0, side=0.5):
    """Adds a sound, one channel or two, at a time; side 0 is left and 1 is right."""
    k = int(at * sr)
    x = x[:len(out) - k]
    out[k:k + len(x)] += (x if x.ndim == 2 else x[:, None] * (2 * (1 - side), 2 * side)) * loud


def secs(t):
    return np.arange(int(t * sr)) / sr


def sung(f):
    """The phase of a tone whose pitch changes."""
    return 2 * np.pi * np.cumsum(f) / sr


def bell(f, long, tones=((1, 1), (2.01, 0.45), (2.76, 0.4), (5.4, 0.22), (8.9, 0.1))):
    t = secs(long)
    return sum(v * np.sin(2 * np.pi * f * k * t) * np.exp(-t * (3.2 + 1.6 * k) / long) for k, v in tones) * np.minimum(1, t / 0.001) * np.minimum(1, (long - t) / 0.02)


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


# 1. The shutter
roll = np.zeros((int((ROLL + ROLLED + 0.8) * sr), 2))
p = np.linspace(0, 1, 2000)
up = np.where(p < 0.5, (2 * p) ** 1.7 / 2, 1 - (2 - 2 * p) ** 1.7 / 2)  # ease() of the picture
for i, step in enumerate(np.linspace(0.004, 0.985, 30)):
    at = ROLL + ROLLED * np.interp(step, up, p) + rng.uniform(-0.004, 0.004)
    for late, loud, side in ((0.0, 1.0, 0.38), (0.011, 0.5, 0.62)):  # the left rail, then the right one
        hit = strike(int(0.16 * sr), 0.94 + 0.14 * step, rng.uniform(0.75, 1.1), 0.02) * loud * (1.0 if i % 3 == 0 else 0.7)
        k = int((at + late) * sr)
        roll[k:k + len(hit)] += hit[:, None] * (1 - side, side)
body = band(rng.normal(size=len(roll)), 110, 420)  # the box it rolls into shakes along
going = np.sin(np.pi * np.clip((np.arange(len(roll)) / sr - ROLL) / ROLLED, 0, 1)) ** 0.7
beat = np.convolve(np.abs(roll).sum(axis=1), np.ones(600) / 600, 'same')
roll += (1.6 * body / np.abs(body).max() * going * beat / beat.max())[:, None]
n = int(0.5 * sr)
k = int((ROLL + ROLLED - 0.03) * sr)
roll[k:k + n] += (strike(n, 0.42, 0.8, 0.07) * 0.8)[:, None]
for late, loud in ((0.019, 0.16), (0.047, 0.08)):  # a small street
    k = int(late * sr)
    roll[k:] += roll[:-k] * loud
roll = np.tanh(roll / np.abs(roll).max() * 1.8)
put(0, roll / np.abs(roll).max(), 0.44)

# The bell on the door: two strokes
put(ROLL + ROLLED - 0.06, bell(2093, 0.55), 0.10, 0.6)
put(ROLL + ROLLED + 0.05, bell(2637, 0.75), 0.12, 0.6)

# 2. Boing: a spring let go, then the feet on the till
t = secs(0.62)
pitch = (210 + 420 * np.clip(t / 0.3, 0, 1) ** 0.7) * (1 + 0.2 * np.exp(-t * 2.5) * np.sin(2 * np.pi * 17 * t))
tone = np.sin(sung(pitch)) + 0.45 * np.sin(2 * sung(pitch)) + 0.2 * np.sin(3 * sung(pitch))
put(JUMP, tone * np.minimum(1, t / 0.006) * np.exp(-t * 4.2) * np.minimum(1, (0.62 - t) / 0.05), 0.24)
t = secs(0.2)
put(LAND, np.sin(sung(70 + 120 * np.exp(-t * 40))) * np.exp(-t * 20) + 0.25 * band(rng.normal(size=len(t)), 300, 1800) * np.exp(-t * 45), 0.42)

# 3. Beep, then cha-ching
t = secs(0.03)
put(PRESS - 0.01, band(rng.normal(size=len(t)), 900, 5000) * np.exp(-t * 200), 0.2)
t = secs(0.095)
beep = np.sin(2 * np.pi * 1976 * t) + 0.3 * np.sin(6 * np.pi * 1976 * t)
put(PRESS, beep * np.minimum(1, t / 0.003) * np.minimum(1, (0.095 - t) / 0.008), 0.15)
for late, loud, pitch in ((0.13, 0.20, 0.7), (0.165, 0.14, 0.9), (0.19, 0.16, 0.5)):  # "cha": the drawer's catch and its rails
    put(PRESS + late, strike(int(0.12 * sr), pitch, 1.1, 0.018), loud * 0.4, 0.45)
put(PRESS + 0.215, bell(2349, 0.9), 0.14, 0.45)  # "ching"
put(PRESS + 0.235, bell(3136, 1.1), 0.13, 0.55)
t = secs(0.25)
for k in range(5):  # the coins
    put(PRESS + 0.27 + 0.045 * k + rng.uniform(0, 0.015), bell(rng.uniform(4200, 6400), 0.14), 0.035, rng.uniform(0.3, 0.7))

# 4. The printer: a small motor that starts and stops for each of nine lines, and the head that scratches on the paper
LINES = 9
for k in range(LINES):
    line = PRINTED / LINES
    t = secs(line)
    on = np.minimum(1, t / 0.008) * np.clip((line * 0.86 - t) / 0.015, 0, 1)
    f = (430 + 11 * k) * (0.86 + 0.14 * np.minimum(1, t / 0.03))
    motor = sum(np.sin(h * sung(f)) / h for h in (1, 2, 3, 5))
    scratch = band(rng.normal(size=len(t)), 2200, 7500) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 95 * t)))
    put(PRINT + k * line, (motor * 0.55 + scratch * 0.9) * on, 0.095)
t = secs(0.05)
put(PRINT + PRINTED, band(rng.normal(size=len(t)), 1200, 6000) * np.exp(-t * 90), 0.16)

# 5. The receipt is torn off and turns over
t = secs(0.1)
put(WORDS - 0.03, band(rng.normal(size=len(t)), 2500, 9500) * (0.4 + 0.6 * np.abs(np.sin(2 * np.pi * 60 * t))) * np.sin(np.pi * t / 0.1), 0.17)
t = secs(BANG - WORDS)
x = t / t[-1]
low, high = band(rng.normal(size=len(t)), 300, 1100), band(rng.normal(size=len(t)), 1000, 3800)
put(WORDS, (low / low.std() * (1 - x) + high / high.std() * x) * np.sin(np.pi * x ** 1.4) ** 1.5, 0.05)

# The studio's ending
def taken(t0, t1, fade):
    x = old[int(t0 * sr):int(t1 * sr)].copy()
    t = np.arange(len(x)) / sr
    return np.broadcast_to(x * (np.minimum(1, t / 0.01) * np.clip((t[-1] - t) / fade, 0, 1))[:, None], (len(x), 2))


put(BANG - 0.16, taken(OLD_BANG - 0.16, 5.45, 0.4))
put(WINK - 0.36, taken(OLD_CHIME - 0.36, len(old) / sr, 0.1))
print('peak %.2f' % np.abs(out).max())
with wave.open(sys.argv[2], "wb") as w:
    w.setnchannels(2), w.setsampwidth(2), w.setframerate(sr)
    w.writeframes((np.clip(out, -1, 1) * 32767).astype(np.int16).tobytes())
