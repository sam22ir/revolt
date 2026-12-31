"""The river camp of Lanrei (id `vietnam`): its own land, not the first camp's. A wide bend of slow water holds the camp: the command post and
the lookout on the hill under the limestone towers, flooded rice coming down the slope, the fighters' yard above the north bank, and over the
bamboo bridge the hall, the store, the healer and the farm inside the bend, with paddies down to the edge.

camp_lands.py puts these in the place of camp_valley's and camp_houses' own. Points are painting px at a height, as everywhere in the camp."""

import contextlib
import math

from mathutils import Matrix, Vector

import camp_dress as dress
import camp_kit as ck
import camp_terrain as old
import land_kit as lk
import land_lanrei as props

UPWARD = Vector((0, 0, 1))
HILL, YARD, BANK, LAST = 250.0, -20.0, -60.0, -150.0

LEVELS = [
    (BANK, [(-400, 3100), (1900, 3100), (1900, 900), (-400, 900)], 0.34),
    (YARD, [(-200, 1372), (80, 1384), (300, 1372), (460, 1338), (640, 1322), (820, 1330), (1000, 1340), (1200, 1322), (1380, 1284), (1540, 1244), (1720, 1200), (1720, 700), (-200, 700)], 2.4),
    (HILL, [(-200, 640), (60, 640), (200, 655), (330, 640), (470, 612), (600, 592), (720, 604), (860, 616), (1010, 622), (1180, 632), (1330, 618), (1460, 600), (1720, 590), (1720, 60), (1300, 120), (900, 160), (500, 170), (-200, 90)], 0.34),
]
RIDGE = [(-300, 250, HILL), (-40, 236, HILL), (90, 150, HILL), (200, -60, HILL), (1300, -60, HILL), (1440, 130, HILL), (1560, 220, HILL), (1740, 250, HILL), (1740, -900, HILL), (-300, -900, HILL)]
RICE = [
    ([(-200, 690), (60, 692), (200, 704), (330, 690), (470, 662), (600, 642), (680, 652)], [(-200, 1190), (0, 1200), (180, 1204), (360, 1182), (520, 1134), (640, 1064), (700, 996)], 150.0, YARD, 7, False),
    ([(1080, 2560), (1190, 2420), (1330, 2368), (1500, 2348), (1720, 2330)], [(1200, 2860), (1300, 2880), (1450, 2890), (1720, 2890)], BANK, LAST, 4, True),
]
PATHS = [
    # From the command post down beside the rice to the yard.
    ("ramp", [(812, 588, HILL), (752, 648, 226), (728, 730, 170), (744, 812, 108), (768, 884, 56), (782, 952, 8), (800, 1020, YARD)], 24, 26),
]
STREAM = [([(1780, 1396, BANK), (1560, 1440, BANK), (1380, 1486, BANK), (1180, 1516, BANK), (980, 1520, BANK), (780, 1504, BANK), (580, 1504, BANK), (420, 1546, BANK), (300, 1640, BANK), (236, 1790, BANK), (256, 1960, BANK),
            (356, 2110, BANK), (520, 2236, BANK), (700, 2330, BANK), (846, 2440, BANK), (926, 2570, BANK), (960, 2700, BANK), (966, 2900, BANK)], 98, 26)]
POOLS, DRY = [], ()
# The path from the hill passes close by the barracks.
NARROW = True
FALLS = []
WORN = [(1080, 560, HILL, 250, 50), (870, 560, HILL, 120, 44), (240, 590, HILL, 130, 50), (960, 1130, YARD, 210, 90), (1360, 1120, YARD, 160, 60), (1180, 1250, YARD, 130, 50), (480, 1260, YARD, 210, 56),
        (860, 1990, BANK, 260, 80), (1330, 1820, BANK, 150, 60), (1230, 2280, BANK, 220, 60), (620, 2100, BANK, 130, 50), (560, 1780, BANK, 90, 90), (120, 1320, YARD, 80, 36)]
