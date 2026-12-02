"""The camp's people as one skinned mesh each, on one shared skeleton (docs/camp-3d-plan.md, phase 3). Draft quality.

One armature for every figure: hips, spine, head, upper and lower arms, upper and lower legs. Each body is ONE mesh, rigidly skinned
(each vertex follows one bone), in the shared atlas palette (iso_export.build_mesh), faceless, at most 1 500 triangles. All figures
carry the same actions: idle, walk, run, carry (arms forward), cheer (arms up), attack (a short forward push, no weapon), fall (a plain
drop to the ground, no blood). One Blender unit is one metre, feet on the ground, facing +Y (Godot -Z), as iso_export's soldier; the
scene scales the people by 1.5 (PEOPLE_SCALE in camp_live_view.gd).

Roles (figure ids, see scripts/base/figure_model.gd): infantry and sniper (the troop types of packages/rules, people only: the tank
and the truck are vehicles, not figures), guard, farmer, and raider (the fictional Ash Legion: dark ash-grey coat and hood). No
insignia, no flags, no readable faces, no real uniform.

Run from the repo root (run alone; about half a minute):
  blender -b --factory-startup --python apps/godot/tools/blender/figures_export.py -- [lineup <out.png>]

Needs numpy for Blender's Python (see iso_export.py). Writes apps/godot/art/camp_live/figures/<role>.glb. With `lineup <png>` it
also renders every role and the actions to one still for review (Workbench, no GPU). Generated: do not edit the .glb by hand.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import iso_export as iso  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "art", "camp_live", "figures"))
SIDES = 8  # the limbs and the loads are eight-sided

# Colours (sRGB hex, as camp_kit.rgb). Khaki for the troops, plain linen for the farmer, ash grey for the raiders.
KHAKI = iso.ck.rgb("a39a74")
KHAKI_DARK = iso.ck.rgb("6b6a4e")  # a dark olive for the sniper: the light khaki swatch reads orange on the atlas
OLIVE = iso.ck.rgb("7f7a58")
TROUSER = iso.ck.rgb("5c4d3f")
LINEN = iso.ck.rgb("cbbd9f")
LINEN_DARK = iso.ck.rgb("8b7458")
SKIN = iso.ck.rgb("b08565")
BOOT = iso.ck.rgb("4e4036")
SACK = iso.ck.rgb("8d7c66")
STRAW = iso.ck.rgb("d0ac6a")
CAP = iso.ck.rgb("7a6450")
SCARF = iso.ck.rgb("b9a67f")
WOOD = iso.ck.rgb("6b4a33")
ASH = iso.ck.rgb("6e6a66")
ASH_DARK = iso.ck.rgb("4b4846")
HOOD_ASH = iso.ck.rgb("5a5754")
# The raider's wool reads as ash grey on its own atlas cell (the "ash" kind), not as the olive-grey of the nearest kit colour.
for _c in (ASH, ASH_DARK, HOOD_ASH):
    iso.EXACT_KIND[tuple(_c)] = "ash"
BUNDLE = iso.ck.rgb("59493a")

# The shared skeleton: name, head, tail (metres, rest pose), parent. Bones point down the limbs and up the spine.
BONES = [
    ("hips", (0, 0, 0.9), (0, 0, 1.0), None),
    ("spine", (0, 0, 0.95), (0, 0, 1.42), "hips"),
    ("head", (0, 0, 1.42), (0, 0, 1.78), "spine"),
    ("uarmL", (0.22, 0, 1.36), (0.23, 0, 1.02), "spine"),
    ("larmL", (0.23, 0, 1.02), (0.23, 0, 0.74), "uarmL"),
    ("uarmR", (-0.22, 0, 1.36), (-0.23, 0, 1.02), "spine"),
    ("larmR", (-0.23, 0, 1.02), (-0.23, 0, 0.74), "uarmR"),
    ("thighL", (0.1, 0, 0.9), (0.1, 0, 0.48), "hips"),
    ("shinL", (0.1, 0, 0.48), (0.1, 0, 0.06), "thighL"),
    ("thighR", (-0.1, 0, 0.9), (-0.1, 0, 0.48), "hips"),
    ("shinR", (-0.1, 0, 0.48), (-0.1, 0, 0.06), "thighR"),
]
BONE_NAMES = [b[0] for b in BONES]


class Body:
    """Parts in local metres: each part's verts, faces and colour, and the bone every vertex follows."""

    def __init__(self):
        self.verts, self.faces, self.cols, self.bone_of = [], [], [], []

    def add(self, verts, faces, col, bone):
        base = len(self.verts)
        self.verts += [tuple(v) for v in verts]
        self.bone_of += [bone] * len(verts)
        for f in faces:
            self.faces.append([base + i for i in f])
            self.cols.append(col)

    def tube(self, a, b, r0, r1, col, bone, sides=SIDES):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        u = d.orthogonal().normalized()
        v = d.cross(u)
        ring = lambda c, r: [c + (u * math.cos(t) + v * math.sin(t)) * r for t in (2 * math.pi * i / sides for i in range(sides))]
        verts = ring(a, r0) + ring(b, r1)
        faces = []
        for i in range(sides):
            j = (i + 1) % sides
            faces.append([i, j, sides + j, sides + i])
        faces.append(list(range(sides)))
        faces.append(list(range(sides, 2 * sides))[::-1])
        self.add(verts, faces, col, bone)

    def lathe(self, centre, profile, col, bone, sides=12):
        """Rings of ellipses about a vertical axis: profile = [(z, rx, ry)], bottom to top. A zero radius at an end closes it with a point."""
        cx, cy = centre[0], centre[1]
        verts, faces = [], []
        apex_lo = apex_hi = None
        rings = []
        for z, rx, ry in profile:
            if rx <= 0.0 or ry <= 0.0:
                rings.append(None)
                continue
            base = len(verts)
            for i in range(sides):
                t = 2 * math.pi * i / sides
                verts.append((cx + rx * math.cos(t), cy + ry * math.sin(t), z))
            rings.append(base)
        for k in range(len(rings) - 1):
            a, b = rings[k], rings[k + 1]
            if a is None and b is None:
                continue
            if a is None or b is None:
                # A point at one end: a fan from its apex to the ring.
                ring = a if b is None else b
                apex = len(verts)
                zc = profile[k][0] if a is None else profile[k + 1][0]
                verts.append((cx, cy, zc))
                for i in range(sides):
                    j = (i + 1) % sides
                    if a is None:
                        faces.append([apex, ring + i, ring + j])
                    else:
                        faces.append([apex, ring + j, ring + i])
                continue
            for i in range(sides):
                j = (i + 1) % sides
                faces.append([a + i, a + j, b + j, b + i])
        # Close the open ends with a cap when the profile ends on a ring.
        for end, idx in ((0, rings[0]), (-1, rings[-1])):
            if idx is not None:
                faces.append(list(range(idx, idx + sides))[:: 1 if end == 0 else -1])
        self.add(verts, faces, col, bone)

    def box(self, centre, size, col, bone):
        c = Vector(centre)
        sx, sy, sz = (s / 2 for s in size)
        corners = [(x, y, z) for x in (-sx, sx) for y in (-sy, sy) for z in (-sz, sz)]
        verts = [c + Vector(p) for p in corners]
        faces = [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
        self.add(verts, faces, col, bone)

    def sphere(self, centre, rx, ry, rz, col, bone, rings=4, sides=8):
        cx, cy, cz = centre
        profile = [(cz - rz, 0.0, 0.0)]
        for k in range(1, rings):
            phi = math.pi * k / rings
            profile.append((cz - rz * math.cos(phi), rx * math.sin(phi), ry * math.sin(phi)))
        profile.append((cz + rz, 0.0, 0.0))
        self.lathe((cx, cy), profile, col, bone, sides)


def build_body(role):
    """The figure's parts for one role: its coat, trousers, head gear and load. Returns the Body."""
    spec = ROLES[role]
    b = Body()
    coat, trousers, hem = spec["coat"], spec["trousers"], spec["hem"]
    # The trunk: a coat from its hem to the shoulders, slightly wider at the chest.
    b.lathe((0, 0), [(hem, 0.22, 0.16), (hem + 0.3, 0.17, 0.13), (1.0, 0.15, 0.12), (1.2, 0.19, 0.14), (1.4, 0.18, 0.13), (1.48, 0.11, 0.1), (1.5, 0.0, 0.0)], coat, "spine")
    # The hips and the legs' tops under the coat.
    b.lathe((0, 0), [(0.8, 0.16, 0.13), (1.0, 0.17, 0.14)], trousers, "hips")
    # Head: faceless, a skin ball under a cap, hood or hat.
    b.sphere((0, 0, 1.6), 0.095, 0.105, 0.13, SKIN, "head")
    head_gear = spec["head"]
    if head_gear == "cap":
        b.lathe((0, 0.01), [(1.6, 0.0, 0.0), (1.66, 0.105, 0.11), (1.73, 0.11, 0.115), (1.76, 0.0, 0.0)], CAP, "head")
    elif head_gear == "hood":
        b.sphere((0, -0.01, 1.6), 0.125, 0.135, 0.16, spec["hood"], "head")
    elif head_gear == "straw":
        b.lathe((0, 0), [(1.7, 0.2, 0.2), (1.73, 0.17, 0.17), (1.75, 0.1, 0.1), (1.84, 0.095, 0.095), (1.87, 0.0, 0.0)], STRAW, "head")
    # A scarf over the neck.
    b.lathe((0, 0), [(1.4, 0.11, 0.1), (1.48, 0.115, 0.105), (1.52, 0.0, 0.0)], SCARF, "spine")
    # The arms: a sleeve per segment, a hand (faceless), both sides.
    for side, s in (("L", 1), ("R", -1)):
        ax = 0.22 * s
        b.tube((ax, 0, 1.36), (ax * 1.05, 0, 1.02), 0.062, 0.055, coat, "uarm" + side)
        b.tube((ax * 1.05, 0, 1.02), (ax * 1.05, 0, 0.76), 0.055, 0.048, coat, "larm" + side)
        b.sphere((ax * 1.05, 0, 0.72), 0.05, 0.05, 0.055, SKIN, "larm" + side, rings=3, sides=6)
        # The legs: trousers, then boots.
        lx = 0.1 * s
        b.tube((lx, 0, 0.9), (lx, 0, 0.5), 0.1, 0.085, trousers, "thigh" + side)
        b.tube((lx, 0, 0.5), (lx, 0, 0.1), 0.085, 0.07, trousers, "shin" + side)
        b.box((lx, 0.04, 0.05), (0.13, 0.26, 0.1), BOOT, "shin" + side)
    # The load.
    load = spec["load"]
    if load == "pack":
        b.box((0, -0.2, 1.22), (0.24, 0.09, 0.3), TROUSER, "spine")  # a dark canvas-brown pack: SACK reads as roof tile on the atlas
    elif load == "bundle":
        b.tube((-0.16, -0.2, 1.72), (0.2, -0.2, 0.98), 0.05, 0.05, BUNDLE, "spine")
    elif load == "staff":
        b.tube((0.27, -0.06, 0.0), (0.27, -0.06, 1.9), 0.022, 0.022, WOOD, "spine")
    elif load == "sack":
        b.sphere((-0.05, -0.22, 1.0), 0.17, 0.14, 0.2, SACK, "spine")
    return b


ROLES = {
    "infantry": {"coat": KHAKI, "trousers": TROUSER, "hem": 0.78, "head": "cap", "load": "pack"},
    "sniper": {"coat": KHAKI_DARK, "trousers": TROUSER, "hem": 0.7, "head": "hood", "hood": OLIVE, "load": "bundle"},
    "guard": {"coat": OLIVE, "trousers": TROUSER, "hem": 0.4, "head": "cap", "load": "staff"},
    "farmer": {"coat": LINEN, "trousers": LINEN_DARK, "hem": 0.7, "head": "straw", "load": "sack"},
    "raider": {"coat": ASH, "trousers": ASH_DARK, "hem": 0.4, "head": "hood", "hood": HOOD_ASH, "load": None},
}


def make_rig(name):
    arm = bpy.data.armatures.new(name + "_rig")
    rig = bpy.data.objects.new(name + "_rig", arm)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for bone, head, tail, parent in BONES:
        eb = arm.edit_bones.new(bone)
        eb.head, eb.tail = Vector(head), Vector(tail)
        if parent:
            eb.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    rig.rotation_mode = "XYZ"
    return rig


def figure(role):
    """One figure: its armature and its skinned mesh, at the origin."""
    b = build_body(role)
    me = iso.build_mesh("figure_" + role, b.verts, b.faces, b.cols, shade=True)
    ob = iso.place("figure_" + role, me)
    for bone in BONE_NAMES:
        idx = [i for i, bn in enumerate(b.bone_of) if bn == bone]
        if idx:
            ob.vertex_groups.new(name=bone).add(idx, 1.0, "REPLACE")
    rig = make_rig(role)
    ob.parent = rig
    mod = ob.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    rig.animation_data_create()
    return rig, ob


# The actions: each is a function of the phase t in [0, 1) (cyclic actions) and returns the pose dict for that frame.

def _walk_like(p, leg, arm, bob, bend_gain, lean=0.0):
    s = math.sin(p)
    pose = {
        "thighL": ((leg * s, 0, 0)), "thighR": ((-leg * s, 0, 0)),
        "shinL": ((-bend_gain * max(0.0, -s), 0, 0)), "shinR": ((-bend_gain * max(0.0, s), 0, 0)),
        "uarmL": ((-arm * s, 0, 0)), "uarmR": ((arm * s, 0, 0)),
        "larmL": ((-0.25, 0, 0)), "larmR": ((-0.25, 0, 0)),
        "spine": ((lean, 0, 0)),
        "hips": ((0, 0, 0)),
    }
    loc = (0.0, 0.0, bob * (1 - math.cos(2 * p)) / 2)
    return pose, loc


def pose_idle(t):
    p = 2 * math.pi * t
    pose = {"spine": (0.01 * math.sin(p), 0, 0), "head": (0.02 * math.sin(p), 0.05 * math.sin(p * 0.5), 0),
            "uarmL": (0.05 * math.sin(p), 0, 0), "uarmR": (-0.05 * math.sin(p), 0, 0)}
    return pose, (0.0, 0.0, 0.006 * (1 - math.cos(p)) / 2)


def pose_walk(t):
    return _walk_like(2 * math.pi * t, 0.42, 0.3, 0.015, 0.55)


def pose_run(t):
    p = 2 * math.pi * t
    pose, loc = _walk_like(p, 0.8, 0.7, 0.04, 1.1, lean=0.15)
    pose["larmL"] = (-0.9, 0, 0)
    pose["larmR"] = (-0.9, 0, 0)
    return pose, (0.0, 0.0, 0.04 * (1 - math.cos(2 * p)) / 2)


def pose_carry(t):
    p = 2 * math.pi * t
    s = math.sin(p)
    pose = {
        "thighL": (0.3 * s, 0, 0), "thighR": (-0.3 * s, 0, 0),
        "shinL": (-0.3 * max(0.0, -s), 0, 0), "shinR": (-0.3 * max(0.0, s), 0, 0),
        "uarmL": (1.35, 0, 0), "uarmR": (1.35, 0, 0),
        "larmL": (0.3, 0, 0), "larmR": (0.3, 0, 0),
        "spine": (0.08, 0, 0),
    }
    return pose, (0.0, 0.0, 0.012 * (1 - math.cos(2 * p)) / 2)


def pose_cheer(t):
    p = 2 * math.pi * t
    pose = {
        "uarmL": (-2.8 + 0.12 * math.sin(p), 0, 0), "uarmR": (-2.8 - 0.12 * math.sin(p), 0, 0),
        "larmL": (-0.2, 0, 0), "larmR": (-0.2, 0, 0),
        "spine": (-0.04, 0.0, 0.05 * math.sin(p)),
        "head": (-0.15, 0, 0),
    }
    return pose, (0.0, 0.0, 0.04 * abs(math.sin(p)))


def pose_attack(t):
    # Wind up (0 to 0.25), push (0.25 to 0.5), then back to rest (0.5 to 1.0): a forward thrust with the right arm, the left guarding.
    def ease(a, b, x):
        u = min(1.0, max(0.0, (x - a) / (b - a)))
        return u * u * (3 - 2 * u)
    if t < 0.25:
        k = ease(0.0, 0.25, t)
        right, lean, step = -0.5 * k, -0.03 * k, -0.2 * k
    elif t < 0.5:
        k = ease(0.25, 0.5, t)
        right, lean, step = -0.5 + 2.0 * k, 0.18 * k, -0.2 + 0.6 * k
    else:
        k = ease(0.5, 1.0, t)
        right, lean, step = 1.5 * (1 - k), 0.18 * (1 - k), 0.4 * (1 - k)
    pose = {
        "uarmR": (right, 0, 0), "larmR": (-0.3, 0, 0),
        "uarmL": (0.9, 0, 0), "larmL": (-0.6, 0, 0),
        "spine": (lean, 0, 0),
        "thighL": (step, 0, 0), "thighR": (-step, 0, 0),
    }
    return pose, (0.0, 0.0, 0.0)


def pose_fall(t):
    # A plain drop: the body tips forward over the hips, which sink to the ground; then it lies still. Not cyclic.
    def ease(x):
        u = min(1.0, max(0.0, x))
        return u * u
    k = ease(t / 0.8)
    pose = {
        "hips": (-1.5 * k, 0, 0),
        "uarmL": (0.6 * k, 0, 0), "uarmR": (0.6 * k, 0, 0),
        "thighL": (0.5 * k, 0, 0), "thighR": (0.5 * k, 0, 0),
    }
    return pose, (0.0, 0.0, -0.75 * k)


# name: (function, frames, cyclic)
ACTIONS = {
    "idle": (pose_idle, 24, True),
    "walk": (pose_walk, 12, True),
    "run": (pose_run, 10, True),
    "carry": (pose_carry, 12, True),
    "cheer": (pose_cheer, 16, True),
    "attack": (pose_attack, 12, False),
    "fall": (pose_fall, 20, False),
}


def key_actions(rig):
    """Keys every action on the rig (the first figure), once: the others reuse the same action datablocks (same bone names)."""
    ad = rig.animation_data_create()
    actions = {}
    for name, (fn, n, cyclic) in ACTIONS.items():
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        ad.action = act
        last = n if cyclic else n - 1
        for f in range(last + 1):
            t = f / n if cyclic else f / (n - 1)
            pose, loc = fn(t)
            for bone in BONE_NAMES:
                pb = rig.pose.bones[bone]
                pb.rotation_mode = "XYZ"
                pb.rotation_euler = pose.get(bone, (0.0, 0.0, 0.0))
                pb.keyframe_insert("rotation_euler", frame=f + 1)
                if bone == "hips":
                    pb.location = loc
                    pb.keyframe_insert("location", frame=f + 1)
        actions[name] = act
    ad.action = actions["idle"]
    return actions


def export(name, rig, ob):
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = rig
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
        export_animations=True,
        export_animation_mode="ACTIONS",
    )
    tris = iso.triangles(ob.data)
    print("FIG", name, "tris", tris, "bytes", os.path.getsize(path))
    return tris


