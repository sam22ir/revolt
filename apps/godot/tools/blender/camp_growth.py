"""What a building gains at each level between its looks, so that every upgrade shows: a lamp, a bed of flowers, a cart, pennants on the
roof (31 Dec 2026). A thing gained stays: level 7 shows all that came at 2, 4, 5 and 7. Run from apps/godot, after the ground and the looks:

  [LAND=vietnam|island] blender -b -P tools/blender/camp_growth.py -- [id ...]        art/camp[_<land>]/growth/<id>_<look>_<n>.webp
  [LAND=...] blender -b -P tools/blender/camp_growth.py -- preview <out.png> <id>:<level> [scale]

GAINS says what comes when. Nobody places these by hand: each thing asks for a spot by the front or the right wall, and gets the nearest
one that is level, dry, in sight, clear of the building in all its later looks, of its door and name plate, of everything that stands or
grows there, and of the ways people walk (scripts/base/camp_places.gd). Each is a picture of its own over each look it is seen with, and only what it
changes is kept; the game lays those of the level over the building ("<id>_gains" in data/camp-art[-<land>].json, farthest first: the
level it comes at, its place in the picture by look, and the lamps that shine at night).
"""

import contextlib
import json
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
import numpy as np  # noqa: E402

import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402

if cr.LAND:
    import camp_lands
    camp_lands.dress_for(cr.LAND)
import camp_dress as dress  # noqa: E402
import camp_houses as houses  # noqa: E402
import camp_still as still  # noqa: E402
import camp_supplies as supplies  # noqa: E402
import camp_terrain as old  # noqa: E402
import camp_valley as cv  # noqa: E402

UPWARD = Vector((0, 0, 1))
LEVELS = range(2, 11)
LOOK_FROM = (1, 3, 6, 9)  # CampArt.LOOK_FROM
GOLD, CREAM = ck.rgb("d9a93a"), ck.rgb("f4e8cc")
# The land's own colours, as on its flag (scripts/map/flag_cloth.gd).
COLOURS = {"": ("e0a233", "ab3a22"), "vietnam": ("3f7d55", "d9a93a"), "island": ("d9553f", "1f5c6b")}[cr.LAND]
UPPER, BAND = (ck.rgb(c) for c in COLOURS)
# Which way a building's door opens, and where along that wall (a share of it): nothing stands before it.
DOORS = {"hq": ("right", 0.56), "barracks": ("front", 0.5), "armory": ("front", 0.5), "hero_hall": ("right", 0.2), "treasury": ("right", 0.75), "farm": ("front", 0.42), "watchtower": ("front", 0.5),
         "infirmary": ("right", 0.5), "academy": ("right", 0.5)}

# (level, thing, wall, how far along it from the front corner). "roof" things need no spot.
GAINS = {
    "hq": [(2, "lamp", "right", 0.2), (4, "map_table", "front", 0.55), (5, "pennants", "right", 0.9), (7, "banner", "front", 0.15), (8, "cart", "right", 0.5), (10, "banner", "right", 0.1), (10, "crown", "roof", 0)],
    "barracks": [(2, "dummies", "front", 0.9), (4, "lamp", "front", 0.3), (5, "drum", "right", 0.1), (7, "targets", "right", 0.6), (8, "pennants", "front", 0.7), (10, "banner", "front", 0.25), (10, "crown", "roof", 0)],
    "armory": [(2, "anvil", "front", 0.85), (4, "lamp", "right", 0.1), (5, "crates", "right", 0.6), (7, "grindstone", "front", 0.3), (8, "pennants", "right", 0.4), (10, "banner", "front", 0.1), (10, "cart", "right", 0.9)],
    "hero_hall": [(2, "lamp", "front", 0.2), (4, "rug", "right", 0.7), (5, "flowers", "front", 0.5), (7, "pennants", "right", 0.15), (8, "bell", "front", 0.8), (10, "banner", "front", 0.1), (10, "crown", "roof", 0)],
    "treasury": [(2, "chest", "front", 0.6), (4, "lamp", "right", 0.15), (5, "scales", "right", 0.45), (7, "sacks", "front", 0.9), (8, "cart", "right", 0.9), (10, "banner", "front", 0.15), (10, "pennants", "right", 0.3)],
    "farm": [(2, "baskets", "front", 0.7), (4, "coop", "right", 0.4), (5, "lamp", "front", 0.15), (7, "hives", "right", 0.8), (8, "cart", "front", 0.9), (10, "pennants", "right", 0.1), (10, "flowers", "front", 0.35)],
    "watchtower": [(2, "brazier", "front", 0.3), (4, "crates", "right", 0.6), (5, "lamp", "right", 0.1), (7, "bell", "front", 0.8), (8, "pennants", "right", 0.9), (10, "banner", "front", 0.1), (10, "crown", "roof", 0)],
    "infirmary": [(2, "jars", "right", 0.2), (4, "herbs", "front", 0.6), (5, "lamp", "front", 0.1), (7, "herb_rack", "right", 0.8), (8, "cistern", "front", 0.9), (10, "flowers", "right", 0.4), (10, "pennants", "front", 0.4)],
    "academy": [(2, "lamp", "right", 0.1), (4, "flowers", "front", 0.7), (5, "sundial", "right", 0.7), (7, "shelf", "front", 0.4), (8, "small_tree", "front", 0.95), (10, "pennants", "right", 0.3), (10, "crown", "roof", 0)],
}


INSTEAD = ["flowers", "jars", "sundial", "drum"]


# ---- The things. Each stands at `p` (a world point on the ground); `turn` in degrees; what a roof needs comes as `top`.


@contextlib.contextmanager
def set_at(k, p, turn=0.0, s=1.0):
    keep = k.frame
    k.frame = keep @ Matrix.Translation(p) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(s, 4)
    yield
    k.frame = keep


O = Vector((0, 0, 0))


def lamp(k, p, top):
    dress.lantern(k, p, 66)
    for i in range(5):
        a = math.tau * i / 5
        k.stone(p + Vector((math.cos(a) * 7, math.sin(a) * 7, 3)), (9, 8, 7), math.degrees(a), k.shade(ck.QUOIN, 0.1), jitter=0.12)


