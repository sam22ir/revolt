"""The sights of the country, for the world map: one of each, in the region it truly stands in (scripts/map/sights.gd). Each is a picture of a kind
of place, not a survey of it. Same scale and parts as world_places.py.

  sight_roman_city   Timgad: streets on a square plan, an arch, columns, a theatre        sight_gorge       Constantine: two rocks and a hanging bridge
  sight_lighthouse   a light on a rocky cape                                              sight_port        a fishing harbour behind its mole
  sight_peak         the Djurdjura under snow                                             sight_oasis       a great palm grove with its pools
  sight_ksar         a hill town of the M'zab                                             caravan_1..2      camels on the sand (two steps of their walk)
"""

import math
import random

from mathutils import Matrix, Vector, noise

import camp_dress as dress
import camp_houses as houses
import camp_kit as ck
import camp_still as still
import camp_valley as cv
import world_props as wp
from world_places import done, earth, put
from world_props import LIMEWASH, TILE, UPWARD, spot, terrace_house, tiled

MARBLE, PAVING, WATER = ck.rgb("dcc9a6"), ck.rgb("cdb893"), ck.rgb("5f9fa0")
SNOW, SNOW_SHADE = ck.rgb("f3f3ee"), ck.rgb("d5dde2")
MUD, BLUE = ck.rgb("cf9f6b"), ck.rgb("5d8fae")
CAMEL, CLOTH = ck.rgb("c79a62"), ck.rgb("a8432f")


def blob(cx, cy, rx, ry, n=40, wob=0.07, seed=1.0):
    """A soft shape on the ground, in map px, as kit points."""
    out = []
    for i in range(n):
        a = math.tau * i / n
        w = 1 + wob * math.sin(a * 3 + seed) + wob * 0.6 * math.sin(a * 7 + seed * 2)
        p = spot(cx + math.cos(a) * rx * w, cy + math.sin(a) * ry * w)
        out.append((p.x, p.y))
    return out


def column(k, p, h, r=8.5, cap=True):
    k.box(p.x - r - 4, p.x + r + 4, p.y - r - 4, p.y + r + 4, 0, 7, PAVING, None, 0.8)
    k.lathe(p + UPWARD * 7, [(r, 0, None), (r * 0.95, h * 0.5, MARBLE), (r * 0.84, h, MARBLE)], k.shade(MARBLE, 0.04), sides=12, tex=0.8)
    if cap:
        k.box(p.x - r - 2, p.x + r + 2, p.y - r - 2, p.y + r + 2, h + 7, h + 14, MARBLE, None, 0.8)


