"""The island (id `island`): green hills over a warm sea, palms, cane fields, whitewashed houses with painted shutters. The same names as
world_props.PROPS and world_places.PLACES, like land_lanrei.py. Invented: no flag, emblem or real building of any country."""

import math

from mathutils import Vector

import camp_dress as dress
import camp_houses as houses
import camp_kit as ck
import land_kit as lk
import world_props as wp
from land_kit import BAMBOO_DRY, DEEP_LEAF, LEAF, YOUNG, banana, broad, giant, hut, karst, lookout, ox, royal
from world_places import crates, done, earth, fire, pennant, put
from world_props import TILE, UPWARD, boulders, bushes, grove, patch, spot, tufts, yard

SANDY = ck.rgb("d3b27c")
PALM_STRAW, PALM_WALL = ck.rgb("a98e62"), ck.rgb("b98f5f")
WHITEWASH = ck.rgb("eee2c8")
TILES = ck.rgb("c4683f")
SEA_BLUE, CORAL, MANGO, MINT = ck.rgb("5c9fae"), ck.rgb("dd7f66"), ck.rgb("e6b650"), ck.rgb("83b99a")
CANE, CANE_TOP = ck.rgb("9cae54"), ck.rgb("b7c764")

GROUNDS = {
    "sand": "ecd9a8", "steppe": "c9bb67", "meadow": "9fb64f", "forest": "739044", "gravel": "c5b48e", "soil": "b06a45",
}
CLIFF = "c9b48e"
SWAP = {
    "b59a58": "b9b355", "a9995a": "a9b052", "93934c": "93a848", "c7ae62": "d0c867", "7f9247": "80a03f", "8d9d4e": "97b34c", "a9b05e": "b8c65c", "68773a": "5f7f3a", "7c8a45": "749645",
    "8f8f4c": "92a24a", "9a8c50": "9aa04e", "d9553f": "e2664d", "c49a6b": "d8c39a", "b99a78": "d2bd96", "b0a089": "cbb793", "b58a62": "c49a70", "9a9078": "b5a684", "b59270": "cdb48a",
}


def tiled_house(k, x, y, w, l, scale, wall, shutter, turn=0.0, h=70.0, porch=True):
    """A plastered house with a tiled roof, painted shutters and a porch on posts along its long side."""
    put(k, x, y, turn, scale)
    k.box(-w / 2 - 5, w / 2 + 5, -l / 2 - 5, l / 2 + 5, 0, 9, ck.QUOIN, None, 0.9)
    k.box(-w / 2, w / 2, -l / 2, l / 2, 9, h, k.shade(wall, 0.03), None, 0.55)
    for y0 in (-l * 0.30, 0.0, l * 0.30):
        k.box(w / 2 + 0.5, w / 2 + 2.5, y0 - 8, y0 + 8, 26, 56, ck.DARK, None, 0.1)
        for s in (-1, 1):
            k.box(w / 2 + 1, w / 2 + 4, y0 + s * 12 - 5, y0 + s * 12 + 5, 24, 58, shutter, None, 0.4)
    k.box(-13, 13, -l / 2 - 2.5, -l / 2 - 0.5, 9, 54, shutter, None, 0.4)
    for s in (-1, 1):
        k.box(s * w * 0.33 - 7, s * w * 0.33 + 7, -l / 2 - 2.5, -l / 2 - 0.5, 28, 54, ck.DARK, None, 0.1)
    rise = w * 0.36
    e = 12
    for s in (-1, 1):
        n = 6
        for i in range(n):
            t0, t1 = i / n, (i + 1.12) / n
            xs = [s * (w / 2 + e) * min(t, 1.02) for t in (t0, t1)]
            zs = [h + rise * (1 - min(t, 1.02)) + lift for t, lift in ((t0, 4), (t1, 7))]
            f = [[0, 1, 2, 3]]
            k.mesh([Vector((xs[0], -l / 2 - e, zs[0])), Vector((xs[1], -l / 2 - e, zs[1])), Vector((xs[1], l / 2 + e, zs[1])), Vector((xs[0], l / 2 + e, zs[0]))], f + [v[::-1] for v in f], k.shade(TILES, 0.07), None, 0.9)
    for y0 in (-l / 2, l / 2):
        k.mesh([Vector((-w / 2, y0, h - 1)), Vector((w / 2, y0, h - 1)), Vector((0, y0, h + rise))], [[0, 1, 2], [2, 1, 0]], wall, None, 0.5)
    k.rod((0, -l / 2 - e, h + rise + 6), (0, l / 2 + e, h + rise + 6), 5, 5, tuple(c * 0.85 for c in TILES), None, 7, 0.8)
    if porch:
        for i in range(5):
            y0 = -l / 2 + 4 + (l - 8) * i / 4
            k.rod((w / 2 + 34, y0, 0), (w / 2 + 34, y0, 46), 3, 3, WHITEWASH, None, 7, 0.4)
        f = [[0, 1, 2, 3]]
        k.mesh([Vector((w / 2, -l / 2 - 4, h - 6)), Vector((w / 2 + 40, -l / 2 - 4, 46)), Vector((w / 2 + 40, l / 2 + 4, 46)), Vector((w / 2, l / 2 + 4, h - 6))], f + [v[::-1] for v in f], k.shade(TILES, 0.05), None, 0.9)
    done(k)


