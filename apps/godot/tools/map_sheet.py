"""Packs what the world map draws over its ground into two pictures, so the graphics card gets it in a few orders instead of thousands:

  art/world/places.webp   every place of the liberation era (art/map/*.webp but the _modern ones), and what is drawn on and round them:
                          discs, plates, the letters of names and numbers, the icons of villages' needs
  art/world/life.webp     what moves: smoke, fire, flags, birds, beams and pools of light, as frames
  data/map-sheet.json     where each one is

Run it from apps/godot after a picture in art/map or art/icons changed (pnpm art:sheet); test_map_sheet.gd fails while it is stale.
"""
import hashlib
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

SUPER = 4
INK = (0x24, 0x15, 0x08)
# WarMap.PAPER and WarMap.INK.
PAPER = (0xfb, 0xf0, 0xd6)
CHART_INK = (0x2a, 0x16, 0x0d)
FONT = "fonts/IBMPlexSansArabic-Regular.ttf"
GLYPH_PX = 72
NEEDS = ["food", "funds", "wounded", "hammer", "power"]
FRAMES = 32


def white(alpha):
    """A white picture with `alpha` (0 to 1)."""
    out = np.full(alpha.shape + (4,), 255, np.uint8)
    out[..., 3] = np.clip(alpha * 255 + 0.5, 0, 255).astype(np.uint8)
    return Image.fromarray(out)


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return (x + 0.5) / w, (y + 0.5) / h


def disc(side=128):
    x, y = grid(side, side)
    r = np.hypot(x - 0.5, y - 0.5) * side
    return white(np.clip(side * 0.5 - 2 - r + 0.5, 0, 1))


def ring(side=256):
    """A ring 8% as thick as its radius (WarMap's marks)."""
    x, y = grid(side, side)
    r = np.hypot(x - 0.5, y - 0.5) * side
    out = side * 0.5 - 2
    return white(np.clip(out - r + 0.5, 0, 1) * np.clip(r - out * (1 - 0.077) + 0.5, 0, 1))


def hut(roof):
    """The mark of a camp on the chart, in units of its size: walls, or the roof that takes the camp's colour."""
    p = Pen(3.2, 3.0, 32, 1.6, 1.8)
    if roof:
        pts = [(-1.25, -0.2), (0, -1.5), (1.25, -0.2)]
        p.poly(pts, (255, 255, 255))
        p.line(pts, 0.196, (0x17, 0x0F, 0x08), closed=True)
    else:
        pts = [(-0.85, -0.2), (0.85, -0.2), (0.85, 0.9), (-0.85, 0.9)]
        p.poly(pts, PAPER)
        p.line(pts, 0.196, CHART_INK, closed=True)
    return p.picture()


def glow(middle, at, side=128):
    """The light of a lamp: 1 in the middle, `middle` at `at`, 0 at the rim."""
    x, y = grid(side, side)
    return white(np.interp(np.hypot(x - 0.5, y - 0.5) * 2, [0, at, 1], [1, middle, 0]))


def cloud(side=128):
    """A puff: a lump of a few round heads, lit from the upper left (Puffs.cloud)."""
    x, y = grid(side, side)
    inside = np.zeros((side, side))
    light = np.full((side, side), 0.8)
    for hx, hy, r in [(0.50, 0.52, 0.28), (0.34, 0.56, 0.20), (0.66, 0.58, 0.20), (0.42, 0.37, 0.20), (0.60, 0.36, 0.19)]:
        d = np.clip((np.hypot(x - hx, y - hy) / r - 0.62) / 0.5, 0, 1)
        here = 1 - d * d * (3 - 2 * d)
        lit = np.clip(0.86 - (x - hx + (y - hy) * 1.4) / r * 0.22, 0.6, 1)
        light = np.where(here > inside, lit, light)
        inside = np.maximum(inside, here)
    out = np.dstack([light, light, light, inside])
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8))


