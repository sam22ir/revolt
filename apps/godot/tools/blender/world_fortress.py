"""The fortress that holds a region: the largest thing on the map, five tiles by five. Three rings of dark stone climb to a keep that wears the
Iron Crown, a ring of iron blades round a fire. `fortress` is the empire's; `fortress_free` is the same place after the region is freed: the blades
are down, the stone is clean, and the people have moved in. Same scale and parts as world_places.py; still no emblem and no person."""

import math

from mathutils import Matrix, Vector

import camp_houses as houses
import camp_kit as ck
import camp_still as still
import world_props as wp
from world_places import done, earth, fire
from world_posts import searchlight, truck
from world_props import TILE, UPWARD

HELD = {
    "wall": ck.rgb("6a6470"), "dark": ck.rgb("514c58"), "top": ck.rgb("827b86"), "roof": ck.rgb("4a3338"), "earth": ck.rgb("7d6a57"),
    "window": ck.rgb("ff9a3c"), "iron": ck.rgb("2f2b31"), "cloth": ck.rgb("8f1f22"), "ditch": ck.rgb("3c322b"),
}
FREE = {
    "wall": ck.rgb("b39c7c"), "dark": ck.rgb("97826a"), "top": ck.rgb("cdb896"), "roof": ck.rgb("a4573f"), "earth": ck.rgb("bfa27c"),
    "window": ck.rgb("3a2c22"), "iron": ck.rgb("5a4a3a"), "cloth": ck.rgb("e0a233"), "ditch": ck.rgb("8a7357"),
}


def poly(cx, cy, r, n, turn=0.5):
    return [(cx + math.cos(math.tau * (i + turn) / n) * r, cy + math.sin(math.tau * (i + turn) / n) * r) for i in range(n)]


def teeth(k, cx, cy, r, z, n, col, size=(15, 11, 17)):
    for i in range(n):
        a = math.tau * (i + 0.5) / n
        k.obox((cx + math.cos(a) * r, cy + math.sin(a) * r, z), size, math.degrees(a) + 90, col, None, 0.8)


def slit(k, x, y, z, w, h, col, facing):
    """A window on a wall that looks down the screen: facing 'y' (its near side) or 'x' (its right side)."""
    if facing == "y":
        k.box(x - w, x + w, y - 1.4, y + 0.6, z, z + h, col, None, 0.1)
    else:
        k.box(x - 0.6, x + 1.4, y - w, y + w, z, z + h, col, None, 0.1)


def blades(k, cx, cy, r, z, n, h, col, lean=0.24, foot=9.0):
    """The Iron Crown: a ring of blades that lean outwards and come to a point."""
    k.lathe(Vector((cx, cy, z)), [(r + 5, 0, None), (r + 7, 14, col), (r + 2, 18, col)], col, sides=n * 2, tex=0.4)
    for i in range(n):
        a = math.tau * (i + 0.5) / n
        out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        tall = h * (1.0 if i % 2 == 0 else 0.66)
        at = Vector((cx, cy, z + 8)) + out * r
        mid, tip = at + out * tall * lean * 1.25 + UPWARD * tall * 0.55, at + out * tall * lean * 0.7 + UPWARD * tall
        w, t = foot, 3.2
        pts = [at - side * w - out * t, at + side * w - out * t, at + side * w + out * t, at - side * w + out * t,
               mid - side * w * 0.8 - out * t, mid + side * w * 0.8 - out * t, mid + side * w * 0.8 + out * t, mid - side * w * 0.8 + out * t, tip]
        k.mesh(pts, [[1, 0, 4, 5], [2, 1, 5, 6], [3, 2, 6, 7], [0, 3, 7, 4], [5, 4, 8], [6, 5, 8], [7, 6, 8], [4, 7, 8]], k.shade(col, 0.06), None, 0.3)


