"""The camp's ground: one sculpted piece of mountain (26 Dec 2026), in place of the flat sheets and hung cliffs of camp_terrain.py.

The land is a height map. Every level is a flat area with an edge (LEVELS); under each edge the rock steps down in layers, as in the
canyons of dry mountains, and whatever is highest wins. Paths and the stream are then pressed into it along lines (PATHS, STREAM), and the
colours are painted from what the ground is: how steep, how high, how near water, how trodden. The buildings (camp_houses.PLACES) keep
the places and the heights they always had, so a building never has to move when the land around it changes.

Points are painting px with a height, as everywhere in the camp. Inside, the map's axes are u (px to the right) and b (ground depth, away
from the viewer): a point at height z shows at y = 1376 - (b / 2 + z * UP).

`python camp_valley.py` does nothing: camp_render.py builds it. For a quick look: camp_render.py -- preview <out.png> 0,0,1536,2752 0.6
"""

import math

import bpy
from mathutils import Matrix, Vector
import numpy as np

import camp_ink
import camp_kit as ck
from camp_terrain import FARM, HQ, LOW, MID, ROAD, SHELF, YARD  # the heights, shared with the buildings

U0, U1, B0, B1 = -150, 1690, -2050, 2300
STEP_U, STEP_B = 3.0, 2.0

# Each level: its height, its outline from left to right along the front edge and then back round behind (px at that height), and how
# steep its rock is (ground px out per px down).
LEVELS = [
    (LOW, [(-200, 2630), (60, 2655), (210, 2680), (340, 2660), (520, 2676), (690, 2650), (760, 2610), (800, 2540), (760, 2330), (-200, 2200)], 0.34),
    (FARM, [(330, 2075), (420, 2120), (500, 2185), (585, 2240), (660, 2310), (735, 2372), (840, 2425), (960, 2447), (1090, 2436), (1210, 2462), (1330, 2456), (1450, 2500), (1720, 2492),
            (1720, 1180), (900, 1380), (560, 1600), (330, 1900)], 0.34),
    (ROAD, [(-200, 1905), (40, 1892), (170, 1902), (262, 1868), (330, 1812), (420, 1768), (505, 1716), (580, 1660), (690, 1602), (800, 1545), (905, 1492), (1010, 1452), (1110, 1392), (1215, 1332),
            (1330, 1282), (1450, 1222), (1720, 1130), (1720, 800), (1000, 900), (200, 1000), (-200, 1080)], 0.32),
    (YARD, [(205, 1010), (236, 1078), (320, 1132), (430, 1172), (520, 1232), (610, 1284), (720, 1304), (840, 1274), (940, 1240), (1060, 1182), (1200, 1106), (1300, 1056), (1400, 1002),
            (1520, 944), (1720, 862), (1720, 700), (1000, 640), (200, 640)], 0.36),
    (SHELF, [(-200, 905), (30, 924), (130, 908), (196, 860), (214, 770), (196, 680), (176, 590), (110, 520), (20, 492), (-200, 480)], 0.3),
    (MID, [(1082, 566), (1130, 618), (1205, 668), (1300, 706), (1410, 722), (1530, 706), (1720, 694), (1720, 330), (1300, 330), (1130, 420)], 0.32),
    (HQ, [(196, 430), (250, 480), (345, 508), (450, 520), (560, 506), (660, 520), (780, 522), (880, 498), (955, 456), (985, 404), (1000, 330), (1060, 250), (1210, 190), (1200, 40), (700, 40),
          (560, 172), (440, 212), (330, 262), (240, 330)], 0.32),
]
# Lines pressed into the land: points with their height, half the width of the flat part, how far it blends out, and what it is.
PATHS = [
    # From the command post's gate down the left cliff to the yard.
    ("ramp", [(394, 480, HQ), (330, 520, HQ - 4), (262, 580, 262), (222, 650, 214), (218, 730, 150), (246, 800, 84), (300, 868, 30), (372, 930, YARD)], 24, 26),
    # From the yard's left corner down to the road.
    ("ramp", [(300, 1090, YARD), (226, 1122, -22), (176, 1180, -66), (170, 1262, -108), (220, 1340, ROAD)], 26, 26),
    # The road's bend: a causeway down to the farm.
    ("ramp", [(360, 1700, ROAD), (396, 1764, ROAD - 3), (462, 1832, -170), (560, 1912, -238), (670, 1975, -298), (770, 2030, FARM), (860, 2062, FARM)], 34, 44),
]
STREAM = [
    # (points, half width, depth): each level's reach; between them the water falls.
    ([(1190, 262, 318), (1118, 330, 292), (1062, 420, 262), (1030, 508, 246), (1016, 566, 238)], 17, 14),
    ([(1008, 838, YARD), (1012, 930, YARD), (1030, 1030, YARD), (1058, 1100, YARD), (1080, 1168, YARD)], 17, 13),
    ([(1086, 1304, ROAD), (1070, 1350, ROAD), (1026, 1402, ROAD), (984, 1462, ROAD)], 18, 13),
    ([(964, 1704, FARM), (908, 1754, FARM), (856, 1840, FARM), (858, 1936, FARM), (906, 2032, FARM), (956, 2122, FARM), (978, 2232, FARM), (962, 2342, FARM), (978, 2452, FARM)], 20, 14),
]
# Reaches that are cut into the land but hold no water: the gorge under the rope bridge, where the stream runs inside the rock.
DRY = (0,)
POOLS = [((1004, 862, YARD), 62, 34, 15), ((958, 1716, FARM), 60, 26, 16), ((1086, 1306, ROAD), 32, 16, 12)]
# Trodden ground: (px, py, height, half width, half depth).
WORN = [(420, 1000, YARD, 210, 150), (700, 1080, YARD, 250, 130), (760, 900, YARD, 110, 60), (1190, 1000, YARD, 150, 90), (930, 1190, YARD, 120, 60), (620, 420, HQ, 270, 90), (830, 400, HQ, 150, 60),
        (250, 1600, ROAD, 280, 160), (1093, 1985, FARM, 240, 120), (752, 2200, FARM, 150, 80), (1350, 1740, FARM, 150, 80), (1440, 560, MID, 130, 70), (1160, 2140, FARM, 80, 46),
        (220, 1820, ROAD, 60, 30), (1290, 2425, FARM, 60, 26), (330, 2530, LOW, 70, 34), (1200, 584, MID, 60, 30)]
