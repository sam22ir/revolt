"""The army's posts in three sizes and the players' camps in four, for the world map: a target's strength, and how far a camp has come, show
before any number is read. Same scale and parts as world_places.py, and the same rule: no flag, emblem or person on a colonial post.

  patrol_1..3, convoy_1..3, outpost_1..3    levels 1-5, 6-10, 11-15
  garrison_1..3                             the forts of levels 5, 10 and 15; the last one is the largest thing the army has built
  base_1..4                                 a camp by its command post: levels 1-3, 4-6, 7-9, 10
"""

import math

from mathutils import Matrix, Vector

import camp_dress as dress
import camp_houses as houses
import camp_kit as ck
import camp_still as still
import world_places as pl
import world_props as wp
from world_places import CONCRETE, KHAKI, PALE, bags, block, crates, done, earth, fire, pennant, put, ring, tent, timber_tower, wire
from world_props import TILE, UPWARD, spot, terrace_house, tiled

OLIVE, OLIVE_DARK, RUBBER, GLASS = ck.rgb("7c7a50"), ck.rgb("5f5e40"), ck.rgb("3b3530"), ck.rgb("8fa6a4")
ROOF, FORT = ck.rgb("9a5a43"), ck.rgb("b9a27c")
SCRAPED = ck.rgb("b9a184")


def mast(k, at, h=150.0, w=9.0):
    """A lattice radio mast."""
    at = Vector(at)
    for dx, dy in ((-w, -w), (w, -w), (0, w * 1.1)):
        k.rod(at + Vector((dx, dy, 0)), at + UPWARD * h, 1.8, 1.1, ck.SHADE, None, 5)
    n = max(2, round(h / 34))
    for i in range(n):
        z, z1 = h * (0.12 + 0.72 * i / n), h * (0.12 + 0.72 * (i + 1) / n)
        s, t = w * (1 - z / h), w * (1 - z1 / h)
        k.rod(at + Vector((-s, -s, z)), at + Vector((t, -t, z1)), 0.9, 0.9, ck.SHADE, None, 4)
        k.rod(at + Vector((s, -s, z)), at + Vector((0, t, z1)), 0.9, 0.9, ck.SHADE, None, 4)


def truck(k, x, y, turn, cover=KHAKI, scale=1.0):
    """An army truck: bonnet, cab, and a tarpaulin over its load."""
    put(k, x, y, turn, scale)
    for a in (-27, -13, 25):
        for s in (-1, 1):
            k.rod((a, s * 9.5, 7), (a, s * 13.5, 7), 7, 7, RUBBER, None, 12, 0.4)
            k.rod((a, s * 13.4, 7), (a, s * 14.2, 7), 3, 3, OLIVE, None, 8, 0.2)
    k.box(-38, 36, -10, 10, 8, 13, OLIVE_DARK, None, 0.5)
    k.box(20, 38, -9, 9, 13, 24, OLIVE, None, 0.5)
    k.box(38, 39, -7, 7, 14, 22, OLIVE_DARK, None, 0.3)
    k.box(6, 20, -11, 11, 13, 36, OLIVE, None, 0.5)
    k.box(20, 20.8, -9, 9, 26, 34, GLASS, None, 0.2)
    for s in (-1, 1):
        k.box(9, 17, s * 11.4 - 0.4, s * 11.4 + 0.4, 25, 33, GLASS, None, 0.2)
    k.box(-39, 4, -13, 13, 13, 20, OLIVE, None, 0.6)
    n, ink = 9, k.ink()
    pts = []
    for a in (-38, 3):
        for i in range(n):
            t = math.pi * i / (n - 1)
            pts.append((a, math.cos(t) * 12.6, 20 + (math.sin(t) ** 0.55) * 21))
    k.mesh(pts, [[i, i + 1, n + i + 1, n + i] for i in range(n - 1)] + [list(range(n))[::-1], [n + i for i in range(n)]], k.shade(cover, 0.05), ink, 0.8)
    done(k)


