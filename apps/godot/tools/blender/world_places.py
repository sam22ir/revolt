"""The places on the world map: players' camps, the colonial army's posts, villages, fields and quarries, alliance halls. Modelled in the
camp's own scale and parts, like world_props.py; positions are map px from the middle of the place's footprint (`spot`).

The army's posts carry no flag, emblem or person: grey concrete, wire and sandbags tell them from the camps of earth, stone and tile.
"""

import math

from mathutils import Matrix, Vector

import camp_dress as dress
import camp_houses as houses
import camp_kit as ck
import camp_still as still
import world_props as wp
from world_props import OCHRE_WALL, TILE, UPWARD, spot, terrace_house, tiled

CONCRETE, PALE, KHAKI = ck.rgb("a9a59b"), ck.rgb("bdb8ad"), ck.rgb("a49a72")
CLOTHS = (ck.rgb("a8432f"), ck.rgb("d09a45"), ck.rgb("3f5f7a"), ck.rgb("e2d6bd"))
EMBER, HERB = ck.rgb("f0a040"), ck.rgb("8c9a55")


def put(k, x, y, turn=0.0, scale=1.0, z=0.0):
    k.frame = Matrix.Translation(spot(x, y) + UPWARD * z) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(scale, 4)


def done(k):
    k.frame = Matrix.Identity(4)


def earth(k, half, col, bumps=0.05):
    """Trodden ground: a soft square on the grid."""
    pts = []
    n = 60
    for i in range(n):
        a = math.tau * i / n
        c, s = math.cos(a), math.sin(a)
        r = half / max(abs(c), abs(s)) ** 0.72 * (1 + bumps * math.sin(a * 5 + 1) * 0.6 + k.rng.uniform(-0.012, 0.012))
        pts.append((c * r, s * r))
    k.prism(pts, -2, 1.2, tuple(c * 0.84 for c in col), None, 0.8, top=col)


def fire(k, x, y, scale=0.9):
    put(k, x, y, 0, scale)
    still.fire(k)
    done(k)


def crates(k, points, size=17):
    for x, y, z in points:
        still.crate(k, spot(x, y) + UPWARD * z * size, (size, size, size), k.rng.uniform(-12, 12))


def tent(k, x, y, turn, scale, col=None):
    keep = ck.CANVAS
    if col:
        ck.CANVAS = col
    houses.ridge_tent(k, spot(x, y), turn, scale)
    ck.CANVAS = keep


def wire(k, points, h=24):
    """Barbed wire on crossed stakes."""
    pts = [spot(x, y) for x, y in points]
    for a, b in zip(pts, pts[1:]):
        n = max(1, round((b - a).length / 34))
        d = (b - a).normalized()
        side = d.cross(UPWARD) * 9
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            k.rod(p - side, p + side * 0.4 + UPWARD * h, 1.5, 1.2, ck.SHADE, None, 5)
            k.rod(p + side, p - side * 0.4 + UPWARD * h, 1.5, 1.2, ck.SHADE, None, 5)
        for z, off in ((h * 0.8, 0.25), (h * 0.8, -0.25), (h * 0.4, 0.6)):
            k.rod(a + side * off + UPWARD * z, b + side * off + UPWARD * z, 0.9, 0.9, ck.DARK, None, 4)
        for i in range(n * 2):
            c = a.lerp(b, (i + 0.5) / (n * 2)) + UPWARD * h * 0.62
            r = 6.5
            for j in range(7):
                t0, t1 = math.tau * j / 7, math.tau * (j + 1) / 7
                k.rod(c + d * math.cos(t0) * r + UPWARD * math.sin(t0) * r, c + d * math.cos(t1) * r + UPWARD * math.sin(t1) * r, 0.55, 0.55, ck.SHADE, None, 3)


