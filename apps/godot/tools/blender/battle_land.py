"""The battlegrounds (art/battle/ground/<place>[_<land>].webp): real land, made with the camp's own tools. Each is a height map of terraces, cliffs, soft
rises, worn earth, roads and water (camp_valley.py) with what stands on it built in 3D, all in one light. Run from apps/godot:

  blender -b -P tools/blender/battle_land.py -- [place ...]            the pictures, and data/battle-grounds.json
  blender -b -P tools/blender/battle_land.py -- preview <out.png> <place> [scale]     a quick look at one, with its trees
  LAND=vietnam or LAND=island before it: the same places as that land has them

For each place the game gets:
  <place>.webp          the ground, with the shade of everything that stands on it
  <place>_after.webp    the part of it that a blast changes (a gate blown in, a truck burnt out, a bunker fallen)
  <place>_water.webp    where there is water, for the game to move it (visuals/parts/water.gdshader)
and in data/battle-grounds.json its lines, its flag, its trees and its grass, which the game draws itself (battle_stock.py), so they stir in the wind and the
fighters pass behind them.

Points are (x, y) in the picture's own units, 768 wide; one unit is one painting px, so a person (88 px) is as tall here as in the camp. Fronts lie along FRONT.
"""

import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
import numpy as np  # noqa: E402

import camp_dress as cd  # noqa: E402
import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402
import camp_valley as cv  # noqa: E402
import world_props  # noqa: E402,F401  (first: it and the map's other builders import each other)

LAND = os.environ.get("LAND", "")
WIDE, HIGH = 768, 1200
# Where the picture's corner is on the painting.
X0, Y0 = 384, 776
# Sheet px per unit, and how much finer it is rendered before it is averaged down.
DETAIL = 1.75
SHRINK = 1 if os.environ.get("DRAFT") else 2
# The front both sides lie along: square to the way ours aim (figure.json "turn").
FRONT = 18.0
UP = Vector((0, 0, 1))
DATA = os.path.join(os.getcwd(), "data", "battle-grounds.json")
OUT = os.path.join(os.getcwd(), "art", "battle", "ground")
rgb = ck.rgb
WALL, PALE, WALL_DARK, CONCRETE = rgb("c0a67c"), rgb("dccba6"), rgb("9c855f"), rgb("b5aa93")
KHAKI, KHAKI_DARK = rgb("8f8860"), rgb("6c694a")


def px(x, y):
    return x + X0, y + Y0


def level(z, points, steep=0.34):
    """A level of land: its height, its outline as it shows in the picture, and how it falls away (below 1 rock in layers, above 1 a soft slope)."""
    return (z, [px(x, y) for x, y in points], steep)


def box_of(x0, y0, x1, y1):
    return [(x0, y1), ((x0 + x1) / 2, y1), (x1, y1), (x1, y0), (x0, y0)]


class Scene:
    """What one place is made of. `levels` lowest first; `things(k, ground, after)` builds what stands there; `trees` [(stock name, x, y, z, size)]."""

    def __init__(self, lines, levels, things, trees=(), flag=(400, 400), worn=(), road=None, tracks=(), stream=(), pools=(), blast=None, after=None, lush=0.0, sand=False, colours=None, gate=False, strata=None,
                 falls=(), lights=(), smokes=(), cover=None, air="dust", tint=None, home=False, bare=False, grass=46, ramps=(), pebbles=26, dunes=()):
        self.lines, self.levels, self.things, self.trees, self.flag = lines, levels, things, trees, flag
        self.worn, self.road, self.tracks, self.stream, self.pools = worn, road, tracks, stream, pools
        self.blast, self.after, self.lush, self.sand, self.colours, self.gate, self.strata = blast, after, lush, sand, colours or {}, gate, strata
        self.falls, self.lights, self.smokes, self.cover, self.air, self.tint, self.home, self.bare, self.grass, self.ramps, self.pebbles, self.dunes = falls, lights, smokes, cover, air, tint, home, bare, grass, ramps, pebbles, dunes

    def shape(self):
        """Gives the land's builder this place instead of the camp."""
        cv.U0, cv.U1, cv.B0, cv.B1, cv.STEP_U, cv.STEP_B = 200, 1336, -1560, 1760, 2.0, 1.6
        cv.LEVELS = [(z, pts, steep) for z, pts, steep in self.levels]
        cv.PATHS = [("ramp", [(*px(x, y), z) for x, y, z in pts], half, blend) for pts, half, blend in self.ramps]
        cv.RICE, cv.DRY, cv.SEA = [], (), None
        cv.RIDGE = [(300, -3000, 900), (700, -3000, 900), (700, -3400, 900)]
        cv.STREAM = [([(*px(x, y), z) for x, y, z in pts], half, deep) for pts, half, deep in self.stream]
        cv.POOLS = [((*px(x, y), z), w, h, deep) for x, y, z, w, h, deep in self.pools]
        cv.WORN = [(*px(x, y), z, w, d) for x, y, z, w, d in self.worn]
        cv.ROAD = self.road[0] if self.road else -5000
        cv.ROAD_LINE = [(*px(x, y), cv.ROAD) for x, y in (self.road[1] if self.road else ((0, 0), (10, 0)))]
        cv.TRACKS = [([(*px(x, y), z) for x, y, z in pts], half) for pts, half in self.tracks]
        cv.LUSH, cv.SAND_BELOW = self.lush, 5000 if self.sand else None
        for key, value in self.colours.items():
            setattr(cv, key, rgb(value))
        if self.strata:
            cv.STRATA[:] = [rgb(c) for c in self.strata]
        cd.FALLS = [((*px(a[0], a[1]), a[2]), (*px(b[0], b[1]), b[2]), w) for a, b, w in self.falls]
        cv._land = None
        return cv.land()


class Ground:
    """Finds the real ground under a point of the picture, and sets the kit's frame there."""

    def __init__(self, land):
        self.land = land

    def at(self, x, y, z=0.0):
        return self.land.at(*px(x, y), z)

    def put(self, k, x, y, z=0.0, turn=0.0, scale=1.0, front=True):
        k.frame = Matrix.Translation(self.at(x, y, z)) @ Matrix.Rotation(math.radians(turn + (FRONT if front else 0.0)), 4, "Z") @ Matrix.Scale(scale, 4)


def free(k):
    k.frame = Matrix.Identity(4)


# --- what is built ------------------------------------------------------------------------------------------------------------------------

def merlons(k, x0, x1, y, z, col, gaps=(), size=(20, 16, 17), step=34):
    n = max(1, round((x1 - x0) / step))
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n
        if not any(a < x < b for a, b in gaps):
            k.box(x - size[0] / 2, x + size[0] / 2, y - size[1] / 2, y + size[1] / 2, z, z + size[2], k.shade(col, 0.05), None, 0.9)


def courses(k, x0, x1, y, z0, z1, col, n=26, depth=1.6):
    """Single stones that stand out of a plastered wall, so it does not read as a flat board."""
    for _ in range(n):
        x, z = k.rng.uniform(x0 + 10, x1 - 30), k.rng.uniform(z0 + 4, z1 - 16)
        w, h = k.rng.uniform(18, 34), k.rng.uniform(9, 14)
        k.box(x, x + w, y - depth, y + 2, z, z + h, k.shade(col, 0.1), None, 0.9)


def rubble(k, x, y, wide, deep, n, col, big=26):
    for _ in range(n):
        s = k.rng.uniform(0.35, 1.0) * big
        a = k.rng.uniform(-1, 1)
        k.stone((x + a * wide, y - abs(k.rng.gauss(0, 0.5)) * deep, s * 0.3), (s * 1.3, s, s * 0.8), k.rng.uniform(0, 180), k.shade(col, 0.12), jitter=0.25, roll=k.rng.uniform(-30, 30))


