"""What grows and stands on the world map (LandPlan puts it there): clumps of trees, bushes, reeds, rocks, crags, and the country people's own
things: fields, farms, wells, shrines, flocks. Built round the world's origin in the camp's own scale, world_land.WORLD camp units to a map px;
a map tile is TILE units on a side, along the kit's x (right-down on the screen) and -y (left-down).

A name is its group and a number, as "pines_2"; LandPlan asks for a group and gets any of its pictures.
"""

import math

from mathutils import Matrix, Vector

import camp_dress as dress
import camp_houses as houses
import camp_kit as ck
import world_land as wl

TILE = 96 * wl.WORLD * ck.S45
UPWARD = Vector((0, 0, 1))
O = Vector((0, 0, 0))
OAK, POPLAR, CYPRESS, PALM = ck.rgb("7f9150"), ck.rgb("93a65a"), ck.rgb("56693f"), ck.rgb("a9bd66")
PINE = ck.rgb("7c9152")
BARK, WHEAT, STRAW, REED = ck.rgb("75593f"), ck.rgb("ecc268"), ck.rgb("e6c57c"), ck.rgb("b6c274")
FURROW, LIMEWASH, OCHRE_WALL = ck.rgb("9a7048"), ck.rgb("efe7d8"), ck.rgb("cfae7e")
# One ink id for all the blades of a tuft: no line is drawn between them.
GRASS = 0.6
WOOL, OLEANDER = ck.rgb("eee6d4"), ck.rgb("cf7d86")


def spot(x, y):
    """A ground point `x` to the right and `y` down the screen, in map px."""
    x, y = x * wl.WORLD, y * wl.WORLD
    return Vector((x * ck.S45 + 2 * y * ck.S45, x * ck.S45 - 2 * y * ck.S45, 0))


def far_first(points):
    return sorted(points, key=lambda p: p[1])


# ---- Trees.

def cedar(k, at, h):
    keep = dress.CEDAR
    dress.CEDAR = k.shade(PINE, 0.06)
    dress.cedar(k, at, h)
    dress.CEDAR = keep


def oak(k, at, h, col=OAK, wide=1.0):
    fork = at + Vector((k.rng.uniform(-5, 5), k.rng.uniform(-5, 5), h * 0.38))
    k.rod(at - UPWARD * 4, fork, h * 0.062, h * 0.045, BARK, None, 9, 0.8)
    for i in range(3):
        a = math.tau * i / 3 + k.rng.uniform(0, 2)
        tip = fork + Vector((math.cos(a) * h * 0.17 * wide, math.sin(a) * h * 0.17 * wide, h * k.rng.uniform(0.16, 0.3)))
        k.rod(fork, tip, h * 0.034, h * 0.02, BARK, None, 7, 0.8)
        dress.leaves(k, tip, h * 0.25 * wide, col, 9)
    dress.leaves(k, fork + UPWARD * h * 0.36, h * 0.27 * wide, tuple(c * 1.06 for c in col), 9)


def slim(k, at, h, col, r):
    """A poplar or a cypress: a tall flame of leaves."""
    k.rod(at - UPWARD * 4, at + UPWARD * h * 0.3, h * 0.025, h * 0.02, BARK, None, 8, 0.8)
    for i in range(7):
        t = i / 6
        w = h * r * (math.sin(math.pi * (0.18 + 0.74 * t)) ** 0.8)
        dress.leaves(k, at + Vector((k.rng.uniform(-2, 2), k.rng.uniform(-2, 2), h * (0.2 + 0.72 * t))), w, tuple(c * (0.86 + 0.24 * t) for c in col), 6, 1.2)


