"""The guided opening's pictures: a sandbag wall (a run, a corner, a gate), the loot piles the opening asks for, and the Ash
Legion raiders. Built in painting px at the camp's origin, the same way as camp_still and map_pieces, so they sit on the base's
ground. The defenders reuse the camp's guard sheet; the settlers reuse the farmer and worker sheets.
"""

import math

from mathutils import Matrix, Vector

import camp_kit as ck

# The palette, sampled from the painted base art (sand cba172, rock b2895c, dry wood 725138) and pulled a little toward grey,
# so the pieces sit in the painting's colours. The sandbags take the sand; the shadows are the camp's own, lifted.
ck.SACK = ck.rgb("c9ad85")
STONE_G = ck.rgb("a8926f")
WOOD = ck.rgb("7a5a40")
DIRT, WATER_TIN, RUST = ck.rgb("8a7055"), ck.rgb("8a8a82"), ck.rgb("7a5232")
LOG, LOG_END = ck.rgb("8a6a4a"), ck.rgb("bfa27a")
ASH_RED, ASH_COAT, ASH_TROUSERS = ck.rgb("6e2a22"), ck.rgb("3b2a24"), ck.rgb("5a4a40")
# How much bigger a piece is drawn than modelled: the water can and the stones are small at phone size.
GROW = {"pile_water": 2.3, "pile_stone": 1.7, "pile_dirt": 1.7, "pile_wood": 1.75, "hq_house": 1.0}
RUN = 96.0  # one wall run, along x, in painting px


def _run(k, x0, x1, courses, y=0.0):
    k.sandbags([Vector((x0, y, 0)), Vector((x1, y, 0))], courses)


def wall_segment(k):
    """A straight run of three courses of sandbags, stacked and staggered."""
    _run(k, -RUN / 2, RUN / 2, 3)


def wall_corner(k):
    """Two runs meeting at a square corner: the bags turn at the joint."""
    _run(k, -RUN / 2, RUN / 2, 3)
    k.sandbags([Vector((RUN / 2 - 10, 0, 0)), Vector((RUN / 2 - 10, RUN / 2, 0))], 3)


def wall_gate(k):
    """Two posts of four courses with a gap between, and a plank lying across the gap."""
    for x0, x1 in ((-RUN / 2, -14), (14, RUN / 2)):
        _run(k, x0, x1, 4)
    k.obox(Vector((0, 0, 3)), (RUN * 0.5, 7, 5), 0, ck.WOOD, None, 0.6)


def pile_wood(k):
    """Split logs stacked in two layers, their cut ends pale."""
    for i, (y, z) in enumerate(((-12, 6), (0, 6), (12, 6), (-6, 17), (6, 17))):
        k.rod((-30, y, z), (30, y, z), 5.5, 5.5, LOG, None, 8)
        for end in (-31, 31):
            k.rod((end, y, z), (end + math.copysign(0.6, end), y, z), 4.6, 4.6, LOG_END, ck.THIN, 8)


def pile_stone(k):
    """Rough stones heaped in a cluster."""
    for at, size, turn in (((-14, -6, 0), (30, 24, 16), 15), ((12, 4, 0), (26, 22, 14), -20),
                           ((-2, 10, 12), (22, 18, 12), 40), ((2, -12, 0), (18, 16, 10), 5)):
        k.stone(Vector(at), size, turn, STONE_G, jitter=0.14, round_=0.4, tex=0.8)


def pile_dirt(k):
    """A mound of loose earth with a spade's worth of stones on top."""
    k.lathe((0, 0, 0), [(36, 0, DIRT), (31, 7, DIRT), (23, 15, DIRT), (13, 22, DIRT), (4, 26, DIRT), (0, 27, DIRT)], DIRT, None, 14, 0.9)
    k.stone(Vector((-8, 4, 20)), (12, 10, 8), 20, STONE_G, jitter=0.1, round_=0.5, tex=0.8)


def pile_water(k):
    """A water can: a tin drum with a handle, a spout and a rusted seam."""
    k.lathe((0, 0, 0), [(11, 0, WATER_TIN), (11, 24, WATER_TIN), (10, 27, WATER_TIN), (6, 29, WATER_TIN), (0, 29, WATER_TIN)], WATER_TIN, None, 14, 0.4)
    k.lathe((0, 0, 0), [(11.6, 4, RUST), (11.6, 6, RUST)], RUST, ck.THIN, 14, 0.5)
    k.rod((-14, 0, 24), (-14, 0, 12), 1.6, 1.6, ck.IRON, ck.THIN, 6)
    k.rod((-14, -8, 24), (14, -8, 24), 1.6, 1.6, ck.IRON, ck.THIN, 6)
    k.rod((-14, 8, 24), (14, 8, 24), 1.6, 1.6, ck.IRON, ck.THIN, 6)
    k.rod((9, 0, 10), (21, 0, 22), 2.6, 1.4, WATER_TIN, ck.THIN, 8)


def hq_house(k):
    """The small house the opening starts with: a plastered gable house, its scaffold poles still standing above the eaves.
    Built from its corner at the origin, then moved so its footprint's centre is the origin, as the other pieces are."""
    k.frame = Matrix.Translation((-46, -35, 0))
    k.gable_house(92.0, 70.0, 40.0, 26.0)
    for x, y in ((-92, 0), (0, 0), (-92, 70), (0, 70)):
        k.rod((x, y, 0), (x, y, 66), 1.8, 1.6, WOOD, None, 6)
    for z in (30, 52):
        k.box(-92, 0, -3, 0, z, z + 3, WOOD, None, 0.5)


PIECES = {
    "wall_segment": wall_segment, "wall_corner": wall_corner, "wall_gate": wall_gate,
    "pile_wood": pile_wood, "pile_stone": pile_stone, "pile_dirt": pile_dirt, "pile_water": pile_water,
    "hq_house": hq_house,
}


def raider_clothes():
    """The raiders' clothes: a dark ash-red coat on dark trousers. Set on the figures module, for the raider sheet only."""
    return (ASH_TROUSERS, ASH_RED)