ROAD_LINE = [(1720, 1130, YARD), (1540, 1176, YARD), (1400, 1216, YARD), (1270, 1282, YARD), (1090, 1296, YARD), (920, 1236, YARD), (780, 1222, YARD), (690, 1272, YARD), (656, 1330, YARD)]
TRACKS = [([(812, 588, HILL), (900, 580, HILL), (1080, 570, HILL)], 24), ([(812, 588, HILL), (640, 566, HILL), (440, 590, HILL), (260, 604, HILL)], 18), ([(800, 1020, YARD), (800, 1120, YARD), (780, 1222, YARD)], 26),
          ([(690, 1272, YARD), (520, 1270, YARD), (340, 1290, YARD), (160, 1320, YARD)], 22), ([(590, 1590, BANK), (596, 1720, BANK), (600, 1860, BANK), (700, 1990, BANK), (860, 2030, BANK)], 26),
          ([(860, 2030, BANK), (1020, 2010, BANK), (1130, 1910, BANK), (1310, 1840, BANK), (1470, 1830, BANK)], 24), ([(860, 2030, BANK), (960, 2150, BANK), (1030, 2270, BANK), (1200, 2320, BANK)], 24),
          ([(700, 1990, BANK), (640, 2110, BANK)], 20), ([(598, 1790, BANK), (470, 1796, BANK)], 20)]
PLACES = {
    "hq": ((1080, 524), HILL, -10), "barracks": ((968, 1092), YARD, 5), "armory": ((1368, 1086), YARD, 3), "hero_hall": ((908, 1950), BANK, 0), "treasury": ((1336, 1796), BANK, 0),
    "farm": ((1236, 2256), BANK, 3), "watchtower": ((240, 566), HILL, 0), "infirmary": ((590, 2094), BANK, 4), "academy": ((600, 556), HILL, 2),
}
SUPPLIES = {"sacks": ((690, 1180), YARD, 4), "crates": ((1450, 1130), YARD, -6), "strongbox": ((900, 560), HILL, 8)}
STILTS = {"hero_hall": 26.0, "infirmary": 24.0, "academy": 22.0}
WIDE = 74


# Boats at their moorings: where on the water (px), turn, scale and the colour of the mat.
BOATS = [{"kind": "sampan", "at": (206, 1690), "turn": 96, "scale": 1.6, "cover": "b98f4f"}, {"kind": "sampan", "at": (1240, 1520), "turn": 38, "scale": 1.7, "cover": "c9a15a"}]
# The pier is kept free for the boat that comes and goes (camp_scenery.py). Four boats were painted here once: that many dice are thrown.
BOATS_ONCE = ("c9a15a", "b98f4f", "c9a15a", "b98f4f")
BOAT_Z = -78.0


@contextlib.contextmanager
def left_out(k):
    """What is modelled inside is thrown away, but its dice stay thrown, so everything after it stays as it was."""
    sizes = {name: len(getattr(k, name)) for name in ("verts", "faces", "cols", "inks", "texs")}
    yield
    for name, n in sizes.items():
        del getattr(k, name)[n:]
    for name in ("smooth", "no_shadow"):
        setattr(k, name, {f for f in getattr(k, name) if f < sizes["faces"]})


@contextlib.contextmanager
def put(k, at, turn=0.0, s=1.0):
    keep = k.frame
    k.frame = keep @ Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(s, 4)
    yield k
    k.frame = keep


def cane_bridge(k, a, b, width=40.0, arch=30.0, water=-90.0):
    """A bridge of bamboo: crossed legs standing in the river, poles for a deck, a rail on one side."""
    side = (b - a).normalized().cross(UPWARD).normalized() * width / 2
    run = (b - a).length

    def deck(t):
        return a.lerp(b, t) + UPWARD * (arch * 4 * t * (1 - t) + 4)
    n = int(run / 7)
    for i in range(n + 1):
        p = deck(i / n)
        w = side * k.rng.uniform(1.0, 1.16)
        k.rod(p - w, p + w, 3.4, 3.2, k.shade(lk.BAMBOO_DRY, 0.12), 0.6 + 0.0007 * (i % 5), 6, 0.6)
    for s in (-0.8, 0.8):
        for i in range(10):
            k.rod(deck(i / 10) + side * s - UPWARD * 6, deck((i + 1) / 10) + side * s - UPWARD * 6, 4, 4, lk.POST, None, 7)
    legs = max(3, int(run / 52))
    for i in range(legs + 1):
        p = deck(i / legs)
        foot = Vector((p.x, p.y, water))
        for s in (-1, 1):
            k.rod(foot + side * s * 1.5, p - side * s * 1.05 + UPWARD * 36, 3.6, 3.0, k.shade(lk.BAMBOO_DRY, 0.08), None, 7)
            if i < legs:
                q = deck((i + 1) / legs)
                for h in (30, 16):
                    k.rod(p + side * s * 1.05 + UPWARD * h, q + side * s * 1.05 + UPWARD * h, 2.2, 2.2, lk.BAMBOO_DRY, None, 6)


