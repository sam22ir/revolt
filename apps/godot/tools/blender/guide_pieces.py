"""The guided opening's one Blender picture: the small house the opening starts with, which falls in when it is turned into the
command post. The wall is the painted sandbag row already on the base, the piles are the camp's own stills, and the raiders are
the camp's porter sheet recoloured in the game, so nothing else is modelled here. Built in painting px at the camp's origin.
"""

from mathutils import Matrix

import camp_kit as ck

WOOD = ck.rgb("7a5a40")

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
    "hq_house": hq_house,
}