def armoured(k, x, y, turn, scale=1.0):
    """A small armoured car."""
    put(k, x, y, turn, scale)
    for a in (-17, 17):
        for s in (-1, 1):
            k.rod((a, s * 9, 8), (a, s * 13.5, 8), 8, 8, RUBBER, None, 12, 0.4)
    k.prism([(-28, -11), (22, -11), (31, -6), (31, 6), (22, 11), (-28, 11)], 9, 24, OLIVE, None, 0.6)
    k.lathe(Vector((-3, 0, 24)), [(11, 0, None), (9.5, 10, OLIVE), (0.1, 11, OLIVE)], OLIVE, sides=12, tex=0.4)
    k.rod((6, 0, 30), (32, 0, 32), 1.4, 1.2, ck.DARK, None, 6)
    done(k)


def searchlight(k, at):
    at = Vector(at)
    k.rod(at, at + UPWARD * 11, 2.0, 1.6, ck.IRON, None, 6)
    k.rod(at + Vector((0, 4, 14)), at + Vector((0, -5, 12)), 6.5, 7.5, ck.IRON, None, 12)
    k.rod(at + Vector((0, -5, 12)), at + Vector((0, -5.8, 11.9)), 6.4, 6.4, ck.rgb("f3e6b4"), None, 12, 0.1)


# ---- Posts.

def patrol_1(k):
    pl.patrol(k)


def patrol_2(k):
    earth(k, TILE * 0.62, ck.rgb("bfa581"), 0.08)
    for x, y, turn, col in ((-32, -9, 10, KHAKI), (-6, -20, 6, ck.rgb("978f6a")), (22, -19, -84, KHAKI), (40, -4, 84, ck.rgb("978f6a"))):
        tent(k, x, y, turn, 0.82, col)
    timber_tower(k, 8, -8, 92, 22)
    fire(k, -4, 7, 0.9)
    truck(k, 24, 9, -152, KHAKI, 0.95)
    bags(k, [(-52, 2), (-36, 13), (-20, 21)], 2)
    bags(k, [(-2, 25), (16, 21)], 2)
    crates(k, [(-30, 4, 0), (-25, 6, 0), (-28, 4, 1)], 14)
    for x, y in ((-40, -1), (-36, 1)):
        k.barrel(spot(x, y), 8, 18)


def patrol_3(k):
    earth(k, TILE * 0.86, ck.rgb("bba07b"), 0.06)
    for x, y, turn, col in ((-54, -9, 10, KHAKI), (-30, -21, 10, ck.rgb("978f6a")), (-6, -32, 10, KHAKI), (22, -31, -84, KHAKI), (44, -19, -84, ck.rgb("978f6a")), (62, -4, 84, KHAKI)):
        tent(k, x, y, turn, 0.86, col)
    mast(k, spot(10, -20), 150)
    tent(k, 6, -8, 10, 1.05, ck.rgb("8d8763"))
    timber_tower(k, -34, 3, 118, 26)
    timber_tower(k, 46, 5, 104, 24)
    fire(k, -10, 11, 1.0)
    truck(k, 20, 15, -152)
    truck(k, 38, 20 - 6, -152, ck.rgb("978f6a"))
    bags(k, [(-74, 2), (-50, 15), (-26, 26), (-10, 33)], 3)
    bags(k, [(12, 33), (36, 22), (60, 10)], 3)
    wire(k, [(-84, 3), (-46, 23), (-8, 41)])
    wire(k, [(12, 41), (48, 24), (84, 6)])
    crates(k, [(-20, 5, 0), (-15, 7, 0), (-18, 5, 1), (-24, 8, 0)], 15)


def convoy_1(k):
    pl.convoy(k)


