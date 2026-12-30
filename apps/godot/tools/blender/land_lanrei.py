"""Lanrei (id `vietnam`): a green country of jungle, rice and limestone towers. The same names as world_props.PROPS and world_places.PLACES, so
the map's plan (LandPlan) and the game ask for the same things and get this land's: its woods are high forest, its poplars bamboo, its wheat
is rice. Invented like the rest: no flag, emblem or real building of any country."""

import math

from mathutils import Vector

import camp_dress as dress
import camp_houses as houses
import camp_kit as ck
import land_kit as lk
import world_props as wp
from land_kit import BAMBOO, BAMBOO_DRY, DEEP_LEAF, LEAF, YOUNG, banana, bamboo, broad, giant, hut, karst, lookout, ox, paddy, palisade, royal
from world_places import crates, done, earth, fire, pennant, put
from world_props import TILE, UPWARD, boulders, bushes, grove, patch, rows_of, spot, tufts, yard

EARTH = ck.rgb("b98c5e")
FERN, HIBISCUS = ck.rgb("6c9344"), ck.rgb("d6524a")
RED_ROOF = ck.rgb("9a4632")

GROUNDS = {
    "sand": "c9b184", "steppe": "b4ae62", "meadow": "8b9f54", "forest": "62794a", "gravel": "a89c80", "soil": "8f6a48",
}
CLIFF = "a39f90"
SWAP = {
    "b59a58": "9aa552", "a9995a": "8fa64a", "93934c": "7a9a40", "c7ae62": "b3bd5c", "7f9247": "6f9a3c", "8d9d4e": "7fa844", "a9b05e": "a2c152", "68773a": "4c7433", "7c8a45": "5f8a3a",
    "8f8f4c": "7b9440", "9a8c50": "7f9446", "d9553f": "d6524a", "e8c04a": "e6d06a", "c49a6b": "a29c88", "b99a78": "b3ad9a", "b0a089": "9c9a8c", "b58a62": "8f8b7c", "9a9078": "8b8d7c", "b59270": "a5a292",
}


def ferns(points, flowers=None):
    def build(k):
        for x, y, r in points:
            at = spot(x, y)
            ink = k.ink()
            for i in range(9):
                broad(k, at, r * k.rng.uniform(1.0, 1.4), r * 0.34, r * 0.7, math.tau * i / 9 + k.rng.uniform(-0.2, 0.2), ck.rgb("83ab4c") if i % 3 else YOUNG, 1.6, ink)
            if flowers is not None:
                for _ in range(6):
                    a = k.rng.uniform(0, 6.3)
                    k.stone(at + Vector((math.cos(a) * r * 0.8, math.sin(a) * r * 0.8, r * k.rng.uniform(0.4, 0.9))), (5, 5, 4.5), 0, flowers, jitter=0.1, round_=1.1, tex=0.1)
    return build


def lotus(k):
    for i in range(9):
        a = i * 2.4
        p = spot(math.cos(a) * 6.5 * math.sqrt(i + 0.4), math.sin(a) * 3.4 * math.sqrt(i + 0.4))
        r = k.rng.uniform(9, 14)
        k.prism([(p.x + math.cos(math.tau * j / 12) * r, p.y + math.sin(math.tau * j / 12) * r) for j in range(12)], 0.5, 1.8, k.shade(ck.rgb("6d9a58"), 0.1), 0.6, 0.6)
        if i % 3 == 0:
            for j in range(7):
                broad(k, p + UPWARD * 9, 8, 5, 6, math.tau * j / 7, ck.rgb("e8b7b6"), 0.0)
            k.rod(p, p + UPWARD * 9, 1.2, 1.2, LEAF, 0.5, 5)


def buffaloes(k):
    ox(k, spot(-12, -3), 20, ck.rgb("6f655c"))
    ox(k, spot(12, 3), -30, ck.rgb("7d7166"))
    ox(k, spot(3, 9), 5, ck.rgb("857769"), s=0.62)


