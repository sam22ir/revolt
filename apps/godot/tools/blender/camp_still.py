"""Things in the camp that keep still, posed in code: tents, the stock a full producer piles up (sacks, slatted crates, the strongbox),
the cooking fire, and the empty plot a building at level 0 stands on.

Each is built round the world origin, so its foot shows at the middle of its picture, FOOT of the way down (CampLife.STILL_FOOT).
"""

import math

from mathutils import Matrix, Vector

import camp_kit as ck

# A picture's size in painting px.
SIZE = {
    "tent": (150, 120),
    "sacks_small": (84, 64), "sacks_big": (90, 76),
    "crates_small": (64, 56), "crates_big": (90, 84),
    "chest_small": (56, 48), "chest_big": (84, 66),
    "fire": (64, 76),
    # The empty plot of a building (CampArt.PLOT): its ground diamond is 328 px wide; the picture is cut to what it holds.
    "plot": (356, 236),
}
FOOT = 0.8
# Where the foot shows, as a share of the picture's height (the plot's is the middle of its ground diamond).
FOOTS = {"plot": 0.57}
STILLS = tuple(SIZE)


TOWARDS = Vector((0.612, -0.612, 0.5))  # from the scene to the camera


def face(k, pts, col, ink=None, tex=0.5, toward=TOWARDS):
    """One flat face, wound so it faces `toward`: a face drawn both ways flickers between its two shadings, and one with the
    thin ink id comes out part see-through, so cloth and boards take their own ink."""
    a, b, c = (Vector(p) for p in pts[:3])
    flip = (b - a).cross(c - a).dot(toward) < 0
    k.mesh(pts, [list(range(len(pts)))[::-1] if flip else list(range(len(pts)))], col, ink, tex)


def foot_of(name):
    return FOOTS.get(name, FOOT)

FLAME, EMBER, ASH = ck.rgb("e8a04a"), ck.rgb("f4d27a"), ck.rgb("6d635a")
BAND = ck.rgb("7d583c")


def tent(k):
    """A ridge tent of patched canvas on two poles, guy ropes out to pegs, its open end dark."""
    long, half, ridge = 76.0, 30.0, 46.0
    fr, br = Vector((long / 2, 0, ridge)), Vector((-long / 2, 0, ridge))
    for side in (1, -1):
        fg, bg = Vector((long / 2 + 4, side * half, 0)), Vector((-long / 2 - 4, side * half, 0))
        k.canvas([fr, br, bg, fg], sag=3.0, col=k.shade(ck.CANVAS, 0.05), n=14, folds=0.6)
    k.mesh([(long / 2 + 3, half - 3, 0.5), (long / 2 + 3, -half + 3, 0.5), (long / 2 + 1, 0, ridge - 4)], [[0, 1, 2]], ck.DARK, None, 0.2)
    for end in (fr, br):
        k.rod((end.x, 0, 0), end + Vector((0, 0, 5)), 1.8, 1.6, ck.WOOD, None, 6)
        peg = Vector((end.x + math.copysign(26, end.x), 0, 0))
        k.rod(end + Vector((0, 0, 3)), peg, 0.5, 0.5, ck.SHADE, ck.THIN, 4)
        k.obox(peg, (3, 3, 4), 0, ck.WOOD, None, 0.2)


TWINE, BRASS, PALE = ck.rgb("7a6040"), ck.rgb("c8a24a"), ck.rgb("d9c7a0")
PLANK = ck.rgb("84603f")


def _at(at, turn, x, y, z=0.0):
    """The world point at local (x, y, z) of something standing on `at`, turned `turn` degrees."""
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    return Vector((at[0] + c * x - s * y, at[1] + s * x + c * y, at[2] + z))


