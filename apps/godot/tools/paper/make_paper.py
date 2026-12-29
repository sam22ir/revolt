#!/usr/bin/env python3
"""Makes the papers of the pages and of the newspaper (art/paper/): `note.webp`, a sheet of rough paper with uneven edges that is stretched as a
nine-slice, `news.webp`, a whole folded newspaper sheet, and `pin.webp`. Composed here from noise; nothing sampled.
Run: python3 apps/godot/tools/paper/make_paper.py, then `godot --headless --import`. Needs Pillow, numpy and scipy."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

OUT = Path(__file__).resolve().parents[2] / "art" / "paper"
rng = np.random.default_rng(5)


def noise(h, w, size):
    n = ndimage.gaussian_filter(rng.standard_normal((h, w)), size, mode="wrap")
    return n / np.abs(n).max()


def sheet(h, w, base, rough, edge, dark):
    """An RGBA sheet: `rough` px of wander at its edges, darker over `edge` px from them."""
    tone = 1 + 0.035 * noise(h, w, 26) + 0.03 * noise(h, w, 3) + 0.02 * rng.standard_normal((h, w))
    fibres = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(fibres)
    for _ in range(w * h // 5200):
        x, y, a = rng.random() * w, rng.random() * h, rng.random() * np.pi
        l = 4 + rng.random() * 12
        draw.line([x, y, x + np.cos(a) * l, y + np.sin(a) * l], fill=int(60 + rng.random() * 90), width=1)
    tone -= np.array(fibres.filter(ImageFilter.GaussianBlur(0.6))) / 255 * 0.12
    pad = rough + 3
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    wob = lambda size: ndimage.gaussian_filter1d(rng.standard_normal(size), 7, mode="wrap") * 2.6 * rough
    far = np.minimum.reduce([xs - pad - wob(h)[:, None], w - 1 - pad - wob(h)[:, None] - xs, ys - pad - wob(w)[None, :], h - 1 - pad - wob(w)[None, :] - ys])
    alpha = np.clip(far + 0.5, 0, 1)
    tone *= 1 - dark * np.exp(-np.clip(far, 0, None) / edge)
    rgb = np.clip(np.array(base)[None, None, :] * tone[..., None], 0, 255)
    # A thin ink line round it, like everything drawn in the game.
    line = np.clip(1 - np.abs(far - 1.5) / 1.8, 0, 1)[..., None] * 0.62
    rgb = rgb * (1 - line) + np.array([52, 32, 17]) * line
    return np.dstack([rgb, alpha * 255]).astype(np.uint8)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet(512, 512, (240, 222, 180), 2, 34, 0.20), "RGBA").save(OUT / "note.webp", quality=90, method=6)
    h, w = 1500, 1080
    news = sheet(h, w, (233, 223, 199), 2, 60, 0.16).astype(float)
    # Folded once down and twice across.
    for at, axis in [(w / 2, 1), (h / 3, 0), (2 * h / 3, 0)]:
        d = np.arange(w if axis else h) - at
        shade = 1 - 0.10 * np.exp(-(d / 5.0) ** 2) + 0.05 * np.exp(-((d - 12) / 9.0) ** 2) - 0.035 * np.exp(-np.abs(d) / 60)
        news[..., :3] *= shade[None, :, None] if axis else shade[:, None, None]
    Image.fromarray(np.clip(news, 0, 255).astype(np.uint8), "RGBA").save(OUT / "news.webp", quality=88, method=6)
    pin = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(pin)
    d.ellipse((66, 84, 214, 226), fill=(20, 10, 5, 90))
    pin = pin.filter(ImageFilter.GaussianBlur(9))
    d = ImageDraw.Draw(pin)
    d.ellipse((44, 40, 188, 184), fill=(46, 22, 12, 255))
    for i in range(60):
        f = i / 60
        c = tuple(int(a + (b - a) * f) for a, b in zip((140, 34, 22), (232, 92, 62)))
        r = 63 * (1 - f * 0.8)
        d.ellipse((116 - r - 16 * f, 112 - r - 18 * f, 116 + r - 16 * f, 112 + r - 18 * f), fill=c + (255,))
    d.ellipse((84, 74, 108, 94), fill=(255, 214, 190, 255))
    pin.resize((96, 96), Image.LANCZOS).save(OUT / "pin.webp", quality=92, method=6)


if __name__ == "__main__":
    main()
