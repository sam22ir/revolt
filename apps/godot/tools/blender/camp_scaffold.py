"""The scaffold round a building being upgraded (docs/camp-3d-plan.md, phase 4): poles, plank decks with rails, cross braces, a
ladder, a hanging cloth and a stack of planks at the foot, built from the camp kit's own parts so it takes the atlas's wood and
canvas cells like the buildings do. Units are kit px (1 px = 1/25 m); `build` adds the faces to a Kit and the exporter turns them
into a glb centred on the same anchor as the building's own models (camp_scaffold_export.py).

Everything here is geometry: no names, no text. The scaffold never changes a building's look; it stands round the box it was built for.
"""

import math

from mathutils import Vector

import camp_kit as ck

OUTSET = 30.0  # the poles stand this far off the walls (about 1.2 m)
POLE_R = 3.2
STEP = 100.0  # a deck every 4 m
DECK_DEPTH = 26.0  # the walkway between the wall and the poles
DECK_THICK = 3.4
RAIL_H = 38.0
RAIL_R = 1.8
HEAD = 24.0  # the poles reach this far over the top of the building
MAX_DECKS = 4
POLE_SPAN = 170.0  # an extra pole stands in every span longer than this
LADDER_W = 22.0
RUNG_GAP = 20.0
SIDES = 5  # a pole is a five-sided rod: it reads as round at phone size and costs 16 triangles

WOOD = ck.WOOD
PLANK = ck.SHADE


def deck_heights(z0, top):
    """The heights (kit px) of the plank decks of a building from z0 to `top`: one every STEP, none in the last 20 px under the top."""
    out = []
    z = z0 + STEP
    while z < top - 20.0 and len(out) < MAX_DECKS:
        out.append(z)
        z += STEP
    return out


def build(k, lo, hi):
    """Adds a scaffold round the box `lo`..`hi` (kit px, Blender axes) to the Kit `k`."""
    x0, x1 = lo[0] - OUTSET, hi[0] + OUTSET
    y0, y1 = lo[1] - OUTSET, hi[1] + OUTSET
    z0, top = lo[2], hi[2]
    decks = deck_heights(z0, top)

    xs = _stops(x0, x1)
    ys = _stops(y0, y1)
    for x in xs:
        for y in (y0, y1):
            k.rod((x, y, z0), (x, y, top + HEAD), POLE_R, POLE_R, WOOD, None, SIDES)
    for y in ys[1:-1]:
        for x in (x0, x1):
            k.rod((x, y, z0), (x, y, top + HEAD), POLE_R, POLE_R, WOOD, None, SIDES)

    for z in decks:
        _deck(k, x0, x1, y0, y1, z)
    _braces(k, x0, x1, y0, y1, z0, decks[-1] if decks else top)
    _ladder(k, x0, x1, y0, z0, decks[0] + DECK_THICK + RAIL_H * 0.5 if decks else top)
    _cloth(k, x0, x1, y0, z0, decks)
    _stack(k, x0, y0, z0)


def _stops(a, b):
    """Pole positions along one side: the two ends and as many between as keep every span under POLE_SPAN."""
    n = max(1, int(math.ceil((b - a) / POLE_SPAN)))
    return [a + (b - a) * i / n for i in range(n + 1)]


def _deck(k, x0, x1, y0, y1, z):
    """A walkway round the building: four boards inside the poles, and a rail along each outer edge."""
    t = DECK_THICK
    k.box(x0, x1, y0, y0 + DECK_DEPTH, z, z + t, PLANK, None, 0.6)
    k.box(x0, x1, y1 - DECK_DEPTH, y1, z, z + t, PLANK, None, 0.6)
    k.box(x0, x0 + DECK_DEPTH, y0 + DECK_DEPTH, y1 - DECK_DEPTH, z, z + t, PLANK, None, 0.6)
    k.box(x1 - DECK_DEPTH, x1, y0 + DECK_DEPTH, y1 - DECK_DEPTH, z, z + t, PLANK, None, 0.6)
    r = z + t + RAIL_H
    for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
        k.rod((a[0], a[1], r), (b[0], b[1], r), RAIL_R, RAIL_R, WOOD, None, 4)


def _braces(k, x0, x1, y0, y1, z0, z1):
    """One diagonal across each face, from the foot of one corner pole to the top deck at the next: the frame reads as braced."""
    reach = z1 + DECK_THICK
    for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
        k.rod((a[0], a[1], z0), (b[0], b[1], reach), RAIL_R, RAIL_R, WOOD, None, 4)


def _ladder(k, x0, x1, y0, z0, z1):
    """A ladder leaning on the front face (the y0 side), from the ground to the first deck."""
    mid = x0 + (x1 - x0) * 0.62
    left, right = mid - LADDER_W / 2, mid + LADDER_W / 2
    foot_y, head_y = y0 - 14.0, y0 + 2.0
    for x in (left, right):
        k.rod((x, foot_y, z0), (x, head_y, z1), RAIL_R, RAIL_R, WOOD, None, 4)
    rungs = max(2, int((z1 - z0) / RUNG_GAP))
    for i in range(1, rungs + 1):
        t = i / (rungs + 1)
        y = foot_y + (head_y - foot_y) * t
        z = z0 + (z1 - z0) * t
        k.rod((left, y, z), (right, y, z), 1.4, 1.4, WOOD, None, 4)


def _cloth(k, x0, x1, y0, z0, decks):
    """A sheet of canvas on the front face, off the poles: hung from the second deck's rail down to the first deck's, or, with one
    deck only, from that deck's rail down to just above the ground."""
    if not decks:
        return
    top = (decks[1] if len(decks) > 1 else decks[0]) + DECK_THICK + RAIL_H
    bottom = decks[0] + DECK_THICK + RAIL_H if len(decks) > 1 else z0 + 14.0
    width = (x1 - x0) * 0.33
    start = x0 + (x1 - x0) * 0.12
    y = y0 - POLE_R - 0.6
    k.canvas([(start, y, top), (start + width, y, top), (start + width, y, bottom), (start, y, bottom)], sag=3.0, n=4)


def _stack(k, x0, y0, z0):
    """Planks stacked at the front corner and a crate beside them: the work's own supplies."""
    for i in range(3):
        k.obox(Vector((x0 - 16.0, y0 - 12.0, z0 + 1.0 + 3.5 * i)), (70.0, 10.0, 3.2), 14.0 + 4.0 * i, PLANK, None, 0.2)
    k.crate((x0 + 46.0, y0 - 26.0, z0), (26.0, 24.0, 22.0), 8.0)