def timber_tower(k, x, y, h=120.0, w=30.0):
    """A plank lookout on four legs."""
    put(k, x, y)
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.rod((sx * w * 0.72, sy * w * 0.72, 0), (sx * w * 0.5, sy * w * 0.5, h + 34), 2.8, 2.4)
    for z0, z1 in ((6, h * 0.5), (h * 0.5, h)):
        for s in (-1, 1):
            k.rod((-w * 0.68, s * w * 0.68, z0), (w * 0.6, s * w * 0.6, z1), 1.5, 1.4)
            k.rod((s * w * 0.68, w * 0.68, z0), (s * w * 0.6, -w * 0.6, z1), 1.5, 1.4)
    k.box(-w * 0.72, w * 0.72, -w * 0.72, w * 0.72, h - 4, h, k.shade(ck.WOOD, 0.1), None, 0.8)
    for x0, x1, y0, y1 in ((-1, 1, -1, -0.86), (0.86, 1, -1, 1), (-1, 1, 0.86, 1), (-1, -0.86, -1, 1)):
        k.box(x0 * w * 0.7, x1 * w * 0.7, y0 * w * 0.7, y1 * w * 0.7, h, h + 15, k.shade(ck.rgb("8b6547"), 0.08), None, 0.8)
    e = w * 0.95
    top = (0, 0, h + 62)
    for a, b in (((-e, -e), (e, -e)), ((e, -e), (e, e)), ((e, e), (-e, e)), ((-e, e), (-e, -e))):
        k.mesh([(a[0], a[1], h + 38), (b[0], b[1], h + 38), top], [[0, 1, 2]], k.shade(ck.rgb("8a6a4c"), 0.12), None, 0.9)
    done(k)


def ring(k, points, courses=4, height=10.0, depth=17.0, length=23.0, col=ck.STONE):
    k.dry_wall([spot(x, y) for x, y in points], courses, height, depth, length, col)


def pennant(k, x, y, h=96.0, col=ck.rgb("d8a53c")):
    """A plain cloth on a pole: whose it is, the game's own ring and name plate say."""
    a = spot(x, y)
    k.rod(a, a + UPWARD * h, 2.2, 1.6, ck.WOOD, None, 7)
    k.canvas([a + UPWARD * (h - 3), a + UPWARD * (h - 30), a + Vector((30, 30, h - 26)), a + Vector((30, 30, h - 12))], sag=0, col=col, n=8, folds=0.7)


def bags(k, points, courses=3):
    k.sandbags([spot(x, y) for x, y in points], courses)


# ---- Camps.

def base(k):
    """A player's camp on two tiles by two: a small mountain hold behind a dry-stone wall, as the camp screen shows it from near."""
    e = TILE * 0.93
    earth(k, e, ck.rgb("d6b17f"))
    # The wall runs round the back and sides; the gate looks down the screen.
    ring(k, [(-13, 41), (-84, 4), (-80, -2), (-4, -40), (4, -40), (80, -2), (84, 4), (13, 41)], 4, 10, 18, 24)
    for x in (-13, 13):
        p = spot(x, 41)
        k.box(p.x - 11, p.x + 11, p.y - 11, p.y + 11, 0, 50, k.shade(ck.STONE, 0.05), None, 0.9)
        k.box(p.x - 13, p.x + 13, p.y - 13, p.y + 13, 50, 56, ck.QUOIN, None, 0.8)
    wp.cedar(k, spot(-46, -19), 165)
    wp.cedar(k, spot(-62, -8), 128)
    wp.oak(k, spot(56, -9), 104)
    tiled(k, 12, -9, 180, 240, 124, 66, 0.62)
    terrace_house(k, -26, -8, 150, 130, 92, 0.52)
    put(k, 48, 9, 0, 0.55)
    k.gable_house(130, 150, 84, 46)
    houses.plank_door(k, "front", -65, 38, 66)
    done(k)
    timber_tower(k, 66, 2, 104, 26)
    tent(k, -44, 9, -8, 0.78)
    tent(k, -27, 19, 6, 0.70, ck.rgb("b9a67d"))
    tent(k, 26, 22, 84, 0.70)
    fire(k, 0, 17)
    crates(k, [(44, 20, 0), (50, 17, 0), (46, 17.5, 1), (-58, 6, 0)])
    k.barrel(spot(-11, 6), 9, 21)
    k.barrel(spot(-7, 8), 9, 21)
    dress.stack(k, spot(-64, 7), 15, 28)
    pennant(k, 17, 30, 104)


