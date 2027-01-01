"""What the two sides of the battle picture take cover behind (art/battle/cover.webp): boulders in the colours of each ground, sandbags,
crates, a dry-stone wall, felled logs, sharpened stakes, all low enough for a kneeling rifle to look over, each with the shade it throws; and the
craters a bundle leaves (the game colours them like the ground they are in). Run from apps/godot:

  blender -b -P tools/blender/battle_cover.py              the sheet, and where each piece is in it (data/battle-cover.json)
  DRAFT=1 blender -b -P tools/blender/battle_cover.py      a rough one

Each lies along the fighters' front, square to the way they aim (figure.json "turn"), and is drawn as fine as they are ("detail").
"""

import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import camp_dress as cd  # noqa: E402
import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402

DETAIL = 1.7
# The room of one piece, painting px, and where its middle stands in it.
ROOM, FOOT = (340, 220), (140, 144)
COLUMNS = 5
# The front: square to the way ours aim.
FRONT = 18.0
MOSS, DARK_STONE, RED_STONE, TAN = ck.rgb("8c9276"), ck.rgb("5d5668"), ck.rgb("b9805f"), ck.rgb("c7a076")
PALE_WOOD, END = ck.rgb("8a6038"), ck.rgb("c79a62")


def boulders(col, seed):
    # Two ways of lying: a tall one to the left, or to the right.
    lie = ((-30, 4, 66, 46, 44), (26, 0, 72, 48, 38), (62, -10, 34, 30, 22), (-66, -8, 32, 28, 20)) if seed < 20 else ((34, 4, 62, 46, 46), (-22, 0, 80, 50, 36), (-68, -6, 36, 30, 24), (72, -8, 26, 24, 16))

    def make(k):
        k.rng.seed(seed)
        for x, y, w, d, h in lie:
            k.rock(Vector((x, y, h * 0.25)), (w, d, h * 1.5), upright=0.45, col=col, cuts=9, turn=k.rng.uniform(-20, 20))
    return make


def boulder(col, seed):
    def make(k):
        k.rng.seed(seed)
        k.rock(Vector((0, 0, 12)), (88, 54, 66), upright=0.4, col=col, cuts=10, turn=6)
        k.rock(Vector((46 if seed < 20 else -48, -12, 5)), (38, 30, 28), upright=0.4, col=col, cuts=8)
    return make


def sandbags(k):
    k.sandbags([Vector((-78, -6, 0)), Vector((-40, 2, 0)), Vector((40, 2, 0)), Vector((78, -6, 0))], 3)


def sandbags_short(k):
    k.sandbags([Vector((-52, -4, 0)), Vector((0, 2, 0)), Vector((52, -4, 0))], 3)


def crates(k):
    k.crate((-34, 2, 0), (46, 36, 34), 4)
    k.crate((20, 0, 0), (42, 38, 36), -5)
    k.crate((-32, 2, 34), (30, 26, 18), 14)
    k.barrel((60, -4, 0), 15, 36)


def wall(k):
    k.dry_wall([Vector((-84, 0, 0)), Vector((84, 0, 0))], 4, 10.0, 24.0, 25.0, ck.QUOIN)


def logs(k):
    for (x0, y0, x1, y1, z, r) in ((-84, -4, 80, 2, 12, 13), (-76, 16, 86, 14, 11, 12), (-80, 6, 74, 8, 31, 11.5)):
        a, b = Vector((x0, y0, z)), Vector((x1, y1, z))
        k.rod(a, b, r, r * 0.9, k.shade(PALE_WOOD, 0.1), None, 12, 1.0)
        way = (b - a).normalized()
        for end, out in ((a, -way), (b, way)):
            k.rod(end, end + out * 1.2, r * 0.82, r * 0.8, END, None, 12, 0.4)
    k.rod((20, -8, 14), (30, -34, 26), 4.0, 2.2, PALE_WOOD, None, 7, 1.0)


def stakes(k):
    for i, x in enumerate(range(-72, 73, 24)):
        for s in (1, -1):
            k.rod((x - 4 * s, 15 * s, 0), (x + 5 * s, -13 * s, 44 + 5 * (i % 2)), 3.4, 0.6, ck.rgb("4a3a34"), None, 7, 0.8)
    k.rod((-82, 0, 24), (82, 0, 24), 3.6, 3.4, ck.rgb("54423a"), None, 8, 0.8)
    for x, w, h in ((-40, 44, 24), (34, 50, 22)):
        k.rock(Vector((x, 8, 4)), (w, 30, h * 1.4), col=DARK_STONE, upright=0.4, cuts=8)



