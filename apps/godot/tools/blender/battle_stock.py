"""What grows on the battlegrounds, each in a picture of its own (art/battle/stock[_<land>].webp, where each is in data/battle-stock.json), so the game can move it
in the wind, draw the fighters behind it and bend it when something blows up. The shade they throw is in the ground already (battle_land.py). Run from apps/godot:

  blender -b -P tools/blender/battle_stock.py              LAND=vietnam or LAND=island before it: that land's own
"""

import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
import numpy as np  # noqa: E402

import camp_dress as cd  # noqa: E402
import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402

LAND = os.environ.get("LAND", "")
DETAIL = 1.75
DATA = os.path.join(os.getcwd(), "data", "battle-stock.json")
WIDTH = 2000
UP = Vector((0, 0, 1))


def bare_tree(k, at, h):
    """A burnt tree: a trunk and a few bare arms."""
    col = ck.rgb("3b3238")

    def limb(a, d, long, r, depth):
        b = a + d * long
        k.rod(a, b, r, r * 0.66, col, None, 8, 0.9)
        if depth == 0:
            return
        for _ in range(3 if depth > 1 else 2):
            t = k.rng.uniform(0, math.tau)
            out = (d + Vector((math.cos(t), math.sin(t), k.rng.uniform(-0.1, 0.5))) * 0.8).normalized()
            limb(a + d * long * k.rng.uniform(0.6, 1.0), out, long * k.rng.uniform(0.5, 0.72), r * 0.55, depth - 1)
    limb(at - UP * 4, Vector((k.rng.uniform(-0.1, 0.1), k.rng.uniform(-0.1, 0.1), 1)).normalized(), h * 0.42, h * 0.05, 3)