def palm(k, at, h):
    """A date palm: a ringed trunk, an arching head of fronds with real leaflets' width, and hanging dates."""
    lean = Vector((k.rng.uniform(-0.12, 0.12), k.rng.uniform(-0.12, 0.12), 1)).normalized()
    pts = [at + lean * h * 0.74 * i / 8 + Vector((lean.x, lean.y, 0)) * h * 0.1 * (i / 8) ** 2 for i in range(9)]
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        k.rod(a, b, h * 0.034, h * 0.027, BARK if i % 2 else ck.rgb("8a6c4c"), None, 9)
    top = pts[-1]
    for j in range(18):
        a = math.tau * j / 9 + (0.35 if j >= 9 else 0) + k.rng.uniform(-0.15, 0.15)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = d.cross(UPWARD)
        length = h * k.rng.uniform(0.30, 0.38)
        rise = h * (0.16 if j < 9 else 0.30)
        last, ink = None, k.ink()
        for s in range(8):
            f = s / 7
            c = top + d * length * (f if j < 9 else f * 0.8) + UPWARD * (rise * f - h * 0.36 * f * f)
            w = h * 0.055 * math.sin(math.pi * min(1.0, 0.12 + f * 0.86))
            droop = UPWARD * w * 0.55
            now = (c + side * w - droop, c, c - side * w - droop)
            if last:
                col = k.shade(tuple(x * (0.82 + 0.3 * f) for x in PALM), 0.07)
                k.mesh([last[0], last[1], now[1], now[0]], [[0, 1, 2, 3], [3, 2, 1, 0]], col, ink, 0.6)
                k.mesh([last[1], last[2], now[2], now[1]], [[0, 1, 2, 3], [3, 2, 1, 0]], tuple(x * 0.9 for x in col), ink, 0.6)
            last = now
    for j in range(4):
        a = math.tau * j / 4 + 0.6
        k.stone(top + Vector((math.cos(a) * h * 0.05, math.sin(a) * h * 0.05, -h * 0.05)), (h * 0.05, h * 0.05, h * 0.09), 0, ck.rgb("b06a32"), round_=1.0, tex=0.3)


def grove(maker, points, *args):
    def build(k):
        for x, y, h in far_first(points):
            maker(k, spot(x, y), h * wl.WORLD, *args)
    return build


def mixed(points):
    def build(k):
        for x, y, h, maker in far_first(points):
            maker(k, spot(x, y), h * wl.WORLD)
    return build


def bushes(points, flowers=None, col=ck.rgb("8c9a55")):
    def build(k):
        for x, y, r in far_first(points):
            dress.bush(k, spot(x, y), r * wl.WORLD, k.shade(col, 0.1), flowers)
    return build


def blades(k, at, n, reach, h, col, thick=2.2):
    for i in range(n):
        a = k.rng.uniform(0, math.tau)
        d = Vector((math.cos(a), math.sin(a), 0))
        foot = at + d * k.rng.uniform(0, reach * 0.5)
        tip = foot + d * reach * k.rng.uniform(0.2, 0.7) + UPWARD * h * k.rng.uniform(0.6, 1.0)
        side = Vector((ck.S45, ck.S45, 0)) * thick
        mid = foot.lerp(tip, 0.55) + UPWARD * h * 0.12
        k.mesh([foot - side, foot + side, mid + side * 0.7, mid - side * 0.7, tip], [[0, 1, 2, 3], [3, 2, 4]], k.shade(col, 0.16), GRASS, 0.4)


def reeds(k):
    for x, y in far_first([(-13, 1), (-3, -4), (8, 0), (0, 5)]):
        blades(k, spot(x, y), 16, 22, 46, REED, 2.6)
    for x, y in ((-8, 0), (3, -2), (9, 2)):
        a = spot(x, y)
        b = a + Vector((k.rng.uniform(-5, 5), k.rng.uniform(-5, 5), 56))
        k.rod(a, b, 1.2, 1.0, REED, None, 5)
        k.rod(b, b + UPWARD * 10, 2.8, 2.4, ck.rgb("8a5c38"), None, 7)


def tufts(points):
    def build(k):
        for x, y, col in far_first(points):
            blades(k, spot(x, y), 13, 15, 20, col, 1.9)
    return build


# ---- Rock.

def boulders(points):
    def build(k):
        for x, y, w, h, col in far_first(points):
            k.rock(spot(x, y) + UPWARD * h * wl.WORLD * 0.32, (w * wl.WORLD, w * 0.8 * wl.WORLD, h * wl.WORLD * 1.25), ck.rgb(col), upright=0.6)
    return build


