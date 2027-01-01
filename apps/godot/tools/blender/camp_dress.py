"""What stands and grows on the camp's ground (camp_valley.py): water, bridges, trees, plants, walls and gear that stay whatever the
buildings' levels. Points are painting px at a level's height; land.at() puts them on the real surface.

People are drawn over this picture, so nothing tall may stand just below (in front of) a place where they walk.
"""

import math
import random

import bpy
from mathutils import Matrix, Vector, noise
import numpy as np

import camp_kit as ck
import camp_terrain as old
import camp_valley as cv
from camp_terrain import FARM, HQ, LOW, MID, ROAD, SHELF, YARD

WATER_INK, FALL_INK = 0.031, 0.034  # how the renderer finds the water again, for the game's moving water
CEDAR, OLIVE, BARK, PEAR = ck.rgb("66794f"), ck.rgb("8b9668"), ck.rgb("6d5440"), ck.rgb("7d9257")
RED, ROSE, THATCH, ROPE = ck.rgb("c2452f"), ck.rgb("cf7d86"), ck.rgb("cda75c"), ck.rgb("a98d5a")
UPWARD = Vector((0, 0, 1))


def clumps(k, at, r, h, col, n=26, ragged=0.2):
    """A flat, ragged pad of leaves: dark under, paler on top."""
    ink, phase = k.ink(), k.rng.uniform(0, 6)
    rim, inner = [], []
    for i in range(n):
        a = math.tau * i / n
        w = 1 + 0.16 * math.sin(a * 3 + phase) + 0.1 * math.sin(a * 5 - phase) + k.rng.uniform(-ragged, ragged) * 0.6
        d = Vector((math.cos(a), math.sin(a), 0))
        rim.append(at + d * r * w + Vector((0, 0, -h * k.rng.uniform(0.1, 0.5))))
        inner.append(at + d * r * w * 0.6 + Vector((0, 0, h * k.rng.uniform(0.35, 0.6))))
    pts = [at + Vector((0, 0, h * 0.75)), at - Vector((0, 0, h * 0.35))] + inner + rim
    for i in range(n):
        j = (i + 1) % n
        f = k.rng.uniform(0.92, 1.08)
        k.mesh(pts, [[0, 2 + i, 2 + j]], tuple(c * 1.14 * f for c in col), ink, 0.9)
        k.mesh(pts, [[2 + i, 2 + n + i, 2 + n + j, 2 + j]], tuple(c * f for c in col), ink, 0.9)
        k.mesh(pts, [[1, 2 + n + j, 2 + n + i]], tuple(c * 0.55 for c in col), ink, 0.5)


def cedar(k, at, h):
    """An Atlas cedar: a straight trunk with level shelves of branches and a flattened top."""
    lean = Vector((k.rng.uniform(-0.05, 0.05), k.rng.uniform(-0.05, 0.05), 1))
    k.rod(at - UPWARD * 6, at + lean * h * 0.94, h * 0.034, h * 0.012, BARK, None, 9, 0.8)
    tiers = max(6, int(h / 23))
    tint = k.rng.uniform(0.92, 1.2)
    turn = k.rng.uniform(0, 6)
    for i in range(tiers):
        t = i / (tiers - 1)
        z = h * (0.2 + 0.78 * t)
        wide = h * (0.27 * (1 - t) ** 0.62 + 0.07) * k.rng.uniform(0.86, 1.14)
        turn += 2.1
        for m in range(3 if t < 0.8 else 1):
            a = turn + math.tau * m / 3
            off = Vector((math.cos(a), math.sin(a), 0)) * wide * (0.48 if t < 0.8 else 0)
            clumps(k, at + lean * z + off + Vector((0, 0, k.rng.uniform(-4, 4))), wide * (0.72 if t < 0.8 else 1.0), h * 0.055, tuple(c * tint * (0.84 + 0.28 * t) for c in CEDAR), 20)


def leaves(k, at, r, col, balls=9, flat=0.75):
    """A round crown of leaf balls."""
    from camp_kit import _ball
    ink = k.ink()
    for m in range(balls):
        t, e = k.rng.uniform(0, math.tau), k.rng.uniform(-0.25, 1.0)
        p = at + Vector((math.cos(t) * r * 0.66 * (1 - abs(e) * 0.4), math.sin(t) * r * 0.66 * (1 - abs(e) * 0.4), r * flat * 0.6 * e))
        s = r * k.rng.uniform(0.42, 0.6)
        if m % 3 == 0:
            ink = k.ink()
        pts = [p + Vector((v[0], v[1], v[2] * flat)) * s * (1 + 0.26 * noise.noise(Vector(v) * 4.2 + p)) for v in _ball()[0]]
        k.mesh(pts, _ball()[1], tuple(c * (0.84 + 0.24 * (e + 0.25)) for c in k.shade(col, 0.05)), ink, 0.95)


