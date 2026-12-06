"""Paint the live 3D camp's backdrop: a sky and four ridges of blue mountains, soft and hazy like the painted camp's top corner.

Run from the repo root (Python 3, numpy, Pillow):
  python3 apps/godot/tools/iso/make_backdrop.py
Writes apps/godot/art/camp_live/backdrop.webp (1024 x 1536). CampLiveView draws it screen-locked behind the 3D scene, so it only
shows where the terrain ends: past the command post's rim and at the east edge. The sky is at the top, the mountains in the middle
and a valley haze (the old flat background colour) below, so any edge of the camp reads as a distant landscape. Seeded: the same
picture every run. Generated file: do not edit by hand.
"""
import os

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
OUT = os.path.join(ROOT, "apps", "godot", "art", "camp_live", "backdrop.webp")
W, H = 1024, 1536
SEED = 11

SKY_TOP = np.array([0x8f, 0xb4, 0xd2], np.float32)
SKY_MID = np.array([0xbf, 0xd3, 0xdc], np.float32)
HAZE = np.array([0xe6, 0xd7, 0xbb], np.float32)  # the camp's old flat background: the valley haze below the mountains
# Far to near: [colour, base line (share of height), height of the peaks (share), roughness]. Nearer ridges are darker and bluer.
RIDGES = [
    (np.array([0xb4, 0xc4, 0xcd], np.float32), 0.275, 0.050, 0.55),
    (np.array([0x9c, 0xb1, 0xbf], np.float32), 0.315, 0.062, 0.65),
    (np.array([0x86, 0x9f, 0xb0], np.float32), 0.355, 0.07, 0.75),
    (np.array([0x74, 0x8e, 0xa0], np.float32), 0.395, 0.058, 0.85),
]


def smooth_noise(rng, n, scale):
    """1D value noise, n samples, one random knot every `scale` samples, cosine-interpolated."""
    knots = rng.random(n // scale + 3)
    x = np.arange(n) / scale
    i = x.astype(int)
    f = x - i
    f = (1 - np.cos(f * np.pi)) / 2
    return knots[i] * (1 - f) + knots[i + 1] * f


def ridge_line(rng, rough):
    """The ridge's height profile over the width, 0 to 1: a few broad peaks with ragged detail on top."""
    line = np.zeros(W)
    for scale, amp in ((340, 1.0), (170, 0.55 * rough), (80, 0.3 * rough), (36, 0.16 * rough), (14, 0.07 * rough)):
        line += smooth_noise(rng, W, scale) * amp
    line -= line.min()
    return line / line.max()


def main():
    rng = np.random.default_rng(SEED)
    y = np.linspace(0.0, 1.0, H, dtype=np.float32)[:, None, None]
    # Sky: blue at the top, paler toward the horizon, warm at the mountains' feet.
    sky = np.where(y < 0.2, SKY_TOP + (SKY_MID - SKY_TOP) * (y / 0.2), SKY_MID + (HAZE - SKY_MID) * np.clip((y - 0.2) / 0.14, 0, 1))
    img = np.broadcast_to(sky, (H, W, 3)).copy()
    # A few long, low clouds: pale smudges, blurred.
    cloud = Image.new("L", (W, H), 0)
    px = cloud.load()
    for _ in range(7):
        cx, cy = rng.integers(0, W), int(rng.uniform(0.04, 0.2) * H)
        for _ in range(int(rng.integers(9, 16))):
            ox, oy = int(rng.normal(0, 90)), int(rng.normal(0, 8))
            rx, ry = int(rng.uniform(40, 110)), int(rng.uniform(7, 15))
            for yy in range(-ry, ry + 1):
                for xx in range(-rx, rx + 1):
                    if (xx / rx) ** 2 + (yy / ry) ** 2 <= 1:
                        X, Y = cx + ox + xx, cy + oy + yy
                        if 0 <= X < W and 0 <= Y < H:
                            px[X, Y] = 255
    cloud = np.asarray(cloud.filter(ImageFilter.GaussianBlur(14)), np.float32)[:, :, None] / 255.0
    img = img + (np.array([255, 250, 240], np.float32) - img) * cloud * 0.55
    rows = np.arange(H, dtype=np.float32)[:, None]
    for colour, base, peak, rough in RIDGES:
        top = (base - peak * ridge_line(rng, rough)) * H  # per column: the row where the ridge starts
        inside = (rows >= top[None, :]).astype(np.float32)[:, :, None]
        # Haze eats the foot of every ridge: the colour at the crest, going to the valley haze 14 % of the height below it.
        depth = np.clip((rows - top[None, :]) / (0.11 * H), 0, 1)[:, :, None]
        body = colour + (HAZE - colour) * depth ** 1.4 * 0.85
        # Light on the crest: a thin paler band along the top edge.
        crest = np.clip(1.0 - (rows - top[None, :]) / 9.0, 0, 1)[:, :, None]
        body = body + (np.array([255, 250, 235], np.float32) - body) * crest * 0.18
        img = img * (1 - inside) + body * inside
    # Below the last ridge: the valley haze.
    below = np.clip((y - 0.44) / 0.1, 0, 1)
    img = img * (1 - below) + HAZE * below
    # Painted grain: low-frequency mottling and fine noise, so the gradients do not band.
    grain = np.asarray(Image.fromarray((rng.random((H // 8, W // 8)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), np.float32) / 255.0
    fine = rng.random((H, W)).astype(np.float32)
    img = img * (1 + ((grain - 0.5) * 0.05 + (fine - 0.5) * 0.02)[:, :, None])
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(OUT, quality=88, method=6)
    print("wrote", OUT, os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    main()