ROAD_LINE = [(1720, 1000), (1536, 1088), (1400, 1154), (1200, 1258), (1000, 1360), (800, 1452), (610, 1544), (470, 1626), (396, 1690), (376, 1770), (420, 1820)]
TRACKS = [([(394, 480, HQ), (420, 440, HQ), (560, 430, HQ), (700, 420, HQ)], 24), ([(372, 930, YARD), (520, 1060, YARD), (700, 1100, YARD), (860, 1040, YARD), (980, 1000, YARD)], 26),
          ([(700, 1100, YARD), (560, 1180, YARD), (420, 1130, YARD), (300, 1090, YARD)], 24), ([(760, 850, YARD), (790, 940, YARD), (800, 1040, YARD)], 24),
          ([(220, 1340, ROAD), (330, 1480, ROAD), (420, 1600, ROAD)], 26), ([(860, 2062, FARM), (980, 2086, FARM), (1120, 2090, FARM), (1290, 1960, FARM), (1360, 1800, FARM)], 26),
          ([(1040, 980, YARD), (1100, 1040, YARD), (1230, 1030, YARD), (1350, 970, YARD), (1470, 912, YARD)], 22), ([(1120, 560, MID), (1230, 540, MID), (1360, 590, MID), (1440, 570, MID)], 22)]

# The mountain behind: its foot, from left to right and back round, and the height it climbs from.
RIDGE = [(640, 150, HQ), (760, 120, HQ), (900, 118, HQ), (1010, 150, HQ), (1120, 178, HQ), (1230, 232, HQ), (1320, 300, HQ), (1450, 318, HQ), (1740, 330, HQ), (1740, -900, HQ), (520, -900, HQ)]
# What only the camps of the far lands have (camp_plan_lanrei.py, camp_plan_isla.py, set by camp_lands.py). A level with a flare above 1 is
# a soft slope without layers.
RICE = []  # flooded steps down a slope: (top line, bottom line, their heights, how many, whether its sides lean back)
SEA = None  # (height, ground px out per px down of the beach): everything lower is under the sea
LUSH = 0.0  # how much greener the soft slopes are
SAND_BELOW = None  # level ground under this height is beach