def banner(k, p, top):
    """A tall cloth on a pole with a crossbar, in the land's colours."""
    h, w = 138.0, 19.0
    along = Vector((ck.S45, ck.S45, 0))
    out = Vector((ck.S45, -ck.S45, 0))
    k.rod(p - UPWARD * 3, p + UPWARD * h, 3.0, 2.4, ck.WOOD, None, 8)
    k.stone(p + UPWARD * (h + 3), (8, 8, 9), 0, GOLD, jitter=0.02, round_=1.1, tex=0.1)
    k.rod(p + UPWARD * (h - 8) - along * (w + 4), p + UPWARD * (h - 8) + along * (w + 4), 2.0, 2.0, ck.WOOD, None, 7)
    n = 16
    for i in range(n):
        z0, z1 = (h - 9 - 84 * j / n for j in (i, i + 1))
        f = (i + 0.5) / n
        col = UPPER if f < 0.62 else (CREAM if f < 0.69 else BAND)

        def edge(z, s):
            t = (h - 9 - z) / 84
            return p + out * (4 + 3.0 * math.sin(t * 5.2 + s)) + along * w * s + UPWARD * z
        q = [edge(z0, -1), edge(z0, 1), edge(z1, 1), edge(z1, -1)]
        if i == n - 1:
            # Cut to a swallow's tail.
            mid = (q[0] + q[1]) / 2
            k.mesh([q[0], mid, q[3] - UPWARD * 9], [[0, 1, 2], [2, 1, 0]], col, None, 0.3)
            k.mesh([mid, q[1], q[2] - UPWARD * 9], [[0, 1, 2], [2, 1, 0]], col, None, 0.3)
        else:
            k.mesh(q, [[0, 1, 2, 3], [3, 2, 1, 0]], k.shade(col, 0.03), 0.62, 0.3)


def pennants(k, p, top):
    """A line of little flags from the roof to a pole."""
    end = p + UPWARD * 92
    k.rod(p - UPWARD * 3, end, 2.6, 2.1, ck.WOOD, None, 8)
    a, b = Vector(top), end - UPWARD * 3
    n = max(7, int((b - a).length / 17))
    right = Vector((ck.S45, ck.S45, 0))
    sag = 20.0 + (b - a).length * 0.05

    def at(t):
        return a.lerp(b, t) - UPWARD * sag * 4 * t * (1 - t)
    for i in range(24):
        k.rod(at(i / 24), at((i + 1) / 24), 0.9, 0.9, ck.rgb("cdbb93"), ck.THIN, 5)
    for i in range(n):
        q, r = at((i + 0.12) / n), at((i + 0.88) / n)
        # Each hangs square to the line, so a steep line shows them too.
        run, rise = (r - q).dot(right), (r - q).z
        down = right * rise - UPWARD * run
        down = down.normalized() * (19 if down.z <= 0 else -19)
        k.mesh([q, r, (q + r) / 2 + down], [[0, 1, 2], [2, 1, 0]], k.shade((UPPER, CREAM, BAND)[i % 3], 0.04), None, 0.2)


def crown(k, p, top):
    """A gilded ball and spike on the roof's end, with a short streamer."""
    t = Vector(top)
    k.rod(t - UPWARD * 8, t + UPWARD * 34, 2.4, 1.6, GOLD, None, 9, 0.2)
    for z, r in ((8, 13), (22, 9)):
        k.stone(t + UPWARD * z, (r, r, r), 0, GOLD, jitter=0.02, round_=1.1, tex=0.1)
    along = Vector((ck.S45, ck.S45, 0))
    q = [t + UPWARD * 34, t + UPWARD * 30 + along * 34, t + UPWARD * 22]
    k.mesh(q, [[0, 1, 2], [2, 1, 0]], UPPER, None, 0.2)


def map_table(k, p, top):
    with set_at(k, p, 20):
        old.table(k, O, (58, 38, 27), 0, False)
        k.box(-24, 24, -14, 14, 31, 32, CREAM, None, 0.3)
        for a, b in (((-18, -8), (-4, 5)), ((-4, 5), (8, -3)), ((8, -3), (19, 9))):
            k.rod((*a, 32.6), (*b, 32.6), 0.9, 0.9, BAND, ck.THIN, 5)
        k.stone((-20, 11, 34), (7, 7, 6), 0, ck.rgb("8b8378"), jitter=0.1)
        k.rod((16, -11, 33), (16, -11, 41), 2.2, 1.6, GOLD, None, 9)
    for a in (-40, 200):
        q = p + Vector((math.cos(math.radians(a)) * 40, math.sin(math.radians(a)) * 40, 0))
        k.lathe(q, [(9, 0, None), (9, 16, ck.rgb("8a6647")), (0.1, 16.5, ck.rgb("b08a5c"))], ck.rgb("8a6647"), sides=12, tex=0.8)


def cart(k, p, top):
    dress.cart(k, p, 28)


def dummies(k, p, top):
    along = Vector((ck.S45, ck.S45, 0)) * 21
    dress.dummy(k, p - along)
    dress.dummy(k, p + along)


def targets(k, p, top):
    """A round straw target on three legs."""
    face = Vector((0.35, -0.90, 0.26)).normalized()
    side = face.cross(UPWARD).normalized()
    up = side.cross(face)
    mid = p + UPWARD * 42
    for s in (-1, 1):
        k.rod(p + side * 20 * s + face * 9, mid + UPWARD * 26, 2.4, 2.0, ck.WOOD, None, 7)
    k.rod(p - face * 24, mid + UPWARD * 24, 2.4, 2.0, ck.WOOD, None, 7)
    straw = ck.rgb("d8b068")
    for n, (r, col) in enumerate(((25, straw), (18, CREAM), (11.5, BAND), (5, CREAM))):
        ring = [mid + face * (6 + n * 0.7) + (side * math.cos(math.tau * i / 26) + up * math.sin(math.tau * i / 26)) * r for i in range(26)]
        back = [v - face * 7 for v in ring]
        k.mesh(ring, [list(range(26)), list(range(26))[::-1]], col, 0.58 + n * 0.012, 0.6)
        if n == 0:
            k.mesh(ring + back, [[i, (i + 1) % 26, 26 + (i + 1) % 26, 26 + i] for i in range(26)], ck.rgb("b48a4a"), 0.58, 0.8)


