"""Things scattered on flat ground for the map's seamless grounds (world_land.py): pebbles, grass, marks and patches of tone, repeated at
the edges so each picture tiles."""

import math

from mathutils import Vector

import camp_kit as ck

# Map units one picture covers, each way on the screen.
PERIOD = 512


class Scatter:
    """Puts things down at px of the tile, and again wherever they reach over its edge."""

    def __init__(self, kit):
        self.k = kit

    def each(self, reach=40):
        x, y = self.k.rng.uniform(0, PERIOD), self.k.rng.uniform(0, PERIOD)
        return self.at(x, y, reach)

    def at(self, x, y, reach=40):
        out = []
        for dx in (-PERIOD, 0, PERIOD):
            for dy in (-PERIOD, 0, PERIOD):
                if -reach < x + dx < PERIOD + reach and -reach < y + dy < PERIOD + reach:
                    out.append((x + dx, y + dy))
        return out


def repeat(k, spots, make):
    """Makes the same thing at every spot (the same random numbers each time)."""
    state = k.rng.getstate()
    end = state
    for x, y in spots:
        k.rng.setstate(state)
        make(k.ground(x, y))
        end = k.rng.getstate()
    k.rng.setstate(end)
    k.rng.random()


def pebble(k, s, lo, hi, col):
    size = k.rng.uniform(lo, hi)
    repeat(k, s.each(), lambda p: k.rock(p + Vector((0, 0, size * 0.16)), (size * 1.35, size, size * 0.8), col, upright=0.25, cuts=6))


def blades(k, s, col, n, lo, hi, spread=3.0, wide=0.7):
    def make(p):
        ink = ck.THIN
        for _ in range(n):
            t = k.rng.uniform(0, math.tau)
            d = Vector((math.cos(t), math.sin(t), 0))
            b = p + d * k.rng.uniform(0, spread)
            h = k.rng.uniform(lo, hi)
            tip = b + d * h * 0.4 + Vector((0, 0, h))
            side = Vector((ck.S45, ck.S45, 0)) * wide
            k.mesh([b - side, b + side, tip], [[0, 1, 2]], k.shade(tone(col, 1.5), 0.2), ink, 0.0)
    repeat(k, s.each(), make)


def stroke(k, s, col, length, sag, r=0.35):
    """A thin curved mark on the ground: a wind ripple or a crack."""
    turn = k.rng.gauss(0.15, 0.25)
    bend = k.rng.uniform(-sag, sag)
    size = length * k.rng.uniform(0.5, 1.2)

    def make(p):
        pts = []
        for i in range(9):
            f = i / 8 - 0.5
            dx, dy = f * size, bend * (1 - 4 * f * f) + f * size * math.tan(turn) * 0.5
            pts.append(p + Vector((dx * ck.S45 + dy * 2 * ck.S45, dx * ck.S45 - dy * 2 * ck.S45, 0.2)))
        for a, b in zip(pts, pts[1:]):
            k.rod(a, b, r, r, col, ck.THIN, 4, 0.0)
    repeat(k, s.each(size), make)


def patch(k, s, col, lo, hi):
    """A flat patch of another tone, with no line round it."""
    rx = k.rng.uniform(lo, hi)
    a, b = k.rng.uniform(0, 6), k.rng.uniform(0, 6)
    z = k.rng.uniform(0.05, 0.4)

    def make(p):
        pts = []
        for i in range(24):
            t = math.tau * i / 24
            r = rx * (1 + 0.2 * math.sin(3 * t + a) + 0.13 * math.sin(5 * t + b))
            dx, dy = r * math.cos(t), r * 0.5 * math.sin(t)
            pts.append(p + Vector((dx * ck.S45 + dy * 2 * ck.S45, dx * ck.S45 - dy * 2 * ck.S45, z)))
        k.land(pts[::-1], col, 0.0)
    repeat(k, s.each(hi * 1.5), make)


def tone(col, f):
    return tuple(c * f for c in col)
