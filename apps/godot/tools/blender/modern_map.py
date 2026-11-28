"""The modern era's pieces on the world map (era plan): the militia's patrol camp and supply convoy (batch A models), plus the base, outpost and fortified line,
(modern_units.py). Each is cut out of its transparent render, scaled to the map's picture size and written next to the camp's pieces
as art/map/<kind>_modern.webp with its entry in data/map-art.json (the same "centre" and "size" the era-1 pieces have). Run from apps/godot:

  python3 tools/blender/modern_map.py [patrol convoy base outpost fortified_line]
"""

import json
import os
import sys
import tempfile

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: F401, I001  (first: it makes mathutils importable)
import math
from mathutils import Vector

import icons_modern as im  # noqa: E402
import modern_board as mb  # noqa: E402
import modern_units as mu  # noqa: E402

facets, weather = mb.facets, mb.weather
R = math.radians

UP = 0.8660254  # cos 30 degrees: a unit of height on the 60 degree camera


def concrete_mat():
    return weather(im.mat("concrete", mb.CONCRETE, 0.85, noise=(22, (0.5, 0.48, 0.43))), 0.8, 4.0)


def t_wall(x, y, yaw, mat):
    """A concrete T-wall segment: a stem on a wide foot, 2.6 long."""
    facets("twall", (x, y, 0.65), (0.55, 2.6, 1.3), mat, rot=(0, 0, R(yaw)), bevel=0.05)
    facets("twall_foot", (x, y, 0.1), (1.3, 2.6, 0.2), mat, rot=(0, 0, R(yaw)), bevel=0.03)


def wire(x, y, length, yaw):
    """A coil of razor wire: a row of thin steel rings on a low line."""
    steel = im.mat("wire", (0.5, 0.5, 0.52), 0.35, metal=0.9)
    for k in range(int(length / 0.5)):
        d = -length / 2 + k * 0.5
        c = (x + d * math.cos(R(yaw)), y + d * math.sin(R(yaw)), 0.4)
        im.torus("coil", c, 0.4, 0.025, steel, rot=(R(90), 0, R(yaw)))


def sandbags(pts, rows=2):
    sand = im.mat("sand", (0.62, 0.52, 0.36), 0.95)
    for x, y in pts:
        for r in range(rows):
            facets("bag", (x, y, 0.16 + 0.26 * r), (0.62, 0.34, 0.24), sand, rot=(0, 0, R(8 * r)), bevel=0.08)


def base():
    """The player's base: the modern HQ block inside a ring of T-walls and wire, with a guard post and a mast."""
    mb.hq()
    mat = concrete_mat()
    for k in range(5):
        t_wall(-5.9 + 0.0, -4.4 + k * 2.2, 90, mat)
        t_wall(6.3, -4.4 + k * 2.2, 90, mat) if k not in (2,) else None
    for k in range(5):
        t_wall(-4.6 + k * 2.4, 5.4, 0, mat) if k != 2 else None
        t_wall(-4.6 + k * 2.4, -5.6, 0, mat) if k != 2 else None
    wire(-6.9, 0, 9.0, 90)
    sandbags([(-0.4 - 0.7 * i, -4.1) for i in range(3)] + [(1.8 + 0.7 * i, -4.1) for i in range(3)])
    im.cylinder("mast", Vector((4.4, 3.2, 4.6)), 0.06, 9.2, im.mat("steel", mb.STEEL, 0.4, metal=0.8), segs=8)