def drum(k, p, top):
    red = BAND
    for a in (30, 150, 270):
        d = Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        k.rod(p + d * 17, p + d * 9 + UPWARD * 24, 2.4, 2.2, ck.WOOD, None, 7)
    k.lathe(p + UPWARD * 20, [(14, 0, None), (20, 8, red), (21, 17, red), (17, 28, red), (17.6, 29, GOLD), (17.6, 32, GOLD), (0.1, 32.5, CREAM)], red, sides=22, tex=0.4)
    k.rod(p + Vector((-8, -4, 53)), p + Vector((11, 5, 54)), 1.5, 1.5, ck.rgb("b08a5c"), None, 6)


def anvil(k, p, top):
    k.lathe(p, [(13, 0, None), (12, 21, ck.rgb("8a6647")), (0.1, 21.5, ck.rgb("b08a5c"))], ck.rgb("8a6647"), sides=14, tex=0.8)
    with set_at(k, p + UPWARD * 21, -22):
        k.box(-7, 7, -5, 5, 0, 8, ck.IRON, None, 0.2)
        k.box(-14, 13, -6, 6, 8, 15, k.shade(ck.IRON, 0.05), None, 0.2)
        k.rod((-13, 0, 12), (-26, 0, 13), 4.2, 0.8, ck.IRON, None, 9, 0.2)
    q = p + Vector((22, 10, 0))
    k.barrel(q, 10, 20)
    k.rod(q + Vector((2, 1, 8)), q + Vector((10, 5, 36)), 1.4, 1.3, ck.WOOD, None, 7)
    k.obox(q + Vector((10, 5, 34)), (12, 6, 6), 20, ck.IRON, None, 0.2)


def grindstone(k, p, top):
    stone = ck.rgb("a89f90")
    for s in (-1, 1):
        for e in (-1, 1):
            k.rod(p + Vector((s * 9, e * 20, 0)), p + Vector((s * 9, e * 5, 28)), 2.4, 2.2, ck.WOOD, None, 7)
    k.rod(p + Vector((-15, 0, 27)), p + Vector((16, 0, 27)), 2.0, 2.0, ck.IRON, None, 7, 0.2)
    ring = [Vector((0, math.cos(math.tau * i / 24) * 19, 27 + math.sin(math.tau * i / 24) * 19)) for i in range(24)]
    pts = [p + v + Vector((x, 0, 0)) for x in (-4, 4) for v in ring]
    k.mesh(pts, [[i, (i + 1) % 24, 24 + (i + 1) % 24, 24 + i] for i in range(24)] + [list(range(24)), list(range(24, 48))[::-1], list(range(24))[::-1], list(range(24, 48))], stone, None, 0.7)
    k.rod(p + Vector((16, 0, 27)), p + Vector((16, 7, 19)), 1.6, 1.6, ck.IRON, None, 7, 0.2)


def crates(k, p, top):
    for x, y, z, t in ((-13, -6, 0, 8), (16, 5, 0, -12), (1, 1, 24, 24)):
        k.crate(p + Vector((x, y, z)), (27, 25, 23), t)


def sacks(k, p, top):
    for i, (x, y, z) in enumerate(((-15, -8, 8), (8, -13, 8), (18, 9, 8), (-6, 12, 8), (-3, -3, 21), (9, 4, 21), (3, 0, 33))):
        k.stone(p + Vector((x, y, z)), (27, 20, 17), i * 47, k.shade(ck.SACK, 0.08), round_=1.0, tex=0.4)


def jars(k, p, top):
    for x, y, r in ((-12, -3, 12), (10, -8, 9.5), (6, 13, 10.5)):
        houses.jar(k, p + Vector((x, y, 0)), r)


def chest(k, p, top):
    still.chest(k, p, 18, (46, 30, 21))
    for _ in range(12):
        q = p + Vector((k.rng.uniform(-6, 26), k.rng.uniform(-30, -19), 1.5))
        k.lathe(q, [(3.4, 0, None), (3.4, 1.6, GOLD), (0.1, 1.7, GOLD)], GOLD, sides=9, tex=0.1)


def scales(k, p, top):
    with set_at(k, p, 14):
        old.table(k, O, (52, 30, 27), 0, False)
        k.lathe((0, 0, 31), [(7, 0, None), (7, 2.5, GOLD), (2, 4, GOLD), (1.6, 26, GOLD), (0.1, 28, GOLD)], GOLD, sides=12, tex=0.1)
        k.rod((-17, 0, 58), (17, 0, 55), 1.2, 1.2, GOLD, None, 7, 0.1)
        for x, z in ((-17, 58), (17, 55)):
            k.rod((x, 0, z), (x, 0, z - 13), 0.5, 0.5, ck.IRON, ck.THIN, 4)
            k.lathe((x, 0, z - 17), [(2, 0, None), (8, 4, GOLD), (0.1, 3.4, GOLD)], GOLD, sides=14, tex=0.1)
        k.stone((-17, 0, 45), (9, 8, 6), 0, ck.SACK, round_=1.0, tex=0.3)


def rug(k, p, top):
    """A woven rug aired on a rail."""
    along = Vector((ck.S45, ck.S45, 0))
    out = Vector((ck.S45, -ck.S45, 0))
    a, b = p - along * 34, p + along * 34
    for q in (a, b):
        k.rod(q, q + UPWARD * 56, 2.5, 2.2, ck.WOOD, None, 7)
    k.rod(a + UPWARD * 53, b + UPWARD * 53, 2.0, 2.0, ck.WOOD, None, 7)
    stripes = (BAND, BAND, GOLD, CREAM, UPPER, CREAM, GOLD, BAND, UPPER, BAND)
    for i, col in enumerate(stripes):
        u0, u1 = 0.10 + 0.8 * i / len(stripes), 0.10 + 0.8 * (i + 1) / len(stripes)
        q0, q1 = a.lerp(b, u0), a.lerp(b, u1)
        k.mesh([q0 + UPWARD * 55 + out * 2.5, q1 + UPWARD * 55 + out * 2.5, q1 + UPWARD * 9 + out * 4.5, q0 + UPWARD * 9 + out * 4.5], [[0, 1, 2, 3], [3, 2, 1, 0]], k.shade(col, 0.04), 0.66, 0.7)