def tower_ruin(k):
    """An old brick tower in tiers, trees growing out of it."""
    yard(k, 0.40, ck.rgb("a7a069"))
    p = Vector((0, 0, 0))
    brick = ck.rgb("b5714c")
    z = 0
    for i, (w, h) in enumerate(((56, 60), (44, 36), (32, 28), (20, 22))):
        k.box(-w / 2, w / 2, -w / 2, w / 2, z, z + h, k.shade(brick, 0.05), None, 0.95)
        k.box(-w / 2 - 4, w / 2 + 4, -w / 2 - 4, w / 2 + 4, z + h - 6, z + h, k.shade(ck.rgb("c9875c"), 0.05), None, 0.9)
        z += h
    k.box(-9, 9, -30, -27, 0, 40, ck.DARK, None, 0.1)
    dress.leaves(k, p + UPWARD * z, 15, DEEP_LEAF, 6)
    dress.leaves(k, Vector((24, -20, 62)), 12, LEAF, 5)
    ferns([(-24, 10, 11), (22, 9, 10)])(k)


def wayside(k):
    """A small wooden house for quiet by the road, two curved roofs one over the other, a great tree behind."""
    yard(k, 0.44, ck.rgb("b9a06a"))
    giant(k, spot(-24, -9), 170)
    k.box(-46, 46, -46, 46, 0, 12, ck.QUOIN, None, 0.9)
    for z, w, h in ((12, 34, 46), (92, 20, 24)):
        k.box(-w, w, -w, w, z, z + h, ck.rgb("b06a42"), None, 0.7)
        for sx in (-1, 1):
            for sy in (-1, 1):
                k.rod((sx * w * 1.12, sy * w * 1.12, z), (sx * w * 1.12, sy * w * 1.12, z + h), 3.2, 3.2, ck.rgb("8a3f2a"), None, 7)
        r = w * 1.95
        corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        ring0 = [Vector((x * r, y * r, z + h + 9)) for x, y in corners]
        mids = [Vector(((a[0] + b[0]) / 2 * r * 0.94, (a[1] + b[1]) / 2 * r * 0.94, z + h)) for a, b in zip(corners, corners[1:] + corners[:1])]
        rim = [v for pair in zip(ring0, mids) for v in pair]
        top = [Vector((v.x * 0.40, v.y * 0.40, z + h + 34)) for v in rim]
        n = len(rim)
        k.mesh(rim + top, [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)] + [list(range(2 * n - 1, n - 1, -1)), list(range(n, 2 * n))] + [list(range(n - 1, -1, -1))], RED_ROOF, None, 0.95)
    k.rod((0, 0, 150), (0, 0, 172), 3, 1, ck.rgb("d0a548"), None, 7)
    k.box(-10, 10, -36, -33.5, 12, 46, ck.DARK, None, 0.1)
    houses.jar(k, spot(16, 13), 8)


def sampan(k, cover):
    """A long low boat with an arched mat over its middle."""
    ink = k.ink()
    n = 15
    rows = []
    for z, wide in ((0, 0.5), (8, 0.9), (14, 1.0)):
        rows.append([Vector((t * 58 * s, s * 12 * wide * (1 - abs(t) ** 2.2), z + 15 * abs(t) ** 3 * (z > 5))) for s in (1, -1) for t in (i / (n - 1) * 2 - 1 for i in range(n))])
    pts = [p for r in rows for p in r]
    m = 2 * n
    for r in range(2):
        k.mesh(pts, [[r * m + i, r * m + (i + 1) % m, (r + 1) * m + (i + 1) % m, (r + 1) * m + i] for i in range(m)], ck.rgb("7a563a"), ink, 0.8)
    k.mesh([p - UPWARD * 4 for p in rows[2]], [list(range(m))], ck.rgb("94704b"), None, 0.8)
    for i in range(7):
        x = -20 + i * 6
        for j in range(8):
            a0, a1 = math.pi * j / 8, math.pi * (j + 1) / 8
            k.rod((x, math.cos(a0) * 12, 12 + math.sin(a0) * 21), (x, math.cos(a1) * 12, 12 + math.sin(a1) * 21), 3.6, 3.6, k.shade(cover, 0.05), None, 6, 0.9)
    k.rod((38, 0, 16), (64, -16, 40), 1.6, 1.2, BAMBOO_DRY, None, 5)