def planks(k, x, y, wide, deep, n, col=ck.WOOD):
    for _ in range(n):
        cx, cy, t = x + k.rng.uniform(-1, 1) * wide, y - k.rng.uniform(0, 1) * deep, k.rng.uniform(0, math.pi)
        l = k.rng.uniform(16, 46)
        d = Vector((math.cos(t), math.sin(t), k.rng.uniform(-0.05, 0.25)))
        k.rod(Vector((cx, cy, 4)) - d * l / 2, Vector((cx, cy, 5)) + d * l / 2, 3.4, 2.8, k.shade(col, 0.2), None, 4, 0.9)


def scorched(k, x, y, r, col=rgb("3c3028")):
    """Burnt ground, in patches that thin out from the middle."""
    n = 40
    for s, c in ((1.0, tuple(a * 0.55 + b * 0.45 for a, b in zip(col, cv.DUST))), (0.66, col)):
        pts = [(x + math.cos(math.tau * i / n) * r * s * (1 + 0.16 * math.sin(i * 1.9) + k.rng.uniform(-0.08, 0.08)), y + math.sin(math.tau * i / n) * r * 0.8 * s * (1 + 0.14 * math.cos(i * 2.3) + k.rng.uniform(-0.08, 0.08))) for i in range(n)]
        k.mesh([(a, b, 1.2 if s == 1.0 else 1.9) for a, b in pts], [list(range(n))], c, ck.LAND, 0.9)


def square_tower(k, x, y, r, h, col=WALL, top=PALE, foot=WALL_DARK, slits=2, broken=False):
    k.box(x - r - 6, x + r + 6, y - r - 6, y + r + 6, -6, 24, foot, None, 1.0)
    k.box(x - r, x + r, y - r, y + r, 20, h, k.shade(col, 0.03), None, 0.9)
    k.box(x - r - 5, x + r + 5, y - r - 5, y + r + 5, h, h + 9, top, None, 0.8)
    for q in (-r, r):
        for i in range(3):
            d = -r + r * i
            if broken and (i + (q > 0)) % 2:
                continue
            k.box(x + d - 9, x + d + 9, y + q - 7, y + q + 7, h + 9, h + 26, k.shade(col, 0.05), None, 0.9)
            k.box(x + q - 7, x + q + 7, y + d - 9, y + d + 9, h + 9, h + 26, k.shade(col, 0.05), None, 0.9)
    for s in range(slits):
        z = 60 + (h - 90) * (s + 0.5) / slits
        k.box(x - 5, x + 5, y - r - 1.6, y - r + 1, z, z + 26, ck.DARK, None, 0.1)
        k.box(x + r - 1, x + r + 1.6, y - 5, y + 5, z, z + 26, ck.DARK, None, 0.1)
    courses(k, x - r, x + r, y - r, 30, h - 10, tuple(c * 0.88 for c in col), 9)


def gateway(k, half, h, deep, col, stone, after, iron=False):
    """An arched gate in a wall whose face is at y = 0: two leaves of planks, or what is left of them."""
    n = 12
    ring_ = [(math.cos(math.pi * i / n), math.sin(math.pi * i / n)) for i in range(n + 1)]
    spring = h - half
    # The dark inside.
    k.mesh([(-half, -1.0, 0), (half, -1.0, 0)] + [(c * half, -1.0, spring + s * half) for c, s in ring_], [list(range(n + 3))], rgb("17110d") if after else ck.DARK, None, 0.1)
    for i in range(n):
        if after and i in (3, 4, 7):
            continue
        a, b = (math.pi * (i + 0.08) / n), (math.pi * (i + 0.92) / n)
        r0, r1 = half, half + 20
        k.prism_face = None
        pts = [(math.cos(t) * r, y, spring + math.sin(t) * r) for y in (-9.0, 2.0) for r, t in ((r0, a), (r1, a), (r1, b), (r0, b))]
        k.mesh(pts, [[0, 1, 2, 3], [3, 2, 1, 0], [1, 5, 6, 2], [0, 3, 7, 4], [0, 4, 5, 1], [2, 6, 7, 3]], k.shade(stone, 0.08), None, 0.8)
    for s in (-1, 1):
        for j in range(max(2, int(spring / 24))):
            if after and (j + s) % 4 == 0:
                continue
            a0 = half if s > 0 else -half - 20
            k.box(a0, a0 + 20, -9, 2, j * spring / max(2, int(spring / 24)) + 1, (j + 1) * spring / max(2, int(spring / 24)) - 1, k.shade(stone, 0.08), None, 0.8)
    if after:
        # One leaf hangs, the other lies in pieces before the gate.
        k.mesh([(-half, -3, 2), (-half + 26, -24, 0), (-half + 30, -22, h * 0.52), (-half, -3, h * 0.60)], [[0, 1, 2, 3], [3, 2, 1, 0]], rgb("4a3222"), None, 0.9)
        planks(k, 6, -26, half * 1.5, 90, 22, rgb("5a3d28"))
        rubble(k, 0, -18, half * 1.7, 70, 34, stone)
        scorched(k, 0, -66, half * 2.1)
        return
    wood = rgb("6e4a30") if not iron else rgb("37323a")
    m = 8
    for i in range(m):
        x0, x1 = -half + 2 * half * i / m + 0.6, -half + 2 * half * (i + 1) / m - 0.6
        mid = (x0 + x1) / 2
        top = spring + math.sqrt(max(0.0, half * half - mid * mid))
        k.box(x0, x1, -4, -1, 0, top, k.shade(wood, 0.08), None, 0.8)
    for z in (0.18, 0.52, 0.8):
        k.box(-half * (0.98 if z < 0.7 else 0.84), half * (0.98 if z < 0.7 else 0.84), -6.4, -4, h * z, h * z + 7, ck.IRON, None, 0.3)
        for i in range(7):
            k.rod((-half * 0.8 + i * half * 0.266, -6.4, h * z + 3.5), (-half * 0.8 + i * half * 0.266, -8.4, h * z + 3.5), 1.8, 1.2, ck.IRON, None, 6, 0.1)
    k.box(-1.6, 1.6, -5.4, -4, 0, h, ck.DARK, None, 0.1)


def fort(k, g, after):
    """The fort's own front: a long wall with a gate between two towers, roofs behind it, a ditch and wire before it."""
    g.put(k, 440, 350)
    # Behind the wall.
    for x, w, h, roof in ((-210, 190, 236, True), (150, 230, 218, True), (330, 120, 260, False)):
        k.box(x - w / 2, x + w / 2, 90, 220, 0, h, CONCRETE, None, 0.9)
        if roof:
            k.mesh([(x - w / 2 - 10, 78, h), (x + w / 2 + 10, 78, h), (x + w / 2 + 10, 232, h), (x - w / 2 - 10, 232, h), (x - w / 2 - 10, 155, h + 58), (x + w / 2 + 10, 155, h + 58)], [[0, 1, 5, 4], [2, 3, 4, 5], [1, 2, 5], [3, 0, 4]], rgb("a5573c"), None, 1.0)
            k.tiled_slope((x - w / 2 - 10, 78, h), (x + w / 2 + 10, 78, h), (x - w / 2 - 10, 155, h + 58), 6, 17.0)
        for i in range(3):
            k.box(x - w / 2 + w * (i + 0.5) / 3 - 9, x - w / 2 + w * (i + 0.5) / 3 + 9, 88.4, 91, h - 52, h - 20, ck.DARK, None, 0.1)
    for a, b in ((-620, -48), (48, 560)):
        k.box(a, b, 0, 34, -10, 156, k.shade(WALL, 0.02), None, 0.9)
        k.box(a, b, -6, 40, -10, 22, WALL_DARK, None, 1.0)
        k.box(a, b, -3, 37, 150, 158, PALE, None, 0.8)
        merlons(k, a, b, 6, 158, WALL, ((60, 130),) if after else ())
        courses(k, a, b, 0, 24, 148, tuple(c * 0.88 for c in WALL), 34)
    k.box(-50, 50, 0, 34, 118, 178, k.shade(WALL, 0.02), None, 0.9)
    merlons(k, -50, 50, 6, 178, WALL, ((-60, 4),) if after else ())
    for x in (-84, 84):
        square_tower(k, x, 10, 36, 214, broken=after and x > 0)
    square_tower(k, -350, 8, 46, 230, slits=2)
    square_tower(k, 372, 8, 46, 226, slits=2)
    gateway(k, 44, 112, 34, WALL, PALE, after)
    free(k)
    # Before it: bags in a half ring, wire on stakes.
    if not after:
        pass
    wire(k, g, [(40, 352), (150, 372), (262, 396)])
    wire(k, g, [(560, 452), (668, 470), (790, 498)])
    for x, y, t in ((60, 318, 0), (610, 430, 4)):
        g.put(k, x, y, 0, t)
        k.sandbags([Vector((-80, 0, 0)), Vector((0, -8, 0)), Vector((80, 0, 0))], 4)
        free(k)


