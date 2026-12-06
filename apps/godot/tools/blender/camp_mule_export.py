"""The camp's mule and its hand cart (docs/camp-3d-plan.md, phase 3b): a rigged mule (walk and idle) and the cart it pulls, on the
same atlas, toon and ink as the camp and the people (figures_export.py's body parts, one mesh each, rigidly skinned).

Run from the repo root (run alone; under a minute):
  blender -b --factory-startup --python apps/godot/tools/blender/camp_mule_export.py

Writes apps/godot/art/camp_live/figures/mule.glb (armature: body, neck, head, tail, four legs; actions walk and idle) and
apps/godot/art/camp_live/props/cart.glb (static). One Blender unit is one metre, feet on the ground, facing +Y (as the people), so
the scene scales both by PEOPLE_SCALE like the people. Generated: do not edit the .glb by hand. No insignia, no faces.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import figures_export as fx  # noqa: E402
import iso_export as iso  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "art", "camp_live"))
HIDE = iso.ck.rgb("8d7c66")  # the pack and the coat: the atlas's cloth
DARK = iso.ck.rgb("5c4d3f")  # the legs and the ears: cloth too
MANE = iso.ck.rgb("4e4036")  # hooves and muzzle: the wood kind
WOOD = iso.ck.rgb("6b4a33")
IRON = iso.ck.rgb("504842")
SACK = iso.ck.rgb("b59a6c")
SIDES = 8

# name, head, tail, parent: the mule's bones (metres, rest pose).
BONES = [
    ("body", (0, -0.8, 0.85), (0, 0.8, 0.85), None),
    ("neck", (0, 0.7, 1.0), (0, 1.0, 1.25), "body"),
    ("head", (0, 1.0, 1.25), (0, 1.2, 1.3), "neck"),
    ("legFL", (0.18, 0.6, 0.72), (0.18, 0.6, 0.02), "body"),
    ("legFR", (-0.18, 0.6, 0.72), (-0.18, 0.6, 0.02), "body"),
    ("legBL", (0.18, -0.6, 0.72), (0.18, -0.6, 0.02), "body"),
    ("legBR", (-0.18, -0.6, 0.72), (-0.18, -0.6, 0.02), "body"),
    ("tail", (0, -0.85, 0.95), (0, -1.05, 0.7), "body"),
]
BONE_NAMES = [b[0] for b in BONES]


def build_mule():
    b = fx.Body()
    b.box((0, 0, 0.98), (0.6, 1.7, 0.52), HIDE, "body")  # barrel
    b.box((0, 0.1, 1.3), (0.5, 0.9, 0.08), SACK, "body")  # pack on the back
    b.tube((0, 0.72, 1.12), (0, 1.0, 1.3), 0.2, 0.17, HIDE, "neck", SIDES)
    b.box((0, 1.16, 1.36), (0.24, 0.42, 0.26), HIDE, "head")  # head
    b.box((0, 1.38, 1.22), (0.18, 0.22, 0.18), MANE, "head")  # muzzle
    for x in (0.07, -0.07):
        b.box((x, 1.02, 1.56), (0.05, 0.05, 0.22), DARK, "head")  # ears
    b.tube((0, -0.85, 1.0), (0, -1.05, 0.72), 0.03, 0.02, DARK, "tail", 6)
    for x, y, bone in ((0.18, 0.6, "legFL"), (-0.18, 0.6, "legFR"), (0.18, -0.6, "legBL"), (-0.18, -0.6, "legBR")):
        b.tube((x, y, 0.72), (x, y, 0.06), 0.07, 0.05, DARK, bone, SIDES)
        b.box((x, y, 0.04), (0.14, 0.2, 0.08), MANE, bone)  # hoof
    return b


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


def mule():
    b = build_mule()
    me = iso.build_mesh("mule", b.verts, b.faces, b.cols, shade=True)
    ob = iso.place("mule", me)
    for bone in BONE_NAMES:
        idx = [i for i, bn in enumerate(b.bone_of) if bn == bone]
        if idx:
            ob.vertex_groups.new(name=bone).add(idx, 1.0, "REPLACE")
    rig = make_rig("mule")
    ob.parent = rig
    mod = ob.modifiers.new("rig", "ARMATURE")
    mod.object = rig
    rig.animation_data_create()
    return rig, ob


def pose_walk(t):
    s = math.sin(2 * math.pi * t)
    leg = 0.42
    return {
        "legFL": (leg * s, 0, 0), "legBR": (leg * s, 0, 0),
        "legFR": (-leg * s, 0, 0), "legBL": (-leg * s, 0, 0),
        "neck": (0.05 * math.sin(4 * math.pi * t), 0, 0),
        "tail": (0, 0, 0.12 * math.sin(2 * math.pi * t)),
    }, (0.0, 0.0, 0.025 * (1 - math.cos(4 * math.pi * t)) / 2)


def pose_idle(t):
    return {
        "neck": (0, 0, 0.08 * math.sin(2 * math.pi * t)),
        "head": (0.04 * math.sin(4 * math.pi * t), 0, 0),
        "tail": (0, 0, 0.2 * math.sin(2 * math.pi * t + 0.5)),
    }, (0.0, 0.0, 0.0)


ACTIONS = {"idle": (pose_idle, 24), "walk": (pose_walk, 12)}


def key_actions(rig):
    ad = rig.animation_data_create()
    actions = {}
    for name, (fn, n) in ACTIONS.items():
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        ad.action = act
        for f in range(n + 1):
            pose, loc = fn(f / n)
            for bone in BONE_NAMES:
                pb = rig.pose.bones[bone]
                pb.rotation_mode = "XYZ"
                pb.rotation_euler = pose.get(bone, (0.0, 0.0, 0.0))
                pb.keyframe_insert("rotation_euler", frame=f + 1)
                if bone == "body":
                    pb.location = loc
                    pb.keyframe_insert("location", frame=f + 1)
        actions[name] = act
    ad.action = actions["idle"]
    return actions


def cart():
    """The hand cart: a bed with sideboards, two wheels on one axle (axis along x), two shafts toward +Y, and a load of sacks."""
    b = fx.Body()
    b.box((0, 0, 0.85), (1.1, 1.6, 0.14), WOOD, None)  # bed
    for x in (0.55, -0.55):
        b.box((x, 0, 1.05), (0.06, 1.6, 0.3), WOOD, None)  # sideboards
    for y in (0.8, -0.8):
        b.box((0, y, 1.05), (1.1, 0.06, 0.3), WOOD, None)  # front and back boards
    for x, y in ((0.3, 0.1), (-0.25, -0.2), (0.1, -0.5)):
        b.box((x, y, 1.05 + 0.13), (0.5, 0.45, 0.3), SACK, None)  # sacks
    for x in (0.3, -0.3):
        b.box((x, 1.2, 0.85), (0.08, 1.4, 0.08), WOOD, None)  # shafts
    for x in (0.7, -0.7):  # two wheels outside the bed, each a disc in the y-z plane (its axis along x)
        s = math.copysign(1.0, x)
        b.tube((x - 0.04 * s, 0, 0.6), (x + 0.04 * s, 0, 0.6), 0.6, 0.6, WOOD, None, 12)
        b.tube((x - 0.06 * s, 0, 0.6), (x + 0.06 * s, 0, 0.6), 0.12, 0.12, IRON, None, 8)  # hub
    return b


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(os.path.join(ROOT, "figures"), exist_ok=True)
    os.makedirs(os.path.join(ROOT, "props"), exist_ok=True)
    fx.OUT = os.path.join(ROOT, "figures")
    rig, ob = mule()
    actions = key_actions(rig)
    rig.animation_data.action = actions["idle"]
    tris_mule = fx.export("mule", rig, ob)
    iso.OUT = ROOT
    c = cart()
    me = iso.build_mesh("cart", c.verts, c.faces, c.cols, shade=True)
    ob2 = iso.place("cart", me)
    iso.export("props/cart", [ob2])
    print("MULE done tris", tris_mule, "cart tris", iso.triangles(me), flush=True)


if __name__ == "__main__":
    main()