def roman_city(k):
    s = TILE * 1.72
    earth(k, s, ck.rgb("d0ab78"), 0.04)
    # Two streets that cross, paved.
    k.box(-s * 0.94, s * 0.94, -17, 17, 0, 2.4, PAVING, None, 1.0)
    k.box(-17, 17, -s * 0.94, s * 0.94, 0, 2.6, PAVING, None, 1.0)
    rng = k.rng
    # The blocks of houses: low walls on a square plan, some gone.
    cell = s * 0.235
    for i in (-3, -2, -1, 0, 1, 2):
        for j in (2, 1, 0, -1, -2, -3):
            x0, y0 = i * cell + 24, j * cell + 24
            if (i, j) in ((-3, 2), (-2, 2), (-3, 1), (-2, 1), (0, 0), (1, 0), (2, 0), (0, 1)):
                continue
            w = cell - 26
            h = rng.choice((8, 12, 17, 22))
            col = k.shade(ck.rgb("d3bb92"), 0.05)
            for a, b in (((0, w), (w, w)), ((0, 0), (0, w)), ((w, 0), (w, w)), ((0, 0), (w, 0)), ((w * 0.5, 0), (w * 0.5, w))):
                if rng.random() < 0.14:
                    continue
                hh = h * rng.uniform(0.6, 1.1)
                k.box(x0 + min(a[0], b[0]) - 3.5, x0 + max(a[0], b[0]) + 3.5, y0 + min(a[1], b[1]) - 3.5, y0 + max(a[1], b[1]) + 3.5, 0, hh, col, None, 1.0)
    # The theatre: rings of seats that open to the front.
    c = Vector((-cell * 1.75, cell * 2.1, 0))
    for n in range(6, 0, -1):
        r0, r1 = 24 + (n - 1) * 11, 24 + n * 11
        ink = k.ink()
        for a in range(0, 180, 15):
            pts = [(c.x + math.cos(math.radians(b)) * r, c.y + math.sin(math.radians(b)) * r) for r, b in ((r0, a), (r1, a), (r1, a + 7.5), (r1, a + 15), (r0, a + 15), (r0, a + 7.5))]
            k.prism(pts, 0, 6 + n * 8, k.shade(MARBLE, 0.03), ink, 0.9)
    k.prism([(c.x + math.cos(math.radians(a)) * 24, c.y + math.sin(math.radians(a)) * 24) for a in range(0, 360, 20)], 0, 5, PAVING, None, 0.9)
    k.box(c.x - 74, c.x + 74, c.y - 40, c.y - 30, 0, 16, MARBLE, None, 0.9)
    for i in range(5):
        column(k, Vector((c.x - 60 + i * 30, c.y - 46, 0)), 40 if i % 3 else 26, 5.5)
    # The forum: a square of columns.
    fx, fy, half = cell * 1.55, cell * 0.72, cell * 0.92
    k.box(fx - half - 10, fx + half + 10, fy - half * 0.62 - 10, fy + half * 0.62 + 10, 0, 5, PAVING, None, 1.0)
    for i in range(6):
        for y in (1, -1):
            h = 62 if (i * 3 + y) % 4 else 34
            column(k, Vector((fx - half + i * half * 0.4, fy + y * half * 0.62, 0)), h, 6.5, h > 40)
    # The great arch at the end of the street, three ways through it.
    ax = -s * 0.80
    for y0, y1, h in ((-66, -46, 84), (-22, -14, 118), (14, 22, 118), (46, 66, 84)):
        k.box(ax - 15, ax + 15, y0, y1, 0, h, MARBLE, None, 0.9)
    k.box(ax - 17, ax + 17, -68, -20, 66, 96, MARBLE, None, 0.9)
    k.box(ax - 17, ax + 17, 20, 68, 66, 96, MARBLE, None, 0.9)
    k.box(ax - 17, ax + 17, -26, 26, 98, 132, MARBLE, None, 0.9)
    k.box(ax - 21, ax + 21, -72, 72, 130, 139, ck.rgb("e6d6b6"), None, 0.8)
    for y in (-68, -20, 20, 68):
        column(k, Vector((ax + 22, y, 0)), 96, 5.5)
    # Two of the capitol's columns still stand, and what fell lies about.
    for x, y, h in ((cell * -1.1, -cell * 0.55, 150), (cell * -0.72, -cell * 0.55, 150)):
        column(k, Vector((x, y, 0)), h, 11)
    for i in range(8):
        p = Vector((rng.uniform(-0.8, 0.8) * s, rng.uniform(-0.9, -0.3) * s, 7))
        a = rng.uniform(0, math.pi)
        d = Vector((math.cos(a), math.sin(a), 0)) * rng.uniform(12, 24)
        k.rod(p - d, p + d, 7, 7, MARBLE, None, 12, 0.9)
    for x, y in ((-86, 6), (82, -12), (40, -46)):
        wp.slim(k, spot(x, y), 150, wp.CYPRESS, 0.10)


def massif(k, pts, h, grow=0.10, layers=7, top=ck.rgb("a9ad66"), col=0):
    """A head of rock with sheer sides in the cliffs' own layers, grass on it. `pts` are kit points."""
    cx, cy = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
    for i in range(layers):
        t = i / layers
        f = 1 + grow * (1 - t) + k.rng.uniform(-0.012, 0.012)
        poly = [(cx + (p[0] - cx) * f + 5 * math.sin(j * 2.3 + i * 0.4), cy + (p[1] - cy) * f + 5 * math.cos(j * 1.9 + i * 0.5)) for j, p in enumerate(pts)]
        k.prism(poly, h * t, h * (t + 1 / layers), cv.STRATA[(i * 3 + col) % len(cv.STRATA)], None, 1.0, top=top if i == layers - 1 else ck.rgb("cda679"))


