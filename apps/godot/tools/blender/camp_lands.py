"""The camp of the far lands: the same valley, terraces and buildings (camp_valley.py, camp_houses.py), built and planted the way that land
builds and plants. `LAND=vietnam` or `LAND=island` before camp_render.py; the pictures go to art/camp_<land>/, their places to
data/camp-art-<land>.json. It must run before camp_houses and camp_valley are used, since they read the kit's colours."""

import math

from mathutils import Matrix, Vector
import numpy as np

import camp_dress as dress
import camp_kit as ck
import camp_valley as cv
import land_kit as lk

UPWARD = Vector((0, 0, 1))
rgb = ck.rgb

LOOKS = {
    "vietnam": {
        "GRASS": "6f9645", "GRASS_DRY": "94a64f", "MOSS": "517a3a", "EARTH": "ad7c50", "DUST": "c69a69", "DAMP": "6f5438", "CAP": "b9bc93", "wetter": 0.24,
        "STRATA": ("a3a08f", "8b8a78", "b5b2a0", "949382", "c1beab", "7f806f", "aaa896", "918f7d"),
        "WATER": "7aa596", "WATER_DEEP": "4d7f74", "leaf": "76934a", "stone": "a6a390", "canvas": "9d9a63", "hills": ((0.66, 0.74, 0.74), (0.55, 0.65, 0.60), (0.46, 0.57, 0.46), (0.42, 0.52, 0.36)),
        "flower": "d6524a",
    },
    "island": {
        "GRASS": "8aa948", "GRASS_DRY": "b6b95a", "MOSS": "668b3c", "EARTH": "b8744a", "DUST": "dab384", "DAMP": "8a5a3c", "CAP": "e6dbb2", "wetter": 0.17,
        "STRATA": ("d6c5a0", "c0ab86", "e2d4b2", "cbb791", "ebdfc0", "b39d79", "d9c9a5", "c6b28d"),
        "WATER": "6fb5b4", "WATER_DEEP": "3f8a94", "leaf": "8aa84c", "stone": "d3c09a", "canvas": "e8dfc6", "hills": ((0.62, 0.78, 0.84), (0.52, 0.70, 0.70), (0.47, 0.62, 0.48), (0.50, 0.58, 0.38)),
        "flower": "e2664d",
    },
}


def thatch(k, w, l, h, ridge, eave, col):
    keep = k.frame
    k.frame = k.frame @ Matrix.Translation((-w / 2, l / 2, 0))
    lk.thatch_roof(k, w, l, h, ridge, eave, col, hip=10)
    k.frame = keep


def canes(k, w, l, z0, z1, col, step=8.0, r=3.4):
    """Walls of upright bamboo on the two faces that are seen, tied with two rails."""
    k.box(-w, 0, 0, l, z0, z1, tuple(c * 0.8 for c in col), None, 0.7)
    for i in range(int(l / step) + 1):
        y = min(l, i * step)
        k.rod((0.8, y, z0), (0.8, y, z1), r, None, k.shade(col, 0.10), 0.55 + 0.0007 * (i % 5), 6, 0.5)
    for i in range(int(w / step) + 1):
        x = -min(w, i * step)
        k.rod((x, -0.8, z0), (x, -0.8, z1), r, None, k.shade(col, 0.10), 0.55 + 0.0007 * (i % 5), 6, 0.5)
    for f in (0.3, 0.72):
        z = z0 + (z1 - z0) * f
        k.rod((3.8, -3, z), (3.8, l + 2, z), 2.4, 2.4, lk.POST, None, 6)
        k.rod((-w - 2, -3.8, z), (3, -3.8, z), 2.4, 2.4, lk.POST, None, 6)


