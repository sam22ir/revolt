"""Turns the clips of a rigged character file (.glb) into the motion library the figures are posed from (motion/library.json).

  python3 tools/blender/motion/import_motion.py <file.glb> [clip ...]      (from apps/godot; needs numpy, not Blender)

The library keeps, for every clip, where each joint is at 30 frames a second, in our axes: x forward, y to the figure's left, z up.
Only the joints' directions are used later (figure_pose.py), so any character's proportions will do. A clip already in the library is
replaced; the others stay. Any humanoid with the bone names in JOINTS works; for another skeleton, add its names there.
"""

import json
import os
import struct
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
LIBRARY = os.path.join(HERE, "library.json")
FPS = 30
# Our joint name: the bone's name in the file.
JOINTS = {
    "hips": "hips", "chest": "chest", "head": "head",
    "shoulder_l": "upperarm.l", "elbow_l": "lowerarm.l", "hand_l": "hand.l",
    "shoulder_r": "upperarm.r", "elbow_r": "lowerarm.r", "hand_r": "hand.r",
    "hip_l": "upperleg.l", "knee_l": "lowerleg.l", "ankle_l": "foot.l", "toe_l": "toes.l",
    "hip_r": "upperleg.r", "knee_r": "lowerleg.r", "ankle_r": "foot.r", "toe_r": "toes.r",
}


def read(path):
    data = open(path, "rb").read()
    size = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + size]), data[20 + size + 8:]


def accessor(doc, blob, index):
    a = doc["accessors"][index]
    view = doc["bufferViews"][a["bufferView"]]
    kind = {5126: np.float32, 5123: np.uint16, 5122: np.int16, 5121: np.uint8, 5120: np.int8}[a["componentType"]]
    width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    out = np.frombuffer(blob, kind, a["count"] * width, start).reshape(a["count"], width).astype(np.float64)
    if a.get("normalized"):
        out = np.maximum(out / np.iinfo(kind).max, -1.0)
    return out


def matrix(t, q, s):
    x, y, z, w = q / np.linalg.norm(q)
    m = np.eye(4)
    m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                          [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * s
    m[:3, 3] = t
    return m


def sample(times, values, t, turn, step):
    i = int(np.clip(np.searchsorted(times, t, "right") - 1, 0, len(times) - 1))
    if step or i == len(times) - 1:
        return values[i]
    a, b = values[i], values[i + 1]
    if turn and np.dot(a, b) < 0:
        b = -b
    f = np.clip((t - times[i]) / (times[i + 1] - times[i]), 0, 1)
    return a + (b - a) * f


def clip_joints(doc, blob, clip):
    nodes = doc["nodes"]
    index = {n.get("name"): i for i, n in enumerate(nodes)}
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    tracks, end = {}, 0.0
    for ch in clip["channels"]:
        smp = clip["samplers"][ch["sampler"]]
        if smp.get("interpolation") == "CUBICSPLINE":
            raise SystemExit("cubic tracks are not supported: export the file with linear keys")
        times = accessor(doc, blob, smp["input"])[:, 0]
        end = max(end, times[-1])
        tracks[ch["target"]["node"], ch["target"]["path"]] = (times, accessor(doc, blob, smp["output"]), smp.get("interpolation") == "STEP")
    rest = {"translation": (0, 0, 0), "rotation": (0, 0, 0, 1), "scale": (1, 1, 1)}
    frames = max(1, round(end * FPS))
    out = []
    for f in range(frames + 1):
        t = f / FPS
        world = {}

        def at(i):
            if i not in world:
                trs = []
                for path in ("translation", "rotation", "scale"):
                    if (i, path) in tracks:
                        times, values, step = tracks[i, path]
                        trs.append(sample(times, values, t, path == "rotation", step))
                    else:
                        trs.append(np.array(nodes[i].get(path, rest[path]), float))
                m = matrix(*trs)
                world[i] = at(parent[i]) @ m if i in parent else m
            return world[i]
        row = []
        for bone in JOINTS.values():
            p = at(index[bone])[:3, 3]
            row.append([round(float(v), 3) for v in (p[2], p[0], p[1])])
        out.append(row)
    return out


def main():
    path, wanted = sys.argv[1], sys.argv[2:]
    doc, blob = read(path)
    library = json.load(open(LIBRARY)) if os.path.exists(LIBRARY) else {"fps": FPS, "joints": list(JOINTS), "clips": {}}
    for clip in doc["animations"]:
        if wanted and clip["name"] not in wanted:
            continue
        library["clips"][clip["name"]] = clip_joints(doc, blob, clip)
        print("CLIP", clip["name"], len(library["clips"][clip["name"]]) - 1, "frames")
    with open(LIBRARY, "w") as f:
        json.dump(library, f, separators=(",", ":"), sort_keys=True)


if __name__ == "__main__":
    main()
