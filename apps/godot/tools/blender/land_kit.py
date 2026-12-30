"""Parts the two far lands share: thatched houses, huts on stilts, broad leaves, bamboo, limestone towers, cattle, water in fields. Same scale and
paint as world_props.py; `spot` is a place on the picture in map px."""

import math

from mathutils import Matrix, Vector

import camp_dress as dress
import camp_kit as ck
import world_props as wp
from world_places import done, put
from world_props import TILE, UPWARD, spot

THATCH, THATCH_DARK = ck.rgb("c2a263"), ck.rgb("8d6f3f")
BAMBOO, BAMBOO_DRY = ck.rgb("7f9a45"), ck.rgb("c4ab6a")
PLANK, POST = ck.rgb("a17c55"), ck.rgb("6f5136")
LEAF, DEEP_LEAF, YOUNG = ck.rgb("6f9143"), ck.rgb("55793a"), ck.rgb("a3b94f")
WATER = ck.rgb("8fb3ab")
MUD = ck.rgb("8a6847")
LIME = ck.rgb("a9a596")


def side_of(k):
    """The two ways on the picture: to the right, and down the screen."""
    return Vector((ck.S45, ck.S45, 0)), Vector((ck.S45, -ck.S45, 0))


def thatch_roof(k, w, l, base, rise, eave=20.0, col=THATCH, hip=0.0):
    """A thick thatched roof over a house w x l centred at the frame's middle, its ridge along y; `hip` leans the gables in."""
    hw, y0, y1 = w / 2 + eave, -l / 2 - eave * 0.8, l / 2 + eave * 0.8
    layers = 5
    n = max(8, int((y1 - y0) / 13))
    for s in (-1, 1):
        for i in range(layers):
            t0, t1 = i / layers, (i + 1.24) / layers
            pts = []
            for j in range(n + 1):
                f = j / n
                for t, lift, rag in ((t0, 9.0, 0.0), (t1, 11.0, 1.0)):
                    t = min(t, 1.03)
                    lean = hip * (1 - t) * (1 if f < 0.5 else -1) * (abs(f - 0.5) * 2) ** 6
                    x = s * hw * t
                    z = base + rise * (1 - t) - (12 * t if t > 0.96 else 0)
                    pts.append(Vector((x, y0 + (y1 - y0) * f + lean, z + lift - k.rng.uniform(0, 5) * rag)))
            faces = [[j * 2, j * 2 + 1, j * 2 + 3, j * 2 + 2] for j in range(n)]
            faces += [f[::-1] for f in faces]
            k.mesh(pts, faces, tuple(c * (0.90 + 0.16 * (1 - t0)) for c in k.shade(col, 0.05)), None, 0.95)
    # The gable's end: the roof's thickness, then the ridge of tied straw.
    for y in (y0, y1):
        k.mesh([Vector((-hw, y, base - 3)), Vector((-hw, y, base + 8)), Vector((0, y, base + rise + 10)), Vector((hw, y, base + 8)), Vector((hw, y, base - 3)), Vector((0, y, base + rise - 4))],
               [[0, 1, 2, 5], [5, 2, 3, 4], [5, 2, 1, 0], [4, 3, 2, 5]], tuple(c * 0.72 for c in col), None, 0.8)
    k.rod((0, y0 - 3, base + rise + 9), (0, y1 + 3, base + rise + 9), 7, 7, tuple(c * 0.86 for c in col), None, 8, 0.95)
    for i in range(int(l / 34) + 1):
        y = y0 + 12 + (y1 - y0 - 24) * i / max(1, int(l / 34))
        for s in (-1, 1):
            k.rod((0, y, base + rise + 15), (s * 26, y, base + rise - 12 + 6), 2.2, 2.0, POST, None, 5, 0.6)