def pier(k, a, b, width=44.0, water=-96.0):
    side = (b - a).normalized().cross(UPWARD).normalized() * width / 2
    n = int((b - a).length / 9)
    for i in range(n + 1):
        p = a.lerp(b, i / n) + UPWARD * 8
        w = side * k.rng.uniform(1.0, 1.12)
        k.rod(p - w, p + w, 4.4, 4.2, k.shade(lk.PLANK, 0.12), 0.6 + 0.0007 * (i % 4), 6, 0.7)
    for i in range(5):
        p = a.lerp(b, i / 4)
        for s in (-1, 1):
            k.rod(Vector((p.x, p.y, water)) + side * s, p + side * s + UPWARD * (34 if i % 2 == 0 else 14), 4.2, 3.8, lk.POST, None, 8)


def jar(k, at, s=1.0, col=ck.rgb("8c5a3c")):
    k.lathe(at, [(7 * s, 0, None), (13 * s, 9 * s, col), (14 * s, 18 * s, col), (9 * s, 28 * s, col), (10 * s, 31 * s, tuple(c * 1.2 for c in col)), (7 * s, 31 * s, ck.DARK)], col, sides=14, tex=0.5)


def tunnel(k, at):
    """A mound in the trees with a low timbered mouth: the way down into the tunnels."""
    out = Vector((ck.S45, -ck.S45, 0))
    along = Vector((ck.S45, ck.S45, 0))
    for x, y, s in ((-58, 26, 74), (0, 44, 92), (58, 26, 76), (-26, 60, 84), (34, 62, 80)):
        k.stone(at + along * x - out * (y + 34) + UPWARD * s * 0.18, (s * 1.3, s * 1.2, s * 1.05), k.rng.uniform(0, 90), k.shade(ck.rgb("6d8a45"), 0.05), jitter=0.12, round_=0.9, tex=0.95)
    a, b = at - along * 30, at + along * 30
    k.mesh([a + out * 6, b + out * 6, b + out * 6 + UPWARD * 54, a + out * 6 + UPWARD * 54], [[0, 1, 2, 3]], ck.rgb("1f1814"), None, 0.1)
    for p in (a, b):
        k.rod(p + out * 10, p + out * 10 + UPWARD * 60, 5.4, 5.0, lk.POST, None, 8)
    k.rod(a + out * 10 + UPWARD * 58 - along * 12, b + out * 10 + UPWARD * 58 + along * 12, 6, 6, lk.POST, None, 8)
    for i in range(9):
        lk.broad(k, a.lerp(b, i / 8) + out * 8 + UPWARD * 66, 44, 12, 9, k.rng.uniform(-1.6, 0.2), k.shade(lk.LEAF, 0.12), 1.7)
    dress.lantern(k, at + along * 56 + out * 26, 48)


def rows(k, land):
    """The rice itself: seedlings in lines on some fields, tall rice on others, and mirrors left between."""
    import numpy as np
    ii, jj = np.where((land.rice_kind >= 2) & (land.rice_part > 14))
    rng = np.random.default_rng(8)
    part = land.rice_far[ii, jj] / 17
    near = np.abs(part - np.floor(part) - 0.5) < 0.09
    step = (jj % 5) == 0
    ii, jj = ii[near & step], jj[near & step]
    keep = rng.random(len(ii)) < 0.7
    for i, j in zip(ii[keep], jj[keep]):
        kind = land.rice_kind[i, j]
        p = lk_world(land, i, j)
        tall = kind >= 3
        h, r = (17, 3.4) if tall else (10, 2.2)
        col = k.shade(ck.rgb("a5cf52") if tall else ck.rgb("c3e272"), 0.08)
        for m in range(4 if tall else 3):
            a = float(rng.uniform(0, 6.3))
            k.rod(p, p + Vector((math.cos(a) * 4, math.sin(a) * 4, h * float(rng.uniform(0.8, 1.15)))), r, 0.6, col, ck.THIN, 4, 0.2)