def wire(k, g, points, h=34, z=0.0):
    pts = [g.at(x, y, z) for x, y in points]
    for a, b in zip(pts, pts[1:]):
        n = max(1, round((b - a).length / 46))
        d = (b - a).normalized()
        side = d.cross(UP) * 13
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            for s in (1, -1):
                k.rod(p - side * s, p + side * s * 0.4 + UP * h, 2.4, 1.8, ck.SHADE, None, 5)
        for q, off in ((0.85, 0.3), (0.85, -0.3), (0.42, 0.7)):
            k.rod(a + side * off + UP * h * q, b + side * off + UP * h * q, 0.8, 0.8, ck.DARK, ck.THIN, 4)
        for i in range(n * 3):
            c, r = a.lerp(b, (i + 0.5) / (n * 3)) + UP * h * 0.6, 10.0
            ring_ = [c + d * (math.cos(t) * r + (t - 3.1) * 1.6) + UP * math.sin(t) * r for t in (math.tau * j / 9 for j in range(10))]
            for p, q in zip(ring_, ring_[1:]):
                k.rod(p, q, 0.7, 0.7, ck.SHADE, ck.THIN, 3)


def truck(k, g, x, y, turn, cover=KHAKI, burnt=False, z=0.0, scale=3.0):
    """An army truck at a person's own scale (world_posts.truck), or what is left of one."""
    import world_posts as wp
    keep = wp.put, wp.done, wp.OLIVE, wp.OLIVE_DARK, wp.GLASS, wp.RUBBER
    wp.put = lambda k_, x_, y_, t_, s_: g.put(k_, x, y, z, turn, scale)
    wp.done = lambda k_: None
    if burnt:
        wp.OLIVE, wp.OLIVE_DARK, wp.GLASS, wp.RUBBER = rgb("4a4038"), rgb("332c28"), rgb("191513"), rgb("26211e")
    wp.truck(k, 0, 0, 0, rgb("3a322c") if burnt else cover, scale)
    wp.put, wp.done, wp.OLIVE, wp.OLIVE_DARK, wp.GLASS, wp.RUBBER = keep
    if burnt:
        # The cover burnt off its hoops, the load spilt.
        last = len(k.faces) - 10
        del k.faces[last:], k.cols[last:], k.inks[last:], k.texs[last:]
        for a in (-38, -24, -10, 3):
            pts = [Vector((a, math.cos(t) * 12.6, 20 + (math.sin(t) ** 0.55) * 21)) for t in (math.pi * i / 10 for i in range(11))]
            for p, q in zip(pts, pts[1:]):
                k.rod(p, q, 0.7, 0.7, rgb("2a2320"), None, 5)
        k.frame = k.frame @ Matrix.Scale(1 / scale, 4)
        rubble(k, 0, -50, 110, 60, 12, rgb("4b4038"), 20)
        planks(k, -20, -48, 110, 60, 14, rgb("3f2e22"))
        scorched(k, 0, -24, 128)
    free(k)


def crates(k, g, spots, z=0.0):
    import camp_still as still
    for x, y, up, size, turn in spots:
        g.put(k, x, y, z, turn)
        still.crate(k, Vector((0, 0, up)), (size, size * 0.86, size * 0.8))
        free(k)


def bunker(k, g, x, y, w, l, h, z, after=False, turn=0.0):
    """A concrete bunker with a slit, or the same with its roof fallen in."""
    g.put(k, x, y, z, turn)
    if after:
        k.box(-w / 2, w / 2, l - 14, l, 0, h * 0.7, CONCRETE, None, 0.9)
        k.box(-w / 2, -w / 2 + 14, 0, l, 0, h * 0.86, CONCRETE, None, 0.9)
        k.box(w / 2 - 14, w / 2, 0, l, 0, h * 0.36, CONCRETE, None, 0.9)
        k.box(-w / 2, -w * 0.1, 0, 14, 0, h * 0.5, CONCRETE, None, 0.9)
        k.box(-w / 2 + 14, w / 2 - 14, 14, l - 14, 0, 2, rgb("1d1613"), None, 0.3)
        k.mesh([(-w * 0.38, 6, h * 0.84), (w * 0.34, -10, 4), (w * 0.40, l * 0.7, 10), (-w * 0.34, l * 0.9, h * 0.72), (-w * 0.38, 6, h * 0.94), (w * 0.34, -10, 15), (w * 0.40, l * 0.7, 21), (-w * 0.34, l * 0.9, h * 0.82)],
               [[4, 5, 6, 7], [3, 2, 1, 0], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], PALE, None, 0.9)
        rubble(k, 0, 6, w * 0.7, 60, 30, CONCRETE)
        scorched(k, 0, -20, w * 0.8)
        free(k)
        return
    k.box(-w / 2 - 5, w / 2 + 5, -5, l + 5, 0, 12, WALL_DARK, None, 1.0)
    k.box(-w / 2, w / 2, 0, l, 8, h, CONCRETE, None, 0.9)
    k.box(-w / 2 - 9, w / 2 + 9, -9, l + 9, h, h + 13, PALE, None, 0.8)
    k.box(-w * 0.32, w * 0.32, -1.6, 2, h * 0.52, h * 0.72, ck.DARK, None, 0.1)
    k.box(w / 2 - 1, w / 2 + 1.6, l * 0.3, l * 0.7, h * 0.52, h * 0.72, ck.DARK, None, 0.1)
    courses(k, -w / 2, w / 2, 0, 12, h - 4, tuple(c * 0.9 for c in CONCRETE), 8)
    for i in range(5):
        k.stone((-w * 0.4 + i * w * 0.2, -2 + k.rng.uniform(-2, 4), h + 19), (33, 21, 13), k.rng.uniform(-8, 8), ck.SACK, jitter=0.09, round_=0.95, tex=0.4)
    free(k)


def tower_timber(k, g, x, y, h, w, z, turn=20.0):
    import world_places as pl
    keep = pl.put, pl.done
    pl.put, pl.done = (lambda k_, x_, y_: g.put(k_, x, y, z, turn)), free
    pl.timber_tower(k, 0, 0, h, w)
    pl.put, pl.done = keep


def tent(k, g, x, y, z=0.0, turn=0.0, scale=1.0, col=None):
    import camp_houses
    keep = ck.CANVAS
    ck.CANVAS = col or keep
    camp_houses.ridge_tent(k, g.at(x, y, z), turn, scale)
    ck.CANVAS = keep


def rocks(k, g, spots, col=None, z=0.0):
    for x, y, s in spots:
        k.rock(g.at(x, y, z) + UP * s * 0.22, (s * 1.7, s * 1.3, s * 1.05), upright=0.4, col=col or rgb("c7a076"), cuts=9)