def boards(k, w, l, z0, z1, col=PLANK, wall="plank"):
    """The walls of a house centred in the frame: upright planks or split bamboo, with a door in the gable."""
    k.box(-w / 2, w / 2, -l / 2, l / 2, z0, z1, k.shade(col, 0.04), None, 0.8)
    step = 13 if wall == "plank" else 8
    for i in range(int(l / step)):
        y = -l / 2 + step * (i + 0.5)
        k.rod((w / 2 + 0.6, y, z0), (w / 2 + 0.6, y, z1), 1.5 if wall == "plank" else 2.6, None, tuple(c * (0.82 if wall == "plank" else 1.06) for c in col), 0.4, 5, 0.6)
    for i in range(int(w / step)):
        x = -w / 2 + step * (i + 0.5)
        k.rod((x, -l / 2 - 0.6, z0), (x, -l / 2 - 0.6, z1), 1.5 if wall == "plank" else 2.6, None, tuple(c * (0.82 if wall == "plank" else 1.06) for c in col), 0.4, 5, 0.6)
    h = z1 - z0
    k.box(-w * 0.16, w * 0.16, -l / 2 - 2.6, -l / 2 - 1, z0, z0 + h * 0.78, ck.DARK, None, 0.1)
    for y in (-l * 0.22, l * 0.22):
        k.box(w / 2 + 1, w / 2 + 3, y - 10, y + 10, z0 + h * 0.36, z0 + h * 0.76, ck.DARK, None, 0.1)


def hut(k, x, y, w, l, scale=0.6, turn=0.0, stilts=0.0, wall=66.0, rise=70.0, col=PLANK, straw=THATCH, kind="bamboo", hip=16.0):
    """A thatched house at (x, y); on `stilts` high posts it has a ladder and a porch."""
    put(k, x, y, turn, scale)
    if stilts > 0:
        for px in (-w / 2 + 6, 0, w / 2 - 6):
            for py in (-l / 2 - 20, -l / 6, l / 6, l / 2 - 6):
                k.rod((px, py, 0), (px, py, stilts + 4), 5, 4.5, k.shade(POST, 0.06), None, 7, 0.7)
        k.box(-w / 2 - 6, w / 2 + 6, -l / 2 - 34, l / 2 + 4, stilts, stilts + 8, PLANK, None, 0.8)
        for s in (-1, 1):
            k.rod((s * 11, -l / 2 - 36, stilts + 6), (s * 11, -l / 2 - 72, 0), 2.6, 2.6, BAMBOO_DRY, None, 6)
        for i in range(5):
            t = (i + 0.6) / 5.4
            k.rod((-12, -l / 2 - 36 - 36 * t, (stilts + 6) * (1 - t)), (12, -l / 2 - 36 - 36 * t, (stilts + 6) * (1 - t)), 2, 2, BAMBOO_DRY, None, 5)
        for s in (-1, 1):
            k.rod((s * w * 0.5, -l / 2 - 31, stilts), (s * w * 0.5, -l / 2 - 31, stilts + wall), 3, 3, POST, None, 6)
        k.rod((-w * 0.5, -l / 2 - 31, stilts + 28), (w * 0.5 * 0.2, -l / 2 - 31, stilts + 28), 2, 2, BAMBOO_DRY, None, 6)
    boards(k, w, l, stilts + 6, stilts + wall, col, kind)
    thatch_roof(k, w, l + (30 if stilts else 0), stilts + wall - 4, rise, col=straw, hip=hip)
    done(k)


def plume(k, at, long, wide, turn, col, ink, drop=0.55):
    """A spray of bamboo: one feather with a toothed edge that hangs outwards."""
    d = Vector((math.cos(turn), math.sin(turn), 0))
    s = Vector((-d.y, d.x, 0))
    n = 9
    pts = []
    for i in range(n + 1):
        t = i / n
        w = wide * (0.35 + 0.65 * math.sin(math.pi * min(1.0, 0.15 + 0.85 * t))) * (1.0 if i % 2 else 0.62) * (0.0 if i == n else 1.0)
        c = at + d * long * (t - 0.18 * t * t) + UPWARD * long * (0.16 * math.sin(t * 2.4) - drop * t * t)
        back = -d * long * 0.0 if i % 2 else d * long * 0.05
        pts += [c + s * w + back - UPWARD * w * 0.35, c + UPWARD * wide * 0.10, c - s * w + back - UPWARD * w * 0.35]
    faces = [[i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3] for i in range(n) for j in range(2)]
    k.mesh(pts, faces + [f[::-1] for f in faces], k.shade(col, 0.06), ink, 0.5)