def beam(w=256, h=128):
    """A beam of light from the middle of the left side: brightest along its middle, gone at its end."""
    x, y = grid(w, h)
    across = np.abs(y * 2 - 1) / np.maximum(x, 1e-6)
    return white((1 - x) * np.clip(np.floor((1 - across) * 8 + 1), 0, 8) / 8 * (across <= 1))


class Pen:
    """Shapes on a canvas of `w` x `h` units, `px` px each, with the origin at (ox, oy) units."""

    def __init__(self, w, h, px, ox, oy):
        self.size = (round(w * px), round(h * px))
        self.k = px * SUPER
        self.o = (ox, oy)
        self.colour = np.zeros((self.size[1], self.size[0], 3))
        self.alpha = np.zeros((self.size[1], self.size[0]))

    def _lay(self, draw, colour, a):
        m = Image.new("L", (self.size[0] * SUPER, self.size[1] * SUPER))
        draw(ImageDraw.Draw(m))
        cover = np.asarray(m.resize(self.size, Image.BOX), float) / 255 * a
        total = cover + self.alpha * (1 - cover)
        c = np.array(colour, float)
        mixed = c * cover[..., None] + self.colour * (self.alpha * (1 - cover))[..., None]
        self.colour = np.where(total[..., None] > 0, mixed / np.maximum(total, 1e-9)[..., None], self.colour)
        self.alpha = total

    def _at(self, p):
        return ((p[0] + self.o[0]) * self.k, (p[1] + self.o[1]) * self.k)

    def poly(self, pts, colour, a=1.0):
        self._lay(lambda d: d.polygon([self._at(p) for p in pts], fill=255), colour, a)

    def line(self, pts, wide, colour, a=1.0, closed=False):
        pts = list(pts) + ([pts[0], pts[1]] if closed else [])

        def go(d):
            d.line([self._at(p) for p in pts], fill=255, width=max(1, round(wide * self.k)), joint="curve")
        self._lay(go, colour, a)

    def oval(self, at, rx, ry, colour, a=1.0):
        x, y = self._at(at)
        self._lay(lambda d: d.ellipse([x - rx * self.k, y - ry * self.k, x + rx * self.k, y + ry * self.k], fill=255), colour, a)

    def pill(self, box, r, colour, hole=None):
        def go(d):
            d.rounded_rectangle([*self._at(box[:2]), *(v - 1 for v in self._at(box[2:]))], r * self.k, fill=255)
            if hole:
                d.rounded_rectangle([*self._at(hole[:2]), *(v - 1 for v in self._at(hole[2:]))], hole[4] * self.k, fill=0)
        self._lay(go, colour, 1.0)

    def picture(self):
        # Where nothing is drawn the colour is the nearest thing's, so no dark rim shows when it is scaled.
        c = self.colour.copy()
        if (self.alpha > 0).any():
            c[self.alpha == 0] = c[self.alpha > 0].mean(0)
        return Image.fromarray(np.dstack([np.clip(c, 0, 255), self.alpha * 255 + 0.5]).astype(np.uint8))


def rgb(*c):
    return tuple(v * 255 for v in c)


def fire(i):
    """Three tongues, one in the other, 25 units wide (FortressAura.FIRE)."""
    p = Pen(60, 72, 3, 30, 70)
    t = math.tau * i / FRAMES
    wide = 25.0
    for k, colour, a in [(1.0, rgb(0.93, 0.33, 0.09), 0.95), (0.68, rgb(1.0, 0.63, 0.18), 0.97), (0.36, rgb(1.0, 0.93, 0.66), 1.0)]:
        for j in range(3):
            x = (j - 1) * wide * 0.52 * k
            high = wide * k * ((2.1 if j == 1 else 1.35) + 0.35 * math.sin(t * 2 + j * 2.1) + 0.2 * math.sin(t * 3 + j))
            lean = wide * 0.24 * math.sin(t + j)
            p.poly([(x - wide * 0.42 * k, 0), (x - wide * 0.34 * k, -high * 0.42), (x + lean, -high), (x + wide * 0.34 * k, -high * 0.42), (x + wide * 0.42 * k, 0)], colour, a)
    return p.picture()


