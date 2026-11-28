#!/usr/bin/env python3
"""Draws the modern era's UI kit (art/kit_modern/): the same pieces as art/kit/, under the same names and nine-slice sizes, so
HudTheme only swaps the folder. Dark navy steel panels in gold frames and glossy buttons (era plan, phase 5; the look Samir chose
from his reference screenshot). No flags or national emblems.

Run: python3 apps/godot/tools/ui/build_modern_kit.py, then `godot --headless --import`. Needs Pillow (for the two fills).
"""
import random
from pathlib import Path

from PIL import ImageOps

import build_fills as bfill
import build_frames as bf
from build_icons import circ, poly, rect

OUT = Path(__file__).resolve().parents[2] / "art" / "kit_modern"
bf.OUT = OUT

GOLD = ("#c49a45", "#ffe39a", "#4f3810")
GOLD_WARM = ("#e0b04a", "#fff0b8", "#6a4510")
STEEL = ("#34445e", "#8197ba", "#0b111c")
DARK_FACE = ["#0b111c", "#111a29", "#172236"]

bf.KINDS = {
    # Green goes: the screenshot's glossy royal blue.
    "green": (["#5a9cec", "#2f6fc6", "#1f53a0"], ["#b4d6ff", "#14336a"], ["#12295a", "#0a1834"]),
    "lit": (["#f4d27a", "#d6a843", "#a87b22"], ["#fff3c4", "#5a3c0c"], ["#4f3510", "#2e1f08"]),
    "wood": (["#43557a", "#2f3e5a", "#222e45"], ["#9aafd2", "#141d2c"], ["#121a28", "#0a0f18"]),
    "blue": (["#4fa3b8", "#2f7d92", "#22606f"], ["#a6e0ec", "#163f49"], ["#133a43", "#0a2329"]),
    "red": (["#e0574a", "#b8302a", "#8e221d"], ["#ffaca0", "#5c1410"], ["#4f120e", "#2e0907"]),
    "amber": (["#f2c25a", "#d39a2c", "#a8741c"], ["#fff0b8", "#6a4510"], ["#5a3a0e", "#352207"]),
    "grey": (["#5c6473", "#4a515e", "#3d434e"], ["#848c9a", "#2c313a"], ["#262a32", "#16191e"]),
}


def corner_studs(f, c, colour=GOLD):
    """A small gold diamond in each corner, over the rim: the screenshot's framed-plate look."""
    s = f.w
    face, lit, low = colour

    def stud(tf):
        f.fill(poly([(c * .5, c * .18), (c * .82, c * .5), (c * .5, c * .82), (c * .18, c * .5)]), bf.INK, 1, tf)
        f.shape(poly([(c * .5, c * .26), (c * .74, c * .5), (c * .5, c * .74), (c * .26, c * .5)]), f.lin([lit, face, low], 0, c * .26, 0, c * .74), "", 0, False, tf)

    bf.corner(f, stud)
    return s


def band():
    c, t = 40, 96
    f = bf.panel_frame("frame_band", c, t, 12, 7, 6, GOLD, shade=.55)
    f.write()


def sheet():
    """The big cards and pages: a double gold frame (a wide rim, a dark gap, a thin line) with studs at the corners."""
    c, t = 72, 96
    f = bf.panel_frame("frame_sheet", c, t, 14, 9, 7, GOLD, 3.5, .6)
    s = f.w
    bf.shell(f, (19, 19, s - 19, s - 26, 6), (21.5, 21.5, s - 21.5, s - 28.5, 4), GOLD[0])
    f.line(f"M24 21H{s - 24}", GOLD[1], 1, .5)
    corner_studs(f, 30)
    f.write()


def card():
    c, t = 48, 48
    bf.panel_frame("frame_card", c, t, 14, 4, 5, STEEL).write()


def plate(name, warm=False):
    c, t = 26, 32
    bf.panel_frame(name, c, t, 10, 4, 4, GOLD_WARM if warm else STEEL, 3, .45).write()


def inset():
    c, t = 22, 32
    f = bf.panel_frame("frame_inset", c, t, 8, 2.5, 0, ("#1a2333", "#05080f", "#0b111c"), 3, .8)
    s = f.w
    f.line(f"M10 {s - 4.4}H{s - 10}", "#8197ba", 1.6, .45)
    f.write()


def portrait():
    c, t = 34, 32
    bf.panel_frame("frame_portrait", c, t, 10, 6, 4, GOLD, shade=.45).write()


def tile(name, on):
    c, t = 34, 32
    if on:
        f = bf.panel_frame(name, c, t, 12, 6, 5, GOLD_WARM, shade=.1)
        s = f.w
        for k in (0, 1, 3):
            g = f.alpha("#ffd98a", 0, 12, 0, 36, .3, 0)
            f.fill(poly([(16, 12), (s - 16, 12), (s - 32, 32), (32, 32)]), g, 1, f.side(k))
    else:
        f = bf.panel_frame(name, c, t, 12, 4, 5, STEEL)
    f.write()