def bamboo(k, at, h, n=9, col=BAMBOO, spread=1.0):
    """A clump of bamboo: tall jointed pale canes that bow outwards, feathers of leaves along their upper half."""
    n = max(5, int(n * 0.72))
    for i in range(n):
        a = i * 2.4 + k.rng.uniform(-0.3, 0.3)
        r = h * 0.035 * math.sqrt(i) + 2
        d = Vector((math.cos(a), math.sin(a), 0))
        foot = at + d * r - UPWARD * 3
        tall = h * k.rng.uniform(0.80, 1.08)
        bow = tall * k.rng.uniform(0.10, 0.26) * spread
        pts = [foot + d * bow * (j / 8) ** 2.2 + UPWARD * tall * (j / 8) * (1 - 0.10 * (j / 8) ** 3) for j in range(9)]
        c = k.shade(ck.rgb("b4bf62") if i % 3 else ck.rgb("d0bd78"), 0.06)
        cane = k.ink()
        for j, (p, q) in enumerate(zip(pts, pts[1:])):
            k.rod(p, q, h * 0.024 * (1 - 0.07 * j), h * 0.021 * (1 - 0.07 * j), tuple(v * (0.86 if j % 2 else 1.04) for v in c), cane, 7, 0.4)
        ink = k.ink()
        for m, j in enumerate((5, 6, 7, 8)):
            for side in (-1, 1) if j < 8 else (0,):
                t = a + side * 1.25 + (m % 2) * 0.5 + k.rng.uniform(-0.3, 0.3)
                tone = ("8fb04a", "a4c155", "7b9f42")[(i + m) % 3]
                plume(k, pts[j], h * k.rng.uniform(0.22, 0.30), h * 0.062, t, ck.rgb(tone), ink)


def broad(k, at, long, wide, up, turn, col, droop=0.9, ink=None):
    """One great leaf (banana, taro, palm): a folded blade that rises and hangs over."""
    d = Vector((math.cos(turn), math.sin(turn), 0))
    s = Vector((-d.y, d.x, 0))
    n = 7
    pts = []
    for i in range(n + 1):
        t = i / n
        w = wide * math.sin(math.pi * min(1, 0.08 + t * 0.92)) ** 0.7
        c = at + d * long * t + UPWARD * (up * math.sin(t * 2.1) - droop * long * max(0.0, t - 0.45) ** 2 * 1.4)
        pts += [c + s * w * 0.5 - UPWARD * w * 0.16, c + UPWARD * 1.2, c - s * w * 0.5 - UPWARD * w * 0.16]
    faces = [[i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3] for i in range(n) for j in range(2)]
    k.mesh(pts, faces + [f[::-1] for f in faces], k.shade(col, 0.07), ink, 0.7)


def banana(k, at, h, leaves=8, col=LEAF, fruit=True):
    top = at + UPWARD * h * 0.46
    k.rod(at - UPWARD * 3, top, h * 0.06, h * 0.045, ck.rgb("9a8d52"), None, 9, 0.8)
    start = k.rng.uniform(0, 6)
    for i in range(leaves):
        broad(k, top, h * k.rng.uniform(0.5, 0.68), h * 0.17, h * k.rng.uniform(0.24, 0.42), start + math.tau * i / leaves, col if i % 3 else YOUNG)
    if fruit:
        p = top + Vector((h * 0.1, -h * 0.1, -h * 0.04))
        k.rod(top, p, 1.6, 1.4, col, None, 5)
        dress.leaves(k, p - UPWARD * h * 0.07, h * 0.06, ck.rgb("c9b13e"), 5, 1.3)