def log(k, g, x0, y0, x1, y1, r, z=0.0):
    a, b = g.at(x0, y0, z) + UP * r, g.at(x1, y1, z) + UP * r
    k.rod(a, b, r, r * 0.8, cd.BARK, None, 12, 1.0)
    d = (b - a).normalized()
    for end, out, s in ((a, -d, r), (b, d, r * 0.8)):
        k.rod(end, end + out * 1.4, s * 0.84, s * 0.8, rgb("c79a62"), None, 12, 0.4)
    for t in (0.35, 0.6, 0.8):
        p = a.lerp(b, t)
        k.rod(p, p + Vector((k.rng.uniform(-10, 10), k.rng.uniform(-10, 10), r * 2.2)), r * 0.26, r * 0.12, cd.BARK, None, 6, 0.9)


# --- the places ------------------------------------------------------------------------------------------------------------------------------

LOW = [(-300, 1320), (100, 1340), (420, 1324), (760, 1350), (1100, 1320), (1100, 900), (-300, 900)]


def floor(front=1046, back=-900):
    return level(0, [(-320, front - 30), (-60, front + 6), (90, front - 14), (210, front + 12), (350, front - 4), (470, front + 20), (600, front + 2), (720, front + 26), (860, front), (1100, front + 14), (1100, back), (-320, back)], 0.36)


def edge(y, seed, sway=20):
    """A line across the picture at about `y`, never straight."""
    rng = np.random.default_rng(seed)
    a, b, c = rng.uniform(0, 6.3, 3)
    return [(x, y + math.sin(x * 0.011 + a) * sway + math.sin(x * 0.027 + b) * sway * 0.55 + math.sin(x * 0.061 + c) * sway * 0.25) for x in range(-340, 1130, 42)]


def shelf(z, y, seed, steep=0.55, sway=20, back=-1200):
    """Ground a step higher than what is before it: its edge runs across at about `y`."""
    return level(z, edge(y - z * ck.UP, seed, sway) + [(1120, back), (-340, back)], steep)


def ramp(x0, y0, z0, x1, y1, z1, half=46, blend=34):
    """A way up from one step to the next."""
    return ([(x0, y0, z0), (x0 * 0.66 + x1 * 0.34, y0 * 0.66 + y1 * 0.34, z0 * 0.72 + z1 * 0.28), (x0 * 0.34 + x1 * 0.66, y0 * 0.34 + y1 * 0.66, z0 * 0.28 + z1 * 0.72), (x1, y1, z1)], half, blend)


def side(z, left, top, bottom, reach):
    """A shoulder of rock on one side, its foot `reach` units in."""
    s = 1 if left else -1
    x = (lambda v: v) if left else (lambda v: WIDE - v)
    lift = z * ck.UP
    return level(z, [(x(-340), bottom - lift), (x(reach - 110), bottom - lift + 4), (x(reach - 52), bottom - 62 - lift), (x(reach - 14), (top + bottom) / 2 + 30 - lift), (x(reach - 20), (top + bottom) / 2 - 46 - lift), (x(reach - 46), top + 50 - lift),
                     (x(reach - 90), top - lift), (x(-340), top - lift - 20)], 0.32)


def back(z, foot, points=((-340, 0), (-60, 8), (70, -8), (190, 6), (300, -12), (410, 2), (540, -14), (660, 4), (800, -6), (1120, 0))):
    """The rock behind: its foot runs across at `foot`."""
    lift = z * (ck.UP + 0.17)
    return level(z, [(x, foot + dy - lift) for x, dy in points] + [(1120, -1400), (-340, -1400)], 0.34)


def pass_things(k, g, after):
    rocks(k, g, ((118, 470, 56), (150, 520, 34), (650, 560, 60), (622, 610, 30), (96, 760, 52), (690, 800, 46), (60, 1010, 50), (706, 1012, 58), (648, 1036, 30), (128, 1030, 26)))
    for x, y, h in ((170, 430, 0), (596, 430, 0)):
        cd.bush(k, g.at(x, y), 20, rgb("7f8f55"))


PASS = Scene({"theirs": 560, "mid": 752, "ours": 912}, [level(-200, LOW), shelf(-34, 1046, 4, 0.36, 12), shelf(0, 846, 7), shelf(36, 690, 11), side(168, True, 300, 640, 150), side(150, False, 380, 700, 138), back(224, 424), back(350, 170)], pass_things,
             trees=(("tall1", 60, 560, 168, 1.0), ("tall2", 18, 620, 168, 0.9), ("tall3", 96, 500, 168, 0.82), ("tall2", 706, 600, 150, 1.0), ("tall1", 744, 680, 150, 0.92), ("tall3", 676, 540, 150, 0.8), ("tall1", 300, 300, 224, 0.9), ("round2", 420, 300, 224, 0.8),
                    ("tall3", 210, 262, 224, 0.8), ("tall2", 500, 290, 224, 0.95), ("tall1", 560, 250, 224, 0.85), ("round1", 196, 470, 36, 0.9), ("round2", 585, 486, 36, 0.9), ("tall2", 30, 1130, -200, 1.1), ("tall1", 744, 1140, -200, 1.15), ("tall3", 110, 1170, -200, 1.0)),
             flag=(330, 500), worn=((384, 610, 36, 210, 80), (400, 770, 0, 190, 60), (360, 940, -34, 230, 60)), ramps=(ramp(330, 900, -34, 350, 800, 0), ramp(440, 760, 0, 430, 650, 36)),
             tracks=(([(340, 1030, -34), (330, 900, -34)], 26), ([(350, 800, 0), (440, 760, 0)], 26), ([(430, 650, 36), (400, 540, 36), (390, 440, 36)], 26)), lush=0.06)


def road_things(k, g, after):
    truck(k, g, 150, 352, 3, KHAKI, scale=2.7)
    truck(k, g, 398, 382, -3, rgb("a39a70"), burnt=after, scale=2.7)
    truck(k, g, 644, 410, 6, KHAKI, scale=2.7)
    log(k, g, -20, 300, 150, 330, 17)
    crates(k, g, ((300, 436, 0, 40, 8), (336, 444, 0, 36, -10), (318, 438, 33, 30, 20), (538, 470, 0, 40, -6), (180, 430, 0, 36, 14)))
    for x, y in ((520, 446), (556, 452)):
        k.barrel(g.at(x, y), 16, 40)
    rocks(k, g, ((66, 560, 52), (110, 600, 32), (704, 680, 50), (110, 980, 44), (660, 1000, 40)))


ROAD = Scene({"theirs": 524, "mid": 724, "ours": 890}, [level(-200, LOW), shelf(-36, 1040, 14, 0.36, 12), shelf(-2, 812, 17), shelf(0, 640, 19, 2.2, 14), side(140, False, 690, 930, 104), side(110, True, 740, 940, 88), back(240, 292), back(380, 60)], road_things,
             trees=(("tall1", 90, 190, 230, 0.9), ("tall2", 210, 160, 230, 1.0), ("tall3", 360, 190, 230, 0.85), ("tall1", 520, 170, 230, 0.95), ("tall2", 660, 200, 230, 0.9), ("tall3", 716, 850, 140, 0.9), ("tall1", 752, 910, 140, 1.0), ("round1", 60, 660, 0, 1.0), ("round2", 716, 600, 0, 0.9), ("tall2", 30, 880, 110, 0.9),
                    ("tall2", 28, 1130, -200, 1.15), ("tall3", 740, 1136, -200, 1.1)),
             flag=(300, 470), road=(0, [(-300, 338), (60, 360), (240, 378), (420, 396), (600, 414), (1100, 440)]), worn=((384, 540, 0, 250, 80), (370, 740, -2, 190, 60), (400, 930, -36, 220, 60)), ramps=(ramp(440, 870, -36, 420, 770, -2),),
             tracks=(([(440, 1020, -36), (440, 870, -36)], 24), ([(420, 770, -2), (380, 640, 0), (360, 470, 0)], 24)), blast=(404, 376), after=(200, 170, 640, 560), smokes=((392, 330),), lush=0.0)