def olive(k, at, h, col=OLIVE):
    """An old olive tree: a thick, twisted, forked trunk and a wide silvery crown."""
    p, r = at - UPWARD * 4, h * 0.075
    d = Vector((k.rng.uniform(-0.3, 0.3), k.rng.uniform(-0.3, 0.3), 1))
    fork = p + d * h * 0.36
    mid = p.lerp(fork, 0.5) + Vector((k.rng.uniform(-3, 3), k.rng.uniform(-3, 3), 0))
    k.rod(p, mid, r * 1.35, r * 0.95, BARK, None, 8, 0.9)
    k.rod(mid, fork, r * 0.95, r * 0.8, BARK, None, 8, 0.9)
    for i in range(3):
        a = math.tau * i / 3 + k.rng.uniform(0, 1.5)
        tip = fork + Vector((math.cos(a) * h * 0.24, math.sin(a) * h * 0.24, h * k.rng.uniform(0.22, 0.36)))
        k.rod(fork, tip, r * 0.6, r * 0.35, BARK, None, 7, 0.9)
        leaves(k, tip + UPWARD * h * 0.05, h * 0.27, col, 8)
    leaves(k, fork + UPWARD * h * 0.4, h * 0.26, col, 8)


def bush(k, at, r, col, flowers=None):
    leaves(k, at + UPWARD * r * 0.4, r, col, 9, 0.8)
    if flowers is not None:
        for _ in range(int(r * 0.9)):
            a, e = k.rng.uniform(0, math.tau), k.rng.uniform(0.1, 1.0)
            p = at + Vector((math.cos(a) * r * (1.05 - e * 0.5), math.sin(a) * r * (1.05 - e * 0.5), r * (0.35 + 0.75 * e)))
            k.stone(p, (5, 5, 4.5), 0, flowers, jitter=0.1, round_=1.1, tex=0.1)


def pear(k, at, h):
    """A prickly pear: flat pads growing out of one another, some with fruit."""
    def pad(foot, up, size, depth):
        side = up.cross(Vector((math.cos(k.rng.uniform(0, 6)), math.sin(k.rng.uniform(0, 6)), 0.1))).normalized()
        thick = up.cross(side).normalized()
        c = foot + up * size * 0.55
        ring = [c + (up * math.cos(t) * size * 0.58 + side * math.sin(t) * size * 0.42) for t in (math.tau * i / 14 for i in range(14))]
        pts = [p + thick * size * 0.07 for p in ring] + [p - thick * size * 0.07 for p in ring]
        k.mesh(pts, [list(range(14)), list(range(27, 13, -1))] + [[i, 14 + i, 14 + (i + 1) % 14, (i + 1) % 14] for i in range(14)], k.shade(PEAR, 0.1), None, 0.7)
        if depth > 0:
            for _ in range(k.rng.choice((1, 2, 2))):
                t = k.rng.uniform(-0.9, 0.9)
                pad(c + (up * math.cos(t) * size * 0.5 + side * math.sin(t) * size * 0.36), (up + side * t * 0.8 + Vector((k.rng.uniform(-.3, .3), k.rng.uniform(-.3, .3), 0.2))).normalized(), size * 0.84, depth - 1)
        elif k.rng.random() < 0.7:
            for t in (-0.4, 0.1, 0.5):
                k.stone(c + (up * math.cos(t) * size * 0.6 + side * math.sin(t) * size * 0.42), (4.4, 4.4, 6), 0, ck.rgb("c25a55"), jitter=0.05, round_=1.1, tex=0.1)
    for _ in range(4):
        a = k.rng.uniform(0, 6)
        pad(at + Vector((math.cos(a) * h * 0.14, math.sin(a) * h * 0.14, -2)), Vector((math.cos(a) * 0.35, math.sin(a) * 0.35, 1)).normalized(), h * 0.36, 2)