def tea(k):
    s = patch(k, ck.rgb("a37a4c"))
    for r in range(7):
        x = -s * 0.82 + s * 1.64 * r / 6
        for i in range(12):
            dress.leaves(k, Vector((x, s * 0.86 - s * 1.72 * i / 11, 8)), 12, k.shade(ck.rgb("5f8a3f"), 0.08), 4, 0.75)


def mud(k):
    s = patch(k, lk.MUD)
    k.prism([(-s * 0.92, -s * 0.92), (s * 0.92, -s * 0.92), (s * 0.92, s * 0.92), (-s * 0.92, s * 0.92)], 0.4, 2.4, ck.rgb("a3a08a"), None, 0.3, top=ck.rgb("a3a08a"))
    for r in range(8):
        x = -s * 0.8 + s * 1.6 * r / 7
        k.rod((x, s * 0.88, 2), (x, -s * 0.2 + k.rng.uniform(-9, 9), 2), 5, 5, k.shade(lk.MUD, 0.08), None, 7, 0.95)
    ox(k, spot(10, 6), 215, ck.rgb("6f655c"), s=0.9)


def bananas(k):
    s = patch(k, ck.rgb("9a9150"), 0.47)
    for y in (0.5, -0.5):
        for x in (-0.5, 0.5):
            banana(k, Vector((x * s, y * s, 2)), k.rng.uniform(76, 92))


def farm_stilts(k):
    yard(k, 0.46, EARTH)
    bamboo(k, spot(-28, -10), 130, 8)
    hut(k, 8, 0, 120, 150, 0.52, 0, 38, 58, 66)
    houses.jar(k, spot(-16, 13), 8)
    houses.jar(k, spot(-21, 11), 6)
    banana(k, spot(31, 3), 66, fruit=False)


def farm_low(k):
    yard(k, 0.46, EARTH)
    banana(k, spot(-27, -4), 84)
    hut(k, 6, -5, 120, 170, 0.50, 0, 0, 56, 74, ck.rgb("c4a06c"))
    hut(k, 22, 11, 70, 90, 0.42, 0, 0, 44, 48, BAMBOO_DRY)
    ox(k, spot(-14, 13), 35, ck.rgb("7d7166"), s=0.8)


def farm_pair(k):
    yard(k, 0.46, EARTH)
    royal(k, spot(30, -8), 150)
    hut(k, -8, -5, 110, 130, 0.50, 0, 30, 54, 60, BAMBOO_DRY, ck.rgb("b0925a"))
    hut(k, 17, 8, 90, 100, 0.46, 0, 0, 50, 56, ck.rgb("a17c55"))
    crates(k, [(-24, 13, 0)], 15)


def mossy(points):
    return boulders([(x, y, w, h, c) for (x, y, w, h), c in zip(points, ("9a988a", "aeaa98", "8a8878", "a29f8e"))])


