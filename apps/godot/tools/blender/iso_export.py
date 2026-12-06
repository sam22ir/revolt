"""Models for the real-time isometric test scene (apps/godot/scenes/dev): a ground patch, the barracks at look 1, a rigged soldier
with an idle and a walk, a crate, sandbags and a pine. Draft quality.

Run: blender -b --factory-startup --python apps/godot/tools/blender/iso_export.py
Blender's glTF exporter imports numpy, which Blender's own Python (3.12 in Blender 4.0) must find: install numpy for that Python
and put its folder on PYTHONPATH (for example `pip install --target <dir> numpy` with a Python 3.12, then `PYTHONPATH=<dir>`).

Writes apps/godot/art/iso_test/*.glb. One Blender unit is one metre. Every model's origin is the centre of its footprint on the
ground. The barracks and the props are built in painting px by camp_kit and scaled by PX (25 px = 1 m); the ground and the soldier
are built in metres. Each vertex carries its full colour in vertex colours (the camp colour, softened toward the design system's
dusty tones, times a height-based contact shade); each face also gets a painted material kind (roof, wall, wood, ...) with UVs into one shared atlas. Normals are smoothed across shallow angles and
kept split on sharp edges, so faces share vertices and the files stay small. The ground's earth texture is sampled in world space
in the shader. Nothing here is a face, flag, insignia or real place (GDD 6).
"""

import colorsys
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import camp_houses as houses  # noqa: E402
import camp_kit as ck  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "art", "iso_test"))
PX = 1.0 / 25.0  # metres per kit px for the buildings and props
SMOOTH_DEG = 30.0  # normals are averaged across edges shallower than this; sharper edges stay split
SATURATION = 0.62  # the camp's paint, pulled toward dusty tones (1.0 keeps the kit's colours)

GROUND_EARTH = ck.rgb("b89c7a")
GROUND_PATH = ck.rgb("cdb792")
GROUND_DARK = ck.rgb("9a8061")
ROCK = ck.rgb("a97d59")
COAT = ck.rgb("a39a74")  # khaki, a little lighter so the figures read against the earth
TROUSER = ck.rgb("5c4d3f")  # darker trousers over the khaki coat
BOOT = ck.rgb("4e4036")
SKIN = ck.rgb("b08565")
CAP = ck.rgb("7a6450")


def tone(col, roof=False):
    """A linear colour pulled toward its grey by SATURATION: dusty rather than neon, the same hue. Roof tiles are also muted toward
    a dusty terracotta (less orange, a touch darker) so they stop shouting against the earth."""
    srgb = [max(0.0, min(1.0, c)) ** (1 / 2.2) for c in col]
    h, s, v = colorsys.rgb_to_hsv(*srgb)
    v = min(1.0, v * 1.06 + 0.02)  # a little lift, so the terracotta and wood read as sunlit paint
    sat = SATURATION * 0.7 if roof else SATURATION
    if roof:
        v *= 0.9
    r, g, b = colorsys.hsv_to_rgb(h, s * sat, v)
    return tuple(c ** 2.2 for c in (r, g, b))


def contact(z):
    """Soft contact shade: the ground and the foot of a wall are darker than the top of it."""
    return 0.6 + 0.4 * min(1.0, max(0.0, z) / 0.9)


def smooth_normals(me, angle=SMOOTH_DEG):
    """Per-corner normals: each face's normal averaged with the faces around a vertex that lie within `angle` of it. Edges sharper
    than that keep their own normals, so boxes stay crisp and curves round."""
    cos_t = math.cos(math.radians(angle))
    fn = [p.normal.copy() for p in me.polygons]
    around = [[] for _ in me.vertices]
    for p in me.polygons:
        for v in p.vertices:
            around[v].append(p.index)
    normals = [None] * len(me.loops)
    for p in me.polygons:
        for li in p.loop_indices:
            v = me.loops[li].vertex_index
            n = Vector((0.0, 0.0, 0.0))
            for q in around[v]:
                if fn[p.index].dot(fn[q]) >= cos_t:
                    n += fn[q]
            normals[li] = tuple(n.normalized())
    if hasattr(me, "use_auto_smooth"):
        me.use_auto_smooth = True  # Blender 4.0 needs this before custom normals take effect
    me.normals_split_custom_set(normals)


