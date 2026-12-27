"""The ground of the battle picture (art/battle/field.webp): a pass in the same mountains as the camp, made with the camp's own land tools
(camp_valley.py, camp_dress.py) from its own levels. Run from apps/godot:

  blender -b -P tools/blender/battle_field.py              the picture (768 x 1336 world units at 1.5 px each)
  DRAFT=1 blender -b -P tools/blender/battle_field.py      a rough one in a tenth of the time
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import camp_dress as cd  # noqa: E402
import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402
import camp_valley as cv  # noqa: E402
from camp_terrain import HQ, LOW, MID, ROAD, SHELF, YARD  # noqa: E402

# The floor of the pass is at the yard's height. Behind it a wall of rock, a shoulder on each side, and in front the land falls away.
cv.LEVELS = [
    (LOW, [(-200, 2990), (400, 3000), (900, 2980), (1720, 3000), (1720, 2300), (-200, 2300)], 0.34),
    (ROAD, [(-200, 2330), (120, 2390), (380, 2360), (640, 2440), (900, 2400), (1180, 2470), (1450, 2410), (1720, 2440), (1720, 1700), (-200, 1700)], 0.34),
    (YARD, [(-200, 2030), (90, 2070), (300, 2040), (520, 2110), (760, 2090), (980, 2140), (1200, 2085), (1420, 2110), (1720, 2060), (1720, 700), (-200, 700)], 0.36),
    (SHELF, [(-200, 1330), (40, 1300), (150, 1210), (230, 1090), (250, 960), (190, 800), (-200, 700)], 0.32),
    (MID, [(1200, 700), (1250, 860), (1330, 980), (1440, 1060), (1720, 1130), (1720, 560), (1300, 560)], 0.32),
    (HQ, [(-200, 560), (100, 600), (330, 560), (520, 610), (740, 580), (900, 600), (1100, 540), (1300, 560), (1720, 520), (1720, 100), (-200, 100)], 0.32),
]
cv.PATHS, cv.STREAM, cv.POOLS, cv.TRACKS = [], [], [], []
cv.WORN = [(760, 1640, YARD, 640, 190), (300, 1500, YARD, 220, 110), (1240, 1520, YARD, 240, 110)]
# The road through the pass, where they meet.
cv.ROAD = YARD
cv.ROAD_LINE = [(-250, 1760), (100, 1716), (420, 1690), (760, 1700), (1100, 1660), (1420, 1600), (1800, 1560)]


def dress(land):
    k = ck.Kit(9)
    cd.grow(land, k)
    for x, y, z, h in ((120, 1080, SHELF, 250), (40, 1190, SHELF, 220), (190, 960, SHELF, 210), (1470, 900, MID, 240), (1390, 830, MID, 200), (1540, 1010, MID, 230),
                       (330, 520, HQ, 230), (470, 470, HQ, 260), (980, 500, HQ, 240), (1180, 470, HQ, 220), (90, 2290, ROAD, 260), (1400, 2330, ROAD, 280), (1520, 2260, ROAD, 240)):
        cd.cedar(k, land.at(x, y, z), h)
    for x, y, h in ((330, 1260, 130), (1130, 1230, 120)):
        cd.olive(k, land.at(x, y, YARD), h)
    # Cover: boulders along both sides of the road.
    for x, y, s in ((210, 1450, 70), (300, 1420, 46), (1290, 1400, 74), (1380, 1440, 50), (90, 1900, 64), (470, 1980, 58), (560, 2010, 40), (1080, 2030, 62), (1180, 2010, 42), (1470, 1860, 70), (760, 1330, 54), (840, 1310, 36)):
        k.rock(land.at(x, y, YARD) + cd.UPWARD * s * 0.25, (s * 1.6, s * 1.3, s), upright=0.4, col=ck.rgb("c7a076"), cuts=9)
    for x, y in ((180, 2200), (1240, 2230), (660, 1290), (1060, 1300), (420, 2220)):
        cd.bush(k, land.at(x, y, ROAD if y > 2100 else YARD), 24, ck.rgb("7f8f55"))
    return k


def main():
    s, mat = cr.setup(), cr.material()
    land = cv.land()
    land.mesh(mat)
    cr.add("dress", dress(land), mat)
    import numpy as np
    rows, step = [], 688
    for y in range(0, 2752, step):
        rect = (0, y, 1536, step)
        img, _ = cr.shoot(s, rect, cr.FINE)
        img = cr.over(img, cr.sky(rect, cr.FINE))
        rows.append(camp_ink.shrink(img, cr.SHRINK)[..., :3])
        print("ROW", y, flush=True)
    img = np.concatenate(rows)
    h, w = 2064, 1152
    # The last rows look past the edge of the land.
    img = cr.resize(img, w, h)[:2004]
    out = os.path.join(os.getcwd(), "art", "battle")
    os.makedirs(out, exist_ok=True)
    cr.webp(os.path.join(out, "field.webp"), img, 90)
    print("FIELD", img.shape, flush=True)


if __name__ == "__main__":
    main()