def crag(columns):
    """A standing head of layered rock: broad blocks side by side, cut by the cliffs' own layers, flat on top."""
    import camp_valley as cv

    def build(k):
        turn = k.rng.uniform(0, 90)
        for x, y, w, h in far_first(columns):
            foot = spot(x, y)
            layers = max(2, round(h / 17))
            for i in range(layers):
                t = i / layers
                thick = h * wl.WORLD / layers
                wide = w * wl.WORLD * (1.0 - 0.20 * t) * k.rng.uniform(0.95, 1.05)
                lean = Vector((k.rng.uniform(-4, 4), k.rng.uniform(-4, 4), 0))
                k.rock(foot + lean + UPWARD * (thick * (i + 0.45)), (wide, wide * 0.9, thick * 1.7), cv.STRATA[(i * 3 + 1) % len(cv.STRATA)], upright=1.0, cuts=7, turn=turn + k.rng.uniform(-8, 8))
            for _ in range(2):
                a = k.rng.uniform(0, math.tau)
                r = w * wl.WORLD * 0.55
                k.rock(foot + Vector((math.cos(a) * r, math.sin(a) * r, 6)), (26, 22, 22), ck.rgb("b98a62"))
    return build


# ---- The country people's things.

def patch(k, col, size=0.46, edge=None):
    s = TILE * size
    n = 26
    pts = []
    for i in range(n * 4):
        side, f = divmod(i, n)
        f = f / n * 2 - 1
        x, y = [(f, -1), (1, f), (-f, 1), (-1, -f)][side]
        w = 1 + 0.03 * math.sin(i * 1.7) + k.rng.uniform(-0.015, 0.015)
        pts.append((x * s * w, y * s * w))
    k.prism(pts, -2, 1.6, edge or tuple(c * 0.8 for c in col), None, 0.8, top=col)
    return s


def wheat(k, ripe=WHEAT, cut=0.0):
    """Standing corn: a soft golden mass with ears along its edges and rows, part of it cut to stubble."""
    s = patch(k, ck.rgb("cfa462"))
    x0 = s * (2 * cut - 1) + (0 if cut else s * 0.05)
    n = 15
    for r in range(n):
        x = x0 + (s * 0.94 - x0) * (r + 0.5) / n
        w = (s * 0.94 - x0) / n * 0.62
        ink = GRASS + 0.0006 * (r % 2)
        pts, faces = [], []
        for i in range(31):
            y = s * 0.93 - s * 1.86 * i / 30
            h = 17 + k.rng.uniform(-1.6, 1.6)
            pts += [(x - w, y, 0), (x - w * 0.72, y, h), (x + w * 0.72, y, h), (x + w, y, 0)]
        for i in range(30):
            q = i * 4
            faces += [[q + j, q + j + 1, q + j + 5, q + j + 4] for j in range(3)]
        faces += [[0, 3, 2, 1], [120, 121, 122, 123]]
        k.mesh(pts, faces, k.shade(ripe, 0.05), ink, 0.8)
        for i in range(9):
            p = Vector((x + k.rng.uniform(-w, w), s * 0.93 - s * 1.86 * i / 25, 15))
            tip = p + Vector((k.rng.uniform(-3, 5), k.rng.uniform(-3, 3), 10))
            side = Vector((ck.S45, ck.S45, 0)) * 1.7
            k.mesh([p - side, p + side, tip], [[0, 1, 2], [2, 1, 0]], tuple(c * k.rng.uniform(1.02, 1.2) for c in ripe), ink, 0.3)
    if cut > 0:
        for i in range(7):
            x = -s * 0.93 + (x0 + s * 0.93) * (i + 0.5) / 7
            for j in range(22):
                y = s * 0.9 - s * 1.8 * j / 21
                k.rod((x, y, 1), (x, y, 6), 1.3, 1.0, STRAW, GRASS, 4)
        for x, y in ((-0.62, -0.5), (-0.45, 0.15), (-0.66, 0.62)):
            dress.stack(k, Vector((x * s, y * s, 0)), 15, 26)