def bohio(k, x, y, w, l, scale=0.6, **kw):
    """The country hut: walls of palm board and a deep roof of palm leaves."""
    hut(k, x, y, w, l, scale, 0, kw.pop("stilts", 0), kw.pop("wall", 58), kw.pop("rise", 76), kw.pop("col", PALM_WALL), kw.pop("straw", PALM_STRAW), "plank", kw.pop("hip", 30))


def cane(k, state):
    s = patch(k, ck.rgb("a87048"), 0.46)
    rows = 9
    for r in range(rows):
        x = -s * 0.86 + s * 1.72 * r / (rows - 1)
        for i in range(12):
            y = -s * 0.86 + s * 1.72 * i / 11
            if state == "half" and y < s * 0.05:
                if i % 2:
                    k.rod((x, y, 1), (x + 2, y, 7), 2, 1.6, ck.rgb("cbb16a"), wp.GRASS, 5, 0.3)
                continue
            p = Vector((x + k.rng.uniform(-3, 3), y + k.rng.uniform(-3, 3), 1))
            ink = wp.GRASS + 0.0006 * (r % 3)
            tall = 34 if state != "young" else 17
            for j in range(2):
                q = p + Vector((k.rng.uniform(-5, 5), k.rng.uniform(-5, 5), tall * k.rng.uniform(0.7, 1)))
                k.rod(p, q, 2.2, 1.8, k.shade(CANE, 0.08), ink, 5, 0.3)
                for m in range(3):
                    broad(k, q - UPWARD * 4, tall * 0.45, 6, tall * 0.30, k.rng.uniform(0, 6.3), CANE_TOP if m % 2 else CANE, 1.3, ink)


def tobacco(k):
    s = patch(k, ck.rgb("a4613f"))
    for r in range(7):
        x = -s * 0.8 + s * 1.6 * r / 6
        for i in range(8):
            p = Vector((x, s * 0.84 - s * 1.68 * i / 7, 2))
            ink = k.ink()
            for m in range(5):
                broad(k, p, 13, 9, 8, math.tau * m / 5 + i, ck.rgb("88ad4e") if m % 2 else ck.rgb("a0c05a"), 1.0, ink)