def lanrei():
    """Bamboo walls on a stone foot, deep thatch, everything tied."""
    def gable_house(self, w, l, h, ridge, eave=16.0, quoins=True, tile=17.0):
        self.box(-w - 3, 3, -3, l + 3, 0, 14, ck.QUOIN, None, 0.9)
        canes(self, w, l, 14, h, lk.BAMBOO_DRY)
        for y in (0.0, l):
            face = [0, 1, 2] if y == 0.0 else [2, 1, 0]
            self.mesh([(-w, y, h), (0, y, h), (-w / 2, y, h + ridge * 1.25)], [face], lk.PLANK, None, 0.8)
        for y in (0.0, l):
            for x in (-w, 0.0):
                self.rod((x, y, 0), (x, y, h + 3), 6, 5.4, lk.POST, None, 8)
        thatch(self, w, l, h - 5, ridge * 1.35, eave + 6, self.shade(lk.THATCH, 0.05))

    def tiled_slope(self, low_a, low_b, top_a, eave, tile):
        a, b, t = Vector(low_a), Vector(low_b), Vector(top_a)
        long = (b - a)
        down = (a - t) * 1.14
        for i in range(4):
            f0, f1 = i / 4, (i + 1.2) / 4
            p = [t + down * f0 + UPWARD * 5, t + down * f0 + long + UPWARD * 5, t + down * min(f1, 1.04) + long + UPWARD * 8, t + down * min(f1, 1.04) + UPWARD * 8]
            self.mesh(p, [[0, 1, 2, 3], [3, 2, 1, 0]], self.shade(lk.THATCH, 0.07), None, 0.95)
    ck.Kit.gable_house, ck.Kit.tiled_slope = gable_house, tiled_slope
    ck.Kit.worn = lambda self, *a, **kw: None
    ck.QUOIN, ck.STONE = rgb("a9a48f"), rgb("8f8b79")

    def window(self, face, at, z, w=24.0, h=34.0):
        """A shutter of woven bamboo propped open over a dark opening."""
        def part(a0, a1, z0, z1, d0, d1, col):
            if face == "right":
                self.box(d0, d1, a0, a1, z0, z1, col, None, 0.5)
            else:
                self.box(a0, a1, -d1, -d0, z0, z1, col, None, 0.5)
        part(at - w / 2, at + w / 2, z, z + h, -1, 5.0, ck.DARK)
        for a in (at - w / 2 - 3, at + w / 2):
            part(a, a + 3, z - 2, z + h + 2, -1, 7, lk.POST)
        part(at - w / 2 - 5, at + w / 2 + 5, z - 5, z, -1, 8, lk.POST)
        out, low = 16.0, z + h * 0.45
        e = (lambda a, d, zz: (d, a, zz)) if face == "right" else (lambda a, d, zz: (a, -d, zz))
        p = [e(at - w / 2 - 3, 6, z + h + 3), e(at + w / 2 + 3, 6, z + h + 3), e(at + w / 2 + 3, 6 + out, low), e(at - w / 2 - 3, 6 + out, low)]
        self.mesh(p, [[0, 1, 2, 3], [3, 2, 1, 0]], lk.THATCH_DARK, None, 0.9)
    ck.Kit.window = window

    import camp_houses as houses

    def flat_block(k, w, l, h, deck=True, col=None, course=15.0):
        """A store of heavy canes on a stone foot under a flat roof of leaves; a bunker, not a house."""
        k.box(-w - 4, 4, -4, l + 4, 0, 22, ck.QUOIN, None, 0.9)
        canes(k, w, l, 22, h, rgb("a99257"), 13.0, 6.2)
        k.box(-w - 12, 12, -12, l + 12, h, h + 6, lk.POST, None, 0.8)
        k.box(-w - 9, 9, -9, l + 9, h + 5, h + 10, lk.THATCH, None, 1.0)
        for _ in range(26):
            x, y = (k.rng.uniform(-w - 6, 6), k.rng.choice((-7.0, 0.0))) if k.rng.random() < 0.5 else (6.0, k.rng.uniform(0, l))
            lk.broad(k, Vector((x, y, h + 9)), 26, 10, 7, k.rng.uniform(-2.2, 0.8), lk.LEAF, 1.0)
    houses.flat_block = flat_block

    def hip_roof(k, w, l, h, rise, eave=14.0, tile=17.0):
        thatch(k, w, l, h, rise * 1.35, eave + 12, k.shade(lk.THATCH, 0.04))
    houses.hip_roof = hip_roof
    trees(lambda k, at, h: lk.giant(k, at, h * 0.92, lk.DEEP_LEAF) if k.rng.random() < 0.62 else lk.bamboo(k, at, h * 0.86, 9),
          lambda k, at, h: lk.banana(k, at, h * 0.92))