def sack(k, at, turn=0.0, size=(25, 19, 33), lean=(0.0, 0.0), lying=False, col=None):
    """A burlap sack: a slumped belly, a pinched neck tied with twine, a floppy mouth. Lying, it rests on its side, mouth along +X."""
    col = k.shade(col or ck.SACK, 0.07)
    # (height share, width share, depth share): wide low down, where the grain settles.
    rings = ((0.0, 0.55, 0.42), (0.1, 0.96, 0.8), (0.32, 1.0, 0.86), (0.56, 0.9, 0.74), (0.74, 0.68, 0.52), (0.85, 0.3, 0.26),
             (0.9, 0.4, 0.33), (0.97, 0.3, 0.22), (1.0, 0.1, 0.08))
    sides = 11
    wob = [[k.rng.uniform(-0.07, 0.07) for _ in range(sides)] for _ in rings]
    lie = Matrix.Rotation(math.radians(-90 + k.rng.uniform(-6, 6)), 3, "Y") if lying else Matrix.Identity(3)
    pts = []
    for r, (zf, wf, df) in enumerate(rings):
        for j in range(sides):
            t = math.tau * j / sides
            p = Vector((math.cos(t) * wf * size[0] / 2 * (1 + wob[r][j]), math.sin(t) * df * size[1] / 2 * (1 + wob[r][j]), zf * size[2]))
            p += Vector((lean[0] * zf, lean[1] * zf, 0))
            pts.append(lie @ p)
    rest = size[0] / 2 * 0.98 if lying else 0.0
    pts = [_at(at, turn, p.x, p.y, p.z + rest) for p in pts]
    faces, tones = [], []
    for r in range(len(rings) - 1):
        for j in range(sides):
            faces.append([r * sides + j, r * sides + (j + 1) % sides, (r + 1) * sides + (j + 1) % sides, (r + 1) * sides + j])
            neck = r in (4, 5)
            tones.append(TWINE if neck else tuple(c * k.rng.uniform(0.9, 1.06) * (0.9 + 0.1 * r / 4 if r < 4 else 1.0) for c in col))
    faces.append(list(range(sides - 1, -1, -1)))
    tones.append(col)
    faces.append(list(range((len(rings) - 1) * sides, len(rings) * sides)))
    tones.append(col)
    first = len(k.faces)
    k.mesh([tuple(p) for p in pts], faces, col, None, 0.6)
    for i, tone in enumerate(tones):
        k.cols[first + i] = tone


def sacks(k, big):
    # Standing sacks leaning on one another, a few lying across them.
    stand = [((0, 0), 0, (0, 0)), ((-15, 11), 30, (2, -1)), ((13, -12), -20, (-2, 1.5))]
    lie = []
    if big:
        stand += [((18, 14), 15, (-1, -2)), ((-17, -12), 40, (2, 0))]
        lie += [((-3, 3), 20, 24), ((5, -13), -70, 22)]
    for (x, y), turn, lean in stand:
        sack(k, Vector((x, y, 0)), turn, lean=lean)
    for (x, y), turn, z in lie:
        sack(k, Vector((x, y, z)), turn, size=(24, 19, 30), lying=True)


def crate(k, at, size, turn=0.0, lid_ajar=0.0):
    """A slatted crate: dark inside, boards with gaps between them, corner posts, a lid of planks, a brace on one face."""
    sx, sy, sz = size
    k.obox(at, (sx - 3, sy - 3, sz - 1), turn, ck.DARK, None, 0.2)
    for sxn in (-1, 1):
        for syn in (-1, 1):
            k.obox(_at(at, turn, sxn * (sx / 2 - 2.2), syn * (sy / 2 - 2.2)), (4.4, 4.4, sz), turn, k.shade(ck.WOOD, 0.08), None, 0.7)
    boards = 3
    gap = sz / boards
    for i in range(boards):
        z = 1.2 + i * gap
        for side in (-1, 1):
            k.obox(_at(at, turn, 0, side * (sy / 2 - 0.9), z), (sx - 1, 1.8, gap - 2.2), turn, k.shade(PLANK, 0.1), None, 0.8)
            k.obox(_at(at, turn, side * (sx / 2 - 0.9), 0, z), (1.8, sy - 1, gap - 2.2), turn, k.shade(PLANK, 0.1), None, 0.8)
    a, b = _at(at, turn, -sx / 2 + 3, sy / 2 + 0.6, 3), _at(at, turn, sx / 2 - 3, sy / 2 + 0.6, sz - 4)
    k.rod(a, b, 1.1, 1.1, k.shade(PLANK, 0.1), None, 5, 0.6)
    planks = 4
    for i in range(planks):
        y = -sy / 2 + (i + 0.5) * sy / planks
        k.obox(_at(at, turn, 0, y, sz - 1), (sx + 1.5, sy / planks - 0.8, 2.6), turn + lid_ajar * (1 if i == 0 else 0), k.shade(PLANK, 0.1), None, 0.8)
    k.obox(_at(at, turn, -sx * 0.18, -sy / 2 - 0.4, sz * 0.5), (7, 0.7, 5), turn, PALE, ck.THIN, 0.3)