def gorge(k):
    """Constantine, the city on the rock: houses to the edge of the gorge and a bridge hung over it."""
    earth(k, TILE * 1.55, ck.rgb("b79a6b"), 0.05)
    # The river at the bottom, coming down the screen between the rocks.
    water = [spot(x, y) for x, y in ((-10, -66), (12, -66), (22, -30), (14, 10), (24, 40), (30, 54), (20, 64), (2, 66), (-14, 58), (-14, 44), (-14, 10), (-6, -30))]
    k.prism([(p.x, p.y) for p in water], 0, 3, ck.rgb("3f6f72"), None, 0.3, top=WATER)
    left, right = 190, 178
    massif(k, blob(-66, -8, 58, 46, 34, 0.06, 1.0), left, 0.06, 9)
    massif(k, blob(74, -6, 48, 42, 34, 0.07, 2.2), right, 0.06, 9, col=2)

    def up(z, maker, *a, **kw):
        n = len(k.verts)
        maker(*a, **kw)
        for i in range(n, len(k.verts)):
            k.verts[i] = k.verts[i] + UPWARD * z
    walls = (LIMEWASH, ck.rgb("e8cfa4"), ck.rgb("dcb98c"), ck.rgb("efe7d8"))
    for i, (x, y, w, l, h) in enumerate(((-88, -34, 120, 120, 96), (-62, -38, 120, 130, 120), (-38, -34, 110, 110, 90), (-104, -18, 110, 110, 74), (-78, -20, 130, 120, 104), (-50, -20, 120, 120, 84), (-100, 0, 110, 110, 74), (-70, -1, 130, 120, 92), (-44, 0, 110, 110, 70), (-86, 16, 110, 110, 64), (-58, 18, 120, 110, 70))):
        if i % 3 == 1:
            up(left, tiled, k, x, y, w, l, h, 40, 0.42, 0, walls[i % 4])
        else:
            up(left, terrace_house, k, x, y, w, l, h, 0.42, 0, walls[i % 4])
    p = spot(-66, -14)
    k.box(p.x - 13, p.x + 13, p.y - 13, p.y + 13, left, left + 118, LIMEWASH, None, 0.7)
    k.box(p.x - 17, p.x + 17, p.y - 17, p.y + 17, left + 118, left + 124, ck.rgb("f4eee2"), None, 0.7)
    k.box(p.x - 7, p.x + 7, p.y - 7, p.y + 7, left + 124, left + 144, LIMEWASH, None, 0.7)
    for i, (x, y, w, l, h) in enumerate(((62, -30, 120, 120, 80), (86, -24, 120, 120, 90), (102, -8, 110, 110, 70), (74, 6, 120, 110, 76))):
        up(right, tiled if i % 2 else terrace_house, k, x, y, w, l, h, *((40, 0.42, 0, walls[i]) if i % 2 else (0.42, 0, walls[i])))
    # The hanging bridge: two towers on the edges, the deck, two cables and their hangers.
    a, b = spot(-24, 20) + UPWARD * (left - 6), spot(40, 6) + UPWARD * (left - 6)
    d = (b - a).normalized()
    side = d.cross(UPWARD).normalized() * 11
    for q in (a, b):
        for sgn in (-1, 1):
            c = q + side * sgn
            k.box(c.x - 7, c.x + 7, c.y - 7, c.y + 7, q.z - 24, q.z + 66, MARBLE, None, 0.8)
        k.obox(q + UPWARD * 58, (14, 40, 12), math.degrees(math.atan2(d.y, d.x)), MARBLE, None, 0.8)
        k.obox(q + UPWARD * 26, (12, 36, 8), math.degrees(math.atan2(d.y, d.x)), MARBLE, None, 0.8)
    over = 0.16
    k.mesh([a - d * 30 - side, b + d * 34 - side, b + d * 34 + side, a - d * 30 + side, a - d * 30 - side - UPWARD * 7, b + d * 34 - side - UPWARD * 7, b + d * 34 + side - UPWARD * 7, a - d * 30 + side - UPWARD * 7],
           [[0, 1, 2, 3], [4, 5, 1, 0], [6, 7, 3, 2]], ck.rgb("a98a63"), None, 0.8)
    n = 14
    for sgn in (-1, 1):
        prev = None
        for i in range(n + 1):
            t = i / n
            c = a.lerp(b, t) + side * sgn + UPWARD * (62 - 50 * (1 - (2 * t - 1) ** 2))
            if prev is not None:
                k.rod(prev, c, 1.5, 1.5, ck.IRON, None, 5)
            if 0 < i < n:
                k.rod(c, a.lerp(b, t) + side * sgn, 0.7, 0.7, ck.IRON, ck.THIN, 4)
            prev = c
        for q, e in ((a, -d * 40), (b, d * 44)):
            k.rod(q + side * sgn + UPWARD * 62, q + side * sgn + e, 1.4, 1.4, ck.IRON, None, 5)
    for x, y, h in ((-112, 38, 96), (112, 26, 90), (46, 44, 84)):
        wp.cedar(k, spot(x, y), h)
    for x, y, w in ((-26, 48, 44), (34, 46, 40), (-40, 58, 34), (54, 30, 36), (26, 66, 26), (-20, 64, 24)):
        k.rock(spot(x, y) + UPWARD * 10, (w, w * 0.8, w * 0.8), cv.STRATA[k.rng.randrange(8)], upright=0.7)