def royal(k, at, h, fronds=14, col=LEAF, bark=ck.rgb("b9ad97"), lean=0.0):
    """A tall palm: a smooth pale trunk, a green neck and long feathered fronds."""
    d = Vector((lean, -lean * 0.4, 1))
    pts = [at + Vector((d.x, d.y, 0)) * h * 0.7 * (i / 7) ** 1.6 + UPWARD * h * 0.72 * i / 7 for i in range(8)]
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        swell = 1 + 0.25 * math.sin(math.pi * i / 7)
        k.rod(a, b, h * 0.030 * swell, h * 0.029 * swell, k.shade(bark, 0.04), None if i == 0 else 0.6, 9, 0.7)
    top = pts[-1] + UPWARD * h * 0.09
    k.rod(pts[-1], top, h * 0.026, h * 0.016, ck.rgb("84a04c"), None, 8, 0.5)
    for j in range(fronds):
        broad(k, top, h * k.rng.uniform(0.26, 0.36), h * 0.075, h * (0.20 if j % 2 else 0.08), math.tau * j / fronds + k.rng.uniform(-0.15, 0.15), k.shade(col, 0.1), 2.2)


def giant(k, at, h, col=DEEP_LEAF, vines=4):
    """A tree of the high forest: a pale trunk on roots like walls, a wide crown in layers, creepers hanging from it."""
    bark = ck.rgb("9b8468")
    for i in range(4):
        a = math.tau * i / 4 + 0.5
        k.rod(at + Vector((math.cos(a), math.sin(a), 0)) * h * 0.10 - UPWARD * 3, at + UPWARD * h * 0.2, h * 0.026, h * 0.02, bark, None, 6, 0.8)
    fork = at + UPWARD * h * 0.58 + Vector((k.rng.uniform(-3, 3), k.rng.uniform(-3, 3), 0))
    k.rod(at - UPWARD * 3, fork, h * 0.045, h * 0.032, bark, None, 9, 0.9)
    for i in range(5):
        a = math.tau * i / 5 + k.rng.uniform(0, 1)
        tip = fork + Vector((math.cos(a) * h * 0.24, math.sin(a) * h * 0.24, h * k.rng.uniform(0.06, 0.17)))
        k.rod(fork, tip, h * 0.02, h * 0.012, bark, None, 6, 0.8)
        dress.leaves(k, tip, h * 0.17, k.shade(col, 0.10), 8, 0.62)
        if i < vines:
            k.rod(tip - UPWARD * h * 0.05, tip - UPWARD * h * k.rng.uniform(0.24, 0.42), 1.3, 0.9, ck.rgb("6b7d3f"), 0.5, 5)
    dress.leaves(k, fork + UPWARD * h * 0.24, h * 0.22, tuple(c * 1.08 for c in col), 10, 0.62)


def karst(columns, green=DEEP_LEAF):
    """Towers of pale limestone with trees on their heads. `columns` are (x, y, wide, high)."""
    def build(k):
        for x, y, wide, high in sorted(columns, key=lambda c: c[1]):
            at = spot(x, y)
            first = len(k.verts)
            for i, (z, r) in enumerate(((0.0, 1.0), (0.24, 0.92), (0.46, 0.84), (0.66, 0.70))):
                off = Vector((k.rng.uniform(-1, 1), k.rng.uniform(-1, 1), 0)) * wide * 0.08
                k.rock(at + off + UPWARD * high * z, (wide * r, wide * 0.92 * r, high * 0.62), k.shade(LIME, 0.05), 0.95, 14)
            top = at + UPWARD * (max(v.z for v in k.verts[first:]) - wide * 0.12)
            high = top.z
            dress.leaves(k, top, wide * 0.42, k.shade(green, 0.08), 9, 0.7)
            for _ in range(3):
                a = k.rng.uniform(-1.8, 0.4)
                dress.leaves(k, at + Vector((math.cos(a) * wide * 0.42, math.sin(a) * wide * 0.40, high * k.rng.uniform(0.25, 0.66))), wide * 0.15, k.shade(green, 0.12), 4, 0.8)
            for _ in range(3):
                a = k.rng.uniform(-2.2, 0.8)
                dress.leaves(k, at + Vector((math.cos(a), math.sin(a), 0)) * wide * 0.52, wide * 0.17, k.shade(LEAF, 0.12), 4, 0.7)
    return build