def surface(name, points, quads, colours, ink, mat):
    """A smooth mesh coloured by its points (the kit colours whole faces, which shows as blocks on water)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in points], [], [tuple(int(i) for i in q) for q in quads])
    me.attributes.new("col", "FLOAT_COLOR", "POINT").data.foreach_set("color", np.hstack([colours, np.ones((len(colours), 1))]).astype(np.float32).ravel())
    for key, v in (("ink", ink), ("tex", 0.0)):
        me.attributes.new(key, "FLOAT", "FACE").data.foreach_set("value", np.full(len(quads), v, np.float32))
    me.polygons.foreach_set("use_smooth", np.ones(len(quads), bool))
    me.update()
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


WIDE = 13  # how far from the bank the water is at its deepest colour
SURF = False  # whether waves break on it (the sea)
FALLS = [
    # From the lip of one reach to the pool of the next, and how wide.
    ((1016, 566, 238), (1006, 846, YARD), 30), ((1082, 1170, YARD), (1086, 1306, ROAD), 28), ((984, 1462, ROAD), (962, 1708, FARM), 32), ((978, 2446, FARM), (984, 2890, -760), 34)]


def water(land, mat):
    """The stream's surface: a flat sheet that runs in under the banks, so the ground itself draws the waterline. Dark in the middle,
    pale at the banks, with long ripples, and white where a fall lands."""
    near, wz = land.water, land.water_z
    cells = near < 16
    own = np.full(land.shape, -1, np.int64)
    ii, jj = np.where(cells)
    own[ii, jj] = np.arange(len(ii))
    r, b = land.uu[ii, jj] - 768.0, land.bb[ii, jj]
    z = wz[ii, jj]
    pts = np.stack([(r - b) * ck.S45, (r + b) * ck.S45, z], 1)
    d = near[ii, jj] + land.small[ii, jj] * 3
    foam = cv.smooth(-6.5, -2.0, d) * 0.55
    ripple = cv.smooth(0.24, 0.34, land.small[ii, jj] * np.sin(b * 0.16 + land.mid[ii, jj] * 9))
    if SURF:
        # The open sea: longer, calmer strokes than a stream's.
        ripple = cv.smooth(0.30, 0.42, land.mid[ii, jj] * np.sin(b * 0.052 + land.big[ii, jj] * 7)) * 0.7
    foam = np.maximum(foam, ripple * 0.32)
    for _, foot, width in FALLS:
        c = cv.ub(foot)
        away = np.hypot(land.uu[ii, jj] - c[0], (land.bb[ii, jj] - c[1]) * 0.8) + land.small[ii, jj] * 16 + land.mid[ii, jj] * 8
        here = np.abs(z - foot[2]) < 40
        foam = np.maximum(foam, np.where(here, np.maximum(1 - cv.smooth(width * 0.5, width * 0.72, away), 0.6 * cv.smooth(0.55, 0.9, np.sin(away * 0.3)) * (1 - cv.smooth(width, width * 1.9, away))), 0))
    t = cv.smooth(0, WIDE, -d)[:, None]
    if SURF:
        # Waves run in along the shore: thin white lines that come closer together near the sand.
        run = np.sqrt(np.maximum(-d, 0)) * 0.62 + land.big[ii, jj] * 2.6 + land.mid[ii, jj] * 0.9
        line = cv.smooth(0.90, 0.985, np.sin(run * 2.1)) * (1 - cv.smooth(150, 420, -d)) * cv.smooth(-0.35, 0.1, land.mid[ii, jj] + land.small[ii, jj] * 0.4)
        foam = np.maximum(np.maximum(foam, line * 0.8), 1 - cv.smooth(4, 13, -d + land.small[ii, jj] * 4))
    col = np.array(cv.WATER) * (1 - t) + np.array(cv.WATER_DEEP) * t
    col = col * (1 - foam[:, None]) + np.array(cv.FOAM) * foam[:, None]
    q = np.stack([own[:-1, :-1], own[:-1, 1:], own[1:, 1:], own[1:, :-1]], -1).reshape(-1, 4)
    q = q[(q >= 0).all(1)]
    # A sheet belongs to one reach: no quad may climb from one level's water to the next.
    q = q[np.ptp(z[q], axis=1) < 6]
    return surface("water", pts, q, col, WATER_INK, mat)


def fall(land, top, bottom, width, mat):
    """Water coming down the rock from one reach of the stream to the next: it follows the ledges, never runs up, and spreads."""
    a, c = cv.ub(top), cv.ub(bottom)
    n, strips = 90, 22
    d = (c - a) / np.linalg.norm(c - a)
    side = np.array((-d[1], d[0])) * (1 if d[1] < 0 else -1)
    rng = np.random.default_rng(int(top[0]))
    threads = rng.uniform(0, 1, strips + 1)
    threads = threads * 0.6 + np.roll(threads, 1) * 0.4
    pts, col, low = [], [], top[2] - 6
    for i in range(n + 1):
        p = a + (c - a) * (i / n)
        ground = max(land.value(land.z, *(p + side * s)) for s in (-width * 0.3, 0, width * 0.3))
        low = max(min(low, ground + 7), bottom[2] - 9)
        spread = width * (0.82 + 0.46 * (i / n))
        for s in range(strips + 1):
            e = s / strips
            ragged = 1 + 0.07 * math.sin(i * 0.33 + (4 if s > strips / 2 else 0)) + 0.04 * math.sin(i * 0.81)
            q = p + side * (e - 0.5) * spread * ragged
            pts.append(cv.world(q[0], q[1], low + 3.5 * math.sin(math.pi * e)))
            thread = threads[s] + 0.16 * math.sin(i * 0.13 + s * 1.3)
            pale = 0.42 + 0.5 * float(cv.smooth(0.3, 0.75, thread)) + 0.35 * max(0, 1 - i / 7) + 0.4 * max(0, (i / n - 0.86) / 0.14)
            pale = min(1.0, pale)
            col.append([w * (1 - pale) + f * pale for w, f in zip(cv.WATER, cv.FOAM)])
    w = strips + 1
    quads = [[i * w + s + 1, i * w + s, (i + 1) * w + s, (i + 1) * w + s + 1] for i in range(n) for s in range(strips)]
    return surface("fall", pts, quads, np.array(col), FALL_INK, mat)


def bridge(k, a, b, width=44.0, arch=10.0, rail=26.0, rope=False):
    """A plank bridge from a to b on two beams, with a rail of posts (or ropes)."""
    run = b - a
    n = max(5, int(run.length / 9))
    side = run.normalized().cross(UPWARD).normalized() * width / 2

    def deck(t):
        return a.lerp(b, t) + Vector((0, 0, (arch if not rope else -arch) * 4 * t * (1 - t) + 3))
    for s in (-0.62, 0.62):
        for i in range(8):
            k.rod(deck(i / 8) + side * s - UPWARD * 5, deck((i + 1) / 8) + side * s - UPWARD * 5, 3.4, 3.4, ck.WOOD, None, 7)
    for i in range(n):
        p, q = deck(i / n), deck((i + 0.88) / n)
        w = side * k.rng.uniform(0.95, 1.07)
        low = UPWARD * 3
        k.mesh([p - w, q - w, q + w, p + w, p - w - low, q - w - low, q + w - low, p + w - low], [[3, 2, 1, 0], [0, 1, 5, 4], [7, 6, 2, 3], [4, 7, 3, 0], [1, 2, 6, 5]], k.shade(ck.rgb("94714f"), 0.13), None, 0.8)
    posts = 6 if not rope else 7
    for s in (-1, 1):
        for i in range(posts + 1):
            p = deck(i / posts) + side * s
            k.rod(p - UPWARD * 4, p + UPWARD * rail, 2.3, 2.0, ck.WOOD, None, 7)
            if i < posts:
                q = deck((i + 1) / posts) + side * s
                for h in (0.94, 0.5):
                    k.rod(p + UPWARD * rail * h, q + UPWARD * rail * h, 1.0 if rope else 1.7, None, ROPE if rope else ck.WOOD, None, 6)


def lantern(k, at, h=58.0):
    k.rod(at - UPWARD * 3, at + UPWARD * h, 2.2, 1.8, ck.WOOD, None, 7)
    k.rod(at + UPWARD * (h - 3), at + UPWARD * (h - 3) + Vector((9, -9, 0)), 1.4, 1.2, ck.WOOD, None, 6)
    p = at + UPWARD * (h - 18) + Vector((9, -9, 0))
    k.lathe(p, [(3.6, 0, None), (4.2, 2, ck.IRON), (4.0, 9, ck.rgb("f0c878")), (4.4, 10, ck.IRON), (0.5, 14, ck.IRON)], ck.IRON, sides=10, tex=0.1)


def net(k, corners, col, peak=16.0):
    """A camouflage net on poles, patched with leaves of cloth."""
    top = [Vector(c) for c in corners]
    for p in top:
        k.rod(Vector((p.x, p.y, p.z - 95)), p + UPWARD * 4, 2.4, 2.0, ck.WOOD, None, 7)
    k.canvas(top, sag=12, col=col, n=14, peak=peak, folds=0.5)
    for _ in range(70):
        u, v = k.rng.uniform(0.04, 0.96), k.rng.uniform(0.04, 0.96)
        p = top[0].lerp(top[1], u).lerp(top[3].lerp(top[2], u), v)
        p.z += -12 * 2 * (u * (1 - u) + v * (1 - v)) + peak * (1 - abs(2 * u - 1)) * (1 - abs(2 * v - 1)) + 2.5
        a, s = k.rng.uniform(0, 6), k.rng.uniform(5, 11)
        d, e = Vector((math.cos(a), math.sin(a), 0.1)) * s, Vector((-math.sin(a), math.cos(a), 0)) * s * 0.5
        k.mesh([p - d, p + e, p + d, p - e], [[0, 1, 2, 3]], k.shade(k.rng.choice((ck.rgb("6f7a4a"), ck.rgb("8a7a4c"), ck.rgb("59653f"))), 0.08), None, 0.5)


def cart(k, at, turn):
    keep = k.frame
    k.frame = keep @ Matrix.Translation(at) @ Matrix.Rotation(math.radians(turn), 4, "Z")
    for y in (-19, 19):
        for i in range(16):
            a, b = math.tau * i / 16, math.tau * (i + 1) / 16
            k.rod((math.cos(a) * 17, y, 17 + math.sin(a) * 17), (math.cos(b) * 17, y, 17 + math.sin(b) * 17), 2.2, 2.2, ck.WOOD, None, 6)
        for i in range(4):
            a = math.pi * i / 4
            k.rod((math.cos(a) * 16, y, 17 + math.sin(a) * 16), (-math.cos(a) * 16, y, 17 - math.sin(a) * 16), 1.3, 1.3, ck.WOOD, None, 6)
    k.box(-32, 32, -15, 15, 18, 22, ck.rgb("7d583c"), None, 0.8)
    for x0, x1, y0, y1 in ((-32, 32, -16, -14), (-32, 32, 14, 16), (-33, -31, -16, 16), (31, 33, -16, 16)):
        k.box(x0, x1, y0, y1, 22, 34, k.shade(ck.rgb("8b6547"), 0.08), None, 0.8)
    for y in (-11, 11):
        k.rod((30, y, 19), (74, y, 8), 1.8, 1.5, ck.WOOD, None, 6)
    for x, y, s in ((-16, -3, 24), (6, 4, 26), (-4, 1, 22), (20, -4, 20)):
        k.stone((x, y, 34), (s, s * 0.8, s * 0.7), k.rng.uniform(0, 90), k.shade(ck.SACK, 0.08), jitter=0.08, round_=1.0, tex=0.5)
    k.frame = keep


def stack(k, at, r=30.0, h=46.0):
    k.lathe(at, [(r * 0.86, 0, None), (r, h * 0.25, THATCH), (r * 0.92, h * 0.5, THATCH), (r * 0.6, h * 0.8, ck.rgb("dbb969")), (r * 0.2, h, ck.rgb("dbb969")), (0.1, h * 1.02, THATCH)], THATCH, sides=22, tex=0.9)
    k.rod(at + UPWARD * h * 0.9, at + UPWARD * h * 1.25, 1.6, 1.4, ck.WOOD, None, 6)


def well(k, at):
    for ring in range(3):
        for i in range(11):
            t = math.tau * (i + 0.5 * (ring % 2)) / 11
            k.stone(at + Vector((math.cos(t) * 21, math.sin(t) * 21, 6 + ring * 9)), (13, 11, 9.6), math.degrees(t) + 90, k.shade(ck.STONE, 0.1), jitter=0.12)
    k.lathe(at, [(17, 20, None), (0.1, 20.1, cv.WATER_DEEP)], cv.WATER_DEEP, sides=16, tex=0.0)
    for s in (-1, 1):
        k.rod(at + Vector((s * 17, s * 17, 0)), at + Vector((s * 17, s * 17, 72)), 3, 2.6, ck.WOOD, None, 7)
    k.rod(at + Vector((-19, -19, 68)), at + Vector((19, 19, 68)), 2.6, 2.6, ck.WOOD, None, 7)
    k.rod(at + UPWARD * 68, at + UPWARD * 40, 0.7, 0.7, ROPE, ck.THIN, 5)
    k.lathe(at + UPWARD * 30, [(4, 0, None), (5.4, 10, ck.rgb("7d583c")), (5.4, 11, ck.IRON)], ck.WOOD, sides=10)


def gallery(land, k):
    """The way into the rock under the command post: a timbered gallery, a lamp at its mouth, spoil and a barrow track before it."""
    a, b = land.at(702, 866, YARD), land.at(816, 860, YARD)
    along = (b - a).normalized()
    out = Vector((ck.S45, -ck.S45, 0))
    back = -out * 34
    h = 104.0
    k.mesh([a + back * .2, b + back * .2, b + back * .2 + UPWARD * h, a + back * .2 + UPWARD * h], [[0, 1, 2, 3]], ck.rgb("241a16"), None, 0.1)
    for p, s in ((a, -1), (b, 1)):
        for i in range(7):
            k.stone(p + along * s * k.rng.uniform(16, 26) + UPWARD * (9 + i * 17) + out * k.rng.uniform(-6, 6), (34, 30, 19), k.rng.uniform(20, 70), k.shade(ck.QUOIN, 0.1), jitter=0.16)
        k.rod(p + out * 5, p + out * 5 + UPWARD * (h + 6), 5.4, 5.0, ck.WOOD, None, 8)
        k.rod(p + out * 5 + UPWARD * (h * 0.72), p + out * 5 + UPWARD * h - along * s * 26, 3.4, 3.2, ck.WOOD, None, 7)
    k.rod(a + out * 5 + UPWARD * (h + 4) - along * 18, b + out * 5 + UPWARD * (h + 4) + along * 18, 6, 6, ck.WOOD, None, 8)
    n = 9
    for i in range(n):
        p = a.lerp(b, i / (n - 1)) + UPWARD * (h + 17 + 7 * math.sin(math.pi * i / (n - 1))) + out * 4
        k.stone(p, (25, 32, 22), 45 + k.rng.uniform(-6, 6), k.shade(ck.QUOIN, 0.1), jitter=0.12)
    p = a.lerp(b, 0.5) + out * 16 + UPWARD * (h - 18)
    k.rod(p + UPWARD * 20, p + UPWARD * 8, 0.7, 0.7, ck.IRON, ck.THIN, 5)
    k.lathe(p - UPWARD * 6, [(4, 0, None), (4.8, 2, ck.IRON), (4.6, 12, ck.rgb("f3cf85")), (5, 13, ck.IRON), (0.5, 18, ck.IRON)], ck.IRON, sides=10, tex=0.1)
    for x, y, s in ((640, 872, 30), (612, 884, 22), (868, 884, 26), (842, 880, 18)):
        k.rock(land.at(x, y, YARD) + UPWARD * s * 0.2, (s * 1.5, s * 1.2, s), upright=0.3, col=ck.ROCK_TOP, cuts=8)


def dummy(k, at):
    k.rod(at, at + UPWARD * 66, 2.4, 2.0, ck.WOOD, None, 7)
    k.rod(at + Vector((-15, -15, 48)), at + Vector((15, 15, 48)), 2.0, 2.0, ck.WOOD, None, 7)
    k.lathe(at + UPWARD * 24, [(7, 0, None), (10, 8, THATCH), (9, 22, THATCH), (5, 28, THATCH)], THATCH, sides=14, tex=0.9)
    k.stone(at + UPWARD * 61, (13, 13, 15), 0, ck.SACK, jitter=0.06, round_=1.0, tex=0.5)


def grow(land, k, tufts=2300, pebbles=120, foot=210):
    """What grows by itself: tufts and flowers in the grass, stones at the foot of the rock, bushes on the ledges. The camp's own amounts; a
    smaller piece of land wants fewer."""
    rng = np.random.default_rng(5)
    n, m = land.shape
    open_ = (land.field < 0.4) & (land.flat > 0.9) & (land.water > 10) & (land.bare < 0.12)
    ii, jj = np.where(open_ & (land.green > 0.5))
    for q in rng.choice(len(ii), min(len(ii), tufts), replace=False):
        i, j = ii[q], jj[q]
        p = cv.world(land.u[j], land.b[i], float(land.z[i, j]))
        k.tuft(p, float(rng.uniform(8, 15)) * (1.25 if land.wet[i, j] > 0.3 else 1.0))
        g = k.shade(ck.rgb("76863f") if land.green[i, j] > 0.72 else ck.rgb("97924b"), 0.12)
        for f in range(len(k.cols) - 6, len(k.cols)):
            k.cols[f] = g
    for q in rng.choice(len(ii), min(len(ii), 150), replace=False):
        i, j = ii[q], jj[q]
        p = cv.world(land.u[j], land.b[i], float(land.z[i, j]))
        for _ in range(4):
            s = p + Vector((float(rng.uniform(-16, 16)), float(rng.uniform(-16, 16)), float(rng.uniform(6, 11))))
            k.stone(s, (5.4, 5.4, 3.4), 0, RED if q % 3 else ck.rgb("e8d9a0"), jitter=0.1, round_=1.1, tex=0.05)
            for f in range(len(k.inks) - 54, len(k.inks)):
                k.inks[f] = ck.THIN
    # The foot of the rock: the land rises steeply a little further back.
    step = int(34 / cv.STEP_B)
    rise = np.zeros_like(land.z)
    rise[:-step] = land.z[step:] - land.z[:-step]
    ii, jj = np.where((land.field < 0.4) & (land.flat > 0.9) & (rise > 34) & (land.water > 14) & (land.bare < 0.3))
    for q in rng.choice(len(ii), min(len(ii), foot), replace=False):
        i, j = ii[q], jj[q]
        s = float(rng.choice((10, 14, 20, 30, 44), p=(0.3, 0.3, 0.22, 0.13, 0.05)))
        p = cv.world(land.u[j], land.b[i], float(land.z[i, j]))
        k.rock(p + UPWARD * s * 0.22, (s * 1.5, s * 1.2, s), upright=0.35, col=ck.rgb("c7a076"), cuts=8)
    # Pebbles on bare ground.
    ii, jj = np.where((land.flat > 0.9) & (land.bare > 0.5) & (land.water > 14) & (land.road < 0.2))
    for q in rng.choice(len(ii), min(len(ii), pebbles), replace=False):
        i, j = ii[q], jj[q]
        s = float(rng.uniform(4, 9))
        k.rock(cv.world(land.u[j], land.b[i], float(land.z[i, j]) + s * 0.2), (s * 1.5, s, s), upright=0.3, col=ck.rgb("c4a57f"), cuts=5)
    # Stones along the stream.
    ii, jj = np.where((land.water > 1) & (land.water < 9) & (land.bare < 0.5) & (land.beach < 0.3))
    for q in rng.choice(len(ii), min(len(ii), 150), replace=False):
        i, j = ii[q], jj[q]
        s = float(rng.uniform(7, 17))
        k.rock(cv.world(land.u[j], land.b[i], float(land.z[i, j]) + s * 0.25), (s * 1.4, s * 1.1, s * 0.9), upright=0.3, col=ck.rgb("a99c8a"), cuts=7)
    # Ledges.
    ii, jj = np.where((land.steep < 0.8) & (land.flat < 0.75) & (land.edge < -26) & (land.b[:, None] < 1700))
    for q in rng.choice(len(ii), min(len(ii), 90), replace=False):
        i, j = ii[q], jj[q]
        bush(k, cv.world(land.u[j], land.b[i], float(land.z[i, j])), float(rng.uniform(7, 15)), ck.rgb("7f8a4e"))
    # Cedars on the mountain.
    ii, jj = np.where(land.mountain & (land.steep < 1.0) & (land.z > cv.RIDGE[0][2] + 60) & (land.z < 1000))
    if len(ii):
        for q in rng.choice(len(ii), min(len(ii), 46), replace=False):
            i, j = ii[q], jj[q]
            cedar(k, cv.world(land.u[j], land.b[i], float(land.z[i, j])), float(rng.uniform(80, 140)))


def dress(land, k):
    at = land.at

    def line(points, z):
        return [at(x, y, z) for x, y in points]
    # ---- What crosses the water.
    road = [at(1000, 1362, ROAD), at(1160, 1280, ROAD)]
    bridge(k, road[0] + UPWARD * 2, road[1] + UPWARD * 2, 76, 9, 26)
    bridge(k, at(976, 1003, YARD), at(1072, 968, YARD), 38, 8, 22)
    bridge(k, at(884, 2052, FARM), at(968, 2090, FARM), 40, 8, 22)
    bridge(k, at(952, 440, HQ), at(1108, 566, MID), 36, 9, 26, rope=True)
    # ---- The command post.
    k.dry_wall(line([(440, 508), (520, 498), (600, 502), (690, 512), (780, 512), (860, 490), (928, 456)], HQ), courses=3, height=11)
    k.dry_wall(line([(352, 494), (290, 478), (236, 448), (226, 400), (262, 340), (330, 286), (430, 236), (520, 206)], HQ), courses=3, height=11)
    foot = at(446, 394, HQ)
    for ring, r in ((0, 26), (1, 19)):
        for i in range(9 - ring * 2):
            t = math.tau * i / (9 - ring * 2)
            k.stone(foot + Vector((math.cos(t) * r * 0.7, math.sin(t) * r * 0.7, 7 + ring * 11)), (20, 16, 13), math.degrees(t), k.shade(ck.QUOIN, 0.1), jitter=0.14)
    k.rod(foot, Vector((foot.x, foot.y, HQ + 420)), 5.0, 2.6, ck.rgb("8a6647"), None, 10)
    k.stone(Vector((foot.x, foot.y, HQ + 423)), (9, 9, 9), 0, ck.rgb("d0a85a"), jitter=0.02, round_=1.1, tex=0.1)
    for x, y in ((352, 352), (556, 340), (430, 470)):
        g = at(x, y, HQ)
        k.rod(g, foot + UPWARD * 250, 0.8, 0.8, ck.DARK, ck.THIN, sides=5)
        k.rod(g, g + UPWARD * 12, 2.4, 2.4)
    for x, y in ((364, 490), (424, 500)):
        p = at(x, y, HQ)
        k.obox(p, (24, 24, 62), -10, ck.QUOIN, None, 0.8)
        k.obox(p + UPWARD * 62, (30, 30, 7), -10, ck.STONE, None, 0.8)
    corner = [at(x, y, HQ) + UPWARD * 92 for x, y in ((318, 372), (404, 332), (478, 268), (392, 300))]
    net(k, corner, ck.rgb("8c8a58"))
    old.table(k, at(396, 330, HQ), (60, 30, 27), 20)
    k.crate(at(352, 318, HQ), (32, 26, 24), 12)
    k.crate(at(450, 288, HQ), (30, 24, 22), 60)
    for x, y in ((560, 470), (840, 452), (300, 440)):
        lantern(k, at(x, y, HQ))
    # Paving before the door.
    for _ in range(46):
        u, v = k.rng.uniform(-1, 1), k.rng.uniform(-1, 1)
        x, y = 700 + 150 * u, 424 + 26 * v - 30 * u
        s = k.rng.uniform(14, 24)
        k.stone(at(x, y, HQ) + UPWARD * 0.4, (s, s * 0.8, 3), k.rng.uniform(0, 90), k.shade(ck.QUOIN, 0.08), jitter=0.2, round_=0.6, tex=0.4)
    for x, y, h in ((846, 158, 170), (912, 176, 215), (1000, 236, 190), (1040, 196, 235), (790, 140, 150), (1010, 300, 130), (610, 158, 150), (668, 140, 185), (728, 132, 140)):
        cedar(k, at(x, y, HQ), h)
    for x, y, r in ((330, 402, 15), (985, 300, 22), (560, 200, 22), (262, 404, 16)):
        bush(k, at(x, y, HQ), r, OLIVE)
    # ---- The lookout.
    for x, y, h in ((1172, 392, 200), (1246, 372, 240), (1322, 356, 210), (1404, 350, 190), (1530, 372, 235), (1600, 420, 200), (1200, 440, 150)):
        cedar(k, at(x, y, MID), h)
    k.sandbags(line([(1240, 672), (1310, 698), (1400, 710), (1480, 700)], MID), 3)
    old.logs(k, at(1500, 590, MID), at(1556, 560, MID) - at(1500, 590, MID))
    k.barrel(at(1330, 520, MID))
    lantern(k, at(1130, 545, MID))
    # ---- The yard.
    gallery(land, k)
    old.rack(k, at(585, 1040, YARD), at(650, 1010, YARD) - at(585, 1040, YARD))
    old.rack(k, at(690, 985, YARD), at(740, 965, YARD) - at(690, 985, YARD), 5)
    for x, y in ((478, 1168), (528, 1196), (578, 1226)):
        dummy(k, at(x, y, YARD))
    old.fence(k, [(250, 1072), (330, 1124), (430, 1164), (470, 1190)], YARD, 30)
    k.sandbags(line([(610, 1262), (668, 1276), (740, 1282)], YARD), 2)
    k.sandbags(line([(1176, 1100), (1262, 1058), (1340, 1018)], YARD), 3)
    for x, y in ((806, 1250), (876, 1220)):
        k.crate(at(x, y, YARD), (64, 30, 30), 50)
    old.table(k, at(1000, 1130, YARD), (66, 26, 26), 45)
    k.crate(at(1240, 1040, YARD), (34, 28, 26), 40)
    k.barrel(at(1262, 1018, YARD))
    for x, y in ((640, 950), (900, 1000), (330, 1010)):
        lantern(k, at(x, y, YARD))
    # A trough at the pool, for the mule.
    p = at(930, 890, YARD)
    k.obox(p, (22, 58, 14), -45, k.shade(ck.STONE, 0.05), None, 0.8)
    k.obox(p + UPWARD * 14.2, (15, 50, 0.6), -45, cv.WATER_DEEP, None, 0.0)
    for x, y, r in ((965, 1080, 18), (906, 860, 20), (282, 1000, 20), (1080, 1012, 18)):
        bush(k, at(x, y, YARD), r, ck.rgb("7f8f55"), ROSE if x in (906, 1080) else None)
    # ---- The hall's ground and the road.
    for x, y, h in ((60, 1330, 150), (120, 1290, 130), (590, 1440, 110)):
        olive(k, at(x, y, ROAD), h)
    cart(k, at(534, 1536, ROAD), 15)
    old.logs(k, at(60, 1740, ROAD), at(126, 1772, ROAD) - at(60, 1740, ROAD), 4, 6)
    stack(k, at(36, 1610, ROAD))
    k.crate(at(520, 1580, ROAD), (40, 26, 24), 30)
    k.dry_wall(line([(905, 1484), (800, 1537), (690, 1592), (590, 1646), (510, 1700)], ROAD), courses=3, height=11)
    k.dry_wall(line([(1200, 1332), (1330, 1274), (1450, 1214), (1560, 1168)], ROAD), courses=3, height=11)
    for x, y in ((520, 1672), (900, 1474), (1330, 1210), (240, 1420)):
        lantern(k, at(x, y, ROAD))
    # ---- The farm.
    old.crops(_On(k, land), (1235, 2190), (1430, 2330), (175, -95), 4, 5, FARM)
    old.crops(_On(k, land), (1040, 2330), (1108, 2388), (120, -62), 3, 4, FARM)
    old.fence(_On(k, land), [(1465, 2010), (1540, 1975), (1640, 1920)], FARM)
    old.fence(_On(k, land), [(1465, 2010), (1520, 2045), (1640, 2110)], FARM)
    k.dry_wall(line([(1396, 1850), (1470, 1880), (1540, 1912), (1650, 1950)], FARM), courses=3, height=11)
    k.dry_wall(line([(1010, 2430), (1100, 2424), (1200, 2448), (1330, 2446), (1440, 2484), (1560, 2480)], FARM), courses=3, height=11)
    k.dry_wall(line([(600, 2236), (680, 2300), (750, 2356), (840, 2408), (926, 2430)], FARM), courses=3, height=11)
    well(k, at(560, 2128, FARM))
    stack(k, at(1392, 1920, FARM), 28, 42)
    for x, y, h in ((1130, 1680, 130), (1196, 1658, 120), (1506, 1556, 140), (1590, 1540, 170), (1590, 1760, 130), (772, 1834, 110), (622, 1912, 100), (450, 2100, 110), (742, 1872, 120)):
        olive(k, at(x, y, FARM), h)
    for x, y in ((1500, 1790), (1536, 1776), (1572, 1826)):
        p = at(x, y, FARM)
        k.lathe(p, [(13, 0, None), (15, 9, THATCH), (13, 19, THATCH), (7, 27, THATCH), (0.1, 30, THATCH)], THATCH, sides=18, tex=0.8)
        k.lathe(p + Vector((10.5, -10.5, 6)), [(3, 0, None), (3, 4, ck.DARK), (0.1, 4.1, ck.DARK)], ck.DARK, sides=8, tex=0.0)
    for x, y in ((820, 2060), (1060, 2130), (1400, 2060)):
        lantern(k, at(x, y, FARM))
    for x, y, r in ((800, 1880, 26), (806, 1836, 22), (1040, 1700, 24), (1030, 2200, 20), (916, 2260, 22), (1030, 2400, 20), (900, 2380, 18)):
        bush(k, at(x, y, FARM), r, ck.rgb("7f8f55"), ROSE)
    # ---- The woods on the left and below.
    for x, y, h in ((26, 540, 190), (96, 560, 160), (-20, 640, 210), (60, 690, 150), (150, 640, 120), (10, 800, 170), (120, 820, 130)):
        cedar(k, at(x, y, SHELF), h)
    for x, y, h in ((40, 2360, 270), (124, 2392, 300), (214, 2366, 260), (300, 2400, 220), (-30, 2480, 260), (430, 2470, 230), (516, 2540, 250), (560, 2578, 200), (90, 2560, 170)):
        cedar(k, at(x, y, LOW), h)
    for x, y, r in ((420, 2480, 30), (190, 2540, 26), (470, 2610, 24), (260, 2620, 22)):
        bush(k, at(x, y, LOW), r, ck.rgb("7f8f55"))
    for x, y, z, h in ((180, 790, SHELF, 60), (70, 880, SHELF, 66), (280, 1250, ROAD, 52), (30, 1840, ROAD, 74), (118, 1866, ROAD, 60), (400, 2080, FARM, 60), (800, 2320, FARM, 50),
                       (1160, 1352, ROAD, 58), (1500, 2440, FARM, 66), (560, 2200, FARM, 48), (1590, 2230, FARM, 62), (330, 2640, LOW, 60), (306, 384, HQ, 38), (272, 1060, YARD, 46), (1590, 2130, FARM, 58)):
        pear(k, at(x, y, z), h)
    grow(land, k)


class _On:
    """The kit, with ground() on the real surface, for camp_terrain's helpers that place things by px and height."""

    def __init__(self, k, land):
        self._k, self._land = k, land

    def __getattr__(self, name):
        return getattr(self._k, name)

    def ground(self, px, py, z=0.0):
        return self._land.at(px, py, z)


