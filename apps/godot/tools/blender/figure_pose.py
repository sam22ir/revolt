"""Where a figure's joints are at any moment of a clip, from the motion library (motion/import_motion.py). No Blender here.

The clips come from a character with other proportions, so only the directions between its joints are taken and our own bone lengths
are laid along them. Units are painting px, x forward, y to the figure's left, z up, the ground at 0.
"""

import json
import math
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
THIGH, SHIN, FOOT = 17.0, 16.5, 6.0
UPPER_ARM, FOREARM = 12.6, 12.6
TRUNK, NECK = 23.0, 11.5
HIP_HALF, SHOULDER_HALF = 4.4, 9.2
ANKLE_HEIGHT, SEAT = 3.0, 8.5
# The source character is broad and short: its limbs stand out more than a person's do.
ARM_SPREAD, LEG_SPREAD = 0.45, 0.55
# It also moves like a cartoon hero: its limbs are drawn this much of the way back towards someone standing at rest.
EASE = {"legs": 0.4, "shins": 0.62, "arms": 0.35}
REST = {"elbow": (-0.06, 0.12, -1.0), "hand": (0.22, 0.0, -1.0), "knee": (0.03, 0.03, -1.0), "ankle": (-0.05, 0.0, -1.0)}

_library = None


def library():
    global _library
    if _library is None:
        _library = json.load(open(os.path.join(HERE, "motion", "library.json")))
        _library["index"] = {j: i for i, j in enumerate(_library["joints"])}
    return _library


def unit(v):
    return v / max(1e-9, float(np.linalg.norm(v)))


def raw(clip, t):
    """The source's joints at phase t (0 to 1) of a clip."""
    frames = library()["clips"][clip]
    f = t * (len(frames) - 1)
    i = min(int(f), len(frames) - 2)
    a, b = np.array(frames[i]), np.array(frames[i + 1])
    at = a + (b - a) * (f - i)
    return {name: at[k] for name, k in library()["index"].items()}


def pose(clip, t, stiff=1.0, ease=None):
    """Our joints at phase t: a dict of points. `ease` changes EASE for a clip (0 is the source's own swing). `stiff` under 1 calms the clip down towards its own average (an old man's idle)."""
    src = raw(clip, t)
    ease = {**EASE, **(ease or {})}
    if stiff < 1.0:
        n = 12
        mean = {}
        for i in range(n):
            for k, v in raw(clip, i / n).items():
                mean[k] = mean.get(k, 0) + v / n
        src = {k: mean[k] + (v - mean[k]) * stiff for k, v in src.items()}
    out = {}
    out["hips"] = np.zeros(3)
    out["chest"] = unit(src["chest"] - src["hips"]) * TRUNK
    neck = unit(src["head"] - src["chest"])
    out["head"] = out["chest"] + neck * NECK
    # How far the hips and the shoulders are turned against each other.
    for part, half, centre in (("hip", HIP_HALF, "hips"), ("shoulder", SHOULDER_HALF, "chest")):
        across = unit(src[part + "_l"] - src[part + "_r"])
        out[part + "_l"], out[part + "_r"] = out[centre] + across * half, out[centre] - across * half
    for side, s in (("l", 1), ("r", -1)):
        def lay(a, b, length, spread):
            d = unit(unit(src[b + "_" + side] - src[a + "_" + side]) * (1, spread, 1))
            much = ease[{"knee": "legs", "ankle": "shins"}.get(b, "arms")]
            return unit(d * (1 - much) + unit(np.array(REST[b]) * (1, s, 1)) * much) * length
        out["elbow_" + side] = out["shoulder_" + side] + lay("shoulder", "elbow", UPPER_ARM, ARM_SPREAD)
        out["hand_" + side] = out["elbow_" + side] + lay("elbow", "hand", FOREARM, ARM_SPREAD)
        out["knee_" + side] = out["hip_" + side] + lay("hip", "knee", THIGH, LEG_SPREAD)
        out["ankle_" + side] = out["knee_" + side] + lay("knee", "ankle", SHIN, LEG_SPREAD)
        toe = src["toe_" + side] - src["ankle_" + side]
        # The source's foot points down from its ankle even when it stands flat.
        toe = unit(toe * (1, 0.4, 1)) + np.array((0, 0, 0.45))
        out["toe_" + side] = out["ankle_" + side] + unit(toe) * FOOT
    # Whatever is lowest rests on the ground.
    low = min(min(out["ankle_" + s][2] - ANKLE_HEIGHT, out["toe_" + s][2] - ANKLE_HEIGHT + 1.0) for s in "lr")
    low = min(low, out["hips"][2] - SEAT)
    return {k: v - np.array((0, 0, low)) for k, v in out.items()}


def stride(clip, ease=None, frames=48):
    """How far a walking figure gets in one cycle, in painting px: how far the foot on the ground slides back under it."""
    total = 0.0
    for i in range(frames):
        a, b = pose(clip, i / frames, 1.0, ease), pose(clip, (i + 1) / frames, 1.0, ease)
        side = min("lr", key=lambda s: a["ankle_" + s][2] + b["ankle_" + s][2])
        total += max(0.0, a["ankle_" + side][0] - b["ankle_" + side][0])
    return total


def reach(shoulder, hand, bend=(-0.6, 0.0, -1.0)):
    """The elbow of an arm whose hand is held at a point; the point is pulled in when it is out of reach."""
    d = hand - shoulder
    dist = min(float(np.linalg.norm(d)), UPPER_ARM + FOREARM - 0.2)
    hand = shoulder + unit(d) * dist
    along = (UPPER_ARM ** 2 - FOREARM ** 2 + dist ** 2) / (2 * dist)
    out = math.sqrt(max(0.0, UPPER_ARM ** 2 - along ** 2))
    side = np.array(bend, float) - unit(d) * float(np.dot(bend, unit(d)))
    return shoulder + unit(d) * along + unit(side) * out, hand