def flowers(k, p, top):
    """A round bed with a border of stones."""
    n = 13
    for i in range(n):
        a = math.tau * i / n
        k.stone(p + Vector((math.cos(a) * 24, math.sin(a) * 24, 4)), (12, 10, 9), math.degrees(a) + 90, k.shade(ck.QUOIN, 0.1), jitter=0.12)
    k.lathe(p, [(23, 0, None), (22, 4, ck.rgb("7a563a")), (0.1, 7, ck.rgb("7a563a"))], ck.rgb("7a563a"), sides=18, tex=0.8)
    leaf = ck.rgb("7f9a48")
    for i in range(42):
        a, r = k.rng.uniform(0, math.tau), 19 * math.sqrt(k.rng.random())
        q = p + Vector((math.cos(a) * r, math.sin(a) * r, 5))
        h = k.rng.uniform(9, 19)
        k.rod(q, q + Vector((k.rng.uniform(-2, 2), k.rng.uniform(-2, 2), h)), 2.6, 1.0, k.shade(leaf, 0.12), ck.THIN, 5, 0.3)
        if i % 3 != 2:
            k.stone(q + UPWARD * (h + 1), (7.5, 7.5, 6), 0, k.shade((UPPER, CREAM, ck.rgb("d6524a"), GOLD)[i % 4], 0.05), jitter=0.1, round_=1.1, tex=0.1)


def herbs(k, p, top):
    """Rows of healing herbs in a frame of boards."""
    with set_at(k, p, 6):
        k.box(-34, 34, -22, 22, 0, 5, ck.rgb("7a563a"), None, 0.9)
        for x0, x1, y0, y1 in ((-36, 36, -24, -21), (-36, 36, 21, 24), (-36, -33, -24, 24), (33, 36, -24, 24)):
            k.box(x0, x1, y0, y1, 0, 10, k.shade(ck.rgb("94714f"), 0.1), None, 0.8)
        for r in range(4):
            for i in range(7):
                q = Vector((-28 + i * 9.3, -15 + r * 10, 5))
                col = ck.rgb(("8fae5a", "6f8f4a", "a8b97a", "7b9b62")[r])
                k.stone(q + UPWARD * 5, (10, 9, 11), k.rng.uniform(0, 90), k.shade(col, 0.1), jitter=0.16, round_=0.9, tex=0.6)
                if r == 1 or (r == 3 and i % 2):
                    k.stone(q + UPWARD * 12, (4.5, 4.5, 4.5), 0, ck.rgb("b69ad0") if r == 1 else CREAM, jitter=0.1, round_=1.1, tex=0.1)


def herb_rack(k, p, top):
    """Bunches of herbs hung up to dry."""
    along = Vector((ck.S45, ck.S45, 0))
    a, b = p - along * 32, p + along * 32
    for q in (a, b):
        for s in (-1, 1):
            k.rod(q + Vector((ck.S45, -ck.S45, 0)) * 10 * s, q + UPWARD * 62, 2.2, 1.9, ck.WOOD, None, 7)
    k.rod(a + UPWARD * 58 - along * 5, b + UPWARD * 58 + along * 5, 2.0, 2.0, ck.WOOD, None, 7)
    for i in range(6):
        q = a.lerp(b, (i + 0.5) / 6) + UPWARD * 57
        col = ck.rgb(("8fa35a", "a8a05c", "7d8f4e", "b69ad0", "93a765", "c2a65e")[i])
        k.lathe(q - UPWARD * 25, [(1, 0, None), (6.5, 5, k.shade(col, 0.08)), (4.5, 15, k.shade(col, 0.08)), (1.4, 24, k.shade(ck.SACK, 0.05)), (0.1, 25, col)], col, sides=10, tex=0.9)


def cistern(k, p, top):
    """A great barrel on a stand, with a tap and a bucket."""
    for x, y in ((-12, -12), (12, -12), (12, 12), (-12, 12)):
        k.rod(p + Vector((x, y, 0)), p + Vector((x, y, 26)), 3.0, 2.8, ck.WOOD, None, 7)
    k.obox(p + UPWARD * 24, (36, 36, 5), 0, k.shade(ck.rgb("8b6547"), 0.05), None, 0.8)
    wood = ck.rgb("9a7046")
    k.lathe(p + UPWARD * 29, [(16, 0, None), (20, 14, wood), (20.6, 15, ck.IRON), (20.8, 19, ck.IRON), (20.8, 20, wood), (20.4, 30, wood), (20.6, 31, ck.IRON), (20, 35, ck.IRON), (17, 46, wood), (0.1, 47, ck.rgb("7d583c"))], wood, sides=20, tex=0.8)
    tap = p + Vector((14, -14, 35))
    k.rod(tap, tap + Vector((6, -6, -1)), 1.8, 1.6, GOLD, None, 7, 0.1)
    k.lathe(p + Vector((21, -21, 0)), [(6, 0, None), (8, 13, ck.rgb("8b6547")), (7, 13, cv.WATER_DEEP), (0.1, 11, cv.WATER)], ck.rgb("8b6547"), sides=14, tex=0.6)


