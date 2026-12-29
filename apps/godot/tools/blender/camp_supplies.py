"""What the villages sent, waiting to be taken in at the start of the game: three small stacks, each set down where it will be used.

  sacks       grain, dates and oil by the cave's mouth, in the shade where food keeps
  crates      cases of tools beside the place of the armory
  strongbox   the money chest before the old house that becomes the command post

They are the camp's own size (a sack is a sack beside the people who carry it) and stand in the camp's own light and shade, like the places
of the buildings (camp_plots.py).

  blender -b -P tools/blender/camp_render.py -- supplies [id ...]     art/camp/supplies/<id>.webp, "<id>_supply" in data/camp-art.json

Points are round the middle of the stack: +x comes towards the viewer's right, -y towards the viewer's left, so what is tall stands at -x, +y.
"""

import math

from mathutils import Vector

import camp_houses
import camp_kit as ck
import camp_terrain as land
import camp_plots as cp
import camp_still as cs

# Painting px of the middle of each stack, the terrace it is on, its turn.
PLACES = {
    "sacks": ((876, 912), land.YARD, 4),
    "crates": ((1262, 996), land.YARD, -6),
    "strongbox": ((846, 366), land.HQ, 8),
}
NAMES = tuple(PLACES)
# Nothing of a stack is farther than this from its middle.
REACH = 44

WICKER, DATE, OIL = ck.rgb("b58a4e"), ck.rgb("6b3f24"), ck.rgb("a9663f")
ROPE, CANVAS, STEEL = ck.rgb("c9b083"), ck.rgb("8f8a5e"), ck.rgb("8b8d8c")
GREEN = ck.rgb("4f6f56")
PINE, BATTEN = ck.rgb("b98f5d"), ck.rgb("94693f")


def dig(land_):
    """The ground trodden by the people who carried it all here."""
    for name in NAMES:
        g = cp.Dig(land_, name, PLACES)
        g.paint(g.disc(0, 0, 26), cp.PALE, 0.55, 14)


def kit(land_, name):
    s = cp.Spot(land_, name, PLACES)
    BUILD[name](s)
    return s.k


def boards(s, x, y, w, l, n=4):
    """A few boards laid on two battens, to keep things off the ground."""
    k = s.k
    for m in (-1, 1):
        k.obox(s.at(x + m * w * 0.34, y), (4, l, 2.6), 0, k.shade(cp.PLANK, 0.1), None, 0.7)
    for i in range(n):
        q = -l / 2 + (i + 0.5) * l / n
        k.obox(s.at(x + k.rng.uniform(-1.5, 1.5), y + q, 2.6), (w, l / n - 1.2, 2.0), k.rng.uniform(-1.5, 1.5), k.shade(cp.PLANK, 0.12), None, 0.9)