def props():
    out = {}
    for n, keep in (("pines_1", [(-20, 1, 70), (3, -7, 88), (20, 5, 64)]), ("pines_2", [(-13, -4, 78), (13, -1, 90)]), ("pines_3", [(-24, -1, 66), (-3, -9, 90), (18, -3, 74), (5, 8, 58)]), ("pines_4", [(-11, 0, 74), (12, 2, 62)]),
                    ("pine_1", [(0, 0, 86)]), ("pine_2", [(0, 0, 70)]), ("pine_3", [(0, 0, 58)]),
                    ("oaks_1", [(-19, -2, 62), (4, -8, 74), (19, 3, 58)]), ("oaks_2", [(-12, -4, 70), (12, 1, 60)]), ("oak_1", [(0, 0, 70)]), ("oak_2", [(0, 0, 56)])):
        out[n] = grove(giant, keep)
    out["oaks_3"] = lambda k: [bamboo(k, spot(-20, 0), 78, 6), giant(k, spot(3, -7), 80), banana(k, spot(20, 3), 52)]
    out["olives_1"] = lambda k: [banana(k, spot(x, y), h) for x, y, h in ((4, -8, 62), (-20, -3, 56), (21, 1, 58), (-2, 8, 50))]
    out["olives_2"] = lambda k: [banana(k, spot(x, y), h) for x, y, h in ((-12, -1, 60), (13, 1, 54))]
    out["olive_1"] = lambda k: banana(k, spot(0, 0), 62)
    out["olive_2"] = lambda k: banana(k, spot(0, 0), 52)
    out["palms_1"] = lambda k: [royal(k, spot(x, y), h, lean=l) for x, y, h, l in ((9, -7, 104, 0.1), (-14, -2, 88, -0.12), (15, 5, 76, 0.05))]
    out["palms_2"] = lambda k: [royal(k, spot(x, y), h, lean=l) for x, y, h, l in ((-8, 0, 98, -0.1), (9, 3, 76, 0.12))]
    out["palms_3"] = lambda k: [royal(k, spot(x, y), h, lean=l) for x, y, h, l in ((-6, -8, 104, 0), (12, -4, 90, 0.12), (-22, 0, 80, -0.14), (24, 3, 72, 0.1), (0, 8, 74, 0))]
    out["palm_1"] = lambda k: royal(k, spot(0, 0), 96, lean=0.08)
    out["poplars_1"] = lambda k: [bamboo(k, spot(x, y), h, 7) for x, y, h in ((-3, -5, 100), (-19, 0, 82), (15, 1, 88))]
    out["poplars_2"] = lambda k: [bamboo(k, spot(x, y), h, 8) for x, y, h in ((-7, -2, 90), (9, 2, 76))]
    out["cypress_1"] = lambda k: bamboo(k, spot(0, 0), 84, 10)
    out["bush_1"] = ferns([(-8, 0, 12), (6, -2, 14), (3, 6, 10)])
    out["bush_2"] = ferns([(0, 0, 15)])
    out["bush_3"] = ferns([(-6, -1, 12), (8, 2, 11)])
    out["oleander_1"] = ferns([(-9, 0, 12), (4, -3, 14), (9, 4, 11)], HIBISCUS)
    out["oleander_2"] = ferns([(0, 0, 14)], HIBISCUS)
    out["reeds_1"], out["reeds_2"] = lotus, wp.reeds
    out["pear_1"] = ferns([(-7, -1, 16), (8, 2, 13)])
    out["pear_2"] = ferns([(0, 0, 17)])
    green, pale = ck.rgb("7da045"), ck.rgb("a9bc58")
    out["tuft_1"] = tufts([(-8, 0, green), (6, -3, pale), (3, 5, green)])
    out["tuft_2"] = tufts([(-5, -1, green), (6, 2, pale)])
    out["tuft_3"] = tufts([(0, 0, green)])
    out["rocks_1"] = mossy([(-9, 0, 26, 17), (10, 3, 17, 11), (1, 7, 10, 6)])
    out["rocks_2"] = mossy([(0, 0, 32, 23), (15, 5, 13, 8)])
    out["rocks_3"] = mossy([(-5, 0, 18, 11), (7, 2, 13, 9)])
    out["rocks_4"] = mossy([(-13, -2, 24, 26), (7, -4, 28, 19), (-2, 6, 17, 10), (17, 6, 11, 7)])
    out["crag_1"] = karst([(-13, -3, 44, 120), (12, -4, 50, 160), (23, 7, 30, 62)])
    out["crag_2"] = karst([(4, -3, 56, 140), (-20, 4, 34, 78)])
    out["crag_3"] = karst([(-20, -4, 42, 130), (6, -8, 54, 190), (27, 1, 36, 104)])
    out["crag_4"] = karst([(0, 0, 44, 84)])
    out["wheat_1"] = lambda k: paddy(k, "green")
    out["wheat_2"] = lambda k: paddy(k, "ripe")
    out["wheat_3"] = lambda k: paddy(k, "seed")
    out["garden_1"] = tea
    out["garden_2"] = lambda k: rows_of(k, ck.rgb("86ab4b"), 6, 12, 14)
    out["plough_1"] = mud
    out["orchard_1"] = bananas
    out["farm_1"], out["farm_2"], out["farm_3"] = farm_stilts, farm_low, farm_pair
    out["shrine_1"], out["ruin_1"] = wayside, tower_ruin
    out["flock_1"] = out["flock_2"] = buffaloes
    out["boat_1"] = lambda k: sampan(k, ck.rgb("c2a263"))
    out["boat_2"] = lambda k: sampan(k, ck.rgb("a8885a"))
    return out