def post_things(k, g, after):
    z = 64
    bunker(k, g, 556, 322, 156, 110, 92, z, after)
    bunker(k, g, 196, 286, 130, 100, 84, z)
    tower_timber(k, g, 384, 262, 210, 50, z)
    tent(k, g, 300, 330, z, 24, 1.05, rgb("8d8763"))
    import world_posts as wp
    wp.mast(k, g.at(650, 250, z), 330, 17)
    crates(k, g, ((452, 348, 0, 40, 8), (486, 352, 0, 38, -12), (468, 348, 33, 30, 16)), z)
    k.barrel(g.at(412, 354, z), 16, 40)
    for a in ([(60, 372), (170, 388), (290, 404)], [(470, 430), (590, 446), (720, 470)]):
        pts = [g.at(x, y - 28, z) for x, y in a]
        k.sandbags(pts, 3)
    wire(k, g, [(40, 430), (190, 452), (320, 470)])
    wire(k, g, [(486, 498), (620, 514), (780, 540)])
    rocks(k, g, ((64, 640, 54), (100, 690, 32), (706, 690, 54), (660, 1000, 42), (74, 980, 52)))


POST = Scene({"theirs": 544, "mid": 740, "ours": 900}, [level(-200, LOW), shelf(-36, 1040, 24, 0.36, 12), shelf(0, 826, 27), level(64, [(-320, 350), (-60, 346), (60, 356), (200, 372), (330, 384), (400, 386), (480, 402), (620, 420), (760, 446), (1100, 480), (1100, -900), (-320, -900)], 0.5), back(240, 190)], post_things,
             trees=(("tall1", 60, 130, 240, 0.95), ("tall2", 250, 110, 240, 0.9), ("tall3", 520, 120, 240, 0.95), ("tall1", 700, 140, 240, 1.0), ("round1", 74, 600, 0, 1.0), ("tall2", 720, 640, 0, 0.95), ("tall3", 30, 1130, -200, 1.1), ("tall1", 744, 1136, -200, 1.1)),
             flag=(250, 492), worn=((384, 300, 64, 400, 130), (384, 560, 0, 290, 70), (370, 740, 0, 180, 50), (380, 930, -36, 220, 60)), ramps=(ramp(350, 890, -36, 360, 780, 0), ramp(408, 480, 0, 404, 372, 64, 30, 20)),
             tracks=(([(360, 1020, -36), (350, 890, -36)], 24), ([(360, 780, 0), (420, 640, 0), (408, 480, 0)], 24)), blast=(556, 300), after=(400, 110, 760, 500), smokes=((560, 262),))

FORT = Scene({"theirs": 548, "mid": 748, "ours": 906}, [level(-200, LOW), shelf(-36, 1044, 34, 0.36, 12), shelf(0, 832, 37), side(120, True, 600, 850, 96)], fort,
             trees=(("tall1", 40, 690, 120, 0.9), ("tall3", 16, 760, 120, 1.0), ("round2", 712, 620, 0, 1.0), ("round1", 54, 480, 0, 0.85), ("tall2", 26, 1136, -200, 1.15), ("tall1", 742, 1140, -200, 1.1), ("tall3", 730, 760, 0, 0.9)),
             flag=(266, 486), worn=((420, 520, 0, 330, 110), (380, 740, 0, 190, 60), (390, 940, -36, 220, 60)), ramps=(ramp(420, 890, -36, 400, 786, 0),), blast=(440, 352), after=(250, 60, 690, 560), gate=True, tracks=(([(440, 372, 0), (440, 520, 0), (400, 786, 0)], 30), ([(420, 890, -36), (430, 1030, -36)], 26)))


def fortress_things(k, g, after):
    import world_fortress as wf
    c = dict(wf.HELD)
    s = 2.1
    g.put(k, 424, 396, 0, 0, s)
    # The keep far behind, then the wall, its towers and the gate.
    k.prism(wf.poly(40, 190, 92, 8), 0, 230, k.shade(c["wall"], 0.03), None, 1.0, top=c["top"])
    k.prism(wf.poly(40, 190, 100, 8), 222, 238, c["dark"], None, 0.9, top=c["top"])
    wf.teeth(k, 40, 190, 92, 238, 18, c["wall"])
    for a, b in ((-330, -56), (56, 300)):
        wf.curtain(k, c, (a, 14), (b, 14), 88)
    for x in (-54, 54):
        wf.tower(k, c, x, 6, 27, 128, False, 18, floors=1)
    wf.tower(k, c, -168, 10, 36, 138, True, 20, floors=2)
    wf.tower(k, c, 172, 10, 36, 134, True, 20, floors=2)
    k.box(-34, 34, 2, 26, 66, 104, c["dark"], None, 0.9)
    for x in (-25, -8, 9, 26):
        k.box(x - 6, x + 6, 2, 26, 104, 116, c["top"], None, 0.8)
    for x in (-104, 104):
        wf.drape(k, c, x, 0, 30, 82, 13)
    g.put(k, 424, 396)
    gateway(k, 48, 130, 40, c["wall"], c["top"], after, iron=True)
    free(k)
    # Braziers, and iron in the dead ground.
    for x, y in ((250, 430), (600, 480)):
        g.put(k, x, y)
        for a in (0, 2.1, 4.2):
            k.rod((math.cos(a) * 16, math.sin(a) * 16, 0), (math.cos(a) * 7, math.sin(a) * 7, 52), 2.4, 2.0, c["iron"], None, 6)
        k.lathe(Vector((0, 0, 48)), [(7, 0, None), (20, 13, c["iron"]), (22, 17, c["iron"]), (17, 18, rgb("ff8a2a")), (0.1, 26, rgb("ffc25a"))], c["iron"], sides=12, tex=0.2)
        free(k)
    for i, (x, y) in enumerate(((30, 440), (80, 452), (130, 466), (180, 476), (660, 520), (710, 534), (760, 548), (60, 700), (88, 742), (700, 760), (676, 812), (60, 980), (700, 1010))):
        g.put(k, x, y, 0, i * 40)
        for a in (-0.5, 0.1, 0.6):
            k.rod((a * 20, 8, 0), (a * 60, -26, 54), 5, 0.8, c["iron"], None, 6, 0.4)
        free(k)
    rocks(k, g, ((96, 620, 50), (684, 660, 52), (80, 900, 46), (706, 930, 50), (118, 1010, 28)), rgb("5d5668"))


DEAD = {"GRASS": "5b5148", "GRASS_DRY": "66594c", "MOSS": "4b443f", "EARTH": "6a5650", "DUST": "7c675c", "DAMP": "4a3c39", "CAP": "857480"}
FORTRESS = Scene({"theirs": 592, "mid": 786, "ours": 942}, [level(-220, LOW), shelf(-40, 1076, 44, 0.36, 12), shelf(0, 868, 47), side(110, True, 640, 900, 84), side(96, False, 690, 940, 88)], fortress_things,
                 trees=(("dead1", 62, 560, 0, 1.0), ("dead2", 706, 610, 0, 1.0), ("dead2", 40, 790, 110, 0.9), ("dead1", 730, 850, 96, 0.9), ("dead1", 40, 1150, -220, 1.1), ("dead2", 736, 1156, -220, 1.1)),
                 flag=(262, 530), worn=((424, 560, 0, 330, 120), (384, 780, 0, 200, 60), (384, 980, -40, 230, 60)), ramps=(ramp(350, 930, -40, 370, 824, 0),), tracks=(([(424, 410, 0), (410, 620, 0), (370, 824, 0)], 30), ([(350, 930, -40), (360, 1060, -40)], 28)), blast=(424, 398), after=(220, 90, 660, 620), gate=True, colours=DEAD, lush=-0.5, lights=((250, 372, 150), (600, 422, 150)),
                 strata=("5e5560", "4f4753", "6b6069", "554c57", "756a72", "4a424e", "625866", "574f5b"), air="embers", tint=(1.0, 0.92, 0.90), grass=0)