def raven(i, n):
    flap = -1 + 2 * i / (n - 1)
    p = Pen(3.9, 2.0, 40, 1.95, 1.0)
    c = rgb(0.08, 0.06, 0.08)
    p.line([(x, y + f * flap) for x, y, f in [(-1.65, 0.1, -0.15), (-0.8, 0.0, -0.55), (0.0, 0.0, 0.0), (0.8, 0.0, -0.55), (1.65, 0.1, -0.15)]], 0.34, c)
    p.line([(-0.75, 0.1), (0.65, 0.0)], 0.42, c)
    return p.picture()


def stork(i, n):
    lift = -6 + 12 * i / (n - 1)
    p = Pen(38, 20, 6, 19, 10)
    p.line([(-15, 1 - lift), (-7, -lift * 0.6 - 1.5), (0, 0), (7, -lift * 0.6 - 1.5), (15, 1 - lift)], 4.6, rgb(0.13, 0.09, 0.07), 0.9)
    p.line([(-7, -lift * 0.6 - 1.5), (0, 0), (7, -lift * 0.6 - 1.5)], 2.4, (0xf3, 0xed, 0xe0))
    return p.picture()


def stork_shade():
    p = Pen(32, 10, 6, 16, 5)
    p.line([(-13, 1), (-6, -1), (0, 0), (6, -1), (13, 1)], 3.0, rgb(0.1, 0.06, 0.03))
    return p.picture()


def cloth(i):
    """A plain cloth in the wind, grey by its folds: the drawing gives it its colour (FlagCloth). The upper corner at the pole is (0, 0)."""
    p = Pen(100, 78, 1.6, 2, 9)
    phase = math.tau * i / FRAMES
    steps = 24
    top = [(96 * s / steps, math.sin(s / steps * 6.5 - phase) * 7 * s / steps) for s in range(steps + 1)]
    for s in range(steps):
        light = 255 * (1 + 0.16 * math.cos((s + 0.5) / steps * 6.5 - phase)) / 1.16
        a, b = top[s], top[s + 1]
        p.poly([a, (b[0] + 0.4, b[1]), (b[0] + 0.4, b[1] + 60), (a[0], a[1] + 60)], (light, light, light))
    p.line(top + [(x, y + 60) for x, y in reversed(top)], 2.4, INK, closed=True)
    return p.picture()


def pole():
    """The pole of a camp's flag, 190 units high, its foot at (0, 0)."""
    p = Pen(36, 208, 1.6, 18, 198)
    p.oval((0, 0), 16, 8, rgb(0.1, 0.06, 0.03), 0.3)
    p.line([(0, 0), (0, -190)], 9, INK)
    p.line([(0, 0), (0, -190)], 5, (0x5a + 0.18 * (255 - 0x5a), 0x3d + 0.18 * (255 - 0x3d), 0x22 + 0.18 * (255 - 0x22)))
    p.oval((0, -190), 5.5, 5.5, (0xd9, 0xa9, 0x3a))
    return p.picture()


def plate(ring):
    """A name plate 26 units high, 30 wide: its caps are 13 wide and the 4 in the middle stretch (MapSheet.plate)."""
    p = Pen(30, 26, 4, 0, 0)
    if ring:
        p.pill((0, 0, 30, 26), 13, (255, 255, 255), (3, 3, 27, 23, 10))
    else:
        p.pill((3, 3, 27, 23), 10, (255, 255, 255))
    return p.picture()


def glyphs():
    font = ImageFont.truetype(FONT, GLYPH_PX)
    out = {}
    for code in range(33, 127):
        ch = chr(code)
        x0, y0, x1, y1 = font.getbbox(ch, anchor="ls")
        m = Image.new("L", (x1 - x0 + 2, y1 - y0 + 2))
        ImageDraw.Draw(m).text((1 - x0, 1 - y0), ch, fill=255, font=font, anchor="ls")
        out[ch] = (white(np.asarray(m, float) / 255), (x0 - 1, y0 - 1))
    return out


