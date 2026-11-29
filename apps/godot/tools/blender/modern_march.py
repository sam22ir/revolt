"""The modern era's marching units on the world map (era plan): an infantry squad man, a sniper, a tank and the external logistics
truck, each as a sprite sheet in the camp's layout (CampLife): one cell per direction (8, the way the camp's walkers face) and, for
the walking troops, one per step of a 6-step walk. The cells are 168 px with the feet at (84, 138), as the colonial sheets are, so the
map draws them the same way. Vehicles have one row (they do not step; the map reads row 0 for them).

  python3 tools/blender/modern_march.py <out_dir> [kind ...]   each as <out_dir>/<kind>.webp, then <out_dir>/preview.png

Run from apps/godot with bpy (pip install bpy). Built from the same models as the modern base's units (modern_units.py and
modern_board.py), rendered with the board's camera so they sit on the same ground. Env: SAMPLES (default 48), CELL_RENDER (default 4x
the cell, so the sheet is downsampled and antialiased).
"""

import math
import os
import sys
import tempfile

import bpy  # noqa: I001  (bpy first: it puts bmesh and mathutils on the path)
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Matrix, Vector
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import modern_board as mb  # noqa: E402
import modern_units as mu  # noqa: E402

R = math.radians
STEPS, WAYS = 6, 8
CELL = 168
FOOT = (84, 138)
SCALE = int(os.environ.get("CELL_RENDER", "4"))
SAMPLES = int(os.environ.get("SAMPLES", "48"))
## Orthographic width (world units) each sheet is drawn at. Vehicles are longer, so they get a wider view; the map scales each
## kind's drawn size by its width against the infantry's (MarchColumn.size_factor).
KINDS = {
    "infantry": {"ortho": 3.6, "walks": True},
    "sniper": {"ortho": 3.6, "walks": True},
    "tank": {"ortho": 6.0, "walks": False},
    "truck": {"ortho": 9.5, "walks": False},
}


def soldier_for(kind: str) -> None:
    if kind == "sniper":
        mu.soldier((0.22, 0.27, 0.12), (0.17, 0.2, 0.08), headgear="cap", rifle="sniper", at=(0, 0, 0.0))
    else:
        mu.soldier((0.4, 0.36, 0.26), (0.16, 0.14, 0.12), headgear="helmet", rifle="rifle", at=(0, 0, 0.0))


def build_model(kind: str):
    """Builds the kind under a root empty (turned for each direction) and returns (root, hip pivots by side)."""
    root = bpy.data.objects.new("march_root", None)
    bpy.context.scene.collection.objects.link(root)
    before = set(bpy.data.objects.keys())
    if KINDS[kind]["walks"]:
        soldier_for(kind)
    elif kind == "tank":
        mb.tank()
    else:
        mu.truck_external()
    new = [bpy.data.objects[n] for n in bpy.data.objects.keys() if n not in before and bpy.data.objects[n].type == "MESH"]
    pivots = {}
    if KINDS[kind]["walks"]:
        for side in (1, -1):
            piv = bpy.data.objects.new(f"hip{side}", None)
            piv.location = (0, side * 0.12, 0.95)
            bpy.context.scene.collection.objects.link(piv)
            piv.parent = root
            pivots[side] = piv
        for o in new:
            side = 1 if o.location.y >= 0 else -1
            if o.name.startswith(("leg", "boot")) and o.location.z < 0.9:
                # The pivot sits unturned under the root, so undoing its offset is enough (its matrix is not evaluated yet).
                o.parent = pivots[side]
                o.matrix_parent_inverse = Matrix.Translation(-pivots[side].location)
    for o in new:
        if o.parent is None:
            o.parent = root
    return root, pivots


def pose(pivots: dict, step: int) -> None:
    """A walk: each leg swings from the hip, opposite legs in antiphase, and the body rises and falls with each step."""
    if not pivots:
        return
    p = math.tau * step / STEPS
    for side, piv in pivots.items():
        piv.rotation_euler = (0.0, R(24) * math.sin(p) * side, 0.0)


def render_cell(sc, root, c: int, out_path: str) -> None:
    root.rotation_euler = (0.0, 0.0, R(45 + 360 / WAYS * c))
    sc.render.filepath = out_path
    bpy.ops.render.render(write_still=True)


def cell_from(render_path: str, origin: tuple) -> Image.Image:
    """The rendered cell with its origin (the feet, at `origin` in render px) moved to the sheet's foot point, and downsampled to CELL."""
    src = Image.open(render_path).convert("RGBA")
    size = src.width
    target = (FOOT[0] / CELL * size, FOOT[1] / CELL * size)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(src, (round(target[0] - origin[0]), round(target[1] - origin[1])))
    return canvas.resize((CELL, CELL), Image.LANCZOS)


def origin_px(sc) -> tuple:
    """Where the world origin (the feet) lands in the render, in px from the top left."""
    co = world_to_camera_view(sc, sc.camera, Vector((0.0, 0.0, 0.0)))
    return (co.x * sc.render.resolution_x, (1.0 - co.y) * sc.render.resolution_y)


def sheet_for(kind: str, out_dir: str, tmp: str) -> Image.Image:
    cfg = KINDS[kind]
    rows = STEPS if cfg["walks"] else 1
    sc = mb.scene(cfg["ortho"], 0.0)
    sc.render.resolution_x = sc.render.resolution_y = CELL * SCALE
    sc.cycles.samples = SAMPLES
    root, pivots = build_model(kind)
    origin = origin_px(sc)
    sheet = Image.new("RGBA", (CELL * WAYS, CELL * rows), (0, 0, 0, 0))
    for r in range(rows):
        pose(pivots, r)
        for c in range(WAYS):
            path = os.path.join(tmp, f"{kind}_{r}_{c}.png")
            render_cell(sc, root, c, path)
            sheet.paste(cell_from(path, origin), (c * CELL, r * CELL))
            print("rendered", kind, "step", r, "way", c, flush=True)
    return sheet


def main() -> None:
    argv = sys.argv[1:]
    out_dir = argv[0]
    kinds = argv[1:] or list(KINDS)
    os.makedirs(out_dir, exist_ok=True)
    sheets = {}
    with tempfile.TemporaryDirectory() as tmp:
        for kind in kinds:
            sheet = sheet_for(kind, out_dir, tmp)
            sheet.save(os.path.join(out_dir, f"{kind}.webp"), "WEBP", quality=92, method=6)
            sheets[kind] = sheet
            print("wrote", kind, flush=True)
    # A preview for looking at: each kind's first row of directions, side by side on a dark ground.
    width = CELL * WAYS
    preview = Image.new("RGBA", (width, CELL * len(kinds)), (60, 52, 40, 255))
    for i, kind in enumerate(kinds):
        preview.alpha_composite(sheets[kind].crop((0, 0, width, CELL)), (0, i * CELL))
    preview.convert("RGB").save(os.path.join(out_dir, "preview.png"))


if __name__ == "__main__":
    main()
