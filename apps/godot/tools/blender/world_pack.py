"""Renders the world map's props and places one by one, and packs the props into the game's atlas (see world_render.py)."""

import json
import os

import numpy as np

import camp_ink
import camp_kit as ck
import camp_render as cr
import world_land as wl
import world_props

# LAND=vietnam or LAND=island draws another land's pictures of the same things (land_lanrei.py, land_isla.py).
LAND = os.environ.get("LAND", "")
# Each land's own pictures; tools/pack_lands.py puts the three together for the game.
ART = os.path.join(os.getcwd(), "tools", "blender", "world_lands", LAND or "algeria")
WORK = os.environ.get("WORK", "/tmp/world-pieces" + ("-" + LAND if LAND else ""))
# Picture px per map px.
PX = 3
# The fortresses are so large that fewer do.
COARSE = {"fortress": 2, "fortress_free": 2}
# An alliance's buildings stand larger than their scale, so a phone shows which is which.
LARGER = {"ally": 1.3}
QUICK = bool(os.environ.get("DRAFT"))
SHEET = 2048


def land():
    """The module of the land being drawn, or None for the first one."""
    if LAND == "vietnam":
        import land_lanrei
        return land_lanrei
    if LAND == "island":
        import land_isla
        return land_isla
    return None


def places():
    """Every place that is a picture of its own: the country's, the army's posts by size, the camps by level, the sights, the alliance's village."""
    if land() is not None:
        return land().PLACES
    import world_alliance
    import world_fortress
    import world_places
    import world_posts
    import world_sights
    return {**world_places.PLACES, **world_posts.POSTS, **world_sights.SIGHTS, **world_fortress.FORTRESS, **world_alliance.ALLIANCE}


def everything():
    out = dict(world_props.PROPS)
    if land() is not None:
        out = {n: b for n, b in {**out, **land().props()}.items() if n.rsplit("_", 1)[0] not in ("khaima", "caravan")}
    try:
        out.update(places())
    except ImportError:
        pass
    return out


def render(s, mat, name, build):
    """One thing on its own, trimmed: the picture and the px of it where the thing's middle stands on the ground."""
    kit = ck.Kit(sum(ord(c) * (i + 3) for i, c in enumerate(name)), ck.BODY)
    build(kit)
    rect = cr.bounds(kit, 26 if name in world_props.PROPS else 120)
    px = COARSE.get(name, PX)
    scale, shrink = (px / wl.WORLD, 1) if QUICK else (2 * px / wl.WORLD, 2)
    img = cr.sprite(s, mat, kit, rect, scale, shrink, 0.95 * world_props.INK.get(name.rsplit("_", 1)[0], 1.0))
    full = np.argwhere(img[..., 3] > 0.03)
    (y0, x0), (y1, x1) = full.min(0), full.max(0) + 1
    foot = [(ck.CENTRE[0] - rect[0]) * px / wl.WORLD - float(x0), (ck.CENTRE[1] - rect[1]) * px / wl.WORLD - float(y0)]
    return img[y0:y1, x0:x1], foot


def make_pieces(args):
    every = everything()
    s, mat = cr.setup(), cr.material()
    os.makedirs(WORK, exist_ok=True)
    names = [n for n in every if not args or any(n == a or n.startswith(a + "_") for a in args)]
    for name in names:
        img, foot = render(s, mat, name, every[name])
        np.savez_compressed(os.path.join(WORK, name + ".npz"), img=(np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), foot=np.array(foot))
        print("PIECE", name, img.shape[1], img.shape[0], flush=True)


def load(name):
    f = np.load(os.path.join(WORK, name + ".npz"))
    return f["img"], [float(v) for v in f["foot"]]


def look(args):
    """Rows of rendered pieces on the map's own grounds, to look at."""
    out, names = args[0], []
    for a in args[1:]:
        names += [n for n in everything() if n == a or n.startswith(a + "_")]
    wide = 1500
    rows, row, x = [], [], 0
    for n in names:
        img, _ = load(n)
        if x + img.shape[1] > wide and row:
            rows.append(row)
            row, x = [], 0
        row.append(img)
        x += img.shape[1] + 6
    rows.append(row)
    height = sum(max(i.shape[0] for i in r) + 8 for r in rows)
    grounds = cr.load(os.path.join(ART, "grounds.webp"))[..., :3]
    n = grounds.shape[1]
    tile = grounds[n:2 * n]
    sheet = np.tile(tile, (height // n + 1, wide // n + 1, 1))[:height, :wide].copy()
    y = 0
    for r in rows:
        h, x = max(i.shape[0] for i in r), 0
        for i in r:
            w = min(i.shape[1], wide - x)
            part = i[:, :w].astype(np.float32) / 255
            at = sheet[y + h - i.shape[0]:y + h, x:x + w]
            at[:] = at * (1 - part[..., 3:]) + part[..., :3] * part[..., 3:]
            x += i.shape[1] + 6
        y += h + 8
    camp_ink.write(out, sheet)


def pack(args):
    """The props in one atlas (shelves, tallest first) with data/world-art.json; the places each in a file."""
    path = os.path.join(ART, "world-art.json")
    names = [n for n in world_props.PROPS if os.path.exists(os.path.join(WORK, n + ".npz"))]
    if names:
        parts = {n: load(n) for n in names}
        order = sorted(names, key=lambda n: -parts[n][0].shape[0])
        x = y = shelf = 0
        spots = {}
        for n in order:
            h, w = parts[n][0].shape[:2]
            if x + w + 4 > SHEET:
                x, y, shelf = 0, y + shelf + 4, 0
            spots[n] = (x, y)
            x += w + 4
            shelf = max(shelf, h)
        sheet = np.zeros((y + shelf, SHEET, 4), np.float32)
        frames = {}
        for n in names:
            img, foot = parts[n]
            px, py = spots[n]
            sheet[py:py + img.shape[0], px:px + img.shape[1]] = img.astype(np.float32) / 255
            frames[n] = {"x": px, "y": py, "w": img.shape[1], "h": img.shape[0], "ax": round(foot[0], 1), "ay": round(foot[1], 1)}
        cr.webp(os.path.join(ART, "props.webp"), sheet, 90)
        json.dump({"px": PX, "w": SHEET, "h": int(sheet.shape[0]), "frames": frames}, open(path, "w"), indent=1, sort_keys=True)
        print("ATLAS", sheet.shape[1], sheet.shape[0], len(names), flush=True)
    # The places, each in a file, beside the later era's (which other tools draw, at 3 px).
    path = os.path.join(os.getcwd(), "data", "map-art.json")
    data = json.load(open(path))
    for n in places():
        if os.path.exists(os.path.join(WORK, n + ".npz")):
            img, foot = load(n)
            own = n + ("_" + LAND if LAND else "")
            cr.webp(os.path.join(os.getcwd(), "art", "map", own + ".webp"), img.astype(np.float32) / 255, 92)
            data[own] = {"centre": [round(foot[0], 1), round(foot[1], 1)], "size": [img.shape[1], img.shape[0]], "px": round(COARSE.get(n, PX) / LARGER.get(n.split("_")[0], 1.0), 3)}
            print("PLACE", n, flush=True)
    json.dump(data, open(path, "w"), indent=1, sort_keys=True)
