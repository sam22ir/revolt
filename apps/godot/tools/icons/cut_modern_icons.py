#!/usr/bin/env python3
"""Cuts the modern era's icons (art/icons_modern/*.webp) out of the sheet Samir made with an image model (source/modern_icons_sheet.png):
ten painted icons on magenta in a 5 x 2 grid. Run: python3 apps/godot/tools/icons/cut_modern_icons.py, then `godot --headless --import`.

The magenta is keyed out by the smallest alpha that explains each pixel as a colour over magenta, so the edge and the soft shadow keep
no pink and holes (a wrench's eye, a strap) go clear. Only pixels within 3 px of the backdrop are unmixed, so greys stay grey. Each icon keeps only the shape
round its cell's middle, so a neighbour's tip that reaches into the cell is dropped. Needs Pillow and numpy.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
SHEET = HERE / "source" / "modern_icons_sheet.png"
OUT = HERE.parents[1] / "art" / "icons_modern"
NAMES = [["wheat", "water", "crates", "population", "fuel"], ["build", "army", "heroes", "bag", "map"]]
SIZE = 256


def key(rgb):
    """Alpha and colour for an RGB sheet over magenta (1, 0, 1)."""
    c = rgb.astype(np.float32) / 255.0
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    alpha = np.clip(np.maximum.reduce([g, 1 - r, 1 - b]), 0, 1)
    # The backdrop and its shadows: magenta, or magenta darkened. Only near it is a pixel a mix to undo; further in, a grey is a grey.
    backdrop = (g < 0.15) & (np.abs(r - b) < 0.15) & (r > 0.25)
    near = np.array(Image.fromarray((backdrop * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7))) > 0
    alpha = np.where(near, np.clip((alpha - 0.02) / 0.83, 0, 1), 1.0)
    safe = np.maximum(alpha, 1e-4)[..., None]
    magenta = np.array([1.0, 0.0, 1.0], np.float32)
    colour = np.clip((c - (1 - alpha[..., None]) * magenta) / safe, 0, 1)
    return alpha, colour


def spans(mask, axis, gap):
    """Runs along `axis` where the mask has anything, merging runs closer than `gap` px."""
    on = mask.any(axis=axis)
    runs, start = [], None
    for i, v in enumerate(on):
        if v and start is None:
            start = i
        elif not v and start is not None:
            runs.append([start, i])
            start = None
    if start is not None:
        runs.append([start, len(on)])
    merged = []
    for run in runs:
        if merged and run[0] - merged[-1][1] < gap:
            merged[-1][1] = run[1]
        else:
            merged.append(run)
    return [r for r in merged if r[1] - r[0] > 40]


def own_shape(core):
    """1 over the shape that holds the most of the box's middle column band (parts joined across 2 px), and 14 px round it."""
    joined = Image.fromarray((core * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))
    w = core.shape[1]
    band = core[:, w // 3: 2 * w // 3]
    ys, xs = np.nonzero(band)
    seed = (int(xs[len(xs) // 2]) + w // 3, int(ys[len(ys) // 2]))
    seed = min(zip(*np.nonzero(core)[::-1]), key=lambda p: (p[0] - seed[0]) ** 2 + (p[1] - seed[1]) ** 2)
    filled = joined.copy()
    ImageDraw.floodfill(filled, (int(seed[0]), int(seed[1])), 128)
    mine = Image.fromarray(((np.array(filled) == 128) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(29))
    return np.array(mine.filter(ImageFilter.GaussianBlur(3))).astype(np.float32) / 255.0


def main():
    rgb = np.array(Image.open(SHEET).convert("RGB"))
    alpha, colour = key(rgb)
    core = alpha > 0.5
    OUT.mkdir(exist_ok=True)
    rows = spans(core, 1, 30)
    assert len(rows) == len(NAMES), f"{len(rows)} rows"
    for (y0, y1), names in zip(rows, NAMES):
        # The icons nearly touch, so each takes its fifth of the row and its shape's extent inside it.
        cell = rgb.shape[1] / len(names)
        cols = []
        for i in range(len(names)):
            c0, c1 = int(i * cell), int((i + 1) * cell)
            xs = np.nonzero(core[y0:y1, c0:c1].any(axis=0))[0]
            cols.append((c0 + xs[0], c0 + xs[-1] + 1))
        for (x0, x1), name in zip(cols, names):
            # Room round the shape for its soft shadow, then square.
            pad = 14
            cell_lo, cell_hi = int(names.index(name) * cell), int((names.index(name) + 1) * cell)
            x0, x1, y0p, y1p = max(cell_lo, x0 - pad), min(cell_hi, x1 + pad), max(0, y0 - pad), min(rgb.shape[0], y1 + pad)
            a = alpha[y0p:y1p, x0:x1] * own_shape(core[y0p:y1p, x0:x1])
            col = colour[y0p:y1p, x0:x1]
            rgba = np.dstack([col, a])
            img = Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA")
            side = max(img.size)
            square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
            square.paste(img, ((side - img.width) // 2, (side - img.height) // 2))
            square.resize((SIZE, SIZE), Image.LANCZOS).save(OUT / f"{name}.webp", lossless=True, method=6)
            print(name, img.size)


if __name__ == "__main__":
    main()
