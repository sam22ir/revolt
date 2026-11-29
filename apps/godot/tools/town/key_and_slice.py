"""Keys the magenta background out of the walled-town art sheets and slices them (the ground, the props sheet, the high-res buildings sheet).
Run from apps/godot:  python3 tools/town/key_and_slice.py
Reads tools/town/src/{ground.png,props.png,buildings-hires.jpg}, writes tools/town/sliced/{ground.png, buildings/<name>.png, props/<name>.png}
and tools/town/sliced/town-sprites.json (each sprite's size and the foot point = bottom centre of its opaque part).
"""

import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "src")
OUT = os.path.join(os.getcwd(), "tools", "town", "sliced")
KEY = np.array([251, 3, 253], np.float32)


def key_out(img):
    """Returns an RGBA array: the magenta that touches the picture's border (or a sprite's gaps) becomes transparent, edges are
    feathered and de-fringed, and stray magenta tints inside (pink rock, purple lattice) are pulled back to neutral."""
    rgb = np.asarray(img.convert("RGB")).astype(np.float32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    magenta = np.minimum(r, b) - g
    dist = np.sqrt(((rgb - KEY) ** 2).sum(-1))
    cand = (dist < 110) | ((magenta > 120) & (np.abs(r - b) < 70))
    # Background is the candidate regions that connect to the border OR are large (sheet gaps); small enclosed blobs stay content.
    lab, n = ndi.label(cand)
    sizes = ndi.sum(cand, lab, index=np.arange(1, n + 1))
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]])).tolist()) - {0}
    keep = np.zeros(n + 1, bool)
    for i in range(1, n + 1):
        if i in border or sizes[i - 1] > 400:
            keep[i] = True
    bg = keep[lab]
    # Feather: pixels within 2 px of the background get alpha from how magenta they are.
    near = ndi.binary_dilation(bg, iterations=3) & ~bg
    alpha = np.ones(bg.shape, np.float32)
    alpha[bg] = 0.0
    soft = np.clip(1.0 - (magenta - 30.0) / 150.0, 0.0, 1.0)
    alpha[near] = np.minimum(alpha[near], soft[near])
    # Erode the opaque edge by a pixel where it is still tinted.
    edge = ndi.binary_dilation(bg, iterations=1) & ~bg
    alpha[edge] = np.minimum(alpha[edge], 0.6)
    # De-spill: magenta tint (red and blue both above green) is pulled to the green level, strongest near the edge.
    spill = np.clip(np.minimum(r, b) - g, 0, None)
    w = np.where(near | edge, 1.0, np.clip((spill - 25.0) / 80.0, 0.0, 0.85))
    pull = spill * w
    r2, b2 = r - pull * (r >= b) - pull * 0.0, b - pull * (b > r)
    # Also reduce both channels a little so purple becomes steel grey rather than blue-only.
    r2 = np.where(spill > 25, np.minimum(r2, g + 0.1 * spill), r2)
    b2 = np.where(spill > 25, np.minimum(b2, g + 0.1 * spill), b2)
    out = np.stack([np.clip(r2, 0, 255), g, np.clip(b2, 0, 255), alpha * 255.0], -1).astype(np.uint8)
    return out


def components(alpha, grow):
    mask = alpha > 40
    lab, n = ndi.label(ndi.binary_dilation(mask, iterations=grow))
    boxes = ndi.find_objects(lab)
    return lab, boxes


def slice_sheet(arr, grow, min_area, names, outdir, data):
    lab, boxes = components(arr[..., 3], grow)
    items = []
    for i, sl in enumerate(boxes, 1):
        if sl is None:
            continue
        h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if h * w < min_area:
            continue
        items.append((sl[0].start, sl[1].start, sl, i))
    # Reading order: rows by the box's vertical centre (with a tolerance), then left to right.
    items.sort(key=lambda t: (round((t[2][0].start + t[2][0].stop) / 2 / 150), t[1]))
    os.makedirs(outdir, exist_ok=True)
    print(os.path.basename(outdir), "found", len(items), "sprites (names given:", len(names), ")")
    for k, (_, _, sl, i) in enumerate(items):
        name = names[k] if k < len(names) else f"extra_{k:02d}"
        crop = arr[sl].copy()
        own = (lab[sl] == i)
        crop[..., 3] = np.where(ndi.binary_dilation(own, iterations=2), crop[..., 3], 0)
        ys, xs = np.nonzero(crop[..., 3] > 40)
        if len(xs) == 0:
            continue
        crop = crop[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1]
        Image.fromarray(crop, "RGBA").save(os.path.join(outdir, f"{name}.png"), optimize=True)
        data[name] = {"size": [crop.shape[1], crop.shape[0]], "sheet_box": [int(sl[1].start + xs.min()), int(sl[0].start + ys.min())]}
    return items


