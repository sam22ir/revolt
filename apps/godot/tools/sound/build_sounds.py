"""Turns the sounds and lines downloaded from ElevenLabs into the game's files: beds that loop without a seam (audio/camp), one-shots, and
one clip per line of the camp's people (audio/people/<who>_<line>.ogg), cut by the word times that come with the speech. Needs numpy, ffmpeg.
Run from apps/godot, with the folder of the downloads (see audio/README.md):  python3 -I tools/sound/build_sounds.py /path/to/downloads
"""
import json
import subprocess
import sys

import numpy as np

SR = 32000
# name: (the loudness to bring it to, in dB RMS of its sounding part)
BEDS = {"wind": -30, "stream": -26, "fire": -27, "birds": -31, "night": -32, "camp": -28, "hammer": -24, "column": -25, "shots": -24}
SHOTS = {"charge": -19, "cheer": -20, "youyou": -21, "mule": -24, "crates": -19, "letter": -23}
# The lines in the order they were spoken; the names are the last part of the keys people.<who>.say.*
LINES = {
    "salah": ["hello1", "hello2", "night", "building", "built", "idle"],
    "rabah": ["hello1", "hello2", "night", "leaving", "back", "beaten"],
    "kaddour": ["hello1", "hello2", "night", "story", "ready", "lost"],
    "yamina": ["hello1", "hello2", "night", "low", "full", "feast"],
    "zohra": ["hello1", "hello2", "night", "hurt", "bring"],
}
SEAM = 0.6


def decode(path, channels):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-ac", str(channels), "-ar", str(SR), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, channels).astype(np.float64)


def encode(a, path, quality):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(a.shape[1]), "-i", "-", "-c:a", "libvorbis", "-q:a", str(quality), path],
                   input=a.astype("<f4").tobytes(), check=True)
    print("%-34s %5.1f s  peak %.2f" % (path, len(a) / SR, np.abs(a).max()))


def loudness(a):
    """RMS of the frames that are not silence."""
    n = SR // 50
    p = (a[: len(a) // n * n].mean(1) ** 2).reshape(-1, n).mean(1)
    return 10 * np.log10(p[p > p.max() * 10 ** -4].mean() + 1e-12)


def level(a, target):
    a = a * 10 ** ((target - loudness(a)) / 20)
    # Peaks are rounded off, not clipped.
    over = 0.7
    big = np.abs(a) > over
    a[big] = np.sign(a[big]) * (over + (1 - over) * np.tanh((np.abs(a[big]) - over) / (1 - over)))
    return a * 0.95


def bed(a):
    """The end laid over the start, equal power, so the loop has no seam (and none of the mp3's silent edge)."""
    a = a[int(0.06 * SR): len(a) - int(0.06 * SR)]
    n = int(SEAM * SR)
    t = np.linspace(0, np.pi / 2, n)[:, None]
    body = a[n:].copy()
    body[-n:] = body[-n:] * np.cos(t) + a[:n] * np.sin(t)
    return body


def edges(a, ms=12):
    n = int(ms / 1000 * SR)
    a[:n] *= np.linspace(0, 1, n)[:, None]
    a[-n:] *= np.linspace(1, 0, n)[:, None]
    return a


def trimmed(a, floor=0.012):
    env = np.convolve(np.abs(a).max(1), np.ones(320) / 320, "same")
    on = np.where(env > floor * np.abs(a).max())[0]
    return a[max(0, on[0] - 600): min(len(a), on[-1] + 2600)]


def main(src):
    for name, db in BEDS.items():
        encode(level(bed(decode(f"{src}/{name}.mp3", 1)), db), f"audio/camp/{name}.ogg", 3)
    for name, db in SHOTS.items():
        encode(edges(level(trimmed(decode(f"{src}/{name}.mp3", 1)), db)), f"audio/camp/{name}.ogg", 4)
    for who, names in LINES.items():
        words, said = json.load(open(f"{src}/{who}.json")), [[]]
        for w in words:
            if w["text"].startswith("[long"):
                said.append([])
            if "[" not in w["text"] and "]" not in w["text"]:
                said[-1].append((w["start"], w["end"]))
        assert len(said) == len(names), (who, len(said))
        voice = decode(f"{src}/{who}.mp3", 1)
        for i, name in enumerate(names):
            start = said[i][0][0] - 0.12
            stop = min(said[i][-1][1] + 0.35, said[i + 1][0][0] - 0.12 if i + 1 < len(names) else 1e9)
            clip = voice[max(0, int(start * SR)): int(stop * SR)].copy()
            encode(edges(level(trimmed(clip, 0.02), -19), 20), f"audio/people/{who}_{name}.ogg", 4)


if __name__ == "__main__":
    main(sys.argv[1])