def crater(r, seed):
    """A bowl of burnt earth with a torn rim, and what it threw out round it."""
    def make(k):
        k.rng.seed(seed)
        n, rings = 44, ((0.0, 0.5), (0.42, 0.6), (0.66, 1.6), (0.86, 8.0), (1.0, 11.5), (1.2, 6.5), (1.5, 1.6), (1.72, 0.05))
        earth, burnt = ck.rgb("c09468"), ck.rgb("32261f")
        lump = [1 + k.rng.uniform(-0.09, 0.09) for _ in range(n)]
        high = [k.rng.uniform(0.55, 1.35) for _ in range(n)]
        points = [Vector((math.cos(math.tau * i / n) * r * q * lump[i], math.sin(math.tau * i / n) * r * q * lump[i], z * (high[i] if q > 0.7 else 1) * r / 46)) for q, z in rings for i in range(n)]
        ink = 0.56
        for a in range(len(rings) - 1):
            t = (0.0, 0.12, 0.42, 0.72, 0.9, 1.0, 1.0)[a]
            for i in range(n):
                streak = 1 - 0.34 * max(0.0, math.sin(i * 2.3) * math.sin(i * 0.9 + 1)) if a > 3 else 1.0
                col = tuple((b + (e - b) * t) * streak for b, e in zip(burnt, earth))
                j = (i + 1) % n
                k.faces.append([len(k.verts) + v for v in (a * n + i, a * n + j, (a + 1) * n + j, (a + 1) * n + i)][::-1])
                k.cols.append(col)
                k.inks.append(ink)
                k.texs.append(0.9)
        k.verts += [k.frame @ p for p in points]
        for i in range(int(r * 0.42)):
            a, q = k.rng.uniform(0, math.tau), k.rng.uniform(0.9, 2.05)
            big = k.rng.uniform(3, 9) * (1.25 if q < 1.3 else 0.8)
            k.stone((math.cos(a) * r * q, math.sin(a) * r * q, big * 0.35 + (5 if q < 1.25 else 0)), (big * 1.3, big, big * 0.8), k.rng.uniform(0, 180), k.shade(earth if i % 3 else ck.rgb("6b4e3a"), 0.12), jitter=0.25)
    return make


PIECES = {
    "crater": crater(34, 41), "crater_b": crater(37, 44), "crater_big": crater(62, 47),
    **{"%s_b" % n: make(c, s) for n, make, c, s in (
        ("boulders_tan", boulders, TAN, 23), ("boulder_tan", boulder, TAN, 25), ("boulders_red", boulders, RED_STONE, 27), ("boulder_red", boulder, RED_STONE, 28),
        ("boulders_moss", boulders, MOSS, 31), ("boulder_moss", boulder, MOSS, 32), ("boulders_dark", boulders, DARK_STONE, 34), ("boulder_dark", boulder, DARK_STONE, 35))},
    "boulders_tan": boulders(TAN, 3), "boulder_tan": boulder(TAN, 5),
    "boulders_red": boulders(RED_STONE, 7), "boulder_red": boulder(RED_STONE, 8),
    "boulders_moss": boulders(MOSS, 11), "boulder_moss": boulder(MOSS, 12),
    "boulders_dark": boulders(DARK_STONE, 14), "boulder_dark": boulder(DARK_STONE, 15),
    "sandbags": sandbags, "sandbags_short": sandbags_short, "crates": crates, "wall": wall, "logs": logs, "stakes": stakes,
}


def main():
    s, mat = cr.setup(), cr.material()
    scale = cr.OUT * DETAIL
    cells, facts = [], {}
    for name, make in PIECES.items():
        k = ck.Kit(sum(map(ord, name)), ck.BODY)
        k.frame = Matrix.Translation(k.ground(FOOT[0], FOOT[1])) @ Matrix.Rotation(math.radians(FRONT), 4, "Z")
        make(k)
        # Everything stands flat on the ground, however deep it was set.
        k.verts = [Vector((v.x, v.y, max(0.0, v.z))) for v in k.verts]
        img = cr.sprite(s, mat, k, (0, 0, *ROOM), scale * cr.SHRINK, cr.SHRINK, 0.62 * 1.1)
        seen = np.argwhere(img[..., 3] > 0.01)
        (y0, x0), (y1, x1) = np.maximum(seen.min(0) - 2, 0), seen.max(0) + 3
        cells.append((name, img[y0:y1, x0:x1], (FOOT[0] * scale - x0, FOOT[1] * scale - y0)))
        print("COVER", name, (int(x1 - x0), int(y1 - y0)), flush=True)
    rows = [cells[i:i + COLUMNS] for i in range(0, len(cells), COLUMNS)]
    wide = max(sum(c[1].shape[1] + 2 for c in row) for row in rows)
    high = sum(max(c[1].shape[0] for c in row) + 2 for row in rows)
    sheet, y = np.zeros((high, wide, 4), np.float32), 0
    for row in rows:
        x = 0
        for name, img, foot in row:
            h, w = img.shape[:2]
            sheet[y:y + h, x:x + w] = img
            facts[name] = {"rect": [x, y, w, h], "foot": [round(float(foot[0]), 1), round(float(foot[1]), 1)]}
            x += w + 2
        y += max(c[1].shape[0] for c in row) + 2
    cr.webp(os.path.join(os.getcwd(), "art", "battle", "cover.webp"), sheet, 92)
    with open(os.path.join(os.getcwd(), "data", "battle-cover.json"), "w") as f:
        json.dump({"px": round(scale, 4), "pieces": facts}, f, indent=1)
        f.write("\n")
    print("SHEET", sheet.shape, flush=True)


if __name__ == "__main__":
    main()