def alliance_hq(k):
    """An alliance's hall: a long open hall under tiles, a ring of stones and a great tree."""
    earth(k, TILE * 0.66, ck.rgb("d8b586"))
    wp.oak(k, spot(-42, -12), 150, ck.rgb("7d8f4c"), 1.1)
    put(k, 26, -4, 0, 0.42)
    houses.hero_hall(k, 3)
    done(k)
    ring(k, [(-58, 2), (-32, 17), (-10, 28)], 3, 9, 15, 21)
    ring(k, [(12, 27), (36, 15), (60, 2)], 3, 9, 15, 21)
    fire(k, 0, 15, 0.9)
    for t in range(6):
        a = math.tau * t / 6
        k.stone(spot(math.cos(a) * 15, 15 + math.sin(a) * 7) + UPWARD * 5, (16, 11, 10), k.rng.uniform(0, 90), k.shade(ck.QUOIN, 0.06), jitter=0.1)
    pennant(k, -18, 21, 110, CLOTHS[1])
    pennant(k, 21, 20, 110, CLOTHS[0])


# ---- The colonial army's.

def block(k, x, y, w, l, h, col=CONCRETE):
    """A concrete blockhouse with firing slits and a slab roof."""
    p = spot(x, y)
    k.box(p.x - w, p.x + w, p.y - l, p.y + l, 0, h, col, None, 0.9)
    k.box(p.x - w - 5, p.x + w + 5, p.y - l - 5, p.y + l + 5, h, h + 9, PALE, None, 0.8)
    for i in (-0.45, 0.45):
        k.box(p.x + i * w * 1.0 - 8, p.x + i * w + 8, p.y - l - 0.8, p.y - l + 1, h * 0.58, h * 0.58 + 7, ck.DARK, None, 0.1)
        k.box(p.x + w - 1, p.x + w + 0.8, p.y + i * l - 8, p.y + i * l + 8, h * 0.58, h * 0.58 + 7, ck.DARK, None, 0.1)


def outpost(k):
    """A small post: a blockhouse, a lookout, bags and wire on bare scraped ground."""
    earth(k, TILE * 0.58, ck.rgb("b9a184"))
    block(k, 10, -7, 34, 34, 48)
    timber_tower(k, -20, -8, 112, 28)
    tent(k, 30, 7, 80, 0.62, KHAKI)
    bags(k, [(-34, 2), (-20, 11), (-6, 18)], 3)
    bags(k, [(8, 18), (22, 14)], 3)
    wire(k, [(-52, -2), (-26, 13), (-4, 25)])
    wire(k, [(8, 26), (32, 14), (53, 3)])
    crates(k, [(-8, 5, 0), (-3, 7, 0), (-6, 5, 1)], 15)
    k.barrel(spot(-26, 5), 8, 19)


def patrol(k):
    """A patrol's bivouac: khaki tents round a fire, behind a few bags."""
    earth(k, TILE * 0.44, ck.rgb("bfa581"), 0.09)
    tent(k, -16, -8, 10, 0.82, KHAKI)
    tent(k, 14, -9, -84, 0.82, ck.rgb("978f6a"))
    tent(k, 27, 4, 84, 0.74, KHAKI)
    fire(k, -1, 6, 0.8)
    bags(k, [(-32, 0), (-20, 9), (-8, 16)], 2)
    crates(k, [(-24, 2, 0), (-19, 4, 0), (14, 11, 0)], 14)
    k.barrel(spot(19, 12), 8, 18)


def convoy(k):
    """A supply halt: laden carts, stacked crates and drums under tarpaulins."""
    earth(k, TILE * 0.50, ck.rgb("bfa581"), 0.08)
    dress.cart(k, spot(-20, -6), 20)
    dress.cart(k, spot(14, -11), 8)
    for x, y, cols, rows in ((22, 5, 2, 3), (-6, 8, 3, 2)):
        p = spot(x, y)
        for i in range(cols):
            for j in range(rows):
                still.crate(k, p + Vector((i * 21 - cols * 10, j * 21 - rows * 10, 0)), (20, 20, 20), 0)
        w, l = cols * 10.5 + 5, rows * 10.5 + 5
        k.canvas([p + Vector((-w - 8, -l - 8, 21)), p + Vector((w - 8, -l - 8, 21)), p + Vector((w - 8, l - 8, 23)), p + Vector((-w - 8, l - 8, 23))], sag=-4, col=KHAKI)
    for x, y in ((38, -3), (42, 0), (36, 1), (-36, 5), (-32, 8)):
        k.barrel(spot(x, y), 8.5, 20)
    houses.sack_pile(k, spot(4, 15), 6)
    bags(k, [(-42, 2), (-30, 11), (-20, 16)], 2)


