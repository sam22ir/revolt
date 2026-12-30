#!/usr/bin/env python3
"""Cuts the camp's painted icons (art/icons/*.webp) and the app's own icon (art/app_icon/) out of the pictures in tools/icons/source/.

The sheets were made with Lamsa Studio (an image model): painted icons in a grid on flat magenta, sheets 2 to 8 with sheet 1 as their
reference, so they are one hand. To replace or add one, make a sheet the same way, name its cells in SHEETS (None: not used) and run
`python3 apps/godot/tools/icons/cut_icons.py`, then `godot --headless --import`. Needs Pillow, numpy and scipy.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

HERE = Path(__file__).resolve().parent
GODOT = HERE.parents[1]
OUT = GODOT / "art" / "icons"
APP = GODOT / "art" / "app_icon"
SIZE = 256
SHEETS = {
    "sheet_1": [["food", "materiel", "funds"], [None, "heroes", None], ["reports", "map", "base"]],
    "sheet_2": [["settings", "gift", "bag"], ["goals", "book", "banner"], ["trophy", "power", "marches"]],
    "sheet_3": [["upgrade", "hammer", "builders"], ["train", "storage", "hourglass"], ["clock", "lock", "search"]],
    "sheet_4": [["chat", None, None], [None, "link", "music"], ["effects", "offline", "wounded"]],
    "sheet_5": [["victory", "defeat", "gone"], ["avatar", "back", "chevron"], ["npc_patrol", "npc_convoy", "npc_outpost"]],
    "sheet_6": [["npc_garrison", "npc_fortified_line", "troop_infantry"], ["troop_scouts", "troop_porters", "neighbours"], ["alarm", "shards", "alliance"]],
    "sheet_7": [["support", "xp"], [None, "crate"]],
    "sheet_8": [["info", "help"], ["language", "troop_heavy"]],
    "sheet_9": [["radio", "newspaper"], ["share", "lend_hand"]],
    "sheet_10": [["ship", "season", "troop_saboteurs"], ["gear_cloak", "gear_boots", "gear_satchel"], ["gear_compass", "gear_dagger", "contest"]],
}


def cut(rgb):
    """Alpha and colour of a cell: what is magenta goes, and its pink is taken out of the edge."""
    c = rgb.astype(np.float32) / 255.0
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    # How magenta a pixel is: both red and blue well above green, and close to each other.
    pink = np.clip(np.minimum(r, b) - g, 0, 1)
    backdrop = pink > 0.62
    # Only the rim of the backdrop is a mix to undo; a violet stone further in stays as it is.
    near = np.array(Image.fromarray((backdrop * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 0
    alpha = np.where(near, np.clip(1.0 - pink / 0.86, 0, 1), 1.0)
    alpha = np.clip((alpha - 0.10) / 0.80, 0, 1)
    colour = c.copy()
    spill = np.where(near, pink, 0.0)
    colour[..., 0] -= spill
    colour[..., 2] -= spill
    # Every icon has a dark outline: its rim takes that ink, so no light fringe is left on a dark board.
    rim = (near & (alpha < 0.98))[..., None]
    colour = np.where(rim, np.minimum(colour, np.array([0.24, 0.15, 0.09], np.float32)), colour)
    return alpha, np.clip(colour, 0, 1)


def icons():
    OUT.mkdir(parents=True, exist_ok=True)
    for sheet, rows in SHEETS.items():
        rgb = np.array(Image.open(HERE / "source" / f"{sheet}.jpg").convert("RGB"))
        alpha, colour = cut(rgb)
        high, wide = rgb.shape[0] / len(rows), rgb.shape[1] / len(rows[0])
        # An icon may reach over its cell's edge: each shape belongs whole to the cell its middle is in.
        shapes, count = ndimage.label(ndimage.binary_dilation(alpha > 0.3, iterations=2))
        middles = ndimage.center_of_mass(shapes > 0, shapes, range(1, count + 1))
        sizes = ndimage.sum(alpha > 0.3, shapes, range(1, count + 1))
        owner = np.full(count + 1, -1)
        for i, ((my, mx), size) in enumerate(zip(middles, sizes), 1):
            if size > 120:
                owner[i] = int(my // high) * len(rows[0]) + int(mx // wide)
        cells = owner[shapes]
        for y, names in enumerate(rows):
            for x, name in enumerate(names):
                if name is None:
                    continue
                a = np.where(cells == y * len(names) + x, alpha, 0)
                ys, xs = np.nonzero(a > 0.4)
                y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
                a = np.where(a < 0.03, 0, a)
                img = Image.fromarray((np.dstack([colour, a])[y0:y1, x0:x1] * 255 + 0.5).astype(np.uint8), "RGBA")
                side = round(max(img.size) * 1.03)
                square = Image.new("RGBA", (side, side), (40, 25, 15, 0))
                square.paste(img, ((side - img.width) // 2, (side - img.height) // 2))
                square.resize((SIZE, SIZE), Image.LANCZOS).save(OUT / f"{name}.webp", quality=92, method=6)


def app():
    """The launcher's pictures. Android cuts a circle or a squircle out of the middle two thirds of the layered one, so the painting is set
    a little larger than that and its edges are mirrored outwards."""
    APP.mkdir(parents=True, exist_ok=True)
    art = Image.open(HERE / "source" / "app_icon.jpg").convert("RGB")
    art.resize((192, 192), Image.LANCZOS).save(APP / "icon_192.png")
    art.resize((512, 512), Image.LANCZOS).save(APP / "icon_512.png")
    inner = 330
    pad = (432 - inner) // 2
    a = np.pad(np.array(art.resize((inner, inner), Image.LANCZOS)), ((pad, pad), (pad, pad), (0, 0)), mode="reflect")
    Image.fromarray(a).save(APP / "layer_back_432.png")
    # All of it is in the back layer: a front layer has to exist, so it is empty.
    Image.new("RGBA", (432, 432), (0, 0, 0, 0)).save(APP / "layer_front_432.png")


if __name__ == "__main__":
    icons()
    app()
    print("wrote", len(list(OUT.glob("*.webp"))), "icons")