def ploughed(k):
    s = patch(k, ck.rgb("a35d3c"))
    for r in range(9):
        x = -s * 0.84 + s * 1.68 * r / 8
        k.rod((x, s * 0.88, 1), (x, -s * 0.88, 1), 5.5, 5.5, k.shade(ck.rgb("b56d48"), 0.08), None, 7, 0.95)
    ox(k, spot(6, 2), 40, ck.rgb("d8c3a0"), hump=True, s=0.9)
    ox(k, spot(13, -4), 40, ck.rgb("b98f68"), hump=True, s=0.9)


def fruit_trees(k):
    s = patch(k, ck.rgb("a9a552"), 0.47)
    for i, (x, y) in enumerate(((-0.5, 0.5), (0.5, 0.5), (-0.5, -0.5), (0.5, -0.5), (0, 0))):
        p = Vector((x * s, y * s, 2))
        k.rod(p, p + UPWARD * 24, 4, 3, ck.rgb("8a6a4a"), None, 7, 0.8)
        dress.leaves(k, p + UPWARD * 34, 21, ck.rgb("6f9641"), 8, 0.8)
        for _ in range(7):
            a = k.rng.uniform(-2.6, 1.0)
            k.stone(p + Vector((math.cos(a) * 20, math.sin(a) * 20, k.rng.uniform(26, 46))), (6, 6, 7), 0, MANGO if i % 2 else CORAL, jitter=0.05, round_=1.1, tex=0.1)


def farm_white(k):
    yard(k, 0.46, SANDY)
    royal(k, spot(-28, -6), 150)
    tiled_house(k, 2, -3, 100, 170, 0.50, WHITEWASH, SEA_BLUE)
    houses.jar(k, spot(-17, 12), 8)
    ferns([(33, 7, 11)], CORAL)(k)


def farm_hut(k):
    yard(k, 0.46, SANDY)
    bohio(k, 4, -5, 120, 160, 0.52)
    banana(k, spot(-27, -1), 78)
    ox(k, spot(-13, 13), 30, ck.rgb("d8c3a0"), hump=True, s=0.85)
    crates(k, [(24, 10, 0)], 15)


def farm_painted(k):
    yard(k, 0.46, SANDY)
    tiled_house(k, -9, -6, 90, 120, 0.46, CORAL, WHITEWASH, porch=False)
    bohio(k, 17, 7, 86, 104, 0.46)
    royal(k, spot(31, -8), 140, lean=0.1)
    houses.washing(k, (spot(-26, 7).x, spot(-26, 7).y), (spot(-8, 15).x, spot(-8, 15).y), 3)


def chapel(k):
    """A small white chapel of the road with one bell, no sign on it."""
    yard(k, 0.42, SANDY)
    tiled_house(k, 3, -4, 74, 130, 0.52, WHITEWASH, SEA_BLUE, porch=False, h=78)
    put(k, -9, 9, 0, 0.52)
    k.box(-24, 24, -10, 10, 0, 118, WHITEWASH, None, 0.5)
    k.box(-9, 9, -11.5, -10, 74, 102, ck.DARK, None, 0.1)
    k.lathe(Vector((0, -11, 76)), [(9, 0, None), (7, 7, ck.rgb("c9963c")), (3, 14, ck.rgb("c9963c"))], ck.rgb("c9963c"), sides=9, tex=0.3)
    k.mesh([Vector((-28, -12, 118)), Vector((28, -12, 118)), Vector((28, 12, 118)), Vector((-28, 12, 118)), Vector((0, -12, 142)), Vector((0, 12, 142))], [[0, 1, 4], [1, 2, 5, 4], [2, 3, 5], [3, 0, 4, 5]], TILES, None, 0.8)
    k.box(-10, 10, -12, -10, 0, 42, SEA_BLUE, None, 0.4)
    done(k)
    royal(k, spot(28, 2), 140)