def lk_world(land, i, j):
    import camp_valley as cv
    return cv.world(land.u[j], land.b[i], float(land.z[i, j]))


def towers(k, land):
    """The limestone towers behind the camp, jungle on their heads."""
    lime = ck.rgb("d6d5c4")
    for x, y, wide, high in ((60, 330, 170, 300), (205, 300, 110, 150), (400, 330, 210, 300), (540, 290, 120, 160), (740, 300, 170, 250), (960, 215, 150, 170), (1330, 262, 190, 240), (1500, 330, 170, 350)):
        at = land.at(x, y, HILL) - UPWARD * 40
        first = len(k.verts)
        for z, r in ((0.0, 1.0), (0.26, 0.93), (0.5, 0.84), (0.72, 0.68)):
            off = Vector((k.rng.uniform(-1, 1), k.rng.uniform(-1, 1), 0)) * wide * 0.07
            k.rock(at + off + UPWARD * high * z, (wide * r, wide * 0.9 * r, high * 0.6), k.shade(lime, 0.04), 0.95, 14)
        top = at + UPWARD * (max(v.z for v in k.verts[first:]) - at.z - wide * 0.12)
        dress.leaves(k, top, wide * 0.44, k.shade(lk.DEEP_LEAF, 0.08), 11, 0.7)
        for _ in range(7):
            a = k.rng.uniform(-1.9, 0.5)
            dress.leaves(k, at + Vector((math.cos(a) * wide * 0.46, math.sin(a) * wide * 0.44, high * k.rng.uniform(0.2, 0.85))), wide * k.rng.uniform(0.10, 0.17), k.shade(lk.LEAF, 0.12), 6, 0.8)


