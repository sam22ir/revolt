"""The modern era's world-map pieces, composed from the user's painted town sprites (no Blender needed).

Writes art/map/<piece>_modern.webp and merges each piece's "centre" and "size" (picture px, 3 px per world px like every map piece) into
data/map-art.json. MapArt picks the _modern piece once the era is modern. Run from apps/godot, after tools/town/key_and_slice.py:

  python3 tools/town/map_pieces.py [piece ...]

Enemy (Ash Legion / Iron Crown) pieces are the same sprites with their blue roofs and trim turned to ash red, so a camp reads as hostile
at a glance and matches the town's palette. Sprites sit on a soft ground patch; the overlay still draws owner rings and level badges.
"""

import colorsys
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SLICED = os.path.join(HERE, "sliced")
GODOT = os.getcwd()
OUT = os.path.join(GODOT, "art", "map")
DATA = os.path.join(GODOT, "data", "map-art.json")
TILE_W, TILE_H = 288, 144  # one world tile (96 x 48) at 3 px per world px

EARTH, PAVED, GRASS, SAND = (150, 138, 104), (170, 166, 150), (120, 150, 70), (176, 158, 112)


def sprite(name, group="buildings"):
    return Image.open(os.path.join(SLICED, group, name + ".png")).convert("RGBA")


def vehicle(name):
    return Image.open(os.path.join(GODOT, "art", "camp_modern", "vehicles", name + ".webp")).convert("RGBA")


def farm():
    return Image.open(os.path.join(GODOT, "art", "camp_modern", "buildings", "farm_1.webp")).convert("RGBA")