def isla():
    """Whitewash, red tiles and painted shutters; huts of palm board where the first camp has canvas."""
    ck.PLASTER, ck.QUOIN, ck.TILE = rgb("efe4cb"), rgb("d9c7a3"), rgb("c4623c")
    ck.STONE = rgb("c4ad85")
    paints = [rgb(c) for c in ("4f97a8", "4f97a8", "dd7f66", "83b99a", "e0ab46")]
    plain_window, plain_house = ck.Kit.window, ck.Kit.gable_house

    def window(self, face, at, z, w=24.0, h=34.0):
        plain_window(self, face, at, z, w, h)
        col = paints[int(at + z) % len(paints)] if False else paints[0]
        for s in (-1, 1):
            a0 = at + s * (w / 2 + 4) - (0 if s > 0 else w * 0.42)
            if face == "right":
                self.box(1, 5, a0, a0 + w * 0.42, z - 2, z + h + 2, col, None, 0.5)
            else:
                self.box(a0, a0 + w * 0.42, -5, -1, z - 2, z + h + 2, col, None, 0.5)

    def gable_house(self, w, l, h, ridge, eave=16.0, quoins=True, tile=17.0):
        wall = self.rng.choice((rgb("efe4cb"), rgb("efe4cb"), rgb("e8c98a"), rgb("e3a184")))
        keep, first = ck.PLASTER, len(self.faces)
        plain_house(self, w, l, h, ridge, eave, False, tile)
        for i in range(first, len(self.faces)):
            if self.cols[i] == keep:
                self.cols[i] = wall
        # A painted band round the foot, as the coast towns have.
        self.box(-w - 1.5, 1.5, -1.5, l + 1.5, 0, 18, rgb("4f97a8") if wall[2] > 0.6 else rgb("efe4cb"), None, 0.6)
    ck.Kit.window, ck.Kit.gable_house = window, gable_house
    ck.Kit.worn = lambda self, *a, **kw: None
    trees(lambda k, at, h: lk.royal(k, at, h * 1.02, lean=k.rng.uniform(-0.05, 0.05)) if k.rng.random() < 0.6 else lk.giant(k, at, h * 0.78, rgb("67903f"), 2),
          lambda k, at, h: lk.banana(k, at, h * 0.9))


def trees(tall, low):
    look = LOOKS[NAME]
    dress.cedar = tall
    dress.olive = lambda k, at, h, col=None: low(k, at, h)

    def ferns(k, at, r, col=None, flowers=None):
        ink = k.ink()
        for i in range(10):
            lk.broad(k, at, r * k.rng.uniform(1.0, 1.5), r * 0.36, r * 0.75, math.tau * i / 10 + k.rng.uniform(-0.2, 0.2), rgb(look["leaf"]) if i % 3 else lk.YOUNG, 1.6, ink)
        if flowers is not None:
            for _ in range(int(r * 0.7)):
                a = k.rng.uniform(0, 6.3)
                k.stone(at + Vector((math.cos(a) * r * 0.8, math.sin(a) * r * 0.8, r * k.rng.uniform(0.4, 0.9))), (5, 5, 4.5), 0, rgb(look["flower"]), jitter=0.1, round_=1.1, tex=0.1)
    dress.bush = ferns
    dress.pear = lambda k, at, h: ferns(k, at, h * 0.36)
    ck.Kit.pine = lambda self, at, h=150.0, r=44.0: tall(self, Vector(at), h)
    ck.Kit.bush = lambda self, at, r=26.0, col=None: ferns(self, Vector(at), r * 0.8)
    ck.Kit.agave = lambda self, at, r=20.0: ferns(self, Vector(at), r * 0.9)


NAME = ""