def convoy_2(k):
    earth(k, TILE * 0.64, ck.rgb("bfa581"), 0.08)
    truck(k, -26, -12, 28, KHAKI, 1.12)
    truck(k, 14, -18, 28, ck.rgb("978f6a"), 1.12)
    dress.cart(k, spot(40, -2), 14)
    p = spot(8, 9)
    for i in range(3):
        for j in range(2):
            still.crate(k, p + Vector((i * 21 - 31, j * 21 - 21, 0)), (20, 20, 20), 0)
    k.canvas([p + Vector((-46, -34, 21)), p + Vector((26, -34, 21)), p + Vector((26, 18, 23)), p + Vector((-46, 18, 23))], sag=-4, col=KHAKI)
    for x, y in ((-34, 7), (-30, 9), (-34, 10), (-26, 11)):
        k.barrel(spot(x, y), 8.5, 20)
    houses.sack_pile(k, spot(28, 14), 7)
    bags(k, [(-52, 2), (-38, 13), (-22, 21)], 2)
    bags(k, [(2, 26), (20, 21)], 2)


def convoy_3(k):
    earth(k, TILE * 0.88, ck.rgb("bba07b"), 0.06)
    for x, y, col in ((-48, -14, KHAKI), (-14, -30, ck.rgb("978f6a")), (22, -36, KHAKI)):
        truck(k, x, y, 28, col, 1.22)
    for x, y, col in ((-8, -6, KHAKI), (28, -14, ck.rgb("978f6a"))):
        truck(k, x, y, 28, col, 1.22)
    armoured(k, -46, 12, 28, 1.2)
    armoured(k, 60, -5, 28, 1.2)
    timber_tower(k, 48, -18, 104, 24)
    for x, y in ((6, 15), (30, 6)):
        p = spot(x, y)
        for i in range(2):
            for j in range(3):
                still.crate(k, p + Vector((i * 21 - 21, j * 21 - 31, 0)), (20, 20, 20), 0)
        k.canvas([p + Vector((-36, -46, 21)), p + Vector((14, -46, 21)), p + Vector((14, 26, 23)), p + Vector((-36, 26, 23))], sag=-4, col=KHAKI)
    for i in range(7):
        k.barrel(spot(-22 + (i % 4) * 5, 16 + (i // 4) * 4 + (i % 4) * 1.2), 8.5, 20)
    bags(k, [(-74, 4), (-48, 19), (-22, 32)], 3)
    bags(k, [(8, 36), (34, 24), (58, 12)], 3)
    wire(k, [(-84, 5), (-46, 25), (-8, 43)])
    wire(k, [(14, 41), (50, 23), (84, 6)])


def outpost_1(k):
    pl.outpost(k)


def outpost_2(k):
    earth(k, TILE * 0.70, SCRAPED, 0.06)
    block(k, -20, -14, 38, 34, 50)
    block(k, 26, -12, 34, 40, 46)
    timber_tower(k, 2, -20, 142, 30)
    searchlight(k, spot(2, -20) + UPWARD * 140 + Vector((16, -16, 0)))
    tent(k, 44, 6, 80, 0.66, KHAKI)
    truck(k, 8, 3, -152, KHAKI, 0.9)
    bags(k, [(-46, 3), (-30, 13), (-12, 22)], 3)
    bags(k, [(6, 23), (24, 16), (38, 11)], 3)
    for off in (0, 8):
        wire(k, [(-66, -3 + off), (-36, 13 + off), (-6, 28 + off * 0.8)])
        wire(k, [(8, 28 + off * 0.8), (38, 13 + off), (66, -3 + off)])
    crates(k, [(-24, 6, 0), (-19, 8, 0), (-22, 6, 1)], 15)
    k.barrel(spot(-36, 3), 8, 19)


def outpost_3(k):
    earth(k, TILE * 0.92, ck.rgb("ae9779"), 0.05)
    block(k, -46, -14, 42, 38, 52)
    block(k, 48, -14, 38, 44, 50)
    # The stone keep in the middle, two floors, with a light on its roof.
    p = spot(0, -20)
    k.box(p.x - 58, p.x + 58, p.y - 46, p.y + 46, 0, 78, FORT, None, 0.9)
    k.box(p.x - 63, p.x + 63, p.y - 51, p.y + 51, 78, 86, PALE, None, 0.8)
    k.box(p.x - 34, p.x + 34, p.y - 26, p.y + 26, 86, 122, CONCRETE, None, 0.9)
    k.box(p.x - 39, p.x + 39, p.y - 31, p.y + 31, 122, 130, PALE, None, 0.8)
    for i in (-0.6, -0.2, 0.2, 0.6):
        k.box(p.x + i * 58 - 6, p.x + i * 58 + 6, p.y - 47, p.y - 45, 44, 58, ck.DARK, None, 0.1)
        k.box(p.x + 57, p.x + 59, p.y + i * 46 - 5, p.y + i * 46 + 5, 44, 58, ck.DARK, None, 0.1)
        k.box(p.x + i * 34 - 5, p.x + i * 34 + 5, p.y - 27, p.y - 25, 104, 111, ck.DARK, None, 0.1)
    k.box(p.x - 12, p.x + 12, p.y - 48, p.y - 45, 0, 34, ck.WOOD, None, 0.7)
    mast(k, p + Vector((-14, 10, 130)), 96, 7)
    searchlight(k, p + Vector((20, -14, 130)))
    timber_tower(k, -72, 0, 124, 26)
    timber_tower(k, 74, 0, 124, 26)
    truck(k, -14, 10, -152)
    armoured(k, 20, 12, -152)
    tent(k, 44, 9, 82, 0.8, KHAKI)
    bags(k, [(-74, 9), (-46, 23), (-18, 36)], 4)
    bags(k, [(14, 36), (42, 22), (70, 9)], 4)
    for off in (0, 8):
        wire(k, [(-92, 4 + off), (-48, 27 + off), (-8, 47 + off * 0.6)], 26)
        wire(k, [(12, 46 + off * 0.6), (50, 27 + off), (92, 4 + off)], 26)
    crates(k, [(-34, 9, 0), (-29, 11, 0), (-32, 9, 1), (-38, 12, 0)], 15)


def fort(k, side, wall_h, tower_h, tower_r, blocks, plinth=0.0, extra=None, slits=1):
    """A walled fort: far walls, what stands in the yard, then the near walls, lower, so the yard shows over them."""
    def tower(cx, cy, h=tower_h, r=tower_r):
        k.box(cx - r - 3, cx + r + 3, cy - r - 3, cy + r + 3, 0, plinth + 10, ck.rgb("a18c69"), None, 1.0)
        k.prism([(cx - r, cy - r), (cx + r, cy - r), (cx + r, cy + r), (cx - r, cy + r)], plinth, h, FORT, None, 0.9, top=PALE)
        n = max(3, round(r / 7))
        for i in range(n):
            d = -r + 5 + (2 * r - 10) * i / (n - 1)
            for q in (-r + 5, r - 5):
                k.box(cx + d - 4.5, cx + d + 4.5, cy + q - 5, cy + q + 5, h, h + 11, FORT, None, 0.8)
                k.box(cx + q - 5, cx + q + 5, cy + d - 4.5, cy + d + 4.5, h, h + 11, FORT, None, 0.8)
        for s in range(slits):
            z = plinth + (h - plinth) * (0.45 + 0.28 * s)
            k.box(cx - 4, cx + 4, cy - r - 1.2, cy - r + 0.4, z, z + 16, ck.DARK, None, 0.1)
            k.box(cx + r - 0.4, cx + r + 1.2, cy - 4, cy + 4, z, z + 16, ck.DARK, None, 0.1)

    def curtain(x0, y0, x1, y1, h=wall_h):
        k.box(min(x0, x1) - 8, max(x0, x1) + 8, min(y0, y1) - 8, max(y0, y1) + 8, 0, h, FORT, None, 0.9)
        n = max(1, round(max(abs(x1 - x0), abs(y1 - y0)) / 24))
        for i in range(n):
            x, y = x0 + (x1 - x0) * (i + 0.5) / n, y0 + (y1 - y0) * (i + 0.5) / n
            k.box(x - 7, x + 7, y - 7, y + 7, h, h + 9, FORT, None, 0.8)
    near = wall_h * 0.78
    curtain(-side, side, side, side)
    curtain(-side, -side, -side, side)
    tower(-side, side)
    for fx, fy, w, l, h, roof in blocks:
        x, y = side * fx, side * fy
        k.box(x - w / 2, x + w / 2, y - l / 2, y + l / 2, 0, h, CONCRETE, None, 0.9)
        if roof:
            r = min(w, l) / 2 + 5
            if w >= l:
                pts = [(x - w / 2 - 5, y - r, h), (x + w / 2 + 5, y - r, h), (x + w / 2 + 5, y + r, h), (x - w / 2 - 5, y + r, h), (x - w / 2 - 5, y, h + r * 0.72), (x + w / 2 + 5, y, h + r * 0.72)]
                faces = [[0, 1, 5, 4], [2, 3, 4, 5], [1, 2, 5], [3, 0, 4]]
            else:
                pts = [(x - r, y - l / 2 - 5, h), (x + r, y - l / 2 - 5, h), (x + r, y + l / 2 + 5, h), (x - r, y + l / 2 + 5, h), (x, y - l / 2 - 5, h + r * 0.72), (x, y + l / 2 + 5, h + r * 0.72)]
                faces = [[1, 2, 5, 4], [3, 0, 4, 5], [0, 1, 4], [2, 3, 5]]
            k.mesh(pts, faces, k.shade(ROOF, 0.05), None, 1.0)
        else:
            k.box(x - w / 2 - 4, x + w / 2 + 4, y - l / 2 - 4, y + l / 2 + 4, h, h + 6, ROOF, None, 0.8)
        for floor in range(max(1, round(h / 46))):
            z = 18 + floor * 40
            for i in range(max(2, round(w / 28))):
                a = x - w / 2 + w * (i + 0.5) / max(2, round(w / 28))
                k.box(a - 5, a + 5, y - l / 2 - 1, y - l / 2 + 1, z, z + 16, ck.DARK, None, 0.1)
            for i in range(max(2, round(l / 28))):
                a = y - l / 2 + l * (i + 0.5) / max(2, round(l / 28))
                k.box(x + w / 2 - 1, x + w / 2 + 1, a - 5, a + 5, z, z + 16, ck.DARK, None, 0.1)
    if extra:
        extra()
    tower(side, side)
    tower(-side, -side)
    # The gate stands in the wall that faces the road.
    curtain(-side, -side, -34, -side, near)
    curtain(34, -side, side, -side, near)
    curtain(side, -side, side, side, near)
    for x in (-34, 34):
        k.box(x - 14, x + 14, -side - 15, -side + 15, 0, wall_h + 18, FORT, None, 0.9)
        k.box(x - 17, x + 17, -side - 18, -side + 18, wall_h + 18, wall_h + 25, PALE, None, 0.8)
    k.box(-21, 21, -side - 3, -side + 3, 0, near + 4, ck.WOOD, None, 0.7)
    for z in (0.25, 0.7):
        k.box(-21, 21, -side - 4.4, -side - 3, near * z, near * z + 4, ck.DARK, None, 0.2)
    tower(side, -side)


def garrison_1(k):
    """Level 5: a small square fort with a single block and a mast."""
    earth(k, TILE * 0.72, ck.rgb("b39c80"), 0.05)
    side = TILE * 0.42

    def yard():
        mast(k, (-side * 0.3, side * 0.42, 58), 104)
        houses.ridge_tent(k, Vector((side * 0.1, -side * 0.2, 0)), 12, 0.62)
        k.barrel(Vector((side * 0.62, -side * 0.45, 0)), 8, 19)
    fort(k, side, 42, 66, 19, [(-0.25, 0.42, 96, 44, 52, False)], extra=yard)
    wire(k, [(-60, 2), (-32, 17), (-12, 27)])
    wire(k, [(14, 27), (36, 16), (60, 3)])


def garrison_2(k):
    """Level 10: tiled barracks round a yard, stronger walls, a light on the tower."""
    earth(k, TILE * 1.02, ck.rgb("b39c80"), 0.05)
    side = TILE * 0.66

    def yard():
        mast(k, (-side * 0.62, side * 0.15, 0), 200, 10)
        truck(k, 0, 6, -152)
        for x, y in ((side * 0.30, -side * 0.40), (side * 0.42, -side * 0.38), (side * 0.36, -side * 0.28)):
            still.crate(k, Vector((x, y, 0)), (19, 19, 19), k.rng.uniform(-12, 12))
        houses.ridge_tent(k, Vector((-side * 0.45, -side * 0.45, 0)), 12, 0.8)
    fort(k, side, 58, 98, 25, [(-0.10, 0.52, 150, 56, 62, True), (0.56, 0.16, 54, 110, 58, True)], extra=yard)
    searchlight(k, (side - 4, -side + 4, 98))
    bags(k, [(-26, 43), (-10, 50)], 3)
    for off in (0, 8):
        wire(k, [(-92, 4 + off), (-50, 27 + off), (-16, 45 + off * 0.6)], 26)
        wire(k, [(20, 44 + off * 0.6), (54, 26 + off), (92, 4 + off)], 26)


def garrison_3(k):
    """Level 15, the last of the ladder: a citadel on a stone footing, with a keep, six barracks and lights on its towers."""
    earth(k, TILE * 1.50, ck.rgb("a8906f"), 0.04)
    side = TILE * 1.00

    def yard():
        # The keep.
        x, y = -side * 0.10, side * 0.30
        k.box(x - 62, x + 62, y - 56, y + 56, 0, 150, FORT, None, 0.9)
        k.box(x - 68, x + 68, y - 62, y + 62, 150, 160, PALE, None, 0.8)
        for i in range(6):
            d = -58 + 116 * i / 5
            for q in (-58, 58):
                k.box(x + d - 6, x + d + 6, y + q - 6, y + q + 2, 160, 174, FORT, None, 0.8)
                k.box(x + q - 2, x + q + 6, y + d * 0.9 - 6, y + d * 0.9 + 6, 160, 174, FORT, None, 0.8)
        for z in (50, 104):
            for i in (-0.6, -0.2, 0.2, 0.6):
                k.box(x + i * 60 - 5, x + i * 60 + 5, y - 57.4, y - 55, z, z + 22, ck.DARK, None, 0.1)
                k.box(x + 61, x + 63.4, y + i * 54 - 5, y + i * 54 + 5, z, z + 22, ck.DARK, None, 0.1)
        mast(k, (x - 14, y + 14, 160), 170, 12)
        searchlight(k, (x + 40, y - 36, 160))
        truck(k, -6, 14, -152, KHAKI, 1.1)
        truck(k, 16, 22, -152, ck.rgb("978f6a"), 1.1)
        armoured(k, -36, 20, -152, 1.2)
        for i in range(8):
            still.crate(k, Vector((side * 0.52 + (i % 3) * 21, -side * 0.58 + (i // 3 % 2) * 21, 20 * (i // 6))), (19, 19, 19), 0)
    fort(k, side, 74, 138, 34, [(-0.62, 0.62, 62, 100, 66, True), (0.42, 0.68, 150, 58, 70, True), (0.68, 0.10, 58, 130, 66, True), (-0.66, -0.12, 58, 112, 60, True), (-0.42, -0.62, 104, 46, 48, False)], plinth=22, extra=yard, slits=2)
    for x, y in ((side, -side), (-side, side), (side, side)):
        searchlight(k, (x - 4, y - 8, 138))
    bags(k, [(-48, 66), (-22, 79)], 4)
    bags(k, [(24, 78), (50, 65)], 4)
    for off in (0, 9):
        wire(k, [(-140, 5 + off), (-90, 31 + off), (-26, 65 + off * 0.8 + 18)], 28)
        wire(k, [(28, 82 + off * 0.8), (88, 32 + off), (140, 5 + off)], 28)


# ---- Camps. Two tiles by two, the gate at the bottom corner of the wall.

def gate(k, y=41, h=50, half=13, w=11, cap=ck.QUOIN):
    for x in (-half, half):
        p = spot(x, y)
        k.box(p.x - w, p.x + w, p.y - w, p.y + w, 0, h, k.shade(ck.STONE, 0.05), None, 0.9)
        k.box(p.x - w - 2, p.x + w + 2, p.y - w - 2, p.y + w + 2, h, h + 6, cap, None, 0.8)


def base_1(k):
    """A hiding place: one stone house, tents, a low wall not yet closed."""
    earth(k, TILE * 0.88, ck.rgb("d6b17f"))
    ring(k, [(-13, 41), (-50, 23)], 2, 10, 17, 24)
    ring(k, [(-84, 2), (-60, -13)], 2, 10, 17, 24)
    ring(k, [(13, 41), (46, 24), (70, 11)], 2, 10, 17, 24)
    gate(k, 41, 34, 13, 10)
    wp.cedar(k, spot(-40, -23), 170)
    wp.cedar(k, spot(-58, -12), 140)
    wp.cedar(k, spot(-22, -31), 128)
    wp.oak(k, spot(58, -8), 118)
    terrace_house(k, 6, -13, 180, 150, 88, 0.6)
    tent(k, -38, 4, -8, 0.92)
    tent(k, -16, 15, 6, 0.80, ck.rgb("b9a67d"))
    tent(k, 34, 10, 84, 0.86)
    fire(k, 8, 20)
    crates(k, [(28, 24, 0), (34, 21, 0)])
    k.barrel(spot(-26, 21), 9, 21)
    dress.stack(k, spot(-58, 8), 15, 28)


def base_3(k):
    """A stronghold: a high wall with towers, a two-storey hall and a street of houses."""
    e = TILE * 0.95
    earth(k, e, ck.rgb("d6b17f"))
    ring(k, [(-13, 42), (-85, 5), (-82, -3), (-4, -41), (4, -41), (82, -3), (85, 5), (13, 42)], 6, 10, 20, 24)
    wp.cedar(k, spot(-58, -14), 158)
    tiled(k, -4, -20, 210, 150, 178, 62, 0.62)
    tiled(k, 40, -14, 140, 190, 118, 52, 0.6)
    terrace_house(k, -38, -14, 170, 140, 104, 0.56)
    terrace_house(k, -58, 2, 110, 110, 74, 0.5)
    tiled(k, 58, 4, 110, 130, 84, 40, 0.5)
    for x, y in ((-84, 2), (84, 2)):
        put(k, x, y)
        k.prism([(math.cos(math.tau * i / 14) * 24, math.sin(math.tau * i / 14) * 24) for i in range(14)], 0, 96, ck.STONE, None, 1.0, top=ck.QUOIN)
        for i in range(8):
            a = math.tau * i / 8
            k.obox((math.cos(a) * 21, math.sin(a) * 21, 96), (10, 9, 12), math.degrees(a), ck.QUOIN, None, 0.8)
        done(k)
    timber_tower(k, 16, -2, 138, 28)
    gate(k, 42, 78, 15, 15)
    a, b = spot(-15, 42), spot(15, 42)
    k.obox((a + b) / 2 + UPWARD * 76, (30, (a - b).length + 20, 12), -45, ck.WOOD, None, 0.7)
    tent(k, -30, 14, 0, 0.72)
    tent(k, 32, 18, 84, 0.72, ck.rgb("b9a67d"))
    fire(k, -2, 18)
    crates(k, [(44, 16, 0), (50, 13, 0), (46, 13.5, 1), (-46, 15, 0), (-42, 17, 0)])
    k.barrel(spot(-14, 9), 9, 21)
    k.barrel(spot(-10, 11), 9, 21)
    dress.well(k, spot(14, 24 - 6))


def base_4(k):
    """The command of a whole land: a kasbah of stacked houses under a great tower, behind a double wall."""
    e = TILE * 0.97
    earth(k, e, ck.rgb("d6b17f"))
    ring(k, [(-15, 43), (-87, 6), (-84, -4), (-4, -43), (4, -43), (84, -4), (87, 6), (15, 43)], 7, 10, 22, 24, ck.rgb("bf9f74"))
    # The hill the houses climb: one step, then another.
    for r, h, y in ((0.60, 34, -14), (0.34, 74, -20)):
        c = spot(0, y)
        s = TILE * r
        k.prism([(c.x + math.cos(math.tau * i / 26) * s * (1 + 0.05 * math.sin(i * 1.7)), c.y + math.sin(math.tau * i / 26) * s * (1 + 0.05 * math.cos(i * 1.3))) for i in range(26)], 0, h, ck.STONE, None, 1.0, top=ck.rgb("d6b17f"))
    k.frame = Matrix.Identity(4)

    def up(maker, x, y, z, *a):
        keep = k.frame
        n = len(k.verts)
        maker(k, x, y, *a)
        for i in range(n, len(k.verts)):
            k.verts[i] = k.verts[i] + UPWARD * z
        k.frame = keep
    up(tiled, 6, -26, 74, 190, 160, 150, 60, 0.62)
    up(terrace_house, -22, -20, 74, 130, 120, 96, 0.5)
    put(k, 22, -20, 0, 1.0, 74)
    k.box(-20, 20, -20, 20, 0, 150, ck.rgb("d9bb8d"), None, 0.8)
    for i in range(3):
        k.box(-6 , 6, -21, -19, 40 + i * 34, 58 + i * 34, ck.DARK, None, 0.1)
        k.box(19, 21, -6, 6, 40 + i * 34, 58 + i * 34, ck.DARK, None, 0.1)
    k.box(-25, 25, -25, 25, 150, 158, ck.QUOIN, None, 0.8)
    for i in range(4):
        for q in (-21, 21):
            k.box(-24 + i * 13.5, -16 + i * 13.5, q - 4, q + 4, 158, 170, ck.QUOIN, None, 0.8)
            k.box(q - 4, q + 4, -24 + i * 13.5, -16 + i * 13.5, 158, 170, ck.QUOIN, None, 0.8)
    done(k)
    for maker, x, y, w, l, h in ((terrace_house, -52, -8, 130, 120, 84), (tiled, -34, 2, 120, 130, 86), (terrace_house, -10, 4, 120, 110, 76), (tiled, 18, 2, 130, 130, 88), (terrace_house, 46, -8, 130, 130, 84)):
        if maker is tiled:
            up(tiled, x, y - 6, 34, w, l, h, 40, 0.5)
        else:
            up(terrace_house, x, y - 6, 34, w, l, h, 0.5)
    for x, y in ((-86, 2), (86, 2), (0, -43)):
        put(k, x, y)
        k.prism([(math.cos(math.tau * i / 16) * 29, math.sin(math.tau * i / 16) * 29) for i in range(16)], 0, 126, ck.STONE, None, 1.0, top=ck.QUOIN)
        for i in range(9):
            a = math.tau * i / 9
            k.obox((math.cos(a) * 25, math.sin(a) * 25, 126), (12, 10, 13), math.degrees(a), ck.QUOIN, None, 0.8)
        done(k)
    gate(k, 43, 96, 17, 18)
    a, b = spot(-17, 43), spot(17, 43)
    k.obox((a + b) / 2 + UPWARD * 84, (30, (a - b).length + 14, 13), -45, ck.WOOD, None, 0.7)
    for x, y, h in ((-66, 12, 118), (64, 13, 128)):
        wp.palm(k, spot(x, y), h) if y == 12 else wp.oak(k, spot(x, y), h * 0.8)
    tent(k, -36, 21, 0, 0.7)
    tent(k, 36, 21, 84, 0.7, ck.rgb("b9a67d"))
    fire(k, 0, 24)
    crates(k, [(18, 28, 0), (23, 26, 0), (20, 26, 1)])


POSTS = {
    "patrol_1": patrol_1, "patrol_2": patrol_2, "patrol_3": patrol_3, "convoy_1": convoy_1, "convoy_2": convoy_2, "convoy_3": convoy_3,
    "outpost_1": outpost_1, "outpost_2": outpost_2, "outpost_3": outpost_3, "garrison_1": garrison_1, "garrison_2": garrison_2, "garrison_3": garrison_3,
    "base_1": base_1, "base_2": pl.base, "base_3": base_3, "base_4": base_4,
}