def sugar_mill(k):
    """The old sugar mill: broken walls and a tall brick chimney with plants on it."""
    yard(k, 0.42, ck.rgb("b8ac6c"))
    brick = ck.rgb("b9694a")
    c = spot(-9, -4)
    k.lathe(c, [(20, 0, None), (20, 26, brick), (15, 30, brick), (11, 170, k.shade(brick, 0.05)), (14, 174, brick), (14, 182, brick), (9, 182, ck.DARK)], brick, sides=12, tex=0.95)
    p = spot(10, 4)
    for x0, x1, y0, y1, h in ((-34, 34, -26, -20, 34), (28, 34, -26, 30, 54), (-34, -28, -26, 6, 22), (0, 34, 24, 30, 66)):
        k.box(p.x + x0, p.x + x1, p.y + y0, p.y + y1, 0, h, k.shade(brick, 0.06), None, 0.95)
    k.box(p.x + 33.5, p.x + 35.5, p.y - 8, p.y + 10, 12, 40, ck.DARK, None, 0.1)
    wheel = spot(-14, 14) + UPWARD * 15
    for i in range(16):
        a0, a1 = math.tau * i / 16, math.tau * (i + 1) / 16
        k.rod(wheel + Vector((math.cos(a0) * 16, 0, math.sin(a0) * 16)), wheel + Vector((math.cos(a1) * 16, 0, math.sin(a1) * 16)), 2.6, 2.6, ck.rgb("7a4a36"), None, 5, 0.6)
    for i in range(4):
        a = math.pi * i / 4
        k.rod(wheel - Vector((math.cos(a) * 15, 0, math.sin(a) * 15)), wheel + Vector((math.cos(a) * 15, 0, math.sin(a) * 15)), 1.4, 1.4, ck.rgb("7a4a36"), None, 5, 0.6)
    ferns([(25, 9, 12), (-24, 5, 11)])(k)


def ferns(points, flowers=None):
    import land_lanrei
    return land_lanrei.ferns(points, flowers)


def cattle(k):
    for x, y, t, c in ((-12, -3, 20, "d8c3a0"), (12, 2, -30, "b98f68"), (2, 9, 8, "e6d9c0")):
        ox(k, spot(x, y), t, ck.rgb(c), hump=True)


def sail(k, hull, cloth):
    """A small fishing boat with one white sail."""
    ink = k.ink()
    n = 15
    rows = []
    for z, wide in ((0, 0.45), (8, 0.9), (16, 1.0)):
        rows.append([Vector((t * 44 * s, s * 15 * wide * (1 - abs(t) ** 2.4), z + 9 * abs(t) ** 3 * (z > 5))) for s in (1, -1) for t in (i / (n - 1) * 2 - 1 for i in range(n))])
    pts, m = [p for r in rows for p in r], 2 * n
    for r in range(2):
        k.mesh(pts, [[r * m + i, r * m + (i + 1) % m, (r + 1) * m + (i + 1) % m, (r + 1) * m + i] for i in range(m)], WHITEWASH if r else hull, ink, 0.6)
    k.mesh([p - UPWARD * 4 for p in rows[2]], [list(range(m))], ck.rgb("a5804f"), None, 0.8)
    k.rod((4, 0, 8), (4, 0, 104), 2.2, 1.6, lk.POST, None, 7)
    a, b, c = Vector((4, 0, 100)), Vector((6, 0, 26)), Vector((-46, 0, 30))
    pts, faces, q = [], [], 7
    for i in range(q + 1):
        for j in range(q + 1):
            u, v = i / q, j / q
            p = a.lerp(b, u).lerp(a.lerp(c, u), v)
            pts.append(p + Vector((0, -9 * math.sin(math.pi * u) * math.sin(math.pi * v), 0)))
    for i in range(q):
        for j in range(q):
            f = [i * (q + 1) + j, i * (q + 1) + j + 1, (i + 1) * (q + 1) + j + 1, (i + 1) * (q + 1) + j]
            faces += [f, f[::-1]]
    k.mesh(pts, faces, cloth, None, 0.4)
    k.rod((6, 0, 25), (-48, 0, 29), 1.6, 1.3, lk.POST, None, 6)


