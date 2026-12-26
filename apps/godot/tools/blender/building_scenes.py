"""Makes the editable scene of each building's look (visuals/buildings/<id>/look_<n>.tscn). Run from apps/godot:

  blender -b -P tools/blender/building_scenes.py -- [id:look ...] [again]

A scene that is there already is left alone, because it may have been changed by hand in the editor: name it and say "again" to start it
over. A new scene has the look's picture, the cloths of the Blender model set to move in the wind, and the parts listed in PARTS.
"""

import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402,F401  (gives mathutils when Blender is used as a Python module)
import camp_houses  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402

LOOKS = (1, 2, 3, 4)
MAX_SWAYS = 6
# The mast in the command post's yard stands on the painted ground: its top, in painting px (as in cine_shots.pole_flag).
MAST_TOP = (446.0, 394.0 - 418.0 * ck.UP)
WORLD = 0.5


def cloths(name, look):
    """The boxes (painting px) of the canvas in the model, the biggest first."""
    found, draw = [], ck.Kit.canvas

    def canvas(kit, corners, *args, **kw):
        pts = [cr.painting_px(kit.frame @ camp_houses.Vector(p)) for p in corners]
        x0, x1 = min(p[0] for p in pts), max(p[0] for p in pts)
        y0, y1 = min(p[1] for p in pts), max(p[1] for p in pts)
        # Cots lie flat near the ground and nothing moves them.
        if max(p[2] for p in corners) > 20:
            found.append((x0, y0, x1 - x0, y1 - y0))
        return draw(kit, corners, *args, **kw)
    ck.Kit.canvas = canvas
    try:
        camp_houses.kit(name, look)
    finally:
        ck.Kit.canvas = draw
    return sorted(found, key=lambda r: -r[2] * r[3])[:MAX_SWAYS]


def scene(name, look, art):
    data = art["%s_%d" % (name, look)]
    corner = data["base"][1]

    def local(x, y):
        return round((x - corner[0]) * WORLD, 2), round((y - corner[1]) * WORLD, 2)
    x, y = local(*data["body"][:2])
    ext = ['[ext_resource type="Script" path="res://scripts/visuals/building_visual.gd" id="1"]',
           '[ext_resource type="Texture2D" path="res://art/camp/buildings/%s_%d.webp" id="2"]' % (name, look)]
    parts = []
    if name == "hq":
        ext.append('[ext_resource type="PackedScene" path="res://visuals/parts/flag/flag.tscn" id="3"]')
        parts.append('[node name="Flag" parent="." instance=ExtResource("3")]\nposition = Vector2(%s, %s)' % local(*MAST_TOP))
    if name == "farm":
        ext.append('[ext_resource type="PackedScene" path="res://visuals/parts/smoke/smoke.tscn" id="3"]')
        parts.append('[node name="Smoke" parent="." groups=["hearth"] instance=ExtResource("3")]\nposition = Vector2(%s, %s)' % local(*data["chimney"]))
    boxes = []
    for bx, by, w, h in cloths(name, look):
        # A little wider than the cloth: the shader fades to nothing at the edge of the oval.
        lx, ly = local(bx - w * 0.1, by - h * 0.1)
        boxes.append("Rect2(%s, %s, %s, %s)" % (lx, ly, round(w * 1.2 * WORLD, 2), round(h * 1.2 * WORLD, 2)))
    lines = ["[gd_scene format=3]", ""] + ext + ["", '[node name="%s%d" type="Node2D"]' % ("".join(p.title() for p in name.split("_")), look), 'script = ExtResource("1")']
    if boxes:
        lines.append("sways = Array[Rect2]([%s])" % ", ".join(boxes))
    lines += ["", '[node name="Body" type="Sprite2D" parent="."]', "position = Vector2(%s, %s)" % (x, y),
              "scale = Vector2(0.333333, 0.333333)", 'texture = ExtResource("2")', "centered = false", ""]
    for p in parts:
        lines += [p, ""]
    return "\n".join(lines)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    again = "again" in args
    named = [a.split(":") for a in args if ":" in a]
    art = json.load(open(os.path.join(os.getcwd(), "data", "camp-art.json")))
    for name, look in [(n, int(v)) for n, v in named] or [(n, v) for n in camp_houses.PLACES for v in LOOKS]:
        path = os.path.join(os.getcwd(), "visuals", "buildings", name, "look_%d.tscn" % look)
        if os.path.exists(path) and not (again and named):
            print("KEPT", name, look)
            continue
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(scene(name, look, art))
        print("SCENE", name, look, flush=True)


if __name__ == "__main__":
    main()
