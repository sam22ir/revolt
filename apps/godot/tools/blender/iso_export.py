"""Models for the real-time isometric test scene (apps/godot/scenes/dev): a ground patch, the barracks at look 1, a rigged soldier
with an idle and a walk, a crate, sandbags and a pine. Draft quality.

Run: blender -b --factory-startup --python apps/godot/tools/blender/iso_export.py
Blender's glTF exporter imports numpy, which Blender's own Python (3.12 in Blender 4.0) must find: install numpy for that Python
and put its folder on PYTHONPATH (for example `pip install --target <dir> numpy` with a Python 3.12, then `PYTHONPATH=<dir>`).

Writes apps/godot/art/iso_test/*.glb and palette.png. One Blender unit is one metre. Every model's origin is the centre of its
footprint on the ground. The barracks and the props are built in painting px by camp_kit and scaled by PX (25 px = 1 m); the ground
and the soldier are built in metres. Every face takes a colour from one shared 16 x 16 palette (palette.png, 256 x 256); the
difference from the palette colour (light, weathering) and a height-based contact shade are baked into the vertex colours. Nothing
here is a face, flag, insignia or real place (GDD 6).
"""

import math
import os
import struct
import sys
import zlib

import bmesh
import bpy
from mathutils import Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import camp_houses as houses  # noqa: E402
import camp_kit as ck  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "art", "iso_test"))
PX = 1.0 / 25.0  # metres per kit px for the buildings and props
PAL_CELLS = 16  # the palette is 16 x 16 cells of 16 px
PAL_TOL = 0.035  # how far (linear, per channel) a colour may sit from a palette colour before it gets its own cell
PAL = []  # linear colours, in cell order

GROUND_EARTH = ck.rgb("b89c7a")
GROUND_PATH = ck.rgb("cdb792")
GROUND_DARK = ck.rgb("9a8061")
ROCK = ck.rgb("a97d59")
COAT = ck.rgb("6d6a4c")
TROUSER = ck.rgb("4f4236")
BOOT = ck.rgb("3a2e26")
SKIN = ck.rgb("9c6f50")
CAP = ck.rgb("5c4a3a")


def palette_slot(col):
    """The palette cell for a linear colour, and the multiplier that turns the cell's colour into this one. A cell is reused only
    when it is at least as bright as the colour in every channel, so the multiplier never needs to go above one."""
    best, best_d = None, 1e9
    for i, p in enumerate(PAL):
        if all(c <= q + 1e-6 for c, q in zip(col, p)):
            d = max(q - c for c, q in zip(col, p))
            if d <= PAL_TOL and d < best_d:
                best, best_d = i, d
    if best is None:
        if len(PAL) < PAL_CELLS * PAL_CELLS:
            PAL.append(tuple(col))
            best = len(PAL) - 1
        else:
            # The palette is full: the nearest cell, with the multiplier clamped (a rare small loss).
            best = min(range(len(PAL)), key=lambda i: max(abs(a - b) for a, b in zip(col, PAL[i])))
    p = PAL[best]
    mult = tuple(min(1.0, c / q) if q > 1e-6 else 1.0 for c, q in zip(col, p))
    return best, mult


def contact(z):
    """Soft contact shade: the ground and the foot of a wall are darker than the top of it."""
    return 0.6 + 0.4 * min(1.0, max(0.0, z) / 0.9)


def build_mesh(name, verts, faces, cols, shade=True):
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
    colour = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    uv = me.uv_layers.new(name="UVMap")
    for poly, col in zip(me.polygons, cols):
        slot, mult = palette_slot(col)
        # Blender's v points up and glTF's down, so the palette row is flipped here and comes back right after export.
        u = (slot % PAL_CELLS + 0.5) / PAL_CELLS
        v = 1.0 - (slot // PAL_CELLS + 0.5) / PAL_CELLS
        for li in poly.loop_indices:
            z = verts[me.loops[li].vertex_index][2]
            a = contact(z) if shade else 1.0
            colour.data[li].color = (mult[0] * a, mult[1] * a, mult[2] * a, 1.0)
            uv.data[li].uv = (u, v)
    return me


def kit_mesh(name, k, scale=1.0, shade=True):
    """A kit as a mesh: scaled, then moved so its origin is the centre of the footprint on the ground."""
    verts = [Vector(v) * scale for v in k.verts]
    lo = [min(v[i] for v in verts) for i in range(3)]
    hi = [max(v[i] for v in verts) for i in range(3)]
    centre = Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]))
    return build_mesh(name, [v - centre for v in verts], k.faces, k.cols, shade)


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
        export_skins=True,
        export_animations=animated,
        export_animation_mode="ACTIONS",
    )
    print("ISO", name, "tris", sum(triangles(ob.data) for ob in objects if ob.type == "MESH"), "bytes", os.path.getsize(path))