def garrison(k):
    """A garrison: a walled fort with a tower at each corner, two barrack blocks round a yard, a gate and a radio mast. The largest post one
    player can break (every fifth level of the ladder). No flag and no emblem, like the others."""
    earth(k, TILE * 0.80, ck.rgb("b39c80"), 0.05)
    side, wall = TILE * 0.50, ck.rgb("b9a27c")

    def tower(cx, cy, h=74):
        k.prism([(cx - 21, cy - 21), (cx + 21, cy - 21), (cx + 21, cy + 21), (cx - 21, cy + 21)], 0, h, wall, None, 0.9, top=PALE)
        for dx in (-15, 0, 15):
            for dy in (-15, 15):
                k.box(cx + dx - 5, cx + dx + 5, cy + dy - 6, cy + dy + 6, h, h + 11, wall, None, 0.8)
        k.box(cx - 4, cx + 4, cy - 22, cy - 20.6, h * 0.5, h * 0.5 + 16, ck.DARK, None, 0.1)
        k.box(cx + 20.6, cx + 22, cy - 4, cy + 4, h * 0.5, h * 0.5 + 16, ck.DARK, None, 0.1)

    def curtain(x0, y0, x1, y1, h=46):
        k.box(min(x0, x1) - 7, max(x0, x1) + 7, min(y0, y1) - 7, max(y0, y1) + 7, 0, h, wall, None, 0.9)
        n = max(1, round(max(abs(x1 - x0), abs(y1 - y0)) / 24))
        for i in range(n):
            x, y = x0 + (x1 - x0) * (i + 0.5) / n, y0 + (y1 - y0) * (i + 0.5) / n
            k.box(x - 6, x + 6, y - 6, y + 6, h, h + 9, wall, None, 0.8)
    # The far walls first, then what stands in the yard, then the near walls (lower, so the yard shows over them).
    curtain(-side, side, side, side)
    curtain(-side, -side, -side, side)
    tower(-side, side)
    for x, y, w, l in ((-side * 0.42, side * 0.38, 92, 54), (side * 0.40, side * 0.30, 54, 96)):
        k.box(x - w / 2, x + w / 2, y - l / 2, y + l / 2, 0, 52, CONCRETE, None, 0.9)
        k.box(x - w / 2 - 4, x + w / 2 + 4, y - l / 2 - 4, y + l / 2 + 4, 52, 58, ck.rgb("9a5a43"), None, 0.8)
        for i in (-0.3, 0, 0.3):
            k.box(x + i * w - 6, x + i * w + 6, y - l / 2 - 1, y - l / 2 + 1, 22, 38, ck.DARK, None, 0.1)
            k.box(x + w / 2 - 1, x + w / 2 + 1, y + i * l - 6, y + i * l + 6, 22, 38, ck.DARK, None, 0.1)
    mast = Vector((-side * 0.35, side * 0.40, 58))
    for dx, dy in ((-9, -9), (9, -9), (0, 10)):
        k.rod(mast + Vector((dx, dy, 0)), mast + UPWARD * 150, 1.8, 1.1, ck.SHADE, None, 5)
    for z in (30, 62, 94):
        s_ = 9 * (1 - z / 160)
        k.rod(mast + Vector((-s_, -s_, z)), mast + Vector((s_, -s_, z + 22)), 0.9, 0.9, ck.SHADE, None, 4)
        k.rod(mast + Vector((s_, -s_, z)), mast + Vector((0, s_, z + 22)), 0.9, 0.9, ck.SHADE, None, 4)
    tent_at = ((-side * 0.35, -side * 0.42), (side * 0.05, -side * 0.10))
    for x, y in tent_at:
        houses.ridge_tent(k, Vector((x, y, 0)), 12, 0.7)
    for x, y in ((side * 0.42, -side * 0.48), (side * 0.56, -side * 0.44), (side * 0.48, -side * 0.34)):
        still.crate(k, Vector((x, y, 0)), (19, 19, 19), k.rng.uniform(-12, 12))
    k.barrel(Vector((side * 0.70, -side * 0.55, 0)), 8, 19)
    tower(side, side)
    tower(-side, -side)
    # The gate stands in the wall that faces the road.
    curtain(-side, -side, -30, -side, 36)
    curtain(30, -side, side, -side, 36)
    curtain(side, -side, side, side, 36)
    for x in (-30, 30):
        k.box(x - 12, x + 12, -side - 13, -side + 13, 0, 60, wall, None, 0.9)
        k.box(x - 14, x + 14, -side - 15, -side + 15, 60, 67, PALE, None, 0.8)
    k.box(-18, 18, -side - 2, -side + 2, 0, 40, ck.WOOD, None, 0.7)
    for z in (10, 30):
        k.box(-18, 18, -side - 3.4, -side - 2, z, z + 4, ck.DARK, None, 0.2)
    tower(side, -side)
    bags(k, [(-20, 27), (-4, 34)], 3)
    wire(k, [(-66, 2), (-36, 20), (-12, 32)], 24)
    wire(k, [(16, 31), (40, 18), (66, 3)], 24)


