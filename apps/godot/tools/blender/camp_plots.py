"""The places of the buildings before the buildings (level 0): each its own piece of the mountain, dug, trodden or lived on, saying what
will stand there. No shared picture: the ground is dug into the land itself (`dig`, camp_valley's height map) and the things are put on it
(`kit`), then camp_render.py keeps only what differs from the bare camp, so a place melts into the ground round it.

  blender -b -P tools/blender/camp_render.py -- plots [id ...]     art/camp/plots/<id>.webp, "<id>_plot" in data/camp-art.json

Points are the building's own (camp_houses.frame): its front corner is 0,0; its front wall runs to x = -w, its right wall to y = l, and the
viewer looks from the front corner. So what is tall stands far back (x near -w, y near l), and nothing is outside the building's foot. The barracks and the
armory will lean on the cliff: there the open ground is only part of the foot.
"""

import contextlib
import math

from mathutils import Matrix, Vector
import numpy as np

import camp_houses
import camp_kit as ck
import camp_still as cs
import camp_valley as cv

FRESH, DUG, SPOIL, PALE = ck.rgb("b08658"), ck.rgb("7b583b"), ck.rgb("bd9465"), ck.rgb("dcbd8e")
PLANK, TIMBER, TWINE = ck.rgb("8b6547"), ck.rgb("8a6647"), ck.rgb("cdb588")
RED, BLUE, CREAM, OCHRE = ck.rgb("a8483a"), ck.rgb("4d6b7a"), ck.rgb("e4d6b4"), ck.rgb("c08a45")
LINEN, CLAY, BRASS, SLATE, CHALK = ck.rgb("ece4d2"), ck.rgb("b0714a"), ck.rgb("c8a24a"), ck.rgb("33403a"), ck.rgb("e9ede4")

NAMES = tuple(camp_houses.PLACES)


def size(name):
    w, l, _ = camp_houses.SCAFFOLD[name]
    return w, l


# ---- The digging: what is done to the land.