def props():
    out = {}
    for n, keep in (("pines_1", [(-20, 1, 68), (3, -7, 84), (20, 5, 62)]), ("pines_2", [(-13, -4, 76), (13, -1, 86)]), ("pines_3", [(-24, -1, 64), (-3, -9, 86), (18, -3, 72), (5, 8, 56)]), ("pines_4", [(-11, 0, 72), (12, 2, 60)]),
                    ("pine_1", [(0, 0, 82)]), ("pine_2", [(0, 0, 68)]), ("pine_3", [(0, 0, 56)])):
        out[n] = grove(lambda k, at, h: giant(k, at, h, ck.rgb("67903f"), 2), keep)

    def blaze(k, at, h):
        """A wide tree in full red flower."""
        k.rod(at - UPWARD * 3, at + UPWARD * h * 0.45, h * 0.05, h * 0.035, ck.rgb("8f7455"), None, 8, 0.8)
        for i in range(5):
            a = math.tau * i / 5
            t = at + Vector((math.cos(a) * h * 0.30, math.sin(a) * h * 0.30, h * 0.60))
            k.rod(at + UPWARD * h * 0.42, t, h * 0.02, h * 0.012, ck.rgb("8f7455"), None, 6)
            dress.leaves(k, t, h * 0.20, ck.rgb("da5b3c") if i % 2 else ck.rgb("7f9c45"), 7, 0.55)
        dress.leaves(k, at + UPWARD * h * 0.74, h * 0.24, ck.rgb("e06a45"), 9, 0.55)
    out["oaks_1"] = lambda k: [giant(k, spot(-19, -2), 62, ck.rgb("67903f"), 2), blaze(k, spot(4, -8), 76), giant(k, spot(19, 3), 56, ck.rgb("67903f"), 2)]
    out["oaks_2"] = lambda k: [giant(k, spot(-12, -4), 68, ck.rgb("67903f"), 2), royal(k, spot(13, 1), 80)]
    out["oaks_3"] = lambda k: [royal(k, spot(-20, 0), 84), giant(k, spot(3, -7), 74, ck.rgb("67903f"), 2), banana(k, spot(20, 3), 50)]
    out["oak_1"], out["oak_2"] = lambda k: blaze(k, spot(0, 0), 72), lambda k: giant(k, spot(0, 0), 58, ck.rgb("67903f"), 2)
    out["olives_1"] = lambda k: [banana(k, spot(x, y), h) for x, y, h in ((4, -8, 60), (-20, -3, 54), (21, 1, 58), (-2, 8, 48))]
    out["olives_2"] = lambda k: [banana(k, spot(x, y), h) for x, y, h in ((-12, -1, 58), (13, 1, 52))]
    out["olive_1"], out["olive_2"] = lambda k: banana(k, spot(0, 0), 60), lambda k: banana(k, spot(0, 0), 50)
    coco = ck.rgb("83a748")
    out["palms_1"] = lambda k: [royal(k, spot(x, y), h, col=coco, lean=l) for x, y, h, l in ((9, -7, 100, 0.25), (-14, -2, 86, -0.3), (15, 5, 74, 0.2))]
    out["palms_2"] = lambda k: [royal(k, spot(x, y), h, col=coco, lean=l) for x, y, h, l in ((-8, 0, 94, -0.3), (9, 3, 76, 0.28))]
    out["palms_3"] = lambda k: [royal(k, spot(x, y), h, col=coco, lean=l) for x, y, h, l in ((-6, -8, 100, 0.1), (12, -4, 88, 0.3), (-22, 0, 78, -0.3), (24, 3, 72, 0.2), (0, 8, 72, -0.15))]
    out["palm_1"] = lambda k: royal(k, spot(0, 0), 92, col=coco, lean=0.28)
    out["poplars_1"] = lambda k: [royal(k, spot(x, y), h) for x, y, h in ((-3, -5, 122), (-18, 0, 104), (15, 1, 110))]
    out["poplars_2"] = lambda k: [royal(k, spot(x, y), h) for x, y, h in ((-7, -2, 116), (9, 2, 98))]
    out["cypress_1"] = lambda k: royal(k, spot(0, 0), 112)
    out["bush_1"], out["bush_2"], out["bush_3"] = ferns([(-8, 0, 12), (6, -2, 14), (3, 6, 10)]), ferns([(0, 0, 15)]), ferns([(-6, -1, 12), (8, 2, 11)])
    out["oleander_1"], out["oleander_2"] = ferns([(-9, 0, 12), (4, -3, 14), (9, 4, 11)], CORAL), ferns([(0, 0, 14)], MANGO)
    out["pear_1"], out["pear_2"] = ferns([(-7, -1, 16), (8, 2, 13)]), ferns([(0, 0, 17)])
    green, pale = ck.rgb("92aa48"), ck.rgb("c0c25e")
    out["tuft_1"], out["tuft_2"], out["tuft_3"] = tufts([(-8, 0, green), (6, -3, pale), (3, 5, green)]), tufts([(-5, -1, green), (6, 2, pale)]), tufts([(0, 0, green)])

    def stones(points):
        return boulders([(x, y, w, h, c) for (x, y, w, h), c in zip(points, ("cbb893", "d8c7a2", "b9a681", "c4b08a"))])
    out["rocks_1"], out["rocks_2"] = stones([(-9, 0, 26, 17), (10, 3, 17, 11), (1, 7, 10, 6)]), stones([(0, 0, 32, 23), (15, 5, 13, 8)])
    out["rocks_3"], out["rocks_4"] = stones([(-5, 0, 18, 11), (7, 2, 13, 9)]), stones([(-13, -2, 24, 26), (7, -4, 28, 19), (-2, 6, 17, 10), (17, 6, 11, 7)])
    # Round-headed limestone hills, wider than high.
    out["crag_1"], out["crag_2"] = karst([(-12, -3, 66, 74), (15, -2, 70, 96)], ck.rgb("67903f")), karst([(3, -2, 88, 92), (-21, 5, 44, 48)], ck.rgb("67903f"))
    out["crag_3"], out["crag_4"] = karst([(-18, -3, 60, 78), (9, -7, 84, 118), (27, 3, 46, 58)], ck.rgb("67903f")), karst([(0, 0, 58, 54)], ck.rgb("67903f"))
    out["wheat_1"], out["wheat_2"], out["wheat_3"] = (lambda k: cane(k, "tall")), (lambda k: cane(k, "half")), (lambda k: cane(k, "young"))
    out["garden_1"], out["garden_2"], out["plough_1"], out["orchard_1"] = tobacco, tobacco, ploughed, fruit_trees
    out["farm_1"], out["farm_2"], out["farm_3"] = farm_white, farm_hut, farm_painted
    out["shrine_1"], out["ruin_1"] = chapel, sugar_mill
    out["flock_1"] = out["flock_2"] = cattle
    out["boat_1"], out["boat_2"] = lambda k: sail(k, SEA_BLUE, ck.rgb("f3ead6")), lambda k: sail(k, CORAL, ck.rgb("efe0c0"))
    return out


