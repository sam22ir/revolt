"""Makes audio/ui/alert.ogg: two soft hits on a frame drum, for an army on its way. Played once per army. Needs numpy and ffmpeg.
Run from apps/godot:  python3 -I tools/sound/make_alert.py
"""
import subprocess

import numpy as np

SR = 32000


def hit(pitch, loud, seconds=0.9):
    t = np.arange(int(SR * seconds)) / SR
    # The skin sinks in pitch as it settles; a breath of noise is the palm.
    phase = 2 * np.pi * np.cumsum(pitch * (1 + 0.35 * np.exp(-t * 34))) / SR
    skin = np.sin(phase) * np.exp(-t * 7.5) + 0.35 * np.sin(phase * 1.59) * np.exp(-t * 13) + 0.16 * np.sin(phase * 2.3) * np.exp(-t * 19)
    palm = np.convolve(np.random.default_rng(4).normal(size=t.size), np.ones(9) / 9, "same") * np.exp(-t * 70) * 0.35
    attack = np.minimum(1.0, t / 0.004)
    return (skin + palm) * attack * loud


out = np.zeros(int(SR * 1.5))
for at, pitch, loud in ((0.0, 82.0, 0.75), (0.34, 74.0, 1.0)):
    h = hit(pitch, loud)
    i = int(at * SR)
    out[i : i + h.size] += h[: out.size - i]
out *= 0.42 / np.abs(out).max()
out[-3200:] *= np.linspace(1, 0, 3200)
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", "audio/ui/alert.ogg"], input=out.astype("<f4").tobytes(), check=True)