def tower(k, c, x, y, r, h, held, foot=0.0, sides=8, floors=2):
    k.prism(poly(x, y, r + 9, sides), 0, foot + 20, c["dark"], None, 1.0)
    k.prism(poly(x, y, r, sides), foot, h, k.shade(c["wall"], 0.04), None, 1.0, top=c["top"])
    k.prism(poly(x, y, r + 7, sides), h - 6, h + 6, c["dark"], None, 0.8, top=c["top"])
    teeth(k, x, y, r + 1, h + 6, sides * 2, c["wall"])
    for f in range(floors):
        z = foot + (h - foot) * (0.42 + 0.27 * f)
        for i in range(sides):
            a = math.tau * (i + 1) / sides
            d = Vector((math.cos(a), math.sin(a), 0))
            if d.x - d.y > 0.2:
                p = Vector((x, y, z)) + d * (r * math.cos(math.pi / sides) - 0.6)
                k.obox(p, (8, 2.4, 22), math.degrees(a) + 90, c["window"], None, 0.05)
    if held:
        blades(k, x, y, r * 0.55, h + 2, 5, 44, c["iron"], 0.2, 5)


def curtain(k, c, a, b, h, thick=13):
    a, b = Vector((*a, 0)), Vector((*b, 0))
    d = b - a
    turn = math.degrees(math.atan2(d.y, d.x))
    k.obox(((a.x + b.x) / 2, (a.y + b.y) / 2, 0), (d.length, thick * 2 + 10, 16), turn, c["dark"], None, 1.0)
    k.obox(((a.x + b.x) / 2, (a.y + b.y) / 2, 14), (d.length, thick * 2, h - 14), turn, k.shade(c["wall"], 0.03), None, 1.0)
    n = max(2, round(d.length / 27))
    for i in range(n):
        p = a.lerp(b, (i + 0.5) / n)
        k.obox((p.x, p.y, h), (15, thick * 2 + 3, 13), turn, c["top"], None, 0.8)


def drape(k, c, x, y, z0, z1, w):
    """A long plain cloth down a wall that looks to the lower left."""
    n = 5
    pts, faces = [], []
    for j in range(2):
        for i in range(n + 1):
            u = i / n * 2 - 1
            pts.append((x + u * w, y - 3.0 - 2.4 * math.cos(u * 7), (z1, z0 - 10 * (1 - abs(u)))[j]))
    for i in range(n):
        faces.append([n + 1 + i, n + 2 + i, i + 1, i])
    k.mesh(pts, faces, k.shade(c["cloth"], 0.04), None, 0.7)
    k.box(x - w - 3, x + w + 3, y - 6, y - 1, z1 - 2, z1 + 3, c["iron"], None, 0.3)


def hall(k, c, x, y, w, l, z, h, steep=0.9):
    """A long house with a steep roof, inside the walls."""
    k.box(x - w / 2, x + w / 2, y - l / 2, y + l / 2, z, z + h, k.shade(c["wall"], 0.04), None, 0.9)
    r = min(w, l) / 2 + 5
    t = z + h
    if w >= l:
        pts = [(x - w / 2 - 5, y - r, t), (x + w / 2 + 5, y - r, t), (x + w / 2 + 5, y + r, t), (x - w / 2 - 5, y + r, t), (x - w / 2 - 5, y, t + r * steep), (x + w / 2 + 5, y, t + r * steep)]
        faces = [[0, 1, 5, 4], [2, 3, 4, 5], [1, 2, 5], [3, 0, 4]]
    else:
        pts = [(x - r, y - l / 2 - 5, t), (x + r, y - l / 2 - 5, t), (x + r, y + l / 2 + 5, t), (x - r, y + l / 2 + 5, t), (x, y - l / 2 - 5, t + r * steep), (x, y + l / 2 + 5, t + r * steep)]
        faces = [[1, 2, 5, 4], [3, 0, 4, 5], [0, 1, 4], [2, 3, 5]]
    k.mesh(pts, faces, k.shade(c["roof"], 0.05), None, 1.0)
    for i in range(max(2, round(w / 30))):
        slit(k, x - w / 2 + w * (i + 0.5) / max(2, round(w / 30)), y - l / 2, z + h * 0.4, 4.5, 17, c["window"], "y")
    for i in range(max(2, round(l / 30))):
        slit(k, x + w / 2, y - l / 2 + l * (i + 0.5) / max(2, round(l / 30)), z + h * 0.4, 4.5, 17, c["window"], "x")