def tower_light(k, p, h):
    k.lathe(p, [(26, 0, None), (24, 14, MARBLE), (19, 15, LIMEWASH), (13, h, LIMEWASH), (19, h + 3, ck.rgb("d9cdb6")), (19, h + 8, ck.rgb("d9cdb6"))], LIMEWASH, sides=18, tex=0.6)
    for i in range(2):
        z = h * (0.34 + 0.3 * i)
        r = 19 - 6 * z / h
        k.lathe(p + UPWARD * z, [(r + 0.7, 0, None), (r - 1.4, h * 0.15, ck.rgb("b04a35"))], ck.rgb("b04a35"), sides=18, tex=0.6)
    k.lathe(p + UPWARD * (h + 8), [(9, 0, None), (9, 20, ck.rgb("f3dd96"))], ck.rgb("f3dd96"), sides=10, tex=0.2)
    k.lathe(p + UPWARD * (h + 28), [(13, 0, None), (12, 4, ck.rgb("9d3d2c")), (0.1, 17, ck.rgb("9d3d2c"))], ck.rgb("9d3d2c"), sides=12, tex=0.5)


def lighthouse(k):
    massif(k, blob(0, 4, 50, 26, 30, 0.10, 0.6), 74, 0.16, 4)
    massif(k, blob(10, -4, 28, 13, 24, 0.10, 1.9), 112, 0.12, 2, col=3)
    base = spot(12, -4) + UPWARD * 112
    tower_light(k, base, 170)
    n = len(k.verts)
    tiled(k, -20, 6, 140, 110, 70, 38, 0.5, 0, LIMEWASH)
    k.dry_wall([spot(-44, 6), spot(-24, 18), spot(-2, 23)], 2, 9, 13, 20)
    for i in range(n, len(k.verts)):
        k.verts[i] = k.verts[i] + UPWARD * 74
    for x, y, w in ((-56, 14, 40), (-46, -16, 46), (48, 20, 44), (56, -4, 38), (10, 34, 34), (-24, 33, 30)):
        k.rock(spot(x, y) + UPWARD * 10, (w, w * 0.85, w * 0.9), cv.STRATA[k.rng.randrange(8)], upright=0.7)
    dress.leaves(k, spot(28, 12) + UPWARD * 86, 15, wp.PINE, 7)


