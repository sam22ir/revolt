"""What moves in the camp's land by itself: the boats and the old mill's sails. The painted ground leaves them out (`left_out` in the
camp_plan files) and the game draws them (scripts/base/camp_scenery.gd). Run from apps/godot:

  LAND=island  blender -b -P tools/blender/camp_scenery.py -- [boats] [ferry] [mill]
  LAND=vietnam blender -b -P tools/blender/camp_scenery.py -- [boats] [ferry]

art/camp_<land>/scenery/: boat_<n>.webp, one at its mooring; ferry.webp, the boat that comes and goes, HEADINGS directions in rows of
COLS (0 is to the right of the screen, anticlockwise on the ground); mill.webp, the four sails, the hub in the middle. Where they
belong goes to data/camp-art-<land>.json: "boats", "ferry" and "mill".
"""

import importlib
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
import numpy as np  # noqa: E402

import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_lands  # noqa: E402
import camp_render as cr  # noqa: E402
import figure_parts as parts  # noqa: E402
import figure_pose as fp  # noqa: E402

LAND = cr.LAND
HEADINGS, COLS = 32, 8
# The sheet of the boat that comes and goes is this much smaller than the other pictures: it is many pictures.
FERRY_SCALE = 0.75
UPWARD = Vector((0, 0, 1))


def frame(k, x, y, turn, scale, sunk):
    """Sets a kit at a px point of the picture, `sunk` under the level that stands for the water."""
    k.frame = Matrix.Translation(k.ground(x, y, 0.0) - UPWARD * sunk) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(scale, 4)


def hull(k, boat):
    """One boat, in its own frame."""
    import camp_plan_isla
    props = importlib.import_module({"vietnam": "land_lanrei", "island": "land_isla"}[LAND])
    if boat["kind"] == "sampan":
        props.sampan(k, ck.rgb(boat["cover"]))
    elif boat["kind"] == "sail":
        props.sail(k, ck.rgb(boat["hull"]), ck.rgb(boat["cloth"]))
    else:
        camp_plan_isla.rowboat(k, ck.rgb(boat["hull"]))


def crew(k, boat):
    """Whoever works the boat: the one who poles the sampan, or the one at the tiller."""
    keep = k.frame
    if boat["kind"] == "sampan":
        k.frame = keep @ Matrix.Translation((40, 0, 13)) @ Matrix.Scale(0.62, 4)
        parts.person(k, {"coat": "7a5a3a", "trousers": "dark_wool", "scarf": "cream", "head": "cone", "hem": "short", "carries": "staff"}, fp.pose("Idle", 0.0, 0.5, None), 0.0)
    else:
        k.frame = keep @ Matrix.Translation((-30, 4, 10)) @ Matrix.Scale(0.60, 4)
        parts.person(k, {"coat": "cream", "trousers": "dark_wool", "scarf": "rust", "head": "straw", "hem": "short"}, fp.pose("Sit_Chair_Idle", 0.0, 0.5, None), 0.0)
    k.frame = keep


def afloat(s, mat, kit, rect):
    """A boat with its shade on the water, as a picture with alpha. The water hides what is under its level."""
    x, y, w, h = rect
    sea = ck.Kit(1)
    sea.land([sea.ground(px, py) for px, py in ((x - 400, y + h + 400), (x + w + 400, y + h + 400), (x + w + 400, y - 400), (x - 400, y - 400))], ck.SAND, 0.0)
    things = [cr.add("sea", sea, mat), cr.add("boat", kit, mat)]
    img, ids = cr.shoot(s, rect, cr.FINE)
    for o in things:
        bpy.data.objects.remove(o)
    mask = (ids > 0.5) & (ids < 0.8)
    cover = (camp_ink.near(mask, 2) <= 2).astype(np.float32)
    bare = np.median(img[~mask][:, :3], axis=0)
    dark = np.array([0.05, 0.16, 0.20], np.float32)
    a = np.clip(((bare - img[..., :3]) / np.maximum(bare - dark, 0.05)).mean(-1), 0, 0.6)
    a = camp_ink.blur(a.astype(np.float32), 3)
    a = a * camp_ink.smooth(0.08, 0.2, a) * 0.8
    alpha = np.maximum(cover, a * (1 - cover))
    rgb = img[..., :3] * cover[..., None] + dark * (1 - cover[..., None])
    return camp_ink.shrink(np.dstack([rgb, alpha]).astype(np.float32), cr.SHRINK)