def ox(k, at, turn, col, horns=ck.rgb("d8cbb0"), hump=False, s=1.0):
    """A water buffalo or a humped ox."""
    d = Vector((math.cos(math.radians(turn)), math.sin(math.radians(turn)), 0))
    c = d.cross(UPWARD)
    for e in (-1, 1):
        for q in (-1, 1):
            f = at + (d * 12 * e + c * 6 * q) * s
            k.rod((f.x, f.y, at.z), (f.x, f.y, at.z + 14 * s), 2.7 * s, 2.3 * s, tuple(v * 0.8 for v in col), None, 6)
    body = at + UPWARD * 21 * s
    k.stone(body, (40 * s, 21 * s, 21 * s), turn, col, jitter=0.05, round_=1.0, tex=0.5)
    if hump:
        k.stone(body + d * 10 * s + UPWARD * 10 * s, (13 * s, 11 * s, 11 * s), turn, col, jitter=0.05, round_=1.0, tex=0.5)
    head = body + d * 25 * s + UPWARD * 2 * s
    k.rod(body + d * 14 * s, head, 7.5 * s, 5.5 * s, col, None, 8)
    k.stone(head + d * 5 * s - UPWARD * 3 * s, (16 * s, 9 * s, 10 * s), turn, tuple(v * 0.9 for v in col), jitter=0.05, round_=1.0, tex=0.4)
    for q in (-1, 1):
        a = head + (c * 4 * q + UPWARD * 5) * s
        b = a + (c * 11 * q - d * 5 + UPWARD * 3) * s
        k.rod(a, b, 1.9 * s, 1.5 * s, horns, None, 6, 0.3)
        k.rod(b, b + (c * 1 * q - d * 7 + UPWARD * 6) * s, 1.5 * s, 0.5 * s, horns, None, 6, 0.3)


def paddy(k, state, size=0.46):
    """A flooded field between low banks: `state` "seed" (mirror and seedlings), "green", or "ripe"."""
    s = wp.patch(k, ck.rgb("8f7a4c"), size)
    k.prism([(-s * 0.93, -s * 0.93), (s * 0.93, -s * 0.93), (s * 0.93, s * 0.93), (-s * 0.93, s * 0.93)], 0.4, 1.9, WATER if state != "ripe" else ck.rgb("b99a58"), None, 0.25, top=WATER if state != "ripe" else ck.rgb("b99a58"))
    # Banks across it, never quite straight.
    cuts = [(-0.30, 0.05), (0.36, -0.06)]
    for x, bend in cuts:
        pts = [Vector((s * (x + bend * math.sin(t * 3.0)), -s * 0.96 + s * 1.92 * t, 2)) for t in (i / 8 for i in range(9))]
        for a, b in zip(pts, pts[1:]):
            k.rod(a, b, 6.5, 6.5, k.shade(ck.rgb("8c9148"), 0.08), 0.5, 7, 0.9)
    a, b = Vector((-s * 0.95, s * 0.1, 2)), Vector((s * 0.95, -s * 0.06, 2))
    k.rod(a, b, 6, 6, ck.rgb("93984d"), 0.5, 7, 0.9)
    if state == "seed":
        for r in range(11):
            x = -s * 0.86 + s * 1.72 * r / 10
            for i in range(13):
                y = -s * 0.86 + s * 1.72 * i / 12
                if any(abs(x - s * c) < 8 for c, _ in cuts) or abs(y) < 9:
                    continue
                p = Vector((x + k.rng.uniform(-2, 2), y + k.rng.uniform(-2, 2), 2))
                for j in range(3):
                    an = math.tau * j / 3 + k.rng.uniform(-0.4, 0.4)
                    k.rod(p, p + Vector((math.cos(an) * 4, math.sin(an) * 4, 9)), 1.7, 0.8, k.shade(ck.rgb("b4d565"), 0.08), wp.GRASS, 4, 0.2)
        return
    # Standing rice: soft rows with the water shining between them.
    col, tall = (ck.rgb("8fba49"), 12) if state == "green" else (ck.rgb("e0c05a"), 17)
    rows = 14
    for r in range(rows):
        x = -s * 0.88 + s * 1.76 * r / (rows - 1)
        if any(abs(x - s * c) < 9 for c, _ in cuts):
            continue
        w = s * 1.76 / rows * (0.30 if state == "green" else 0.42)
        ink = wp.GRASS + 0.0006 * (r % 2)
        for y0, y1 in ((-0.90, -0.10), (0.10, 0.90)):
            pts, faces, n = [], [], 13
            for i in range(n + 1):
                y = s * (y0 + (y1 - y0) * i / n)
                z = tall + k.rng.uniform(-2, 2)
                pts += [(x - w, y, 2), (x - w * 0.6, y, z), (x + w * 0.6, y, z), (x + w, y, 2)]
            for i in range(n):
                faces += [[i * 4 + j, i * 4 + j + 1, i * 4 + j + 5, i * 4 + j + 4] for j in range(3)]
            faces += [[0, 3, 2, 1], [n * 4, n * 4 + 1, n * 4 + 2, n * 4 + 3]]
            k.mesh(pts, faces, k.shade(col, 0.07), ink, 0.6)
            for i in range(9):
                p = Vector((x + k.rng.uniform(-w, w), s * (y0 + (y1 - y0) * (i + 0.5) / 9), tall - 2))
                q = p + Vector((k.rng.uniform(-4, 4), k.rng.uniform(-4, 4), 9))
                side = Vector((ck.S45, ck.S45, 0)) * 1.6
                k.mesh([p - side, p + side, q], [[0, 1, 2], [2, 1, 0]], tuple(c * k.rng.uniform(1.0, 1.2) for c in col), ink, 0.2)


