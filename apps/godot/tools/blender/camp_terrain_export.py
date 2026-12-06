"""The camp's terrain chunks as live 3D (docs/camp-3d-plan.md, phase 4c): rebuilds the ground exactly as camp_live_export.py does and
writes apps/godot/art/camp_live/terrain/c_<i>_<j>.glb again, then updates only the `terrain` list of
apps/godot/data/camp_live_layout.json. Nothing else in the camp's art or layout changes, so this does not redo the camp export.
Use it after a change to the terrain's mesh export (its normals, its decimation) or to camp_terrain.py.

Run from the repo root (about a minute; run it alone):
  blender -b --factory-startup --python apps/godot/tools/blender/camp_terrain_export.py

Needs numpy for Blender's Python (see iso_export.py) and the layout camp_live_export.py wrote. Generated files: do not edit by hand.
"""

import json
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import camp_live_export as live  # noqa: E402
import camp_terrain as land  # noqa: E402
import iso_export as iso  # noqa: E402


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(os.path.join(live.ROOT, "terrain"), exist_ok=True)
    iso.OUT = live.ROOT
    with open(live.LAYOUT) as f:
        layout = json.load(f)
    ground = live.RecKit(7)  # the same seed and build as camp_live_export.py's ground
    land.build(ground)
    layout["terrain"] = live.terrain_chunks(ground)
    with open(live.LAYOUT, "w") as f:
        json.dump(layout, f, indent=1)
        f.write("\n")
    print("TERRAIN done", len(layout["terrain"]), "chunks", sum(c["tris"] for c in layout["terrain"]), "tris", flush=True)


if __name__ == "__main__":
    main()