def outpost():
    """The militia's outpost: a guard tower on a concrete plinth, a container, sandbags and a mast, in a wire fence."""
    mat = concrete_mat()
    steel = im.mat("steel", mb.STEEL, 0.4, metal=0.8)
    olive = im.mat("olive", mb.OLIVE_DARK, 0.7)
    rust = weather(im.mat("rust", (0.38, 0.2, 0.12), 0.7, metal=0.4), 0.9, 8.0)
    facets("pad", (0, 0, 0.06), (7.4, 6.4, 0.12), im.mat("pad", (0.4, 0.38, 0.33), 0.9), bevel=0.02)
    for sx in (-1, 1):
        for sy in (-1, 1):
            im.cylinder("leg", Vector((0.9 * sx - 1.0, 0.9 * sy, 1.7)), 0.09, 3.4, steel, segs=8)
    facets("cab", (-1.0, 0, 3.7), (2.6, 2.6, 1.4), mat, bevel=0.06)
    facets("cab_roof", (-1.0, 0, 4.5), (3.0, 3.0, 0.16), olive, bevel=0.03)
    for dx, dy, w, d in ((0, -1.32, 2.0, 0.06), (1.32, 0, 0.06, 2.0)):
        facets("slit", (-1.0 + dx, dy, 3.8), (w, d, 0.4), im.mat("dark", (0.04, 0.05, 0.05), 0.5), bevel=0.0)
    facets("container", (1.9, 1.3, 0.9), (3.4, 1.5, 1.7), rust, rot=(0, 0, R(-8)), bevel=0.05)
    im.cylinder("mast", Vector((-2.8, 1.6, 3.4)), 0.05, 6.8, steel, segs=8)
    facets("rag", (-2.65, 1.6, 6.3), (0.55, 0.02, 0.28), im.mat("rag", (0.12, 0.1, 0.1), 0.95), bevel=0.0)
    sandbags([(1.2 + 0.7 * i, -2.2) for i in range(4)] + [(-2.6, -1.8 + 0.7 * i) for i in range(3)], rows=3)
    wire(0, -3.3, 7.0, 0)
    wire(3.6, 0, 6.0, 90)


def fortified_line():
    """The militia's fortified line: a row of T-walls and hedgehogs with a pillbox in the middle, razor wire in front."""
    mat = concrete_mat()
    steel = im.mat("steel", mb.STEEL, 0.4, metal=0.8)
    facets("strip", (0, 0, 0.05), (13.0, 5.2, 0.1), im.mat("strip", (0.4, 0.38, 0.33), 0.95), bevel=0.02)
    for k in range(5):
        if k != 2:
            t_wall(-5.0 + k * 2.5, 0.3, 90 + (k - 2) * 3, mat)
    facets("pill", (0, 0.3, 0.9), (3.2, 2.4, 1.8), mat, bevel=0.1)
    facets("pill_roof", (0, 0.3, 1.9), (3.5, 2.7, 0.25), mat, bevel=0.06)
    facets("embrasure", (0, -0.92, 1.2), (1.8, 0.06, 0.34), im.mat("dark", (0.04, 0.05, 0.05), 0.5), bevel=0.0)
    for k in range(6):
        x = -5.4 + k * 2.2
        for rot in ((45, 0, 0), (0, 45, 0), (0, 0, 45)):
            facets("hog", (x, -2.0, 0.55), (0.14, 0.14, 1.2), steel, rot=tuple(R(a) for a in rot), bevel=0.0)
    wire(0, -3.0, 12.0, 0)
    sandbags([(-5.2 + 0.7 * i, 2.1) for i in range(4)] + [(3.2 + 0.7 * i, 2.1) for i in range(4)], rows=2)


# Map kind -> (draw function or the unit model's name, ortho scale, mid height, picture width in px on the map).
PIECES = {
    "patrol": ("militia", None, None, 310),
    "convoy": ("truck_external", None, None, 290),
    "base": (base, 17.0, 3.9, 529),
    "outpost": (outpost, 11.0, 2.2, 332),
    "fortified_line": (fortified_line, 16.0, 1.0, 409),
}


def cut(kind, tmp):
    model, scale, mid, width = PIECES[kind]
    if isinstance(model, str):
        _, scale, mid = mu.UNITS[model]
        mu.render(model, tmp)
        name = model
    else:
        sc = mb.scene(scale, mid)
        model()
        name = kind
        sc.render.filepath = os.path.join(tmp, name + ".png")
        mb.bpy.ops.render.render(write_still=True)
    img = np.array(Image.open(os.path.join(tmp, name + ".png")).convert("RGBA"))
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