def port(k):
    """White and blue houses round a stone quay; the mole runs out to sea, up the screen."""
    earth(k, TILE * 1.05, ck.rgb("d9b88a"), 0.06)
    # The basin.
    k.prism(blob(30, -26, 46, 22, 30, 0.05, 1.3), 0, 2.2, ck.rgb("4d8a8d"), None, 0.3, top=WATER)
    quay = [(-22, -28), (-16, -12), (6, -1), (34, 0), (62, -10)]
    for (x0, y0), (x1, y1) in zip(quay, quay[1:]):
        a, b = spot(x0, y0), spot(x1, y1)
        d = b - a
        k.obox((a + b) / 2, (d.length + 16, 26, 13), math.degrees(math.atan2(d.y, d.x)), k.shade(MARBLE, 0.04), None, 1.0)
    mole = [(-22, -28), (-6, -46), (22, -58), (50, -58)]
    for (x0, y0), (x1, y1) in zip(mole, mole[1:]):
        a, b = spot(x0, y0), spot(x1, y1)
        d = b - a
        k.obox((a + b) / 2, (d.length + 14, 22, 17), math.degrees(math.atan2(d.y, d.x)), k.shade(PAVING, 0.04), None, 1.0)
    p = spot(52, -58) + UPWARD * 17
    k.lathe(p, [(9, 0, None), (6.5, 44, LIMEWASH), (9, 46, LIMEWASH), (0.1, 60, ck.rgb("9d3d2c"))], LIMEWASH, sides=12, tex=0.5)
    for x, y, turn, col in ((4, -20, 30, "eadfc6"), (28, -14, -20, "cf8f5a"), (44, -30, 10, "eadfc6"), (16, -38, 50, "c9d3cf")):
        k.frame = Matrix.Translation(spot(x, y) + UPWARD * 1) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(0.72, 4)
        wp.boat(k, ck.rgb(col))
        done(k)
    walls = (LIMEWASH, ck.rgb("e3ecec"), ck.rgb("efe0c2"))
    for i, (x, y, w, l, h) in enumerate(((-58, -14, 120, 120, 80), (-34, -2, 130, 120, 92), (-52, 14, 120, 130, 76), (-24, 17, 130, 120, 84), (4, 16, 120, 120, 78), (32, 18, 130, 120, 86), (-6, 34, 120, 110, 70), (54, 6, 110, 110, 72))):
        if i % 2:
            tiled(k, x, y, w, l, h, 40, 0.46, 0, walls[i % 3])
        else:
            terrace_house(k, x, y, w, l, h, 0.46, 0, walls[i % 3])
    for x, y in ((14, 6), (20, 7), (17, 8)):
        k.barrel(spot(x, y) + UPWARD * 2, 8, 18)
    wp.palm(k, spot(-66, 20), 120)
    wp.oak(k, spot(62, 22), 88)


def peak(k):
    """A great range, sheer and snowy: ridges of pale limestone, snow where it can lie, cedars at its foot."""
    earth(k, TILE * 1.46, ck.rgb("98a55f"), 0.05)
    wide, long, n = TILE * 1.78, TILE * 1.78, 120
    tall = 330.0
    seed = Vector((3.7, 9.1, 0.4))
    # The heads of the range, along the screen: (right, down) in map px, height, how broad.
    heads = [(-62, 6, 0.62, 30), (-36, -2, 0.78, 32), (-4, -6, 1.02, 36), (28, 0, 0.84, 33), (52, 6, 0.74, 28), (78, 10, 0.46, 24), (-88, 12, 0.40, 24)]

    def height(p):
        # Back to map px: right and down on the screen.
        right, down = (p.x + p.y) * ck.S45 / 2.5, (p.x - p.y) * ck.S45 / 5.0
        edge = 1.0 - max(abs(p.x) / wide, abs(p.y) / long)
        rough = 0.0
        amp, freq = 1.0, 1 / 95.0
        for _ in range(5):
            rough += amp * (1 - abs(noise.noise(Vector((p.x * freq, p.y * freq, 0)) + seed)) * 2.4)
            amp *= 0.5
            freq *= 2.05
        h = 0.0
        for hx, hy, a, r in heads:
            d = math.hypot(right - hx, (down - hy) * 2.1) / r
            h = max(h, a * max(0.0, 1.0 - d * 0.62) ** 1.15)
        return max(0.0, tall * (h * (0.74 + 0.24 * rough) + 0.05 * rough * (h > 0)) * min(1.0, edge * 6))
    pts = []
    for i in range(n + 1):
        for j in range(n + 1):
            p = Vector(((i / n * 2 - 1) * wide, (j / n * 2 - 1) * long, 0))
            p.z = height(p)
            pts.append(p)
    groups = {"snow": [], "shade": [], "rock": [], "dark": [], "grass": []}
    for i in range(n):
        for j in range(n):
            q = [i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1]
            c = [pts[a] for a in q]
            z = sum(p.z for p in c) / 4
            if max(p.z for p in c) < 2:
                continue
            # The slope over a few faces, so snow lies in fields and not in specks.
            i0, i1, j0, j1 = max(0, i - 1), min(n, i + 2), max(0, j - 1), min(n, j + 2)
            d = [pts[a * (n + 1) + b] for a, b in ((i0, j0), (i1, j0), (i1, j1), (i0, j1))]
            nor = (d[2] - d[0]).cross(d[3] - d[1]).normalized()
            flat = abs(nor.z)
            line = tall * 0.30 + 60 * noise.noise(Vector((c[0].x / 70, c[0].y / 70, 2)))
            if z > line and flat > 0.44 - (z - line) / tall * 0.55:
                groups["snow" if nor.x < 0.42 else "shade"].append(q)
            elif z < tall * 0.17 + 14 * noise.noise(Vector((c[0].x / 40, c[0].y / 40, 5))) and flat > 0.5:
                groups["grass"].append(q)
            else:
                groups["rock" if flat > 0.42 else "dark"].append(q)
    colours = {"snow": SNOW, "shade": SNOW_SHADE, "rock": ck.rgb("b9a990"), "dark": ck.rgb("9c8c78"), "grass": ck.rgb("98a55f")}
    a, b, c = k.ink(), k.ink(), k.ink()
    base = {"snow": a, "shade": a, "rock": b, "dark": b, "grass": c}
    for name, faces in groups.items():
        k.mesh(pts, faces, colours[name], base[name], 1.0)
    for x, y, h in ((-100, 26, 100), (-86, 34, 88), (-66, 38, 106), (-46, 48, 92), (-22, 56, 104), (2, 64, 90), (22, 56, 100), (44, 48, 90), (66, 38, 102), (88, 28, 92), (104, 18, 84), (-112, 14, 84), (12, 50, 84), (-34, 40, 84), (54, 34, 80)):
        wp.cedar(k, spot(x, y), h)


