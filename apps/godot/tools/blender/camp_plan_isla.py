"""The cove camp of Cimarela (id `island`): its own land, not the first camp's. The command post stands high on a green hill and looks out to
sea; cane and the old mill beside the farm on its shoulder; the town's street under them; and below it the hall among the palms, a beach of
pale sand with its boats, and the lookout on a rocky cape.

camp_lands.py puts these in the place of camp_valley's and camp_houses' own. Points are painting px at a height, as everywhere in the camp."""

import math
import random

from mathutils import Vector
import numpy as np

import camp_dress as dress
import camp_kit as ck
import camp_terrain as old
import land_isla as props
import land_kit as lk
from camp_plan_lanrei import jar, left_out, lk_world, pier, put

UPWARD = Vector((0, 0, 1))
HILL, FIELD, TOWN, GROVE, CAPE, WATER = 300.0, 120.0, 0.0, -70.0, 40.0, -130.0
WHITE = ck.rgb("efe4cb")

LEVELS = [
    (GROVE, [(-400, 1700), (-200, 1850), (0, 1960), (200, 2070), (420, 2150), (700, 2190), (900, 2160), (1030, 2070), (1090, 1940), (1100, 1800), (1110, 1700), (1150, 1600), (1500, 1500), (1900, 1480), (1900, 900), (-400, 900)], 3.5),
    (CAPE, [(1190, 1600), (1206, 1672), (1270, 1730), (1370, 1768), (1480, 1772), (1720, 1750), (1720, 1470), (1300, 1470)], 0.34),
    (TOWN, [(-200, 1452), (80, 1470), (300, 1462), (500, 1446), (700, 1432), (900, 1436), (1100, 1448), (1270, 1430), (1400, 1398), (1560, 1368), (1720, 1350), (1720, 600), (-200, 600)], 0.34),
    (FIELD, [(860, 930), (930, 980), (1060, 1006), (1200, 1012), (1340, 996), (1460, 966), (1720, 930), (1720, 380), (1200, 340), (860, 380)], 0.34),
    (HILL, [(-200, 590), (40, 606), (180, 626), (330, 642), (480, 642), (620, 622), (730, 576), (790, 500), (800, 410), (760, 310), (640, 220), (420, 180), (-200, 190)], 1.05),
]
RIDGE = [(-300, -700, HILL), (1700, -700, HILL), (1700, -1100, HILL), (-300, -1100, HILL)]
PATHS = [
    # The white road winds down the hill from the command post to the street.
    ("ramp", [(470, 588, HILL), (600, 584, HILL), (716, 610, 278), (772, 680, 226), (752, 770, 170), (676, 846, 118), (606, 920, 70), (584, 1000, 26), (596, 1080, TOWN)], 24, 40),
    # From the street up to the cane.
    ("ramp", [(800, 1180, TOWN), (840, 1110, 20), (872, 1040, 52), (890, 960, 92), (920, 890, FIELD)], 24, 26),
    # Steps from the street to the palms.
    ("ramp", [(806, 1390, TOWN), (806, 1440, -14), (806, 1494, -44), (806, 1552, GROVE)], 26, 22),
    # Along the neck to the cape.
    ("ramp", [(1070, 1680, GROVE), (1140, 1650, -44), (1210, 1620, -4), (1290, 1610, CAPE)], 24, 26),
]
STREAM, POOLS, FALLS, DRY = [], [], [], ()
SEA, SAND_BELOW, LUSH = (WATER, 3.5), -84.0, 0.30
WIDE, SURF = 300, True
WORN = [(470, 560, HILL, 230, 46), (300, 560, HILL, 120, 40), (330, 1280, TOWN, 190, 60), (1130, 1310, TOWN, 170, 50), (700, 1250, TOWN, 150, 60), (1290, 910, FIELD, 210, 50), (520, 1990, GROVE, 250, 60),
        (960, 1730, GROVE, 130, 50), (960, 2030, GROVE, 120, 40), (1400, 1700, CAPE, 120, 40), (1010, 590, FIELD, 90, 40)]