def dressing(land, k):
    at = land.at

    def line(points, z):
        return [at(x, y, z) for x, y in points]
    towers(k, land)
    rows(k, land)
    # ---- The river.
    cane_bridge(k, at(650, 1424, BANK) + UPWARD * 4, at(590, 1592, BANK) + UPWARD * 2, 44, 34)
    a = at(476, 1800, BANK)
    b = k.ground(306, 1764, a.z)
    pier(k, a, b)
    # The boats move, so the game draws them (camp_scenery.py); the same dice are thrown for them here, or every tree after them would change.
    with left_out(k):
        for cover in BOATS_ONCE:
            props.sampan(k, ck.rgb(cover))
    for x, y in ((452, 1770), (486, 1836)):
        k.barrel(at(x, y, BANK), 11, 26)
    jar(k, at(516, 1796, BANK))
    net = [at(x, y, BANK) + UPWARD * 74 for x, y in ((440, 1692), (540, 1664), (520, 1640), (420, 1668))]
    dress.net(k, net, ck.rgb("a99a6a"), 6)
    # ---- The command post.
    k.dry_wall(line([(930, 610), (1060, 622), (1190, 624), (1330, 608), (1450, 590)], HILL), courses=3, height=11)
    foot = at(831, 538, HILL)
    for ring, r in ((0, 26), (1, 19)):
        for i in range(9 - ring * 2):
            t = math.tau * i / (9 - ring * 2)
            k.stone(foot + Vector((math.cos(t) * r * 0.7, math.sin(t) * r * 0.7, 7 + ring * 11)), (20, 16, 13), math.degrees(t), k.shade(ck.QUOIN, 0.1), jitter=0.14)
    k.rod(foot, Vector((foot.x, foot.y, HILL + 420)), 5.0, 2.8, lk.BAMBOO_DRY, None, 10)
    for x, y in ((740, 500), (920, 470), (810, 600)):
        g = at(x, y, HILL)
        k.rod(g, foot + UPWARD * 250, 0.8, 0.8, ck.DARK, ck.THIN, sides=5)
    for _ in range(40):
        u, v = k.rng.uniform(-1, 1), k.rng.uniform(-1, 1)
        s = k.rng.uniform(14, 24)
        k.stone(at(1085 + 140 * u, 566 + 22 * v - 22 * u, HILL) + UPWARD * 0.4, (s, s * 0.8, 3), k.rng.uniform(0, 90), k.shade(ck.QUOIN, 0.08), jitter=0.2, round_=0.6, tex=0.4)
    for x, y in ((960, 596), (1230, 596), (668, 577), (340, 580)):
        dress.lantern(k, at(x, y, HILL))
    old.table(k, at(1350, 500, HILL), (60, 30, 27), 20)
    k.crate(at(1310, 548, HILL), (32, 26, 24), 12)
    k.crate(at(1400, 470, HILL), (40, 28, 24), 50)
    jar(k, at(1420, 540, HILL))
    jar(k, at(1450, 526, HILL), 0.8, ck.rgb("6f6a4a"))
    fence(k, line([(60, 616), (150, 628), (250, 632), (350, 614), (440, 594)], HILL))
    for x, y, h in ((830, 360, 150), (890, 330, 170), (1330, 330, 170), (1440, 400, 200), (1530, 450, 200), (560, 380, 150), (480, 390, 140), (640, 350, 170), (40, 450, 170), (-20, 530, 220), (130, 390, 130), (310, 370, 140)):
        dress.cedar(k, at(x, y, HILL), h)
    for x, y, h in ((470, 470, 130), (548, 446, 120), (1500, 530, 130), (380, 460, 130)):
        dress.olive(k, at(x, y, HILL), h)
    for x, y, r in ((700, 440, 24), (640, 480, 22), (720, 560, 18), (1480, 575, 22), (424, 556, 18)):
        dress.bush(k, at(x, y, HILL), r, None, 1 if x > 650 else None)
    # ---- The fighters' yard.
    old.rack(k, at(700, 1140, YARD), at(760, 1110, YARD) - at(700, 1140, YARD))
    for x, y in ((420, 1232), (476, 1222), (532, 1208)):
        dress.dummy(k, at(x, y, YARD))
    tunnel(k, at(170, 1300, YARD))
    k.sandbags(line([(1240, 1312), (1340, 1288), (1430, 1262)], YARD), 2)
    k.sandbags(line([(700, 1318), (790, 1322), (880, 1328)], YARD), 2)
    k.crate(at(1500, 1090, YARD), (40, 30, 28), 40)
    k.barrel(at(1530, 1070, YARD))
    for x, y in ((720, 1080), (1120, 1130), (330, 1240), (1470, 1170), (600, 1300)):
        dress.lantern(k, at(x, y, YARD))
    for x, y, h in ((20, 1240, 210), (-40, 1330, 200), (30, 1420, 120), (1590, 1000, 220), (1168, 940, 170), (1098, 940, 150), (1510, 940, 230)):
        dress.cedar(k, at(x, y, YARD), h)
    for x, y, r in ((214, 1216, 20), (260, 1360, 24), (414, 1312, 20), (980, 1330, 20), (1090, 1336, 22), (1500, 1236, 22), (680, 1030, 20)):
        dress.bush(k, at(x, y, YARD), r, None, 1 if x > 900 else None)
    # ---- Inside the bend.
    for x, y in ((560, 1650), (640, 1880), (1080, 1980), (1480, 1800), (1060, 2290), (760, 2110)):
        dress.lantern(k, at(x, y, BANK))
    for x, y, h in ((1160, 1660, 190), (1100, 1690, 150), (1450, 1606, 200), (1520, 1580, 220), (1010, 1620, 150), (1560, 1980, 200), (1500, 2060, 170)):
        dress.cedar(k, at(x, y, BANK), h)
    for x, y, h in ((1180, 1712, 110), (1500, 1880, 120), (848, 2176, 110), (780, 2210, 120), (1560, 2180, 130)):
        dress.olive(k, at(x, y, BANK), h)
    with left_out(k):
        # The buffalo is alive now (visuals/figures/buffalo).
        lk.ox(k, Vector((0, 0, 0)), 0, ck.rgb("5b5652"), s=2.6)
    for x, y in ((1036, 2050), (1062, 2060), (1046, 2074)):
        jar(k, at(x, y, BANK), 0.9)
    dress.stack(k, at(1440, 2130, BANK), 30, 48)
    dress.stack(k, at(1500, 2160, BANK), 24, 40)
    dress.well(k, at(940, 2142, BANK))
    fence(k, line([(1040, 2360), (1130, 2340), (1230, 2340), (1350, 2322), (1470, 2306), (1580, 2296)], BANK), 26)
    for x, y, r in ((500, 1900, 24), (480, 1980, 22), (700, 2180, 24), (880, 2290, 24), (1000, 2420, 24), (520, 1620, 20), (740, 1600, 22), (1200, 1610, 22), (560, 2150, 20)):
        dress.bush(k, at(x, y, BANK), r, None, 1 if x < 800 else None)
    # ---- The forest over the river.
    for x, y, h in ((40, 1560, 220), (110, 1500, 180), (-10, 1700, 250), (50, 1850, 230), (20, 2010, 260), (110, 2080, 220), (60, 2230, 270), (200, 2240, 240), (330, 2350, 270), (120, 2400, 290), (260, 2500, 280),
                    (460, 2440, 250), (40, 2580, 290), (400, 2620, 280), (560, 2540, 250), (200, 2680, 280), (680, 2600, 240), (540, 2720, 260), (760, 2700, 230), (330, 2760, 270)):
        dress.cedar(k, at(x, y, BANK), h)
    for x, y, r in ((118, 1984, 24), (200, 2110, 26), (320, 2230, 26), (480, 2330, 26), (640, 2420, 26), (760, 2520, 26), (820, 2620, 26), (120, 1620, 24), (100, 1760, 26), (840, 2730, 26)):
        dress.bush(k, at(x, y, BANK), r, None, 1 if y % 3 == 0 else None)
    reeds(land, k)
    dress.grow(land, k)