def camp_things(k, g, after):
    import camp_still as still
    import camp_houses
    tent(k, g, 128, 1086, 0, 20, 1.1)
    tent(k, g, 300, 1150, 0, 30, 1.0, rgb("b9a67d"))
    g.put(k, 640, 1120, 0, 10, 0.86)
    k.gable_house(150, 170, 92, 50)
    camp_houses.plank_door(k, "front", -75, 42, 70)
    free(k)
    g.put(k, 440, 1096)
    still.fire(k)
    free(k)
    crates(k, g, ((500, 1040, 0, 36, 10), (534, 1046, 0, 32, -8), (60, 1000, 0, 36, 8)))
    k.barrel(g.at(568, 1052), 15, 36)
    pass_rocks = ((120, 500, 54), (652, 540, 58), (100, 720, 44), (700, 760, 50))
    rocks(k, g, pass_rocks)


CAMP = Scene({"theirs": 548, "mid": 716, "ours": 894}, [level(-170, [(x, y + 300) for x, y in LOW]), floor(1290), shelf(38, 668, 51), side(140, True, 300, 620, 142),
              side(120, False, 360, 680, 130), back(210, 410), back(340, 160)], camp_things,
             trees=(("tall2", 56, 540, 140, 1.0), ("tall1", 16, 600, 140, 0.9), ("tall3", 92, 486, 140, 0.8), ("tall1", 708, 590, 120, 1.0), ("tall2", 746, 660, 120, 0.9), ("tall3", 290, 290, 210, 0.9), ("tall1", 470, 280, 210, 0.9), ("tall2", 560, 250, 210, 0.85),
                    ("round1", 196, 462, 0, 0.9), ("round2", 30, 960, 0, 1.0), ("tall1", 744, 1030, 0, 1.0), ("tall3", 20, 1190, 0, 1.1)),
             flag=(212, 966), worn=((384, 580, 38, 220, 60), (384, 960, 0, 320, 50), (420, 1100, 0, 260, 80)), ramps=(ramp(390, 730, 0, 400, 626, 38),), tracks=(([(440, 1100, 0), (420, 900, 0), (390, 730, 0)], 28), ([(400, 626, 38), (390, 440, 38)], 26), ([(420, 1000, 0), (250, 1060, 0), (150, 1120, 0)], 20), ([(440, 1060, 0), (560, 1120, 0)], 20)), home=True, lights=((440, 1084, 130),), smokes=((440, 1060),))


def forest_things(k, g, after):
    a, b = g.at(430, 352), g.at(480, 470)
    cd.bridge(k, a + UP * 6, b + UP * 6, 62, 10, 30)
    log(k, g, 70, 560, 200, 600, 16)
    log(k, g, 590, 960, 720, 1000, 17)
    rocks(k, g, ((110, 660, 50), (668, 620, 54), (640, 668, 30), (88, 930, 54), (690, 850, 46), (150, 980, 28)), rgb("9aa088"))


FOREST = Scene({"theirs": 548, "mid": 736, "ours": 896}, [level(-200, LOW), shelf(-34, 1050, 64, 0.36, 12), shelf(0, 824, 67), level(40, [(-320, 320), (100, 312), (300, 326), (520, 316), (760, 336), (1100, 330), (1100, -900), (-320, -900)], 2.4), side(80, True, 560, 860, 92)], forest_things,
               trees=(("tall1", 60, 260, 40, 1.15), ("tall2", 140, 220, 40, 1.0), ("tall3", 220, 280, 40, 1.05), ("tall1", 300, 210, 40, 1.1), ("tall2", 380, 190, 40, 1.0), ("tall3", 560, 200, 40, 1.1), ("tall1", 640, 270, 40, 1.15), ("tall2", 720, 220, 40, 1.05),
                      ("round1", 100, 470, 0, 1.1), ("tall3", 50, 620, 80, 1.05), ("tall1", 18, 720, 80, 1.1), ("tall2", 700, 540, 0, 1.15), ("round2", 660, 480, 0, 1.0), ("tall3", 740, 640, 0, 1.1), ("tall1", 728, 760, 0, 1.0), ("round1", 50, 860, 0, 1.0),
                      ("tall1", 50, 1130, -200, 1.3), ("tall2", 166, 1186, -200, 1.15), ("tall3", 650, 1180, -200, 1.2), ("tall1", 742, 1120, -200, 1.3)),
               flag=(330, 496), worn=((400, 590, 0, 130, 40), (390, 940, -34, 150, 40)), ramps=(ramp(370, 890, -34, 380, 782, 0),), stream=(([(-330, 392, 0), (-60, 400, 0), (110, 388, 0), (260, 404, 0), (420, 412, 0), (560, 424, 0), (700, 410, 0), (900, 424, 0), (1120, 410, 0)], 26, 20),),
               tracks=(([(470, 480, 0), (430, 620, 0), (380, 782, 0)], 28), ([(370, 890, -34), (390, 1030, -34)], 26)), lush=0.34, air="leaves", tint=(0.96, 1.0, 0.96), grass=70)


def desert_things(k, g, after):
    mud = rgb("c98f5e")
    # An old post of mud brick, half eaten by the wind.
    g.put(k, 170, 400, 0, -6)
    for x0, x1, y0, y1, h in ((-90, 90, 90, 110, 120), (-90, -70, 0, 110, 92), (70, 90, 40, 110, 70), (-90, -10, 0, 18, 58), (34, 90, 0, 18, 40)):
        n = max(2, int((x1 - x0 + y1 - y0) / 34))
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            long_x = (x1 - x0) > (y1 - y0)
            hh = h * k.rng.uniform(0.66, 1.0)
            k.box(x0 + (x1 - x0) * t0 if long_x else x0, x0 + (x1 - x0) * t1 if long_x else x1, y0 if long_x else y0 + (y1 - y0) * t0, y1 if long_x else y0 + (y1 - y0) * t1, -4, hh, k.shade(mud, 0.06), 0.3, 0.9)
    rubble(k, 10, -6, 90, 50, 16, mud, 24)
    free(k)
    rocks(k, g, ((640, 440, 74), (700, 480, 46), (596, 470, 32), (70, 660, 44), (704, 720, 56), (660, 760, 30), (76, 950, 56), (694, 980, 48)), rgb("b9805f"))


SANDS = {"GRASS": "cdb76a", "GRASS_DRY": "d3bd78", "MOSS": "b9a75f", "EARTH": "dcb47c", "DUST": "ecce9c", "DAMP": "c09a66", "CAP": "ecd3a0", "SAND": "ecc98e"}


def dune(crest, wind, lee):
    """A dune: its crest [(x, y, height)] from far to near, and how far it runs out to the left (the long side the wind comes up) and to the right."""
    return crest, wind, lee


