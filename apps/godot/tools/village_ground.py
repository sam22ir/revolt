"""The ground of the alliance's village (scripts/alliance/village_picture.gd): the map's grass with trodden earth under the hall and every
building, and paths between them, as one ordinary picture. The page used to take the grass out of the map's texture array while the game ran,
which an Android phone cannot do: it came out black.

    python3 tools/village_ground.py        (from apps/godot; writes art/world/village_ground.webp)
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter

ART = Path(__file__).resolve().parent.parent / "art" / "world"
# The same as ROOM, HALL and SPOTS in village_picture.gd.
ROOM = (560, 364)
HALL = (280, 172)
SPOTS = [(88, 108), (474, 106), (70, 246), (206, 302), (490, 246), (354, 302)]
SCALE = 2
GRASS, EARTH = 2, 4


def layer(grounds: Image.Image, n: int, size: tuple[int, int]) -> np.ndarray:
    side = grounds.width
    tile = grounds.crop((0, n * side, side, (n + 1) * side))
    out = Image.new("RGB", size)
    for y in range(0, size[1], side):
        for x in range(0, size[0], side):
            out.paste(tile, (x, y))
    return np.asarray(out, dtype=float)


def bend(a: tuple[float, float], b: tuple[float, float], by: float) -> list[tuple[float, float]]:
    """A path from a to b that bows to one side."""
    mid = ((a[0] + b[0]) / 2 + (b[1] - a[1]) * by, (a[1] + b[1]) / 2 - (b[0] - a[0]) * by * 0.5)
    return [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * mid[0] + t * t * b[0], (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * mid[1] + t * t * b[1]) for t in np.linspace(0, 1, 40)]


def main() -> None:
    w, h = ROOM[0] * SCALE, ROOM[1] * SCALE
    grounds = Image.open(ART / "grounds.webp").convert("RGB")
    mask = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(mask)

    def oval(at: tuple[float, float], wide: float, tone: int) -> None:
        x, y, r = at[0] * SCALE, at[1] * SCALE, wide * SCALE
        draw.ellipse((x - r, y - r * 0.5, x + r, y + r * 0.5), fill=tone)

    for i, spot in enumerate(SPOTS):
        for x, y in bend(HALL, spot, 0.16 if i % 2 else -0.16):
            oval((x, y), 11, 205)
    for spot in SPOTS:
        oval(spot, 62, 200)
    oval(HALL, 112, 225)
    rng = np.random.default_rng(7)
    noise = gaussian_filter(rng.random((h, w)), 7)
    noise = (noise - noise.min()) / (noise.max() - noise.min())
    trodden = np.asarray(mask.filter(ImageFilter.GaussianBlur(9)), dtype=float) / 255
    # The grass eats into the earth's edge.
    trodden = np.clip((trodden - 0.28 - (noise - 0.5) * 0.5) / 0.34, 0, 1)[..., None] * 0.86
    picture = layer(grounds, GRASS, (w, h)) * 0.9
    earth = layer(grounds, EARTH, (w, h)) * np.array([1.0, 0.97, 0.9])
    picture = picture * (1 - trodden) + earth * trodden
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.clip(np.hypot((xx / w - 0.5) * 2, (yy / h - 0.5) * 2) - 0.72, 0, 1)[..., None]
    picture *= 1 - 0.42 * edge
    Image.fromarray(np.clip(picture, 0, 255).astype(np.uint8)).save(ART / "village_ground.webp", quality=88, method=6)


if __name__ == "__main__":
    main()