def woven_bag(k, at, turn, length, r, bands):
    """A long wool grain bag lying on its side, striped across, drawn in at both ends as the mountain's weavers make them."""
    rings, sides, n = [], 14, len(bands)
    for i in range(n * 2 + 1):
        t = i / (n * 2)
        belly = r * (0.52 + 0.48 * math.sin(math.pi * min(1.0, max(0.0, t * 0.92 + 0.04))) ** 0.55)
        rings.append((-length / 2 + length * t, belly))
    pts = []
    for x, b in rings:
        for j in range(sides):
            a = math.tau * j / sides
            pts.append(cs._at(at, turn, x, math.cos(a) * b * 1.12, max(0.2, r * 0.82 + math.sin(a) * b * 0.86)))
    faces = [[i * sides + j, (i + 1) * sides + j, (i + 1) * sides + (j + 1) % sides, i * sides + (j + 1) % sides] for i in range(len(rings) - 1) for j in range(sides)]
    ends = [[j for j in range(sides)], [(len(rings) - 1) * sides + j for j in range(sides)][::-1]]
    first = len(k.faces)
    k.mesh([tuple(p) for p in pts], faces + ends, bands[0], None, 0.6)
    for i in range(len(rings) - 1):
        for j in range(sides):
            k.cols[first + i * sides + j] = tuple(c * k.rng.uniform(0.95, 1.05) for c in bands[i // 2])
    for m in (-1, 1):
        end = cs._at(at, turn, m * length / 2, 0, r * 0.82)
        k.rod(end, cs._at(at, turn, m * (length / 2 + 4), 0, r * 0.7), 2.4, 1.4, ROPE, ck.THIN, 6)


def basket(k, at, r, h, fill):
    """A shallow basket heaped with dates."""
    k.lathe(at, [(r * 0.7, 0, None), (r * 0.9, h * 0.45, WICKER), (r, h, WICKER), (r * 0.9, h, ck.rgb("8c6636"))], k.shade(WICKER, 0.05), sides=16, tex=0.8)
    for i in range(26):
        a, d = i * 2.4, r * 0.8 * math.sqrt(i / 26)
        k.stone(at + Vector((math.cos(a) * d, math.sin(a) * d, h + 2.6 * (1 - d / r))), (5.2, 3.4, 3.2), math.degrees(a) * 1.7, k.shade(fill, 0.12), jitter=0.06, round_=1.0, tex=0.2)


def case(k, at, turn, size, lid=0.0):
    """A long wooden case: boarded sides, battens round it, rope at both ends."""
    sx, sy, sz = size
    k.obox(at, (sx, sy, sz), turn, k.shade(PINE, 0.06), None, 0.9)
    for i in range(3):
        k.obox(cs._at(at, turn, 0, -sy / 2 + (i + 0.5) * sy / 3, sz), (sx + 1.4, sy / 3 - 0.9, 1.8), turn + (lid if i == 0 else 0.0), k.shade(PINE, 0.12), None, 0.9)
    for m in (-0.33, 0.33):
        k.obox(cs._at(at, turn, m * sx, 0, 0), (3.4, sy + 1.6, sz + 3.0), turn, k.shade(BATTEN, 0.08), None, 0.7)
    for m in (-1, 1):
        a, b = cs._at(at, turn, m * (sx / 2 + 0.6), -sy * 0.24, sz * 0.72), cs._at(at, turn, m * (sx / 2 + 0.6), sy * 0.24, sz * 0.72)
        low = cs._at(at, turn, m * (sx / 2 + 2.6), 0, sz * 0.42)
        k.rod(a, low, 0.9, 0.9, ROPE, ck.THIN, 5)
        k.rod(low, b, 0.9, 0.9, ROPE, ck.THIN, 5)


def coil(k, at, r):
    """A coil of rope."""
    for turn_ in range(3):
        rr, n = r - turn_ * 0.8, 14
        for i in range(n):
            a, b = math.tau * i / n, math.tau * (i + 1) / n
            k.rod(at + Vector((math.cos(a) * rr, math.sin(a) * rr, 1.4 + turn_ * 2.3)), at + Vector((math.cos(b) * rr, math.sin(b) * rr, 1.4 + turn_ * 2.3)), 1.4, 1.4, k.shade(ROPE, 0.08), ck.THIN, 6)


def coins(k, at, n, spread):
    for i in range(n):
        a, d = i * 2.4, spread * math.sqrt((i + 0.5) / n)
        k.lathe(at + Vector((math.cos(a) * d, math.sin(a) * d, 0.2)), [(1.7, 0, None), (1.7, 0.8, cp.BRASS)], cp.BRASS, sides=9, tex=0.1)


def sacks(s):
    k = s.k
    boards(s, -4, 4, 56, 40)
    top = 4.8
    for x, y, turn, lean in ((-20, 13, 10, (1, -1)), (1, 15, -15, (-1, -2)), (-21, -6, 35, (2, 1))):
        cs.sack(k, s.at(x, y, top), turn, size=(23, 18, 30), lean=lean)
    red, wool, dark = cp.RED, cp.CREAM, ck.rgb("5a4334")
    woven_bag(k, s.at(4, -4, top), 4, 36, 8.5, (wool, red, wool, dark, wool, red, wool))
    basket(k, s.at(26, -13), 9.5, 7, DATE)
    cp.jar(k, s.at(29, 13), 7, 21, OIL)
    k.lathe(s.at(29, 13, 20.5), [(3.2, 0, None), (3.0, 3, WICKER), (0.6, 4, WICKER)], WICKER, sides=10, tex=0.3)


def crates(s):
    k = s.k
    case(k, s.at(-6, 14), 2, (46, 19, 13))
    case(k, s.at(-4, -8), -3, (46, 19, 13), lid=3)
    case(k, s.at(-9, 5, 15), 9, (42, 18, 12))
    # A cloth thrown over the far end of the stack.
    c = [cs._at(s.at(-9, 5, 29.4), 9, x, y) for x, y in ((-23, 11), (2, 12), (4, -11), (-22, -12))]
    k.canvas(c, sag=1.2, col=CANVAS, n=10, folds=0.5)
    drop = [c[3], c[2], c[2] + Vector((1, -2, -14)), c[3] + Vector((-1, -2, -11))]
    k.canvas(drop, sag=0.8, col=k.shade(CANVAS, 0.03), n=8, folds=0.8)
    # Picks and shovels tied in a bundle, leaning on the near end.
    foot, head = s.at(30, 4), s.at(15, 9, 38)
    for i, (dx, dy) in enumerate(((0, 0), (3.4, 1.5), (1.0, 4.2))):
        a, b = foot + Vector((dx, dy * 1.4, 0)), head + Vector((dx * 0.6, dy * 1.2, i * 2.0))
        k.rod(a, b, 1.3, 1.2, k.shade(ck.rgb("a98256"), 0.1), ck.THIN, 6)
        if i == 1:
            k.obox(b - Vector((0, 0, 1)), (8, 1.8, 11), 30, STEEL, None, 0.2)
        else:
            k.rod(b + Vector((-7, -5, -2.5)), b, 0.7, 1.7, STEEL, None, 6)
            k.rod(b, b + Vector((7, 5, -2.5)), 1.7, 0.7, STEEL, None, 6)
    mid = foot.lerp(head, 0.55)
    k.rod(mid + Vector((-1.6, 0.5, -1)), mid + Vector((5, 5, 1)), 1.0, 1.0, ROPE, ck.THIN, 5)
    coil(k, s.at(24, -14), 7.5)


def strongbox(s):
    k = s.k
    cp.rug(s, 0, 0, 4, 46, 30, (cp.RED, cp.CREAM, cp.BLUE, cp.CREAM, cp.RED))
    at, turn, sx, sy, sz = s.at(-5, 4, 1.8), 6, 31, 19, 12
    k.obox(at, (sx, sy, sz), turn, k.shade(GREEN, 0.05), None, 0.6)
    lid = Vector(at) + Vector((0, 0, sz))
    cs.arch(k, lid, turn, 0, sx + 1.4, sy / 2 + 0.4, 7.0, k.shade(GREEN, 0.04), None)
    for x in (-sx * 0.40, 0, sx * 0.40):
        cs.arch(k, lid, turn, x, 3.0, sy / 2 + 0.4, 7.0, cp.BRASS, None, grow=0.7)
        k.obox(cs._at(at, turn, x, 0, 0), (3.0, sy + 1.3, sz), turn, cp.BRASS, None, 0.2)
    k.obox(cs._at(at, turn, 0, -sy / 2 - 0.9, sz - 5), (6.4, 1.6, 7.4), turn, ck.IRON, None, 0.2)
    k.obox(cs._at(at, turn, 0, -sy / 2 - 1.8, sz - 3), (1.8, 0.8, 2.8), turn, ck.DARK, ck.THIN, 0.1)
    for x, y, col in ((17, 8, cp.CREAM), (17, -4, cp.OCHRE)):
        cs.sack(k, s.at(x, y, 1.8), k.rng.uniform(0, 90), size=(10, 9, 12), lean=(0.6, 0), col=col)
    coins(k, s.at(12, -11, 1.8), 9, 5)
    k.obox(s.at(-14, -11, 1.8), (12, 9, 2.6), 24, ck.rgb("6d3b2c"), None, 0.3)
    k.obox(s.at(-13.7, -11.2, 2.3), (12, 8.4, 1.6), 24, cp.CREAM, ck.THIN, 0.2)


BUILD = {"sacks": sacks, "crates": crates, "strongbox": strongbox}
