"""Makes Wasteland's sounds from nothing (no recordings): zombie groans and yells, and the horde siren.

    python trainer/wasteland/tools/make_sounds.py

writes trainer/wasteland/sounds/*.wav (mono, 22,050 Hz, 16-bit). Needs numpy and scipy. The same seed gives the same
files. Ours, so they ship in the repository (Leonida Undead's zombie voices have no stated source and aren't copied).

A groan is a source-filter voice: a glottal pulse train at 55-120 Hz with jitter, shimmer and vocal fry (every other
pulse weaker), through three formant resonators on a slurred "uh"/"aa"/"oh" that drifts, plus breath noise, a tanh
drive and a slow tremor. A yell is the same, higher (140-260 Hz), noisier and driven harder. The siren is a two-tone
wail, low-passed and echoed as if far off across the city.
"""
import os
import sys
import wave

import numpy as np
from scipy import signal

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds")
rng = np.random.default_rng(1337)


def smooth_noise(n, cutoff_hz, amount):
    """Slowly varying noise (for jitter and drift), about +-amount."""
    b, a = signal.butter(2, cutoff_hz / (RATE / 2))
    x = signal.lfilter(b, a, rng.standard_normal(n))
    return x / (np.abs(x).max() + 1e-9) * amount


def envelope(n, attack, release):
    e = np.ones(n)
    a, r = int(attack * RATE), int(release * RATE)
    e[:a] = np.linspace(0, 1, a) ** 1.5
    e[n - r:] *= np.linspace(1, 0, r) ** 2
    return e


def glottal(f0):
    """A pulse train following f0 (an array): a sharp-edged, rounded pulse per period, with vocal fry."""
    phase = np.cumsum(f0 / RATE)
    frac = phase % 1.0
    pulse = np.where(frac < 0.4, np.sin(np.pi * frac / 0.4) ** 2, 0.0)  # open phase, then closed
    period = np.floor(phase).astype(int)
    fry = np.where(period % 2 == 0, 1.0, 0.55 + 0.3 * rng.random())  # every other pulse weaker
    shimmer = 1 + smooth_noise(len(f0), 30, 0.25)
    return np.diff(pulse * fry * shimmer, prepend=0.0)  # the derivative: what the vocal tract hears


def formant(x, freq, bw):
    """A two-pole resonator at freq (array or number) with bandwidth bw, sample by sample when it moves."""
    freq = np.broadcast_to(np.asarray(freq, dtype=float), x.shape)
    r = np.exp(-np.pi * bw / RATE)
    y = np.zeros_like(x)
    y1 = y2 = 0.0
    for i in range(len(x)):
        c = 2 * r * np.cos(2 * np.pi * freq[i] / RATE)
        y0 = x[i] + c * y1 - r * r * y2
        y[i] = y0
        y2, y1 = y1, y0
    return y


VOWELS = {"uh": (520, 1150, 2400), "aa": (720, 1100, 2500), "oh": (470, 850, 2300), "eh": (600, 1700, 2500)}


def voice(seconds, f0_lo, f0_hi, vowels, breath, drive, fall):
    n = int(seconds * RATE)
    t = np.linspace(0, 1, n)
    base = f0_lo + (f0_hi - f0_lo) * rng.random()
    contour = base * (1 + fall * (np.sin(np.pi * t) - 0.3 * t))  # up, then sagging off
    f0 = contour * (1 + smooth_noise(n, 8, 0.06) + smooth_noise(n, 60, 0.03))  # wobble and jitter
    src = glottal(np.clip(f0, 35, 400))
    src = src / (np.abs(src).max() + 1e-9)
    # Breath goes through the vocal tract with the voice (aspiration), not beside it as hiss.
    hiss = signal.lfilter(*signal.butter(2, [300 / (RATE / 2), 3500 / (RATE / 2)], "band"), rng.standard_normal(n))
    src = src + breath * hiss / (np.abs(hiss).max() + 1e-9) * (0.6 + 0.4 * np.abs(smooth_noise(n, 4, 1)))
    a, b = (VOWELS[v] for v in rng.choice(list(vowels), 2))
    mix = 0.5 + 0.5 * np.sin(np.pi * (t * (0.6 + rng.random())))  # slur from one vowel to the other
    out = np.zeros(n)
    for k, bw in enumerate((90, 120, 170)):
        f = a[k] * (1 - mix) + b[k] * mix
        out += formant(src, f * (1 + smooth_noise(n, 3, 0.05)), bw) * (1.0, 0.6, 0.25)[k]
    out = out / (np.abs(out).max() + 1e-9)
    out = np.tanh(drive * out) / np.tanh(drive)
    tremor = 1 + 0.25 * np.sin(2 * np.pi * (4 + 3 * rng.random()) * np.linspace(0, seconds, n))
    out *= envelope(n, 0.12, min(0.5, seconds / 3)) * tremor
    out = signal.lfilter(*signal.butter(4, 3200 / (RATE / 2)), out)
    return out


def siren(seconds=7.0):
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    f = 640 + 260 * (0.5 + 0.5 * signal.sawtooth(2 * np.pi * t / 2.4, 0.5))  # rising and falling wail
    s = np.sin(2 * np.pi * np.cumsum(f) / RATE) + 0.3 * np.sin(4 * np.pi * np.cumsum(f) / RATE)
    s = signal.lfilter(*signal.butter(2, 1800 / (RATE / 2)), s)  # far off
    out = s.copy()
    for delay, gain in ((0.23, 0.45), (0.51, 0.3), (0.94, 0.18)):  # off the buildings
        d = int(delay * RATE)
        out[d:] += gain * s[:-d]
    return out * envelope(n, 1.5, 2.0)


def write(name, x):
    x = x / (np.abs(x).max() + 1e-9) * 0.7  # about -3 dB
    pcm = (x * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())


def main():
    os.makedirs(OUT, exist_ok=True)
    for i in range(1, 13):
        write(f"groan{i:02d}.wav", voice(1.4 + 1.6 * rng.random(), 55, 120, ("uh", "aa", "oh"), 0.25, 1.6, 0.25))
    for i in range(1, 6):
        write(f"yell{i}.wav", voice(0.8 + 0.6 * rng.random(), 140, 260, ("aa", "eh"), 0.45, 2.6, 0.5))
    write("siren.wav", siren())
    print("wrote", len(os.listdir(OUT)), "files to", os.path.normpath(OUT))


if __name__ == "__main__":
    sys.exit(main())
