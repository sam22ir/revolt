#!/usr/bin/env python3
"""Makes the sounds of the battle picture (audio/ui): rifles near and far, a shot glancing off a stone, a hit, a blow, something thrown.
Composed here from noise and sines, nothing sampled. Run from anywhere: python3 apps/godot/tools/sound/make_fight.py (numpy, ffmpeg)."""
import subprocess
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "audio" / "ui"
SR = 44100


def band(x, low, high):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    shape = 1 / np.sqrt(1 + (f / high) ** 6) * (1 - 1 / np.sqrt(1 + (f / max(low, 1)) ** 4))
    return np.fft.irfft(np.fft.rfft(x) * shape, len(x))


def write(name, x, peak):
    x = np.concatenate([x, np.zeros(int(SR * 0.02))])
    fade = int(SR * 0.03)
    x[-fade:] *= np.linspace(1, 0, fade)
    x = x / np.abs(x).max() * peak
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", str(OUT / (name + ".ogg"))], input=x.astype("<f4").tobytes(), check=True)
    print("wrote", name, "%.2f s" % (len(x) / SR))


def rifle(seed, far=False):
    rng = np.random.default_rng(seed)
    t = np.arange(int(SR * (0.75 if far else 0.62))) / SR
    n = rng.standard_normal(len(t))
    crack = band(n, 900, 6200 if not far else 1900) * np.exp(-t * 62)
    body = band(n, 120, 900) * np.exp(-t * 21) * 1.5
    thump = np.sin(2 * np.pi * (70 * t + 70 * (1 - np.exp(-t * 40)) / 40)) * np.exp(-t * 26) * 0.9
    # The hills give it back.
    back = np.zeros(len(t))
    for d, g in ((0.085, 0.30), (0.16, 0.2), (0.27, 0.13)):
        k = int(SR * (d + rng.random() * 0.02))
        back[k:] += band(n, 150, 1100)[: len(t) - k] * np.exp(-t[: len(t) - k] * 15) * g * (1.9 if far else 1.0)
    x = crack * (0.35 if far else 1.0) + body + thump * (0.5 if far else 1.0) + back
    return np.tanh(x * np.minimum(1, t / 0.0012) * 1.5)


for i in range(3):
    write("rifle%d" % (i + 1), rifle(20 + i), 0.75)
for i in range(2):
    write("far%d" % (i + 1), rifle(40 + i, True), 0.6)

rng = np.random.default_rng(5)
t = np.arange(int(SR * 0.42)) / SR
pitch = 2600 * np.exp(-t * 3.1) + 500 + 60 * np.sin(2 * np.pi * 31 * t)
ring = np.sin(2 * np.pi * np.cumsum(pitch) / SR) * np.exp(-t * 9) * 0.6 + band(rng.standard_normal(len(t)), 2000, 7000) * np.exp(-t * 90)
write("ricochet", ring * np.minimum(1, t / 0.001), 0.5)

t = np.arange(int(SR * 0.3)) / SR
n = rng.standard_normal(len(t))
write("thud", (np.sin(2 * np.pi * (62 * t + 40 * (1 - np.exp(-t * 30)) / 30)) * np.exp(-t * 17) + band(n, 100, 700) * np.exp(-t * 30) * 0.8) * np.minimum(1, t / 0.003), 0.6)
write("blow", (band(n, 300, 2400) * np.exp(-t * 46) * 1.4 + np.sin(2 * np.pi * (120 * t + 60 * (1 - np.exp(-t * 40)) / 40)) * np.exp(-t * 24)) * np.minimum(1, t / 0.002), 0.65)

t = np.arange(int(SR * 0.55)) / SR
n = rng.standard_normal(len(t))
air = sum(band(n, 250 + 350 * i, 600 + 700 * i) * np.exp(-((t - 0.12 - 0.07 * i) / 0.1) ** 2) for i in range(4))
write("whoosh", air, 0.4)