ROAD_LINE = [(1720, 1256, TOWN), (1536, 1270, TOWN), (1400, 1306, TOWN), (1260, 1356, TOWN), (1080, 1376, TOWN), (860, 1356, TOWN), (640, 1336, TOWN), (440, 1346, TOWN), (280, 1366, TOWN), (80, 1372, TOWN), (-200, 1366, TOWN)]
TRACKS = [([(596, 1080, TOWN), (600, 1200, TOWN), (640, 1336, TOWN)], 26), ([(800, 1180, TOWN), (806, 1280, TOWN), (806, 1390, TOWN)], 26), ([(920, 890, FIELD), (1060, 930, FIELD), (1280, 930, FIELD), (1450, 880, FIELD)], 24),
          ([(920, 890, FIELD), (900, 760, FIELD), (930, 640, FIELD), (1010, 600, FIELD)], 20), ([(806, 1552, GROVE), (806, 1700, GROVE), (800, 1860, GROVE), (690, 2010, GROVE), (540, 2030, GROVE)], 26),
          ([(806, 1700, GROVE), (930, 1740, GROVE), (1070, 1680, GROVE)], 22), ([(800, 1860, GROVE), (850, 2040, GROVE), (960, 2060, GROVE)], 20), ([(1290, 1610, CAPE), (1330, 1690, CAPE), (1420, 1720, CAPE)], 20)]
PLACES = {
    "hq": ((470, 504), HILL, -10), "barracks": ((330, 1250), TOWN, 5), "armory": ((1130, 1292), TOWN, 3), "hero_hall": ((474, 1950), GROVE, 0), "treasury": ((966, 1706), GROVE, 0),
    "farm": ((1290, 880), FIELD, 3), "watchtower": ((1410, 1690), CAPE, 0), "infirmary": ((960, 2006), GROVE, 4), "academy": ((710, 1226), TOWN, 2),
}
SUPPLIES = {"sacks": ((470, 1230), TOWN, 4), "crates": ((1290, 1290), TOWN, -6), "strongbox": ((640, 540), HILL, 8)}


def wall(k, pts, h=26.0):
    """A low whitewashed wall with a rounded top."""
    for a, b in zip(pts, pts[1:]):
        side = (b - a).normalized().cross(UPWARD).normalized() * 7
        p = [a - side, b - side, b + side, a + side]
        q = [v + UPWARD * h for v in p]
        low = [v - UPWARD * 14 for v in p]
        k.mesh(low + q, [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]], k.shade(WHITE, 0.03), None, 0.7)
        k.rod(a + UPWARD * h, b + UPWARD * h, 7.6, 7.6, k.shade(ck.rgb("e2d3b4"), 0.03), None, 8, 0.6)


# Boats at anchor off the beach: where on the water (px), turn, scale, and the colours of hull and sail.
BOATS = [{"kind": "sail", "at": (560, 2500), "turn": 34, "scale": 1.6, "hull": "4f97a8", "cloth": "f3ead6"}, {"kind": "sail", "at": (1080, 2430), "turn": 60, "scale": 1.6, "hull": "dd7f66", "cloth": "efe0c0"},
         {"kind": "sail", "at": (190, 2420), "turn": 22, "scale": 1.6, "hull": "83b99a", "cloth": "f3ead6"}, {"kind": "rowboat", "at": (960, 2520), "turn": 70, "scale": 1.4, "hull": "dd7f66"}]
BOAT_Z = WATER - 6
# On the level: the hill's slope reaches as far as x 1048 round a tower this wide.
MILL = (1068, 592, FIELD)


def mill(k, at):
    """The old sugar windmill: a round white tower and a cap of boards. Its sails turn, so the game draws them (camp_scenery.py)."""
    k.lathe(at, [(54, -8, None), (54, 6, WHITE), (50, 60, WHITE), (43, 130, WHITE), (39, 176, WHITE), (42, 178, ck.QUOIN), (42, 188, ck.QUOIN)], WHITE, sides=26, tex=0.9)
    k.lathe(at, [(55.5, -8, None), (54.6, 22, ck.rgb("4f97a8"))], ck.rgb("4f97a8"), sides=26, tex=0.5)
    k.lathe(at + UPWARD * 186, [(47, 0, None), (40, 22, ck.rgb("8a5a3e")), (24, 46, ck.rgb("8a5a3e")), (4, 60, ck.rgb("7a4d35")), (0.1, 62, ck.rgb("7a4d35"))], ck.rgb("8a5a3e"), sides=22, tex=0.9)
    out = Vector((ck.S45, -ck.S45, 0)) * 1.0
    face = Vector((0.25, -0.97, 0))
    # A stone foot all round, and slabs before the door; dice of their own, so nothing planted after them changes.
    keep, k.rng = k.rng, random.Random(12)
    for i in range(20):
        a = math.tau * i / 20
        k.stone(at + Vector((math.cos(a) * 59, math.sin(a) * 59, 5)), (20, 15, 13), math.degrees(a) + 90, k.shade(ck.QUOIN, 0.08), jitter=0.12)
    for i in range(9):
        k.stone(at + Vector((k.rng.uniform(-6, 40), -72 - i * 7, 0.6)), (24, 18, 3.4), k.rng.uniform(0, 90), k.shade(ck.QUOIN, 0.08), jitter=0.2, round_=0.6, tex=0.4)
    k.rng = keep
    # Door and a small window on the side that is seen.
    d = at + face * 53
    side = face.cross(UPWARD)
    k.mesh([d - side * 14, d + side * 14, d + side * 14 + UPWARD * 52, d - side * 14 + UPWARD * 52], [[0, 1, 2, 3], [3, 2, 1, 0]], ck.rgb("4a3527"), None, 0.4)
    w = at + face * 45 + UPWARD * 104
    k.mesh([w - side * 9, w + side * 9, w + side * 9 + UPWARD * 22, w - side * 9 + UPWARD * 22], [[0, 1, 2, 3], [3, 2, 1, 0]], ck.DARK, None, 0.1)
    hub = mill_hub(at)
    k.rod(at + UPWARD * 206, hub + out * 8, 6, 5, ck.WOOD, None, 9)
    with left_out(k):
        sails(k, hub)