def fence(k, pts, h=40.0):
    for a, b in zip(pts, pts[1:]):
        n = max(2, int((b - a).length / 9))
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            t = h * k.rng.uniform(0.86, 1.1)
            k.rod(p, p + UPWARD * t, 3.2, 1.2, k.shade(lk.BAMBOO_DRY, 0.10), 0.6 + 0.0007 * (i % 5), 6, 0.6)
        for z in (0.32, 0.66):
            k.rod(a + UPWARD * h * z, b + UPWARD * h * z, 2.4, 2.4, lk.POST, None, 6, 0.5)


def reeds(land, k):
    """Reeds and lotus along the slow water."""
    import numpy as np
    rng = np.random.default_rng(21)
    ii, jj = np.where((land.water > -14) & (land.water < 3))
    for q in rng.choice(len(ii), min(len(ii), 420), replace=False):
        p = lk_world(land, ii[q], jj[q])
        p.z = max(p.z, -80)
        for m in range(4):
            a = float(rng.uniform(0, 6.3))
            k.rod(p, p + Vector((math.cos(a) * 6, math.sin(a) * 6, float(rng.uniform(16, 34)))), 1.7, 0.5, k.shade(ck.rgb("8fa851"), 0.12), ck.THIN, 4, 0.2)
    ii, jj = np.where((land.water > -52) & (land.water < -20))
    for q in rng.choice(len(ii), min(len(ii), 120), replace=False):
        p = lk_world(land, ii[q], jj[q])
        p.z = -77.5
        r = float(rng.uniform(6, 12))
        k.lathe(p, [(r, 0, None), (r * 0.9, 1.6, ck.rgb("7fa65a")), (0.1, 1.0, ck.rgb("93b768"))], ck.rgb("7fa65a"), sides=10, tex=0.2)
        if q % 4 == 0:
            k.stone(p + UPWARD * 5, (6, 6, 7), 0, ck.rgb("e8a0a8"), jitter=0.1, round_=1.0, tex=0.1)