def slice_rows(arr, grow, counts, names, outdir, data, min_area=6000):
    """Sprites are the separate blobs of the keyed sheet; they are read in rows of `counts` sprites, each row left to right."""
    lab, n = ndi.label(ndi.binary_dilation(arr[..., 3] > 40, iterations=grow))
    items = []
    for i, sl in enumerate(ndi.find_objects(lab), 1):
        h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if (lab[sl] == i).sum() < min_area:
            continue
        items.append(((sl[0].start + sl[0].stop) / 2, sl[1].start, sl, i))
    items.sort(key=lambda t: t[0])
    assert len(items) == sum(counts), (len(items), sum(counts))
    ordered, k = [], 0
    for c in counts:
        ordered += sorted(items[k : k + c], key=lambda t: t[1])
        k += c
    os.makedirs(outdir, exist_ok=True)
    for name, (_, _, sl, i) in zip(names, ordered):
        crop = arr[sl].copy()
        own = ndi.binary_dilation(lab[sl] == i, iterations=3)
        crop[..., 3] = np.where(own, crop[..., 3], 0)
        ys, xs = np.nonzero(crop[..., 3] > 40)
        crop = crop[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1]
        Image.fromarray(crop, "RGBA").save(os.path.join(outdir, f"{name}.png"), optimize=True)
        data[name] = {"size": [crop.shape[1], crop.shape[0]]}
    print(os.path.basename(outdir), "sliced", len(ordered), "sprites from blobs")


# Where each sprite sits on the high-res sheet (x0, x1, y0, y1 on a 1376 px wide view of it; the sheet is twice that). Some sprites
# touch their neighbours, so each is cut from its own box and only its biggest blob is kept.
RECTS = {
    "hq": (5, 310, 0, 238), "factory_a": (315, 580, 0, 238), "missile_factory": (585, 835, 0, 238), "science": (840, 1085, 0, 238), "hospital": (1090, 1376, 0, 238),
    "barracks_a": (10, 325, 232, 375), "garage": (330, 585, 222, 375), "airfield": (590, 850, 205, 375), "depot_internal": (850, 1100, 222, 375), "depot_external": (1105, 1376, 222, 375),
    "oil_pump_1": (20, 175, 360, 488), "oil_pump_2": (180, 340, 366, 488), "oil_pump_3": (345, 510, 355, 488),
    "water_tower_1": (550, 645, 370, 500), "water_tower_2": (655, 755, 370, 500), "water_tower_3": (765, 865, 370, 500),
    "water_tank": (895, 1120, 374, 515), "fuel_tank": (1135, 1376, 374, 515),
    "guard_tower": (25, 165, 487, 650), "artillery_post": (205, 425, 490, 650), "missile_site": (480, 690, 480, 650),
    "radar_post": (740, 930, 495, 650), "comm_tower": (985, 1095, 507, 650), "gate_hut": (1135, 1376, 500, 650),
    "house_1": (5, 190, 638, 768), "house_2": (195, 370, 638, 768), "house_3": (375, 555, 638, 768), "house_4": (560, 735, 638, 768),
    "warehouse_blue": (740, 965, 638, 768), "workshop": (975, 1150, 646, 768), "tent": (1160, 1376, 638, 768),
}