DESERT = Scene({"theirs": 540, "mid": 738, "ours": 900}, [level(0, box_of(-340, -1400, 1120, 2400), 2.4)], desert_things,
               dunes=(dune([(-300, 40, 120), (-80, -60, 190), (150, -130, 220), (330, -250, 240), (520, -420, 200)], 420, 190),
                      dune([(330, 120, 60), (470, 20, 150), (640, -60, 205), (800, -190, 220), (1000, -330, 200)], 380, 200),
                      dune([(-340, 330, 60), (-120, 250, 128), (40, 190, 142), (190, 176, 112), (300, 226, 54), (370, 292, 0)], 330, 150),
                      dune([(560, 330, 0), (640, 250, 66), (740, 190, 124), (860, 140, 140), (1100, 60, 120)], 260, 150),
                      dune([(-260, 560, 70), (-90, 590, 84), (26, 660, 70), (70, 742, 36), (96, 830, 0)], 240, 96),
                      dune([(900, 520, 90), (770, 590, 92), (700, 670, 70), (664, 760, 34), (650, 840, 0)], 130, 200),
                      dune([(180, 640, 0), (290, 618, 13), (430, 640, 15), (560, 690, 0)], 120, 46), dune([(210, 850, 0), (330, 822, 15), (470, 826, 17), (600, 872, 0)], 130, 50),
                      dune([(-200, 1000, 40), (-20, 1030, 56), (110, 1090, 40), (210, 1160, 0)], 220, 90), dune([(900, 940, 60), (760, 1000, 56), (640, 1080, 34), (560, 1170, 0)], 200, 130),
                      dune([(120, 1180, 20), (330, 1150, 44), (540, 1180, 30), (700, 1240, 0)], 260, 90)),
               trees=(("palm1", 330, 372, 0, 1.1), ("palm2", 380, 344, 0, 0.95), ("palm3", 292, 340, 0, 0.9), ("palm2", 560, 392, 0, 1.0), ("pear1", 640, 566, 0, 1.0), ("pear2", 130, 530, 0, 1.0), ("palm1", 730, 730, 60, 1.05), ("palm3", 36, 690, 60, 1.0), ("pear1", 120, 930, 0, 1.0),
                      ("palm2", 36, 1140, 40, 1.2), ("palm1", 742, 1150, 40, 1.2)),
               flag=(330, 490), sand=True, colours=SANDS, lush=-0.6, air="sand", tint=(1.0, 0.99, 0.95), grass=16, pebbles=14, strata=("c9865a", "b9744c", "d49a68", "bf7d54", "dca974", "ad6a45", "cb8d60", "bd7a51"))


COVER = {
    "pass": {"theirs": ["boulders_tan", "boulder_tan"], "mid": ["boulder_tan", "boulders_tan"], "ours": ["boulders_tan", "boulder_tan"]},
    "road": {"theirs": ["crates", "boulder_tan"], "mid": ["boulder_tan", "boulders_tan"], "ours": ["boulders_tan", "logs"]},
    "post": {"theirs": ["sandbags", "sandbags_short"], "mid": ["boulder_tan", "crates"], "ours": ["boulders_tan", "boulder_tan"]},
    "fort": {"theirs": ["sandbags", "sandbags_short"], "mid": ["boulder_tan", "boulders_tan"], "ours": ["boulders_tan", "logs"]},
    "fortress": {"theirs": ["stakes", "sandbags_short"], "mid": ["boulder_dark", "boulders_dark"], "ours": ["boulders_dark", "boulder_dark"]},
    "camp": {"theirs": ["boulders_tan", "boulder_tan"], "mid": ["boulder_tan", "boulders_tan"], "ours": ["wall", "crates"]},
    "forest": {"theirs": ["logs", "boulder_moss"], "mid": ["boulder_moss", "boulders_moss"], "ours": ["boulders_moss", "logs"]},
    "desert": {"theirs": ["boulders_red", "crates"], "mid": ["boulder_red", "boulders_red"], "ours": ["boulders_red", "boulder_red"]},
}
PLACES = {"pass": PASS, "road": ROAD, "post": POST, "fort": FORT, "fortress": FORTRESS, "camp": CAMP, "forest": FOREST, "desert": DESERT}
# The far lands have no dunes, and the Iron Crown's dead ground is the same everywhere.
OF_LAND = ("pass", "road", "post", "fort", "camp", "forest")


# --- rendering ------------------------------------------------------------------------------------------------------------------------------------

def dress_land():
    """The colours, trees and stone of LAND, without its camp."""
    if LAND:
        import camp_lands
        camp_lands.lay_out = lambda plan: None
        camp_lands.dress_for(LAND)


PLAIN = {}


def scene_land(name):
    """The place's land, from this land's own colours (a place may have others: sand, ash)."""
    keys = ("GRASS", "GRASS_DRY", "MOSS", "EARTH", "DUST", "DAMP", "CAP", "SAND")
    if not PLAIN:
        PLAIN.update({k: getattr(cv, k) for k in keys}, STRATA=list(cv.STRATA))
    for k in keys:
        setattr(cv, k, PLAIN[k])
    cv.STRATA[:] = PLAIN["STRATA"]
    land = PLACES[name].shape()
    if PLACES[name].dunes:
        raise_dunes(land, PLACES[name].dunes)
    light_slopes(land, 1.15 if PLACES[name].sand else 0.30)
    return land


def raise_dunes(land, dunes):
    """Blows the sand up: a long side with ripples, a sharp crest, a short side that falls."""
    top, ripple, edge = np.zeros(land.shape, np.float32), np.zeros(land.shape, np.float32), np.zeros(land.shape, np.float32)
    wave = land.noise(60, 31) * 9 + land.noise(22, 32) * 3
    for crest, wind, lee in dunes:
        line = cv.curve([(*px(x, y), z) for x, y, z in crest], 12)
        near, height, left = np.full(land.shape, 1e9, np.float32), np.zeros(land.shape, np.float32), np.zeros(land.shape, bool)
        for a, c in zip(line, line[1:]):
            p, q = cv.ub(a), cv.ub(c)
            d = q - p
            du, db = land.uu - p[0], land.bb - p[1]
            t = np.clip((du * d[0] + db * d[1]) / max(1e-6, float(d @ d)), 0, 1)
            far = np.hypot(du - t * d[0], db - t * d[1])
            closer = far < near
            near, height = np.where(closer, far, near), np.where(closer, a[2] + (c[2] - a[2]) * t, height)
            # The long side is the one the sun and the wind come from: the viewer's left.
            side_ = (d[0] * db - d[1] * du) * (1 if abs(d[0]) < 1e-6 or d[0] > 0 else -1)
            left = np.where(closer, side_ < 0, left)
        run = np.where(left, wind, lee) * np.clip(height / 90, 0.35, 1.0)
        t = np.clip(1 - near / np.maximum(run, 1), 0, 1)
        z = np.maximum(height, 0) * np.where(left, t * t * (1.9 - 0.9 * t), t * (0.35 + 0.65 * t))
        up = z > top
        ripple = np.where(up & left, np.sin((near + wave) / 5.2) * np.clip(t * 3, 0, 1) * np.clip(z / 12, 0, 1), np.where(up, 0, ripple))
        edge = np.where(up, np.clip(1 - near / 3.2, 0, 1) * np.clip(height / 26, 0, 1), edge)
        top = np.maximum(top, z)
    flat = np.sin((land.bb * 0.8 + land.uu * 0.25 + wave * 1.6) / 5.6) * np.clip(land.noise(120, 33) * 1.6, 0, 1)
    ripple = np.where(top > 2, ripple, flat)
    land.z = land.z + top
    land.col = land.col * (1 + 0.085 * ripple)[..., None] * (1 + 0.10 * edge)[..., None]


def light_slopes(land, strong):
    """The painter lights all soft ground as if it were level; here a slope towards the sun is paler and one away from it darker, so a rise of a few feet
    can be read, and a dune has its two sides."""
    gb, gu = np.gradient(land.z, cv.STEP_B, cv.STEP_U)
    # The sun in the land's own axes: u to the right of the screen, b away from the viewer.
    sun = np.array(camp_ink.SUN) / np.linalg.norm(camp_ink.SUN)
    su, sb = (sun[0] + sun[1]) * ck.S45, (sun[1] - sun[0]) * ck.S45
    n = np.sqrt(1 + gb * gb + gu * gu)
    lit = (sun[2] - gu * su - gb * sb) / n - sun[2]
    lit = camp_ink.blur(lit.astype(np.float32), 2)
    land.col = land.col * (1 + np.clip(np.clip(lit * 2.2, -1, 0.6) * strong, -0.36, 0.2) * land.flat)[..., None]