# The painted materials: one swatch per kind in a 4 x 2 atlas (art/iso_test/materials/iso_atlas.webp), read in the shader. Each kit
# colour belongs to the kind whose named colour it is nearest to, so no kit needs to change.
KINDS = ["roof", "wall", "wood", "canvas", "stone", "foliage", "cloth", "ash"]
KIND_OF = [
    (ck.TILE, "roof"),
    (ck.PLASTER, "wall"), (ck.QUOIN, "wall"), (SKIN, "wall"),
    (ck.WOOD, "wood"), (ck.DARK, "wood"), (ck.SHADE, "wood"), (ck.IRON, "wood"), (BOOT, "wood"),
    (ck.CANVAS, "canvas"),
    (ck.STONE, "stone"), (ck.ROCK, "stone"), (ck.ROCK_TOP, "stone"), (ck.SAND, "stone"),
    (ck.LEAF, "foliage"), (ck.PINE, "foliage"),
    (ck.SACK, "cloth"), (COAT, "cloth"), (TROUSER, "cloth"), (CAP, "cloth"),
]
TILE_M = 4.5  # one swatch tile is about 4.5 metres across: the painted strokes read as soft paint, not as fine detail
CANVAS_TILE_M = 9.0  # the awning cloth is one soft wash across the whole canopy: a larger tile stops the repeat reading as a mosaic


# Colours that name their kind exactly (not by the nearest colour), so one figure's cloth can take a cell no kit colour is near:
# the raider's ash-grey wool (figures_export.py registers its colours here).
EXACT_KIND = {}


def kind_of(col):
    if tuple(col) in EXACT_KIND:
        return EXACT_KIND[tuple(col)]
    return min(KIND_OF, key=lambda kc: sum((a - b) ** 2 for a, b in zip(kc[0], col)))[1]


def paint_uvs(me, cols):
    """Two UV layers for the face-coloured meshes. UVMap: box projection, two metres to a tile, unwrapped so the shader can tile it
    inside the kind's atlas cell. UV2: the cell's top-left corner in the atlas (Blender's v is up, so the exporter flips it)."""
    uv = me.uv_layers.new(name="UVMap")
    cell = me.uv_layers.new(name="UV2")
    for poly, col in zip(me.polygons, cols):
        kind = kind_of(col)
        i = KINDS.index(kind)
        c, r = i % 4, i // 4
        tile_m = CANVAS_TILE_M if kind == "canvas" else TILE_M
        n = poly.normal
        ax = max(range(3), key=lambda k: abs(n[k]))
        a, b = [k for k in range(3) if k != ax]
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (co[a] / tile_m, -co[b] / tile_m)
            cell.data[li].uv = (c * 0.25, 1.0 - r * 0.5)