def crates(k, big):
    spots = [((0, 0, 0), 10), ((-4, 25, 0), -8)]
    if big:
        spots += [((25, -4, 0), 4), ((2, 6, 20), 14), ((-2, -25, 0), -4), ((21, 19, 0), 22)]
    for at, turn in spots:
        crate(k, Vector(at), (22, 22, 19), turn, lid_ajar=4 if at[2] else 0)


def arch(k, at, turn, x, width, rx, rz, col, ink, grow=0.0, n=9):
    """A half-round slice across a chest's lid, `width` along X at local `x`: radius rx across, rz high."""
    pts = []
    for xx in (x - width / 2, x + width / 2):
        for i in range(n + 1):
            t = math.pi * i / n
            pts.append(_at(at, turn, xx, math.cos(t) * (rx + grow), math.sin(t) * (rz + grow)))
    faces = [[i, i + 1, n + 1 + i + 1, n + 1 + i] for i in range(n)]
    faces.append([n + 1 + i for i in range(n + 1)])
    faces.append([n - i for i in range(n + 1)])
    k.mesh([tuple(p) for p in pts], faces, col, ink, 0.4)


def chest(k, at, turn=0.0, size=(34, 22, 15), brass=True):
    """An iron-bound strongbox: a plank body, a round lid, three straps, corner plates, a lock, rope handles."""
    sx, sy, sz = size
    wood = k.shade(ck.WOOD, 0.05)
    k.obox(at, (sx, sy, sz), turn, wood, None, 0.7)
    for i in range(4):
        k.obox(_at(at, turn, 0, -sy / 2 + (i + 0.5) * sy / 4, sz * 0.5 - 0.5), (sx + 0.6, 0.5, sz - 1.5), turn, k.shade(PLANK, 0.12), ck.THIN, 0.9)
    rx, rz = sy / 2, 8.5
    lid = Vector(at) + Vector((0, 0, sz))
    arch(k, lid, turn, 0, sx + 1.5, rx, rz, k.shade(PLANK, 0.06), None)
    for x in (-sx * 0.36, 0, sx * 0.36):
        arch(k, lid, turn, x, 3.2, rx, rz, ck.IRON, None, grow=0.7)
        k.obox(_at(at, turn, x, 0, 0), (3.2, sy + 1.4, sz), turn, ck.IRON, None, 0.2)
    for sxn in (-1, 1):
        for syn in (-1, 1):
            k.obox(_at(at, turn, sxn * (sx / 2 - 2), syn * (sy / 2 - 1), 0), (5, 3, 4), turn, ck.IRON, None, 0.2)
    if brass:
        k.obox(_at(at, turn, 0, -sy / 2 - 0.6, sz - 3), (6, 1.4, 7.5), turn, BRASS, None, 0.2)
        k.obox(_at(at, turn, 0, -sy / 2 - 1.1, sz - 5), (2, 1, 3), turn, ck.DARK, ck.THIN, 0.2)
    for side in (-1, 1):
        a = _at(at, turn, side * (sx / 2 + 0.3), -3.5, sz - 3.5)
        b = _at(at, turn, side * (sx / 2 + 0.3), 3.5, sz - 3.5)
        k.rod(a, b, 1.0, 1.0, TWINE, ck.THIN, 5, 0.4)


def chests(k, big):
    chest(k, Vector((0, 0, 0)), 12)
    if big:
        chest(k, Vector((-4, 27, 0)), -8, (26, 17, 12), brass=False)
        for x, y in ((24, -10), (25, 13)):
            sack(k, Vector((x, y, 0)), k.rng.uniform(0, 90), size=(20, 16, 26), lean=(1, 1))