def pack(pictures, wide, gap):
    """Places the pictures in a sheet `wide` px across, the tallest first, each as low as it goes. -> (sheet, {name: [x, y, w, h]})"""
    line = [(0, wide, 0)]
    spots = {}
    for name, im in sorted(pictures.items(), key=lambda e: (-e[1].height, -e[1].width, e[0])):
        w, h = im.width + gap, im.height + gap
        best = None
        for i, (x, _, _) in enumerate(line):
            if x + w > wide:
                break
            y = 0
            for a, b, top in line:
                if a < x + w and b > x:
                    y = max(y, top)
            if best is None or y + h < best[1] + h:
                best = (x, y)
        x, y = best
        spots[name] = [x + gap // 2, y + gap // 2, im.width, im.height]
        new = []
        for a, b, top in line:
            if b <= x or a >= x + w:
                new.append((a, b, top))
                continue
            if a < x:
                new.append((a, x, top))
            if b > x + w:
                new.append((x + w, b, top))
        new.append((x, x + w, y + h))
        line = sorted(new)
    high = max(s[1] + s[3] for s in spots.values()) + gap // 2
    sheet = Image.new("RGBA", (wide, (high + 3) // 4 * 4))
    for name, (x, y, _, _) in spots.items():
        sheet.paste(pictures[name].convert("RGBA"), (x, y))
    return sheet, spots


def main():
    pieces = sorted(f[:-5] for f in os.listdir("art/map") if f.endswith(".webp") and "_modern" not in f)
    made_of = {}
    places = {}
    for n in pieces:
        places[n] = Image.open(f"art/map/{n}.webp")
        made_of[f"art/map/{n}.webp"] = hashlib.md5(open(f"art/map/{n}.webp", "rb").read()).hexdigest()
    for n in NEEDS:
        places["icon_" + n] = Image.open(f"art/icons/{n}.webp").convert("RGBA").resize((128, 128), Image.LANCZOS)
        made_of[f"art/icons/{n}.webp"] = hashlib.md5(open(f"art/icons/{n}.webp", "rb").read()).hexdigest()
    places["disc"] = disc(256)
    places["ring"] = ring()
    places["hut"] = hut(False)
    places["hut_roof"] = hut(True)
    places["plate_ring"] = plate(True)
    places["plate_fill"] = plate(False)
    letters = glyphs()
    for ch, (im, _) in letters.items():
        places["glyph_%d" % ord(ch)] = im
    life = {"disc": disc(), "cloud": cloud(), "lamp": glow(0.42, 0.35), "dread": glow(0.45, 0.4), "beam": beam(), "pole": pole(), "stork_shade": stork_shade()}
    for i in range(FRAMES):
        life["fire_%d" % i] = fire(i)
        life["cloth_%d" % i] = cloth(i)
    for i in range(9):
        life["raven_%d" % i] = raven(i, 9)
    for i in range(13):
        life["stork_%d" % i] = stork(i, 13)
    data = {"madeOf": made_of, "glyphPx": GLYPH_PX, "glyphs": {str(ord(ch)): list(at) for ch, (_, at) in letters.items()}, "sheets": {}}
    for name, pictures, wide, gap in [("places", places, 4096, 14), ("life", life, 2048, 10)]:
        sheet, spots = pack(pictures, wide, gap)
        assert sheet.height <= 4096, sheet.size
        sheet.save(f"art/world/{name}.webp", quality=95, alpha_quality=100, method=6, exact=False)
        data["sheets"][name] = spots
        print(name, sheet.size, len(spots))
    json.dump(data, open("data/map-sheet.json", "w"), separators=(",", ":"), sort_keys=True)


if __name__ == "__main__":
    main()
