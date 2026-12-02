"""The real camp as live 3D (docs/camp-3d-plan.md, phase 2a): the terrain in chunks, every building at each of its four looks, the
unbuilt plots and the HQ house, and the camp's repeated props. Writes apps/godot/art/camp_live/*.glb and the layout the dev scene
reads, apps/godot/data/camp_live_layout.json (generated: do not edit it by hand).

Run from the repo root (about a minute on the 2-core machine; run it alone):
  blender -b --factory-startup --python apps/godot/tools/blender/camp_live_export.py

Needs numpy for Blender's Python (see iso_export.py). Units: one Blender unit is one kit px; the models are exported in metres
(PX = 1 / 25 m per px, as iso_export.py). Every building glb is centred on the same anchor for all its looks (the centre of the
look-1 footprint, at the terrace height), so an upgrade swaps the model in place. The layout gives each anchor in Godot metres: x
right, z towards the viewer (Godot z = -Blender y), y up. A building or plot's `y` is its terrace height. Props carry a `scale` that
maps the unit model (pine h 150 r 44 px, crate 30 x 28 x 25 px, barrel r 13 h 32 px) to the camp's own size.
Nothing here is a face, flag, insignia or real place (GDD 6).
"""

import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import camp_houses as houses  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_terrain as land  # noqa: E402
import guide_pieces  # noqa: E402
import iso_export as iso  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "art", "camp_live"))
LAYOUT = os.path.normpath(os.path.join(HERE, "..", "..", "data", "camp_live_layout.json"))
PX = iso.PX
LOOKS = (1, 2, 3, 4)
TERRAIN_CELL_M = 30.0  # the terrain is cut into chunks this big, in metres
TERRAIN_TRIS = 3500  # a chunk is decimated to about this many triangles at most
BUILDING_TRIS = 4000  # one building look, eave tiles included (docs/camp-3d-plan.md, style kit)
PROP_UNIT = {"pine": (150.0, 44.0), "crate": (30.0, 28.0, 25.0), "barrel": (13.0, 32.0)}
HOUSE_NUDGE_PX = (140.0, 80.0)  # the 2D game's house sits this far from the command post's point (its world units doubled to px)
# Loops of soldiers walking the yard: the centre in painting px (on the yard's ground), the radius and speed in metres.
LOOPS = [
    {"id": "yard_a", "centre": (560.0, 1200.0), "radius_m": 6.0, "soldiers": 12, "speed_m": 1.4, "clockwise": False},
    {"id": "yard_b", "centre": (1010.0, 1100.0), "radius_m": 3.6, "soldiers": 8, "speed_m": 1.2, "clockwise": True},
]
# The unbuilt plot's ground: a dirt square this much bigger than the footprint, with a plank edge, four stakes and a low rope.
PLOT_MARGIN = 1.12
# A fake camp for the dev scene: level per building id. Level 0 shows the plot (the HQ shows its house).
DEV_LEVELS = {"hq": 0, "barracks": 1, "armory": 3, "academy": 6, "hero_hall": 9, "treasury": 0, "farm": 9, "watchtower": 0, "infirmary": 0}


class RecKit(ck.Kit):
    """The camp's ground kit: it keeps the repeated props (pines, crates, barrels) as positions and leaves them out of the
    terrain mesh, so the MultiMesh props are drawn once and not twice."""

    def __init__(self, seed):
        super().__init__(seed)
        self.props = {"pine": [], "crate": [], "barrel": []}

    def pine(self, at, h=150.0, r=44.0):
        self.props["pine"].append({"at": Vector(at), "scale": (r / PROP_UNIT["pine"][1], h / PROP_UNIT["pine"][0], r / PROP_UNIT["pine"][1]), "turn": 0.0})

    def crate(self, at, size, turn=0.0):
        sx, sy, sz = size
        ux, uy, uz = PROP_UNIT["crate"]
        self.props["crate"].append({"at": Vector(at), "scale": (sx / ux, sz / uz, sy / uy), "turn": turn})

    def barrel(self, at, r=13.0, h=32.0):
        ur, uh = PROP_UNIT["barrel"]
        self.props["barrel"].append({"at": Vector(at), "scale": (r / ur, h / uh, r / ur), "turn": 0.0})


def ground_point(px, py, z):
    return ck.Kit(1).ground(px, py, z)


def godot_xz(v):
    """A kit point (px, Blender axes) as Godot metres [x, z], and its height (y)."""
    return [round(v[0] * PX, 3), round(-v[1] * PX, 3)], round(v[2] * PX, 3)