def tabbar():
    """Navy steel running off the screen at the sides and the foot, under a gold line (nine-slice 44)."""
    s = 136
    f = bf.Frame("tabbar", s)
    r = 14
    f.fill(bf.path_round(0, 0, s, s + 60, r), bf.INK)
    f.shape(bf.path_round(0, 3, s, s + 60, r - 1), f.lin([GOLD[1], GOLD[0], GOLD[2]], 0, 3, 0, 10), "", 0, False)
    f.fill(bf.path_round(0, 9, s, s + 60, r - 3), bf.INK)
    f.shape(bf.path_round(0, 10.5, s, s + 60, r - 4), f.lin(["#243149", "#1b2538", "#141c2b", "#0f1622"], 0, 10, 0, s), "", 0, False)
    f.write()


def topboard():
    """Hangs from the screen's top edge, a gold lip at its foot (nine-slice 44)."""
    s = 136
    f = bf.Frame("topboard", s)
    r = 14
    f.fill(bf.path_round(0, -60, s, s, r), bf.INK)
    f.shape(bf.path_round(0, -60, s, s - 3, r - 1), f.lin([GOLD[1], GOLD[0], GOLD[2]], 0, s - 12, 0, s - 3), "", 0, False)
    f.fill(bf.path_round(0, -60, s, s - 10, r - 2), bf.INK)
    f.shape(bf.path_round(0, -60, s, s - 11.5, r - 3), f.lin(["#0f1622", "#141c2b", "#1b2538", "#243149"], 0, 0, 0, s - 12), "", 0, False)
    f.write()


def gauge():
    bf.rounded("gauge", 88, 84, 20, STEEL, DARK_FACE, 5)
    bf.rounded("gauge_warm", 88, 84, 20, GOLD_WARM, DARK_FACE, 5)
    f = bf.Frame("gauge_fill", 72, 62)
    f.shape(rect(0, 0, 72, 62, 14), f.lin(["#ffffff", "#dedede", "#b4b4b4", "#949494"], 0, 0, 0, 62), "", 0, False)
    f.fill(rect(3, 3, 66, 20, 10), f.alpha("#ffffff", 0, 3, 0, 23, .55, .05))
    f.write()


def toggle():
    for name, rim, face in (("switch_off", "#2c3a52", ["#05080f", "#111a29"]), ("switch_on", "#14336a", ["#1f53a0", "#4f8fe0"])):
        f = bf.Frame(name, 108, 72)
        f.fill(rect(0, 0, 108, 72, 36), bf.INK)
        f.shape(rect(3, 3, 102, 66, 33), rim, "", 0, False)
        f.fill(rect(6, 6, 96, 60, 30), bf.INK)
        f.shape(rect(8, 8, 92, 56, 28), f.lin(face, 0, 8, 0, 64), "", 0, False)
        f.write()
    f = bf.Frame("switch_knob", 72)
    f.fill(circ(36, 37, 33), bf.INK)
    f.shape(circ(36, 38.5, 29.5), GOLD[2], "", 0, False)
    f.fill(circ(36, 34.5, 30), bf.INK)
    f.shape(circ(36, 34, 28), f.lin(["#fff3c4", "#e8c46a", "#b8892e"], 0, 6, 0, 62), "", 0, False)
    f.shape(circ(36, 34, 21), f.lin(["#d6a843", "#f6dc8e"], 0, 12, 0, 56), "", 0, False)
    f.line("M17 25A23 23 0 0 1 36 10", "#ffffff", 4, .8)
    f.write()


def progress():
    """Gold, as in the screenshot."""
    f = bf.Frame("progress_fill", 48, 32)
    f.shape(rect(0, 0, 48, 32, 3), f.lin(["#ffe59a", "#f0c25a", "#c8922e", "#8e6118"], 0, 0, 0, 32), "", 0, False)
    f.fill(rect(0, 3, 48, 6, 2), "#ffffff", .4)
    f.write()


def fills():
    """The two materials: brushed navy steel, the board a step lighter than the cloth (the sections on it)."""
    def steel(seed, base, light, dark):
        rng = random.Random(seed)
        img = ImageOps.colorize(bfill.fbm(rng, 512, 512, ((256, 64), (128, 16))), dark, light, base)
        return bfill.strokes(img, rng, 260, (40, 160), 0, 1.2, [(255, 255, 255, 7), (0, 0, 0, 12)])

    for name, img in (("board", steel("m-board", "#1c2639", "#202b40", "#182134")), ("cloth", steel("m-cloth", "#131b2a", "#162030", "#101725"))):
        path = OUT / f"fill_{name}.webp"
        img.save(path, quality=95, method=6)


def main():
    OUT.mkdir(exist_ok=True)
    for old in OUT.glob("*.svg"):
        old.unlink()
    bf.INK = "#04070d"
    band(); sheet(); card(); plate("frame_plate"); plate("frame_plate_warm", True); inset(); portrait()
    tile("frame_tile", False); tile("frame_tile_on", True)
    bf.rounded("pill", 96, 84, 30, STEEL, DARK_FACE)
    bf.rounded("frame_cell", 88, 88, 14, STEEL, DARK_FACE, 4)
    bf.rounded("tag", 64, 60, 12, GOLD, DARK_FACE, 4)
    for kind in bf.KINDS:
        for down in (False, True):
            bf.button(kind, down)
    for down in (False, True):
        bf.round_button("round", "wood", down)
        bf.round_button("round_big", "lit", down, 384)
        bf.round_button("round_red", "red", down)
    progress(); tabbar(); topboard(); gauge(); toggle(); fills()
    print(f"{len(list(OUT.glob('*.svg')))} pieces, {sum(p.stat().st_size for p in OUT.glob('*')) // 1024} KB")


if __name__ == "__main__":
    main()