# ---- Camps: from huts between the palms to a hill house over the whole valley.

def logs(k, points, h=44.0):
    """A breastwork of palm logs and sandbags."""
    line = [spot(x, y) for x, y in points]
    for a, b in zip(line, line[1:]):
        n = max(2, int((b - a).length / 13))
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            t = h * k.rng.uniform(0.86, 1.1)
            k.rod(p, p + UPWARD * t, 6.6, 6.2, k.shade(ck.rgb("b3a184"), 0.07), None, 8, 0.7)
            k.rod(p + UPWARD * t, p + UPWARD * (t + 1), 5.6, 5.6, ck.rgb("d9c79c"), None, 8, 0.3)
        k.rod(a + UPWARD * h * 0.62, b + UPWARD * h * 0.62, 3, 3, lk.POST, None, 6)


def base_1(k):
    earth(k, TILE * 0.86, SANDY)
    royal(k, spot(-52, -16), 225, lean=-0.08)
    royal(k, spot(50, -12), 205, lean=0.1)
    bohio(k, 4, -14, 140, 170, 0.62)
    bohio(k, -36, 2, 90, 104, 0.55)
    bohio(k, 36, 7, 84, 96, 0.52)
    logs(k, [(-14, 41), (-54, 21)], 36)
    logs(k, [(14, 41), (50, 23), (72, 11)], 36)
    fire(k, 2, 20)
    banana(k, spot(-60, 8), 84)
    crates(k, [(24, 24, 0), (30, 21, 0)])