def parts(name, verts, faces, cols, anchor, no_shadow):
    """The body and the eave tiles of a kit, as two objects, in metres about `anchor` (px, Blender axes; z = terrace height).
    The faces in `no_shadow` (the eave tiles) are a second object, which casts no shadow."""
    def part(idx):
        used = sorted({v for i in idx for v in faces[i]})
        remap = {v: j for j, v in enumerate(used)}
        pts = [(verts[v] - anchor) * PX for v in used]
        return pts, [[remap[v] for v in faces[i]] for i in idx], [cols[i] for i in idx]

    # The canvas is its own object, smoothed over the folds (a wider angle than the walls, so its quads do not show as squares).
    cloth = [i for i in range(len(faces)) if i not in no_shadow and iso.kind_of(cols[i]) == "canvas"]
    body = [i for i in range(len(faces)) if i not in no_shadow and i not in set(cloth)]
    tiles = sorted(no_shadow)
    out = [iso.place(name, iso.build_mesh(name, *part(body)))]
    if cloth:
        out.append(iso.place(name + "_canvas", iso.build_mesh(name + "_canvas", *part(cloth), smooth_deg=80.0)))
    if tiles:
        out.append(iso.place(name + "_tiles", iso.build_mesh(name + "_tiles", *part(tiles))))
    return out


def bbox_centre(verts):
    lo = [min(v[i] for v in verts) for i in range(3)]
    hi = [max(v[i] for v in verts) for i in range(3)]
    return Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2])), Vector((hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]))


def export_building(id_, look, anchor, zt):
    k = houses.kit(id_, look)
    objs = parts("%s_%d" % (id_, look), k.verts, k.faces, k.cols, Vector((anchor.x, anchor.y, zt)), set(k.no_shadow))
    # Over budget: the walls' body is collapsed (its eave tiles stay as they are). The collapse blends the atlas cells at the
    # edges it merges, which is the price of the budget; the measured counts are in the report.
    body = objs[0]
    body_tris = triangles(body.data)
    others = sum(triangles(o.data) for o in objs[1:])
    if others + body_tris > BUILDING_TRIS:
        mod = body.modifiers.new("cut", "DECIMATE")
        mod.ratio = max(0.05, (BUILDING_TRIS - others) / body_tris)
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.modifier_apply(modifier="cut")
    tri = sum(triangles(o.data) for o in objs)
    iso.export("buildings/%s_%d" % (id_, look), objs)
    for o in objs:
        bpy.data.objects.remove(o)
    return tri


