"""Builds the modern base's pictures from the sliced town sprites (run key_and_slice.py first). Run from apps/godot:

  python3 tools/town/compose_town.py [preview.png]

Writes art/camp_modern/{ground.webp, buildings/<id>_1.webp, <id>_1_shade.webp, <id>_scaffold.webp, cards/<id>_1.webp} and
data/camp-art-modern.json. Everything is in painting px of one WORLD_PX canvas (world units = half). The ground is the walled town
pasted on a desert backdrop, with the decoration (airfield, houses, gate hut...) baked in; the game's buildings are separate
sprites so they can be tapped and drawn over each other. Sprite sheets are the player's own art (tools/town/src).
"""

import json
import os
import random
import sys

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as ndi

OUT = os.path.join(os.getcwd(), "art", "camp_modern")
TOWN = os.path.join(os.getcwd(), "tools", "town", "sliced")
DATA = os.path.join(os.getcwd(), "data", "camp-art-modern.json")
OLD_FARM = os.path.join(os.getcwd(), "tools", "town", "farm_blender.png")
WORLD_PX = (1760, 1320)  # painting px; the pictures have K times as many pixels (1.5 px per painting px, as the liberation camp)
K = 1.5
HS = 2752 / 1536  # the buildings sheet is this much bigger than the first one the town art was placed for
GROUND_OFFSET = (0, 16)  # where the keyed ground picture starts on the player's original image (tools/town/key_and_slice.py)
# Where things stand, as (x, y) on a half-size view of the ground picture (its px / 2); the foot is the middle of the bottom edge.
# id: (sprite or group name, foot point, scale).
BUILDINGS = {
    "hq": ("hq", (625, 462), 0.8),
    "watchtower": ("radar_post", (760, 222), 0.74),
    "hero_hall": ("garage", (515, 185), 0.74),
    "armory": ("depot_internal", (470, 372), 0.74),
    "academy": ("science", (830, 375), 0.76),
    "barracks": ("barracks_a", (300, 410), 0.72),
    "infirmary": ("hospital", (1000, 490), 0.76),
    "treasury": ("warehouse_blue", (460, 535), 0.72),
    "farm": ("farm", (220, 548), 0.5),
    "oil_depot": ("@oil", (400, 690), 0.6),
    "well": ("@water", (910, 685), 0.66),
}
# Baked into the ground: name, foot point, scale.
DECOR = [
    ("airfield", (350, 255), 0.8),
    ("house_1", (165, 305), 0.62),
    ("house_2", (255, 300), 0.62),
    ("house_3", (120, 430), 0.62),
    ("house_4", (215, 440), 0.62),
    ("gate_hut", (700, 705), 0.62),
    ("depot_external", (1050, 340), 0.6),
    ("missile_site", (610, 108), 0.5),
]


def load(name, sub="buildings"):
    return Image.open(os.path.join(TOWN, sub, name + ".png")).convert("RGBA")


def scaled(im, s):
    return im if s == 1.0 else im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)


def group(kind):
    """A few small sprites standing together make one building (the oil pumps with their tank, the water towers with theirs)."""
    if kind == "@oil":
        parts = [("oil_pump_1", 0), ("oil_pump_2", 110 * HS), ("oil_pump_3", 220 * HS), ("fuel_tank", 330 * HS)]
    else:
        parts = [("water_tower_1", 0), ("water_tower_2", 90 * HS), ("water_tower_3", 180 * HS), ("water_tank", 260 * HS)]
    ims = [(load(n), x) for n, x in parts]
    ims = [(im, int(x)) for im, x in ims]
    w = max(x + im.width for im, x in ims)
    h = max(im.height for im, _ in ims)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for im, x in ims:
        out.alpha_composite(im, (x, h - im.height))
    return out


def sprite(name):
    if name.startswith("@"):
        return group(name)
    if name == "farm":
        return Image.open(OLD_FARM).convert("RGBA")
    return load(name)