def base_2(k):
    earth(k, TILE * 0.92, SANDY)
    giant(k, spot(-54, -17), 200, ck.rgb("67903f"), 2)
    royal(k, spot(-76, -3), 200, lean=-0.1)
    royal(k, spot(66, -9), 220, lean=0.1)
    logs(k, [(-14, 42), (-80, 8), (-80, -2)], 42)
    logs(k, [(14, 42), (80, 8), (80, -2)], 42)
    tiled_house(k, 0, -17, 130, 200, 0.62, WHITEWASH, SEA_BLUE)
    bohio(k, -42, 0, 100, 116, 0.56)
    bohio(k, 48, 5, 92, 104, 0.52)
    lookout(k, 34, -17, 180, straw=PALM_STRAW)
    fire(k, 0, 20)
    crates(k, [(26, 23, 0), (32, 20, 0), (28, 21, 1)])
    pennant(k, -14, 38, 100)


def base_3(k):
    earth(k, TILE * 0.96, SANDY)
    giant(k, spot(-64, -16), 210, ck.rgb("67903f"), 2)
    for x, y, h, l in ((-30, -31, 230, -0.05), (34, -30, 240, 0.06), (72, -8, 215, 0.1)):
        royal(k, spot(x, y), h, lean=l)
    logs(k, [(-14, 43), (-86, 5), (-83, -4), (-6, -41), (6, -41), (83, -4), (86, 5), (14, 43)], 48)
    tiled_house(k, 2, -21, 150, 230, 0.66, WHITEWASH, SEA_BLUE, h=84)
    tiled_house(k, -44, -8, 96, 130, 0.54, CORAL, WHITEWASH, porch=False)
    bohio(k, 48, -5, 110, 130, 0.56)
    bohio(k, -56, 7, 80, 90, 0.50)
    bohio(k, 60, 9, 76, 84, 0.48)
    for x in (-80, 80):
        lookout(k, x, 4, 165, 32, PALM_STRAW)
    fire(k, 0, 19, 1.0)
    crates(k, [(30, 21, 0), (36, 18, 0), (31, 19.5, 1)])
    for x in (-15, 15):
        pennant(k, x, 41, 112)
    dress.well(k, spot(-24, 20))