def atlas_albedo(tree, bsdf, atlas_path):
    """The game's paint in the review: the atlas cell of each face (UV2 + the box UV's fraction inside the cell, as iso_toon.gdshader
    samples it), times the vertex colour (the tone). The toon's bands are not drawn here: this is the paint, not the light."""
    n = tree.nodes
    links = tree.links

    def add(kind, x, y):
        nd = n.new(kind)
        nd.location = (x, y)
        return nd

    uv = add("ShaderNodeUVMap", -1000, 200)
    uv.uv_map = "UVMap"
    cell = add("ShaderNodeUVMap", -1000, -200)
    cell.uv_map = "UV2"
    sep = add("ShaderNodeSeparateXYZ", -800, 200)
    links.new(uv.outputs["UV"], sep.inputs["Vector"])
    fu = add("ShaderNodeMath", -650, 260)
    fu.operation = "FRACT"
    fv = add("ShaderNodeMath", -650, 140)
    fv.operation = "FRACT"
    links.new(sep.outputs["X"], fu.inputs[0])
    links.new(sep.outputs["Y"], fv.inputs[0])
    mu = add("ShaderNodeMath", -500, 260)
    mu.operation = "MULTIPLY"
    mu.inputs[1].default_value = 0.25  # the cell is a quarter of the atlas across
    mv = add("ShaderNodeMath", -500, 140)
    mv.operation = "MULTIPLY"
    mv.inputs[1].default_value = -0.5  # and half of it down (Blender's v is up, so the cell runs down from its top-left corner)
    links.new(fu.outputs["Value"], mu.inputs[0])
    links.new(fv.outputs["Value"], mv.inputs[0])
    comb = add("ShaderNodeCombineXYZ", -350, 200)
    links.new(mu.outputs["Value"], comb.inputs["X"])
    links.new(mv.outputs["Value"], comb.inputs["Y"])
    off = add("ShaderNodeVectorMath", -180, 200)
    off.operation = "ADD"
    links.new(comb.outputs["Vector"], off.inputs[0])
    links.new(cell.outputs["UV"], off.inputs[1])
    tex = add("ShaderNodeTexImage", 0, 200)
    tex.image = bpy.data.images.load(os.path.abspath(atlas_path), check_existing=True)
    links.new(off.outputs["Vector"], tex.inputs["Vector"])
    vc = add("ShaderNodeVertexColor", 0, -60)
    vc.layer_name = "Col"
    tone = add("ShaderNodeMixRGB", 200, 100)
    tone.blend_type = "MULTIPLY"
    tone.inputs["Fac"].default_value = 1.0
    links.new(tex.outputs["Color"], tone.inputs["Color1"])
    links.new(vc.outputs["Color"], tone.inputs["Color2"])
    links.new(tone.outputs["Color"], bsdf.inputs["Base Color"])