def fortified_line(k):
    """A fortified position: concrete works, a wall of bags, rows of wire, a lookout. Not modelled on any named barrier (GDD §6)."""
    earth(k, TILE * 0.74, ck.rgb("ab977f"), 0.07)

    def pillbox(x, y, r, h):
        p = spot(x, y)
        n = 8
        poly = [(p.x + math.cos(math.tau * (i + 0.5) / n) * r, p.y + math.sin(math.tau * (i + 0.5) / n) * r) for i in range(n)]
        k.prism(poly, 0, h, CONCRETE, None, 0.9, top=PALE)
        k.prism([(p.x + (a - p.x) * 1.13, p.y + (b - p.y) * 1.13) for a, b in poly], h, h + 10, CONCRETE, None, 0.8, top=PALE)
        for i in (5, 6, 7):
            a = math.tau * i / n
            out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0)) * r * 0.26
            c = p + out * (r * 0.93) + UPWARD * h * 0.55
            k.mesh([c - side, c + side, c + side + UPWARD * 8, c - side + UPWARD * 8], [[0, 1, 2, 3]], ck.DARK, None, 0.1)
    pillbox(-34, -8, 36, 40)
    pillbox(33, -4, 40, 44)
    block(k, 2, -20, 38, 26, 44)
    timber_tower(k, -4, -2, 130, 30)
    bags(k, [(-22, 5), (-8, 11), (8, 12), (18, 9)], 4)
    for off in (0, 9):
        wire(k, [(-66, -4 + off), (-36, 12 + off), (-4, 27 + off * 0.7)], 26)
        wire(k, [(0, 28 + off * 0.7), (34, 12 + off), (66, -4 + off)], 26)
    crates(k, [(10, 3, 0), (15, 1, 0), (11, 1, 1)], 16)


# ---- Villages: people to help. Five kinds, each with its trade in front.

def hamlet(k, homes, trees, half=0.72):
    earth(k, TILE * half, ck.rgb("dab787"), 0.09)
    for x, y, h, maker in trees:
        maker(k, spot(x, y), h)
    for i, (x, y, w, l, h) in enumerate(homes):
        if i % 2:
            tiled(k, x, y, w, l, h, w * 0.32, 0.5, k.rng.uniform(-4, 4))
        else:
            terrace_house(k, x, y, w, l, h, 0.5, k.rng.uniform(-4, 4), k.shade(OCHRE_WALL, 0.06))