def coop(k, p, top):
    """A little house for the hens, and three of them out."""
    with set_at(k, p, 12):
        wood = ck.rgb("a87c50")
        for x, y in ((-18, -13), (18, -13), (18, 13), (-18, 13)):
            k.rod((x, y, 0), (x, y, 15), 2.0, 2.0, ck.WOOD, None, 6)
        k.box(-20, 20, -15, 15, 13, 38, k.shade(wood, 0.05), None, 0.9)
        k.box(-6, 6, -16, -14.6, 15, 32, ck.DARK, None, 0.1)
        for s in (-1, 1):
            q = [Vector((-24, s * 20, 35)), Vector((24, s * 20, 35)), Vector((24, 0, 56)), Vector((-24, 0, 56))]
            k.mesh(q, [[0, 1, 2, 3], [3, 2, 1, 0]], k.shade(ck.rgb("c9a357"), 0.05), None, 1.0)
        for x in (-20, 20):
            k.mesh([Vector((x, -15, 37)), Vector((x, 15, 37)), Vector((x, 0, 54))], [[0, 1, 2], [2, 1, 0]], wood, None, 0.8)
        k.mesh([Vector((-5, -15, 15)), Vector((5, -15, 15)), Vector((6, -34, 0)), Vector((-4, -34, 0))], [[0, 1, 2, 3], [3, 2, 1, 0]], k.shade(ck.rgb("94714f"), 0.08), None, 0.8)
    for x, y, t, col in ((30, -22, 40, "f0e6d0"), (6, -40, 160, "b5663a"), (36, 10, -70, "e6d2a8")):
        q = p + Vector((x, y, 0))
        d = Vector((math.cos(math.radians(t)), math.sin(math.radians(t)), 0))
        c = ck.rgb(col)
        k.stone(q + UPWARD * 9, (15, 10, 11), t, c, jitter=0.04, round_=1.1, tex=0.3)
        k.rod(q + d * 5 + UPWARD * 11, q + d * 9 + UPWARD * 19, 3.2, 2.4, c, None, 9, 0.2)
        k.rod(q + d * 11 + UPWARD * 19, q + d * 14 + UPWARD * 18, 1.2, 0.3, GOLD, None, 6, 0.1)
        k.stone(q + d * 9 + UPWARD * 22, (4, 2, 4), t, ck.rgb("c4392c"), jitter=0.05, round_=1.0, tex=0.1)
        k.rod(q - d * 6 + UPWARD * 11, q - d * 12 + UPWARD * 19, 3.0, 1.0, tuple(v * 0.85 for v in c), None, 8, 0.3)


def hives(k, p, top):
    along = Vector((ck.S45, ck.S45, 0))
    k.obox(p + UPWARD * 12, (84, 20, 4), 45, k.shade(ck.rgb("8b6547"), 0.05), None, 0.8)
    for s in (-34, 34):
        k.obox(p + along * s, (8, 16, 12), 45, ck.WOOD, None, 0.8)
    straw = ck.rgb("d9b05a")
    for s in (-27, 0, 27):
        q = p + along * s + UPWARD * 16
        rings = [(11.5, 0, None)]
        for i in range(6):
            r = 12 * math.sqrt(1 - (i / 6.4) ** 2)
            rings += [(r + 0.9, i * 4.4 + 2.2, k.shade(straw, 0.05)), (r - 0.5, i * 4.4 + 4.2, tuple(c * 0.82 for c in straw))]
        k.lathe(q, rings + [(0.1, 28, straw)], straw, sides=18, tex=0.8)
        k.stone(q + Vector((8.4, -8.4, 5)), (5, 5, 5), 0, ck.DARK, jitter=0.05, round_=1.0, tex=0.1)


def baskets(k, p, top):
    for (x, y, r), fill in zip(((-14, -4, 15), (15, -9, 13), (5, 16, 14)), ("d6722f", "c4392c", "a9b84e")):
        q = p + Vector((x, y, 0))
        straw = ck.rgb("c79a55")
        k.lathe(q, [(r * 0.75, 0, None), (r, r * 0.8, k.shade(straw, 0.06)), (r * 1.06, r * 0.86, ck.rgb("a87c42")), (r * 1.0, r * 0.98, ck.rgb("a87c42")), (0.1, r * 0.8, ck.rgb("8a6434"))], straw, sides=16, tex=1.0)
        col = ck.rgb(fill)
        for i in range(9):
            a, f = math.tau * i / 8, (0.62 if i < 8 else 0.0)
            k.stone(q + Vector((math.cos(a) * r * f, math.sin(a) * r * f, r * (0.98 if i < 8 else 1.2))), (r * 0.62, r * 0.62, r * 0.56), i * 40, k.shade(col, 0.08), jitter=0.05, round_=1.1, tex=0.2)


def brazier(k, p, top):
    for a in (90, 210, 330):
        d = Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0))
        k.rod(p + d * 15, p - d * 5 + UPWARD * 42, 1.8, 1.6, ck.IRON, None, 7, 0.2)
    k.lathe(p + UPWARD * 34, [(7, 0, None), (15, 9, ck.IRON), (16, 13, ck.IRON), (13, 13, ck.rgb("d9622c")), (0.1, 16, ck.rgb("f0a03c"))], ck.IRON, sides=16, tex=0.2)
    for i in range(6):
        a = math.tau * i / 6
        q = p + Vector((math.cos(a) * 6, math.sin(a) * 6, 47))
        k.rod(q, q + Vector((0, 0, 9 + 6 * (i % 2))), 3.4, 0.4, ck.rgb("f0a03c") if i % 2 else ck.rgb("f7d27a"), None, 7, 0.0)


def bell(k, p, top):
    along = Vector((ck.S45, ck.S45, 0))
    a, b = p - along * 22, p + along * 22
    for q in (a, b):
        k.rod(q, q + UPWARD * 76, 3.4, 3.0, ck.WOOD, None, 8)
        k.stone(q + UPWARD * 4, (15, 14, 10), 30, k.shade(ck.QUOIN, 0.08), jitter=0.12)
    k.rod(a + UPWARD * 72 - along * 7, b + UPWARD * 72 + along * 7, 3.0, 3.0, ck.WOOD, None, 8)
    k.lathe(p + UPWARD * 38, [(14.5, 0, None), (14, 3, GOLD), (11, 8, GOLD), (9, 20, GOLD), (6, 27, GOLD), (2, 30, GOLD), (2, 34, ck.IRON), (0.1, 35, ck.IRON)], GOLD, sides=20, tex=0.2)
    k.rod(p + UPWARD * 40, p + UPWARD * 25, 0.8, 0.8, ck.rgb("cdbb93"), ck.THIN, 5)


