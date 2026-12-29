#!/usr/bin/env python3
"""Makes audio/ui/blast.ogg, the blow that opens a gate in the battle picture: a low thump, a crack and falling stones, composed here from
noise and a sine. Nothing sampled. Run from anywhere: python3 apps/godot/tools/sound/make_blast.py (needs numpy and ffmpeg)."""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "audio" / "ui" / "blast.ogg"
RATE = 48000
rng = np.random.default_rng(7)
n = int(RATE * 1.9)
t = np.arange(n) / RATE


def low(x, cut):
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    return np.fft.irfft(spectrum / np.sqrt(1 + (f / cut) ** 6), len(x))


noise = rng.standard_normal(n)
boom = np.sin(2 * np.pi * (46 * t + 34 * (1 - np.exp(-t * 9)) / 9)) * np.exp(-t * 4.2)
body = low(noise, 420) * np.exp(-t * 3.6) * 3.2
crack = low(noise, 5200) * np.exp(-t * 34) * .9
stones = np.zeros(n)
for _ in range(26):
    a = int(RATE * (.22 + rng.random() * 1.1))
    m = int(RATE * .05)
    stones[a:a + m] += low(rng.standard_normal(m), 1800) * np.exp(-np.arange(m) / (RATE * .012)) * .5 * np.exp(-a / RATE * 1.6) * rng.random()
x = np.tanh((boom + body + crack + stones) * np.minimum(1, t / .003) * np.minimum(1, (t[-1] - t) / .2) * 1.2)
x = x / np.abs(x).max() * .8
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "blast.wav"
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(path), "-c:a", "libvorbis", "-q:a", "4", str(OUT)], check=True)
print("wrote", OUT)