def shepherds(k):
    hamlet(k, [(-20, -16, 150, 130, 84), (16, -20, 150, 180, 88), (44, -8, 110, 110, 70), (-44, -2, 110, 120, 74)], [(-2, -30, 108, wp.oak), (62, -4, 84, dress.olive)])
    ring(k, [(math.cos(t) * 25 + 8, math.sin(t) * 12.5 + 14) for t in (math.tau * i / 18 for i in range(19))], 2, 8, 12, 17)
    for i in range(10):
        a = i * 2.4
        p = spot(8 + math.cos(a) * 5 * math.sqrt(i), 14 + math.sin(a) * 2.6 * math.sqrt(i)) + UPWARD * 10
        turn = k.rng.uniform(0, 360)
        k.stone(p, (22, 14, 15), turn, k.shade(wp.WOOL, 0.04), jitter=0.07, round_=1.0, tex=0.5)
        k.stone(p + Vector((math.cos(math.radians(turn)) * 12, math.sin(math.radians(turn)) * 12, 4)), (8, 6, 7), turn, ck.rgb("5a4738"), jitter=0.05, round_=1.0, tex=0.2)
    dress.stack(k, spot(-28, 12), 18, 32)


def smiths(k):
    hamlet(k, [(-14, -18, 140, 130, 84), (22, -21, 150, 170, 88), (-46, -2, 120, 120, 76), (52, -6, 110, 120, 74)], [(-34, -22, 104, dress.olive), (40, -24, 100, wp.oak)])
    p = spot(4, 13)
    for sx, sy in ((-38, -30), (38, -30), (-38, 30), (38, 30)):
        k.rod((p.x + sx, p.y + sy, 0), (p.x + sx, p.y + sy, 50), 2.8, 2.6)
    k.frame = Matrix.Translation(p)
    houses.shed_roof(k, -46, 46, -38, 38, 50, 66)
    k.box(-30, 0, 4, 28, 0, 22, ck.STONE, None, 0.9)
    k.stone(Vector((-15, 14, 25)), (20, 15, 8), 0, EMBER, jitter=0.15, round_=1.0, tex=0.1)
    k.box(-26, -6, 14, 30, 22, 92, k.shade(ck.STONE, 0.06), None, 0.9)
    k.box(12, 26, -20, -12, 0, 15, ck.WOOD, None, 0.7)
    k.box(8, 32, -21, -11, 15, 22, ck.IRON, None, 0.4)
    done(k)
    for i in range(5):
        a = spot(-26 + i * 2.6, 10 + i * 1.2)
        k.rod(a + UPWARD * 3, a + Vector((0, 44, 3)), 2.0, 2.0, ck.IRON)
    k.barrel(spot(28, 14), 9, 20)


def healers(k):
    hamlet(k, [(-20, -18, 140, 130, 84), (18, -21, 150, 170, 88), (48, -6, 110, 110, 72), (-48, -3, 110, 110, 72)], [(0, -32, 100, dress.olive), (-62, 0, 80, dress.olive)])
    for i in range(3):
        c = spot(-18 + i * 9, 9 + i * 4.5)
        k.box(c.x - 8, c.x + 8, c.y - 38, c.y + 38, 0, 5, wp.FURROW, None, 0.9)
        for j in range(8):
            dress.leaves(k, Vector((c.x, c.y - 33 + j * 9.4, 9)), 6.5, k.shade(HERB, 0.16), 3)
    for x in (24, 38):
        a, b = spot(x, 18), spot(x + 16, 10)
        for q in (a, b):
            k.rod(q, q + UPWARD * 44, 2.1, 1.8)
        k.rod(a + UPWARD * 42, b + UPWARD * 42, 1.4, 1.4)
        for j in range(6):
            q = a.lerp(b, (j + 0.5) / 6) + UPWARD * 31
            k.stone(q, (7, 7, 17), 0, k.shade(HERB if j % 2 else ck.rgb("c7a95c"), 0.12), jitter=0.15, round_=0.9, tex=0.5)
    for x, y, r in ((10, 24, 8), (16, 25, 6), (5, 26, 6)):
        houses.jar(k, spot(x, y), r)