# ---- Its camps, from a few huts under the trees to the seat of a land.

def base_1(k):
    earth(k, TILE * 0.86, EARTH)
    giant(k, spot(-44, -20), 215)
    bamboo(k, spot(-62, -6), 150, 10)
    bamboo(k, spot(50, -12), 160, 11)
    hut(k, 4, -14, 130, 160, 0.62, 0, 40, 60, 72)
    hut(k, -34, 3, 90, 100, 0.55, 0, 0, 50, 58, BAMBOO_DRY)
    hut(k, 36, 8, 84, 96, 0.52, 0, 0, 48, 54, ck.rgb("b0925a"))
    palisade(k, [(-14, 41), (-54, 21)], 40)
    palisade(k, [(14, 41), (50, 23), (72, 11)], 40)
    fire(k, 2, 20)
    banana(k, spot(-56, 12), 80)
    crates(k, [(24, 24, 0), (30, 21, 0)])
    houses.jar(k, spot(-20, 23), 9)


def base_2(k):
    earth(k, TILE * 0.92, EARTH)
    giant(k, spot(-52, -18), 220)
    bamboo(k, spot(-74, -2), 150, 10)
    bamboo(k, spot(64, -11), 165, 11)
    palisade(k, [(-14, 42), (-80, 8), (-80, -2)], 50)
    palisade(k, [(14, 42), (80, 8), (80, -2)], 50)
    hut(k, 2, -18, 150, 190, 0.62, 0, 40, 64, 80)
    hut(k, -40, -2, 100, 120, 0.56, 0, 28, 54, 60, BAMBOO_DRY)
    hut(k, 44, 2, 100, 110, 0.54, 0, 0, 52, 60)
    lookout(k, 30, -16, 190)
    fire(k, 0, 19)
    hut(k, -24, 18, 70, 80, 0.48, 0, 0, 44, 48, ck.rgb("b0925a"))
    crates(k, [(28, 22, 0), (34, 19, 0), (30, 20, 1)])
    pennant(k, -14, 38, 100)
    banana(k, spot(60, 13), 76)


def base_3(k):
    earth(k, TILE * 0.96, EARTH)
    giant(k, spot(-62, -17), 230)
    bamboo(k, spot(-30, -31), 170, 11)
    palisade(k, [(-14, 43), (-86, 5), (-83, -4), (-6, -41), (6, -41), (83, -4), (86, 5), (14, 43)], 58)
    hut(k, 4, -22, 170, 220, 0.66, 0, 44, 72, 96, hip=30)
    hut(k, -40, -11, 120, 150, 0.56, 0, 32, 58, 66, BAMBOO_DRY)
    hut(k, 46, -9, 120, 150, 0.56, 0, 32, 58, 66)
    hut(k, -56, 5, 84, 96, 0.52, 0, 0, 50, 54, ck.rgb("b0925a"))
    hut(k, 58, 7, 84, 96, 0.50, 0, 0, 50, 54)
    lookout(k, -80, 4, 170, 32)
    lookout(k, 80, 4, 170, 32)
    lookout(k, 26, -20, 215)
    fire(k, 0, 18, 1.0)
    crates(k, [(30, 21, 0), (36, 18, 0), (31, 19.5, 1)])
    for x in (-15, 15):
        pennant(k, x, 41, 112)
    dress.well(k, spot(-24, 19))


