#!/usr/bin/env python3
"""Cuts the far lands' people out of their sheets in tools/icons/source/ (made with Lamsa Studio on flat magenta): the heroes seated for the
campfire (art/heroes/sitting/*.webp) and the faces of each camp's five (art/people/<land>/*.webp). Same colour key as cut_icons.py.
Run `python3 apps/godot/tools/icons/cut_people.py`, then `godot --headless --import`."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from cut_icons import GODOT, HERE, cut

HIGH = 380
SEATED = {
    "seated_1": ["trail_scout", "field_medic", "porter_chief", "column_commander"],
    "seated_2": ["ferry_woman", "trap_weaver", "tunnel_digger"],
    "seated_3": ["rice_keeper", "night_drummer", "gun_hauler"],
    "seated_4": ["cane_cutter", "boat_pilot", "herb_healer"],
    "seated_5": ["drum_maker", "night_teacher", "mill_mechanic"],
    "seated_6": ["reef_smuggler", "rooftop_printer", "ridge_captain", "first_ashore"],
}
FACES = {"vietnam": "faces_vietnam", "island": "faces_island"}
WHO = ["yamina", "kaddour", "zohra", "rabah", "salah"]


def seated():
    for sheet, names in SEATED.items():
        rgb = np.array(Image.open(HERE / "source" / f"{sheet}.jpg").convert("RGB"))
        alpha, colour = cut(rgb)
        shapes, count = ndimage.label(alpha > 0.5)
        sizes = ndimage.sum(alpha > 0.3, shapes, range(1, count + 1))
        big = sorted(sorted(range(1, count + 1), key=lambda i: -sizes[i - 1])[: len(names)], key=lambda i: ndimage.center_of_mass(shapes == i)[1])
        for name, i in zip(names, big):
            a = np.where(shapes == i, alpha, 0)
            ys, xs = np.nonzero(a > 0.4)
            box = slice(ys.min(), ys.max() + 1), slice(xs.min(), xs.max() + 1)
            img = Image.fromarray((np.dstack([colour, np.where(a < 0.03, 0, a)])[box] * 255 + 0.5).astype(np.uint8), "RGBA")
            img.resize((round(img.width * HIGH / img.height), HIGH), Image.LANCZOS).save(GODOT / "art" / "heroes" / "sitting" / f"{name}.webp", quality=90, method=6)


def faces():
    for land, sheet in FACES.items():
        img = Image.open(HERE / "source" / f"{sheet}.jpg").convert("RGB")
        c = np.array(img).astype(np.float32) / 255
        gap = np.minimum(c[..., 0], c[..., 2]) - c[..., 1] > 0.45
        shapes, count = ndimage.label(~ndimage.binary_dilation(gap, iterations=2))
        found = [f for i, f in enumerate(ndimage.find_objects(shapes), 1) if (shapes[f] == i).sum() > 20000]
        found.sort(key=lambda f: (f[0].start // 200, f[1].start))
        for who, (ys, xs) in zip(WHO, found):
            y0, y1, x0, x1 = ys.start + 4, ys.stop - 4, xs.start + 4, xs.stop - 4
            side = min(y1 - y0, x1 - x0)
            x0 += (x1 - x0 - side) // 2
            img.crop((x0, y0, x0 + side, y0 + side)).resize((384, 384), Image.LANCZOS).save(GODOT / "art" / "people" / land / f"{who}.webp", quality=88, method=6)


if __name__ == "__main__":
    seated()
    faces()
