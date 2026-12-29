#!/usr/bin/env python3
"""Makes audio/ui/radio.ogg, the old radio finding a station: a burst of static, a whistle that slides into tune and two soft pips, composed here from
noise and sines. Nothing sampled. Run from anywhere: python3 apps/godot/tools/sound/make_radio.py (needs numpy and ffmpeg)."""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "audio" / "ui" / "radio.ogg"
RATE = 48000
rng = np.random.default_rng(11)
n = int(RATE * 0.95)
t = np.arange(n) / RATE


def band(x, lo, hi):
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    keep = 1 / np.sqrt(1 + (f / hi) ** 8) * (1 - 1 / np.sqrt(1 + (f / lo) ** 6))
    return np.fft.irfft(spectrum * keep, len(x))


noise = rng.standard_normal(n)
# Static that comes in patches.
patch = np.repeat(rng.random(48) ** 1.6, n // 48 + 1)[:n]
static = band(noise, 700, 3400) * (0.25 + patch) * np.exp(-t * 3.4) * 1.5
slide = 1900 * np.exp(-t * 7) + 620
whistle = np.sin(2 * np.pi * np.cumsum(slide) / RATE) * np.exp(-((t - 0.16) / 0.12) ** 2) * 0.35
pips = sum(np.sin(2 * np.pi * 880 * t) * np.clip((t - a) / 0.006, 0, 1) * np.exp(-np.clip(t - a, 0, None) * 26) * (t > a) for a in (0.42, 0.58)) * 0.42
x = np.tanh((static + whistle + band(pips, 300, 2600)) * 1.3) * np.minimum(1, t / .004) * np.minimum(1, (t[-1] - t) / .12)
x = x / np.abs(x).max() * .5
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "radio.wav"
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(path), "-c:a", "libvorbis", "-q:a", "4", str(OUT)], check=True)
print("wrote", OUT)
