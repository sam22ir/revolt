"""Renders the figures in visuals/figures/ from their figure.json. Run from apps/godot (or `pnpm art:figure <id ...>` from the root):

  blender -b -P tools/blender/figure_render.py -- [id ...]             the clips' sheets, beside each figure.json
  blender -b -P tools/blender/figure_render.py -- draft <out.png> <id> [clip] [ways 5,6]    a quick look at one clip

No ids: every figure. DRAFT=1 renders rougher and about four times quicker. For each clip it writes <clip>.webp, a sheet with a row per
frame and a column per direction (0 is to the right of the screen, anticlockwise: 2 away, 4 left, 6 towards the viewer), and into
sheets.json what the game needs to read it: the cell's size, where the feet stand in it, and how far one cycle of a walk carries.
"""

import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix  # noqa: E402

import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402
import figure_fight as fight  # noqa: E402
import figure_parts as parts  # noqa: E402
import figure_pose as fp  # noqa: E402

ROOT = os.path.join(os.getcwd(), "visuals", "figures")
# The room each cell has while it is rendered, and the feet in it; the sheet is then cut to what the clip really uses.
ROOM, FEET = (152, 136), (76, 104)
ROWS_AT_ONCE = 4
INK_WEIGHT = 0.62
# Painting px to world units (CampArt.WORLD_PER_PX).
WORLD_PER_PX = 0.5


# LAND=vietnam or LAND=island renders the people as that land dresses them: visuals/figures_<land>/wears.json says what is different, and
# the sheets go beside it. Without it, the first land's.
LAND = os.environ.get("LAND", "")
OUT = os.path.join(os.getcwd(), "visuals", "figures" + ("_" + LAND if LAND else ""))


def wears():
    return json.load(open(os.path.join(OUT, "wears.json")))["wears"] if LAND else {}


def load(name):
    spec = json.load(open(os.path.join(ROOT, name, "figure.json")))
    if LAND and name in wears():
        spec["wears"] = {k: v for k, v in {**spec["wears"], **wears()[name]}.items() if v != ""}
    return spec


def place(k, col, row, way, size, turn=0.0, cell=(ROOM, FEET)):
    (w, h), feet = cell
    at = k.ground(col * w + feet[0], row * h + feet[1], 0.0)
    # Screen right is the ground direction (1, 1): 45 degrees.
    k.frame = Matrix.Translation(at) @ Matrix.Rotation(math.radians(45 + 45 * way + turn), 4, "Z") @ Matrix.Scale(size, 4)


