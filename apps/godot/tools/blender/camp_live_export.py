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
import camp_still as still  # noqa: E402
import camp_terrain as land  # noqa: E402
import guide_pieces  # noqa: E402
import iso_export as iso  # noqa: E402

ck.Kit.all_tiles = False
houses.FARM_PAD = True

ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "art", "camp_live"))
LAYOUT = os.path.normpath(os.path.join(HERE, "..", "..", "data", "camp_live_layout.json"))
CAMP_ART = os.path.normpath(os.path.join(HERE, "..", "..", "data", "camp-art.json"))
PX = iso.PX
LOOKS = (1, 2, 3, 4)
TERRAIN_CELL_M = 30.0  # the terrain is cut into chunks this big, in metres
TERRAIN_TRIS = 3500  # a chunk is decimated to about this many triangles at most
TERRAIN_SMOOTH_DEG = 65.0  # the ground's normals are averaged across edges shallower than this (cliff faces round, the lip stays sharp)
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

# Phase 2c. The 2D camp's points (painting px, the same numbers the 2D guide and life use: scripts/guide/guide_scene.gd and
# scripts/base/camp_layout.gd) are mapped to the ground by the kit's own projection (`ck.Kit.ground`), not by a fit. The
# painting's origin is the same in both (CENTRE), so the mapping is exact; the mirrored constants below are checked by the
# GUT test that reads the layout.
LOOT_AT = {"crates": (470.0, 900.0), "sacks": (820.0, 1050.0), "strongbox": (560.0, 1110.0)}  # guide_scene.gd LOOT_AT (the open plaza)
LOOT_SCALE = 1.6  # the piles are read at phone size: larger than the camp's own stock (the 2D stills were drawn at 1.8)
LOOT_MODELS = {"crates": lambda k: still.crates(k, True), "sacks": lambda k: still.sacks(k, True), "strongbox": lambda k: still.chests(k, False)}
WALL = (720.0, 1000.0)  # guide_scene.gd WALL_CENTRE (the plaza)
ENTRY = (WALL[0] - 340.0, WALL[1] - 180.0)  # guide_scene.gd ENTRY
MAX_HOME = 6  # guide_raid_model.gd MAX_HOME
RAIDER_SLOTS = 12  # the raider positions written to the layout (the game draws as many as the fight has)
# camp_layout.gd ROUTES and WALKERS, and FIRE: two of the 2D camp's walkers, now soldiers on the road. Each soldier is about 8 draw
# calls (its body parts), so the walkers stay few: the dev corner's draw count is the budget (docs/camp-3d-plan.md).
ROUTES = {
    "road": [(768, 520), (700, 552), (600, 606), (500, 660), (400, 712), (305, 762), (230, 810), (190, 880), (225, 950), (290, 1005)],
    "yard": [(395, 440), (400, 520), (300, 585), (215, 560)],
    "cave": [(360, 436), (395, 455), (405, 505), (385, 565)],
}
WALKERS = [
    {"route": "road", "speed": 13.0, "start": 0.0},
    {"route": "road", "speed": 13.0, "start": 40.0},
]
FIRE = (580.0, 1070.0)
# Phase 3b, the camp's people and its mule (camp_life_model.gd reads the paths and points; the same numbers as the 2D camp's
# camp_layout.gd: the drill line's middle, the road is ROUTES["road"] above). Speeds are metres a second, halts seconds.
DRILL_AT = (362.0, 583.0)  # camp_layout.gd DRILL (the middle of the line)
DRILL_HALF_M = 2.0  # the drill square is 4 m on a side
FIRE_RING_M = 2.2  # the cooking fire's people stand this far from it
TOWER_LEDGE = (-44.0, 60.0)  # the sniper's ledge: painting px from the watchtower's plot centre (beside the tower, on the rock)
MULE_SPEED_M = 1.1
HEIGHT_STEP_PX = 48.0  # the terrain height grid: one sample per this many painting px (about 2 m)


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
    corners = ((-w / 2, -l / 2), (w / 2, -l / 2), (w / 2, l / 2), (-w / 2, l / 2))
    for x, y in corners:
        k.rod((x, y, 0), (x, y, 26), 2.6, 2.2, wood, None, 6)
    # The line: a taut rope round the pegs at the height of their tops, then a few stones on the ground and a small stack of planks.
    rope = ck.rgb("c9b48a")
    for (x0, y0), (x1, y1) in zip(corners, corners[1:] + corners[:1]):
        k.rod((x0, y0, 21), (x1, y1, 21), 1.3, 1.3, rope, None, 4)
    for (x, y), turn in (((-w / 2 + 10, -l / 2 + 10), 20), ((w / 2 - 12, l / 2 - 9), 75), ((-w / 2 + 9, l / 2 - 14), 140)):
        k.stone(Vector((x, y, 0)), (14, 12, 8), turn, k.shade(ck.STONE, 0.1), jitter=0.1, round_=0.7)
    px0, py0 = -w / 2 + 16, -l / 2 + 14
    for level in range(3):
        k.obox(Vector((px0, py0, 1.0 + 3.5 * level)), (min(60.0, w * 0.42), 10.0, 3.2), 12.0 + level * 4.0, wood, None, 0.2)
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
        # Decimating drops the custom normals build_mesh set (the glb then holds one flat normal per triangle, and every facet of the
        # cliffs shows in the light), so the normals are set again on the cut mesh, with a wide angle: the cliffs are steep and rough.
        iso.smooth_normals(ob.data, TERRAIN_SMOOTH_DEG)
        iso.export(name, [ob])
        out.append({"model": "camp_live/" + name, "pos": [0.0, 0.0], "y": 0.0, "tris": triangles(ob.data)})
    return out