def dress_for(name):
    global NAME
    NAME = name
    look = LOOKS[name]
    for key in ("GRASS", "GRASS_DRY", "MOSS", "EARTH", "DUST", "DAMP", "CAP", "WATER", "WATER_DEEP"):
        setattr(cv, key, rgb(look[key]))
        if hasattr(dress, key):
            setattr(dress, key, rgb(look[key]))
    cv.STRATA[:] = [rgb(c) for c in look["STRATA"]]
    # Rain falls here: grass takes ground the first land's drought leaves bare.
    plain = cv.Land.paint

    def paint(self):
        self.big = self.big + look["wetter"] / 0.42
        plain(self)
        self.big = self.big - look["wetter"] / 0.42
    cv.Land.paint = paint
    # The rock that lies about is this land's stone, and its cloth this land's cloth.
    stone = rgb(look["stone"])
    plain_rock = ck.Kit.rock

    def rock(self, at, size, col=ck.ROCK, upright=0.7, cuts=11, turn=None):
        plain_rock(self, at, size, tuple(a * 0.25 + b * 0.75 for a, b in zip(col, stone)), upright, cuts, turn)
    ck.Kit.rock = rock
    plain_canvas = ck.Kit.canvas

    def canvas(self, corners, sag=14.0, col=ck.CANVAS, n=10, peak=0.0, folds=0.0):
        plain_canvas(self, corners, sag, rgb(look["canvas"]) if tuple(col) == tuple(ck.CANVAS) else col, n, peak, folds)
    ck.Kit.canvas = canvas
    {"vietnam": lanrei, "island": isla}[name]()
    import importlib
    lay_out(importlib.import_module({"vietnam": "camp_plan_lanrei", "island": "camp_plan_isla"}[name]))


def lay_out(plan):
    """This land's own camp: its ground, water, paths, dressing and the places of its buildings, instead of the first camp's."""
    import camp_houses as houses
    import camp_supplies as supplies
    for key in ("LEVELS", "RIDGE", "RICE", "PATHS", "STREAM", "POOLS", "WORN", "ROAD_LINE", "TRACKS", "DRY", "SEA", "SAND_BELOW", "LUSH"):
        if hasattr(plan, key):
            setattr(cv, key, getattr(plan, key))
    cv.B0 = -2800
    dress.FALLS, dress.WIDE, dress.SURF, dress.dress = plan.FALLS, plan.WIDE, getattr(plan, "SURF", False), plan.dressing
    houses.NARROW = getattr(plan, "NARROW", False)
    houses.CLIFF_BEHIND = getattr(plan, "CLIFF_BEHIND", False)
    if not houses.CLIFF_BEHIND:
        houses.SCAFFOLD["armory"] = (190, 195, 140)
    houses.PLACES.clear()
    houses.PLACES.update(plan.PLACES)
    supplies.PLACES.clear()
    supplies.PLACES.update(plan.SUPPLIES)
    for name, up in getattr(plan, "STILTS", {}).items():
        houses.BUILD[name] = on_stilts(houses.BUILD[name], name, up)


def on_stilts(build, name, up):
    """A house on posts over the damp ground, with a ladder to its floor."""
    def raised(k, look):
        keep, first = k.frame, len(k.verts)
        k.frame = keep @ Matrix.Translation((0, 0, up))
        build(k, look)
        k.frame = keep
        back = keep.inverted()
        foot = [back @ v for v in k.verts[first:]]
        low = [v for v in foot if v.z < up + 30]
        w, l = -min(v.x for v in low if v.x > -400), max(v.y for v in low)
        w, l = min(w, houses_size(name)[0]), min(l, houses_size(name)[1])
        k.box(-w, 0, 0, l, up - 7, up, lk.PLANK, None, 0.8)
        k.box(-w + 8, -8, 8, l - 8, 0, up - 8, rgb("3a2f26"), None, 0.3)
        for i in range(int(l / 48) + 2):
            y = min(l, i * 48)
            k.rod((0, y, -4), (0, y, up), 5, 4.6, lk.POST, None, 8)
        for i in range(int(w / 48) + 2):
            x = -min(w, i * 48)
            k.rod((x, 0, -4), (x, 0, up), 5, 4.6, lk.POST, None, 8)
    return raised


def houses_size(name):
    import camp_houses
    return camp_houses.SCAFFOLD[name][:2]


def hills():
    """The far hills behind the camp, from the farthest to the nearest."""
    return LOOKS[NAME]["hills"]
