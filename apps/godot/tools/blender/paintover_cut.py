"""Cuts a repainted building (Blender render painted over in Google Flow) out with the render's own masks.

  python3 tools/blender/paintover_cut.py <painted.jpg> <render.png> <mask.png> <out.png>

<render.png> is modern_buildings.py's normal render (building and its shadow); <mask.png> is the same building rendered with
NOSHADOW=1 (the building alone). The painted picture must be square and keep the render's outline (check with --overlay).
The result takes the painted colours inside the building's mask and the render's soft shadow, black, underneath.

  python3 tools/blender/paintover_cut.py --overlay <painted.jpg> <mask.png> <out.jpg>   the mask's outline in red on the painting
"""

import sys

import numpy as np
from PIL import Image, ImageFilter


def load_painted(path, size):
    return Image.open(path).convert("RGB").resize(size, Image.LANCZOS)


def overlay(painted, mask, out):
    m = Image.open(mask)
    p = load_painted(painted, m.size)
    edge = m.getchannel("A").point(lambda v: 255 if v > 127 else 0).filter(ImageFilter.FIND_EDGES)
    p.paste(Image.new("RGB", p.size, (255, 0, 0)), (0, 0), edge)
    p.save(out, quality=88)


def cut(painted, render, mask, out):
    shadow = np.array(Image.open(render)).astype(np.float32) / 255
    body = np.array(Image.open(mask).getchannel("A")).astype(np.float32) / 255
    paint = np.array(load_painted(painted, (shadow.shape[1], shadow.shape[0]))).astype(np.float32) / 255
    # Shrink the mask by a hair so no grey background bleeds into the edge.
    body = np.array(Image.fromarray((body * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3))).astype(np.float32) / 255
    shadow_a = np.clip(shadow[..., 3] - body, 0, 1) * 0.85
    a = body + shadow_a * (1 - body)
    rgb = paint * body[..., None] / np.maximum(a[..., None], 1e-4)  # shadow pixels are black
    img = np.dstack([rgb, a])
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").save(out)
    print("wrote", out)


if __name__ == "__main__":
    if sys.argv[1] == "--overlay":
        overlay(*sys.argv[2:5])
    else:
        cut(*sys.argv[1:5])