def base_4(k):
    """The seat of the land: a white hill house with an arcade and a bell tower over the camp."""
    earth(k, TILE * 0.98, SANDY)
    for x, y, h, l in ((-70, -10, 240, -0.06), (-34, -32, 250, 0), (48, -26, 245, 0.05), (74, -6, 225, 0.1)):
        royal(k, spot(x, y), h, lean=l)
    logs(k, [(-15, 43), (-88, 6), (-85, -4), (-6, -43), (6, -43), (85, -4), (88, 6), (15, 43)], 52)
    c, s = spot(0, -14), TILE * 0.60
    k.prism([(c.x + math.cos(math.tau * i / 26) * s * (1 + 0.05 * math.sin(i * 1.7)), c.y + math.sin(math.tau * i / 26) * s * (1 + 0.05 * math.cos(i * 1.3))) for i in range(26)], 0, 34, ck.rgb("cbb48b"), None, 1.0, top=SANDY)
    n = len(k.verts)
    tiled_house(k, 4, -20, 160, 260, 0.66, WHITEWASH, SEA_BLUE, h=104)
    tiled_house(k, -34, -8, 100, 130, 0.54, MANGO, WHITEWASH, porch=False)
    t = spot(30, -24)
    k.box(t.x - 20, t.x + 20, t.y - 20, t.y + 20, 0, 170, WHITEWASH, None, 0.5)
    k.box(t.x + 20, t.x + 21.5, t.y - 8, t.y + 8, 124, 156, ck.DARK, None, 0.1)
    k.box(t.x - 8, t.x + 8, t.y - 21.5, t.y - 20, 124, 156, ck.DARK, None, 0.1)
    k.mesh([Vector((t.x + a * 27, t.y + b * 27, 170)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [Vector((t.x, t.y, 206))], [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4], [3, 2, 1, 0]], TILES, None, 0.9)
    for i in range(n, len(k.verts)):
        k.verts[i] = k.verts[i] + UPWARD * 34
    tiled_house(k, 50, 2, 90, 120, 0.52, CORAL, WHITEWASH, porch=False)
    bohio(k, -58, 9, 90, 100, 0.52)
    for x in (-82, 82):
        lookout(k, x, 4, 180, 34, PALM_STRAW)
    fire(k, 2, 21, 1.05)
    for x in (-16, 16):
        pennant(k, x, 41, 124)
    pennant(k, 24, 7, 150)
    crates(k, [(34, 22, 0), (40, 19, 0), (35, 20.5, 1)])
    dress.well(k, spot(-30, 21))


def hamlet(paint, main):
    def build(k):
        earth(k, TILE * 0.72, SANDY)
        tiled_house(k, 12, -8, 96, 140, 0.52, paint, WHITEWASH if paint is not WHITEWASH else SEA_BLUE)
        bohio(k, -22, -3, 96, 112, 0.52)
        royal(k, spot(-38, -7), 165, lean=-0.08)
        main(k)
    return build


VILLAGES = {
    "village_shepherds": hamlet(WHITEWASH, lambda k: [ox(k, spot(-22, 13), 20, ck.rgb("d8c3a0"), hump=True, s=0.9), ox(k, spot(0, 17), -25, ck.rgb("b98f68"), hump=True, s=0.9)]),
    "village_smiths": hamlet(MANGO, lambda k: [fire(k, 2, 15, 0.9), crates(k, [(24, 13, 0), (29, 10, 0), (26, 11.5, 1)], 16), k.box(*(lambda p: (p.x - 14, p.x + 14, p.y - 9, p.y + 9))(spot(-13, 15)), 0, 18, ck.rgb("6d6256"), None, 0.8)]),
    "village_healers": hamlet(MINT, lambda k: [houses.washing(k, (spot(-30, 9).x, spot(-30, 9).y), (spot(-4, 19).x, spot(-4, 19).y), 4), ferns([(26, 13, 13)], CORAL)(k)]),
    "village_weavers": hamlet(CORAL, lambda k: [banana(k, spot(33, 5), 70), crates(k, [(16, 16, 0), (-10, 16, 0)], 15)]),
    "village_messengers": hamlet(WHITEWASH, lambda k: [lookout(k, -36, 7, 140, 30, PALM_STRAW), pennant(k, 0, 18, 96)]),
}


def field(level):
    def build(k):
        cane(k, ("young", "half", "tall")[level - 1])
        bohio(k, -14, 13, 70, 80, 0.42)
        for i in range(level):
            dress.stack(k, spot(8 + i * 11, 21 - i * 5), 13 + level, 24 + level * 3)
    return build


PLACES = {"base_1": base_1, "base_2": base_2, "base_3": base_3, "base_4": base_4, **VILLAGES, **{"farmland_%d" % n: field(n) for n in (1, 2, 3)}}