# The ground patch: 30 x 30 m of packed earth, a pale path that meanders past the barracks, and a few rocks.

def ground_kit():
    k = ck.Kit(3, ck.GROUND)
    rng = k.rng
    for i in range(30):
        for j in range(30):
            x0, y0 = -15.0 + i, -15.0 + j
            cx, cy = x0 + 0.5, y0 + 0.5
            on_path = abs(cy - 2.5 * math.sin(cx / 7.0)) < 0.9
            # Patches of darker earth from smooth noise (not a random chequer), and a little grain on each cell.
            patch = noise.noise(Vector((cx * 0.22, cy * 0.22, 0.5)))
            base = GROUND_DARK if patch > 0.12 else GROUND_EARTH
            col = GROUND_PATH if on_path else base
            col = tuple(c * (1.0 + rng.uniform(-0.03, 0.03)) for c in col)
            k.mesh([(x0, y0, 0.0), (x0 + 1, y0, 0.0), (x0 + 1, y0 + 1, 0.0), (x0, y0 + 1, 0.0)], [[0, 1, 2, 3]], col, None, 0.8)
    for x, y, s in ((-11.0, -9.0, 1.2), (8.0, -12.0, 0.9), (12.0, 6.0, 1.5), (-13.0, 8.0, 1.0), (4.0, 12.0, 0.8), (-4.0, -13.0, 0.7)):
        k.rock((x, y, 0.35 * s), (s * 1.2, s * 1.0, s * 0.7), ROCK, 0.7, 11)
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

    part("body", lambda: k.lathe((0, 0, 0.85), [(0.15, 0, None), (0.17, 0.2, COAT), (0.18, 0.42, COAT), (0.19, 0.6, COAT)], COAT, sides=12))
    part("head", lambda: k.rod((0, 0, 1.43), (0, 0, 1.5), 0.05, 0.05, SKIN, sides=8))
    part("head", lambda: k.stone((0, 0, 1.6), (0.17, 0.19, 0.22), 0, SKIN, jitter=0.02, round_=0.4))
    part("head", lambda: k.lathe((0, 0, 1.66), [(0.13, 0, None), (0.14, 0.03, CAP), (0.135, 0.07, CAP), (0.09, 0.1, CAP)], CAP, sides=12))
    part("head", lambda: k.prism([(-0.1, 0.08), (0.1, 0.08), (0.12, 0.2), (-0.12, 0.2)], 1.7, 1.715, CAP))
    for side, name in ((1, "L"), (-1, "R")):
        x = 0.1 * side
        part("thigh" + name, lambda x=x: k.rod((x, 0, 0.9), (x, 0, 0.46), 0.1, 0.085, TROUSER, sides=8))
        part("shin" + name, lambda x=x: k.rod((x, 0, 0.46), (x, 0, 0.05), 0.085, 0.075, TROUSER, sides=8))
        part("shin" + name, lambda x=x: k.stone((x, 0.035, 0.04), (0.13, 0.26, 0.09), 0, BOOT, jitter=0.0, round_=0.5))
        ax = 0.22 * side
        part("arm" + name, lambda ax=ax: k.rod((ax, 0, 1.42), (ax * 1.05, 0, 0.98), 0.05, 0.045, COAT, sides=6))
        part("arm" + name, lambda ax=ax: k.rod((ax * 1.05, 0, 0.98), (ax * 1.05, 0, 0.7), 0.045, 0.04, COAT, sides=6))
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


def write_png(path, size, rows):
    raw = b"".join(b"\x00" + bytes(row) for row in rows)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
    with open(path, "wb") as f:
        f.write(png)


def palette_png():
    """The shared palette: 16 x 16 cells of 16 px, row 0 at the top (so it reads the way Godot samples it)."""
    size = PAL_CELLS * 16
    rows = []
    for py in range(size):
        row = bytearray()
        for px in range(size):
            i = (py // 16) * PAL_CELLS + px // 16
            col = PAL[i] if i < len(PAL) else (0.5, 0.5, 0.5)
            for c in col:
                c = max(0.0, min(1.0, c))
                s = 1.055 * c ** (1 / 2.4) - 0.055 if c > 0.0031308 else 12.92 * c
                row.append(int(round(s * 255)))
        rows.append(row)
    write_png(os.path.join(OUT, "palette.png"), size, rows)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)

    ground = place("iso_ground", build_mesh("iso_ground", *_flat(ground_kit()), shade=False))
    export("iso_ground", [ground])

    kb = ck.Kit(sum(map(ord, "barracks")) * 10 + 1, ck.BODY)
    houses.barracks(kb, 1)
    barracks = place("iso_barracks", kit_mesh("iso_barracks", kb, PX))
    export("iso_barracks", [barracks])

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

    palette_png()
    print("ISO palette cells", len(PAL))


def _flat(k):
    return list(k.verts), k.faces, k.cols


if __name__ == "__main__":
    main()
