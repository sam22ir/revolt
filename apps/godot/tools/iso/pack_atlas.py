"""Pack the seven material swatches into the iso test atlas.

Run from the repo root (Python 3, numpy, Pillow):
  python3 apps/godot/tools/iso/pack_atlas.py [--sheet <preview.png>]
Reads art/raw/iso_test/materials/<kind>.webp, makes each one a seamless 512 px cell (half-offset blend) and writes
apps/godot/art/iso_test/materials/iso_atlas.webp: 4 x 2 cells, row-major in KINDS order. The optional --sheet writes a
preview of the cells (not committed) so the seams can be checked by eye.
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
RAW = os.path.join(ROOT, "art", "raw", "iso_test", "materials")
OUT = os.path.join(ROOT, "apps", "godot", "art", "iso_test", "materials")
KINDS = ["roof", "wall", "wood", "canvas", "stone", "foliage", "cloth", "ash"]
CELL = 512


def seamless(img: Image.Image) -> Image.Image:
    """Half-offset blend: the middle keeps the painting, the edges take a half-tile-shifted copy, so the wrap has no seam."""
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    h, w = a.shape[:2]
    rolled = np.roll(a, (h // 2, w // 2), axis=(0, 1))
    x = np.arange(w, dtype=np.float32)
    y = np.arange(h, dtype=np.float32)
    wx = np.clip(1 - np.abs(x - w / 2) / (w / 2), 0, 1) ** 1.5
    wy = np.clip(1 - np.abs(y - h / 2) / (h / 2), 0, 1) ** 1.5
    m = (wy[:, None] * wx[None, :])[..., None]
    out = a * m + rolled * (1 - m)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


# The walls are pulled to a warm cream (not yellow, not white): a little less colour, then per-channel gains that bring the cell's
# mean to the target. Gains keep the brush texture; only the average tone moves.
CREAM_MEAN = np.array([224.0, 212.0, 188.0], dtype=np.float32)


def to_cream(img: Image.Image) -> Image.Image:
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    lum = a @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    a = a * 0.7 + lum[..., None] * 0.3
    a = a * (CREAM_MEAN / a.reshape(-1, 3).mean(axis=0))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", help="optional preview PNG of the cells (not committed)")
    args = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    atlas = Image.new("RGB", (4 * CELL, 2 * CELL), (128, 110, 90))
    sheet = Image.new("RGB", (4 * 256 + 3 * 8, 2 * 256 + 8 + 24), (240, 236, 228))
    d = ImageDraw.Draw(sheet)
    for i, kind in enumerate(KINDS):
        src = os.path.join(RAW, kind + ".webp")
        img = Image.open(src).convert("RGB").resize((1024, 1024), Image.LANCZOS)
        if kind == "wall":
            img = to_cream(img)
        cell = seamless(img).resize((CELL, CELL), Image.LANCZOS)
        c, r = i % 4, i // 4
        atlas.paste(cell, (c * CELL, r * CELL))
        sheet.paste(cell.resize((256, 256), Image.LANCZOS), (c * 264, r * 264 + 24))
        d.text((c * 264 + 4, r * 264 + 6), kind, fill=(20, 20, 20))
    atlas.save(os.path.join(OUT, "iso_atlas.webp"), "WEBP", quality=92, method=6)
    if args.sheet:
        sheet.save(args.sheet)
    print("atlas", atlas.size, os.path.getsize(os.path.join(OUT, "iso_atlas.webp")))


if __name__ == "__main__":
    main()