def lineup(path, actions, figs):
    """One still for review: every role at idle in a row, and the infantry in each action in a second row. Workbench, no GPU."""
    scene = bpy.context.scene
    # Cycles on the CPU (no GPU or EGL on this machine): a few samples, the vertex colours through the material.
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.render.resolution_x, scene.render.resolution_y = 1600, 720
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = path
    mat = bpy.data.materials.get("iso_palette")
    if mat is not None:
        mat.use_nodes = True
        tree = mat.node_tree
        bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
        atlas_albedo(tree, bsdf, os.path.join(HERE, "..", "..", "art", "iso_test", "materials", "iso_atlas.webp"))
    world = bpy.data.worlds.new("lineup_world")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.9, 0.84, 0.74, 1.0)
    scene.world = world
    sun = bpy.data.lights.new("lineup_sun", "SUN")
    sun.energy = 3.0
    sun_ob = bpy.data.objects.new("lineup_sun", sun)
    sun_ob.rotation_euler = (math.radians(50), 0, math.radians(-35))
    bpy.context.collection.objects.link(sun_ob)
    cam_data = bpy.data.cameras.new("lineup_cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 7.6
    cam = bpy.data.objects.new("lineup_cam", cam_data)
    bpy.context.collection.objects.link(cam)
    target = Vector((2.4, -0.7, 0.95))
    scene.camera = cam
    row_a = list(figs.items())
    for i, (role, (rig, ob)) in enumerate(row_a):  # the infantry row (figs) plus every role at idle
        rig.location = (i * 1.1, 0.0, 0.0)
        rig.animation_data.action = actions["idle"]
    row_b = [(n, actions[n]) for n in ACTIONS]
    for i, (name, act) in enumerate(row_b):
        rig, ob = figs["infantry"]
        dup_rig, dup_ob = _clone(rig, ob, name)
        dup_rig.location = (i * 1.1, -1.5, 0.0)
        dup_rig.animation_data.action = act
    scene.frame_set(7)  # one frame for every row: a mid-stride, mid-swing still
    # Two views: the front (+Y, the way the figures walk) and the back (-Y), so the packs and the hats can be checked from both.
    for suffix, sign in (("", 1.0), ("_back", -1.0)):
        cam.location = target + Vector((-6.0, sign * 14.0, 8.0))
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = path.replace(".png", suffix + ".png")
        bpy.ops.render.render(write_still=True)
        print("LINEUP", scene.render.filepath)


def _clone(rig, ob, name):
    rig2 = rig.copy()
    rig2.data = rig.data
    rig2.name = "lineup_" + name + "_rig"
    bpy.context.collection.objects.link(rig2)
    ob2 = ob.copy()
    ob2.data = ob.data
    ob2.name = "lineup_" + name
    ob2.parent = rig2
    bpy.context.collection.objects.link(ob2)
    for m in ob2.modifiers:
        m.object = rig2
    rig2.animation_data_create()
    return rig2, ob2


def clear_actions(figs):
    """Forgets the actions of the figures already exported (the next role keys its own under the plain names)."""
    for rig, _ in figs.values():
        if rig.animation_data is not None:
            rig.animation_data.action = None
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)
    figs = {}
    tris = {}
    # Each figure's actions are keyed on its own rig and exported with it, one role at a time. Keying every rig from the first one's
    # actions left the raider's hips at rest in its fall clip (the other rigs' fcurves were not written for it), so the actions are
    # cleared and keyed again for each role: only that role's actions are in the file, under their plain names.
    for role in ROLES:
        clear_actions(figs)
        rig, ob = figure(role)
        actions = key_actions(rig)
        rig.animation_data.action = actions["idle"]
        figs[role] = (rig, ob)
        tris[role] = export(role, rig, ob)
    if "lineup" in argv:
        clear_actions(figs)
        rig, ob = figs["infantry"]
        actions = key_actions(rig)
        for r, (other, _) in figs.items():
            other.animation_data.action = actions["idle"]
        lineup(argv[argv.index("lineup") + 1], actions, figs)
    worst = max(tris.values())
    assert worst <= 1500, "a figure is over 1 500 triangles: %d" % worst
    print("FIGURES done", tris)


if __name__ == "__main__":
    main()
