"""Renders the moving parts of buildings that need pictures of their own (visuals/parts/). Run from apps/godot:

  blender -b -P tools/blender/part_render.py -- flag

flag: the cloth of each land on no pole, blown to the screen's right, FRAMES frames of one wave in one row: flag.webp is Tamoura's,
flag_<land>.webp the others'. The countries are invented and so are their flags; the designs are the world map's
(scripts/map/flag_cloth.gd): change both together.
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
CREAM, INK = ck.rgb("f8edd2"), ck.rgb("241508")
# The upper colour, the band under it, how much is upper, and where the emblem sits along the cloth and down it.
FLAGS = {"algeria": ("e0a233", "ab3a22", 0.68, (0.32, 0.34)), "vietnam": ("3f7d55", "d9a93a", 0.80, (0.48, 0.42)), "island": ("d9553f", "1f5c6b", 0.50, (0.48, 0.50))}
CELL, TOP = (104, 84), (6, 16)
LONG, HIGH = 88.0, 52.0


def inside(p, ring):
    odd = False
    for (ax, ay), (bx, by) in zip(ring, ring[1:] + ring[:1]):
        if (ay > p[1]) != (by > p[1]) and p[0] < (bx - ax) * (p[1] - ay) / (by - ay) + ax:
            odd = not odd
    return odd


def close(p, line):
    """How far a point is from a line."""
    best = 1e9
    for (ax, ay), (bx, by) in zip(line, line[1:]):
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - ay) * dy) / max(1e-9, dx * dx + dy * dy)))
        best = min(best, math.hypot(p[0] - ax - dx * t, p[1] - ay - dy * t))
    return best


def emblem(land, x, y):
    """The colour of the emblem at (x, y), one unit from its middle to its edge, or None beside it."""
    if land == "algeria":
        star = [(math.cos(-math.pi / 2 + i * math.pi / 8) * (1.0 if i % 2 == 0 else 0.62), math.sin(-math.pi / 2 + i * math.pi / 8) * (1.0 if i % 2 == 0 else 0.62)) for i in range(16)]
        return CREAM if inside((x, y), star) else None
    if land == "vietnam":
        stalk = [(-0.95 + 1.35 * t, 0.95 - 1.75 * t + 0.75 * t * t) for t in (i / 8 for i in range(9))]
        tx, ty = stalk[-1]
        arc = [math.pi * i / 8 for i in range(9)]
        plume = [(tx - 0.28 + 0.62 * (1 - math.cos(a)), ty - 0.30 * math.sin(a) + 0.144 * (1 - math.cos(a))) for a in arc]
        plume += [(tx - 0.28 + 0.62 * (1 - math.cos(a)), ty + 0.16 * math.sin(a) + 0.144 * (1 - math.cos(a))) for a in arc[7:0:-1]]
        return CREAM if close((x, y), stalk) < 0.10 or inside((x, y), plume) else None
    if math.hypot(x, y) > 0.95:
        return None
    turn = [(math.cos(math.tau * 2.1 * t + 0.6) * 0.8 * t, math.sin(math.tau * 2.1 * t + 0.6) * 0.8 * t) for t in (i / 29 for i in range(30))]
    return INK if close((x, y), turn) < 0.075 else CREAM


def flag():
    for land in FLAGS:
        cloth(land)


def cloth(land):
    upper, band, field, middle = FLAGS[land]
    upper, band = ck.rgb(upper), ck.rgb(band)
    s, mat = cr.setup(), cr.material()
    k = ck.Kit(9, ck.BODY)
    right, toward = Vector((ck.S45, ck.S45, 0)), Vector((ck.S45, -ck.S45, 0))
    n, rows = 88, 52
    painted = [[emblem(land, (LONG * ((i + 0.5) / n - middle[0])) / (HIGH * 0.27), (HIGH * ((j + 0.5) / rows - middle[1])) / (HIGH * 0.27)) or (upper if (j + 0.5) / rows < field else band) for j in range(rows)] for i in range(n)]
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
        k.mesh(pts, faces, upper, ink, 0.4)
        for i in range(n):
            # The folds are painted, as on the camp's canvas: a light side and a dark one.
            p = math.tau * (1.35 * (i + 0.5) / n - f / FRAMES)
            tone = 1.0 + 0.22 * math.cos(p) * min(1.0, 3.0 * (i + 0.5) / n)
            for j in range(rows):
                k.cols[base + i * rows + j] = tuple(c * tone for c in painted[i][j])
        # The hoist: the rope it is tied with.
        k.rod(top + Vector((0, 0, 1)), top + Vector((0, 0, -HIGH - 1)), 1.0, 1.0, ck.rgb("d8ccb0"), None, 6)
    cr.add("flag", k, mat)
    img, _ = cr.shoot(s, (0, 0, CELL[0] * FRAMES, CELL[1]), cr.FINE, 0.8)
    cr.webp(os.path.join(os.getcwd(), "visuals", "parts", "flag", "flag%s.webp" % ("" if land == "algeria" else "_" + land)), camp_ink.shrink(img, cr.SHRINK), 92)
    print("PART flag", land, FRAMES, "frames", flush=True)


if __name__ == "__main__":
    for name in sys.argv[sys.argv.index("--") + 1:] or ["flag"]:
        {"flag": flag}[name]()