def mill_hub(at):
    """What the sails turn about."""
    return at + Vector((ck.S45, -ck.S45, 0)) * 56 + UPWARD * 206


def sails(k, hub):
    """The mill's four sails with their last rags of cloth, in the upright plane that faces the viewer."""
    out = Vector((ck.S45, -ck.S45, 0))
    along = Vector((ck.S45, ck.S45, 0))
    for i in range(4):
        a = math.radians(22 + 90 * i)
        u = along * math.cos(a) + UPWARD * math.sin(a)
        v = along * -math.sin(a) + UPWARD * math.cos(a)
        tip = hub + u * 142
        k.rod(hub, tip, 3.6, 2.2, ck.WOOD, None, 7)
        for j in range(2, 10):
            p = hub + u * (14 + j * 13.5)
            k.rod(p, p + v * 30, 1.5, 1.4, ck.WOOD, None, 5)
        k.rod(hub + u * 41 + v * 30, tip + v * 30, 1.6, 1.4, ck.WOOD, None, 5)
        if i != 2:
            far = (0.96, 0.7, 0.5, 0.86)[i]
            p = [hub + u * 44 + v * 2, hub + u * 142 * far + v * 2, hub + u * 142 * (far - 0.08) + v * 28, hub + u * 46 + v * 28]
            p = [q + out * 2 for q in p]
            k.mesh(p, [[0, 1, 2, 3], [3, 2, 1, 0]], k.shade(ck.rgb("efe6cf"), 0.04), None, 0.5)


def cane(k, land, corners, z, rows=10, n=14, tall=52.0):
    """Sugar cane in rows between four px corners (left, front, right, back)."""
    a, b, c, d = [land.at(x, y, z) for x, y in corners]
    for r in range(rows):
        u = (r + 0.5) / rows
        for i in range(n):
            v = (i + 0.5) / n
            p = a.lerp(b, u).lerp(d.lerp(c, u), v) + Vector((k.rng.uniform(-4, 4), k.rng.uniform(-4, 4), 0))
            h = tall * k.rng.uniform(0.85, 1.15)
            for m in range(2):
                q = p + Vector((k.rng.uniform(-6, 6), k.rng.uniform(-6, 6), 0))
                k.rod(q, q + Vector((k.rng.uniform(-3, 3), k.rng.uniform(-3, 3), h * 0.72)), 2.2, 1.8, k.shade(ck.rgb("b5b45c"), 0.10), 0.55 + 0.0007 * (r % 4), 5, 0.4)
            ink = k.ink()
            for m in range(5):
                lk.broad(k, p + UPWARD * h * 0.6, h * 0.62, 6.5, h * 0.5, math.tau * m / 5 + k.rng.uniform(-0.4, 0.4), ck.rgb(("a4c84e", "8db843", "bdd661")[m % 3]), 1.4, ink)