def project(px, py, z):
    """A painting point (px, py) at terrace height z (kit px) as Godot metres [x, z] and its height: the kit's own projection
    (`ck.Kit.ground`), the same one the camp's ground was built with. Mirrored in camp_live_math.gd (CampLiveMath.ground_of)."""
    return godot_xz(ck.Kit(1).ground(px, py, z))


def painting_of(v):
    """The painting px of a kit vertex (x, y, z) (the inverse of `ck.Kit.ground`)."""
    right = (v[0] + v[1]) / (2.0 * ck.S45)
    back = (v[1] - v[0]) / (2.0 * ck.S45)
    up = back / 2.0 + v[2] * ck.UP
    return ck.CENTRE[0] + right, ck.CENTRE[1] - up


def height_grid(verts):
    """The terrace height (kit px) on a grid of painting px: each node takes the mean height of the ground vertices nearest to it;
    empty nodes take the mean of their filled neighbours. Layout: origin (px, py), step, values[row][col] (row = py)."""
    pts = [painting_of(v) + (v[2],) for v in verts]
    x0 = math.floor(min(p[0] for p in pts) / HEIGHT_STEP_PX) * HEIGHT_STEP_PX
    y0 = math.floor(min(p[1] for p in pts) / HEIGHT_STEP_PX) * HEIGHT_STEP_PX
    cols = int(math.ceil((max(p[0] for p in pts) - x0) / HEIGHT_STEP_PX)) + 2
    rows = int(math.ceil((max(p[1] for p in pts) - y0) / HEIGHT_STEP_PX)) + 2
    sums = [[0.0] * cols for _ in range(rows)]
    counts = [[0] * cols for _ in range(rows)]
    for px, py, z in pts:
        i = int(round((px - x0) / HEIGHT_STEP_PX))
        j = int(round((py - y0) / HEIGHT_STEP_PX))
        sums[j][i] += z
        counts[j][i] += 1
    values = [[(sums[j][i] / counts[j][i]) if counts[j][i] else None for i in range(cols)] for j in range(rows)]
    for _ in range(200):
        empty = [(j, i) for j in range(rows) for i in range(cols) if values[j][i] is None]
        if not empty:
            break
        for j, i in empty:
            near = [values[j + dj][i + di] for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= j + dj < rows and 0 <= i + di < cols]
            near = [n for n in near if n is not None]
            if near:
                values[j][i] = sum(near) / len(near)
    values = [[round(v if v is not None else 0.0, 3) for v in row] for row in values]
    return {"origin": [x0, y0], "step": HEIGHT_STEP_PX, "cols": cols, "rows": rows, "values": values}


def grid_height(grid, px, py):
    """Bilinear height (kit px) at a painting point, clamped to the grid. Mirrored in camp_live_math.gd (CampLiveMath.height_at)."""
    fx = (px - grid["origin"][0]) / grid["step"]
    fy = (py - grid["origin"][1]) / grid["step"]
    i = min(max(int(math.floor(fx)), 0), grid["cols"] - 2)
    j = min(max(int(math.floor(fy)), 0), grid["rows"] - 2)
    tx = min(max(fx - i, 0.0), 1.0)
    ty = min(max(fy - j, 0.0), 1.0)
    v = grid["values"]
    top = v[j][i] * (1 - tx) + v[j][i + 1] * tx
    bottom = v[j + 1][i] * (1 - tx) + v[j + 1][i + 1] * tx
    return top * (1 - ty) + bottom * ty