def grow(land, k, scene):
    """Grass and stones that lie still, where the camp has them; the game draws the tufts that move."""
    wanted = scene.lush > -0.3
    if wanted:
        cd.grow(land, k, 900, scene.pebbles, 60)
        return
    rng = np.random.default_rng(5)
    ii, jj = np.where((land.flat > 0.9) & (np.abs(land.z) < 60))
    for q in rng.choice(len(ii), 60, replace=False):
        i, j = ii[q], jj[q]
        s = float(rng.uniform(4, 13))
        k.rock(cv.world(land.u[j], land.b[i], float(land.z[i, j]) + s * 0.2), (s * 1.5, s, s), upright=0.3, col=cv.CAP if scene.sand else rgb("6d6478"), cuts=6)


def trees_of(scene):
    import battle_stock
    return [(battle_stock.for_land(name), x, y, z, size) for name, x, y, z, size in scene.trees]


def tree_kit(scene, g):
    """The trees where they stand, for the shade they throw."""
    import battle_stock
    k = ck.Kit(3)
    for name, x, y, z, size in trees_of(scene):
        battle_stock.plant(k, name, g.at(x, y, z), size)
    return k


def rect():
    return (X0, Y0, WIDE, HIGH)


def objects(name, mat, after=False):
    scene = PLACES[name]
    land = cv._land
    g = Ground(land)
    k = ck.Kit(9)
    scene.things(k, g, after)
    free(k)
    k.inks = [v - 0.35 if 0.499 < v < 0.801 else v for v in k.inks]
    wild = ck.Kit(12)
    grow(land, wild, scene)
    wild.inks = [v - 0.35 if 0.499 < v < 0.801 else v for v in wild.inks]
    things = [cr.add("things", k, mat), cr.add("wild", wild, mat)]
    trees = cr.add("trees", tree_kit(scene, g), mat)
    if scene.stream or scene.pools:
        things.append(cd.water(land, mat))
        things += [cd.fall(land, a, b, w, mat) for a, b, w in cd.FALLS]
    return things, trees


def shot(s, part, scale):
    """A picture of a part, in strips (a whole one would not fit in memory)."""
    x, y, w, h = part
    rows, ids = [], []
    strip = 300
    for top in range(0, h, strip):
        r = (x, y + top, w, min(strip, h - top))
        img, i = cr.shoot(s, r, scale * SHRINK, 0.9)
        rows.append(camp_ink.shrink(cr.over(img, np.zeros_like(img)), SHRINK)[..., :3])
        ids.append(i)
    return np.concatenate(rows), np.concatenate(ids)


def shade_only(obj):
    obj.visible_camera = False


def entry(name, land, g):
    """What the game must know of a place."""
    scene = PLACES[name]
    rng = np.random.default_rng(21)
    tufts = []
    if scene.grass:
        green = (land.flat > 0.9) & (land.water > 12) & (land.bare < 0.3) & ((land.green > 0.45) if not scene.sand else (land.flat > 0.9))
        sy = 1376.0 - (land.bb / 2 + land.z * ck.UP) - Y0
        sx = land.uu - X0
        seen = green & (sx > 30) & (sx < WIDE - 30) & (sy > 380) & (sy < HIGH - 20)
        ii, jj = np.where(seen)
        for q in rng.choice(len(ii), min(len(ii), scene.grass), replace=False) if len(ii) else []:
            tufts.append([round(float(sx[ii[q], jj[q]]), 1), round(float(sy[ii[q], jj[q]]), 1), int(rng.integers(1, 4)), round(float(rng.uniform(0.8, 1.25)), 2)])
    out = {"high": HIGH, **scene.lines, "flag": list(scene.flag), "cover": COVER[name], "air": scene.air,
           "trees": [[n, x, y, size] for n, x, y, z, size in sorted(trees_of(scene), key=lambda t: t[2])], "grass": sorted(tufts, key=lambda t: t[1])}
    for key, value in (("blast", list(scene.blast) if scene.blast else None), ("gate", scene.gate or None), ("home", scene.home or None), ("tint", list(scene.tint) if scene.tint else None),
                       ("lights", [list(v) for v in scene.lights] or None), ("smokes", [list(v) for v in scene.smokes] or None), ("water", bool(scene.stream or scene.pools) or None)):
        if value is not None:
            out[key] = value
    return out


def write_entry(key, value):
    data = json.load(open(DATA)) if os.path.exists(DATA) else {}
    data.setdefault(key, {}).update(value)
    json.dump(data, open(DATA, "w"), indent=1, sort_keys=True)


def suffix():
    return "_" + LAND if LAND else ""


def render(name):
    scene = PLACES[name]
    s, mat = cr.setup(), cr.material()
    land = scene_land(name)
    ground = land.mesh(mat)
    things, trees = objects(name, mat)
    shade_only(trees)
    img, ids = shot(s, rect(), DETAIL)
    key = name + suffix()
    os.makedirs(OUT, exist_ok=True)
    cr.webp(os.path.join(OUT, key + ".webp"), img, 88)
    value = entry(name, land, Ground(land))
    if scene.stream or scene.pools:
        n = int(DETAIL * SHRINK * 1)
        wet = np.stack([np.abs(ids - i) < 0.0006 for i in (cd.WATER_INK, cd.FALL_INK)], -1).astype(np.float32)
        h, w = HIGH, WIDE
        small = np.stack([cr.resize(wet[..., i:i + 1], w, h)[..., 0] for i in (0, 1)], -1)
        cr.webp(os.path.join(OUT, key + "_water.webp"), np.dstack([small, np.zeros((h, w))]).astype(np.float32), 90)
    if scene.after:
        for o in things + [trees]:
            bpy.data.objects.remove(o)
        things, trees = objects(name, mat, True)
        shade_only(trees)
        x0, y0, x1, y1 = [int(v) // 8 * 8 for v in scene.after]
        x0, y0, x1, y1 = max(0, x0), max(0, y0), min(WIDE, x1), min(HIGH, y1)
        part, _ = shot(s, (X0 + x0, Y0 + y0, x1 - x0, y1 - y0), DETAIL)
        was = img[int(y0 * DETAIL):int(y0 * DETAIL) + part.shape[0], int(x0 * DETAIL):int(x0 * DETAIL) + part.shape[1]]
        change = camp_ink.blur(np.abs(part - was).max(-1).astype(np.float32), 2)
        a = camp_ink.smooth(0.02, 0.07, camp_ink.blur((change > 0.035).astype(np.float32), 4) * 0.10 + change)
        h, w = a.shape
        yy, xx = np.mgrid[0:h, 0:w]
        edge = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
        # Cut off softly at its own edges, except where the picture ends there too.
        a = a * camp_ink.smooth(2, 26, edge.astype(np.float32))
        cr.webp(os.path.join(OUT, key + "_after.webp"), np.dstack([part, a]).astype(np.float32), 88)
        value["after"] = [x0, y0, x1 - x0, y1 - y0]
    write_entry(key, value)
    print("GROUND", key, img.shape, "trees", len(value["trees"]), "grass", len(value["grass"]), flush=True)


def preview(args):
    out, name = args[0], args[1]
    scale = float(args[2]) if len(args) > 2 else 0.8
    after = len(args) > 3
    s, mat = cr.setup(), cr.material()
    land = scene_land(name)
    land.mesh(mat)
    objects(name, mat, after)
    img, _ = cr.shoot(s, rect(), scale, 1.1)
    camp_ink.write(out, cr.over(img, np.zeros_like(img))[..., :3])
    print("PREVIEW", name, img.shape, flush=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    dress_land()
    if args and args[0] == "preview":
        return preview(args[1:])
    for name in args or (OF_LAND if LAND else PLACES):
        render(name)


if __name__ == "__main__":
    main()