def rowboat(k, hull, turned=False):
    ink = k.ink()
    n = 15
    rows = []
    for z, wide in ((0, 0.4), (9, 0.9), (18, 1.0)):
        rows.append([Vector((t * 46 * s, s * 17 * wide * (1 - abs(t) ** 2.6), z + 8 * abs(t) ** 3 * (z > 5))) for s in (1, -1) for t in (i / (n - 1) * 2 - 1 for i in range(n))])
    if turned:
        rows = [[Vector((p.x, p.y, 26 - p.z)) for p in r] for r in rows]
    pts, m = [p for r in rows for p in r], 2 * n
    for r in range(2):
        faces = [[r * m + i, r * m + (i + 1) % m, (r + 1) * m + (i + 1) % m, (r + 1) * m + i] for i in range(m)]
        k.mesh(pts, faces + [f[::-1] for f in faces], hull if r == 0 else WHITE, ink, 0.6)
    if turned:
        k.mesh(rows[0], [list(range(m)), list(range(m))[::-1]], hull, ink, 0.6)
    else:
        k.mesh([p - UPWARD * 7 for p in rows[2]], [list(range(m)), list(range(m))[::-1]], ck.rgb("8c6844"), None, 0.8)
        for x in (-18, 4, 24):
            k.box(x - 4, x + 4, -15, 15, 14, 17, ck.rgb("b08a5c"), None, 0.6)
        k.rod((-30, 20, 19), (34, -16, 22), 1.8, 1.8, ck.rgb("c9a66e"), None, 6)


def drying(k, a, b, h=62.0):
    """A fishing net hung out on poles."""
    n = 4
    tops = []
    for i in range(n + 1):
        p = a.lerp(b, i / n)
        k.rod(p - UPWARD * 4, p + UPWARD * h, 2.6, 2.2, lk.POST, None, 7)
        tops.append(p + UPWARD * (h - 4))
    for p, q in zip(tops, tops[1:]):
        for r in range(7):
            f = r / 6
            for s in range(6):
                u, v = p.lerp(q, s / 6), p.lerp(q, (s + 1) / 6)
                su, sv = (12 * 4 * t * (1 - t) for t in (s / 6, (s + 1) / 6))
                k.rod(u - UPWARD * (su + f * 40), v - UPWARD * (sv + f * 40), 0.6, 0.6, ck.rgb("6f8f8c"), ck.THIN, 4, 0.2)
                if r < 6:
                    k.rod(u - UPWARD * (su + f * 40), v - UPWARD * (sv + (f + 1 / 6) * 40), 0.6, 0.6, ck.rgb("6f8f8c"), ck.THIN, 4, 0.2)


def palm(k, at, h, lean=None):
    lk.royal(k, at, h, 13, ck.rgb("8fb548"), ck.rgb("b79f7e"), k.rng.uniform(-0.34, 0.34) if lean is None else lean)