def triangles(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def export_plot(id_, w, l):
    k = ck.Kit(sum(map(ord, id_)) + 9)
    dirt = ck.rgb("b89c7a")
    wood = ck.rgb("7a5a40")
    k.box(-w / 2, w / 2, -l / 2, l / 2, 0.0, 1.0, dirt, None, 0.9)
    for x0, x1, y0, y1 in ((-w / 2, w / 2, -l / 2, -l / 2 + 6), (-w / 2, w / 2, l / 2 - 6, l / 2), (-w / 2, -w / 2 + 6, -l / 2, l / 2), (w / 2 - 6, w / 2, -l / 2, l / 2)):
        k.box(x0, x1, y0, y1, 1.0, 9.0, wood, None, 0.6)
    for x, y in ((-w / 2, -l / 2), (w / 2, -l / 2), (-w / 2, l / 2), (w / 2, l / 2)):
        k.rod((x, y, 0), (x, y, 26), 2.6, 2.2, wood, None, 6)
    kind = iso.kit_mesh("plots/%s" % id_, k, PX)
    ob = iso.place("plots/%s" % id_, kind)
    iso.export("plots/%s" % id_, [ob])
    return triangles(ob.data)


def export_house():
    k = ck.Kit(31)
    guide_pieces.hq_house(k)  # built about the origin, its footprint centred there
    objs = parts("hq_house", k.verts, k.faces, k.cols, Vector((0.0, 0.0, 0.0)), set(k.no_shadow))
    iso.export("house/hq", objs)
    tri = sum(triangles(o.data) for o in objs)
    for o in objs:
        bpy.data.objects.remove(o)
    return tri


def terrain_chunks(k):
    """The terrain as chunks of TERRAIN_CELL_M metres, each decimated to about TERRAIN_TRIS triangles. Vertex colours carry the
    paint (the ground needs no atlas cell), so collapsing the mesh keeps its look."""
    nv = len(k.verts)
    acc = [[0.0, 0.0, 0.0, 0] for _ in range(nv)]
    for f, col in zip(k.faces, k.cols):
        for v in f:
            acc[v][0] += col[0]
            acc[v][1] += col[1]
            acc[v][2] += col[2]
            acc[v][3] += 1
    colour = [(a[0] / a[3], a[1] / a[3], a[2] / a[3]) if a[3] else (0.5, 0.5, 0.5) for a in acc]
    groups = {}
    for f, col in zip(k.faces, k.cols):
        cx = sum(k.verts[v][0] for v in f) / len(f) * PX
        cy = sum(k.verts[v][1] for v in f) / len(f) * PX
        groups.setdefault((math.floor(cx / TERRAIN_CELL_M), math.floor(cy / TERRAIN_CELL_M)), []).append(f)
    out = []
    for (i, j), faces in sorted(groups.items()):
        used = sorted({v for f in faces for v in f})
        remap = {v: n for n, v in enumerate(used)}
        verts = [(k.verts[v][0] * PX, k.verts[v][1] * PX, k.verts[v][2] * PX) for v in used]
        name = "terrain/c_%d_%d" % (i + 50, j + 50)
        me = iso.build_mesh(name, verts, [[remap[v] for v in f] for f in faces], None, shade=False, vertex_cols=[colour[v] for v in used])
        ob = iso.place(name, me)
        tris = triangles(me)
        if tris > TERRAIN_TRIS:
            mod = ob.modifiers.new("cut", "DECIMATE")
            mod.ratio = TERRAIN_TRIS / tris
            bpy.context.view_layer.objects.active = ob
            bpy.ops.object.modifier_apply(modifier="cut")
        iso.export(name, [ob])
        out.append({"model": "camp_live/" + name, "pos": [0.0, 0.0], "y": 0.0, "tris": triangles(ob.data)})
    return out


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for sub in ("buildings", "plots", "terrain", "props", "house"):
        os.makedirs(os.path.join(ROOT, sub), exist_ok=True)
    iso.OUT = ROOT
    layout = {"_note": "Generated by apps/godot/tools/blender/camp_live_export.py: do not edit by hand. Metres; x right, z towards the viewer; y up; rot in degrees about Y.",
              "buildings": {}, "plots": {}, "house": {}, "terrain": [], "props": {}, "loops": []}
    report = {}
    for loop in LOOPS:
        cx, cy = loop["centre"]
        pos, y = godot_xz(ground_point(cx, cy, land.YARD))
        layout["loops"].append({"id": loop["id"], "centre": pos, "y": y, "radius": round(loop["radius_m"], 3), "soldiers": loop["soldiers"],
                                "speed": loop["speed_m"], "clockwise": loop["clockwise"]})

    # The ground, its chunks, and the repeated props (kept out of the ground's mesh).
    ground = RecKit(7)
    land.build(ground)
    layout["terrain"] = terrain_chunks(ground)
    for kind, items in ground.props.items():
        layout["props"][kind] = []
        for it in items:
            pos, y = godot_xz(it["at"])
            layout["props"][kind].append({"pos": pos, "y": y, "rot": it["turn"], "scale": [round(s, 3) for s in it["scale"]]})
    unit = {"pine": (150.0, 44.0), "crate": (30.0, 28.0, 25.0), "barrel": (13.0, 32.0)}
    for kind, dims in unit.items():
        ob = None
        if kind == "pine":
            kp = ck.Kit(8)
            kp.pine((0, 0, 0), h=dims[0], r=dims[1])
            ob = iso.place("props/pine", iso.kit_mesh("props/pine", kp, PX))
        elif kind == "crate":
            kc = ck.Kit(5)
            kc.crate((0, 0, 0), dims, 0)
            ob = iso.place("props/crate", iso.kit_mesh("props/crate", kc, PX))
        else:
            kb = ck.Kit(6)
            kb.barrel((0, 0, 0), dims[0], dims[1])
            ob = iso.place("props/barrel", iso.kit_mesh("props/barrel", kb, PX))
        iso.export("props/" + kind, [ob])
        report["props/" + kind] = triangles(ob.data)
    print("LAYOUT props", {k: len(v) for k, v in layout["props"].items()}, flush=True)

    # The buildings at each look, all on one anchor per building (the centre of its look-1 footprint, at its terrace height).
    for id_, (at, ground_z, turn) in houses.PLACES.items():
        k1 = houses.kit(id_, 1)
        centre, size = bbox_centre(k1.verts)
        anchor = Vector((centre.x, centre.y, ground_z))
        pos, _ = godot_xz(anchor)
        layout["buildings"][id_] = {"pos": pos, "y": round(ground_z * PX, 3), "rot": 0.0, "looks": {}}
        for look in LOOKS:
            tri = export_building(id_, look, anchor, ground_z)
            layout["buildings"][id_]["looks"][str(look)] = {"model": "camp_live/buildings/%s_%d" % (id_, look), "tris": tri}
            report["buildings/%s_%d" % (id_, look)] = tri
        layout["plots"][id_] = {"model": "camp_live/plots/%s" % id_, "pos": pos, "y": round(ground_z * PX, 3), "tris": export_plot(id_, size.x * PLOT_MARGIN, size.y * PLOT_MARGIN)}

    # The HQ house, shown before the command post is built: nudged from the command post as the 2D game does.
    px, py, hz = houses.PLACES["hq"][0][0], houses.PLACES["hq"][0][1], houses.PLACES["hq"][1]
    nudged = ck.Kit(1).ground(px + HOUSE_NUDGE_PX[0], py + HOUSE_NUDGE_PX[1], hz) - ck.Kit(1).ground(px, py, hz)
    k1 = houses.kit("hq", 1)
    centre, _ = bbox_centre(k1.verts)
    house_at = centre + nudged
    pos, _ = godot_xz(house_at)
    tri = export_house()
    layout["house"] = {"model": "camp_live/house/hq", "pos": pos, "y": round(hz * PX, 3), "tris": tri}

    os.makedirs(os.path.dirname(LAYOUT), exist_ok=True)
    with open(LAYOUT, "w") as f:
        json.dump(layout, f, indent=1)
        f.write("\n")
    print("LIVE done", json.dumps({k: v for k, v in report.items()}), flush=True)


if __name__ == "__main__":
    main()
