"""Renders the moving parts of buildings that need pictures of their own (visuals/parts/). Run from apps/godot:

  blender -b -P tools/blender/part_render.py -- flag

flag: a plain red cloth on no pole, blown to the screen's right, FRAMES frames of one wave in one row. No emblem: the camp is fictional
(GDD §6), as in the opening movie (cine_shots.flag).
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402,F401  (gives mathutils when Blender is used as a Python module)
from mathutils import Vector  # noqa: E402

import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402

FRAMES = 12
FLAG = ck.rgb("b8412f")
CELL, TOP = (104, 84), (6, 16)
LONG, HIGH = 88.0, 52.0


def flag():
    s, mat = cr.setup(), cr.material()
    k = ck.Kit(9, ck.BODY)
    right, toward = Vector((ck.S45, ck.S45, 0)), Vector((ck.S45, -ck.S45, 0))
    n, rows = 26, 6
    for f in range(FRAMES):
        top = k.ground(f * CELL[0] + TOP[0], TOP[1], 0.0)
        ink = 0.51 + 0.02 * f

        def at(u, v):
            """A point of the cloth: u along it, v down it. The ripple runs out from the pole and grows."""
            p = math.tau * (1.35 * u - f / FRAMES) - v * 0.5
            swing = 12.0 * u ** 0.75
            return (top + right * (u * LONG * (1 - 0.05 * math.cos(p) * u)) + toward * (math.sin(p) * swing)
                    + Vector((0, 0, -v * HIGH * (1 - 0.1 * u) - 7 * u * u + 0.32 * math.cos(p + 0.6) * swing)))
        pts = [at(i / n, j / rows) for i in range(n + 1) for j in range(rows + 1)]
        faces = [[i * (rows + 1) + j, i * (rows + 1) + j + 1, (i + 1) * (rows + 1) + j + 1, (i + 1) * (rows + 1) + j] for i in range(n) for j in range(rows)]
        base = len(k.faces)
        k.mesh(pts, faces, FLAG, ink, 0.4)
        for i in range(n):
            # The folds are painted, as on the camp's canvas: a light side and a dark one.
            p = math.tau * (1.35 * (i + 0.5) / n - f / FRAMES)
            tone = 1.0 + 0.22 * math.cos(p) * min(1.0, 3.0 * (i + 0.5) / n)
            for j in range(rows):
                k.cols[base + i * rows + j] = tuple(c * tone for c in FLAG)
        # The hoist: the rope it is tied with.
        k.rod(top + Vector((0, 0, 1)), top + Vector((0, 0, -HIGH - 1)), 1.0, 1.0, ck.rgb("d8ccb0"), None, 6)
    cr.add("flag", k, mat)
    img, _ = cr.shoot(s, (0, 0, CELL[0] * FRAMES, CELL[1]), cr.FINE, 0.8)
    cr.webp(os.path.join(os.getcwd(), "visuals", "parts", "flag", "flag.webp"), camp_ink.shrink(img, cr.SHRINK), 92)
    print("PART flag", FRAMES, "frames", flush=True)


if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--") + 1:] or ["flag"]:
        {"flag": flag}[name]()