def base_4(k):
    """The seat of the land: halls on terraces of stone climbing the slope, bamboo all round."""
    earth(k, TILE * 0.98, EARTH)
    for x, y, h in ((-66, -13, 235), (56, -20, 225)):
        giant(k, spot(x, y), h)
    palisade(k, [(-15, 43), (-88, 6), (-85, -4), (-6, -43), (6, -43), (85, -4), (88, 6), (15, 43)], 64)
    for r, h, y in ((0.62, 30, -13), (0.36, 66, -19)):
        c, s = spot(0, y), TILE * r
        k.prism([(c.x + math.cos(math.tau * i / 26) * s * (1 + 0.05 * math.sin(i * 1.7)), c.y + math.sin(math.tau * i / 26) * s * (1 + 0.05 * math.cos(i * 1.3))) for i in range(26)], 0, h, ck.rgb("a9a596"), None, 1.0, top=EARTH)

    def up(z, *a, **kw):
        n = len(k.verts)
        hut(k, *a, **kw)
        for i in range(n, len(k.verts)):
            k.verts[i] = k.verts[i] + UPWARD * z
    up(66, 0, -24, 180, 230, 0.66, 0, 30, 78, 108, hip=34)
    up(30, -38, -12, 120, 150, 0.56, 0, 30, 58, 68, BAMBOO_DRY)
    up(30, 40, -10, 120, 150, 0.56, 0, 30, 58, 68)
    hut(k, -58, 8, 96, 110, 0.52, 0, 0, 52, 58, ck.rgb("b0925a"))
    hut(k, 60, 8, 96, 110, 0.52, 0, 0, 52, 58)
    for x in (-82, 82):
        lookout(k, x, 4, 185, 34)
    bamboo(k, spot(-24, 7), 90, 8)
    fire(k, 2, 21, 1.05)
    for x in (-16, 16):
        pennant(k, x, 41, 124)
    pennant(k, 22, 6, 150)
    crates(k, [(34, 22, 0), (40, 19, 0), (35, 20.5, 1)])
    dress.well(k, spot(-30, 21))


def hamlet(main, extra):
    def build(k):
        earth(k, TILE * 0.72, EARTH)
        hut(k, 14, -8, 120, 150, 0.54, 0, 34, 56, 66)
        hut(k, -20, -5, 100, 120, 0.50, 0, 0, 52, 60, BAMBOO_DRY)
        main(k)
        extra(k)
    return build


VILLAGES = {
    "village_shepherds": hamlet(lambda k: [ox(k, spot(-24, 12), 20, ck.rgb("6f655c"), s=0.9), ox(k, spot(-4, 17), -25, ck.rgb("7d7166"), s=0.9)], lambda k: [bamboo(k, spot(-38, -8), 120, 8), banana(k, spot(36, 4), 70)]),
    "village_smiths": hamlet(lambda k: [fire(k, 6, 15, 0.9), k.box(*(lambda p: (p.x - 14, p.x + 14, p.y - 9, p.y + 9))(spot(-10, 14)), 0, 18, ck.rgb("6d6256"), None, 0.8)], lambda k: [royal(k, spot(-36, -6), 130), crates(k, [(24, 13, 0), (29, 10, 0), (26, 11.5, 1)], 16)]),
    "village_healers": hamlet(lambda k: [houses.washing(k, (spot(-30, 9).x, spot(-30, 9).y), (spot(-4, 19).x, spot(-4, 19).y), 4)], lambda k: [ferns([(24, 13, 13), (32, 8, 12)], HIBISCUS)(k), giant(k, spot(-36, -9), 150)]),
    "village_weavers": hamlet(lambda k: [k.canvas([Vector(spot(-26, 9)) + UPWARD * 34, Vector(spot(-6, 19)) + UPWARD * 34, Vector(spot(-6, 19)) + UPWARD * 6, Vector(spot(-26, 9)) + UPWARD * 6], sag=3, col=ck.rgb("c4553f")), [k.rod(spot(x, y), spot(x, y) + UPWARD * 38, 2.4, 2.2, BAMBOO_DRY) for x, y in ((-26, 9), (-6, 19))]], lambda k: [bamboo(k, spot(38, -6), 120, 8), crates(k, [(18, 16, 0)], 15)]),
    "village_messengers": hamlet(lambda k: [lookout(k, -34, 4, 150, 30)], lambda k: [banana(k, spot(34, 6), 74), pennant(k, 0, 18, 96)]),
}


def field(level):
    def build(k):
        paddy(k, ("seed", "green", "ripe")[level - 1], 0.60)
        hut(k, -16, 12, 70, 84, 0.42, 0, 26, 46, 48)
        for i in range(level):
            dress.stack(k, spot(8 + i * 11, 21 - i * 5), 13 + level, 24 + level * 3)
    return build


PLACES = {"base_1": base_1, "base_2": base_2, "base_3": base_3, "base_4": base_4, **VILLAGES, **{"farmland_%d" % n: field(n) for n in (1, 2, 3)}}