GRASS, GRASS_DRY, MOSS = ck.rgb("8c9150"), ck.rgb("b3a35e"), ck.rgb("6c8046")
SAND, PADDY, PADDY_DEEP = ck.rgb("ecd9ae"), ck.rgb("b4d2c8"), ck.rgb("86b0a6")
EARTH, DUST, DAMP = ck.rgb("c29a6b"), ck.rgb("d8b482"), ck.rgb("8a6b48")
STRATA = [ck.rgb(c) for c in ("c08c62", "a9744f", "cfa679", "b47e57", "d9b88c", "a36d4b", "c79768", "b88459")]
CAP = ck.rgb("dcc19a")
WATER, WATER_DEEP, FOAM = ck.rgb("76a5a0"), ck.rgb("4d8289"), ck.rgb("dfeae2")


def ub(p):
    return np.array((p[0], 2.0 * (1376.0 - p[1] - p[2] * ck.UP)))


def world(u, b, z):
    return Vector(((u - 768.0) * ck.S45 - b * ck.S45, (u - 768.0) * ck.S45 + b * ck.S45, z))


def smooth(lo, hi, v):
    t = np.clip((v - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def soften(mask):
    """A mask whose borders lean over a few of the map's points, so they are drawn as lines and not as teeth."""
    return camp_ink.blur(camp_ink.blur(mask.astype(np.float32), 1), 2)


def curve(points, n=14):
    """A smooth line through the points (Catmull-Rom)."""
    p = [np.array(q, float) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for s in range(n):
            t = s / n
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return out + [p[-2]]


class Land:
    """The height map and what is painted on it."""

    def __init__(self):
        self.u = np.arange(U0, U1 + 0.1, STEP_U, np.float32)
        self.b = np.arange(B0, B1 + 0.1, STEP_B, np.float32)
        self.shape = (len(self.b), len(self.u))
        self.uu, self.bb = np.meshgrid(self.u, self.b)
        self.sculpt()
        self.paint()

    def noise(self, size, seed):
        """Smooth noise about -1 to 1; `size` in ground px. The map's rows are closer than its columns, so it is stretched back."""
        n = camp_ink.noise2((int(self.shape[0] * STEP_B / STEP_U) + 1, self.shape[1]), size / STEP_U, seed, (0, 0))
        rows = np.minimum((np.arange(self.shape[0]) * STEP_B / STEP_U).astype(int), n.shape[0] - 1)
        return n[rows]

    def inside(self, outline):
        """How far inside an outline (ub points) every place is; negative outside."""
        near = np.full(self.shape, 1e9, np.float32)
        odd = np.zeros(self.shape, bool)
        for p, q in zip(outline, np.roll(outline, -1, 0)):
            d = q - p
            t = np.clip(((self.uu - p[0]) * d[0] + (self.bb - p[1]) * d[1]) / max(1e-6, float(d @ d)), 0, 1)
            near = np.minimum(near, np.hypot(self.uu - p[0] - t * d[0], self.bb - p[1] - t * d[1]))
            if p[1] != q[1]:
                cross = (p[1] > self.bb) != (q[1] > self.bb)
                odd ^= cross & (self.uu < (q[0] - p[0]) * (self.bb - p[1]) / (q[1] - p[1]) + p[0])
        return np.where(odd, near, -near)

    def along(self, points, n=14):
        """(distance to a line of px points with heights, the line's height there)."""
        line = curve(points, n)
        near, height = np.full(self.shape, 1e9, np.float32), np.zeros(self.shape, np.float32)
        for a, c in zip(line, line[1:]):
            p, q = ub(a), ub(c)
            d = q - p
            t = np.clip(((self.uu - p[0]) * d[0] + (self.bb - p[1]) * d[1]) / max(1e-6, float(d @ d)), 0, 1)
            r = np.hypot(self.uu - p[0] - t * d[0], self.bb - p[1] - t * d[1])
            closer = r < near
            near = np.where(closer, r, near)
            height = np.where(closer, a[2] + (c[2] - a[2]) * t, height)
        return near, height

    def sculpt(self):
        big, mid, small = self.noise(150, 11), self.noise(46, 12), self.noise(17, 13)
        joints = 1 - np.abs(self.noise(62, 14)) * 2.2
        self.big, self.mid, self.small = big, mid, small
        z = np.full(self.shape, -960.0, np.float32) + big * 40
        self.level = np.zeros(self.shape, np.int8)
        self.edge = np.full(self.shape, -1e9, np.float32)
        self.soft = np.zeros(self.shape, bool)
        for i, (height, outline, flare) in enumerate(LEVELS):
            d = self.inside(np.array([ub((x, y, height)) for x, y in outline]))
            wobble = big * 10 + mid * 9 + small * 3
            d = d + wobble * smooth(-160, -4, d) * 0.55
            out = np.maximum(-d, 0)
            # The rock's own shape: it stands out in buttresses and is cut by joints, more so further down.
            stand = (np.maximum(joints, 0) ** 2) * 20 - mid * 9 - small * 1.2
            out = np.where(out > 0, np.maximum(out - stand * smooth(3, 34, out), 0.01), 0)
            # Layers, each a face and then a ledge; their thickness and the ledges' width change along the cliff.
            layer = 62.0 if height > -500 else 80.0
            shift = big * 0.35 + mid * 0.12
            t = out / flare / layer + shift
            k = np.floor(t)
            f = t - k
            face = 0.5 + 0.12 * mid
            stepped = (k + np.where(f < face, 0.88 * f / face, 0.88 + 0.12 * (f - face) / (1 - face)) - shift) * layer
            drop = np.where(out > 0, np.maximum(stepped, out * 1.5), 0) if flare < 1 else np.maximum(-d, 0) / flare
            here = height - drop + np.where(out > 0, 0, big * 2.2 + mid * 0.9)
            top = here > z
            self.soft = np.where(top, flare >= 1, self.soft)
            self.level = np.where(top, i + 1, self.level)
            self.edge = np.where(top, d, self.edge)
            z = np.maximum(z, here)
        # The mountain behind: it climbs from the command post's back and the lookout's.
        ridge = self.inside(np.array([ub(p) for p in RIDGE]))
        d = np.maximum(ridge + mid * 16 + big * 26, 0)
        climb = d * 1.15 + big * 40 * smooth(20, 200, d)
        t = climb / 74 + mid * 0.2
        k = np.floor(t)
        climb = (k + smooth(0.15, 0.8, t - k)) * 74
        up = RIDGE[0][2] + np.maximum(climb, 0) * smooth(0, 14, d)
        self.mountain = (d > 0) & (up > z)
        z = np.where(d > 0, np.maximum(z, up), z)
        self.beach = np.zeros(self.shape, np.float32)
        self.field = np.zeros(self.shape, np.float32)
        z = self.steps(z)
        # Paths: where the land is lower they stand on an embankment, where it is higher they are cut into it.
        self.trodden = np.zeros(self.shape, np.float32)
        for _, points, half, blend in PATHS:
            near, height = self.along(points)
            off = np.maximum(near + mid * 5 - half, 0)
            reach = near < half + 190
            before = z
            pressed = np.where(reach, np.minimum(np.maximum(z, height - off * 1.7 - small * smooth(0, 20, off) * 4), height + np.maximum(off + mid * 10 * smooth(0, 16, off), 0) * 4.6), z)
            # Where the path meets level ground it just lies on it.
            z = z + (pressed - z) * smooth(3, 15, np.abs(pressed - z))
            self.trodden = np.maximum(self.trodden, np.where(np.abs(z - height) < 14, 1 - smooth(half - 8, half + 7, near + small * 6 + mid * 5), 0))
            self.edge = np.where(np.abs(z - before) > 1, np.maximum(half - near + 12, -20), self.edge)
        # The stream and its pools.
        self.wet = np.zeros(self.shape, np.float32)
        self.water = np.full(self.shape, 1e9, np.float32)
        self.water_z = np.zeros(self.shape, np.float32)
        for i, (points, half, depth) in enumerate(STREAM):
            near, height = self.along(points)
            dry = self.wet, self.water, self.water_z
            self.cut(z, near + small * 2 + mid * 3, height, half, depth)
            z = self.z
            if i in DRY:
                self.wet, self.water, self.water_z = dry
        for centre, w, h, depth in POOLS:
            c = ub(centre)
            r = np.hypot((self.uu - c[0]) / w, (self.bb - c[1]) / (2 * h))
            self.cut(z, (r - 1) * min(w, 2 * h) + w * 0.5 + mid * 4, np.full(self.shape, centre[2], np.float32), w * 0.5, depth)
            z = self.z
        if SEA is not None:
            near = (z - SEA[0]) * SEA[1] + mid * 7 + small * 2
            wet = near < self.water
            self.water, self.water_z = np.where(wet, near, self.water), np.where(wet, SEA[0], self.water_z)
        self.z = z

    def steps(self, z):
        """Rice terraces: between two lines the slope goes down in flooded steps, each held by a low bank of earth."""
        self.rice = np.full(self.shape, -1, np.int32)
        self.rice_at = np.zeros(self.shape, np.float32)
        self.rice_far = np.zeros(self.shape, np.float32)
        for top, bottom, high, low, n, bank in RICE:
            up, _ = self.along([(x, y, high) for x, y in top])
            down, _ = self.along([(x, y, low) for x, y in bottom])
            d = self.inside(np.array([ub((x, y, high)) for x, y in top] + [ub((x, y, low)) for x, y in bottom[::-1]]))
            f = np.clip(up / np.maximum(up + down, 1e-3) + (self.big * 0.35 + self.mid * 0.10) / n, 0.001, 0.999) * n
            k = np.floor(f)
            r = f - k
            tall = (high - low) / n
            wide = (up + down) / n  # ground px of one step here
            lip = (1 - r) * wide
            h = high - tall * (k + 1) + tall * 0 + 5.0 * (1 - smooth(9, 13, lip)) - tall * (1 - smooth(0, 5, lip)) * (k < n - 1) - 5.0 * (1 - smooth(0, 5, lip)) * (k == n - 1)
            h = np.where(d > 0, h, h + d * 1.4)
            top_ = h > z
            # Where the land round the fields is higher, it comes down to them as a bank: a sheer cut would be drawn as teeth. A tall one is
            # a cliff, and stays rock.
            # `bank` makes it lean back more, for sides that fall away from the viewer: sheer, they show as a black line.
            cliff = smooth(60, 90, z - h) * (1 - smooth(20, 26, d)) * (not bank)
            reach = 26 + np.clip(z - h, 0, 94) * 0.9 * bool(bank)
            side = np.maximum(h, h + (z - h) * (1 - smooth(0, reach, d)))
            z = np.where(d > 0, side, np.maximum(z, h))
            here = (d > reach * 0.8) & (lip > 13) & (r * wide > 3)
            self.rice = np.where(here, k.astype(np.int32), self.rice)
            self.rice_far = np.where(here, r * wide, self.rice_far)
            self.field = np.maximum(self.field, smooth(0, 10, d) * (1 - cliff))
            self.edge = np.where((d > 0) | top_, 20, self.edge)
        return z

    def cut(self, z, near, height, half, depth):
        bed = np.abs(z - height) < 60
        bank = 1 - smooth(half * 0.3, half + 20, near)
        z = np.where(bed, z - depth * 1.35 * bank, z)
        self.wet = np.maximum(self.wet, np.where(bed, 1 - smooth(half, half + 70, near), 0))
        better = bed & (near < self.water)
        self.water = np.where(better, near - half, self.water)
        self.water_z = np.where(better, height - depth * 0.7, self.water_z)
        self.z = z

    def paint(self):
        z = self.z
        gb, gu = np.gradient(z, STEP_B, STEP_U)
        self.steep = np.hypot(gb, gu)
        flat = np.maximum(1 - smooth(0.5, 1.0, self.steep), smooth(0.35, 0.7, self.wet) * (1 - smooth(1.6, 2.4, self.steep)))
        flat = np.where(self.soft & (self.steep < 1.35), 1.0, flat)
        # The map's points are three px apart: a border that jumps from one to the next shows as teeth, one that leans over a few does not.
        flat = soften(flat)
        big, mid, small = self.big, self.mid, self.small
        worn = np.zeros(self.shape, np.float32)
        for px, py, h, w, d in WORN:
            c = ub((px, py, h))
            r = np.hypot((self.uu - c[0]) / w, (self.bb - c[1]) / (2 * d))
            worn = np.maximum(worn, np.where(np.abs(z - h) < 40, 1 - smooth(0.62, 1.12, r + mid * 0.16 + small * 0.05), 0))
        road = ROAD_LINE[0][2] if len(ROAD_LINE[0]) > 2 else ROAD
        near, _ = self.along([(p[0], p[1], road) for p in ROAD_LINE])
        on = np.abs(z - road) < 24
        self.road = np.where(on, 1 - smooth(40, 50, near + small * 4 + mid * 6), 0)
        ruts = np.where(on, np.maximum(1 - smooth(4, 8, np.abs(np.abs(near) - 19 + small * 2)), 0), 0)
        for points, half in TRACKS:
            near, h = self.along(points)
            worn = np.maximum(worn, np.where(np.abs(z - h) < 30, 1 - smooth(half - 6, half + 6, near + small * 5 + mid * 7), 0))
        bare = soften(np.maximum(np.maximum(worn, self.trodden), self.road))
        self.bare = bare
        rice = self.rice >= 0
        # Grass wherever feet, shade and drought leave it: thick by the water, thin and dry on the high ground.
        green = 0.42 + big * 0.42 + mid * 0.26 + small * 0.1 + self.wet * 0.7 - bare * 1.6
        green = green - smooth(-4, 14, 14 - self.edge) * 0.32 * (1 - self.soft) + LUSH * (self.soft | (self.edge > 60)) * (1 - bare)
        self.green = np.clip(green, 0, 1) * flat

        def mix(a, c, t):
            return a + (np.asarray(c, np.float32) - a) * t[..., None]
        col = np.broadcast_to(np.asarray(EARTH, np.float32), self.shape + (3,)).copy()
        col = mix(col, DUST, smooth(-0.1, 0.25, mid * 0.6 + big * 0.5) * 0.55)
        col = mix(col, DUST, bare * 0.72)
        col = mix(col, ck.rgb("a97a50"), ruts * 0.8)
        col = mix(col, GRASS_DRY, smooth(0.30, 0.38, green) * 0.85)
        col = mix(col, GRASS, smooth(0.50, 0.58, green) * 0.9)
        col = mix(col, MOSS, smooth(0.80, 0.90, green) * 0.85)
        if SAND_BELOW is not None:
            beach = 1 - smooth(-10, 14, z - SAND_BELOW + mid * 16 + big * 10)
            col = mix(col, SAND, beach)
            col = mix(col, tuple(c * 0.90 for c in SAND), beach * smooth(0.2, 0.34, small * np.sin(self.bb * 0.05 + mid * 5)) * 0.7)
            self.green, self.beach = self.green * (1 - beach), beach
            col = mix(col, tuple(c * 0.74 for c in SAND), (1 - smooth(6, 34, self.water)) * beach)
        # On a face the paint is looked up by height, not by ground depth, or it would run down in streaks.
        row = np.clip(((z + 1000) / STEP_U).astype(int), 0, 700)
        cols = np.broadcast_to(np.arange(self.shape[1]), self.shape)

        def face_noise(size, seed, wide=1.0):
            n = camp_ink.noise2((701, int(self.shape[1] * wide) + 1), size / STEP_U, seed, (0, 0))
            return n[row, (cols * wide).astype(int)]
        if len(RICE):
            # Low banks across the steps, and what each field holds: a mirror, seedlings, or rice already tall.
            part = (self.uu + self.rice * 71) / 196 + mid * 0.05
            across = np.abs(part - np.floor(part) - 0.5) * 196
            bank = rice & (across < 6)
            banks = 1 - smooth(4.0, 8.5, across)
            cell = np.floor(part - 0.5).astype(np.int64) * 7 + self.rice * 13
            kind = np.abs(cell * 2654435761 % 97) % 5
            kind = np.where(rice & ~bank, kind, -1)
            self.rice_kind, self.rice_part = kind, across
            glint = smooth(0.16, 0.3, small * np.sin(self.bb * 0.10 + mid * 6))
            sheet = np.asarray(PADDY, np.float32) + (np.asarray(PADDY_DEEP, np.float32) - np.asarray(PADDY, np.float32)) * (1 - smooth(4, 34, self.rice_far))[..., None]
            sheet = mix(sheet, (0.90, 0.95, 0.90), glint * 0.35)
            turfed = np.asarray(GRASS, np.float32) * (0.98 + 0.10 * small[..., None])
            earth = (self.field > 0.5) & (self.steep < 1.0)
            col = np.where(earth[..., None], turfed, col)
            sheet = mix(sheet, turfed, banks)
            col = mix(col, sheet, soften(rice.astype(np.float32)))
            self.steep = np.where(self.field > 0.5, np.minimum(self.steep, 0.4 + 0.6 * (self.steep > 1.6)), self.steep)
            riser = (self.field > 0.5) & (self.steep > 0.9)
            turf = smooth(-0.35, 0.05, face_noise(58, 33) + face_noise(19, 34) * 0.6)[..., None]
            col = mix(col, (np.asarray(ck.rgb("a08a52"), np.float32) * (1 - turf) + np.asarray(MOSS, np.float32) * 1.12 * turf) * (1 + 0.12 * small[..., None]), soften(riser.astype(np.float32)) * (1 - soften(rice.astype(np.float32))))
            flat = np.maximum(flat, soften((self.field > 0.5).astype(np.float32)))
            self.green = self.green * (1 - (self.field > 0.4))
        col = mix(col, DAMP, (1 - smooth(0, 12, self.water)) * 0.85 * (1 if SAND_BELOW is None else 0.3))
        # The rock: its layers' colours. Everything on a face is looked up by height, not by ground depth, so nothing runs down it in
        # streaks: blocks of a slightly different stone between the joints, and a pale cap under the grass.
        broad, fine = face_noise(70, 31, 0.5), face_noise(15, 32)
        layer = z / 31 + broad * 0.55 + big * 0.5
        k = np.floor(layer).astype(int)
        bands = np.array(STRATA, np.float32)
        rock = bands[(k * 3 + 1) % len(bands)]
        block = camp_ink.noise2((60, self.shape[1]), 34 / STEP_U, 41, (0, 0))[np.clip(k + 34, 0, 59), cols]
        rock = rock * (1 + 0.16 * np.sign(block) * np.minimum(np.abs(block) * 6, 1) * 0.7 + 0.07 * fine)[..., None]
        rock = rock * (1 - 0.22 * (1 - smooth(0.0, 0.16, layer - np.floor(layer))))[..., None]
        rock = mix(rock, CAP, smooth(-16, -3, self.edge + mid * 5) * 0.6)
        ledge = smooth(0.0, 0.25, mid + big * 0.5 + fine * 0.3) * (1 - smooth(1.0, 1.7, self.steep))
        rock = mix(rock, GRASS_DRY, ledge * 0.6)
        # What the material needs to paint the rock itself, sharp at any size (rock_material).
        deep = np.clip((z + 700) / 700, 0, 1)
        self.rocky = soften((1 - flat) * (1 - ledge * 0.75))
        self.tone = (1 + 0.13 * np.clip(block * 5, -1, 1)) * (0.80 + 0.2 * deep)
        self.cap = smooth(-15, -4, self.edge + mid * 5) * (1 - self.mountain)
        rock = rock * (0.80 + 0.2 * deep)[..., None]
        col = col * flat[..., None] + rock * (1 - flat[..., None])
        self.col, self.flat = col, flat

    def at(self, px, py, z):
        """The ground under a px point near height z, as a world point standing on the real surface. The same px shows the ground of
        another level too where a cliff stands behind, so the height nearest to the one asked for is taken."""
        best, gap = z, 1e9
        for dz in range(-44, 45, 2):
            u, b = ub((px, py, z + dz))
            off = abs(self.value(self.z, u, b) - (z + dz)) + abs(dz) * 0.05
            if off < gap:
                best, gap = z + dz, off
        u, b = ub((px, py, best))
        return world(u, b, best)

    def value(self, grid, u, b):
        j, i = int(np.clip(round((u - U0) / STEP_U), 0, self.shape[1] - 1)), int(np.clip(round((b - B0) / STEP_B), 0, self.shape[0] - 1))
        return float(grid[i, j])

    def mesh(self, mat):
        n, m = self.shape
        co = np.empty((n * m, 3), np.float32)
        r = self.uu.ravel() - 768.0
        b = self.bb.ravel()
        co[:, 0], co[:, 1], co[:, 2] = (r - b) * ck.S45, (r + b) * ck.S45, self.z.ravel()
        i = np.arange(n * m, dtype=np.int32).reshape(n, m)
        quads = np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4)
        me = bpy.data.meshes.new("valley")
        me.vertices.add(n * m)
        me.vertices.foreach_set("co", co.ravel())
        me.loops.add(quads.size)
        me.loops.foreach_set("vertex_index", quads.ravel())
        me.polygons.add(len(quads))
        me.polygons.foreach_set("loop_start", np.arange(0, quads.size, 4, dtype=np.int32))
        me.polygons.foreach_set("loop_total", np.full(len(quads), 4, np.int32))
        me.polygons.foreach_set("use_smooth", np.ones(len(quads), bool))
        col = me.attributes.new("col", "FLOAT_COLOR", "POINT")
        col.data.foreach_set("color", np.dstack([self.col, np.ones(self.shape, np.float32)]).astype(np.float32).ravel())
        # The rim's line is ink: it runs where level ground breaks off into rock, never over a grass slope or across a path.
        rim = np.where(self.mountain, -40, np.clip(self.edge, -40, 40))
        rim = np.where(self.soft & (self.rocky < 0.5), 40, rim)
        rim = camp_ink.blur(np.maximum(rim, self.trodden * 60 - 20).astype(np.float32), 2)
        me.attributes.new("tex", "FLOAT", "POINT").data.foreach_set("value", np.where(self.rocky > 0.5, 1.0, 0.45).astype(np.float32).ravel())
        for key, grid in (("rocky", self.rocky), ("tone", self.tone), ("cap", self.cap), ("rim", rim)):
            me.attributes.new(key, "FLOAT", "POINT").data.foreach_set("value", grid.astype(np.float32).ravel())
        me.update(calc_edges=True)
        me.materials.append(rock_material(mat))
        obj = bpy.data.objects.new("valley", me)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def rock_material(mat):
    """The camp's paint, with the rock's layers drawn by height in the material: a band of stone, a dark seam under it, a pale cap under
    the grass. The land's points are too far apart on a cliff to hold a sharp line in their colours."""
    m = mat.copy()
    m.name = "valley"
    n, link = m.node_tree.nodes, m.node_tree.links
    scale = next(x for x in n if x.type == "VECT_MATH" and x.operation == "SCALE")
    painted = scale.inputs[0].links[0].from_socket

    def calc(op, a, b=None, c=None):
        x = n.new("ShaderNodeMath")
        x.operation = op
        for i, v in enumerate((a, b, c)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                x.inputs[i].default_value = v
            else:
                link.new(v, x.inputs[i])
        return x.outputs[0]

    def attr(name):
        x = n.new("ShaderNodeAttribute")
        x.attribute_name = name
        return x.outputs["Fac"]
    pos = n.new("ShaderNodeNewGeometry").outputs["Position"]

    def noise(scale_, stretch=1.0):
        mapping = n.new("ShaderNodeMapping")
        mapping.inputs["Scale"].default_value = (scale_, scale_, scale_ * stretch)
        link.new(pos, mapping.inputs["Vector"])
        t = n.new("ShaderNodeTexNoise")
        t.inputs["Scale"].default_value, t.inputs["Detail"].default_value = 1.0, 2.0
        link.new(mapping.outputs[0], t.inputs["Vector"])
        return calc("SUBTRACT", t.outputs[0], 0.5)
    split = n.new("ShaderNodeSeparateXYZ")
    link.new(pos, split.inputs[0])
    # Layers of uneven thickness that dip and roll along the cliff.
    layer = calc("ADD", calc("DIVIDE", split.outputs[2], 34.0), calc("ADD", calc("MULTIPLY", noise(0.006, 0.4), 3.2), calc("MULTIPLY", noise(0.045, 0.6), 0.55)))
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    stops = ramp.color_ramp.elements
    while len(stops) < len(STRATA):
        stops.new(0.5)
    for i, col in enumerate(STRATA):
        stops[i].position, stops[i].color = i / len(STRATA), (*col, 1)
    link.new(calc("FRACT", calc("DIVIDE", layer, float(len(STRATA)))), ramp.inputs[0])
    part = calc("FRACT", layer)
    seam = calc("MULTIPLY", calc("LESS_THAN", part, calc("ADD", 0.075, calc("MULTIPLY", noise(0.03), 0.16))), 0.42)
    lit = calc("MULTIPLY", calc("GREATER_THAN", part, 0.8), 0.07)
    tone = calc("MULTIPLY", attr("tone"), calc("ADD", calc("SUBTRACT", 1.0, seam), lit))
    capped = n.new("ShaderNodeMixRGB")
    link.new(calc("MULTIPLY", calc("GREATER_THAN", calc("ADD", attr("cap"), calc("MULTIPLY", noise(0.05), 0.7)), 0.5), 0.72), capped.inputs[0])
    link.new(ramp.outputs[0], capped.inputs[1])
    capped.inputs[2].default_value = (*CAP, 1)
    toned = n.new("ShaderNodeVectorMath")
    toned.operation = "SCALE"
    link.new(capped.outputs[0], toned.inputs[0])
    link.new(tone, toned.inputs["Scale"])
    both = n.new("ShaderNodeMixRGB")
    link.new(calc("GREATER_THAN", calc("ADD", attr("rocky"), calc("MULTIPLY", noise(0.09), 0.5)), 0.5), both.inputs[0])
    link.new(painted, both.inputs[1])
    link.new(toned.outputs[0], both.inputs[2])
    link.new(both.outputs[0], scale.inputs[0])
    # The ink's line along a rim: level ground and rock have their own ink ids, and change where the ground ends.
    ink = next(x for x in n if x.type == "OUTPUT_AOV" and x.aov_name == "ink")
    link.new(calc("ADD", 0.025, calc("MULTIPLY", calc("GREATER_THAN", attr("rim"), -1.5), ck.LAND - 0.025)), ink.inputs["Value"])
    return m


_land = None


def land():
    global _land
    if _land is None:
        _land = Land()
    return _land


def build(mat):
    """Everything of the ground, as Blender objects."""
    import camp_dress
    return [land().mesh(mat)] + camp_dress.build(land(), mat)