def oasis(k):
    earth(k, TILE * 1.62, ck.rgb("cfa468"), 0.07)
    k.prism(blob(0, 6, 98, 47, 44, 0.05, 0.4), 0, 2.5, ck.rgb("8f9a4e"), None, 0.8, top=ck.rgb("a3ae5c"))
    for cx, cy, rx, ry, s in ((-6, 20, 38, 14, 1.0), (44, -8, 22, 9, 2.0)):
        k.prism(blob(cx, cy, rx + 4, ry + 2.5, 40, 0.07, s), 2, 4, ck.rgb("7f7a45"), None, 0.6)
        k.prism(blob(cx, cy, rx, ry, 40, 0.07, s), 4, 5, WATER, None, 0.2, top=ck.rgb("66aaa8"))
    walls = (MUD, ck.rgb("d8ab78"), ck.rgb("c4925f"))
    for i, (x, y, w, l, h) in enumerate(((-62, -26, 120, 120, 80), (-38, -34, 130, 120, 98), (-14, -38, 120, 120, 84), (-50, -14, 120, 110, 70), (-24, -20, 120, 120, 76))):
        terrace_house(k, x, y, w, l, h, 0.48, 0, walls[i % 3])
    p = spot(-28, -30)
    k.prism([(p.x - 15, p.y - 15), (p.x + 15, p.y - 15), (p.x + 15, p.y + 15), (p.x - 15, p.y + 15)], 0, 132, MUD, None, 0.8)
    k.box(p.x - 19, p.x + 19, p.y - 19, p.y + 19, 132, 139, ck.rgb("d8ab78"), None, 0.7)
    for i in range(3):
        c = spot(20 + i * 12, 22 + i * 3 - 3)
        k.box(c.x - 9, c.x + 9, c.y - 34, c.y + 34, 2, 6, wp.FURROW, None, 0.9)
        for j in range(6):
            dress.leaves(k, Vector((c.x, c.y - 28 + j * 11, 10)), 7, k.shade(ck.rgb("8fae52"), 0.14), 3)
    spots = []
    rng = random.Random(5)
    for _ in range(900):
        x, y = rng.uniform(-104, 104), rng.uniform(-34, 54)
        if (x / 104) ** 2 + ((y - 8) / 48) ** 2 > 1 or ((x + 6) / 45) ** 2 + ((y - 20) / 19) ** 2 < 1 or ((x - 44) / 27) ** 2 + ((y + 8) / 13) ** 2 < 1:
            continue
        if abs(x + 6) < 50 and y > 18:
            continue
        if x < 0 and y < -6 and x > -78 or (12 < x < 56 and 12 < y < 34):
            continue
        if all(math.hypot(x - a, (y - b) * 2) > 17 for a, b in spots):
            spots.append((x, y))
    for x, y in sorted(spots, key=lambda q: q[1]):
        wp.palm(k, spot(x, y), rng.uniform(112, 176))