def sundial(k, p, top):
    k.lathe(p, [(20, 0, None), (20, 6, ck.QUOIN), (14, 7, ck.QUOIN), (14, 12, ck.QUOIN), (7, 14, ck.QUOIN), (6, 34, ck.QUOIN), (15, 37, ck.QUOIN), (15.5, 41, ck.QUOIN), (0.1, 41.4, CREAM)], ck.QUOIN, sides=20, tex=0.7)
    for i in range(9):
        a = math.radians(-160 + i * 20)
        k.rod(p + Vector((math.cos(a) * 10, math.sin(a) * 10, 41.8)), p + Vector((math.cos(a) * 14, math.sin(a) * 14, 41.8)), 0.7, 0.7, ck.IRON, ck.THIN, 4)
    q = p + UPWARD * 41
    k.mesh([q + Vector((0, 11, 0)), q + Vector((0, -7, 0)), q + Vector((0, 11, 17))], [[0, 1, 2], [2, 1, 0]], GOLD, None, 0.1)


def shelf(k, p, top):
    """Books under a little roof."""
    with set_at(k, p, 0):
        wood = ck.rgb("8b6547")
        for x in (-26, 26):
            k.box(x - 2, x + 2, -9, 9, 0, 60, k.shade(wood, 0.05), None, 0.8)
        k.box(-26, 26, 7, 9, 4, 58, k.shade(wood, 0.05), None, 0.8)
        for z in (6, 24, 42):
            k.box(-25, 25, -9, 8, z - 2.5, z, k.shade(wood, 0.08), None, 0.8)
            x = -22.0
            while x < 20:
                w = k.rng.uniform(3.4, 6.0)
                if k.rng.random() < 0.86:
                    k.box(x, x + w - 0.6, -6, 5, z, z + k.rng.uniform(9, 14), k.shade(ck.rgb(k.rng.choice(("8c3b2e", "3f5578", "5d6b3d", "b48a3c", "6b4a6a", "d8ccb0"))), 0.06), None, 0.3)
                x += w
        for s in (-1, 1):
            k.mesh([Vector((-33, s * 15, 58)), Vector((33, s * 15, 58)), Vector((33, 0, 70)), Vector((-33, 0, 70))], [[0, 1, 2, 3], [3, 2, 1, 0]], k.shade(UPPER, 0.04), None, 0.7)


def small_tree(k, p, top):
    for i in range(9):
        a = math.tau * i / 9
        k.stone(p + Vector((math.cos(a) * 17, math.sin(a) * 17, 4)), (11, 9, 9), math.degrees(a) + 90, k.shade(ck.QUOIN, 0.1), jitter=0.12)
    dress.olive(k, p, 104)


# The room each takes on the ground, how tall it is, and whether it shines at night (how high).
THINGS = {
    "lamp": (lamp, 14, 66, 48), "banner": (banner, 13, 130, 0), "pennants": (pennants, 11, 90, 0), "crown": (crown, 0, 0, 0), "map_table": (map_table, 46, 34, 0), "cart": (cart, 58, 40, 0),
    "dummies": (dummies, 36, 66, 0), "targets": (targets, 27, 68, 0), "drum": (drum, 21, 52, 0), "anvil": (anvil, 32, 36, 0), "grindstone": (grindstone, 24, 46, 0), "crates": (crates, 33, 46, 0),
    "sacks": (sacks, 30, 40, 0), "jars": (jars, 25, 26, 0), "chest": (chest, 32, 26, 0), "scales": (scales, 32, 58, 0), "rug": (rug, 38, 56, 0), "flowers": (flowers, 30, 24, 0), "herbs": (herbs, 42, 18, 0),
    "herb_rack": (herb_rack, 36, 62, 0), "cistern": (cistern, 34, 74, 0), "coop": (coop, 44, 56, 0), "hives": (hives, 46, 44, 0), "baskets": (baskets, 31, 24, 0), "brazier": (brazier, 18, 56, 48),
    "bell": (bell, 30, 76, 0), "sundial": (sundial, 22, 56, 0), "shelf": (shelf, 32, 68, 0), "small_tree": (small_tree, 24, 100, 0),
}


# ---- Where they stand.


def look_for(level):
    return max(i + 1 for i, first in enumerate(LOOK_FROM) if level >= first)


def table_of(text):
    """This land's table in camp_places.gd, read as the data it is."""
    name = {"": "FIRST", "vietnam": "RIVER", "island": "COVE"}[cr.LAND]
    body = text[text.index("const %s := {" % name) + len("const %s := " % name):]
    body = body[:body.index("\n}") + 2]
    body = re.sub(r"Vector2\(([^)]*)\)", r"[\1]", body)
    return json.loads(re.sub(r",(\s*[}\]])", r"\1", body))


def ways():
    """The ways people walk and the places things stand, from camp_places.gd: (lines, points, the lanterns among them), in world units."""
    table = table_of(open(os.path.join(os.getcwd(), "scripts", "base", "camp_places.gd")).read())
    lines = list(table["routes"].values()) + [table[n] for n in ("way_out", "run", "water_way", "child_way", "child_two")]
    points = [s["at"] for s in table["standing"]] + list(table["piles"].values()) + [t["at"] for t in table["tents"]] + [table[n] for n in ("fire", "yamina", "zohra", "salah", "kaddour", "kaddour_night", "letter")]
    for n in ("drill", "wounded", "tea", "welcome", "line", "meeting", "lanterns"):
        points += table[n]
    return lines, points, table["lanterns"]


def tree_of(verts, faces):
    return BVHTree.FromPolygons([tuple(v) for v in verts], faces)