def folder(name):
    return os.path.join(cr.ART, "scenery", name + ".webp")


def boats(s, mat, plan):
    out = []
    for n, boat in enumerate(plan.BOATS):
        k = ck.Kit(40 + n, ck.BODY)
        cx, cy = ck.CENTRE
        frame(k, cx, cy, boat["turn"], boat["scale"], 6.0)
        hull(k, boat)
        rect = cr.bounds(k, 40)
        body, body_rect = cr.trim(afloat(s, mat, k, rect), rect)
        cr.webp(folder("boat_%d" % n), body, 92)
        at = boat["at"]
        out.append({"body": [body_rect[0] - cx + at[0], body_rect[1] - cy + at[1], body_rect[2], body_rect[3]], "at": list(at)})
        print("BOAT", n, out[-1], flush=True)
    cr.manifest("boats", out)


def ferry(s, mat, plan):
    boat = dict(plan.BOATS[0])
    if LAND == "island":
        boat.update({"hull": "e0ab46", "cloth": "f6efdc"})
    size = (300, 250) if LAND == "island" else (260, 250)
    foot = (size[0] / 2, size[1] * (0.68 if LAND == "island" else 0.7))
    cells = []
    for h in range(HEADINGS):
        k = ck.Kit(71, ck.BODY)
        cx, cy = ck.CENTRE
        # Screen right is the ground's 45 degrees. The sampan's oar is at its x end, so it goes the other way; the sail boat's bow is there.
        frame(k, cx, cy, 45 + 360 / HEADINGS * h + (180 if boat["kind"] == "sampan" else 0), boat["scale"] * 1.05, 6.0)
        hull(k, boat)
        crew(k, boat)
        cells.append(afloat(s, mat, k, (cx - foot[0], cy - foot[1], size[0], size[1])))
        print("FERRY", h, flush=True)
    c = np.stack(cells)
    seen = np.argwhere(c[..., 3].max(0) > 0.01)
    (y0, x0), (y1, x1) = np.maximum(seen.min(0) - 2, 0), seen.max(0) + 3
    c = c[:, y0:y1, x0:x1]
    rows = HEADINGS // COLS
    ch, cw = (int(v * FERRY_SCALE) for v in c.shape[1:3])
    small = [cr.resize(np.dstack([v[..., :3] * v[..., 3:], v[..., 3]]), cw, ch) for v in c]
    c = np.stack([np.dstack([v[..., :3] / np.maximum(v[..., 3:], 1e-4), v[..., 3]]) for v in small])
    sheet = c.reshape(rows, COLS, ch, cw, 4).transpose(0, 2, 1, 3, 4).reshape(rows * ch, COLS * cw, 4)
    cr.webp(folder("ferry"), sheet, 90)
    cr.manifest("ferry", {"cell": [int(cw), int(ch)], "foot": [round((foot[0] * cr.OUT - float(x0)) * FERRY_SCALE, 1), round((foot[1] * cr.OUT - float(y0)) * FERRY_SCALE, 1)], "scale": FERRY_SCALE, "headings": HEADINGS, "cols": COLS})
    print("SHEET", sheet.shape, "%.1f MB" % (sheet.size / 1e6), flush=True)


def mill(s, mat, plan):
    """The sails as they stand at rest. The plane they turn in faces the viewer from 30 degrees below, so the game squeezes the turning
    picture by that much (camp_scenery.gd)."""
    x, y, z = plan.MILL
    k = ck.Kit(5, ck.BODY)
    cx, cy = ck.CENTRE
    plan.sails(k, k.ground(cx, cy, 0.0))
    cr.add("mill", k, mat)
    side = 330
    img, ids = cr.shoot(s, (cx - side / 2, cy - side / 2, side, side), cr.FINE)
    cr.webp(folder("mill"), camp_ink.shrink(img, cr.SHRINK), 92)
    hub = cr.painting_px(plan.mill_hub(ck.Kit(1).ground(x, y, z)))
    cr.manifest("mill", {"hub": [round(v, 1) for v in hub], "side": side})
    print("MILL", hub, flush=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    plan = importlib.import_module({"vietnam": "camp_plan_lanrei", "island": "camp_plan_isla"}[LAND])
    s, mat = cr.setup(), cr.material()
    for name in args or (["boats", "ferry"] + (["mill"] if LAND == "island" else [])):
        {"boats": boats, "ferry": ferry, "mill": mill}[name](s, mat, plan)


if __name__ == "__main__":
    main()
