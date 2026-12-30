"""An alliance's village on the world map: the headquarters in three sizes and the five buildings members raise together, each with a small and
a grown look, and the ground marked out before there is one. Same scale and parts as world_places.py.

  alliance_hq (levels 1)   alliance_hq_2 (2 and 3)   alliance_hq_3 (4 and 5)
  ally_<building>_1 (levels 1 and 2)   ally_<building>_2 (3 to 5)   ally_site (being built)

No emblem on the hospital, and no writing or flag of any country anywhere.
"""

import math

from mathutils import Matrix, Vector

import camp_dress as dress
import camp_houses as houses
import camp_kit as ck
import camp_still as still
import world_posts as posts
import world_props as wp
from world_places import CLOTHS, crates, done, earth, fire, pennant, put, ring, tent, timber_tower
from world_props import TILE, UPWARD, spot, terrace_house, tiled

SAND, YARD = ck.rgb("d8b586"), ck.rgb("cfa878")
LINEN, SAILCLOTH = ck.rgb("e9e1cd"), ck.rgb("b9a67d")
FLAME = ck.rgb("f0a040")


def house(k, maker, look, x, y, scale):
    put(k, x, y, 0, scale)
    maker(k, look)
    done(k)


def hall(k, look, x, y, scale, size, step=0.0):
    """The great hall with the middle of its floor at (x, y), on a stone step as high as `step`."""
    w, l = size[0] * scale, size[1] * scale
    p = spot(x, y)
    if step:
        for m, z0, z1 in ((26, 0, step * 0.5), (12, step * 0.5, step)):
            k.box(p.x - w / 2 - m, p.x + w / 2 + m, p.y - l / 2 - m, p.y + l / 2 + m, z0, z1, ck.STONE, None, 1.0)
    first = len(k.verts)
    k.frame = Matrix.Translation(p + Vector((w / 2, -l / 2, 0))) @ Matrix.Scale(scale, 4)
    houses.hero_hall(k, look)
    done(k)
    for i in range(first, len(k.verts)):
        k.verts[i] = k.verts[i] + UPWARD * step


def flags(k, points, h=112):
    for i, (x, y) in enumerate(points):
        pennant(k, x, y, h, CLOTHS[i % 3])


def paving(k, x, y, r, n=22):
    """A round of flat stones, the place where people meet."""
    p = spot(x, y)
    k.prism([(p.x + math.cos(math.tau * i / n) * r, p.y + math.sin(math.tau * i / n) * r) for i in range(n)], 0, 3.4, k.shade(ck.QUOIN, 0.03), None, 1.0, top=ck.rgb("dfc79f"))
    for i in range(n):
        a = math.tau * i / n
        k.stone(p + Vector((math.cos(a) * r, math.sin(a) * r, 5)), (18, 11, 9), math.degrees(a) + 90, k.shade(ck.QUOIN, 0.06), jitter=0.1)


def alliance_hq_2(k):
    """The hall behind a wall of its own: a gate, a lookout, a guest house and the meeting place before it."""
    earth(k, TILE * 0.90, SAND)
    ring(k, [(-14, 40), (-80, 5), (-76, -4), (-6, -38), (6, -38), (78, -4), (80, 5), (14, 40)], 4, 10, 17, 24)
    wp.oak(k, spot(-50, -14), 170, ck.rgb("7d8f4c"), 1.15)
    wp.oak(k, spot(-24, -27), 130, ck.rgb("8a9a55"), 1.0)
    hall(k, 3, 12, -13, 0.50, (235, 355), 10)
    terrace_house(k, -38, 4, 120, 120, 80, 0.52)
    timber_tower(k, 66, 1, 118, 27)
    posts.gate(k, 40, 58, 14, 12)
    paving(k, 0, 19, 40)
    fire(k, 0, 19, 0.9)
    tent(k, 34, 20, 84, 0.72, LINEN)
    crates(k, [(48, 14, 0), (53, 11, 0)], 16)
    dress.well(k, spot(-28, 18))
    flags(k, [(-20, 34), (20, 34)], 118)