def fire(k):
    """A cooking fire in a ring of stones, a pot hung from a tripod over it."""
    for i in range(9):
        t = math.tau * i / 9
        k.stone(Vector((math.cos(t) * 15, math.sin(t) * 15, 3)), (8, 7, 6), math.degrees(t), k.shade(ck.STONE, 0.1), jitter=0.1, round_=0.8)
    k.stone(Vector((0, 0, 1)), (24, 24, 2), 0, ASH, jitter=0.05, round_=1.0, tex=0.3)
    for t in (20, 80, 140):
        a = math.radians(t)
        k.rod((math.cos(a) * 11, math.sin(a) * 11, 2), (-math.cos(a) * 9, -math.sin(a) * 9, 6), 2.0, 1.8, ck.WOOD, None, 6)
    for x, y, z, r, col in ((0, 0, 9, 7, FLAME), (3, -2, 15, 5, FLAME), (-2, 2, 17, 3.5, EMBER), (1, 0, 21, 2.5, EMBER)):
        k.stone(Vector((x, y, z)), (r * 2, r * 2, r * 2.6), 0, col, jitter=0.15, round_=1.0, tex=0.1)
    top = Vector((0, 0, 50))
    for t in (0, 120, 240):
        a = math.radians(t + 30)
        k.rod((math.cos(a) * 24, math.sin(a) * 24, 0), top, 1.4, 1.2, ck.WOOD, None, 6)
    k.rod(top, top + Vector((0, 0, -18)), 0.5, 0.5, ck.IRON, ck.THIN, 4)
    k.lathe((0, 0, 22), [(6, 0, None), (9, 3, ck.IRON), (9.5, 8, ck.IRON), (8, 10, ck.IRON), (7, 10.5, ck.DARK)], ck.IRON, sides=14, tex=0.3)


PLOT_HALF = 116.0  # the plot's ground is a square this far from its middle to each side: 328 px across on the screen
EARTH, DUG, RAG, ROPE = ck.rgb("b08556"), ck.rgb("7a5a3c"), ck.rgb("b0483a"), ck.rgb("a98d5a")


def _round_square(k, half, n=36, wobble=4.5, power=5.0):
    """The outline of the cleared ground: a square with rounded corners and a hand-dug edge."""
    out = []
    for i in range(n):
        t = math.tau * i / n
        c, s = math.cos(t), math.sin(t)
        r = half / (abs(c) ** power + abs(s) ** power) ** (1 / power)
        r += k.rng.uniform(-wobble, wobble)
        out.append((c * r, s * r))
    return out


def plot(k):
    """The empty plot of a building: the building site, at full size."""
    site(k, PLOT_HALF)