def weavers(k):
    hamlet(k, [(-22, -17, 140, 130, 84), (14, -21, 150, 170, 88), (-50, -2, 110, 120, 74), (48, -8, 120, 120, 74)], [(36, -25, 100, wp.oak), (-38, -20, 88, dress.olive)])
    for x, y in ((-20, 10), (4, 13)):
        a, b = spot(x - 9, y + 4.5), spot(x + 9, y - 4.5)
        for q in (a, b):
            k.rod(q, q + UPWARD * 58, 2.4, 2.2)
        k.rod(a + UPWARD * 56, b + UPWARD * 56, 1.8, 1.8)
        k.rod(a + UPWARD * 8, b + UPWARD * 8, 1.8, 1.8)
        for i in range(7):
            z0, z1 = 9 + i * 6.2, 15.2 + i * 6.2
            k.mesh([a + UPWARD * z0, b + UPWARD * z0, b + UPWARD * z1, a + UPWARD * z1], [[0, 1, 2, 3], [3, 2, 1, 0]], CLOTHS[(i + (x > 0)) % 4], None, 0.6)
    a, b = spot(20, 26), spot(56, 8)
    for q in (a, b):
        k.rod(q, q + UPWARD * 48, 2.0, 1.8)
    k.rod(a + UPWARD * 45, b + UPWARD * 45, 0.9, 0.9, ck.DARK, None, 4)
    for i in range(8):
        q = a.lerp(b, (i + 0.6) / 8.4) + UPWARD * 34
        k.stone(q, (9, 6, 19), 45, CLOTHS[i % 4], jitter=0.1, round_=1.0, tex=0.4)


def messengers(k):
    hamlet(k, [(-26, -17, 140, 130, 84), (10, -22, 150, 170, 88), (46, -12, 120, 130, 74)], [(58, 0, 84, dress.olive)])
    wp.oak(k, spot(-30, 9), 148, ck.rgb("7d8f4c"), 1.15)
    for t in range(6):
        a = math.tau * t / 6
        k.stone(spot(-30 + math.cos(a) * 13, 10 + math.sin(a) * 6.5) + UPWARD * 5, (17, 9, 10), k.rng.uniform(0, 90), k.shade(ck.QUOIN, 0.06), jitter=0.08)
    dress.well(k, spot(4, 14))
    p = spot(34, 12)
    k.frame = Matrix.Translation(p)
    for sx, sy in ((-34, -28), (34, -28), (-34, 28), (34, 28)):
        k.rod((sx, sy, 0), (sx, sy, 44), 2.6, 2.4)
    houses.shed_roof(k, -42, 42, -36, 36, 44, 58)
    for x in (-34, 34):
        k.rod((x, -28, 20), (x, 28, 20), 1.6, 1.6)
    done(k)
    dress.stack(k, p + Vector((4, 4, 0)), 15, 24)


# ---- Fields and quarries to hold.

def farmland(level):
    def build(k):
        """A walled field to hold: more of it stands in corn, and more is stored, as its level grows."""
        s = TILE * 0.60
        k.prism([(-s, -s), (s, -s), (s, s), (-s, s)], -2, 1.4, tuple(c * 0.8 for c in wp.FURROW), None, 0.8, top=ck.rgb("b98b58"))
        beds = 9
        for r in range(beds):
            x = -s * 0.9 + s * 1.8 * (r + 0.5) / beds
            w = s * 1.8 / beds * 0.47
            ripe = r >= beds - (3, 6, 9)[level - 1]
            if ripe:
                ink = wp.GRASS + 0.0006 * (r % 2)
                pts, faces = [], []
                for i in range(25):
                    y = s * 0.9 - s * 1.15 * i / 24
                    h = 21 + k.rng.uniform(-2, 2)
                    pts += [(x - w, y, 0), (x - w * 0.7, y, h), (x + w * 0.7, y, h), (x + w, y, 0)]
                for i in range(24):
                    faces += [[i * 4 + j, i * 4 + j + 1, i * 4 + j + 5, i * 4 + j + 4] for j in range(3)]
                faces += [[0, 3, 2, 1], [96, 97, 98, 99]]
                k.mesh(pts, faces, k.shade(wp.WHEAT, 0.05), ink, 0.8)
            else:
                k.rod((x, s * 0.9, 0), (x, -s * 0.25, 0), w * 0.8, w * 0.8, k.shade(wp.FURROW, 0.05), None, 8, 0.9)
                for i in range(8):
                    dress.leaves(k, Vector((x, s * 0.84 - s * 1.05 * i / 7, 8)), 8, k.shade(ck.rgb("8fae52"), 0.1), 3)
        front = -s * 0.62
        put(k, -14, 16, 0, 0.44)
        k.gable_house(110, 130, 74, 40)
        houses.plank_door(k, "front", -55, 36, 60)
        done(k)
        for i in range(level):
            dress.stack(k, Vector((-s * 0.05 + i * 37, front, 0)), 15 + level, 27 + level * 3)
        if level >= 2:
            houses.sack_pile(k, Vector((s * 0.1, -s * 0.9, 0)), 3 + level)
        ring(k, [(-54, 1), (-28, 14.5), (-8, 24.5)], 2, 8.5, 13, 19)
    return build