def alliance_hq_3(k):
    """The seat of a great alliance: a high hall on a stone step, a street of houses, towers in the wall, a grove."""
    earth(k, TILE * 1.16, SAND, 0.04)
    ring(k, [(-16, 51), (-102, 6), (-98, -6), (-6, -50), (6, -50), (98, -6), (102, 6), (16, 51)], 6, 10, 20, 24, ck.rgb("c4a377"))
    for x, y in ((-72, -13), (-54, -23), (-33, -33)):
        wp.cedar(k, spot(x, y), 150 + (x * 7) % 26)
    hall(k, 4, 10, -15, 0.62, (240, 360), 24)
    tiled(k, -46, -8, 170, 140, 104, 50, 0.56)
    terrace_house(k, -62, 5, 130, 120, 84, 0.52)
    terrace_house(k, 74, 6, 110, 130, 78, 0.50)
    tiled(k, 52, 16, 130, 110, 80, 42, 0.52)
    for x, y in ((-101, 3), (101, 3)):
        put(k, x, y)
        k.prism([(math.cos(math.tau * i / 14) * 25, math.sin(math.tau * i / 14) * 25) for i in range(14)], 0, 100, ck.STONE, None, 1.0, top=ck.QUOIN)
        for i in range(8):
            a = math.tau * i / 8
            k.obox((math.cos(a) * 22, math.sin(a) * 22, 100), (10, 9, 13), math.degrees(a), ck.QUOIN, None, 0.8)
        done(k)
    posts.gate(k, 50, 84, 16, 16)
    a, b = spot(-16, 50), spot(16, 50)
    k.obox((a + b) / 2 + UPWARD * 82, (32, (a - b).length + 22, 13), -45, ck.WOOD, None, 0.7)
    paving(k, 0, 24, 52, 26)
    fire(k, 0, 24, 1.05)
    dress.well(k, spot(-32, 20))
    tent(k, 26, 34, 84, 0.72, LINEN)
    crates(k, [(66, 24, 0), (71, 21, 0), (67, 21.5, 1)], 16)
    wp.oak(k, spot(-60, 21), 96, ck.rgb("8a9a55"))
    flags(k, [(-24, 44), (24, 44), (-14, 6), (22, 4)], 126)


def expedition(k):
    """Fighters from over the sea: four tents round a fire, their boat drawn up beside them, a tall flag, and nothing that stays."""
    earth(k, TILE * 0.62, SAND)
    tent(k, -25, -6, -8, 0.92, SAILCLOTH)
    tent(k, -4, -18, 40, 0.86, LINEN)
    tent(k, 20, -9, 84, 0.92, ck.CANVAS)
    tent(k, 31, 7, 80, 0.74, SAILCLOTH)
    fire(k, 0, 6, 1.0)
    crates(k, [(-34, 10, 0), (-30, 13, 0), (-32, 11.5, 1)], 15)
    # The boat: a hull of planks on its keel, the oars left in it.
    put(k, -8, 28, -20)
    n = 11
    for side in (-1, 1):
        for row in range(3):
            line = [Vector((i / (n - 1) * 116 - 58, side * (8 + 6 * row) * math.sin(math.pi * (0.10 + 0.80 * i / (n - 1))), 4 + row * 9 + 9 * abs(i / (n - 1) * 2 - 1) ** 3)) for i in range(n)]
            for a, b in zip(line, line[1:]):
                k.rod(a, b, 5.0, 5.0, k.shade(ck.WOOD, 0.10), None, 6, 0.7)
    for x in (-22, 0, 22):
        k.box(x - 3, x + 3, -18, 18, 18, 22, ck.WOOD, None, 0.8)
    for y in (-6, 6):
        k.rod((-40, y, 26), (44, y * 1.4, 28), 2.2, 2.2, ck.QUOIN, None, 6)
    done(k)
    flags(k, [(12, 14)], 128)


def hospital_1(k):
    """White tents, cots in the shade and washing on the line."""
    earth(k, TILE * 0.52, YARD)
    house(k, houses.infirmary, 1, 8, -4, 0.62)
    tent(k, -22, -4, -8, 0.86, LINEN)
    houses.washing(k, (spot(-30, 9).x, spot(-30, 9).y), (spot(-6, 21).x, spot(-6, 21).y), 4)
    houses.jar(k, spot(22, 12), 9)
    houses.jar(k, spot(26, 9), 7)
    dress.bush(k, spot(-38, 1), 20, ck.rgb("8c9a55"), ck.rgb("d8a9b4"))


