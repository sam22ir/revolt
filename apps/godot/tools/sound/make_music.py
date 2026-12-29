"""Composes and plays the game's music and its small interface sounds, all from numpy: a breathy reed flute in the manner of the gasba, a
bendir (a frame drum with a snare's buzz) and a plucked bass string, in 6/8 over a drone on D. Nothing is sampled, so nothing is licensed.
Run from apps/godot:  python3 tools/sound/make_music.py      (audio/music/*.ogg, audio/ui/*.ogg)
"""
import subprocess

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 32000
EIGHTH = 0.29
rng = np.random.default_rng(5)
# The mode: D, E a quarter tone flat, F, G, A, B flat, C (the bayati colour of much of the Maghreb's flute music).
CENTS = {"D": 0, "E": 150, "F": 300, "G": 500, "A": 700, "B": 800, "C": 1000}


def hz(note):
    return 146.83 * 2 ** ((int(note[1]) - 3) + CENTS[note[0]] / 1200)


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def flute(notes, unit=EIGHTH, seed=1):
    """`notes`: (name or None, eighths). One breath from rest to rest: the pitch slides between notes, the breath hisses with it."""
    r = np.random.default_rng(seed)
    total = int(sum(n for _, n in notes) * unit * SR) + SR
    f, amp = np.zeros(total), np.zeros(total)
    at, last = 0, hz("A4")
    for i, (name, n) in enumerate(notes):
        length = int(n * unit * SR)
        if name is None:
            f[at: at + length] = last
            at += length
            continue
        k = np.arange(length) / SR
        goal = hz(name)
        fresh = i == 0 or notes[i - 1][0] is None
        # A quick step from above into a note that begins a breath, a slide between two.
        line = goal * (1 + (0.09 if fresh else (last / goal - 1)) * np.exp(-k / (0.028 if fresh else 0.035)))
        if n >= 3:
            wait = np.clip((k - 0.35) / 0.5, 0, 1)
            line = line * (1 + 0.009 * wait * np.sin(2 * np.pi * (5.0 + 0.5 * r.random()) * k))
        f[at: at + length] = line
        env = np.clip(k / (0.07 if fresh else 0.02), 0, 1) * (0.86 + 0.14 * np.exp(-k / 0.2))
        if i + 1 == len(notes) or notes[i + 1][0] is None:
            env = env * np.clip((k[-1] - k) / min(0.45, k[-1] * 0.6), 0, 1) ** 0.8
        else:
            env = env * (1 - 0.35 * np.exp(-(k[-1] - k) / 0.02))
        amp[at: at + length] = env
        last = goal
        at += length
    amp = np.convolve(amp, np.hanning(400) / np.hanning(400).sum(), "same")
    wobble = 1 + 0.05 * band(r.standard_normal(total), 2, 9) / 0.03 * 0.05
    phase = 2 * np.pi * np.cumsum(f * (1 + 0.0015 * band(r.standard_normal(total), 1, 6) * 20)) / SR
    tone = sum(a * np.sin(h * phase + p) for h, a, p in ((1, 1.0, 0), (2, 0.42, 0.6), (3, 0.30, 1.1), (4, 0.10, 0.2), (5, 0.06, 2.0)))
    # The breath: noise round the pitch and its octave, and air over the top.
    air = r.standard_normal(total)
    near = band(air, 500, 1500) * 1.5 + band(air, 2200, 5200) * 0.55
    return (tone * 0.36 + near * (0.20 + 0.18 * np.sin(phase))) * amp * wobble


def bendir(kind, power=1.0):
    k = np.arange(int(0.9 * SR)) / SR
    if kind == "dum":
        pitch = 78 * (1 + 0.55 * np.exp(-k / 0.018))
        skin = np.sin(2 * np.pi * np.cumsum(pitch) / SR) * np.exp(-k / 0.23) + 0.35 * np.sin(2 * np.pi * 171 * k) * np.exp(-k / 0.08)
        buzz, slap = 0.32, 0.25
    else:
        skin = 0.5 * np.sin(2 * np.pi * 262 * k) * np.exp(-k / 0.045) + 0.3 * np.sin(2 * np.pi * 418 * k) * np.exp(-k / 0.03)
        buzz, slap = 0.30, 0.6
    n = rng.standard_normal(len(k))
    snare = band(n, 700, 3400) * np.exp(-k / 0.16) * (0.55 + 0.45 * np.sin(2 * np.pi * 78 * k))
    hit = band(n, 1500, 7000) * np.exp(-k / 0.012)
    return (skin + snare * buzz + hit * slap) * power