def dressing(land, k):
    at = land.at

    def line(points, z):
        return [at(x, y, z) for x, y in points]
    # ---- The command post on its hill.
    wall(k, line([(180, 614), (300, 632), (420, 640), (520, 636)], HILL))
    foot = at(221, 518, HILL)
    for ring, r in ((0, 26), (1, 19)):
        k.lathe(foot + UPWARD * ring * 11, [(r, 0, None), (r, 11, WHITE), (0.1, 11.5, WHITE)], WHITE, sides=18, tex=0.7)
    k.rod(foot, Vector((foot.x, foot.y, HILL + 420)), 5.0, 2.6, ck.rgb("e8dcc2"), None, 10)
    k.stone(Vector((foot.x, foot.y, HILL + 423)), (9, 9, 9), 0, ck.rgb("d0a85a"), jitter=0.02, round_=1.1, tex=0.1)
    for x, y in ((130, 480), (310, 450), (200, 580)):
        k.rod(at(x, y, HILL), foot + UPWARD * 250, 0.8, 0.8, ck.DARK, ck.THIN, sides=5)
    for _ in range(46):
        u, v = k.rng.uniform(-1, 1), k.rng.uniform(-1, 1)
        s = k.rng.uniform(14, 24)
        k.stone(at(475 + 140 * u, 554 + 22 * v - 16 * u, HILL) + UPWARD * 0.4, (s, s * 0.8, 3), k.rng.uniform(0, 90), k.shade(WHITE, 0.06), jitter=0.2, round_=0.6, tex=0.4)
    for x, y in ((340, 610), (620, 596), (120, 590)):
        dress.lantern(k, at(x, y, HILL))
    old.table(k, at(700, 502, HILL), (60, 30, 27), 20)
    k.crate(at(684, 400, HILL), (32, 26, 24), 12)
    k.barrel(at(722, 420, HILL))
    for x, y, h in ((60, 420, 210), (140, 360, 240), (20, 330, 220), (240, 320, 210), (340, 280, 230), (700, 330, 220), (640, 280, 200), (770, 420, 180), (-20, 520, 220), (430, 250, 200), (520, 240, 230)):
        dress.cedar(k, at(x, y, HILL), h)
    for x, y, r, f in ((92, 500, 22, 1), (150, 440, 20, None), (730, 530, 22, 1), (30, 580, 22, 1), (770, 480, 20, None)):
        dress.bush(k, at(x, y, HILL), r, None, f)
    # The slope: bushes, and palms that lean with the wind.
    for x, y, z, r, f in ((160, 760, 170, 24, 1), (330, 800, 140, 22, None), (480, 760, 170, 24, 1), (240, 900, 80, 24, None), (440, 900, 70, 22, 1), (80, 880, 90, 24, 1), (880, 640, 170, 22, 1), (640, 760, 200, 20, None)):
        dress.bush(k, at(x, y, z), r, None, f)
    palm(k, at(60, 980, 30), 190, 0.2)
    palm(k, at(520, 830, 120), 170, 0.25)
    dress.cedar(k, at(20, 800, 150), 200)
    # ---- The cane, the mill and the farm.
    mill(k, at(*MILL))
    cane(k, land, ((952, 790), (1010, 844), (1074, 806), (1016, 752)), FIELD, 6, 9)
    cane(k, land, ((1120, 560), (1200, 610), (1420, 500), (1340, 450)), FIELD, 6, 13)
    with left_out(k):
        # It grew into the farm's porch.
        cane(k, land, ((1440, 860), (1500, 900), (1620, 830), (1560, 780)), FIELD, 5, 8)
    with left_out(k):
        # The ox is alive now (visuals/figures/buffalo, as the island has it).
        lk.ox(k, Vector((0, 0, 0)), 0, ck.rgb("d8cdb6"), hump=True, s=2.5)
    dress.cart(k, at(1500, 730, FIELD), 20)
    for x, y, h in ((1490, 520, 220), (1560, 580, 230), (1230, 440, 210), (1440, 440, 230), (1100, 440, 190), (930, 470, 180), (1340, 410, 200), (1560, 700, 190)):
        dress.cedar(k, at(x, y, FIELD), h)
    k.dry_wall(line([(930, 972), (1060, 1000), (1200, 1006), (1340, 990), (1450, 960), (1580, 938)], FIELD), courses=3, height=11)
    for x, y in ((1080, 960), (1420, 930)):
        dress.lantern(k, at(x, y, FIELD))
    # ---- The street.
    wall(k, line([(-20, 1462), (90, 1466), (300, 1456), (500, 1440), (700, 1426), (764, 1428)], TOWN))
    wall(k, line([(850, 1430), (980, 1436), (1100, 1442), (1260, 1424), (1390, 1392), (1560, 1360)], TOWN))
    dress.well(k, at(912, 1262, TOWN))
    for x, y in ((520, 1140), (562, 1232)):
        k.barrel(at(x, y, TOWN))
    old.rack(k, at(110, 1244, TOWN), at(160, 1220, TOWN) - at(110, 1244, TOWN))
    for x, y in ((90, 1300), (140, 1312), (190, 1322)):
        dress.dummy(k, at(x, y, TOWN))
    k.sandbags(line([(1290, 1360), (1350, 1342), (1420, 1322)], TOWN), 2)
    for x, y in ((230, 1330), (560, 1300), (860, 1310), (1210, 1330), (1460, 1250)):
        dress.lantern(k, at(x, y, TOWN))
    for x, y, h in ((40, 1180, 200), (-20, 1290, 210), (900, 1170, 170), (1330, 1210, 210), (1430, 1190, 230), (1540, 1200, 200)):
        palm(k, at(x, y, TOWN), h, 0.08 if x > 800 else 0.16)
    for x, y, h in ((1500, 1220, 120), (130, 1086, 120)):
        dress.olive(k, at(x, y, TOWN), h)
    for x, y, r, f in ((480, 1130, 22, 1), (620, 1130, 18, None), (960, 1190, 18, 1), (1370, 1250, 22, 1), (40, 1420, 20, 1), (400, 1424, 18, 1), (1000, 1410, 18, 1)):
        dress.bush(k, at(x, y, TOWN), r, None, f)
    # ---- The hall among the palms.
    for x, y in ((770, 1620), (720, 1960), (1060, 1720), (300, 1990), (860, 2060)):
        dress.lantern(k, at(x, y, GROVE))
    for x, y, h in ((60, 1640, 250), (130, 1600, 230), (20, 1760, 260), (200, 1700, 240), (110, 1800, 250), (270, 1640, 220), (700, 1580, 220), (1138, 1566, 200), (988, 1558, 170), (180, 1900, 240), (60, 1910, 220)):
        palm(k, at(x, y, GROVE), h)
    for x, y, r, f in ((260, 1800, 24, 1), (100, 1700, 24, None), (240, 1920, 22, 1), (900, 1600, 20, 1), (720, 1700, 20, None), (760, 2090, 22, 1), (1060, 1900, 20, 1), (380, 2020, 18, None)):
        dress.bush(k, at(x, y, GROVE), r, None, f)
    # A fire ring and logs on the edge of the sand.
    old.logs(k, at(640, 2110, GROVE), at(700, 2094, GROVE) - at(640, 2110, GROVE), 2, 6)
    # ---- The beach.
    def sand(x, y):
        """The real ground of the beach under a px point."""
        best = min((abs(land.value(land.z, *_ub(x, y, z)) - z), z) for z in np.arange(-135.0, -60.0, 1.0))
        return at(x, y, best[1])
    for x, y, turn, col, over in ((330, 2230, 30, "4f97a8", False), (420, 2286, 18, "dd7f66", False), (540, 2256, 64, "83b99a", True), (930, 2272, -24, "e0ab46", False), (150, 2130, 50, "4f97a8", True)):
        with put(k, sand(x, y) - UPWARD * 2, turn, 1.35):
            rowboat(k, ck.rgb(col), over)
    drying(k, sand(1010, 2170), sand(1120, 2090))
    drying(k, sand(210, 2170), sand(290, 2190), 54)
    for x, y in ((1000, 2210), (1024, 2200)):
        k.barrel(sand(x, y))
    k.crate(sand(660, 2262), (34, 28, 24), 30)
    k.crate(sand(690, 2280), (28, 24, 20), 60)
    a, b = sand(770, 2262), k.ground(836, 2540, WATER)
    pier(k, a + UPWARD * 10, b + UPWARD * 26, 50, -170)
    with left_out(k):
        for boat in BOATS:
            if boat["kind"] == "sail":
                props.sail(k, ck.rgb(boat["hull"]), ck.rgb(boat["cloth"]))
            else:
                rowboat(k, ck.rgb(boat["hull"]))
    for x, y, h, lean in ((120, 2050, 210, 0.34), (470, 2170, 190, 0.3), (1060, 2010, 200, 0.36), (1120, 1880, 190, 0.3), (300, 2120, 200, 0.26)):
        if x == 1060:
            with left_out(k):
                # Those round the fire stood in its crown.
                palm(k, sand(620, 2200), 170, -0.3)
        palm(k, sand(x, y), h, lean)
    for x, y in ((240, 2230), (480, 2330), (860, 2330), (1130, 2150), (740, 2240)):
        s = k.rng.uniform(5, 8)
        k.stone(sand(x, y) + UPWARD * 2, (s * 1.4, s, s * 0.7), 0, ck.rgb("f3e6cf"), jitter=0.2, round_=0.8, tex=0.2)
    # Rocks out in the water, and at the foot of the cape.
    for x, y, s in ((1270, 1960, 70), (1350, 2010, 50), (1480, 1980, 80), (1560, 2040, 60), (1400, 2280, 90), (1470, 2320, 60), (1350, 2330, 44), (60, 2560, 80), (120, 2600, 50), (1330, 2630, 60)):
        k.rock(k.ground(x, y, WATER) - UPWARD * s * 0.15, (s * 1.5, s * 1.2, s), upright=0.4, col=ck.ROCK_TOP, cuts=9)
    # ---- The cape.
    wall(k, line([(1216, 1664), (1280, 1722), (1370, 1756), (1480, 1762), (1580, 1754)], CAPE), 20)
    dress.lantern(k, at(1290, 1660, CAPE))
    palm(k, at(1540, 1640, CAPE), 210, 0.2)
    palm(k, at(1500, 1560, CAPE), 180, 0.1)
    for x, y, r, f in ((1250, 1560, 20, 1), (1504, 1724, 20, 1), (1330, 1540, 20, None)):
        dress.bush(k, at(x, y, CAPE), r, None, f)
    k.barrel(at(1490, 1700, CAPE))
    dress.grow(land, k)


def _ub(x, y, z):
    import camp_valley as cv
    return cv.ub((x, y, z))