def quarry(level):
    def build(k):
        """A quarry cut into a knoll: higher steps, more cut stone and a crane as its level grows."""
        import camp_valley as cv
        earth(k, TILE * 0.60, ck.rgb("cdb08a"), 0.08)
        # The cut face: benches of the cliffs' own layers, each set back from the one below.
        tall = 2 + level
        for i in range(tall):
            back = i / (tall + 1)
            pts = []
            for j in range(34):
                a = math.tau * j / 34
                rx, ry = 40 - 17 * back, 19 - 8 * back
                w = 1 + 0.09 * math.sin(a * 4 + i) + 0.05 * math.sin(a * 9 + 2 * i) + k.rng.uniform(-0.02, 0.02)
                q = spot(math.cos(a) * rx * w + 3, math.sin(a) * ry * w - 9 - 6 * back)
                pts.append((q.x, q.y))
            z = i * 25
            for n, (z0, z1) in enumerate(((z, z + 9), (z + 9, z + 20), (z + 20, z + 25))):
                grow = (1.0, 0.985, 1.015)[n]
                cx, cy = sum(q[0] for q in pts) / 34, sum(q[1] for q in pts) / 34
                poly = [(cx + (q[0] - cx) * grow, cy + (q[1] - cy) * grow) for q in pts]
                k.prism(poly, z0, z1, cv.STRATA[(i * 3 + n * 2 + 1) % 8], None, 1.0, top=ck.rgb("dcc19a"))
        for x, y in ((-34, 3), (38, 1), (30, 6)):
            k.rock(spot(x, y) + UPWARD * 7, (28, 24, 24), cv.STRATA[k.rng.randrange(8)], upright=0.7)
        for i in range(2 + level * 3):
            c = spot(-22 + (i * 17) % 46, 14 + (i * 7) % 10)
            k.obox(c + UPWARD * 0, (24, 16, 14), (i * 37) % 40 - 20, k.shade(ck.rgb("d9c6a4"), 0.06), None, 0.7)
        if level >= 2:
            a = spot(-34, 9)
            k.rod(a, a + UPWARD * 92, 3.2, 2.6)
            tip = a + Vector((44, 34, 98))
            k.rod(a + UPWARD * 34, tip, 2.4, 2.0)
            k.rod(a + UPWARD * 90, tip, 0.9, 0.9, ck.DARK, None, 4)
            k.rod(tip, tip - UPWARD * 54, 0.8, 0.8, ck.DARK, None, 4)
            k.obox(tip - UPWARD * 68, (22, 15, 14), 20, ck.rgb("d9c6a4"), None, 0.7)
        if level == 3:
            dress.cart(k, spot(32, 14), 14)
    return build


PLACES = {
    "base": base, "alliance_hq": alliance_hq, "outpost": outpost, "patrol": patrol, "convoy": convoy, "garrison": garrison, "fortified_line": fortified_line,
    "village_shepherds": shepherds, "village_smiths": smiths, "village_healers": healers, "village_weavers": weavers, "village_messengers": messengers,
    **{"farmland_%d" % n: farmland(n) for n in (1, 2, 3)}, **{"quarry_%d" % n: quarry(n) for n in (1, 2, 3)},
}
