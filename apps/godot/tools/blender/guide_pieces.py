"""The old house the opening starts with, which becomes the command post: `hut` is the standing room of the ruin in camp_plots.py, and
`hq_house` puts one on a building-site pad (camp_still.site) for the live 3D camp (camp_live_export.py). The wall is the painted sandbag row
already on the base, the piles are the camp's own stills, and the raiders are the camp's porter sheet recoloured in the game, so
nothing else is modelled here. Built in painting px at the camp's origin.
"""

import math

from mathutils import Vector

import camp_kit as ck
import camp_still as cs

SITE_HALF = 74.0  # the pad's half width: 209 painting px across on the screen
WALL = ck.rgb("b99a6c")  # rammed earth under the stones
DARK = ck.rgb("2e2118")
CLOTH = ck.rgb("cdbd98")


def hut(k, hw, hl, h, rise, flag=True):
    """A squat stone house with a plank roof: a core of rammed earth faced with rough blocks, a dark door and a shuttered window,
    timber lintels, a ladder against the wall and a tarp tied over the back slope. Centred on the origin, the ridge along y."""
    e = 7.0  # eaves
    k.box(-hw + 2, hw - 2, -hl + 2, hl - 2, 0, h, WALL, ck.THIN, 0.8)
    for y in (-hl + 2, hl - 2):
        face = [0, 1, 2] if y < 0 else [2, 1, 0]
        k.mesh([(-hw + 2, y, h), (hw - 2, y, h), (0, y, h + rise)], [face], WALL, ck.THIN, 0.8)
    # Stone facing: courses of rough blocks round the four walls, thinner towards the top.
    courses = 4
    for c in range(courses):
        z = 1.0 + c * (h - 2.0) / courses
        t = (h - 2.0) / courses
        for (x0, y0, x1, y1) in ((-hw, -hl, hw, -hl), (hw, -hl, hw, hl), (hw, hl, -hw, hl), (-hw, hl, -hw, -hl)):
            length = math.hypot(x1 - x0, y1 - y0)
            turn = math.degrees(math.atan2(y1 - y0, x1 - x0))
            d = k.rng.uniform(2, 9) if c % 2 else 3.0
            while d < length - 6:
                w = k.rng.uniform(11, 18)
                at = Vector((x0 + (x1 - x0) * (d + w / 2) / length, y0 + (y1 - y0) * (d + w / 2) / length, z + t / 2))
                if k.rng.random() > 0.06:
                    k.stone(at, (w, 7.5, t * 0.98), turn + k.rng.uniform(-3, 3), ck.STONE if k.rng.random() < 0.7 else ck.QUOIN,
                            jitter=0.1, round_=0.5, tex=0.8)
                d += w + 0.8
    # The door on the front, a lintel and a step; a window with a shutter on the side.
    k.box(-7, 7, -hl - 4.2, -hl + 3, 0, 20, DARK, ck.THIN, 0.3)
    k.box(-10, -7, -hl - 5.0, -hl + 3, 0, 22, k.shade(cs.PLANK, 0.08), None, 0.8)
    k.box(7, 10, -hl - 5.0, -hl + 3, 0, 22, k.shade(cs.PLANK, 0.08), None, 0.8)
    k.box(-12, 12, -hl - 5.5, -hl + 3, 20, 24, k.shade(ck.WOOD, 0.08), None, 0.8)
    k.box(-10, 10, -hl - 10, -hl - 3, 0, 2.5, k.shade(ck.STONE, 0.1), None, 0.8)
    k.box(hw + 2.0, hw + 4.6, -9, 5, 13, 24, DARK, ck.THIN, 0.3)
    k.box(hw + 2.0, hw + 5.6, 5, 12, 12, 25, k.shade(cs.PLANK, 0.1), None, 0.8)
    # Plank roof: strips from the eave to the ridge on both sides, a rafter end at each strip.
    ze = h - e * rise / hw
    strips = int((2 * hl + 2 * e) / 9.0)
    step = (2 * hl + 2 * e) / strips
    for side in (1, -1):
        for i in range(strips):
            ya, yb = -hl - e + i * step, -hl - e + (i + 1) * step - 0.9
            col = k.shade(cs.PLANK, 0.1)
            pts = [(side * (hw + e), ya, ze), (0, ya, h + rise), (0, yb, h + rise), (side * (hw + e), yb, ze)]
            cs.face(k, pts, col, None, 0.8)
        k.rod((side * (hw + e), -hl - e, ze), (side * (hw + e), hl + e, ze), 1.7, 1.7, k.shade(cs.PLANK, 0.05), None, 5, 0.6)
    k.rod((0, -hl - e, h + rise + 1), (0, hl + e, h + rise + 1), 2.6, 2.6, k.shade(ck.WOOD, 0.08), None, 6, 0.7)
    # A tarp over the back half of one slope, tied down with rope.
    far = (hl + e) * 0.15
    k.canvas([(0, far, h + rise + 3), (0, hl + e + 1, h + rise + 3), (hw + e + 2, hl + e + 1, ze + 3), (hw + e + 2, far, ze + 3)],
             sag=0.0, col=CLOTH, n=6, peak=2.5, folds=1.0)
    # The ladder, leaning on the front wall beside the door.
    for dx in (-3.6, 3.6):
        k.rod((hw * 0.5 + dx, -hl - 13, 0), (hw * 0.5 + dx, -hl - 1.5, h * 0.95), 1.2, 1.2, k.shade(cs.PLANK, 0.05), None, 5, 0.6)
    for r in range(1, 6):
        t = r / 6.0
        y = -hl - 13 + 11.5 * t
        k.rod((hw * 0.5 - 3.6, y, h * 0.95 * t), (hw * 0.5 + 3.6, y, h * 0.95 * t), 0.9, 0.9, k.shade(cs.PLANK, 0.05), None, 4, 0.6)
    # A pole with a red rag at the ridge's far end: the command post's mark.
    px, py = 0, hl + e - 3
    k.rod((px, py, h + rise), (px, py, h + rise + 30), 1.7, 1.2, k.shade(ck.WOOD, 0.08), None, 6, 0.7)
    if not flag:
        return
    cs.face(k, [(px + 1.2, py, h + rise + 28), (px + 1.2, py, h + rise + 17), (px + 21, py + 4, h + rise + 20), (px + 21, py + 4, h + rise + 30)],
         cs.RAG, None, 0.3)


def hq_house(k):
    """The small house the opening starts with: a stone hut under a plank roof on a building-site pad (the same pad as the empty
    plots), its posts and red rags round it."""
    cs.site(k, SITE_HALF, detail=0.62, pegs=False, spread=0.66, ropes=(2, 3))
    hut(k, 30.0, 24.0, 28.0, 17.0)


PIECES = {
    "hq_house": hq_house,
}
