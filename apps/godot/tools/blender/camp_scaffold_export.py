"""The camp's scaffolds as live 3D (docs/camp-3d-plan.md, phase 4): one scaffold per building look, built round that look's own box
(camp_scaffold.py) and exported on the same anchor as the building, so the game places it exactly where the building stands.
Writes apps/godot/art/camp_live/scaffolds/<id>_<look>.glb and adds a `scaffold` entry to each look in
apps/godot/data/camp_live_layout.json. Nothing else in the camp's art or layout changes, so this does not redo the camp export.

Run from the repo root (a few seconds; run it alone):
  blender -b --factory-startup --python apps/godot/tools/blender/camp_scaffold_export.py

Needs numpy for Blender's Python (see iso_export.py) and the layout camp_live_export.py wrote. Generated files: do not edit by hand.
"""

import json
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import camp_houses as houses  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_live_export as live  # noqa: E402
import camp_scaffold as scaffold  # noqa: E402
import iso_export as iso  # noqa: E402

SCAFFOLD_TRIS = 900  # one scaffold, at most (the style kit's draw-call and triangle budget has room for one at a time)
SUB = "scaffolds"


def bounds(verts):
    """The box of a look's vertices: (lo, hi) in kit px."""
    lo = Vector([min(v[i] for v in verts) for i in range(3)])
    hi = Vector([max(v[i] for v in verts) for i in range(3)])
    return lo, hi


def export_scaffold(id_, look, anchor, zt):
    """Builds and writes one scaffold; returns its triangle count."""
    building = houses.kit(id_, look)
    lo, hi = bounds(building.verts)
    k = ck.Kit(sum(map(ord, id_)) + look * 7)
    scaffold.build(k, lo, hi)
    objs = live.parts("%s_%d_scaffold" % (id_, look), k.verts, k.faces, k.cols, Vector((anchor.x, anchor.y, zt)), set(k.no_shadow))
    tri = sum(live.triangles(o.data) for o in objs)
    if tri > SCAFFOLD_TRIS:
        raise SystemExit("scaffold %s_%d has %d triangles, over the budget of %d" % (id_, look, tri, SCAFFOLD_TRIS))
    iso.export("%s/%s_%d" % (SUB, id_, look), objs)
    for o in objs:
        bpy.data.objects.remove(o)
    return tri


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(os.path.join(live.ROOT, SUB), exist_ok=True)
    iso.OUT = live.ROOT
    with open(live.LAYOUT) as f:
        layout = json.load(f)
    report = {}
    for id_, (at, ground_z, turn) in houses.PLACES.items():
        # The same anchor camp_live_export.py gave this building's own models: the centre of its look-1 footprint, at its terrace height.
        centre, _ = live.bbox_centre(houses.kit(id_, 1).verts)
        anchor = Vector((centre.x, centre.y, ground_z))
        for look in live.LOOKS:
            tri = export_scaffold(id_, look, anchor, ground_z)
            layout["buildings"][id_]["looks"][str(look)]["scaffold"] = {"model": "camp_live/%s/%s_%d" % (SUB, id_, look), "tris": tri}
            report["%s/%s_%d" % (SUB, id_, look)] = tri
    with open(live.LAYOUT, "w") as f:
        json.dump(layout, f, indent=1)
        f.write("\n")
    print("SCAFFOLDS done", json.dumps(report), flush=True)


if __name__ == "__main__":
    main()