def grass(h, col, flower, dice, scale):
    """A tuft of long blades as a picture, and where its foot is in it. Painted blade by blade: too small for the renderer, which would make it all line."""
    rng = np.random.default_rng(dice)
    fine = 4
    k = scale * fine
    wide, high = int(h * 2.6 * k), int(h * 1.35 * k)
    yy, xx = np.mgrid[0:high, 0:wide].astype(np.float32)
    foot = np.array([wide / 2, high - 2.2 * k])
    img = np.zeros((high, wide, 4), np.float32)
    ink, col = np.array([0.24, 0.18, 0.12]), np.array(col) ** (1 / 2.2)
    flower = None if flower is None else np.array(flower) ** (1 / 2.2)

    def put(mask, colour):
        a = mask[..., None]
        img[..., :3] = img[..., :3] * (1 - a) + colour * a
        img[..., 3] = np.maximum(img[..., 3], mask)

    blades = sorted(((rng.uniform(-1, 1), rng.uniform(0.62, 1.05)) for _ in range(11)), key=lambda b: -b[1])
    tips = []
    for out, long in blades:
        p0 = foot + np.array([out * 0.20 * h + rng.uniform(-1, 1), rng.uniform(-1.2, 1.0)]) * k
        p2 = foot + np.array([out * h * (0.95 - 0.25 * long), -h * long * (1 - 0.28 * abs(out))]) * k
        p1 = (p0 + p2) / 2 + np.array([-out * h * 0.20, -h * 0.20]) * k
        near, where = np.full((high, wide), 1e9, np.float32), np.zeros((high, wide), np.float32)
        for t in np.linspace(0, 1, 40):
            q = p0 * (1 - t) ** 2 + p1 * 2 * t * (1 - t) + p2 * t * t
            d = np.hypot(xx - q[0], yy - q[1]) - (1.25 * (1 - t) ** 0.75 + 0.12) * k
            closer = d < near
            near, where = np.where(closer, d, near), np.where(closer, t, where)
        shade = rng.uniform(0.9, 1.12)
        put((near < 0.5 * k).astype(np.float32) * 0.9, ink)
        put((near < 0).astype(np.float32), (col * shade) * (0.74 + 0.36 * where)[..., None])
        tips.append(p2)
    if flower is not None:
        for q in tips[2:9:2]:
            d = np.hypot(xx - q[0], (yy - q[1]) * 1.2)
            put((d < 2.5 * k).astype(np.float32), ink)
            put((d < 1.9 * k).astype(np.float32), flower)
            put((np.hypot(xx - q[0] + 0.6 * k, yy - q[1] + 0.6 * k) < 0.7 * k).astype(np.float32), flower * 0.5 + 0.5)
    # Averaged down with its colour weighed by how much of it there is, so no dark rim is left.
    high, wide = high // fine * fine, wide // fine * fine
    cut = img[:high, :wide].copy()
    cut[..., :3] *= cut[..., 3:]
    small = cut.reshape(high // fine, fine, wide // fine, fine, 4).mean((1, 3))
    small[..., :3] /= np.maximum(small[..., 3:], 1e-4)
    return small, foot / fine


def _palm(k, at, h):
    import world_props as wp
    wp.palm(k, at, h)


# name: (how to make it, its height, its dice)
STOCK = {
    "tall1": (lambda k, at, h: cd.cedar(k, at, h), 232, 1), "tall2": (lambda k, at, h: cd.cedar(k, at, h), 264, 4), "tall3": (lambda k, at, h: cd.cedar(k, at, h), 208, 9),
    "round1": (lambda k, at, h: cd.olive(k, at, h), 150, 3), "round2": (lambda k, at, h: cd.olive(k, at, h), 134, 8),
}
FIRST = {
    "palm1": (_palm, 270, 2), "palm2": (_palm, 236, 6), "palm3": (_palm, 210, 11), "pear1": (lambda k, at, h: cd.pear(k, at, h), 84, 3), "pear2": (lambda k, at, h: cd.pear(k, at, h), 72, 9),
    "dead1": (bare_tree, 230, 5), "dead2": (bare_tree, 196, 12),
}
GREEN, DRY, FLOWER = ck.rgb("8f9f4c"), ck.rgb("c0ae62"), ck.rgb("cf4a33")
if not LAND:
    STOCK.update(FIRST)


def tufts():
    """name: (height, colour, flower, dice)"""
    out = {"tuft1": (17, GREEN, None, 2), "tuft2": (18, DRY, None, 5), "tuft3": (16, GREEN, FLOWER, 7)}
    return out if LAND else {**out, "straw1": (17, ck.rgb("d6bd80"), None, 4)}


def for_land(name):
    return name


def plant(k, name, at, size):
    """One of them, always the same, wherever it stands."""
    make, h, dice = STOCK[name]
    keep = k.rng, k.frame
    k.rng = random.Random(dice)
    k.frame = Matrix.Translation(at) @ Matrix.Scale(size, 4)
    make(k, Vector((0, 0, 0)), h)
    k.rng, k.frame = keep


def main():
    global GREEN, DRY, FLOWER
    import battle_land
    battle_land.dress_land()
    if LAND:
        GREEN, DRY, FLOWER = {"vietnam": (ck.rgb("66913f"), ck.rgb("8fa24c"), ck.rgb("d6524a")), "island": (ck.rgb("84a446"), ck.rgb("b3b659"), ck.rgb("e2664d"))}[LAND]
    s, mat = cr.setup(), cr.material()
    shrink = 1 if os.environ.get("DRAFT") else 2
    cells = []
    for name, (_, h, _) in STOCK.items():
        k = ck.Kit(1, ck.BODY)
        plant(k, name, k.ground(ck.CENTRE[0], ck.CENTRE[1]), 1.0)
        box = cr.bounds(k, 8)
        obj = cr.add(name, k, mat)
        img, _ = cr.shoot(s, box, DETAIL * shrink, 0.9)
        bpy.data.objects.remove(obj)
        img = camp_ink.shrink(img, shrink)
        seen = np.argwhere(img[..., 3] > 0.01)
        (y0, x0), (y1, x1) = np.maximum(seen.min(0) - 1, 0), seen.max(0) + 2
        cells.append((name, img[y0:y1, x0:x1], ((ck.CENTRE[0] - box[0]) * DETAIL - x0, (ck.CENTRE[1] - box[1]) * DETAIL - y0)))
        print("STOCK", name, int(x1 - x0), int(y1 - y0), flush=True)
    for name, (h, col, flower, dice) in tufts().items():
        img, foot = grass(h, col, flower, dice, DETAIL)
        cells.append((name, img.astype(np.float32), foot))
    cells.sort(key=lambda c: -c[1].shape[0])
    facts, x, y, row, placed = {}, 0, 0, 0, []
    for name, img, foot in cells:
        h, w = img.shape[:2]
        if x + w > WIDTH:
            x, y, row = 0, y + row + 2, 0
        placed.append((x, y, img))
        facts[name] = {"rect": [x, y, w, h], "foot": [round(float(foot[0]), 1), round(float(foot[1]), 1)]}
        x, row = x + w + 2, max(row, h)
    sheet = np.zeros((y + row, WIDTH, 4), np.float32)
    for x, y, img in placed:
        sheet[y:y + img.shape[0], x:x + img.shape[1]] = img
    cr.webp(os.path.join(os.getcwd(), "art", "battle", "stock%s.webp" % ("_" + LAND if LAND else "")), sheet, 90)
    data = json.load(open(DATA)) if os.path.exists(DATA) else {}
    data[LAND or "algeria"] = {"px": DETAIL, "pieces": facts}
    json.dump(data, open(DATA, "w"), indent=1, sort_keys=True)
    print("SHEET", sheet.shape, flush=True)


if __name__ == "__main__":
    main()