def pluck(note, seconds=1.6, power=1.0, bright=0.5):
    f = hz(note)
    period = SR / f
    n, size = int(period), int(seconds * SR)
    # A plucked string (Karplus-Strong) with a skin belly under it: short, warm, a little dry.
    line = np.convolve(rng.uniform(-1, 1, n), np.ones(int(2 + 6 * (1 - bright))) / int(2 + 6 * (1 - bright)), "same")
    out = np.zeros(size)
    prev = 0.0
    for i in range(size):
        j = i % n
        v = line[j]
        line[j] = 0.994 * (0.5 * (v + prev))
        prev = v
        out[i] = v
    k = np.arange(size) / SR
    return (out * np.exp(-k / (seconds * 0.45)) + 0.35 * np.sin(2 * np.pi * f * k) * np.exp(-k / 0.18)) * power * np.clip((seconds - k) / 0.05, 0, 1)


def put(track, sound, seconds, wrap=False):
    at = int(seconds * SR)
    if wrap:
        idx = (at + np.arange(len(sound))) % len(track)
        np.add.at(track, idx, sound)
    elif at < len(track):
        end = min(len(track), at + len(sound))
        track[at:end] += sound[: end - at]


def room(x, seconds=1.8, wet=0.25, wrap=False):
    """A valley's echo, a little different in each ear."""
    out = []
    for s in (11, 12):
        k = np.arange(int(seconds * SR)) / SR
        ir = np.random.default_rng(s).standard_normal(len(k)) * np.exp(-k / (seconds * 0.22))
        ir = sosfilt(butter(1, 3200, "low", fs=SR, output="sos"), ir)
        ir[int(0.23 * SR): int(0.23 * SR) + 200] += 4 * np.hanning(200)
        ir /= np.sqrt((ir ** 2).sum())
        tail = fftconvolve(x, ir)
        y = x + wet * tail[: len(x)]
        if wrap:
            rest = tail[len(x):]
            y[: len(rest)] += wet * rest
        out.append(y)
    return np.stack(out, 1)


def save(path, stereo, rms_db, quality=4, mono=False):
    a = stereo.mean(1, keepdims=True) if mono else stereo
    p = (a.mean(1) ** 2)
    a = a * 10 ** ((rms_db - 10 * np.log10(p[p > p.max() * 1e-5].mean())) / 20)
    a = np.tanh(a / 0.9) * 0.9
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(a.shape[1]), "-i", "-", "-c:a", "libvorbis", "-q:a", str(quality), path],
                   input=a.astype("<f4").tobytes(), check=True)
    print("%-28s %5.1f s  peak %.2f" % (path, len(a) / SR, np.abs(a).max()))


A = [("A4", 3), ("G4", 1), ("F4", 2), ("G4", 4), (None, 2), ("F4", 2), ("E4", 1), ("D4", 3), ("D4", 4), (None, 2)]
B = [("D4", 1), ("F4", 1), ("G4", 1), ("A4", 3), ("B4", 2), ("A4", 1), ("G4", 3), ("A4", 2), ("G4", 1), ("F4", 1), ("E4", 2), ("D4", 5), (None, 1)]
C = [("D5", 4), ("C4", 2), ("B4", 2), ("A4", 4), ("C4", 1), ("B4", 1), ("A4", 1), ("G4", 3), ("A4", 5), (None, 1)]
D = [("G4", 1), ("A4", 1), ("B4", 1), ("A4", 3), ("G4", 2), ("F4", 1), ("G4", 3), ("F4", 1), ("E4", 1), ("F4", 1), ("E4", 1), ("D4", 2), ("D4", 5), (None, 1)]


def rest(bars):
    return [(None, 6 * bars)]


