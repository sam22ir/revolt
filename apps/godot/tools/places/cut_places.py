#!/usr/bin/env python3
"""Cuts the top bar's pieces (art/bar/), the pages' places (art/places/) and the heroes sitting by the fire (art/heroes/sitting/) out of the
pictures in tools/places/source/, made with Lamsa Studio (an image model). Pieces and people stand on flat magenta.

Run: python3 apps/godot/tools/places/cut_places.py, then `godot --headless --import`. Needs Pillow, numpy and scipy.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
GODOT = HERE.parents[1]
sys.path.insert(0, str(HERE.parent / "icons"))
from cut_icons import cut  # noqa: E402

SOURCE = HERE / "source"
# Left to right, top to bottom, by the middle of each shape; the width each is saved at.
PIECES = [("beam", 1080), ("sign", 260), ("medallion", 300), ("ribbon", 320)]
# Each sheet: where its people part (x), and who they are.
PEOPLE = {
    "sitting_1": ([283, 505, 762], ["border_smuggler", "city_messenger", "dock_foreman", "hill_commander"]),
    "sitting_2": ([333, 668], ["iron_quartermaster", "line_breaker", "mountain_guide"]),
    "sitting_3": ([312, 675], ["mountain_nurse", "radio_operator", None]),
    "sitting_4": ([], ["shepherd_lookout"]),
}
# The beam and the signs wear the bottom bar's browns (art/kit/tabbar.svg), so all the bars are one set: the painted brightness against the
# bar's own colours, from its ink through its board to its rim. The wood's grain falls in the flat part and is only just seen.
TO_BAR = ["beam", "sign"]
BAR_COLOURS = [(0.0, "1a1109"), (0.10, "1a1109"), (0.17, "352315"), (0.25, "482f1e"), (0.34, "523723"), (0.46, "7d5a38"), (0.62, "b58a5a"), (0.85, "dcb987"), (1.0, "f0d8ae")]
PERSON_HIGH = 380
# How far a parting may lean, in px to the side for each px down.
STEEP = 6
PLACES = ["campfire", "board", "table", "book"]


def crop(colour, alpha):
    ys, xs = np.nonzero(alpha > 0.4)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    alpha = np.where(alpha < 0.03, 0, alpha)
    return Image.fromarray((np.dstack([colour, alpha])[y0:y1, x0:x1] * 255 + 0.5).astype(np.uint8), "RGBA"), (y0 + y1) / 2, (x0 + x1) / 2


def to_bar(img):
    """The picture in the bottom bar's colours, by its brightness."""
    a = np.array(img).astype(float) / 255
    light = a[..., :3] @ np.array([0.299, 0.587, 0.114])
    at = [stop for stop, _ in BAR_COLOURS]
    for c in range(3):
        a[..., c] = np.interp(light, at, [int(h[c * 2:c * 2 + 2], 16) / 255 for _, h in BAR_COLOURS])
    return Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGBA")


def shapes(name):
    """The big shapes of a sheet: (middle y, middle x, picture), and the sheet's height."""
    rgb = np.array(Image.open(SOURCE / f"{name}.jpg").convert("RGB"))
    alpha, colour = cut(rgb)
    marks, count = ndimage.label(ndimage.binary_dilation(alpha > 0.3, iterations=2))
    out = []
    for i in range(1, count + 1):
        a = np.where(marks == i, alpha, 0)
        if (a > 0.4).sum() >= 4000:
            img, y, x = crop(colour, a)
            out.append((y, x, img))
    return out, rgb.shape[0]


def people(name, seams):
    """The people of a row, parted along the emptiest way down near each of `seams` (x): they sit close enough to touch."""
    rgb = np.array(Image.open(SOURCE / f"{name}.jpg").convert("RGB"))
    alpha, colour = cut(rgb)
    high, wide = alpha.shape
    lines = [np.zeros(high, int)]
    for x in seams:
        lo, hi = x - 80, x + 80
        # The dark outlines between two people cost less than their clothes.
        cost = alpha[:, lo:hi] * (0.35 + colour[:, lo:hi].mean(axis=2)) + 0.0005
        best = cost.copy()
        for y in range(1, high):
            best[y] += ndimage.minimum_filter1d(best[y - 1], 2 * STEEP + 1, mode="nearest")
        line = np.zeros(high, int)
        line[-1] = int(best[-1].argmin())
        for y in range(high - 2, -1, -1):
            at = line[y + 1]
            near = range(max(0, at - STEEP), min(hi - lo, at + STEEP + 1))
            line[y] = min(near, key=lambda i: best[y][i])
        lines.append(line + lo)
    lines.append(np.full(high, wide))
    xs = np.arange(wide)[None, :]
    out = []
    for left, right in zip(lines, lines[1:]):
        a = np.where((xs >= left[:, None]) & (xs < right[:, None]), alpha, 0)
        marks, count = ndimage.label(a > 0.3)
        a = np.where(marks == 1 + int(np.argmax(ndimage.sum(a > 0.3, marks, range(1, count + 1)))), a, 0)
        out.append(crop(colour, a)[0])
    return out


def main():
    for d in ["bar", "places", "heroes/sitting"]:
        (GODOT / "art" / d).mkdir(parents=True, exist_ok=True)
    found, high = shapes("bar_sheet")
    found.sort(key=lambda s: (s[0] > high * 0.35, s[1]))
    assert len(found) == len(PIECES), len(found)
    for (name, wide), (_, _, img) in zip(PIECES, found):
        img = to_bar(img) if name in TO_BAR else img
        img.resize((wide, round(img.height * wide / img.width)), Image.LANCZOS).save(GODOT / "art" / "bar" / f"{name}.webp", quality=92, method=6)
    for sheet, (seams, names) in PEOPLE.items():
        for name, img in zip(names, people(sheet, seams)):
            if name is not None:
                img.resize((round(img.width * PERSON_HIGH / img.height), PERSON_HIGH), Image.LANCZOS).save(GODOT / "art" / "heroes" / "sitting" / f"{name}.webp", quality=90, method=6)
    for name in PLACES:
        Image.open(SOURCE / f"{name}.jpg").convert("RGB").save(GODOT / "art" / "places" / f"{name}.webp", quality=84, method=6)


if __name__ == "__main__":
    main()