def sprite_at(name, s):
    """The sprite at placement scale `s`, in canvas pixels. Sheet sprites are HS times bigger than the ones `s` was set for."""
    im = sprite(name)
    return scaled(im, s * K * (1.0 if name == "farm" else 1.0 / HS))


def pasted(canvas, im, foot):
    """Pastes `im` with the middle of its bottom edge at `foot` (canvas px); returns the box it covers."""
    x, y = round(foot[0] - im.width / 2), round(foot[1] - im.height)
    canvas.alpha_composite(im, (x, y))
    return (x, y, im.width, im.height)


def backdrop(ground, rng):
    """Dry desert round the walls: noise tinted from the town's own colours, pines and rocks from the props sheet."""
    w, h = int(WORLD_PX[0] * K), int(WORLD_PX[1] * K)
    base = np.zeros((h, w, 3), np.float32)
    n1 = np.asarray(Image.fromarray((rng.random((int(h / (40 * K)) + 2, int(w / (40 * K)) + 2)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(np.float32) / 255
    n2 = np.asarray(Image.fromarray((rng.random((int(h / (8 * K)) + 2, int(w / (8 * K)) + 2)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(np.float32) / 255
    sand, dry, grass = np.array([204, 146, 74]), np.array([186, 128, 62]), np.array([128, 130, 62])
    t = np.clip(n1 * 1.2 - 0.1, 0, 1)[..., None]
    base = sand * (1 - t) + dry * t
    g = (np.clip((n1 - 0.62) * 4, 0, 1) * 0.5)[..., None]
    base = base * (1 - g) + grass * g
    base *= (0.94 + 0.12 * n2)[..., None]
    img = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).convert("RGBA")
    return img


def scatter(canvas, mask, rng):
    """Trees and rocks on the open ground (outside the town picture), back to front."""
    props = sorted(os.listdir(os.path.join(TOWN, "props")))
    trees = [Image.open(os.path.join(TOWN, "props", p)).convert("RGBA") for p in props if p.startswith("tree_")]
    bushes = [Image.open(os.path.join(TOWN, "props", p)).convert("RGBA") for p in props if p.startswith("bush_")]
    pts = []
    w, h = int(WORLD_PX[0] * K), int(WORLD_PX[1] * K)
    for _ in range(150):
        x, y = rng.integers(int(20 * K), w - int(20 * K)), rng.integers(int(40 * K), h - 5)
        if mask[min(h - 1, y), x]:
            continue
        pts.append((x, y))
    pts.sort(key=lambda p: p[1])
    for x, y in pts:
        pool = trees if rng.random() < 0.75 else bushes
        im = pool[int(rng.integers(len(pool)))]
        s = float(rng.uniform(0.55, 0.85)) * K
        canvas.alpha_composite(scaled(im, s), (int(x - im.width * s / 2), int(y - im.height * s)))


def hull(points):
    pts = sorted(set(points))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def main():
    preview = sys.argv[1] if len(sys.argv) > 1 else None
    rng = np.random.default_rng(5)
    ground = Image.open(os.path.join(TOWN, "ground.png")).convert("RGBA")
    # The town's ragged edge is softened so it melts into the desert.
    a = ground.getchannel("A").filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(9))
    fade = np.ones(np.asarray(a).shape, np.float32)
    fade[-70:] = np.linspace(1, 0, 70)[:, None]  # the road is cut flat at the bottom: let it fade into the desert
    ground.putalpha(Image.fromarray((np.asarray(a) * fade).astype(np.uint8)))
    # The ground is placed as it is (3 px per world unit already); it sits a little above the middle of the canvas.
    at = ((round(WORLD_PX[0] * K) - ground.width) // 2, (round(WORLD_PX[1] * K) - ground.height) // 2 - 20)

    def spot(v):
        return (at[0] + v[0] * 2 - GROUND_OFFSET[0], at[1] + v[1] * 2 - GROUND_OFFSET[1])

    canvas = backdrop(ground, rng)
    mask = np.zeros((canvas.height, canvas.width), bool)
    ga = np.asarray(ground.getchannel("A")) > 8
    mask[at[1] : at[1] + ga.shape[0], at[0] : at[0] + ga.shape[1]] = ga
    mask = ndi.binary_dilation(mask, iterations=int(14 * K))
    scatter(canvas, mask, rng)
    canvas.alpha_composite(ground, at)
    for name, foot, s in DECOR:
        pasted(canvas, sprite_at(name, s), spot(foot))
    os.makedirs(os.path.join(OUT, "buildings"), exist_ok=True)
    os.makedirs(os.path.join(OUT, "cards"), exist_ok=True)
    canvas.convert("RGB").save(os.path.join(OUT, "ground.webp"), quality=88, method=6)
    data = {}
    sheet = canvas.copy()
    order = sorted(BUILDINGS, key=lambda i: BUILDINGS[i][1][1])
    for bid in order:
        name, foot, s = BUILDINGS[bid]
        im = sprite_at(name, s)
        box = pasted(sheet, im, spot(foot))
        x0, y0, w, h = box
        alpha = np.asarray(im.getchannel("A"))
        im.save(os.path.join(OUT, "buildings", f"{bid}_1.webp"), quality=92, method=6)
        # Tap outline: the hull of the solid part, thin masts and flags opened away.
        solid = Image.fromarray(((alpha > 120) * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(9))
        ys, xs = np.nonzero(np.asarray(solid) > 0)
        pts = list(zip((xs[::5] + x0).tolist(), (ys[::5] + y0).tolist()))
        poly = hull(pts)
        cx, by = x0 + w / 2, y0 + h
        dx, dy = w * 0.36, min(h * 0.18, w * 0.16)
        base = [[cx - dx, by - dy - 6], [cx, by - 4], [cx + dx, by - dy - 6]]
        r = lambda v: round(float(v) / K, 1)  # noqa: E731  (the data is in painting px)
        data[f"{bid}_1"] = {
            "base": [[r(p[0]), r(p[1])] for p in base],
            "body": [r(x0), r(y0), r(w), r(h)],
            "outline": [[r(px), r(py)] for px, py in poly],
            "shade": [r(cx) - 2, r(by) - 4, 4, 4],
        }
        if bid == "farm":
            data["farm_1"]["chimney"] = [r(x0 + w * 0.3), r(y0 + h * 0.15)]
        Image.new("RGBA", (4, 4), (0, 0, 0, 0)).save(os.path.join(OUT, "buildings", f"{bid}_1_shade.webp"), lossless=True)
        arr = np.asarray(im).astype(np.float32)
        stripe = ((np.add.outer(np.arange(arr.shape[0]), np.arange(arr.shape[1])) // 7) % 2).astype(np.float32)
        arr[..., :3] = arr[..., :3] * (0.55 + 0.25 * stripe[..., None]) + np.array([40, 34, 10]) * (1 - stripe[..., None]) * 0.4
        Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "buildings", f"{bid}_scaffold.webp"), quality=90, method=6)
        data[f"{bid}_scaffold"] = {"body": [r(x0), r(y0), r(w), r(h)]}
        side = max(w, h) + 40
        card = Image.new("RGBA", (side, side), (34, 44, 62, 255))
        card.alpha_composite(im, ((side - w) // 2, (side - h) // 2 + 6))
        card.resize((384, 384), Image.LANCZOS).convert("RGB").save(os.path.join(OUT, "cards", f"{bid}_1.webp"), quality=90, method=6)
    json.dump(data, open(DATA, "w"), separators=(",", ":"))
    if preview:
        sheet.convert("RGB").resize((WORLD_PX[0] // 2, WORLD_PX[1] // 2), Image.LANCZOS).save(preview)
    print("done", len(data))


if __name__ == "__main__":
    main()