def ksar(k):
    """A town of the M'zab: cubes of houses climbing a hill to one tall tower, a wall round their foot."""
    earth(k, TILE * 1.52, ck.rgb("cfa468"), 0.05)
    hill = 172.0
    steps = 6
    for i in range(steps):
        r = 1 - i / steps * 0.80
        k.prism(blob(0, -2, 92 * r, 43 * r, 36, 0.035, 0.8), hill * i / steps if i else 0, hill * (i + 1) / steps, MUD, None, 0.9)
    walls = (ck.rgb("e2c194"), ck.rgb("efe1c6"), ck.rgb("d3a673"), LIMEWASH, ck.rgb("a9c3cf"), ck.rgb("dfb789"))
    rng = random.Random(11)
    cubes = []
    for ringn in range(steps):
        r = 1 - ringn / steps * 0.80
        n = max(5, round(27 * r))
        for i in range(n):
            a = math.tau * (i + 0.5 * (ringn % 2)) / n
            cubes.append((math.cos(a) * 84 * r, -2 + math.sin(a) * 39 * r, hill * ringn / steps))
    for x, y, z in sorted(cubes, key=lambda q: q[1] - q[2] * 0.02):
        p = spot(x, y)
        w, l, h = rng.uniform(17, 26), rng.uniform(17, 26), rng.uniform(34, 56)
        col = walls[min(len(walls) - 1, int(rng.random() ** 1.3 * len(walls)))]
        k.box(p.x - w, p.x + w, p.y - l, p.y + l, z - 20 if z else 0, z + h, col, None, 0.7)
        k.box(p.x - w + 4, p.x + w - 4, p.y - l + 4, p.y + l - 4, z + h, z + h + 0.8, tuple(c * 0.86 for c in col), None, 0.7)
        if rng.random() < 0.7:
            k.box(p.x - 4, p.x + 4, p.y - l - 0.8, p.y - l + 1, z + h * 0.45, z + h * 0.45 + 9, ck.DARK, None, 0.1)
        if rng.random() < 0.7:
            k.box(p.x + w - 1, p.x + w + 0.8, p.y - 4, p.y + 4, z + h * 0.45, z + h * 0.45 + 9, ck.DARK, None, 0.1)
    # The tower: narrower as it rises, four horns on it.
    p = spot(0, -4)
    z0, z1 = hill * 0.9, hill + 168
    a, b = 24, 12
    pts = [(p.x + sx * r, p.y + sy * r, z) for r, z in ((a, z0), (b, z1)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    k.mesh(pts, [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]], ck.rgb("e6cda2"), None, 0.8)
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        k.rod((p.x + sx * b, p.y + sy * b, z1 - 2), (p.x + sx * (b + 1), p.y + sy * (b + 1), z1 + 15), 3.4, 1.0, ck.rgb("e6cda2"), None, 6)
    for z in (0.35, 0.6, 0.82):
        r = a + (b - a) * z
        zz = z0 + (z1 - z0) * z
        k.box(p.x - 3, p.x + 3, p.y - r - 0.8, p.y - r + 1, zz, zz + 12, ck.DARK, None, 0.1)
        k.box(p.x + r - 1, p.x + r + 0.8, p.y - 3, p.y + 3, zz, zz + 12, ck.DARK, None, 0.1)
    for x, y, h in ((-108, 22, 140), (-96, 32, 160), (-80, 38, 132), (92, 30, 150), (106, 20, 134), (72, 42, 140), (0, 58, 146), (14, 60, 126), (-18, 58, 120)):
        wp.palm(k, spot(x, y), h)


def camel(k, p, turn, load, step):
    """A dromedary walking; `step` shifts its legs."""
    k.frame = Matrix.Translation(p) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(0.92, 4)
    col = k.shade(CAMEL, 0.06)
    for i, (x, y) in enumerate(((-17, -5), (-17, 5), (17, -5), (17, 5))):
        s = math.sin(step + (0, math.pi, math.pi * 0.5, math.pi * 1.5)[i]) * 9
        k.rod((x, y, 40), (x + s * 0.4, y, 20), 4.0, 2.6, col, None, 7)
        k.rod((x + s * 0.4, y, 20), (x + s, y, 0), 2.6, 2.4, col, None, 7)
    k.stone(Vector((0, 0, 46)), (54, 23, 25), 0, col, jitter=0.05, round_=1.0, tex=0.5)
    k.stone(Vector((-2, 0, 60)), (24, 15, 18), 0, col, jitter=0.05, round_=1.0, tex=0.5)
    k.rod((24, 0, 48), (39, 0, 46), 6.5, 5.0, col, None, 8)
    k.rod((38, 0, 45), (46, 0, 72), 5.0, 3.8, col, None, 8)
    k.stone(Vector((52, 0, 74)), (21, 9, 10), 0, col, jitter=0.05, round_=1.0, tex=0.4)
    k.rod((-27, 0, 48), (-32, 0, 30), 1.4, 1.0, col, None, 5)
    if load:
        for s in (-1, 1):
            k.stone(Vector((-2, s * 15, 48)), (30, 13, 24), 0, k.shade(load, 0.06), jitter=0.08, round_=0.9, tex=0.8)
        k.box(-15, 11, -12, 12, 66, 69, CLOTH, None, 0.7)
    done(k)


def walker(k, p, col):
    k.lathe(p, [(8.5, 0, None), (7.5, 24, col), (6, 40, col), (3, 46, col)], col, sides=10, tex=0.6)
    k.stone(p + UPWARD * 51, (10, 10, 11), 0, ck.rgb("efe7d8"), jitter=0.05, round_=1.0, tex=0.3)


def caravan(step):
    def build(k):
        for i, load in enumerate((ck.rgb("d0b487"), None, ck.rgb("a8794c"), ck.rgb("d0b487"))):
            camel(k, spot(-42 + i * 25, -21 + i * 12.5), -0, load, step + i * 1.3)
        walker(k, spot(52, 26), ck.rgb("4f6d86"))
        walker(k, spot(-60, -29), ck.rgb("8a6a4c"))
    return build


def khaima(k):
    """Two low tents of the nomads, brown and striped, with their fire."""
    for x, y, s in ((-16, -5, 1.0), (18, 4, 0.82)):
        c = spot(x, y)
        w, l, h = 62 * s, 44 * s, 38 * s
        k.canvas([c + Vector((-w, l, 9)), c + Vector((w, l, 9)), c + Vector((w * 0.9, 0, h)), c + Vector((-w * 0.9, 0, h))], sag=5, col=ck.rgb("6b4a35"), n=9, folds=0.4)
        k.canvas([c + Vector((-w * 0.9, 0, h)), c + Vector((w * 0.9, 0, h)), c + Vector((w, -l, 13)), c + Vector((-w, -l, 13))], sag=5, col=ck.rgb("7c4a3a"), n=9, folds=0.4)
        for sx in (-1, 0, 1):
            k.rod(c + Vector((sx * w * 0.8, -l, 0)), c + Vector((sx * w * 0.8, -l, 14)), 1.6, 1.4)
    put(k, 2, 13, 0, 0.6)
    still.fire(k)
    done(k)


SIGHTS = {
    "sight_roman_city": roman_city, "sight_gorge": gorge, "sight_lighthouse": lighthouse, "sight_port": port, "sight_peak": peak, "sight_oasis": oasis, "sight_ksar": ksar,
}
DESERT = {"caravan_1": caravan(0.0), "caravan_2": caravan(math.pi * 0.5), "caravan_3": caravan(math.pi), "caravan_4": caravan(math.pi * 1.5), "khaima_1": khaima}