def rows_of(k, col, n, leaf, h):
    """A kitchen garden: ridges with a row of plants on each."""
    s = patch(k, FURROW)
    for r in range(n):
        x = -s * 0.84 + s * 1.68 * r / (n - 1)
        k.rod((x, s * 0.92, 0), (x, -s * 0.92, 0), 8, 8, tuple(c * 1.08 for c in FURROW), None, 8, 0.9)
        for i in range(int(13)):
            y = s * 0.86 - s * 1.72 * i / 12
            p = Vector((x + k.rng.uniform(-2, 2), y, 7))
            dress.leaves(k, p + UPWARD * h * 0.3, leaf, k.shade(col, 0.12), 3, 0.8)


def plough(k):
    s = patch(k, FURROW)
    for r in range(12):
        x = -s * 0.92 + s * 1.84 * r / 11
        k.rod((x, s * 0.94, -1), (x, -s * 0.94, -1), 7.5, 7.5, k.shade(tuple(c * 1.12 for c in FURROW), 0.06), None, 8, 0.95)


def orchard(k):
    s = patch(k, ck.rgb("b9a05e"), 0.47)
    for y in (0.52, -0.52):
        for x in (-0.55, 0.5):
            dress.olive(k, Vector((x * s, y * s, 2)), k.rng.uniform(74, 88), k.shade(ck.rgb("97a26e"), 0.05))