def hospital_2(k):
    """A stone house of healing with a porch, tents beside it, a well and a garden of herbs."""
    earth(k, TILE * 0.70, YARD)
    house(k, houses.infirmary, 4, 22, -10, 0.54)
    tent(k, -40, -2, -8, 0.92, LINEN)
    tent(k, -24, 9, -8, 0.86, LINEN)
    dress.well(k, spot(2, 22))
    for i in range(3):
        a, b = spot(24 + i * 9, 20 - i * 4.5), spot(36 + i * 9, 14 - i * 4.5)
        k.obox((a + b) / 2, (16, 34, 6), 0, ck.rgb("8a6446"), None, 0.8)
        dress.leaves(k, (a + b) / 2 + UPWARD * 11, 12, ck.rgb("93a35a"), 7)
    houses.washing(k, (spot(-46, 14).x, spot(-46, 14).y), (spot(-22, 26).x, spot(-22, 26).y), 5)
    wp.oak(k, spot(-52, -8), 104, ck.rgb("7d8f4c"))


def training_1(k):
    """A yard with straw figures to practise on and the tents of those who learn."""
    earth(k, TILE * 0.54, YARD, 0.07)
    tent(k, -20, -11, 8, 0.86, SAILCLOTH)
    tent(k, 12, -15, 8, 0.86, ck.CANVAS)
    for x, y in ((-24, 9), (-8, 15), (8, 10)):
        dress.dummy(k, spot(x, y))
    for x, y in ((22, 7), (34, 1)):
        a, b = spot(x, y), spot(x + 12, y - 6)
        for p in (a, b):
            k.rod(p, p + UPWARD * 34, 3, 2.6)
        k.rod(a + UPWARD * 24, b + UPWARD * 24, 2.4, 2.4)
    ring(k, [(-46, 3), (-22, 16), (-8, 23)], 1, 9, 13, 20)
    crates(k, [(30, -8, 0), (25, -6, 0)], 15)


def training_2(k):
    """Barracks round a drill yard: a wall to climb, beams, straw figures, a lookout."""
    earth(k, TILE * 0.74, YARD, 0.05)
    house(k, houses.barracks, 3, 24, -13, 0.50)
    tent(k, -40, -5, 8, 0.86, SAILCLOTH)
    timber_tower(k, -50, 8, 96, 24)
    for x, y in ((-26, 14), (-10, 21), (6, 16)):
        dress.dummy(k, spot(x, y))
    # The wall to climb, with its rope.
    a, b = spot(24, 22), spot(44, 12)
    k.obox((a + b) / 2, (10, (a - b).length, 62), -45 + 90, k.shade(ck.rgb("a17c55"), 0.08), None, 0.8)
    for i in range(3):
        p = a.lerp(b, 0.25 + i * 0.25)
        k.rod(p + UPWARD * 62 + Vector((6, -6, 0)), p + Vector((14, -14, 2)), 1.4, 1.4, ck.SACK, None, 5)
    ring(k, [(-62, 4), (-30, 21), (-10, 31)], 2, 9, 14, 21)
    ring(k, [(12, 31), (34, 22)], 2, 9, 14, 21)
    flags(k, [(-2, 4)], 120)


def command_1(k):
    """A tiled post with a radio mast, a table of maps under an awning, sandbags before it."""
    earth(k, TILE * 0.56, YARD)
    house(k, houses.hq, 1, 14, -6, 0.60)
    posts.mast(k, spot(-28, -4), 150, 9)
    k.sandbags([spot(-34, 9), spot(-20, 17), spot(-6, 22)], 3)
    crates(k, [(-14, 6, 0), (-9, 8, 0), (-12, 6.5, 1)], 15)
    fire(k, 22, 15, 0.75)