class Grounds:
    """All that a thing must keep clear of."""

    def __init__(self):
        self.land = cv.land()
        plan = dress.kit(self.land)
        # Only what stands up: grass gives way.
        tall = [f for f, ink in zip(plan.faces, plan.inks) if ink is None or ink > 0.011]
        self.things = tree_of(plan.verts, tall)
        self.lines, self.points, self.lanterns = ways()

    def clear(self, p, r, tall, bodies, name, taken):
        px = cr.painting_px(p)
        if not (30 < px[0] < cr.SIZE[0] - 30 and 60 < px[1] < cr.SIZE[1] - 40):
            return False
        for a in range(8):
            q = p + Vector((math.cos(a * math.pi / 4) * r, math.sin(a * math.pi / 4) * r, 0))
            u, b = (q.x + q.y) * ck.S45 + 768.0, (q.y - q.x) * ck.S45
            if abs(self.land.value(self.land.z, u, b) - p.z) > 7 or self.land.value(self.land.water, u, b) < 8:
                return False
        for tree in bodies + [self.things]:
            for z in range(8, int(max(tall, 34)) + 1, 24):
                if tree.find_nearest(p + UPWARD * z, r + 3)[0] is not None:
                    return False
        w = (px[0] / 2, px[1] / 2)
        reach = r / 2 + 9

        def off(ax, ay, bx, by):
            # The ground is seen from 30 degrees up: a step up the screen is two on the ground.
            dx, dy = bx - ax, (by - ay) * 2
            t = max(0.0, min(1.0, ((w[0] - ax) * dx + (w[1] - ay) * 2 * dy) / max(1e-6, dx * dx + dy * dy)))
            return math.hypot(w[0] - ax - dx * t, (w[1] - ay) * 2 - dy * t)
        for line in self.lines:
            if any(off(*a, *b) < reach for a, b in zip(line, line[1:])):
                return False
        if any(off(*a, *a) < reach + 8 for a in self.points):
            return False
        for other in houses.PLACES:
            f = houses.frame(other).inverted() @ p
            ow, ol, _ = houses.SCAFFOLD[other]
            if other != name and abs(f.z) < 60 and -ow - 40 - r < f.x < 80 + r and -90 - r < f.y < ol + 30 + r:
                return False
        return all((p - q).length > r + r2 + 4 for q, r2 in taken)


def spot(grounds, name, bodies, thing, wall, along, taken):
    _, r, tall, _ = THINGS[thing]
    f = houses.frame(name)
    w, l, _ = houses.SCAFFOLD[name]
    wish = Vector((-w * along, -(r + 14), 0)) if wall == "front" else Vector((r + 14, l * along, 0))
    face, at = DOORS[name]
    corner = cr.painting_px(f @ O)
    best, cost = None, 1e9
    view = Vector((ck.S45 * ck.UP, -ck.S45 * ck.UP, 0.5)).normalized()
    for x in range(int(-w - 110), 190, 7):
        for y in range(-190, int(l + 90), 7):
            q = Vector((x, y, 0))
            if x < 0 and y > -r * 0.5 and x > -w:
                continue
            far = (q - wish).length + (60 if (wall == "front") != (y < 0) else 0)
            if far >= cost or far > 330:
                continue
            door = abs(x + w * at) < 24 + r and -110 < y < 0 if face == "front" else abs(y - l * at) < 24 + r and 0 < x < 130
            p = f @ q
            px = cr.painting_px(p)
            # The name plate hangs under the front corner.
            plate = abs(px[0] - corner[0]) < 92 + r and -14 < px[1] - corner[1] < 74 + tall * 0.6
            # A lamp goes where it is dark.
            if thing == "lamp" and any(math.hypot(px[0] / 2 - a[0], (px[1] / 2 - a[1]) * 2) < 84 for a in grounds.lanterns):
                continue
            if door or plate or not grounds.clear(p, r, tall, bodies, name, taken):
                continue
            if any(tree.ray_cast(p + UPWARD * z, view)[0] is not None for tree in bodies + [grounds.things] for z in (tall * 0.3, tall * 0.8)):
                continue
            best, cost = p, far
    return best


def ends(kit, name):
    """The places on a roof a line can be tied to: the ridge's ends (the front one first), and the corners of the eaves."""
    f = houses.frame(name)
    back = f.inverted()
    w, l, _ = houses.SCAFFOLD[name]
    pts = [back @ v for v in kit.verts]
    out = [max((p for p in pts if p.y < 24 and -w - 20 < p.x < 20), key=lambda p: p.z)]
    high = max(p.z for p in pts)
    roof = [p for p in pts if p.z > high * 0.42 and p.x > -w - 30]
    out.append(max((p for p in pts if p.y > l * 0.6 and p.x > -w), key=lambda p: p.z))
    for way in ((1, -1), (1, 1), (-1, -1)):
        out.append(max(roof, key=lambda p: p.x * way[0] + p.y * way[1] + p.z * 0.3))
    return [f @ p for p in out]


def tie(p, tops, tree):
    """The end of the roof a line from a pole at `p` goes to: the one it reaches in the open, in sight, and not too short."""
    view = Vector((ck.S45 * ck.UP, -ck.S45 * ck.UP, 0.5)).normalized()
    end = p + UPWARD * 89

    def good(top):
        long = (end - top).length
        sag = 20.0 + long * 0.05
        free = 0
        for i in range(2, 15):
            t = i / 14
            q = top.lerp(end, t) - UPWARD * (sag * 4 * t * (1 - t) + 9)
            free += tree.find_nearest(q, 9)[0] is None and tree.ray_cast(q, view)[0] is None
        return free * 12 - abs(long - 190) * 0.25
    return max(tops, key=good)


def gains(grounds, name):
    """Where everything a building gains stands: [(level, thing, point)], the same at every level from then on."""
    kits = [houses.kit(name, n) for n in (1, 2, 3, 4)]
    trees = [tree_of(k.verts, k.faces) for k in kits]
    out, taken = [], []
    for level, thing, wall, along in GAINS[name]:
        if wall == "roof":
            out.append((level, thing, None))
            continue
        # What finds no room gives way to something smaller the building does not have yet.
        for thing in [thing] + [t for t in INSTEAD if t not in [g[1] for g in GAINS[name]] + [g[1] for g in out]]:
            p = spot(grounds, name, trees[look_for(level) - 1:], thing, wall, along, taken)
            if p is not None:
                break
        if p is None:
            print("NO ROOM", cr.LAND, name, level, flush=True)
            continue
        taken.append((p, THINGS[thing][1]))
        out.append((level, thing, p))
    return out, [(ends(k, name), t) for k, t in zip(kits, trees)]


def piece(name, look, n, placed, tops):
    """The thing `n` a building gains, as it stands beside that look."""
    level, thing, p = placed[n]
    k = ck.Kit(sum(map(ord, name)) * 7, ck.BODY)
    k.rng.seed(sum(map(ord, name + thing)) + level)
    ends_, tree = tops[look - 1]
    THINGS[thing][0](k, p, tie(p, ends_, tree) if thing == "pennants" else ends_[0])
    return k


