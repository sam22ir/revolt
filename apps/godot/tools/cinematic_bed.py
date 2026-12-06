"""Makes the opening movie's sound bed (audio/cinematic_bed.ogg), all synthesised, so there is nothing to license: night wind and crickets,
a fire's crackle, footsteps on gravel, a low pad that opens at dawn and a few birds. The times follow CinematicModel.SHOTS
(night 0-6.2, fire 6.2-12.6, map 12.6-19.2, column 19.2-26.2, house 26.2-33.1, camp 33.1-40; the cues below are within 0.3 s of that and fade over a second or more). Needs numpy and ffmpeg.
Run from apps/godot:  python3 tools/cinematic_bed.py
"""
import subprocess
import numpy as np

SR = 32000
LENGTH = 40.6
N = int(SR * LENGTH)
T = np.arange(N) / SR
rng = np.random.default_rng(7)


def smooth(a, b, x):
    u = np.clip((x - a) / (b - a), 0.0, 1.0)
    return u * u * (3 - 2 * u)


def window(a, b, fade=1.0):
    """1 between a and b seconds, easing in and out over `fade`."""
    return smooth(a - fade, a + fade, T) * (1 - smooth(b - fade, b + fade, T))


def lowpass(x, k):
    out = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += k * (v - acc)
        out[i] = acc
    return out


def noise():
    return rng.standard_normal(N).astype(np.float32)


def band(x, lo, hi):
    return lowpass(x, hi) - lowpass(x, lo)


# Wind: two slowly breathing bands of noise, a little different in each ear.
def wind(seed_shift):
    n = band(noise(), 0.012, 0.08)
    lfo = 0.55 + 0.45 * np.sin(2 * np.pi * (0.07 * T + seed_shift)) * np.sin(2 * np.pi * (0.031 * T + 2 * seed_shift))
    return n * lfo * 1.6


# Crickets at night: pulses of a high tone, in short groups.
def crickets():
    tone = np.sin(2 * np.pi * 4300 * T) * 0.6 + np.sin(2 * np.pi * 4350 * T) * 0.4
    gate = (np.sin(2 * np.pi * 26 * T) > 0.2) * (np.sin(2 * np.pi * 1.7 * T) > 0.1)
    return tone * gate * window(0.0, 6.0, 1.2) * 0.012


# Fire: a bed of soft roar plus short random snaps.
def fire():
    roar = band(noise(), 0.01, 0.06) * 0.8
    snaps = np.zeros(N, np.float32)
    for _ in range(150):
        at = int(rng.uniform(6.0, 20.0) * SR)
        length = int(rng.uniform(0.004, 0.03) * SR)
        if at + length >= N:
            continue
        burst = rng.standard_normal(length).astype(np.float32) * np.exp(-np.arange(length) / (length * 0.25))
        snaps[at:at + length] += burst * rng.uniform(0.2, 0.9)
    return (roar + band(snaps, 0.05, 0.6) * 1.6) * window(6.5, 19.0, 1.0)


# Footsteps on gravel: a soft thump and a scuff, about every 0.55 s, getting nearer then going on.
def steps():
    out = np.zeros(N, np.float32)
    t = 19.6
    while t < 27.2:
        at = int(t * SR)
        length = int(0.16 * SR)
        k = np.arange(length) / SR
        thump = np.sin(2 * np.pi * 62 * k) * np.exp(-k / 0.035)
        scuff = band(rng.standard_normal(length).astype(np.float32), 0.03, 0.25) * np.exp(-k / 0.06)
        out[at:at + length] += (thump * 0.9 + scuff * 0.7) * rng.uniform(0.7, 1.0)
        t += 0.55 + rng.uniform(-0.03, 0.03)
    return out * window(19.5, 27.0, 1.5) * 0.55


# The pad: a low open fifth all the time, and a warmer chord that opens over the last shots.
def pad():
    drone = (np.sin(2 * np.pi * 55 * T) + 0.5 * np.sin(2 * np.pi * 82.5 * T + 0.4) + 0.25 * np.sin(2 * np.pi * 110.2 * T)) * 0.05
    drone *= 0.5 + 0.5 * smooth(0, 6, T)
    chord = np.zeros(N)
    for f, a in ((220, 1.0), (261.6, 0.8), (329.6, 0.6), (440, 0.35), (659.3, 0.18)):
        trem = 0.8 + 0.2 * np.sin(2 * np.pi * (0.23 + f / 4000) * T)
        chord += np.sin(2 * np.pi * f * T + f) * a * trem
    chord *= 0.028 * smooth(29.0, 36.5, T) * (1 - smooth(39.0, 40.5, T))
    return drone + chord


# Dawn birds: a few quick rising and falling chirps.
def birds():
    out = np.zeros(N)
    for start in (33.6, 34.1, 35.7, 36.0, 36.4, 38.0):
        at = int(start * SR)
        length = int(0.14 * SR)
        k = np.arange(length) / SR
        f = 3200 + 1400 * np.sin(np.pi * k / 0.14) + rng.uniform(-200, 200)
        chirp = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * k / 0.14) ** 2
        out[at:at + length] += chirp * 0.028
    return out


def mix():
    left = wind(0.0) * 0.5 * (0.7 + 0.3 * smooth(0, 5, T)) + crickets() + fire() * 0.55 + steps() + pad() + birds()
    right = wind(0.37) * 0.5 * (0.7 + 0.3 * smooth(0, 5, T)) + crickets() * 0.8 + fire() * 0.45 + steps() * 0.9 + pad() + birds() * 0.8
    out = np.stack([left, right], axis=1)
    out *= smooth(0.0, 1.6, T)[:, None] * (1 - smooth(LENGTH - 1.2, LENGTH, T))[:, None]
    peak = np.abs(out).max()
    # Loud enough to be an atmosphere on a phone: lifted, then rounded off softly instead of clipped.
    return (np.tanh(out / peak * 2.2) * 0.8).astype(np.float32)


if __name__ == "__main__":
    data = (mix() * 32767).astype("<i2")
    raw = "/tmp/cinematic_bed.raw"
    data.tofile(raw)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", raw,
                    "-c:a", "libvorbis", "-q:a", "3", "audio/cinematic_bed.ogg"], check=True)
    print("wrote audio/cinematic_bed.ogg")
