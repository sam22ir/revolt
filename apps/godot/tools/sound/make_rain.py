"""The rain over the camp (audio/camp/rain.ogg), made in code: a soft hiss, the patter of drops on leaves and cloth, and now and then one
closer by. It loops. Run from apps/godot: python3 tools/sound/make_rain.py"""

import os
import subprocess
import tempfile
import wave

import numpy as np

RATE, LONG, SEAM = 32000, 14.0, 2.0
rng = np.random.default_rng(31)


def shaped(n, curve):
    """Noise whose loudness at each frequency is curve(f)."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    out = np.fft.irfft(spec * curve(np.maximum(f, 1.0)), n)
    return out / np.abs(out).max()


def main():
    n = int(RATE * (LONG + SEAM))
    t = np.arange(n) / RATE
    hiss = shaped(n, lambda f: (f / 900) ** 0.4 / (1 + (f / 5200) ** 2.4) / (1 + (220 / f) ** 3))
    low = shaped(n, lambda f: 1 / (1 + (f / 420) ** 2) / (1 + (90 / f) ** 3))
    swell = 1 + 0.16 * np.sin(2 * np.pi * t / 7.0) + 0.09 * np.sin(2 * np.pi * t / 3.1 + 1)
    out = hiss * 0.30 * swell + low * 0.16
    # The patter: short knocks, most far, a few near.
    for near, count, loud in ((False, 1500, 0.10), (True, 110, 0.26)):
        for _ in range(count):
            at = int(rng.uniform(0, n - 2400))
            m = int(RATE * rng.uniform(0.004, 0.012 if not near else 0.03))
            k = np.arange(m) / RATE
            pitch = rng.uniform(1500, 5200) if not near else rng.uniform(700, 2100)
            knock = np.sin(2 * np.pi * pitch * k * (1 - 5 * k)) * np.exp(-k * (420 if not near else 190))
            out[at:at + m] += knock * loud * rng.uniform(0.3, 1.0)
    # The end melts into the beginning.
    s, keep = int(RATE * SEAM), int(RATE * LONG)
    ramp = np.sin(np.linspace(0, np.pi / 2, s))
    loop = out[:keep].copy()
    loop[:s] = out[:s] * ramp + out[keep:keep + s] * np.sqrt(1 - ramp ** 2)
    loop *= 0.036 / np.sqrt((loop ** 2).mean())
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "rain.wav")
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes((np.clip(loop, -1, 1) * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "3", "audio/camp/rain.ogg"], check=True)
    print("audio/camp/rain.ogg", "%.1f s" % LONG)


if __name__ == "__main__":
    main()