def palisade(k, points, h=52.0, col=BAMBOO_DRY, step=7.5):
    """A fence of sharpened canes, tied with two rails, through `points` (map px)."""
    line = [spot(x, y) for x, y in points]
    for a, b in zip(line, line[1:]):
        n = max(2, int((b - a).length / step))
        for i in range(n + 1):
            p = a.lerp(b, i / n) + Vector((k.rng.uniform(-1, 1), k.rng.uniform(-1, 1), 0))
            t = h * k.rng.uniform(0.88, 1.08)
            k.rod(p, p + UPWARD * t * 0.88, 3.4, 3.2, k.shade(col, 0.09), 0.7, 6, 0.6)
            k.rod(p + UPWARD * t * 0.88, p + UPWARD * t, 3.2, 0.4, tuple(c * 1.1 for c in col), 0.7, 6, 0.4)
        for z in (0.34, 0.68):
            k.rod(a + UPWARD * h * z, b + UPWARD * h * z, 2.4, 2.4, POST, 0.6, 6, 0.5)


def lookout(k, x, y, h=150.0, w=34.0, straw=THATCH):
    """A bamboo lookout with a thatched cap."""
    c = spot(x, y)
    legs = [c + Vector((sx * w / 2, sy * w / 2, 0)) for sx in (-1, 1) for sy in (-1, 1)]
    for p in legs:
        k.rod(p, c + (p - c) * 0.82 + UPWARD * h * 0.86, 3.8, 3.2, k.shade(BAMBOO_DRY, 0.05), None, 7)
    for z in (0.22, 0.44):
        for i, j in ((0, 1), (1, 3), (3, 2), (2, 0)):
            k.rod(c + (legs[i] - c) * (1 - 0.18 * z) + UPWARD * h * z, c + (legs[j] - c) * (1 - 0.18 * z) + UPWARD * h * (z + 0.2), 2, 2, BAMBOO_DRY, None, 5)
    f = h * 0.66
    k.box(c.x - w * 0.62, c.x + w * 0.62, c.y - w * 0.62, c.y + w * 0.62, f, f + 5, PLANK, None, 0.7)
    for i in range(14):
        t = i / 14 * 4
        side, u = int(t), t % 1 * 2 - 1
        px, py = [(u, -1), (1, u), (-u, 1), (-1, -u)][side]
        k.rod((c.x + px * w * 0.6, c.y + py * w * 0.6, f), (c.x + px * w * 0.6, c.y + py * w * 0.6, f + 22), 2.2, 2.2, BAMBOO_DRY, 0.5, 5)
    k.lathe(c + UPWARD * h * 0.84, [(w * 0.98, 0, None), (w * 0.9, 5, straw), (w * 0.45, 24, straw), (1.5, 44, tuple(v * 0.85 for v in straw))], straw, sides=12, tex=0.95)