def build(k, c, held):
    T = TILE * 1.13
    # The dead ground before the walls: nothing grows there.
    earth(k, T * 2.16, c["ditch"], 0.04)
    k.frame = Matrix.Translation((0, 0, 2.4))
    earth(k, T * 2.04, c["earth"], 0.04)
    done(k)
    o = T * 1.62
    # Outer wall: the far sides first, then what stands inside, then the near sides, lower.
    curtain(k, c, (-o, o), (o, o), 92)
    curtain(k, c, (-o, -o), (-o, o), 92)
    tower(k, c, -o, o, 50, 176, held, 26)
    tower(k, c, 0, o + 8, 36, 138, held, 16, floors=1)
    tower(k, c, -o - 8, 0, 36, 138, held, 16, floors=1)
    hall(k, c, -o * 0.56, o * 0.76, 150, 58, 0, 62)
    hall(k, c, o * 0.52, o * 0.76, 150, 58, 0, 62)
    hall(k, c, -o * 0.77, -o * 0.36, 58, 128, 0, 56)
    # The second ring, on a footing of its own.
    m, up = T * 0.98, 66
    k.prism(poly(0, 0, m * 1.36, 8), 0, up, c["dark"], None, 1.0, top=c["earth"])
    teeth(k, 0, 0, m * 1.27, up, 34, c["top"], (17, 13, 20))
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        if i % 2 == 0:
            x, y = math.cos(a) * m * 1.24, math.sin(a) * m * 1.24
            k.prism(poly(x, y, 27, 6), 0, up + 58, k.shade(c["wall"], 0.04), None, 1.0, top=c["top"])
            teeth(k, x, y, 24, up + 58, 9, c["wall"], (11, 8, 12))
            if held:
                k.lathe(Vector((x, y, up + 58)), [(9, 0, None), (12, 10, c["iron"]), (9, 15, c["window"]), (0.1, 24, c["window"])], c["iron"], sides=8, tex=0.2)
    # The keep.
    k.prism(poly(0, 0, m * 0.84, 8), up, up + 34, c["dark"], None, 1.0, top=c["top"])
    k.prism(poly(0, 0, m * 0.70, 8), up, up + 206, k.shade(c["wall"], 0.03), None, 1.0, top=c["top"])
    k.prism(poly(0, 0, m * 0.77, 8), up + 196, up + 212, c["dark"], None, 0.9, top=c["top"])
    teeth(k, 0, 0, m * 0.70, up + 212, 20, c["wall"], (15, 11, 17))
    k.prism(poly(0, 0, m * 0.47, 8), up + 200, up + 318, k.shade(c["wall"], 0.03), None, 1.0, top=c["top"])
    k.prism(poly(0, 0, m * 0.54, 8), up + 308, up + 324, c["dark"], None, 0.9, top=c["top"])
    for i in range(8):
        a = math.tau * i / 8
        d = Vector((math.cos(a), math.sin(a), 0))
        if d.x - d.y <= 0.2:
            continue
        s = Vector((-d.y, d.x, 0))
        for z in (up + 64, up + 118):
            for off in ((-0.17, 0.17) if held else (-0.16, 0.0, 0.16)):
                p = d * (m * 0.70 * math.cos(math.pi / 8) - 0.8) + s * (m * off) + UPWARD * z
                k.obox(p, (8, 2.6, 28), math.degrees(a) + 90, c["window"], None, 0.05)
        for off in (-0.09, 0.09):
            p = d * (m * 0.47 * math.cos(math.pi / 8) - 0.8) + s * (m * off) + UPWARD * (up + 246)
            k.obox(p, (8, 2.6, 30), math.degrees(a) + 90, c["window"], None, 0.05)
    if held:
        # Three long cloths down the faces that look out over the land.
        for turn in (0, 45, 90):
            k.frame = Matrix.Rotation(math.radians(turn), 4, "Z")
            drape(k, c, 0, -m * 0.70 * math.cos(math.pi / 8), up + 44, up + 190, 15)
        done(k)
        blades(k, 0, 0, m * 0.44, up + 322, 12, 150, c["iron"], 0.3, 12)
        k.lathe(Vector((0, 0, up + 322)), [(m * 0.30, 0, None), (m * 0.34, 20, c["iron"]), (m * 0.30, 26, ck.rgb("ffb14a")), (m * 0.20, 46, ck.rgb("ff8a2a")), (0.1, 78, ck.rgb("ffd27a"))], c["iron"], sides=12, tex=0.1)
    else:
        n = m * 0.44
        k.mesh([(-n, -n, up + 324), (n, -n, up + 324), (n, n, up + 324), (-n, n, up + 324), (0, 0, up + 400)], [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]], c["roof"], None, 1.0)
    # What keeps the yard.
    if held:
        for x, y, turn in ((o * 0.60, -o * 0.70, -8), (o * 0.74, -o * 0.44, 74)):
            p = Vector((x, y, 0))
            still.crate(k, p, (24, 24, 24), turn)
            still.crate(k, p + Vector((28, 6, 0)), (22, 22, 22), turn + 14)
        truck(k, -8, 66, -152, ck.rgb("6d6552"), 1.15)
    else:
        for i, (x, y) in enumerate(((-0.62, -0.72), (0.46, -0.78), (0.76, -0.30), (0.74, 0.18))):
            tent_at = Vector((o * x, o * y, 0))
            houses.ridge_tent(k, tent_at, 30 + i * 40, 0.8)
        fire(k, 40, 66)
    # The near walls, their towers, and the gate in the one that faces the road.
    curtain(k, c, (o, -o), (o, o), 74)
    tower(k, c, o, o, 50, 170, held, 26)
    tower(k, c, -o, -o, 50, 170, held, 26)
    tower(k, c, o + 8, 0, 36, 128, held, 16, floors=1)
    curtain(k, c, (-o, -o), (-62, -o), 74)
    curtain(k, c, (62, -o), (o, -o), 74)
    for x in (-58, 58):
        tower(k, c, x, -o - 6, 32, 142, False, 18, floors=1)
        if held:
            drape(k, c, x, -o - 36, 40, 122, 13)
    k.box(-34, 34, -o - 14, -o + 14, 74, 108, c["dark"], None, 0.9)
    for x in (-26 + 17.3 * i for i in range(4)):
        k.box(x - 5.5, x + 5.5, -o - 14, -o + 14, 108, 120, c["top"], None, 0.8)
    if held:
        # Shut, and barred with iron.
        k.box(-30, 30, -o - 4, -o + 4, 0, 76, c["iron"], None, 0.5)
        for x in (-20, -7, 7, 20):
            k.box(x - 1.8, x + 1.8, -o - 6.4, -o - 4, 0, 76, ck.rgb("5c5660"), None, 0.2)
        for z in (20, 46):
            k.box(-30, 30, -o - 7, -o - 4, z, z + 4, ck.rgb("5c5660"), None, 0.2)
    else:
        k.box(-30, -24, -o - 34, -o - 2, 0, 74, ck.WOOD, None, 0.7)
        k.box(24, 30, -o - 34, -o - 2, 0, 74, ck.WOOD, None, 0.7)
    tower(k, c, o, -o, 54, 186, held, 26)
    if held:
        for x, y, h in ((o, -o, 186), (-o, -o, 170), (o, o, 170)):
            searchlight(k, (x + 6, y - 30, h + 6))
        # Stakes in the dead ground.
        for i in range(84):
            a = math.tau * i / 84
            co, si = math.cos(a), math.sin(a)
            r = T * 2.10 / max(abs(co), abs(si)) ** 0.72
            if abs(math.degrees(a) - 270) < 9:
                continue
            p = Vector((co * r, si * r, 0))
            out = p.normalized()
            k.rod(p, p + out * 13 + UPWARD * 27, 2.6, 0.6, c["iron"], None, 5, 0.3)
            k.rod(p + out * 12, p - out * 3 + UPWARD * 24, 2.6, 0.6, c["iron"], None, 5, 0.3)
        for x in (-46, 46):
            k.sandbags([Vector((x - 24, -T * 2.2, 0)), Vector((x + 24, -T * 2.2, 0))], 4)
    else:
        wp.oak(k, Vector((T * 1.96, -T * 0.5, 0)), 120)
        wp.oak(k, Vector((-T * 0.7, -T * 1.98, 0)), 112)
        wp.cedar(k, Vector((T * 1.9, T * 0.9, 0)), 150)


FORTRESS = {"fortress": lambda k: build(k, HELD, True), "fortress_free": lambda k: build(k, FREE, False)}
