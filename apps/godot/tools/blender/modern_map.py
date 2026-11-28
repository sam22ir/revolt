"""The modern era's pieces on the world map (era plan): the militia's patrol camp and its supply convoy, from the batch A models
(modern_units.py). Each is cut out of its transparent render, scaled to the map's picture size and written next to the camp's pieces
as art/map/<kind>_modern.webp with its entry in data/map-art.json (the same "centre" and "size" the era-1 pieces have). Run from apps/godot:

  python3 tools/blender/modern_map.py [patrol convoy]
"""

import json
import os
import sys
import tempfile

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import modern_board as mb  # noqa: E402
import modern_units as mu  # noqa: E402

UP = 0.8660254  # cos 30 degrees: a unit of height on the 60 degree camera
# Map kind -> (unit model, picture width in px on the map).
PIECES = {"patrol": ("militia", 310), "convoy": ("truck_external", 290)}


def cut(kind, tmp):
    model, width = PIECES[kind]
    _, scale, mid = mu.UNITS[model]
    mu.render(model, tmp)
    img = np.array(Image.open(os.path.join(tmp, model + ".png")).convert("RGBA"))
    ys, xs = np.where(img[..., 3] > 8)
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    px_per_unit = mb.SIZE / scale
    origin = (mb.SIZE / 2, mb.SIZE / 2 + mid * UP * px_per_unit)
    k = width / (x1 - x0)
    out = Image.fromarray(img[y0:y1, x0:x1]).resize((width, round((y1 - y0) * k)), Image.LANCZOS)
    centre = [round((origin[0] - x0) * k), round((origin[1] - y0) * k)]
    out.save(os.path.join("art", "map", kind + "_modern.webp"), quality=92)
    path = os.path.join("data", "map-art.json")
    data = json.load(open(path))
    data[kind + "_modern"] = {"centre": centre, "size": [out.width, out.height]}
    json.dump(data, open(path, "w"), indent=1, sort_keys=True)
    print("PIECE", kind, centre, out.size, flush=True)


def main():
    names = sys.argv[1:] or list(PIECES)
    with tempfile.TemporaryDirectory() as tmp:
        for n in names:
            cut(n, tmp)


if __name__ == "__main__":
    main()