def command_2(k):
    """The post grown into a strong house: a tower, two masts, a ring of sandbags."""
    earth(k, TILE * 0.74, YARD)
    house(k, houses.hq, 4, 22, -10, 0.54)
    posts.mast(k, spot(-46, -4), 196, 10)
    posts.mast(k, spot(-32, 5), 150, 9)
    k.sandbags([spot(-58, 6), spot(-34, 20), spot(-12, 31)], 4)
    k.sandbags([spot(12, 31), spot(36, 20)], 4)
    tent(k, -14, 14, 6, 0.74, SAILCLOTH)
    fire(k, 10, 21, 0.8)
    flags(k, [(4, 8)], 128)


def store_1(k):
    """A storehouse half dug in, sacks and jars at its door, a cart being emptied."""
    earth(k, TILE * 0.54, YARD)
    house(k, houses.treasury, 1, 12, -8, 0.60)
    dress.cart(k, spot(-24, 6), 16)
    houses.sack_pile(k, spot(6, 15), 6)
    for i, (x, y) in enumerate(((20, 10), (25, 7), (22, 6))):
        houses.jar(k, spot(x, y), 9 - i)
    crates(k, [(-36, -4, 0), (-31, -6, 0), (-34, -5, 1)], 17)
    k.barrel(spot(33, 2), 9, 22)


def store_2(k):
    """Two storehouses round a yard full of what the alliance has put by."""
    earth(k, TILE * 0.72, YARD)
    house(k, houses.treasury, 3, 28, -12, 0.52)
    tiled(k, -26, -12, 190, 120, 88, 44, 0.60)
    dress.cart(k, spot(-40, 8), 16)
    dress.cart(k, spot(-12, 25), 12)
    houses.sack_pile(k, spot(8, 20), 8)
    houses.sack_pile(k, spot(22, 17), 6)
    dress.stack(k, spot(48, 6), 17, 34)
    crates(k, [(-24, 13, 0), (-19, 15, 0), (-14, 17, 0), (-21.5, 13.5, 1), (-16.5, 15.5, 1)], 17)
    for x, y in ((36, 14), (41, 11), (38, 10)):
        k.barrel(spot(x, y), 9, 22)


def beacon(k, at):
    """A basket of fire on a pole's top."""
    k.lathe(at, [(6, 0, None), (12, 12, ck.DARK), (13, 16, ck.DARK)], ck.DARK, sides=12, tex=0.5)
    for i in range(6):
        a = math.tau * i / 6
        k.lathe(at + Vector((math.cos(a) * 5, math.sin(a) * 5, 13)), [(5, 0, None), (3.5, 10, FLAME), (0.4, 20 + (i % 3) * 5, ck.rgb("f7cf6a"))], FLAME, sides=7, tex=0.3)


def lookout_1(k):
    """A timber lookout with a beacon to light when the army is seen."""
    earth(k, TILE * 0.46, YARD)
    house(k, houses.watchtower, 2, 4, -4, 0.72)
    put(k, 0, 0)
    done(k)
    p = spot(-26, 6)
    k.rod(p, p + UPWARD * 54, 3.4, 3.0)
    beacon(k, p + UPWARD * 52)
    k.sandbags([spot(-10, 18), spot(6, 20), spot(20, 13)], 3)
    crates(k, [(26, 5, 0), (30, 2, 0)], 15)


def lookout_2(k):
    """A tower of stone over the whole valley, its beacon burning, a guardhouse at its foot."""
    earth(k, TILE * 0.62, YARD)
    put(k, 6, -10)
    r = 34
    k.prism([(math.cos(math.tau * i / 16) * (r + 8), math.sin(math.tau * i / 16) * (r + 8)) for i in range(16)], 0, 22, ck.STONE, None, 1.0, top=ck.QUOIN)
    k.prism([(math.cos(math.tau * i / 16) * r, math.sin(math.tau * i / 16) * r) for i in range(16)], 22, 214, ck.rgb("cdae80"), None, 1.0, top=ck.QUOIN)
    for i, z in enumerate((70, 118, 166)):
        a = math.radians(-60 + i * 26)
        k.obox((math.cos(a) * r, math.sin(a) * r, z), (4, 9, 20), math.degrees(a), ck.DARK, None, 0.1)
    k.prism([(math.cos(math.tau * i / 16) * (r + 9), math.sin(math.tau * i / 16) * (r + 9)) for i in range(16)], 214, 224, ck.QUOIN, None, 0.9)
    for i in range(12):
        a = math.tau * i / 12
        k.obox((math.cos(a) * (r + 4), math.sin(a) * (r + 4), 224), (10, 11, 14), math.degrees(a), ck.QUOIN, None, 0.8)
    beacon(k, Vector((0, 0, 224)))
    done(k)
    terrace_house(k, -26, 3, 110, 110, 70, 0.50)
    k.sandbags([spot(-20, 22), spot(2, 27), spot(26, 16)], 4)
    crates(k, [(34, 6, 0), (38, 3, 0), (35, 3.5, 1)], 15)
    wp.oak(k, spot(40, -8), 92, ck.rgb("7d8f4c"))