def theme(bars, melody, drums, strings, drone=0.03, seed=1, unit=EIGHTH):
    size = int(bars * 6 * unit * SR)
    out, dry = np.zeros(size), np.zeros(size)
    line = flute(melody, unit, seed)
    put(out, line, 0, True)
    for bar in range(bars):
        for beat, kind, power in drums(bar):
            put(dry, bendir(kind, power * (0.92 + 0.16 * rng.random())), (bar * 6 + beat) * unit + rng.uniform(-0.006, 0.006) + 0.01, True)
        for beat, note, power in strings(bar):
            put(dry, pluck(note, 1.7, power * (0.9 + 0.2 * rng.random()), 0.35), (bar * 6 + beat) * unit + 0.008, True)
    # The drone must close on itself: whole cycles over the loop.
    t = np.arange(size) / SR
    loop = size / SR
    low = 0
    for f, a in ((73.4, 1.0), (110.0, 0.55), (146.8, 0.5), (220.2, 0.16)):
        g = round(f * loop) / loop
        low = low + a * np.sin(2 * np.pi * g * t + f) * (0.75 + 0.25 * np.sin(2 * np.pi * round(loop * 0.09) / loop * t + f))
    return room(out * 0.85, 2.4, 0.5, True) + room(dry * 0.42, 1.2, 0.18, True) + (low * drone)[:, None]