def at(k, x, y, scale, turn=0.0):
    """Puts the kit's frame at map px (x, y) of the picture, for the camp's house parts."""
    k.frame = Matrix.Translation(spot(x, y)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(scale, 4)


def yard(k, r=0.46, col=ck.rgb("d3ae7c")):
    s = TILE * r
    pts = [(math.cos(math.tau * i / 40) * s * (1 + 0.07 * math.sin(i * 0.9) + 0.03 * math.sin(i * 2.3)), math.sin(math.tau * i / 40) * s * (1 + 0.07 * math.cos(i * 0.7))) for i in range(40)]
    k.prism(pts, -2, 1.2, tuple(c * 0.85 for c in col), None, 0.8, top=col)


def tiled(k, x, y, w, l, h, ridge, scale=0.5, turn=0.0, wall=None):
    keep = ck.PLASTER
    if wall:
        ck.PLASTER = wall
    at(k, x, y, scale, turn)
    k.gable_house(w, l, h, ridge)
    k.window("right", l * 0.3, h * 0.45)
    k.window("right", l * 0.75, h * 0.45)
    houses.plank_door(k, "front", -w * 0.5, 40, 72)
    k.frame = Matrix.Identity(4)
    ck.PLASTER = keep


def terrace_house(k, x, y, w, l, h, scale=0.5, turn=0.0, col=OCHRE_WALL):
    at(k, x, y, scale, turn)
    houses.flat_block(k, w, l, h, deck=False, col=col)
    houses.plank_door(k, "front", -w * 0.5, 38, 68)
    k.window("right", l * 0.5, h * 0.55, 18, 22)
    k.frame = Matrix.Identity(4)


def farm_tiled(k):
    yard(k)
    oak(k, spot(-26, -12), 118)
    tiled(k, 12, 4, 150, 200, 96, 52)
    k.dry_wall([spot(-34, 4), spot(-20, 14), spot(-4, 19)], 3, 9, 14, 20)
    dress.stack(k, spot(-16, 1), 20, 36)
    k.barrel(spot(17, 9), 8, 18)


def farm_flat(k):
    yard(k)
    palm(k, spot(27, -8), 130)
    terrace_house(k, -2, -4, 160, 130, 84)
    terrace_house(k, 14, 9, 90, 100, 60, 0.5, 0, ck.rgb("d9bb8d"))
    k.dry_wall([spot(-36, 0), spot(-22, 12), spot(-6, 18)], 3, 9, 14, 20)
    houses.jar(k, spot(-12, 8), 8)
    houses.jar(k, spot(-17, 9), 6)


def farm_white(k):
    yard(k)
    slim(k, spot(-30, -8), 150, CYPRESS, 0.11)
    tiled(k, 6, 2, 170, 160, 90, 46, 0.5, 0, LIMEWASH)
    at(k, 22, 10, 0.5)
    k.box(-70, 0, 0, 80, 0, 52, LIMEWASH, None, 0.7)
    houses.shed_roof(k, -76, 8, -6, 86, 56, 74)
    k.frame = Matrix.Identity(4)
    dress.pear(k, spot(-27, 9), 44)


def shrine(k):
    """A small whitewashed domed tomb of a local saint, alone in the country, a carob tree by it and a low wall round it."""
    yard(k, 0.44, ck.rgb("d8b98a"))
    oak(k, spot(27, -7), 110, ck.rgb("768a49"), 1.15)
    k.box(-44, 44, -44, 44, 0, 66, LIMEWASH, None, 0.7)
    k.box(-48, 48, -48, 48, 64, 71, ck.rgb("f4eee2"), None, 0.7)
    k.lathe(Vector((0, 0, 71)), [(33, 0, None), (33, 9, LIMEWASH), (34, 14, LIMEWASH)] + [(34 * math.cos(math.radians(a)), 14 + 33 * math.sin(math.radians(a)), ck.rgb("f4eee2")) for a in range(9, 88, 9)] + [(0.1, 47.2, LIMEWASH)], LIMEWASH, sides=26, tex=0.5)
    k.rod((0, 0, 116), (0, 0, 130), 1.6, 1.0, ck.rgb("b08a3c"), None, 6)
    for x, y in ((-44, -44), (44, -44), (44, 44), (-44, 44)):
        k.lathe(Vector((x, y, 71)), [(6, 0, None), (6, 6, LIMEWASH), (0.1, 17, LIMEWASH)], LIMEWASH, sides=8, tex=0.4)
    k.frame = Matrix.Translation(Vector((44, -44, 0)))
    houses.plank_door(k, "front", -44, 26, 46, ck.rgb("4f7f63"))
    k.frame = Matrix.Identity(4)
    k.dry_wall([spot(-36, -2), spot(-24, 14), spot(-6, 20)], 2, 9, 13, 20, ck.rgb("c4ae8c"))


def well(k):
    yard(k, 0.24)
    dress.well(k, spot(0, 0))
    houses.jar(k, spot(-13, 4), 7)
    houses.jar(k, spot(12, 5), 6)


def hay(k):
    for x, y, r, h in ((-14, -3, 23, 40), (10, -6, 26, 46), (2, 7, 19, 33)):
        dress.stack(k, spot(x, y), r, h)


def flock(k):
    for i in range(9):
        a = i * 2.4
        r = 5 + 4.2 * math.sqrt(i) * 2.2
        p = spot(math.cos(a) * r, math.sin(a) * r * 0.42) + UPWARD * 11
        turn = k.rng.uniform(-50, 60)
        col = k.shade(WOOL if i % 5 else ck.rgb("8a6f58"), 0.05)
        k.stone(p, (25, 15, 16), turn, col, jitter=0.08, round_=1.0, tex=0.6)
        d = Vector((math.cos(math.radians(turn)), math.sin(math.radians(turn)), 0))
        k.stone(p + d * 14 + UPWARD * 4, (9, 7, 8), turn, ck.rgb("5a4738"), jitter=0.05, round_=1.0, tex=0.3)
        for s in (-1, 1):
            for e in (-1, 1):
                f = p + d * 7 * e + d.cross(UPWARD) * 4 * s
                k.rod((f.x, f.y, 0), (f.x, f.y, 8), 1.4, 1.4, ck.rgb("5a4738"), ck.THIN, 5)


def ruin(k):
    """Old columns and dressed stones, half buried: the country is older than its rulers."""
    for x, y, h in ((-15, -4, 74), (0, -8, 92), (14, -5, 40)):
        p = spot(x, y)
        k.box(p.x - 14, p.x + 14, p.y - 14, p.y + 14, 0, 9, ck.rgb("cdb893"), None, 0.8)
        k.lathe(p + UPWARD * 9, [(9.5, 0, None), (9, h * 0.5, ck.rgb("dcc9a6")), (8, h, ck.rgb("dcc9a6"))], ck.rgb("dcc9a6"), sides=14, tex=0.9)
        if h > 60:
            k.box(p.x - 12, p.x + 12, p.y - 12, p.y + 12, h + 9, h + 17, ck.rgb("dcc9a6"), None, 0.8)
    a, b = spot(-20, 7), spot(2, 9)
    k.rod(a + UPWARD * 7, b + UPWARD * 7, 8.5, 8.5, ck.rgb("d3bf9b"), None, 14, 0.9)
    k.stone(spot(16, 7) + UPWARD * 6, (26, 17, 13), 20, ck.rgb("cdb893"))


def boat(k, sail):
    """A fishing boat with a lateen sail."""
    ink = k.ink()
    n = 13
    rows = []
    for z, wide, long in ((0, 0.55, 0.86), (9, 0.9, 0.95), (17, 1.0, 1.0)):
        row = []
        for side in (1, -1):
            for i in range(n):
                t = i / (n - 1) * 2 - 1
                row.append(Vector((t * 52 * long * side, side * 15 * wide * (1 - abs(t) ** 2.4), z + 7 * abs(t) ** 3 * (z > 5))))
        rows.append(row)
    pts = [p for r in rows for p in r]
    m = 2 * n
    for r, col in ((0, ck.rgb("3f6f86")), (1, ck.rgb("ece2cc"))):
        k.mesh(pts, [[r * m + i, r * m + (i + 1) % m, (r + 1) * m + (i + 1) % m, (r + 1) * m + i] for i in range(m)], col, ink, 0.6)
    k.mesh([p - UPWARD * 5 for p in rows[2]], [list(range(m))], ck.rgb("8a6446"), None, 0.8)
    k.rod((6, 0, 6), (6, 0, 92), 2.0, 1.5, ck.WOOD, None, 7)
    k.rod((-34, 0, 28), (44, 0, 116), 1.7, 1.2, ck.WOOD, None, 6)
    k.canvas([Vector((-34, 0, 28)), Vector((-30, -10, 24)), Vector((40, -14, 40)), Vector((44, 0, 116))], sag=-9, col=sail)


PROPS = {
    "pines_1": grove(cedar, [(-24, 2, 62), (0, -7, 80), (21, 1, 66), (4, 8, 56)]),
    "pines_2": grove(cedar, [(-17, -6, 74), (13, -5, 84), (-3, 6, 62)]),
    "pines_3": grove(cedar, [(-28, -2, 58), (-9, -9, 76), (12, -8, 70), (28, 0, 60), (-12, 8, 64), (12, 9, 58)]),
    "pines_4": grove(cedar, [(-14, 1, 70), (12, -3, 60)]),
    "pine_1": grove(cedar, [(0, 0, 78)]),
    "pine_2": grove(cedar, [(0, 0, 62)]),
    "pine_3": grove(cedar, [(0, 0, 50)]),
    "oaks_1": grove(oak, [(-22, -2, 52), (4, -8, 60), (22, 2, 50), (-3, 8, 46)]),
    "oaks_2": grove(oak, [(-14, -4, 58), (14, 0, 52)]),
    "oaks_3": mixed([(-22, 0, 50, oak), (0, -8, 76, cedar), (20, -2, 54, oak), (4, 8, 44, oak)]),
    "oak_1": grove(oak, [(0, 0, 58)]),
    "oak_2": grove(oak, [(0, 0, 48), (13, 4, 30)]),
    "olives_1": grove(dress.olive, [(-22, -3, 40), (4, -9, 42), (22, 3, 39), (-4, 8, 38)]),
    "olives_2": grove(dress.olive, [(-13, 0, 42), (14, -2, 38)]),
    "olive_1": grove(dress.olive, [(0, 0, 42)]),
    "olive_2": grove(dress.olive, [(0, 0, 36)]),
    "palms_1": grove(palm, [(-15, -3, 72), (9, -7, 86), (16, 5, 62)]),
    "palms_2": grove(palm, [(-8, 0, 80), (9, 3, 60)]),
    "palms_3": grove(palm, [(-24, 0, 66), (-6, -8, 84), (12, -5, 74), (25, 3, 60), (0, 8, 64)]),
    "palm_1": grove(palm, [(0, 0, 78)]),
    "poplars_1": grove(slim, [(-17, -3, 74), (-3, -5, 88), (11, -1, 78), (22, 3, 64)], POPLAR, 0.115),
    "poplars_2": grove(slim, [(-6, -2, 82), (7, 2, 68)], POPLAR, 0.115),
    "cypress_1": grove(slim, [(-6, -1, 74), (6, 2, 62)], CYPRESS, 0.10),
    "bush_1": bushes([(-8, 0, 9), (5, -2, 11), (3, 5, 7)]),
    "bush_2": bushes([(0, 0, 11)], None, ck.rgb("9aa35c")),
    "bush_3": bushes([(-6, -1, 9), (7, 1, 8)], None, ck.rgb("a59f5e")),
    "oleander_1": bushes([(-9, 0, 9), (4, -3, 11), (8, 4, 8)], OLEANDER, ck.rgb("7f9152")),
    "oleander_2": bushes([(0, 0, 10)], OLEANDER, ck.rgb("7f9152")),
    "reeds_1": reeds,
    "reeds_2": reeds,
    "pear_1": lambda k: [dress.pear(k, spot(x, y), h) for x, y, h in ((-8, -2, 56), (8, 2, 44))],
    "pear_2": lambda k: dress.pear(k, spot(0, 0), 50),
    "tuft_1": tufts([(-8, 0, WHEAT), (6, -3, STRAW), (3, 5, REED)]),
    "tuft_2": tufts([(-5, -1, REED), (6, 2, STRAW)]),
    "tuft_3": tufts([(0, 0, STRAW)]),
    "rocks_1": boulders([(-9, 0, 26, 17, "c0946a"), (10, 3, 17, 11, "cda679"), (1, 7, 10, 6, "b58a62")]),
    "rocks_2": boulders([(0, 0, 32, 23, "bb8d64"), (15, 5, 13, 8, "cda679")]),
    "rocks_3": boulders([(-5, 0, 18, 11, "c8a27a"), (7, 2, 13, 9, "b58a62")]),
    "rocks_4": boulders([(-13, -2, 24, 26, "b98a60"), (7, -4, 28, 19, "caa277"), (-2, 6, 17, 10, "c0946a"), (17, 6, 11, 7, "b58a62")]),
    "crag_1": crag([(-13, -3, 40, 48), (10, -4, 44, 66), (22, 6, 30, 26), (-4, 8, 32, 24)]),
    "crag_2": crag([(4, -4, 52, 54), (-19, 3, 34, 32), (14, 8, 30, 20)]),
    "crag_3": crag([(-20, -5, 40, 54), (6, -9, 50, 84), (27, 0, 36, 46), (-6, 8, 36, 30)]),
    "crag_4": crag([(0, 0, 40, 34), (15, 6, 24, 17)]),
    "wheat_1": wheat,
    "wheat_2": lambda k: wheat(k, ck.rgb("d6bd62")),
    "wheat_3": lambda k: wheat(k, WHEAT, 0.42),
    "garden_1": lambda k: rows_of(k, ck.rgb("8fae52"), 7, 9, 8),
    "garden_2": lambda k: rows_of(k, ck.rgb("a3b45a"), 6, 11, 14),
    "plough_1": plough,
    "orchard_1": orchard,
    "farm_1": farm_tiled,
    "farm_2": farm_flat,
    "farm_3": farm_white,
    "shrine_1": shrine,
    "well_1": well,
    "hay_1": hay,
    "flock_1": flock,
    "flock_2": flock,
    "ruin_1": ruin,
    "boat_1": lambda k: boat(k, ck.rgb("eadfc6")),
    "boat_2": lambda k: boat(k, ck.rgb("cf8f5a")),
}

# How heavy the ink is on small things, where the usual line would fill them in.
INK = {"tuft": 0.45, "reeds": 0.6, "flock": 0.7, "bush": 0.8, "oleander": 0.8, "pear": 0.75, "wheat": 0.7}


def _desert():
    import world_sights
    return world_sights.DESERT


PROPS.update(_desert())