def stands(name, look, rect):
    """The building on its ground as the game shows it, from the pictures."""
    data = json.load(open(os.path.join(os.getcwd(), "data", "camp-art%s.json" % ("-" + cr.LAND if cr.LAND else ""))))["%s_%d" % (name, look)]
    out = cr.ground_crop(rect)[..., :3].copy()
    for part, box in (("_shade", data["shade"]), ("", data["body"])):
        img = cr.load(os.path.join(cr.ART, "buildings", "%s_%d%s.webp" % (name, look, part)))
        x, y = int(round((box[0] - rect[0]) * cr.OUT)), int(round((box[1] - rect[1]) * cr.OUT))
        h, w = img.shape[:2]
        x0, y0, x1, y1 = max(0, x), max(0, y), min(out.shape[1], x + w), min(out.shape[0], y + h)
        if x1 <= x0 or y1 <= y0:
            continue
        cut = img[y0 - y:y1 - y, x0 - x:x1 - x]
        a = cut[..., 3:4]
        out[y0:y1, x0:x1] = out[y0:y1, x0:x1] * (1 - a) + cut[..., :3] * a
    return out


def changed(name, look, kit, img, rect):
    """What a thing changes in the picture of its building: the thing and its shade."""
    whole = camp_ink.shrink(cr.over(img, cr.sky(rect, cr.FINE)), cr.SHRINK)[..., :3]
    change = np.abs(whole - stands(name, look, rect)).max(-1).astype(np.float32)
    soft = camp_ink.blur(change, 2)
    a = camp_ink.smooth(0.035, 0.075, camp_ink.blur((soft > 0.045).astype(np.float32), 3) * 0.05 + soft)
    # Only round the thing and where its shade falls: the same building may have been drawn a hair differently elsewhere.
    near = np.zeros(a.shape, bool)
    for f in kit.faces:
        pts = np.array([cr.painting_px(kit.verts[i]) for i in f])
        x0, y0 = ((pts.min(0) - (rect[0], rect[1])) * cr.OUT).astype(int)
        x1, y1 = ((pts.max(0) - (rect[0], rect[1])) * cr.OUT).astype(int)
        near[max(0, y0 - 3):y1 + 4, max(0, x0 - 3):x1 + 4] = True
    shade = near.copy()
    for n in range(6, 60, 6):
        for down in (-n // 3, 0, n // 4):
            shade |= np.roll(near, (down, n), (0, 1)) | np.roll(near, (down, -n), (0, 1))
    a = a * camp_ink.blur(shade.astype(np.float32), 4)
    # A long shade dies away before the picture ends.
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    a = a * np.clip(np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) / 28.0, 0, 1)
    return np.dstack([whole, a]).astype(np.float32)


def render(s, mat, grounds, name):
    placed, tops = gains(grounds, name)
    # Farthest first: what stands on the roof, then by how low on the screen each foot is.
    placed.sort(key=lambda g: -1 if g[2] is None else cr.painting_px(g[2])[1])
    # ONLY=pennants,lamp draws those again and leaves the pictures of the others.
    only, before = os.environ.get("ONLY"), []
    if only:
        before = json.load(open(os.path.join(os.getcwd(), "data", "camp-art%s.json" % ("-" + cr.LAND if cr.LAND else ""))))[name + "_gains"]
    out = []
    for level, thing, p in placed:
        shine = THINGS[thing][3]
        out.append({"level": level, "thing": thing, "looks": {}, "lamps": [[round(v, 1) for v in cr.painting_px(p + UPWARD * shine)]] if shine else []})
    for look in (1, 2, 3, 4):
        last = (LOOK_FROM + (LEVELS[-1] + 1,))[look] - 1
        body = cr.add("look", houses.kit(name, look), mat)
        for n, (level, thing, _) in enumerate(placed):
            if level > last:
                continue
            if only and thing not in only.split(","):
                if str(look) in before[n]["looks"]:
                    out[n]["looks"][str(look)] = before[n]["looks"][str(look)]
                continue
            kit = piece(name, look, n, placed, tops)
            obj = cr.add("gains", kit, mat)
            rect = cr.bounds(kit, 34)
            img, _ = cr.shoot(s, rect, cr.FINE)
            bpy.data.objects.remove(obj)
            art = changed(name, look, kit, img, rect)
            if art[..., 3].max() < 0.3:
                print("NO ROOM: hidden", cr.LAND, name, look, thing, flush=True)
                continue
            art, box = cr.trim(art, rect)
            cr.webp(os.path.join(cr.ART, "growth", "%s_%d_%d.webp" % (name, look, n)), art, 90)
            out[n]["looks"][str(look)] = box
        bpy.data.objects.remove(body)
    cr.manifest(name + "_gains", out)
    print("GROWN", name, flush=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    s, mat = cr.setup(), cr.material()
    cr.ground(mat)
    grounds = Grounds()
    if args and args[0] == "preview":
        name, level = args[2].split(":")
        placed, tops = gains(grounds, name)
        house = houses.kit(name, look_for(int(level)))
        cr.add("look", house, mat)
        both = ck.Kit(1)
        both.verts = list(house.verts)
        for n, gain in enumerate(placed):
            if gain[0] <= int(level):
                kit = piece(name, look_for(int(level)), n, placed, tops)
                both.verts += kit.verts
                cr.add("gains", kit, mat)
        rect, scale = cr.bounds(both, 60), float(args[3]) if len(args) > 3 else 1.0
        img, _ = cr.shoot(s, rect, scale)
        camp_ink.write(args[1], cr.over(img, cr.sky(rect, scale))[..., :3])
        print("DONE", [(a, b, None if c is None else [round(v) for v in cr.painting_px(c)]) for a, b, c in placed])
        return
    if args and args[0] == "plan":
        for name in args[1:] or GAINS:
            print("PLAN", name, [(a, b, None if c is None else [round(v) for v in cr.painting_px(c)]) for a, b, c in gains(grounds, name)[0]], flush=True)
        return
    for name in args or GAINS:
        render(s, mat, grounds, name)
    print("DONE", flush=True)


if __name__ == "__main__":
    main()