def slice_rects(arr, outdir, data):
    os.makedirs(outdir, exist_ok=True)
    for name, (x0, x1, y0, y1) in RECTS.items():
        crop = arr[y0 * 2 : y1 * 2, x0 * 2 : x1 * 2].copy()
        solid = ndi.binary_erosion(crop[..., 3] > 220, iterations=3)
        lab, n = ndi.label(solid)
        sizes = ndi.sum(solid, lab, range(1, n + 1))
        big = 1 + int(np.argmax(sizes))
        # Every pixel goes to the nearest solid blob; only the biggest blob's pixels stay (a neighbour's overhang goes with it).
        _, (iy, ix) = ndi.distance_transform_edt(lab == 0, return_indices=True)
        crop[..., 3] = np.where(lab[iy, ix] == big, crop[..., 3], 0)
        ys, xs = np.nonzero(crop[..., 3] > 40)
        crop = crop[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1]
        Image.fromarray(crop, "RGBA").save(os.path.join(outdir, f"{name}.png"), optimize=True)
        data[name] = {"size": [crop.shape[1], crop.shape[0]]}
    print(os.path.basename(outdir), "sliced", len(RECTS), "sprites from boxes")


def slice_bands(arr, bands, gap, names, outdir, data, min_w=30):
    """Sheets are laid out in rows: for each row band (y0, y1) the sprites are the runs of columns with content, split by gaps >= gap px."""
    os.makedirs(outdir, exist_ok=True)
    k = 0
    for y0, y1, *g in bands:
        gap_ = g[0] if g else gap
        band = arr[y0:y1, :, 3] > 40
        cols = band.any(0)
        runs, start = [], None
        for x in range(len(cols) + 1):
            on = x < len(cols) and cols[x]
            if on and start is None:
                start = x
            elif not on and start is not None:
                runs.append([start, x])
                start = None
        merged = []
        for r in runs:
            if merged and r[0] - merged[-1][1] < gap_:
                merged[-1][1] = r[1]
            else:
                merged.append(r)
        for x0, x1 in merged:
            if x1 - x0 < min_w or (band[:, x0:x1].sum() < 1500):
                continue
            crop = arr[y0:y1, x0:x1].copy()
            ys, xs = np.nonzero(crop[..., 3] > 40)
            crop = crop[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1]
            name = names[k] if k < len(names) else f"extra_{k:02d}"
            Image.fromarray(crop, "RGBA").save(os.path.join(outdir, f"{name}.png"), optimize=True)
            data[name] = {"size": [crop.shape[1], crop.shape[0]]}
            k += 1
    print(os.path.basename(outdir), "sliced", k, "sprites, names given", len(names))


BUILDINGS = [
    "hq", "factory_a", "missile_factory", "science", "hospital",
    "barracks_a", "garage", "airfield", "depot_internal", "depot_external",
    "oil_pump_1", "oil_pump_2", "oil_pump_3", "water_tower_1", "water_tower_2", "water_tower_3", "water_tank", "fuel_tank",
    "guard_tower", "artillery_post", "missile_site", "radar_post", "comm_tower", "gate_hut",
    "house_1", "house_2", "house_3", "house_4", "warehouse_blue", "workshop", "tent",
]


def main():
    os.makedirs(OUT, exist_ok=True)
    data = {}
    g = key_out(Image.open(os.path.join(SRC, "ground-hires.jpg")))
    ys, xs = np.nonzero(g[..., 3] > 40)
    g = g[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1]
    Image.fromarray(g, "RGBA").save(os.path.join(OUT, "ground.png"), optimize=True)
    data["ground"] = {"size": [g.shape[1], g.shape[0]], "offset": [int(xs.min()), int(ys.min())]}
    print("ground", g.shape)
    b = key_out(Image.open(os.path.join(SRC, "buildings-hires.jpg")))
    Image.fromarray(b, "RGBA").save(os.path.join(OUT, "_buildings_keyed.png"))
    slice_rects(b, os.path.join(OUT, "buildings"), data.setdefault("buildings", {}))
    p = key_out(Image.open(os.path.join(SRC, "props.png")))
    Image.fromarray(p, "RGBA").save(os.path.join(OUT, "_props_keyed.png"))
    names = [f"tree_{i}" for i in range(12)] + [f"bush_{i}" for i in range(13)] + [f"rock_{i}" for i in range(7)]
    slice_bands(p, [(0, 195, 3), (195, 272, 3), (272, 368, 3)], 3, names, os.path.join(OUT, "props"), data.setdefault("props", {}), min_w=20)
    json.dump(data, open(os.path.join(OUT, "town-sprites.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