class Dig:
    """The land seen from one building's corner: every place's own x and y, and tools that change its height and colour there."""

    def __init__(self, land, name, places=None):
        self.land, self.name = land, name
        _, level, _ = (places or camp_houses.PLACES)[name]
        back = camp_houses.frame(name, places).inverted()
        r, b = land.uu - 768.0, land.bb
        wx, wy = (r - b) * ck.S45, (r + b) * ck.S45
        self.x = back[0][0] * wx + back[0][1] * wy + back[0][3] + back[0][2] * level
        self.y = back[1][0] * wx + back[1][1] * wy + back[1][3] + back[1][2] * level
        self.here = np.abs(land.z - level) < 30
        self.level = level
        self.rough = land.mid * 5 + land.small * 3

    def rect(self, x0, x1, y0, y1):
        """How far outside a rectangle every place is (negative inside)."""
        dx = np.maximum(x0 - self.x, self.x - x1)
        dy = np.maximum(y0 - self.y, self.y - y1)
        return np.where((dx > 0) & (dy > 0), np.hypot(dx, dy), np.maximum(dx, dy))

    def disc(self, x, y, r):
        return np.hypot(self.x - x, self.y - y) - r

    def run(self, points, half):
        near = np.full(self.x.shape, 1e9, np.float32)
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            dx, dy = bx - ax, by - ay
            t = np.clip(((self.x - ax) * dx + (self.y - ay) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
            near = np.minimum(near, np.hypot(self.x - ax - t * dx, self.y - ay - t * dy))
        return near - half

    def paint(self, d, col, strength=1.0, soft=8.0, ragged=1.0):
        t = (1 - cv.smooth(-soft, soft * 0.6, d + self.rough * ragged)) * strength * self.here
        self.land.col = self.land.col + (np.asarray(col, np.float32) - self.land.col) * t[..., None]

    def lower(self, d, depth, soft=6.0, ragged=0.4):
        self.land.z = self.land.z - depth * (1 - cv.smooth(-soft, 0, d + self.rough * ragged)) * self.here

    def heap(self, x, y, r, h):
        d = np.hypot(self.x - x, (self.y - y)) / r + self.rough * 0.012
        self.land.z = self.land.z + h * (1 - cv.smooth(0.0, 1.0, d)) * self.here
        self.paint(self.disc(x, y, r * 0.86), SPOIL, 0.95, 6)

    def trench(self, points, half=8.0, depth=9.0):
        d = self.run(points, half)
        self.paint(d - 9, SPOIL, 0.8, 6, 0.8)
        self.lower(d, depth, 5)
        self.paint(d, DUG, 1.0, 4, 0.4)


def dig_hq(g, w, l):
    g.paint(g.rect(-w - 4, 10, -14, l + 4), PALE, 0.55, 16)
    g.paint(g.rect(-w + 10, -12, 8, 96), FRESH, 0.6, 10)


def dig_barracks(g, w, l):
    g.paint(g.rect(-w + 14, 14, -14, l + 8), FRESH, 0.55, 14)
    g.paint(g.disc(-78, 112, 60), PALE, 0.8, 14)
    # The rock stands in the far corner: the walls will end against it.
    g.trench([(-w + 6, 96), (-w + 6, 160)])
    g.trench([(-w + 26, 0), (-6, 0), (-6, l - 6), (-96, l - 6)])


def dig_armory(g, w, l):
    g.paint(g.rect(-w - 6, 12, -12, 64), FRESH, 0.6, 14)
    # A recess cut into the foot of the cliff: its floor level with the yard, its back wall fresh stone.
    x0, x1, y1 = RECESS
    cut = (g.x > x0) & (g.x < x1) & (g.y > 40) & (g.y < y1 + g.rough * 0.5) & (g.land.z > g.level - 12)
    g.land.z = np.where(cut, g.level + g.rough * 0.12, g.land.z)
    g.land.rocky = np.where(cut, 0.0, g.land.rocky)
    g.land.col = np.where(cut[..., None], np.asarray(DUG, np.float32), g.land.col)
    g.paint(g.rect(x0 - 4, x1 + 4, 22, 54), SPOIL, 0.8, 8)


RECESS = (-150.0, -52.0, 112.0)


def dig_hero_hall(g, w, l):
    g.paint(g.rect(-w - 4, 8, -10, l + 6), FRESH, 0.35, 18)
    ring = g.disc(-w / 2, l / 2, 112)
    g.paint(ring, PALE, 0.95, 8)
    g.lower(ring, 3, 5)


def dig_treasury(g, w, l):
    g.paint(g.rect(-w - 8, 12, -12, l + 8), FRESH, 0.55, 14)
    hole = g.disc(-62, 92, 34)
    g.lower(hole, 46, 5, 0.2)
    g.paint(hole - 12, SPOIL, 0.8, 7)
    g.paint(hole, tuple(c * 0.62 for c in DUG), 1.0, 3, 0.2)
    g.heap(-34, 158, 30, 22)


def dig_farm(g, w, l):
    field = g.rect(-w + 4, -4, 4, l - 6)
    g.paint(field - 8, FRESH, 0.8, 10)
    inside = (field + g.rough * 0.6 < -3) & g.here
    wave = np.cos((g.x + g.rough * 0.35) * math.tau / 26.0)
    g.land.z = np.where(inside, g.land.z + wave * 4.2, g.land.z)
    g.paint(np.where(inside, -20, 20), ck.rgb("93693f"), 0.95, 2, 0.0)
    g.paint(np.where(inside & (wave < -0.1), -20, 20), DUG, 0.9, 2, 0.0)


def dig_watchtower(g, w, l):
    g.paint(g.rect(-w - 8, 12, -12, l + 8), FRESH, 0.6, 14)
    for x, y in posts(w, l):
        hole = g.disc(x, y, 10)
        g.paint(hole - 9, SPOIL, 0.9, 5)
        g.lower(hole, 24, 4, 0.1)
        g.paint(hole, tuple(c * 0.6 for c in DUG), 1.0, 2, 0.1)


def dig_infirmary(g, w, l):
    g.paint(g.rect(-w - 6, 10, -10, l + 6), PALE, 0.7, 14)
    g.paint(g.rect(-w + 6, -44, 44, l - 6), FRESH, 0.5, 8)


def dig_academy(g, w, l):
    g.paint(g.rect(-w - 8, 12, -12, l + 8), PALE, 0.8, 14)


def posts(w, l, inset=16):
    return [(-w + inset, inset), (-inset, inset), (-inset, l - inset), (-w + inset, l - inset)]


def dig(land):
    """Digs every place into the land. After the land is painted, before it is made into a mesh."""
    for name in NAMES:
        g = Dig(land, name)
        globals()["dig_" + name](g, *size(name))
    return land


# ---- The things.

class Spot:
    """The kit at one building's corner, with the ground under every point."""

    def __init__(self, land, name, places=None):
        self.k = ck.Kit(sum(map(ord, name)) * 7 + 3, ck.BODY)
        self.k.frame = camp_houses.frame(name, places)
        self.land, self.level, self.name = land, (places or camp_houses.PLACES)[name][1], name

    def at(self, x, y, z=0.0):
        p = self.k.frame @ Vector((x, y, 0))
        u, b = (p.x + p.y) * ck.S45 + 768.0, (p.y - p.x) * ck.S45
        ground = self.land.value(self.land.z, u, b) - self.level
        # Rock behind the place is not ground to stand on.
        return Vector((x, y, (ground if ground < 24 else 0.0) + z))

    @contextlib.contextmanager
    def moved(self, x, y, turn=0.0, scale=1.0, z=0.0):
        keep = self.k.frame
        self.k.frame = keep @ Matrix.Translation(self.at(x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(scale, 4)
        yield self.k
        self.k.frame = keep


def stakes(s, w, l, h=30.0, line=None):
    """The building marked out: a stake at each corner and twine along the walls that will be. `line`: other points, not closed, where the
    building will stand against the rock."""
    k = s.k
    tops = []
    for x, y in line or ((-w, 0), (0, 0), (0, l), (-w, l)):
        a = s.at(x, y)
        k.rod(a - Vector((0, 0, 3)), a + Vector((k.rng.uniform(-2, 2), k.rng.uniform(-2, 2), h)), 2.8, 2.2, k.shade(TIMBER, 0.1), None, 7)
        tops.append(a + Vector((0, 0, h * 0.74)))
    for a, b in zip(tops, tops[1:] + ([] if line else tops[:1])):
        mid = a.lerp(b, 0.5) - Vector((0, 0, 3))
        k.rod(a, mid, 0.9, 0.9, TWINE, ck.THIN, 5)
        k.rod(mid, b, 0.9, 0.9, TWINE, ck.THIN, 5)


def shovel(s, x, y, lean=(6, 5)):
    a = s.at(x, y)
    top = a + Vector((lean[0], lean[1], 50))
    s.k.rod(a, top, 1.5, 1.3, TIMBER, None, 6)
    s.k.rod(top + Vector((-4, 2, 0)), top + Vector((4, -2, 0)), 1.4, 1.4, TIMBER, None, 6)
    s.k.obox(a - Vector((0, 0, 1)), (10, 2.4, 13), 25, ck.IRON, None, 0.2)


def ladder(k, a, b, half=9.0, rungs=7):
    side = (b - a).cross(Vector((0, 0, 1)))
    side = side.normalized() * half if side.length > 0.1 else Vector((half, 0, 0))
    for m in (-1, 1):
        k.rod(a + side * m, b + side * m, 2.0, 1.8, k.shade(PLANK, 0.06), None, 6)
    for i in range(rungs):
        p = a.lerp(b, (i + 0.6) / rungs)
        k.rod(p - side, p + side, 1.4, 1.4, k.shade(PLANK, 0.08), None, 5)


def jar(k, at, r=9.0, h=26.0, col=CLAY):
    k.lathe(at, [(r * 0.55, 0, None), (r, h * 0.35, col), (r * 0.95, h * 0.6, col), (r * 0.5, h * 0.82, col), (r * 0.62, h, col), (r * 0.45, h, ck.DARK)], k.shade(col, 0.06), sides=14, tex=0.4)


def rug(s, x, y, turn, length, width, bands):
    """A woven rug: bands of colour across it, a fringe at both ends."""
    k = s.k
    ink, n = k.ink(), len(bands)
    at = s.at(x, y, 0.4)
    for i, col in enumerate(bands):
        mid = -length / 2 + (i + 0.5) * length / n
        k.obox(cs._at(at, turn, mid, 0), (length / n + 0.2, width, 1.6), turn, k.shade(col, 0.03), ink, 0.5)
    for end in (-1, 1):
        for i in range(7):
            q = -width / 2 + (i + 0.5) * width / 7
            k.rod(cs._at(at, turn, end * length / 2, q, 0.8), cs._at(at, turn, end * (length / 2 + 5), q, 0.5), 0.7, 0.5, CREAM, ck.THIN, 4)


def bedroll(s, x, y, turn, col):
    """A blanket spread on a mat, a bundle for a pillow."""
    k = s.k
    at = s.at(x, y, 0.4)
    k.obox(at, (52, 21, 2.0), turn, k.shade(ck.rgb("b89c66"), 0.05), None, 0.8)
    k.stone(cs._at(at, turn, -4, 0, 4.0), (40, 20, 6), turn, col, jitter=0.06, round_=0.8, tex=0.5)
    k.obox(cs._at(at, turn, 11, 0, 4.4), (4, 19, 3), turn, CREAM, ck.THIN, 0.3)
    k.stone(cs._at(at, turn, -22, 0, 7), (11, 17, 9), turn, k.shade(ck.SACK, 0.08), jitter=0.1, round_=1.0, tex=0.5)


def cold_fire(s, x, y):
    k = s.k
    for i in range(9):
        t = math.tau * i / 9
        k.stone(s.at(x + math.cos(t) * 17, y + math.sin(t) * 17, 3), (10, 9, 7), math.degrees(t), k.shade(ck.STONE, 0.1), jitter=0.12, round_=0.8)
    k.stone(s.at(x, y, 1), (28, 28, 2), 0, cs.ASH, jitter=0.05, round_=1.0, tex=0.3)
    for t in (15, 75, 140):
        a = math.radians(t)
        k.rod(s.at(x + math.cos(a) * 12, y + math.sin(a) * 12, 3), s.at(x - math.cos(a) * 9, y - math.sin(a) * 9, 6), 2.2, 1.8, ck.DARK, None, 6)
    k.lathe(s.at(x + 4, y - 2, 6), [(6, 0, None), (9, 3, ck.IRON), (9, 9, ck.IRON), (6, 13, ck.IRON), (2, 15, ck.IRON), (2, 17, ck.DARK)], ck.IRON, sides=14, tex=0.3)


def cut_stones(s, x, y, rows=(3, 2, 1), turn=0.0):
    k = s.k
    for z, n in enumerate(rows):
        for i in range(n):
            for j in range(2):
                p = cs._at(s.at(x, y), turn, (i - (n - 1) / 2) * 25, (j - 0.5) * 18, 6.5 + z * 12.4)
                k.stone(p, (24, 17, 12.6), turn + k.rng.uniform(-4, 4), k.shade(ck.QUOIN, 0.08), jitter=0.1, round_=0.4)


def timbers(s, x, y, turn, length, n=3, r=6.0):
    k = s.k
    for row in range(n):
        for i in range(n - row):
            off = (i + row * 0.5) * r * 2.05
            slip = k.rng.uniform(-7, 7)
            a, b = cs._at(s.at(x, y), turn, slip, off, r + row * r * 1.75), cs._at(s.at(x, y), turn, length + slip, off, r + row * r * 1.75)
            k.rod(a, b, r, r * 0.92, k.shade(TIMBER, 0.12), None, 10)


def hq(s, w, l):
    """An old farmhouse: one room keeps its plank roof, the rest of its walls have fallen."""
    import guide_pieces as gp
    k = s.k
    with s.moved(-w + 74, l - 66, 0, 2.15) as kk:
        gp.hut(kk, 30.0, 26.0, 28.0, 17.0, flag=False)
    # What is left of the other rooms, highest where they meet the standing one.
    for points, courses in (([(-w + 8, 128), (-w + 8, 70)], 4), ([(-w + 8, 70), (-w + 8, 8)], 2), ([(-w + 8, 4), (-w + 66, 4)], 3), ([(-w + 66, 4), (-w + 100, 4)], 1),
                            ([(-44, 4), (-6, 4)], 2), ([(-4, 6), (-4, 60)], 3), ([(-4, 60), (-4, 120)], 1), ([(-4, 150), (-4, 204)], 2), ([(-4, l - 6), (-44, l - 6)], 3)):
        k.dry_wall([s.at(*points[0]), s.at(*points[1])], courses=courses, height=11.5, depth=17, length=24, col=ck.rgb("b7a184"))
    for x, y, r in ((-120, 22, 12), (-98, 46, 9), (-30, 128, 12), (-22, 140, 8), (-60, 20, 10), (-w + 30, 60, 11), (-w + 44, 44, 7), (-24, 26, 8)):
        k.stone(s.at(x, y, r * 0.3), (r * 1.5, r * 1.2, r), k.rng.uniform(0, 90), k.shade(ck.rgb("b7a184"), 0.1), jitter=0.16, round_=0.5)
    # Roof beams where they came down.
    k.rod(s.at(-150, 40, 5), s.at(-66, 84, 9), 4.2, 3.6, k.shade(ck.WOOD, 0.1), None, 8)
    k.rod(s.at(-w + 10, 88, 46), s.at(-w + 74, 58, 4), 4.0, 3.4, k.shade(ck.WOOD, 0.1), None, 8)
    k.barrel(s.at(-34, 172), 12, 30)
    jar(k, s.at(-34, 196), 10, 28)
    cs.crate(k, s.at(-30, 60), (30, 26, 22), 14)


def barracks(s, w, l):
    """The trenches of the walls, the first stones along the back, and the young people already asleep inside round a fire."""
    k = s.k
    k.dry_wall([s.at(-6, l - 6), s.at(-98, l - 6)], courses=2, height=12, depth=19, length=26, col=ck.QUOIN)
    k.dry_wall([s.at(-44, l - 6, 24), s.at(-98, l - 6, 24)], courses=1, height=12, depth=19, length=26, col=ck.QUOIN)
    k.dry_wall([s.at(-w + 6, 160), s.at(-w + 6, 100)], courses=2, height=12, depth=19, length=26, col=ck.QUOIN)
    cold_fire(s, -78, 112)
    for x, y, turn, col in ((-124, 92, 40, RED), (-128, 146, -30, BLUE), (-74, 164, -95, OCHRE), (-34, 124, 200, ck.rgb("6b6a48"))):
        bedroll(s, x, y, turn, col)
    cut_stones(s, -42, 204, (3, 2), 0)
    timbers(s, -146, 18, 0, 84, 2, 6)
    for x, y in ((-104, 62), (-52, 70)):
        cs.sack(k, s.at(x, y), k.rng.uniform(0, 90), size=(22, 17, 27), lean=(2, 1))
    stakes(s, w, l, line=((-w + 20, 0), (0, 0), (0, l), (-110, l)))


def armory(s, w, l):
    """A recess cut into the foot of the cliff: timbers hold it, a patched cover hangs from the rock, crates stand in its shade."""
    k = s.k
    x0, x1, y1 = RECESS
    for x, y, turn, up in ((-132, 92, 3, 0), (-101, 95, -4, 0), (-70, 92, 5, 0), (-130, 90, 8, 22), (-98, 93, -6, 22), (-134, 62, 2, 0)):
        cs.crate(k, s.at(x, y, up), (28, 25, 22), turn)
    k.barrel(s.at(-74, 62), 12, 30)
    # Two posts and a beam at its mouth, the cover from the rock down to two poles in front.
    for x in (x0 - 4, x1 + 4):
        a = s.at(x, 52)
        k.rod(a, a + Vector((0, 0, 84)), 5.0, 4.6, k.shade(ck.WOOD, 0.08), None, 9)
    k.rod(s.at(x0 - 16, 52, 82), s.at(x1 + 16, 52, 82), 5.2, 5.0, k.shade(ck.WOOD, 0.08), None, 9)
    tops = []
    for x in (x0 - 8, x1 + 8):
        a = s.at(x, 12)
        k.rod(a, a + Vector((0, 0, 60)), 3.0, 2.6, k.shade(TIMBER, 0.1), None, 7)
        tops.append(a + Vector((0, 0, 57)))
    k.canvas([tops[0] + Vector((0, 16, 9)), tops[1] + Vector((0, 16, 9)), s.at(x1 + 8, 58, 88), s.at(x0 - 8, 58, 88)], sag=7, col=ck.rgb("a59a68"), n=14, folds=0.6)
    for t in tops:
        k.rod(t, Vector((t.x, 52, 86)), 2.0, 2.0, k.shade(TIMBER, 0.1), None, 6)
    k.sandbags([s.at(-36, 6), s.at(-4, 6)], 2)
    k.sandbags([s.at(-4, 14), s.at(-4, 56)], 2)
    # What came out of the rock, and the pick that did it.
    for x, y, r in ((-w + 14, 44, 13), (-w + 22, 28, 9), (-w + 6, 26, 10), (-34, 42, 9), (-24, 50, 12), (-w + 26, 48, 7)):
        k.stone(s.at(x, y, r * 0.4), (r * 1.6, r * 1.3, r * 1.1), k.rng.uniform(0, 90), k.shade(ck.ROCK_TOP, 0.1), jitter=0.18, round_=0.4)
    a = s.at(-w + 30, 36)
    k.rod(a, a + Vector((-10, 10, 44)), 1.8, 1.6, TIMBER, None, 6)
    k.rod(a + Vector((-22, 4, 40)), a + Vector((2, 16, 46)), 2.2, 1.0, ck.IRON, None, 6)
    stakes(s, w, l, line=((-w, 54), (-w, 0), (0, 0), (0, 58)))


def hero_hall(s, w, l):
    """Where people meet in the open until there is a hall: a paved round, rugs, cushions, tea on a tray, and the four posts of the hall."""
    k = s.k
    cx, cy = -w / 2, l / 2
    for i in range(30):
        t = math.tau * i / 30
        k.stone(s.at(cx + math.cos(t) * 112, cy + math.sin(t) * 112, 2.4), (22, 15, 7), math.degrees(t) + 90, k.shade(ck.QUOIN, 0.1), jitter=0.14, round_=0.5)
    for i in range(20):
        t = math.tau * (i + 0.5) / 20
        k.stone(s.at(cx + math.cos(t) * 92, cy + math.sin(t) * 92, 0.6), (26, 21, 3), math.degrees(t) + 90, k.shade(ck.QUOIN, 0.07), jitter=0.18, round_=0.6, tex=0.4)
    stripes = [RED, CREAM, RED, OCHRE, RED, BLUE, RED, OCHRE, RED, CREAM, RED]
    rug(s, cx - 34, cy + 6, 90, 104, 48, stripes)
    rug(s, cx + 34, cy - 6, 90, 104, 48, [BLUE, CREAM, BLUE, OCHRE, CREAM, OCHRE, BLUE, CREAM, BLUE])
    # Tea: a low table, a brass tray, a pot, glasses.
    p = s.at(cx, cy, 1)
    k.lathe(p, [(15, 0, None), (15, 9, PLANK), (0.1, 9.1, PLANK)], PLANK, sides=16, tex=0.6)
    k.lathe(p + Vector((0, 0, 9.4)), [(19, 0, None), (20, 1.6, BRASS), (18, 1.7, BRASS), (0.1, 1.2, BRASS)], BRASS, sides=20, tex=0.1)
    k.lathe(p + Vector((-3, 3, 11)), [(4, 0, None), (6.4, 4, BRASS), (5, 9, BRASS), (2, 12, BRASS), (0.3, 16, BRASS)], ck.rgb("d8d3c4"), sides=12, tex=0.1)
    for a in range(5):
        t = math.tau * a / 5 + 0.4
        k.lathe(p + Vector((math.cos(t) * 13, math.sin(t) * 13, 11)), [(1.6, 0, None), (2.2, 5, ck.rgb("b8743a")), (0.1, 5.1, ck.rgb("b8743a"))], ck.rgb("b8743a"), sides=8, tex=0.0)
    for i in range(9):
        t = math.tau * i / 9 + 0.2
        col = (RED, OCHRE, BLUE, CREAM)[i % 4]
        k.stone(s.at(cx + math.cos(t) * 70, cy + math.sin(t) * 70, 5), (25, 21, 10), math.degrees(t), k.shade(col, 0.05), jitter=0.06, round_=0.9, tex=0.4)
    # The hall's four posts, already standing, the far one with its cloth.
    for x, y, h in ((-w + 10, 10, 92), (-10, 10, 64), (-10, l - 10, 92), (-w + 10, l - 10, 128)):
        a = s.at(x, y)
        for i in range(6):
            t = math.tau * i / 6
            k.stone(a + Vector((math.cos(t) * 11, math.sin(t) * 11, 4)), (12, 10, 10), math.degrees(t), k.shade(ck.STONE, 0.1), jitter=0.12)
        k.rod(a, a + Vector((0, 0, h)), 5.2, 4.4, k.shade(TIMBER, 0.06), None, 9)
        for z in (0.3, 0.62):
            k.rod(a + Vector((0, 0, h * z)), a + Vector((0, 0, h * z + 4)), 6.2, 6.2, RED, None, 9, 0.3)
    top = s.at(-w + 10, l - 10, 122)
    k.rod(top, top + Vector((54, 0, 0)), 2.0, 1.8, TIMBER, None, 6)
    ink = k.ink()
    for i, col in enumerate((RED, RED, CREAM, RED, RED)):
        x0, x1 = 6 + i * 9.4, 6 + (i + 1) * 9.4
        k.mesh([top + Vector((x0, 0, -2)), top + Vector((x1, 0, -2)), top + Vector((x1, 1.5, -72 + abs(i - 2) * 6)), top + Vector((x0, 1.5, -72 + abs(i - 2) * 6))], [[3, 2, 1, 0]], k.shade(col, 0.03), ink, 0.4)


def treasury(s, w, l):
    """A shaft lined with stone, a ladder down it, a strongbox waiting on the rim under a cloth."""
    k = s.k
    cx, cy = -62, 92
    for i in range(15):
        t = math.tau * i / 15
        k.stone(s.at(cx + math.cos(t) * 41, cy + math.sin(t) * 41, 4), (18, 14, 12), math.degrees(t) + 90, k.shade(ck.QUOIN, 0.1), jitter=0.14, round_=0.5)
    for ring in range(3):
        for i in range(8):
            t = math.radians(20 + i * 20)
            k.stone(Vector((cx + math.cos(t) * 35, cy + math.sin(t) * 35, -8 - ring * 12)), (13, 9, 12), math.degrees(t) + 90, k.shade(tuple(c * (0.7 - ring * 0.12) for c in ck.QUOIN), 0.1), jitter=0.12)
    ladder(k, Vector((cx + 10, cy - 14, -44)), Vector((cx - 4, cy + 34, 44)), 9, 8)
    cs.chest(k, s.at(-34, 34, 0), 14, (44, 28, 19))
    cs.chest(k, s.at(-84, 30, 0), -8, (30, 20, 14), brass=False)
    for x, y in ((-96, 156), (-78, 166), (-100, 134)):
        cs.sack(k, s.at(x, y), k.rng.uniform(0, 90), size=(22, 17, 28), lean=(1, 2))
    # A windlass over the shaft.
    a, b = s.at(cx - 48, cy + 6), s.at(cx + 48, cy + 6)
    for p in (a, b):
        for m in (-1, 1):
            k.rod(p + Vector((0, m * 13, 0)), p + Vector((0, -m * 3, 58)), 2.6, 2.2, k.shade(TIMBER, 0.08), None, 7)
    k.rod(a + Vector((-8, 0, 53)), b + Vector((10, 0, 53)), 4.0, 4.0, k.shade(TIMBER, 0.08), None, 9)
    k.rod(Vector((cx + 8, cy + 6, 52)), Vector((cx + 8, cy + 6, -16)), 0.9, 0.9, TWINE, ck.THIN, 5)
    shovel(s, -36, 150, (-3, 6))
    stakes(s, w, l, 26)


def farm(s, w, l):
    """A field ploughed for the first time: furrows, the plough where it stopped, seed, and the stones that were in the way."""
    k = s.k
    # The plough: a beam, a share in the earth, two handles, a yoke on the ground.
    with s.moved(-86, 78, 90, 1.25, 2) as kk:
        kk.rod((-6, 0, 10), (62, 0, 17), 3.0, 2.4, ck.WOOD, None, 8)
        kk.rod((-10, 0, 3), (22, 0, 1), 4.0, 2.0, k.shade(TIMBER, 0.06), None, 8)
        kk.rod((20, 0, 3), (34, 0, -5), 4.4, 0.8, ck.IRON, None, 8)
        for m in (-1, 1):
            kk.rod((-6, m * 3, 8), (-34, m * 11, 38), 2.2, 1.8, k.shade(TIMBER, 0.06), None, 7)
        kk.rod((8, 0, 2), (4, 0, 16), 2.4, 2.4, ck.WOOD, None, 7)
        kk.rod((60, -20, 15), (60, 20, 15), 2.6, 2.6, k.shade(TIMBER, 0.06), None, 7)
    for i, (x, y) in enumerate(((-30, 214), (-50, 226), (-26, 238))):
        cs.sack(k, s.at(x, y), 30 * i, size=(26, 20, 32), lean=(1, 1))
    # A basket of seed.
    k.lathe(s.at(-66, 206), [(9, 0, None), (14, 6, ck.rgb("b58d4f")), (15, 14, ck.rgb("b58d4f")), (13, 14.4, ck.rgb("d8bb72")), (0.1, 17, ck.rgb("d8bb72"))], ck.rgb("b58d4f"), sides=18, tex=0.9)
    # Cleared stones, heaped at the far corner.
    for _ in range(34):
        t, r = k.rng.uniform(0, math.tau), k.rng.uniform(0, 1) ** 0.6 * 34
        z = max(0.0, 26 * (1 - r / 34)) * k.rng.uniform(0.6, 1.0)
        big = k.rng.uniform(11, 21)
        k.stone(s.at(-w + 40 + math.cos(t) * r, l - 36 + math.sin(t) * r, z + 3), (big * 1.2, big, big * 0.8), k.rng.uniform(0, 90), k.shade(ck.STONE if k.rng.random() < 0.6 else ck.ROCK_TOP, 0.1), jitter=0.16, round_=0.6)
    # First green in the oldest furrows.
    for row in range(3):
        for i in range(10):
            p = s.at(-w + 16 + row * 26, 26 + i * 20 + k.rng.uniform(-4, 4), 2)
            for m in range(5):
                a = math.tau * m / 5 + k.rng.uniform(-0.3, 0.3)
                d = Vector((math.cos(a), math.sin(a), 0))
                k.mesh([p, p + d * 4 + Vector((0, 0, 6)), p + d * 8 + Vector((0, 0, 4)), p + d * 4 + Vector((d.y * 3, -d.x * 3, 4))], [[0, 1, 2, 3], [3, 2, 1, 0]], k.shade(ck.rgb("7d9450"), 0.1), ck.THIN, 0.5)
    hoe = s.at(-16, 120)
    k.rod(hoe, hoe + Vector((4, 14, 62)), 1.6, 1.4, TIMBER, None, 6)
    k.obox(hoe + Vector((4, 14, 58)), (3, 14, 7), 20, ck.IRON, None, 0.2)
    stakes(s, w, l)


def watchtower(s, w, l):
    """The tower on the ground: four holes for its legs, the legs beside them, its ladder, a coil of rope, and the lookout's cairn."""
    k = s.k
    for x, y in posts(w, l):
        for i in range(8):
            t = math.tau * i / 8 + 0.3
            k.stone(s.at(x + math.cos(t) * 15, y + math.sin(t) * 15, 3), (11, 9, 8), math.degrees(t), k.shade(ck.STONE, 0.1), jitter=0.14, round_=0.6)
    for i in range(4):
        x = -78 + i * 13.5
        k.rod(s.at(x, 4 + i * 3, 6.4), s.at(x + 2, l - 12 - i * 2, 6.4), 6.2, 5.2, k.shade(TIMBER, 0.1), None, 10)
    ladder(k, s.at(-71, 8, 14.5), s.at(-51, l - 22, 14.5), 8, 9)
    # A coil of rope.
    c = s.at(-w + 28, 54, 2)
    for ring in range(3):
        for i in range(16):
            a, b = math.tau * i / 16, math.tau * (i + 1) / 16
            r = 11 - ring * 0.8
            k.rod(c + Vector((math.cos(a) * r, math.sin(a) * r, ring * 3.4)), c + Vector((math.cos(b) * r, math.sin(b) * r, ring * 3.4)), 1.9, 1.9, ck.rgb("b99b62"), None, 6)
    # The cairn at the far corner: where the lookout sits now.
    for z, (n, r) in enumerate(((7, 13), (6, 10), (4, 7), (1, 0))):
        for i in range(n):
            t = math.tau * i / n + z
            k.stone(s.at(-w + 34 + math.cos(t) * r, l - 34 + math.sin(t) * r, 6 + z * 11), (17, 14, 12), math.degrees(t), k.shade(ck.STONE, 0.12), jitter=0.16)
    a = s.at(-w + 34, l - 34, 40)
    k.rod(a, a + Vector((0, 0, 44)), 2.0, 1.6, TIMBER, None, 7)
    cs.face(k, [a + Vector((1, 0, 43)), a + Vector((1, 0, 27)), a + Vector((25, 5, 31)), a + Vector((25, 5, 45))], RED, None, 0.3)
    stakes(s, w, l, 24)


def infirmary(s, w, l):
    """A shelter of canvas with two stretchers under it, water in jars, and washed cloths on a line."""
    k = s.k
    tops = []
    for x, y, h in ((-w + 8, 40, 56), (-44, 40, 52), (-44, l - 8, 70), (-w + 8, l - 8, 74)):
        a = s.at(x, y)
        k.rod(a, a + Vector((0, 0, h + 4)), 2.8, 2.4, k.shade(TIMBER, 0.1), None, 7)
        tops.append(a + Vector((0, 0, h)))
    for y in (68, 104):
        for m in (-10, 10):
            k.rod(s.at(-w + 20, y + m, 11), s.at(-58, y + m, 11), 1.8, 1.8, TIMBER, None, 6)
        for x in (-w + 30, -68):
            for m in (-10, 10):
                k.rod(s.at(x, y + m), s.at(x, y + m, 11), 1.8, 1.8, TIMBER, None, 6)
        k.obox(s.at((-w + 20 - 58) / 2, y, 10.4), (76, 19, 2), 0, k.shade(LINEN, 0.03), None, 0.4)
        k.stone(s.at(-w + 34, y, 15), (15, 17, 7), 0, LINEN, jitter=0.05, round_=1.0, tex=0.3)
        k.stone(s.at(-82, y, 14), (40, 19, 5), 0, (RED if y < 90 else BLUE), jitter=0.05, round_=0.8, tex=0.5)
    # Rolled half back, so the beds show.
    k.canvas([tops[0].lerp(tops[3], 0.42), tops[1].lerp(tops[2], 0.42), tops[2], tops[3]], sag=8, col=LINEN, n=14, folds=0.5)
    for a, b in ((tops[0], tops[3]), (tops[1], tops[2])):
        k.rod(a, b, 1.8, 1.8, k.shade(TIMBER, 0.1), None, 6)
    # The line.
    a, b = s.at(-14, 16), s.at(-14, l - 12)
    for p in (a, b):
        k.rod(p, p + Vector((0, 0, 58)), 2.4, 2.0, k.shade(TIMBER, 0.1), None, 7)
    k.rod(a + Vector((0, 0, 55)), b + Vector((0, 0, 55)), 0.8, 0.8, TWINE, ck.THIN, 5)
    for i, (y0, y1, drop) in enumerate(((26, 48, 34), (54, 72, 26), (80, 108, 36))):
        z = s.at(-14, y0).z + 55
        ink = k.ink()
        cols = 5
        for c in range(cols):
            p, q = y0 + (y1 - y0) * c / cols, y0 + (y1 - y0) * (c + 1) / cols
            k.mesh([(-13 + (c % 2) * 1.2, p, z), (-13 + ((c + 1) % 2) * 1.2, q, z), (-12 + ((c + 1) % 2) * 2.5, q, z - drop), (-12 + (c % 2) * 2.5, p, z - drop)], [[3, 2, 1, 0], [0, 1, 2, 3]],
                   tuple(v * (1.0 if c % 2 else 0.93) for v in LINEN), ink, 0.3)
    jar(k, s.at(-w + 26, 18), 11, 32)
    jar(k, s.at(-w + 50, 14), 9, 25)
    cs.crate(k, s.at(-72, 16), (30, 24, 18), 6)
    k.lathe(s.at(-72, 16, 20), [(8, 0, None), (13, 5, ck.rgb("d8d3c4")), (12, 5.2, ck.rgb("a9c4c4")), (0.1, 4.6, ck.rgb("a9c4c4"))], ck.rgb("d8d3c4"), sides=16, tex=0.1)
    stakes(s, w, l, 24)


def academy(s, w, l):
    """A school without a house: a blackboard, benches of planks on stones, a box of books."""
    k = s.k
    # The board, on an easel at the far wall, facing the benches.
    a = s.at(-w / 2 - 4, l - 14)
    for m in (-1, 1):
        k.rod(a + Vector((m * 27, 0, 0)), a + Vector((m * 20, 5, 82)), 2.4, 2.0, k.shade(TIMBER, 0.08), None, 7)
    k.rod(a + Vector((0, 22, 0)), a + Vector((0, 6, 76)), 2.2, 2.0, k.shade(TIMBER, 0.08), None, 7)
    k.box(a.x - 33, a.x + 33, a.y - 1.5, a.y + 2, a.z + 30, a.z + 74, k.shade(PLANK, 0.05), None, 0.7)
    k.box(a.x - 30, a.x + 30, a.y - 2.6, a.y - 1.4, a.z + 33, a.z + 71, SLATE, None, 0.3)
    y = a.y - 3.2

    def chalk(x0, z0, x1, z1):
        k.rod((a.x + x0, y, a.z + z0), (a.x + x1, y, a.z + z1), 0.75, 0.75, CHALK, ck.THIN, 4, 0.0)
    for line in ((-24, 40, -10, 63), (-10, 63, 2, 40), (2, 40, -24, 40), (-10, 63, -10, 40), (9, 62, 25, 62), (9, 55, 21, 55), (9, 48, 25, 48), (9, 41, 17, 41)):
        chalk(*line)
    for yy in (l - 48, l - 74):
        for x in (-w + 18, -24):
            k.stone(s.at(x, yy, 6), (15, 13, 13), k.rng.uniform(0, 40), k.shade(ck.STONE, 0.1), jitter=0.14)
        k.obox(s.at(-w / 2 - 3, yy, 12), (w - 26, 13, 3.4), k.rng.uniform(-3, 3), k.shade(PLANK, 0.06), None, 0.8)
    cs.crate(k, s.at(-14, l - 22), (22, 18, 16), 10)
    for i, col in enumerate((RED, BLUE, OCHRE)):
        k.obox(s.at(-14, l - 22, 18 + i * 3.2), (15, 11, 3), 12 + i * 17, k.shade(col, 0.05), None, 0.3)
    stakes(s, w, l, 22)


def kit(land, name):
    s = Spot(land, name)
    globals()[name](s, *size(name))
    return s.k