def site(k, half, detail=1.0, pegs=True, spread=0.5, ropes=(0, 1, 2, 3)):
    """A building site: a cleared and trodden pad ringed with rubble, the footprint pegged out in dark soil (`pegs`), corner posts
    with rope and a rag each, a stack of boards, a heap of stone, a shovel in the ground, a barrel. `half` is the pad's half
    width, `detail` scales the things on it (a smaller site has smaller stones, posts and boards), `spread` is how far from the middle,
    as a share of `half`, the stack, heap and barrel stand, `ropes` which of the four sides hang a rope (a building on the pad hides the near ones).
    The ground it shows on is the same for every site."""
    h, d = half, detail
    # The pad: low, packed, a little darker than the ground round it, its edge hand-dug.
    k.prism(_round_square(k, h - 8 * d), 0, 3.0, k.shade(EARTH, 0.03), None, 0.9, top=k.shade(EARTH, 0.05))
    # Rubble along the edge, with gaps, bigger at the corners.
    count = max(18, round(34 * d))
    for i in range(count):
        t = math.tau * i / count + k.rng.uniform(-0.04, 0.04)
        c, s = math.cos(t), math.sin(t)
        r = (h - 4 * d) / (abs(c) ** 5 + abs(s) ** 5) ** 0.2
        if k.rng.random() < 0.18:
            continue
        big = k.rng.uniform(9, 17) * d
        k.stone(Vector((c * r, s * r, big * 0.3)), (big * 1.2, big, big * 0.75), math.degrees(t) + k.rng.uniform(-25, 25),
                ck.STONE if k.rng.random() < 0.7 else ck.ROCK, jitter=0.14, round_=0.5, tex=0.8)
    # The footprint pegged out: dashes of dark soil with a peg at each corner.
    if pegs:
        f = h * 0.6
        for a, b in (((-f, -f), (f, -f)), ((f, -f), (f, f)), ((f, f), (-f, f)), ((-f, f), (-f, -f))):
            length = math.hypot(b[0] - a[0], b[1] - a[1])
            turn = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
            dist = 0.0
            while dist < length - 4:
                mid = dist + 7.0
                at = (a[0] + (b[0] - a[0]) * mid / length, a[1] + (b[1] - a[1]) * mid / length, 3.0)
                k.obox(at, (14, 3.4, 0.8), turn, k.shade(DUG, 0.05), ck.THIN, 0.8)
                dist += 21.0
        for x, y in ((-f, -f), (f, -f), (f, f), (-f, f)):
            k.rod((x, y, 3), (x, y, 11), 1.5, 1.2, k.shade(PLANK, 0.1), None, 5, 0.6)
    # Posts at the pad's corners, rope between them, a red rag on each.
    post = h * 0.9
    tops = []
    for x, y in ((-post, -post), (post, -post), (post, post), (-post, post)):
        k.rod((x, y, 0), (x, y, 40 * d), 3.8 * d, 3.2 * d, k.shade(ck.WOOD, 0.08), None, 7, 0.7)
        k.rod((x, y, 40 * d), (x, y, 42.5 * d), 3.0 * d, 2.4 * d, k.shade(PLANK, 0.1), None, 7, 0.5)
        tops.append(Vector((x, y, 34 * d)))
        face(k, [(x + 3.2 * d, y, 38 * d), (x + 3.2 * d, y, 31 * d), (x + 13 * d, y + 3 * d, 30 * d), (x + 13 * d, y + 3 * d, 37 * d)], RAG, None, 0.3)
    for i in ropes:
        a, b = tops[i], tops[(i + 1) % 4]
        n = 10
        prev = a
        for j in range(1, n + 1):
            t = j / n
            p = a.lerp(b, t)
            p.z -= 9.0 * d * 4 * t * (1 - t)
            k.rod(prev, p, 1.5 * d, 1.5 * d, ROPE, ck.THIN, 4, 0.5)
            prev = p
    # A stack of boards at one corner, laid crosswise.
    stack = Vector((-h * spread, h * (spread + 0.02), 3.0))
    for layer in range(4):
        for i in range(4 - layer // 2):
            across = layer % 2
            off = (i - (3 - layer // 2) / 2) * 13.0 * d
            at = stack + Vector((off if not across else 0, 0 if not across else off, layer * 3.4 * d))
            k.obox(at, ((13.5 if not across else 60) * d, (60 if not across else 13.5) * d, 3.2 * d), k.rng.uniform(-3, 3), k.shade(PLANK, 0.1), None, 0.8)
    # A heap of stone and two squared blocks at the other corner.
    heap = Vector((h * spread, -h * spread, 3.0))
    for dx, dy, dz, sz in ((0, 0, 7, 20), (-15, 8, 5, 15), (13, 6, 5, 16), (4, -14, 5, 15), (-4, 2, 17, 14), (16, -10, 3, 9)):
        k.stone(heap + Vector((dx, dy, dz)) * d, (sz * 1.2 * d, sz * d, sz * 0.8 * d), k.rng.uniform(0, 180), ck.STONE if dz < 15 else ck.QUOIN,
                jitter=0.16, round_=0.45, tex=0.8)
    for dx, dy, turn in ((-34, -20, 20), (-26, -34, 5)):
        k.obox(heap + Vector((dx, dy, 0)) * d, (22 * d, 14 * d, 12 * d), turn, k.shade(ck.QUOIN, 0.05), None, 0.8)
    # A shovel stuck in the ground, and a barrel of water.
    sh = Vector((-h * 0.12, -h * (spread + 0.12), 3.0))
    top = sh + Vector((-5, 3, 38)) * d
    k.rod(sh + Vector((0, 0, 9 * d)), top, 1.4 * d, 1.4 * d, k.shade(PLANK, 0.05), None, 5, 0.6)
    k.rod(top + Vector((-4 * d, 0, 0)), top + Vector((4 * d, 0, 0)), 1.2 * d, 1.2 * d, k.shade(PLANK, 0.05), None, 5, 0.6)
    k.obox(sh, (11 * d, 1.8 * d, 14 * d), 30, ck.IRON, None, 0.3)
    k.barrel(Vector((h * 0.15, h * (spread + 0.12), 3.0)), r=9.0 * d, h=24.0 * d)


def build(name):
    """One still thing as a kit, its foot on the world origin."""
    k = ck.Kit(sum(map(ord, name)), ck.BODY)
    k.frame = Matrix.Translation(k.ground(*ck.CENTRE))
    if name == "tent":
        tent(k)
    elif name == "fire":
        fire(k)
    elif name == "plot":
        plot(k)
    else:
        kind, size = name.split("_")
        {"sacks": sacks, "crates": crates, "chest": chests}[kind](k, size == "big")
    return k