def main():
    # The octaves turn over on D, so the C under D3 is C2.
    lines = {0: ["D3", "A3", "D3"], 1: ["D3", "A3", "C3"], 2: ["C2", "G3", "C2"], 3: ["D3", "A3", "D3"]}

    def strings(bar):
        a, b, c = lines[bar % 4]
        return [(0, a, 0.9), (2, b, 0.5), (3, c, 0.6), (5, b, 0.45)] if bar % 8 != 7 else [(0, a, 0.9), (3, b, 0.6)]

    def drums(bar):
        if bar < 4 or bar >= 34:
            return [(0, "dum", 0.55), (4, "tek", 0.2)]
        return [(0, "dum", 0.75), (2, "tek", 0.28), (3, "dum", 0.4), (4, "tek", 0.36), (5, "tek", 0.2)]

    day = rest(4) + A + rest(2) + B + A + rest(4) + C + B + rest(2) + D + A + rest(2)
    save("audio/music/camp_day.ogg", theme(int(sum(n for _, n in day) / 6), day, drums, strings), -21)

    night = rest(2) + [("D4", 5), ("F4", 1), ("E4", 4), (None, 2)] + rest(2) + [("A4", 5), ("G4", 1), ("F4", 2), ("G4", 3), (None, 1)] + rest(2) + A + rest(3) + [("D5", 6), ("C4", 2), ("B4", 1), ("A4", 2), (None, 1)] + rest(2) + D + rest(3)
    save("audio/music/camp_night.ogg", theme(int(sum(n for _, n in night) / 6), night, lambda b: [(0, "dum", 0.22)] if b % 4 == 0 else [],
                                             lambda b: [(0, "D3", 0.55), (3, "A3", 0.35)] if b % 2 == 0 else [(2, "C3", 0.3), (4, "A3", 0.25)], 0.045, 4, 0.34), -24)

    war = rest(2) + [("D4", 2), ("D4", 1), ("F4", 3), ("G4", 2), ("A4", 4), ("B4", 1), ("A4", 1), ("G4", 1), ("A4", 3), (None, 6)] + rest(1) + [("D5", 3), ("C4", 1), ("B4", 1), ("A4", 1), ("G4", 2), ("A4", 4), (None, 6)] + rest(1)
    bars = int(np.ceil(sum(n for _, n in war) / 6))
    save("audio/music/battle.ogg", theme(bars, war, lambda b: [(0, "dum", 1.0), (1, "tek", 0.45), (2, "tek", 0.6), (3, "dum", 0.9), (4, "dum", 0.55), (5, "tek", 0.65)],
                                         lambda b: [(0, "D3", 1.0), (3, "D3", 0.7)], 0.045, 7, 0.175), -19)

    def short(seconds, parts, wet=0.35):
        x = np.zeros(int(seconds * SR))
        for at, sound in parts:
            put(x, sound, at)
        k = np.arange(len(x)) / SR
        return room(x, 1.6, wet) * np.clip((seconds - k) / 0.25, 0, 1)[:, None]

    save("audio/ui/victory.ogg", short(4.4, [(0, bendir("dum")), (0.18, bendir("tek", 0.6)), (0.36, bendir("dum")), (0.54, bendir("tek", 0.7)), (0.63, bendir("tek", 0.7)), (0.72, bendir("dum", 1.2)),
                                            (0.72, pluck("D3", 2, 0.9)), (0.72, pluck("A3", 2, 0.6)), (0.05, 0.6 * flute([("D4", 1), ("F4", 1), ("G4", 1), ("A4", 1), ("D5", 9)], 0.17, 3))]), -18)
    save("audio/ui/defeat.ogg", short(5.0, [(0, bendir("dum", 0.7)), (1.5, bendir("dum", 0.5)), (0, pluck("D3", 2.4, 0.7)), (0.15, 0.55 * flute([("A4", 4), ("G4", 2), ("F4", 2), ("E4", 2), ("D4", 8)], 0.22, 9))], 0.5), -21)
    save("audio/ui/story.ogg", short(3.0, [(0, pluck("D3", 2, 0.6)), (0.1, pluck("A3", 1.6, 0.4)), (0.25, 0.55 * flute([("A4", 1), ("B4", 1), ("A4", 6)], 0.22, 5))], 0.45), -21)
    save("audio/ui/march.ogg", short(2.8, [(i * 0.21, bendir(k, p)) for i, (k, p) in enumerate((("dum", 1), ("tek", 0.4), ("tek", 0.6), ("dum", 0.9), ("tek", 0.4), ("tek", 0.6), ("dum", 1.1)))]), -18)

    def knock(f, tau, power=1.0, click=0.5):
        k = np.arange(int(0.22 * SR)) / SR
        body = sum(a * np.sin(2 * np.pi * f * m * k) * np.exp(-k / (tau / m ** 0.5)) for m, a in ((1, 1), (2.72, 0.4), (5.1, 0.15)))
        return (body + click * band(rng.standard_normal(len(k)), 1800, 6000) * np.exp(-k / 0.004)) * power

    def coin(f, power=1.0):
        k = np.arange(int(0.5 * SR)) / SR
        return sum(a * np.sin(2 * np.pi * f * m * k) * np.exp(-k / t) for m, a, t in ((1, 1, 0.13), (2.41, 0.6, 0.09), (3.93, 0.4, 0.05))) * power

    small = lambda s, parts, wet=0.06: short(s, parts, wet)
    save("audio/ui/tap.ogg", small(0.16, [(0, knock(430, 0.022, 1, 0.3))], 0.0), -24, 4, True)
    save("audio/ui/open.ogg", small(0.3, [(0, knock(260, 0.04, 0.8, 0.2)), (0.07, knock(390, 0.03, 0.6, 0.2))]), -24, 4, True)
    save("audio/ui/close.ogg", small(0.3, [(0, knock(390, 0.03, 0.7, 0.2)), (0.07, knock(240, 0.045, 0.7, 0.2))]), -25, 4, True)
    save("audio/ui/no.ogg", small(0.4, [(0, knock(150, 0.06, 1, 0.15)), (0.12, knock(125, 0.08, 1, 0.15))]), -22, 4, True)
    save("audio/ui/coins.ogg", small(0.8, [(0, coin(2100, 0.5)), (0.06, coin(2650, 0.45)), (0.13, coin(1900, 0.5)), (0.2, coin(3000, 0.35)), (0, knock(300, 0.03, 0.5))]), -23, 4, True)
    save("audio/ui/build.ogg", small(0.9, [(0, knock(310, 0.05, 1, 0.9)), (0.24, knock(300, 0.05, 1, 0.9)), (0.48, knock(330, 0.055, 1.1, 0.9))], 0.12), -20, 4, True)
    save("audio/ui/built.ogg", small(2.4, [(0, bendir("dum", 0.9)), (0, pluck("D3", 2, 0.8)), (0.12, pluck("A3", 1.8, 0.6)), (0.24, pluck("D4", 1.8, 0.6)), (0.36, pluck("F4", 1.8, 0.5)), (0.48, pluck("A4", 1.6, 0.5)), (0.48, bendir("tek", 0.4))], 0.3), -20, 4, True)
    save("audio/ui/reward.ogg", small(1.8, [(0, pluck("D4", 1.4, 0.7)), (0.09, pluck("F4", 1.4, 0.6)), (0.18, pluck("A4", 1.4, 0.6)), (0.27, pluck("D5", 1.4, 0.6)), (0.27, coin(2350, 0.2))], 0.25), -21, 4, True)


if __name__ == "__main__":
    main()