def lamp(k, at, s=1.0):
    """A great lantern: an iron cage with the light in it, a cap, and a ring to hang it by."""
    k.lathe(at, [(9 * s, 0, None), (11 * s, 3 * s, ck.DARK), (11 * s, 5 * s, ck.DARK)], ck.DARK, sides=8, tex=0.4)
    k.lathe(at + UPWARD * 5 * s, [(8 * s, 0, None), (9.5 * s, 9 * s, ck.rgb("ffd873")), (8 * s, 20 * s, ck.rgb("fff0b0"))], ck.rgb("ffe08a"), sides=8, tex=0.1)
    for i in range(4):
        a = math.tau * (i + 0.5) / 4
        p = at + Vector((math.cos(a) * 10.5 * s, math.sin(a) * 10.5 * s, 4 * s))
        k.rod(p, p + UPWARD * 22 * s, 1.5 * s, 1.5 * s, ck.DARK, None, 5)
    k.lathe(at + UPWARD * 25 * s, [(13 * s, 0, None), (12 * s, 3 * s, ck.DARK), (4 * s, 11 * s, ck.rgb("8a5a34")), (1, 16 * s, ck.DARK)], ck.rgb("8a5a34"), sides=8, tex=0.5)


def lantern_1(k):
    """A pile of stones, a tall crooked post and the lantern on its arm: one night's work for twenty hands."""
    earth(k, TILE * 0.30, YARD, 0.06)
    p = spot(0, 0)
    for i in range(11):
        a = i * 2.399
        r = 15 - (i // 6) * 6
        k.stone(p + Vector((math.cos(a) * r, math.sin(a) * r, 7 + (i // 6) * 10)), (20, 15, 13), i * 47, k.shade(ck.QUOIN, 0.07), jitter=0.12)
    top = p + UPWARD * 128
    k.rod(p, top, 5.2, 4.2, k.shade(ck.rgb("8f6b49"), 0.1))
    side = spot(17, 0) - p
    arm = top + side + UPWARD * 6
    k.rod(top - UPWARD * 6, arm, 3.2, 2.6, ck.rgb("8f6b49"))
    k.rod(top - UPWARD * 32, arm - side * 0.35 - UPWARD * 3, 2.4, 2.2, ck.rgb("7d5b3c"))
    k.rod(arm, arm - UPWARD * 8, 1.2, 1.2, ck.DARK, None, 5)
    lamp(k, arm - UPWARD * 58, 1.25)
    pennant(k, -9, 6, 74, CLOTHS[0])
    crates(k, [(13, 9, 0), (16, 6, 0)], 13)
    dress.bush(k, spot(-17, -5), 15, ck.rgb("8c9a55"), ck.rgb("d8a9b4"))


def lantern_2(k):
    """The post grown into a small tower of stone: a stair round it and a great light under a tiled cap."""
    earth(k, TILE * 0.42, YARD, 0.05)
    put(k, 0, 0)
    r = 25
    around = lambda rr, n=14: [(math.cos(math.tau * i / n) * rr, math.sin(math.tau * i / n) * rr) for i in range(n)]
    k.prism(around(r + 9), 0, 16, ck.STONE, None, 1.0, top=ck.QUOIN)
    k.prism(around(r), 16, 118, ck.rgb("d3b586"), None, 1.0, top=ck.QUOIN)
    k.prism(around(r + 7), 118, 126, ck.QUOIN, None, 0.9)
    for i in range(12):
        a = math.radians(-150 + i * 15)
        k.obox((math.cos(a) * (r + 6), math.sin(a) * (r + 6), 16 + i * 8), (15, 10, 5), math.degrees(a), ck.QUOIN, None, 0.8)
    for a in (-60, -30):
        w = math.radians(a)
        k.obox((math.cos(w) * r, math.sin(w) * r, 92), (4, 8, 17), a, ck.DARK, None, 0.1)
    for i in range(4):
        a = math.tau * (i + 0.5) / 4
        k.rod(Vector((math.cos(a) * 23, math.sin(a) * 23, 126)), Vector((math.cos(a) * 23, math.sin(a) * 23, 172)), 2.6, 2.4, ck.rgb("8f6b49"))
    lamp(k, Vector((0, 0, 126)), 1.35)
    k.lathe(Vector((0, 0, 170)), [(32, 0, None), (31, 4, ck.rgb("a8492f")), (15, 19, ck.rgb("b8573a")), (2, 32, ck.rgb("a8492f"))], ck.rgb("b8573a"), sides=10, tex=0.9)
    done(k)
    k.sandbags([spot(-17, 14), spot(0, 21), spot(15, 14)], 3)
    crates(k, [(23, 3, 0), (26, 0, 0), (24, 1, 1)], 14)
    flags(k, [(-20, 4)], 96)
    wp.oak(k, spot(-19, -10), 70, ck.rgb("8a9a55"))


def academy_1(k):
    """A school in the open: benches under an awning before a tiled house, a board, a stack of books."""
    earth(k, TILE * 0.56, YARD)
    tiled(k, 10, -11, 190, 116, 86, 46, 0.62)
    a, b, c, d = spot(-34, 0), spot(-14, 12), spot(-2, 5), spot(-22, -7)
    for p in (a, b, c, d):
        k.rod(p, p + UPWARD * 62, 2.8, 2.4)
    k.prism([(v.x, v.y) for v in (a, b, c, d)], 62, 66, ck.rgb("b9543a"), None, 0.9)
    for i in range(3):
        p, q = spot(-28 + i * 6, 0 + i * 3.4), spot(-18 + i * 6, -5 + i * 3.4)
        k.obox((p + q) / 2 + UPWARD * 11, (11, (p - q).length, 4), 45, k.shade(ck.rgb("a17c55"), 0.08), None, 0.7)
    p, q = spot(8, 17), spot(20, 11)
    for v in (p, q):
        k.rod(v, v + UPWARD * 44, 2.4, 2.2)
    k.obox((p + q) / 2 + UPWARD * 18, (4, (p - q).length, 28), math.degrees(math.atan2(q.y - p.y, q.x - p.x)) - 90, ck.rgb("39443a"), None, 0.3)
    for i in range(4):
        k.obox(spot(30, 7) + UPWARD * (3 + i * 5), (17, 13, 4.6), i * 21, (ck.rgb("a8492f"), ck.rgb("3f6d6a"), ck.rgb("c79a3a"), ck.rgb("7d5b3c"))[i], None, 0.4)
    wp.oak(k, spot(-38, -8), 100, ck.rgb("7d8f4c"))


def academy_2(k):
    """The house of learning: a domed reading room, two wings and arches round a court with a tree in it."""
    earth(k, TILE * 0.76, YARD)
    tiled(k, -22, -14, 200, 108, 92, 44, 0.58)
    tiled(k, 44, 4, 150, 104, 84, 42, 0.54)
    put(k, 18, -16)
    around = lambda rr, n=20: [(math.cos(math.tau * i / n) * rr, math.sin(math.tau * i / n) * rr) for i in range(n)]
    k.prism(around(50), 0, 92, ck.rgb("e3cda2"), None, 1.0, top=ck.QUOIN)
    k.prism(around(54), 92, 100, ck.QUOIN, None, 0.9)
    k.lathe(Vector((0, 0, 100)), [(47, 0, None), (46, 14, ck.rgb("4f8a86")), (37, 34, ck.rgb("5b9a94")), (20, 48, ck.rgb("4f8a86")), (4, 55, ck.rgb("5b9a94")), (2.4, 70, ck.rgb("d9b45a"))], ck.rgb("5b9a94"), sides=22, tex=0.6)
    for i in range(5):
        a = math.radians(-105 + i * 30)
        k.obox((math.cos(a) * 50, math.sin(a) * 50, 40), (5, 13, 40), math.degrees(a), ck.rgb("5a4632"), None, 0.2)
        k.obox((math.cos(a) * 50.5, math.sin(a) * 50.5, 62), (5, 17, 6), math.degrees(a), ck.QUOIN, None, 0.5)
    done(k)
    paving(k, 0, 16, 34, 18)
    wp.oak(k, spot(0, 15), 84, ck.rgb("8a9a55"))
    for x, y in ((-26, 14), (-14, 21), (14, 24), (26, 18)):
        p = spot(x, y)
        k.obox(p + UPWARD * 9, (12, 30, 5), 45, k.shade(ck.QUOIN, 0.05), None, 0.8)
    for i in range(4):
        k.obox(spot(-40, 8) + UPWARD * (3 + i * 5), (17, 13, 4.6), i * 21, (ck.rgb("a8492f"), ck.rgb("3f6d6a"), ck.rgb("c79a3a"), ck.rgb("7d5b3c"))[i], None, 0.4)
    flags(k, [(-50, 3), (34, 22)], 116)


def site(k):
    """Marked ground: the first courses of a wall, poles, planks, stones and lime."""
    earth(k, TILE * 0.50, ck.rgb("d3ae7e"), 0.08)
    ring(k, [(-26, 1), (0, 14), (26, 1), (0, -12), (-20, -2)], 2, 9, 14, 20)
    for x, y, h in ((-26, 1, 96), (0, 14, 84), (26, 1, 102), (0, -12, 108)):
        k.rod(spot(x, y), spot(x, y) + UPWARD * h, 3, 2.5, k.shade(ck.rgb("8f6b49"), 0.1))
    for (ax, ay), (bx, by) in (((-26, 1), (0, 14)), ((0, 14), (26, 1)), ((26, 1), (0, -12)), ((0, -12), (-26, 1))):
        a, b = spot(ax, ay), spot(bx, by)
        k.rod(a + UPWARD * 58, b + UPWARD * 58, 2.3, 2.3, k.shade(ck.rgb("8f6b49"), 0.1))
        d = (b - a).normalized()
        side = d.cross(UPWARD) * 10
        k.prism([(v.x, v.y) for v in (a + side, b + side, b - side * 0.3, a - side * 0.3)], 60, 64, k.shade(ck.rgb("a17c55"), 0.1), None, 0.8)
    for i in range(6):
        k.obox(spot(-34, 10) + UPWARD * (i // 3) * 7 + Vector((i % 3 * 8, 0, 0)), (7, 62, 7), 4, k.shade(ck.rgb("a17c55"), 0.1), None, 0.7)
    for i in range(7):
        k.stone(spot(32 + (i * 5) % 11, 12 - (i * 7) % 9) + UPWARD * (7 + (i // 4) * 11), (19, 15, 12), i * 37, k.shade(ck.QUOIN, 0.06), jitter=0.1)
    k.lathe(spot(8, 22), [(15, 0, None), (9, 7, LINEN), (1, 13, LINEN)], LINEN, sides=12, tex=0.8)


ALLIANCE = {
    "alliance_hq_2": alliance_hq_2, "alliance_hq_3": alliance_hq_3, "ally_site": site, "expedition": expedition,
    "ally_field_hospital_1": hospital_1, "ally_field_hospital_2": hospital_2, "ally_training_camp_1": training_1, "ally_training_camp_2": training_2,
    "ally_command_post_1": command_1, "ally_command_post_2": command_2, "ally_shared_store_1": store_1, "ally_shared_store_2": store_2,
    "ally_academy_1": academy_1, "ally_academy_2": academy_2, "ally_lantern_1": lantern_1, "ally_lantern_2": lantern_2,
    "ally_lookout_tower_1": lookout_1, "ally_lookout_tower_2": lookout_2,
}