OWN_DICE = ("cedar", "olive", "bush", "pear", "cart", "well", "stack", "dummy", "lantern", "net")


def own_dice(make):
    """A thing that throws dice of its own, by where it stands: moving one, or making it taller, leaves all the others as they were."""
    def made(k, at, *rest, **more):
        keep = k.rng
        p = at if isinstance(at, Vector) else Vector(at[0])
        k.rng = random.Random(round(p.x) * 7919 + round(p.y) * 104729 + round(p.z))
        try:
            return make(k, at, *rest, **more)
        finally:
            k.rng = keep
    return made


def kit(land):
    k = ck.Kit(12)
    plain = {name: globals()[name] for name in OWN_DICE}
    globals().update({name: own_dice(make) for name, make in plain.items()})
    try:
        dress(land, k)
    finally:
        globals().update(plain)
    # Ink ids from 0.5 to 0.8 are the buildings' own (camp_render.py cuts them out of the picture by it): nothing of the ground may have one.
    k.inks = [v - 0.35 if 0.499 < v < 0.801 else v for v in k.inks]
    return k


def build(land, mat):
    """The water and everything on the ground, as Blender objects."""
    things = kit(land).build("things")
    things.data.materials.append(mat)
    return [things, water(land, mat)] + [fall(land, a, b, w, mat) for a, b, w in FALLS]
