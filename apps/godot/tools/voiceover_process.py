"""Turns the narration takes downloaded from ElevenLabs into the game's clips (audio/vo/<lang>/<shot id>.ogg): trims the silence round the
speech, levels each line to the same loudness, limits the peaks, fades the edges and encodes ogg. Needs numpy and ffmpeg.
Run from apps/godot, with a folder that holds 1.mp3 .. 6.mp3 (night, fire, map, column, house, camp, the order of CinematicModel.SHOTS):
    python3 -I tools/voiceover_process.py en /path/to/en_takes
See audio/vo/README.md for how the takes are made.
"""
import subprocess
import sys

import numpy as np

SR = 44100
SHOTS = ["night", "fire", "map", "column", "house", "camp"]
TARGET_RMS_DB = -20.0     # loudness of the speech itself
SILENCE_DB = -45.0        # below this a 20 ms frame counts as silence
LEAD_S, TAIL_S = 0.05, 0.12


def db(x: float) -> float:
    return 20 * np.log10(max(x, 1e-9))


def decode(path: str) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).copy()


def main(lang: str, src: str) -> None:
    for n, shot in enumerate(SHOTS, 1):
        a = decode(f"{src}/{n}.mp3")
        win = int(0.02 * SR)
        frames = np.sqrt(np.convolve(a ** 2, np.ones(win) / win, "same"))
        loud = np.where(frames > 10 ** (SILENCE_DB / 20))[0]
        start, end = max(0, loud[0] - int(LEAD_S * SR)), min(len(a), loud[-1] + int(TAIL_S * SR))
        speech = frames[start:end] > 10 ** (SILENCE_DB / 20)
        a = a[start:end]
        gain = TARGET_RMS_DB - db(float(np.sqrt((a[speech] ** 2).mean())))
        a *= 10 ** (gain / 20)
        fade = int(0.02 * SR)
        a[:fade] *= np.linspace(0, 1, fade)
        a[-fade:] *= np.linspace(1, 0, fade)
        out = f"audio/vo/{lang}/{shot}.ogg"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                        "-af", "alimiter=limit=0.84:attack=5:release=60:level=disabled", "-c:a", "libvorbis", "-q:a", "4", out],
                       input=a.astype("<f4").tobytes(), check=True)
        print(f"{out}  {len(a) / SR:.2f} s  gain {gain:+.1f} dB")


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("en", "ar"):
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