def room(spec):
    """The room for one picture and the feet in it; "room" in a figure.json makes it smaller (quicker) or larger than usual."""
    w, h = spec.get("room", ROOM)
    return (w, h), ((w // 2, h - ROOM[1] + FEET[1]) if "room" in spec else FEET)


def px(spec):
    """Sheet px per painting px. "detail" in a figure.json draws it finer than the camp's people: the battle shows its figures nearer."""
    return cr.OUT * float(spec.get("detail", 1.0))


def joints(clip, t):
    if clip["motion"].startswith("fight:") or any(k in clip for k in ("gun", "flat", "from", "to", "lean")):
        return fight.pose(clip, t)
    return fp.pose(clip["motion"], t, float(clip.get("calm", 1.0)), clip.get("ease"))


def draw_clip(s, mat, name, spec, clip, ways):
    """Every cell of a clip at the final scale, as an array [frame][way] of pictures with room round them."""
    n = int(clip["frames"])
    rows = []
    for start in range(0, n, ROWS_AT_ONCE):
        frames = range(start, min(n, start + ROWS_AT_ONCE))
        k = ck.Kit(1, ck.BODY)
        for r, f in enumerate(frames):
            for c, way in enumerate(ways):
                place(k, c, r, way, float(spec.get("size", 1.0)), float(spec.get("turn", 0.0)), room(spec))
                # The same dice for every cell, so cloth and colours do not flicker from frame to frame.
                k.rng.seed(sum(map(ord, name)))
                if spec.get("build"):
                    parts.WITHOUT_BONES[spec["build"]](k, spec, f / n)
                else:
                    # A clip played once ends on its last pose; one that goes round stops a frame short of its first.
                    parts.person(k, {**spec["wears"], **clip.get("wears", {})}, joints(clip, f / (n - 1 if clip.get("once") else n)), f / n)
        obj = cr.add("figures", k, mat)
        img, _ = cr.shoot(s, (0, 0, room(spec)[0][0] * len(ways), room(spec)[0][1] * len(frames)), px(spec) * cr.SHRINK, INK_WEIGHT * max(1.0, float(spec.get("detail", 1.0)) * 0.85))
        bpy.data.objects.remove(obj)
        rows.append(camp_ink.shrink(img, cr.SHRINK))
    return np.concatenate(rows)


def cut(sheet, frames, ways, scale, cell):
    """The sheet cut to the smallest cell that holds every picture, and where the feet are in that cell."""
    (w, h), feet = cell
    w, h = int(w * scale), int(h * scale)
    cells = sheet[:h * frames, :w * ways].reshape(frames, h, ways, w, 4).transpose(0, 2, 1, 3, 4)
    seen = np.argwhere(cells[..., 3].max((0, 1)) > 0.01)
    (y0, x0), (y1, x1) = np.maximum(seen.min(0) - 2, 0), np.minimum(seen.max(0) + 3, (h, w))
    if x0 == 0 or y0 == 0 or x1 == w or y1 == h:
        print("WARNING: the figure reaches the edge of its cell: make ROOM bigger", flush=True)
    cells = cells[:, :, y0:y1, x0:x1]
    ch, cw = int(y1 - y0), int(x1 - x0)
    out = cells.transpose(0, 2, 1, 3, 4).reshape(ch * frames, cw * ways, 4)
    return out, [cw, ch], [round(feet[0] * scale - float(x0), 1), round(feet[1] * scale - float(y0), 1)]


def render(s, mat, name):
    spec, sheets = load(name), {}
    os.makedirs(os.path.join(OUT, name), exist_ok=True)
    for clip_name, clip in spec["clips"].items():
        ways = clip.get("ways", list(range(8)))
        sheet, cell, foot = cut(draw_clip(s, mat, name, spec, clip, ways), int(clip["frames"]), len(ways), px(spec), room(spec))
        cr.webp(os.path.join(OUT, name, clip_name + ".webp"), sheet, 92)
        entry = {"cell": cell, "foot": foot}
        if "stride" in clip:
            entry["stride"] = clip["stride"] * WORLD_PER_PX
        elif clip_name == "walk":
            entry["stride"] = round(fp.stride(clip["motion"], clip.get("ease")) * float(spec.get("size", 1.0)) * WORLD_PER_PX, 2)
        sheets[clip_name] = entry
        mb = sheet.shape[0] * sheet.shape[1] * 4 / 1e6
        print("FIGURE %s/%s: %d frames, %d ways, cell %s, %.1f MB on the phone %s" % (name, clip_name, clip["frames"], len(ways), cell, mb, entry.get("stride", "")), flush=True)
    with open(os.path.join(OUT, name, "sheets.json"), "w") as f:
        json.dump(sheets, f, indent=1, sort_keys=True)
        f.write("\n")
    # A clip taken out of figure.json takes its picture with it.
    for file in os.listdir(os.path.join(OUT, name)):
        if file.endswith(".webp") and file[:-5] not in sheets:
            os.remove(os.path.join(OUT, name, file))
            extra = os.path.join(OUT, name, file + ".import")
            if os.path.exists(extra):
                os.remove(extra)


def draft(s, mat, args):
    out, name = args[0], args[1]
    spec = load(name)
    clip_name = args[2] if len(args) > 2 else next(iter(spec["clips"]))
    clip = dict(spec["clips"][clip_name], frames=int(os.environ.get("FRAMES", 8)))
    ways = [int(v) for v in args[3].split(",")] if len(args) > 3 else [0, 5, 6]
    img = draw_clip(s, mat, name, spec, clip, ways)
    # Time runs to the right.
    w, h = int(room(spec)[0][0] * px(spec)), int(room(spec)[0][1] * px(spec))
    n = clip["frames"]
    cells = img[:h * n, :w * len(ways)].reshape(n, h, len(ways), w, 4).transpose(2, 1, 0, 3, 4).reshape(h * len(ways), w * n, 4)
    a = cells[..., 3:]
    camp_ink.write(out, cells[..., :3] * a + np.array([0.80, 0.66, 0.49]) * (1 - a))


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    s, mat = cr.setup(), cr.material()
    if args and args[0] == "draft":
        return draft(s, mat, args[1:])
    if LAND and not args:
        args = sorted(wears())
    for name in args or sorted(d for d in os.listdir(ROOT) if "build" in (spec := load(d)) or "wears" in spec):
        render(s, mat, name)


if __name__ == "__main__":
    main()