def guide_points():
    """Every point of the guided opening on the painting (guide_scene.gd): the loot piles, the wall, the raiders' entry, the
    home troops and the raiders' stops. The raider and home positions are the scene's own formulas, mirrored here."""
    out = {"loot": LOOT_AT, "wall": WALL, "entry": {}, "defenders": {}, "stops": {}}
    for i in range(MAX_HOME):
        out["defenders"][str(i)] = (WALL[0] - 66.0 + 26.0 * i, WALL[1] - 40.0 + 10.0 * (i % 2))
    for i in range(RAIDER_SLOTS):
        out["stops"][str(i)] = (WALL[0] - 74.0 + 46.0 * (i % 3) + 16.0 * (i // 3), WALL[1] + 52.0 + 24.0 * (i // 3) + 10.0 * ((i % 3) % 2))
        out["entry"][str(i)] = (ENTRY[0] - 44.0 * (i // 2), ENTRY[1] + 26.0 * (i % 2))
    return out


def export_loot(item, build):
    k = ck.Kit(sum(map(ord, item)) + 3)
    build(k)
    name = "props/loot_%s" % item
    ob = iso.place(name, iso.kit_mesh(name, k, PX * LOOT_SCALE))
    iso.export(name, [ob])
    return triangles(ob.data)


def export_fire():
    k = ck.Kit(41)
    still.fire(k)
    ob = iso.place("props/fire", iso.kit_mesh("props/fire", k, PX))
    iso.export("props/fire", [ob])
    return triangles(ob.data)


# Phase 3d: the sandbag wall at the guide's wall point (guide_scene.gd WALL_CENTRE): a row across the plaza, behind which the home
# soldiers stand and in front of which the raiders come up. It is shown from the watchtower step on (GuideScene: the wall's step).
WALL_HALF_PX = 96.0  # the row's half length on the painting (about 3.8 m each way)
WALL_COURSES = 3


def export_wall(grid):
    """The sandbag wall: the kit's own sandbags along a line through the wall point, built round that point on the ground at its
    terrace height (the layout's wall point is its origin, so the model stands where the defenders and raiders are placed)."""
    k = ck.Kit(77)
    line = []
    for i in range(5):
        px = WALL[0] - WALL_HALF_PX + i * (2.0 * WALL_HALF_PX / 4.0)
        line.append(Vector(ck.Kit(1).ground(px, WALL[1], grid_height(grid, px, WALL[1]))))
    k.sandbags(line, WALL_COURSES)
    origin = Vector(ck.Kit(1).ground(WALL[0], WALL[1], grid_height(grid, WALL[0], WALL[1])))
    verts = [(Vector(v) - origin) * PX for v in k.verts]
    name = "props/sandbag_wall"
    ob = iso.place(name, iso.build_mesh(name, verts, k.faces, k.cols, shade=True))
    iso.export(name, [ob])
    return triangles(ob.data)


def at_painting(grid, px, py):
    """A painting point as [x, y, z]: Godot metres on the ground at its terrace height (the guide's mapping)."""
    pos, y = project(px, py, grid_height(grid, px, py))
    return [pos[0], y, pos[1]]


def plot_centre(art, id_):
    b = art[id_ + "_1"]["base"]
    return ((b[0][0] + b[2][0]) / 2.0, (b[0][1] + b[2][1]) / 2.0)


def plot_front(art, id_):
    """The painting point at the front of a building's look-1 base (the lower edge on the painting, the side the people face)."""
    pts = sorted(art[id_ + "_1"]["base"], key=lambda p: p[1])[-2:]
    return ((pts[0][0] + pts[1][0]) / 2.0, (pts[0][1] + pts[1][1]) / 2.0)


def path_length(points):
    return sum(math.dist(points[i - 1], points[i]) for i in range(1, len(points)))


def people(layout, art, grid, plot_m):
    """Phase 3b: the points and paths the camp's people walk (metres, [x, y, z] per point, y the terrace height). The model
    (scripts/base/camp_life_model.gd) says which role goes where and when the mule walks. Everything is derived from the
    buildings' own plots, the fire and the drill line, and the layout's road."""
    life = layout["life"]
    tower_top = (max(v[2] for v in houses.kit("watchtower", 4).verts) - houses.PLACES["watchtower"][1]) * PX
    tc = plot_centre(art, "watchtower")
    tower = at_painting(grid, tc[0], tc[1])
    life["tower_top"] = round(tower_top, 3)
    life["points"] = {
        "guard_hq": at_painting(grid, *plot_front(art, "hq")),
        "guard_tower": [tower[0], tower[1] + tower_top, tower[2]],
    }
    ledge = at_painting(grid, tc[0] + TOWER_LEDGE[0], tc[1] + TOWER_LEDGE[1])
    life["points"]["sniper"] = [ledge[0], ledge[1] + 0.5 * tower_top, ledge[2]]
    fire = at_painting(grid, *FIRE)
    for i in range(3):
        a = math.radians(120.0 * i)
        life["points"]["fire_%d" % i] = [fire[0] + FIRE_RING_M * math.cos(a), fire[1], fire[2] + FIRE_RING_M * math.sin(a)]

    centre = at_painting(grid, *DRILL_AT)
    h = DRILL_HALF_M
    square = [[centre[0] + dx, centre[1], centre[2] + dz] for dx, dz in ((-h, -h), (h, -h), (h, h), (-h, h))]
    life["paths"] = {"drill": {"points": square, "closed": True, "speed": 1.3, "halt": 4.0}}

    # The farm's rows run along its front (the side the people see), not through the house: the front's own frame (metres) comes
    # from the projection, so `along` runs across the farm and `toward` runs out to the viewer.
    fxp, fyp = plot_front(art, "farm")
    origin, _ = project(fxp, fyp, grid_height(grid, fxp, fyp))
    y_front = project(fxp, fyp, grid_height(grid, fxp, fyp))[1]

    def unit_step(px, py):
        p, _ = project(px, py, grid_height(grid, px, py))
        d = (p[0] - origin[0], p[1] - origin[1])
        n = math.hypot(*d)
        return (d[0] / n, d[1] / n)

    along = unit_step(fxp + 20.0, fyp)
    toward = unit_step(fxp, fyp + 20.0)
    half = 0.4 * plot_m["farm"][0]

    def row(side, out):
        x = origin[0] + along[0] * side + toward[0] * out
        z = origin[1] + along[1] * side + toward[1] * out
        return [x, y_front, z]

    life["paths"]["farm_a"] = {"points": [row(-half, 1.2), row(half, 1.2)], "closed": False, "speed": 0.9, "halt": 3.0}
    life["paths"]["farm_b"] = {"points": [row(half, 3.0), row(-half, 3.0)], "closed": False, "speed": 0.9, "halt": 3.0}
    life["paths"]["porter"] = {"points": [at_painting(grid, *plot_front(art, "armory")), at_painting(grid, *plot_front(art, "barracks"))],
                               "closed": False, "speed": 1.2, "halt": 2.0}
    road = [at_painting(grid, px, py) for px, py in ROUTES["road"]]
    life["paths"]["road"] = {"points": road, "closed": False, "speed": MULE_SPEED_M, "halt": 0.0}
    life["paths"]["road"]["length_m"] = round(path_length(road), 2)
    print("LIFE paths", {k: round(path_length(v["points"]), 1) for k, v in life["paths"].items()}, "tower top", round(tower_top, 2), flush=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for sub in ("buildings", "plots", "terrain", "props", "house"):
        os.makedirs(os.path.join(ROOT, sub), exist_ok=True)
    iso.OUT = ROOT
    layout = {"_note": "Generated by apps/godot/tools/blender/camp_live_export.py: do not edit by hand. Metres; x right, z towards the viewer; y up; rot in degrees about Y.",
              "buildings": {}, "plots": {}, "house": {}, "terrain": [], "props": {}, "loops": [],
              "projection": {"centre": list(ck.CENTRE), "up": ck.UP, "s45": ck.S45, "px": PX},
              "heights": {}, "guide": {"loot": {}, "points": {}}, "life": {"routes": {}, "walkers": [], "fire": {}}}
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
    grid = height_grid(ground.verts)
    layout["heights"] = grid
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
    # Each building's anchor sits on its 2D plot's centre (the middle of the look-1 base on the painting, which is the 2D camp's own
    # footprint), at the same terrace height. The models are centred on that anchor, so only the layout moves. The kit's own
    # placement (camp_houses.PLACES) was up to several metres off the painting; the shifts are printed below.
    art = json.load(open(CAMP_ART))
    shifts = {}
    plot_m = {}  # each plot's size in metres (x, z), the farm rows are laid out on it
    for id_, (at, ground_z, turn) in houses.PLACES.items():
        k1 = houses.kit(id_, 1)
        centre, size = bbox_centre(k1.verts)
        anchor = Vector((centre.x, centre.y, ground_z))
        kit_pos, _ = godot_xz(anchor)
        b = art[id_ + "_1"]["base"]
        pos, _ = project((b[0][0] + b[2][0]) / 2.0, (b[0][1] + b[2][1]) / 2.0, ground_z)
        shifts[id_] = (pos[0] - kit_pos[0], pos[1] - kit_pos[1])
        print("MOVED %s %.2f m" % (id_, math.hypot(*shifts[id_])), flush=True)
        layout["buildings"][id_] = {"pos": pos, "y": round(ground_z * PX, 3), "rot": 0.0, "looks": {}}
        for look in LOOKS:
            tri = export_building(id_, look, anchor, ground_z)
            layout["buildings"][id_]["looks"][str(look)] = {"model": "camp_live/buildings/%s_%d" % (id_, look), "tris": tri}
            report["buildings/%s_%d" % (id_, look)] = tri
        layout["plots"][id_] = {"model": "camp_live/plots/%s" % id_, "pos": pos, "y": round(ground_z * PX, 3), "tris": export_plot(id_, size.x * PLOT_MARGIN, size.y * PLOT_MARGIN)}
        plot_m[id_] = (size.x * PX * PLOT_MARGIN, size.y * PX * PLOT_MARGIN)

    # The HQ house, shown before the command post is built: nudged from the command post as the 2D game does.
    px, py, hz = houses.PLACES["hq"][0][0], houses.PLACES["hq"][0][1], houses.PLACES["hq"][1]
    nudged = ck.Kit(1).ground(px + HOUSE_NUDGE_PX[0], py + HOUSE_NUDGE_PX[1], hz) - ck.Kit(1).ground(px, py, hz)
    k1 = houses.kit("hq", 1)
    centre, _ = bbox_centre(k1.verts)
    house_at = centre + nudged
    pos, _ = godot_xz(house_at)
    # The house is nudged from the command post, so it moves with the command post's anchor.
    pos = [pos[0] + shifts["hq"][0], pos[1] + shifts["hq"][1]]
    tri = export_house()
    layout["house"] = {"model": "camp_live/house/hq", "pos": pos, "y": round(hz * PX, 3), "tris": tri}

    # The guide's points: each painting point on the ground at the terrace height of its place, and the loot piles' models there.
    for item, (px, py) in LOOT_AT.items():
        pos, y = project(px, py, grid_height(grid, px, py))
        layout["guide"]["loot"][item] = {"model": "camp_live/props/loot_%s" % item, "painting": [px, py], "pos": pos, "y": y, "tris": export_loot(item, LOOT_MODELS[item])}
        report["props/loot_%s" % item] = layout["guide"]["loot"][item]["tris"]
    for group, points in guide_points().items():
        if group == "loot":
            continue
        if group == "wall":
            points = {"wall": points}
        for key, (px, py) in points.items():
            pos, y = project(px, py, grid_height(grid, px, py))
            layout["guide"]["points"]["%s_%s" % (group, key)] = {"painting": [px, py], "pos": pos, "y": y}

    wall_pos, wall_y = project(WALL[0], WALL[1], grid_height(grid, WALL[0], WALL[1]))
    layout["guide"]["wall"] = {"model": "camp_live/props/sandbag_wall", "pos": wall_pos, "y": wall_y, "tris": export_wall(grid)}
    report["props/sandbag_wall"] = layout["guide"]["wall"]["tris"]

    # The camp life: the walkers' routes on the painting (a soldier walks each, faceless, along the 2D camp's road), the cooking fire.
    layout["life"]["routes"] = {name: [list(p) for p in pts] for name, pts in ROUTES.items()}
    layout["life"]["walkers"] = WALKERS
    fx, fy = FIRE
    fpos, fy_h = project(fx, fy, grid_height(grid, fx, fy))
    layout["life"]["fire"] = {"model": "camp_live/props/fire", "painting": [fx, fy], "pos": fpos, "y": fy_h, "tris": export_fire()}
    report["props/fire"] = layout["life"]["fire"]["tris"]

    people(layout, art, grid, plot_m)
    os.makedirs(os.path.dirname(LAYOUT), exist_ok=True)
    with open(LAYOUT, "w") as f:
        json.dump(layout, f, indent=1)
        f.write("\n")
    print("LIVE done", json.dumps({k: v for k, v in report.items()}), flush=True)


if __name__ == "__main__":
    main()