def build_mesh(name, verts, faces, cols, shade=True, vertex_cols=None, smooth_deg=SMOOTH_DEG):
    """A mesh with vertex colours. `cols` holds one colour per face (the kit's faces); `vertex_cols` one per vertex, for the ground,
    where neighbouring cells blend and the vertices are shared."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    # The kit's faces are not always wound the same way: make every face point outward, or the toon shader lights the wrong side.
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    me.update()
    if vertex_cols is not None:
        colour = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for v in me.vertices:
            c = tone(vertex_cols[v.index])
            a = contact(v.co.z) if shade else 1.0
            colour.data[v.index].color = (c[0] * a, c[1] * a, c[2] * a, 1.0)
    else:
        colour = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        for poly, col in zip(me.polygons, cols):
            c = tone(col, roof=kind_of(col) == "roof")
            for li in poly.loop_indices:
                z = verts[me.loops[li].vertex_index][2]
                a = contact(z) if shade else 1.0
                colour.data[li].color = (c[0] * a, c[1] * a, c[2] * a, 1.0)
    if vertex_cols is None:
        paint_uvs(me, cols)
    smooth_normals(me, smooth_deg)
    return me



def kit_mesh(name, k, scale=1.0, shade=True):
    """A kit as a mesh: scaled, then moved so its origin is the centre of the footprint on the ground."""
    verts = [Vector(v) * scale for v in k.verts]
    lo = [min(v[i] for v in verts) for i in range(3)]
    hi = [max(v[i] for v in verts) for i in range(3)]
    centre = Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]))
    return build_mesh(name, [v - centre for v in verts], k.faces, k.cols, shade)


def split_kit(name, k, scale=1.0):
    """A kit as two objects: the body (casts shadows) and the faces in k.no_shadow (the eave tiles, which do not). Both share one
    centre, so they line up; the glb holds them as two nodes that the scene can treat apart."""
    verts = [Vector(v) * scale for v in k.verts]
    lo = [min(v[i] for v in verts) for i in range(3)]
    hi = [max(v[i] for v in verts) for i in range(3)]
    centre = Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]))

    def part(idx):
        used = sorted({v for i in idx for v in k.faces[i]})
        remap = {v: j for j, v in enumerate(used)}
        return ([verts[v] - centre for v in used], [[remap[v] for v in k.faces[i]] for i in idx], [k.cols[i] for i in idx])

    body = [i for i in range(len(k.faces)) if i not in k.no_shadow]
    tiles = sorted(k.no_shadow)
    return [place(name, build_mesh(name, *part(body))), place(name + "_tiles", build_mesh(name + "_tiles", *part(tiles)))]


def place(name, me):
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(bpy.data.materials.get("iso_palette") or make_material())
    return ob


def make_material():
    mat = bpy.data.materials.new("iso_palette")
    mat.use_nodes = True
    return mat


def triangles(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def export(name, objects, animated=False):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_image_format="NONE",
        export_colors=True,
        export_texcoords=True,
        export_skins=True,
        export_animations=animated,
        export_animation_mode="ACTIONS",
    )
    print("ISO", name, "tris", sum(triangles(ob.data) for ob in objects if ob.type == "MESH"), "bytes", os.path.getsize(path))


# The ground patch: 60 x 60 m of packed earth, a pale path that meanders past the barracks, and a few rocks.

def ground_parts():
    """The ground as one shared grid of 60 x 60 m cells (vertices shared, so the file is small). Each cell has a patch colour, a
    pale path that meanders past the barracks, and each vertex takes the mean of the cells around it, so the edges soften a little.
    Returns (verts, faces, vertex colours)."""
    rng = random.Random(3)
    n = 60
    cell = {}
    for i in range(n):
        for j in range(n):
            cx, cy = -30.0 + i + 0.5, -30.0 + j + 0.5
            on_path = abs(cy - 2.5 * math.sin(cx / 7.0)) < 0.9
            # Patches of darker earth from smooth noise (not a random chequer), and a little grain on each cell.
            patch = noise.noise(Vector((cx * 0.22, cy * 0.22, 0.5)))
            base = GROUND_DARK if patch > 0.12 else GROUND_EARTH
            col = GROUND_PATH if on_path else base
            cell[i, j] = tuple(c * (1.0 + rng.uniform(-0.03, 0.03)) for c in col)
    verts, vcols, index = [], [], {}
    for a in range(n + 1):
        for b in range(n + 1):
            index[a, b] = len(verts)
            verts.append((-30.0 + a, -30.0 + b, 0.0))
            near = [cell[i, j] for i in (a - 1, a) for j in (b - 1, b) if (i, j) in cell]
            vcols.append(tuple(sum(c[k] for c in near) / len(near) for k in range(3)))
    faces = [[index[a, b], index[a + 1, b], index[a + 1, b + 1], index[a, b + 1]] for a in range(n) for b in range(n)]
    return verts, faces, vcols


def ground_rocks():
    """A few boulders on the ground, as their own part of the same file."""
    k = ck.Kit(3, ck.GROUND)
    for x, y, s in ((-11.0, -9.0, 1.2), (8.0, -12.0, 0.9), (12.0, 6.0, 1.5), (-13.0, 8.0, 1.0), (4.0, 12.0, 0.8), (-4.0, -13.0, 0.7)):
        k.rock((x, y, 0.35 * s), (s * 1.2, s * 1.0, s * 0.7), ROCK, 0.7, 7)
    return k


# The soldier: rigid parts, each skinned fully to one bone. Built in metres, feet on the ground, facing +Y (Godot's -Z).

SOLDIER_BONES = [
    ("root", (0, 0, 0), (0, 0, 0.2), None),
    ("body", (0, 0, 0.85), (0, 0, 1.45), "root"),
    ("head", (0, 0, 1.45), (0, 0, 1.8), "body"),
    ("armL", (0.22, 0, 1.42), (0.23, 0, 0.7), "body"),
    ("armR", (-0.22, 0, 1.42), (-0.23, 0, 0.7), "body"),
    ("thighL", (0.1, 0, 0.9), (0.1, 0, 0.46), "root"),
    ("thighR", (-0.1, 0, 0.9), (-0.1, 0, 0.46), "root"),
    ("shinL", (0.1, 0, 0.46), (0.1, 0, 0.03), "thighL"),
    ("shinR", (-0.1, 0, 0.46), (-0.1, 0, 0.03), "thighR"),
]


def soldier_kit():
    k = ck.Kit(7, ck.BODY)
    groups = {}

    def part(bone, fn):
        a = len(k.verts)
        fn()
        groups.setdefault(bone, []).extend(range(a, len(k.verts)))

    part("body", lambda: k.lathe((0, 0, 0.85), [(0.16, 0, None), (0.2, 0.2, COAT), (0.22, 0.42, COAT), (0.23, 0.6, COAT)], COAT, sides=12))
    # The head: a turned, rounded shape with a faceless skin ring, and the cap a turned shell that sits on it (no loose brim).
    part("head", lambda: k.lathe((0, 0, 1.44), [(0.035, 0, None), (0.06, 0.04, SKIN), (0.095, 0.1, SKIN), (0.105, 0.15, SKIN), (0.09, 0.2, SKIN), (0.05, 0.225, SKIN)], SKIN, sides=10))
    part("head", lambda: k.lathe((0, 0, 1.44), [(0.11, 0.12, CAP), (0.12, 0.16, CAP), (0.105, 0.19, CAP), (0.07, 0.215, CAP), (0.03, 0.235, CAP)], CAP, sides=10))
    for side, name in ((1, "L"), (-1, "R")):
        x = 0.1 * side
        part("thigh" + name, lambda x=x: k.rod((x, 0, 0.9), (x, 0, 0.46), 0.12, 0.105, TROUSER, sides=8))
        part("shin" + name, lambda x=x: k.rod((x, 0, 0.46), (x, 0, 0.05), 0.1, 0.09, TROUSER, sides=8))
        part("shin" + name, lambda x=x: k.stone((x, 0.035, 0.04), (0.13, 0.26, 0.09), 0, BOOT, jitter=0.0, round_=0.5))
        ax = 0.22 * side
        part("arm" + name, lambda ax=ax: k.rod((ax, 0, 1.42), (ax * 1.05, 0, 0.98), 0.065, 0.058, COAT, sides=6))
        part("arm" + name, lambda ax=ax: k.rod((ax * 1.05, 0, 0.98), (ax * 1.05, 0, 0.7), 0.058, 0.05, COAT, sides=6))
        part("arm" + name, lambda ax=ax: k.stone((ax * 1.05, 0, 0.66), (0.07, 0.07, 0.08), 0, SKIN, jitter=0.0, round_=0.4))
    return k, groups


def make_rig():
    arm = bpy.data.armatures.new("iso_soldier_rig")
    rig = bpy.data.objects.new("iso_soldier_rig", arm)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, parent in SOLDIER_BONES:
        b = arm.edit_bones.new(name)
        b.head, b.tail = Vector(head), Vector(tail)
        if parent:
            b.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def soldier():
    k, groups = soldier_kit()
    me = build_mesh("iso_soldier", k.verts, k.faces, k.cols, shade=True)
    ob = place("iso_soldier", me)
    for bone, idx in groups.items():
        ob.vertex_groups.new(name=bone).add(sorted(set(idx)), 1.0, "REPLACE")
    rig = make_rig()
    ob.parent = rig
    mod = ob.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    ad = rig.animation_data_create()
    rig.rotation_mode = "XYZ"

    def key(frame, bone, rot=None, loc=None):
        pb = rig.pose.bones[bone]
        pb.rotation_mode = "XYZ"
        if rot is not None:
            pb.rotation_euler = rot
            pb.keyframe_insert("rotation_euler", frame=frame)
        if loc is not None:
            pb.location = loc
            pb.keyframe_insert("location", frame=frame)

    # Walk: a 12-step loop, frames 1 to 13 (the last key repeats the first).
    walk = bpy.data.actions.new("walk")
    walk.use_fake_user = True
    ad.action = walk
    for f in range(13):
        p = 2 * math.pi * f / 12
        s = math.sin(p)
        key(f + 1, "thighL", rot=(0.45 * s, 0, 0))
        key(f + 1, "thighR", rot=(-0.45 * s, 0, 0))
        key(f + 1, "shinL", rot=(-0.55 * max(0.0, -s), 0, 0))
        key(f + 1, "shinR", rot=(-0.55 * max(0.0, s), 0, 0))
        key(f + 1, "armL", rot=(-0.35 * s, 0, 0))
        key(f + 1, "armR", rot=(0.35 * s, 0, 0))
        key(f + 1, "body", loc=(0, 0, 0.015 * (1 - math.cos(2 * p)) / 2))
    # Idle: a slow breath, a little head turn, arms easing.
    idle = bpy.data.actions.new("idle")
    idle.use_fake_user = True
    ad.action = idle
    for f in range(25):
        p = 2 * math.pi * f / 24
        key(f + 1, "body", loc=(0, 0, 0.006 * (1 - math.cos(p)) / 2))
        key(f + 1, "head", rot=(0.02 * math.sin(p), 0.05 * math.sin(p * 0.5), 0))
        key(f + 1, "armL", rot=(0.05 * math.sin(p), 0, 0))
        key(f + 1, "armR", rot=(-0.05 * math.sin(p), 0, 0))
    ad.action = walk
    return rig, ob


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)

    gverts, gfaces, gcols = ground_parts()
    ground = place("iso_ground", build_mesh("iso_ground", gverts, gfaces, None, shade=False, vertex_cols=gcols))
    rocks = place("iso_ground_rocks", build_mesh("iso_ground_rocks", *_flat(ground_rocks()), shade=False))
    export("iso_ground", [ground, rocks])

    kb = ck.Kit(sum(map(ord, "barracks")) * 10 + 1, ck.BODY)
    houses.barracks(kb, 1)
    export("iso_barracks", split_kit("iso_barracks", kb, PX))

    kc = ck.Kit(5, ck.BODY)
    kc.crate((0, 0, 0), (30, 28, 25), 0)
    crate = place("iso_crate", kit_mesh("iso_crate", kc, PX))
    export("iso_crate", [crate])

    ks = ck.Kit(6, ck.BODY)
    ks.sandbags([Vector((0, 0, 0)), Vector((60, 0, 0))], 3)
    bags = place("iso_sandbags", kit_mesh("iso_sandbags", ks, PX))
    export("iso_sandbags", [bags])

    kp = ck.Kit(8, ck.BODY)
    kp.pine((0, 0, 0), h=150.0, r=44.0)
    pine = place("iso_pine", kit_mesh("iso_pine", kp, PX))
    export("iso_pine", [pine])

    rig, mesh_ob = soldier()
    export("iso_soldier", [rig, mesh_ob], animated=True)

    print("ISO done")


def _flat(k):  # a kit's verts, faces and per-face colours

    return list(k.verts), k.faces, k.cols


if __name__ == "__main__":
    main()