def ash(img):
    """Blue roofs, trim and flags become ash red; the rest is pulled a little toward grey."""
    a = np.asarray(img).astype(np.float32) / 255.0
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    mx, mn = a[..., :3].max(-1), a[..., :3].min(-1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    blue = (b >= mx - 1e-4) & (b > r + 0.08) & (b > g - 0.02) & (sat > 0.3)
    grey = (r + g + b) / 3
    out = a.copy()
    red = np.stack([np.minimum(1, grey * 1.1 + 0.28 * sat * (mx)), grey * 0.42, grey * 0.38], -1)
    for i in range(3):
        out[..., i] = np.where(blue, red[..., i], out[..., i])
    # Everything else: a little desaturated and darker (smoke and soot).
    for i in range(3):
        out[..., i] = np.where(blue, out[..., i], (out[..., i] * 0.82 + grey * 0.18) * 0.93)
    out[..., 3] = al
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA")


def patch(canvas, centre, w, colour, alpha=235):
    """A soft isometric ground diamond `w` wide under the piece."""
    h = w // 2
    mask = Image.new("L", canvas.size, 0)
    from PIL import ImageDraw

    d = ImageDraw.Draw(mask)
    cx, cy = centre
    d.polygon([(cx, cy - h // 2), (cx + w // 2, cy), (cx, cy + h // 2), (cx - w // 2, cy)], fill=alpha)
    mask = mask.filter(ImageFilter.GaussianBlur(w * 0.03))
    layer = Image.new("RGBA", canvas.size, colour + (0,))
    layer.putalpha(mask)
    canvas.alpha_composite(layer)


def shadow(canvas, centre, w):
    mask = Image.new("L", canvas.size, 0)
    from PIL import ImageDraw

    cx, cy = centre
    ImageDraw.Draw(mask).ellipse([cx - w * 0.5, cy - w * 0.14, cx + w * 0.5, cy + w * 0.2], fill=70)
    mask = mask.filter(ImageFilter.GaussianBlur(w * 0.06))
    layer = Image.new("RGBA", canvas.size, (30, 24, 14, 0))
    layer.putalpha(mask)
    canvas.alpha_composite(layer)


class Piece:
    """Sprites placed by where their ground centre sits, relative to the piece's footprint centre (picture px, y down)."""

    def __init__(self, k=1.0):
        self.items = []
        self.k = k  # the whole piece is drawn k times as big (the painted sprites are small beside the map's trees)

    def add(self, img, dx, dy, width):
        dx, dy, width = round(dx * self.k), round(dy * self.k), round(width * self.k)
        s = width / img.width
        self.items.append((img.resize((max(1, round(img.width * s)), max(1, round(img.height * s))), Image.LANCZOS), dx, dy))
        return self

    def render(self, ground=None, ground_w=0, name="", extra_dy=0):
        pad = 120
        big = 2600
        canvas = Image.new("RGBA", (big, big), (0, 0, 0, 0))
        c = (big // 2, big // 2)
        if ground:
            patch(canvas, c, round(ground_w * self.k), ground)
        for img, dx, dy in sorted(self.items, key=lambda t: t[2]):
            # The sprite's ground centre is about a fifth of its width above its bottom edge.
            foot = (c[0] + dx, c[1] + dy + round(img.width * 0.2))
            shadow(canvas, (foot[0], foot[1] - round(img.width * 0.2)), img.width * 0.8)
            canvas.alpha_composite(img, (foot[0] - img.width // 2, foot[1] - img.height))
        bbox = canvas.getbbox()
        x0, y0, x1, y1 = bbox[0] - 6, bbox[1] - 6, bbox[2] + 6, bbox[3] + 6
        piece = canvas.crop((x0, y0, x1, y1))
        piece.save(os.path.join(OUT, name + ".webp"), quality=90, method=6)
        return {"centre": [c[0] - x0, c[1] - y0], "size": list(piece.size)}


def base():
    p = Piece(1.1)
    p.add(sprite("house_2"), -190, -40, 190).add(sprite("house_4"), 190, -40, 190)
    p.add(sprite("barracks_a"), 0, -70, 290)
    p.add(sprite("hq"), 0, 20, 430)
    p.add(sprite("gate_hut"), 0, 100, 190)
    return p.render(PAVED, 560, "base_modern")


def outpost():
    p = Piece(1.25)
    p.add(ash(sprite("tent")), -120, -20, 200).add(ash(sprite("gate_hut")), 40, 55, 230)
    p.add(ash(sprite("guard_tower")), 105, -55, 130)
    return p.render(EARTH, 380, "outpost_modern")


def fortified_line():
    p = Piece(1.15)
    p.add(ash(sprite("guard_tower")), -190, -30, 135).add(ash(sprite("guard_tower")), 190, -30, 135)
    p.add(ash(sprite("artillery_post")), -80, 20, 240).add(ash(sprite("missile_site")), 120, 25, 210)
    p.add(ash(sprite("gate_hut")), 0, 85, 190)
    return p.render(EARTH, 520, "fortified_line_modern")


def patrol():
    p = Piece(1.3)
    p.add(ash(vehicle("tank")), -60, 10, 170).add(ash(vehicle("truck")), 70, 30, 150)
    p.add(ash(sprite("tent")), 0, -55, 130)
    return p.render(EARTH, 330, "patrol_modern")


def convoy():
    p = Piece(1.3)
    p.add(ash(vehicle("hauler")), -70, -5, 160).add(ash(vehicle("truck")), 55, 20, 150).add(ash(vehicle("flatbed")), -10, 55, 150)
    return p.render(EARTH, 330, "convoy_modern")


def villages():
    spec = {
        "healers": [("hospital", 0, 15, 270, False), ("tree_8", -120, 35, 70, True)],
        "messengers": [("house_3", -75, 18, 220, False), ("comm_tower", 85, -10, 90, False)],
        "shepherds": [("house_1", -70, -5, 200, False), ("tent", 80, 40, 150, False), ("bush_2", -120, 60, 70, True)],
        "smiths": [("workshop", -10, 10, 250, False), ("oil_pump_1", 100, -45, 110, False)],
        "weavers": [("house_4", -80, 5, 200, False), ("warehouse_blue", 70, 30, 180, False)],
    }
    out = {}
    for kind, items in spec.items():
        p = Piece(1.3)
        for n, dx, dy, w, prop in items:
            p.add(sprite(n, "props" if prop else "buildings"), dx, dy, w)
        out["village_" + kind + "_modern"] = p.render(GRASS, 330, "village_" + kind + "_modern")
    return out


def sites():
    out = {}
    f = farm()
    trees = lambda p: p.add(sprite("tree_3", "props"), -105, -25, 70).add(sprite("bush_9", "props"), 100, 25, 70)
    p = Piece(1.35).add(f, 0, 10, 230)
    out["farmland_1_modern"] = p.render(GRASS, 260, "farmland_1_modern")
    p = trees(Piece(1.35).add(f, 5, 15, 245))
    out["farmland_2_modern"] = p.render(GRASS, 270, "farmland_2_modern")
    p = trees(Piece(1.35).add(f, 5, 15, 260)).add(sprite("water_tower_1"), 112, -20, 70)
    out["farmland_3_modern"] = p.render(GRASS, 290, "farmland_3_modern")
    rock = lambda n, dx, dy, w: (sprite(n, "props"), dx, dy, w)
    p = Piece(1.35).add(*rock("bush_6", 0, 10, 220))
    out["quarry_1_modern"] = p.render(EARTH, 260, "quarry_1_modern")
    p = Piece(1.35).add(*rock("bush_7", -40, 5, 190)).add(sprite("oil_pump_1"), 55, 15, 140)
    out["quarry_2_modern"] = p.render(EARTH, 270, "quarry_2_modern")
    p = Piece(1.35).add(*rock("bush_8", -75, 0, 190)).add(sprite("oil_pump_2"), 65, 20, 140).add(sprite("fuel_tank"), 10, 55, 120)
    out["quarry_3_modern"] = p.render(EARTH, 290, "quarry_3_modern")
    return out


def alliance_hq():
    p = Piece(1.3).add(sprite("depot_internal"), 0, 25, 280).add(sprite("radar_post"), -40, -10, 165).add(sprite("comm_tower"), 100, 0, 55)
    return p.render(PAVED, 330, "alliance_hq_modern")


def frontier_tower():
    p = Piece(1.2).add(sprite("guard_tower"), 0, 5, 150).add(sprite("comm_tower"), 85, 25, 70)
    return p.render(EARTH, 220, "frontier_tower_modern")


def main():
    wanted = set(sys.argv[1:])
    entries = {}
    makers = {
        "base_modern": base, "outpost_modern": outpost, "fortified_line_modern": fortified_line, "patrol_modern": patrol,
        "convoy_modern": convoy, "alliance_hq_modern": alliance_hq, "frontier_tower_modern": frontier_tower,
    }
    for name, fn in makers.items():
        if not wanted or name in wanted:
            entries[name] = fn()
    if not wanted or "villages" in wanted:
        entries.update(villages())
    if not wanted or "sites" in wanted:
        entries.update(sites())
    data = json.load(open(DATA))
    data.update(entries)
    json.dump(data, open(DATA, "w"), indent=1)
    for k, v in entries.items():
        print(k, v["size"], v["centre"])


if __name__ == "__main__":
    main()
