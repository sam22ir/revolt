"""The modern town's farm, built in Blender to match the town sprites (bright saturated isometric, beige walls, blue roofs).
The town art has no farm sprite, so this one is ours: a barn, two grain silos, crop rows, a tractor, hay, and crates, barrels and a
jerrycan from Poly Haven (CC0, see apps/godot/art/CREDITS-farm.md). Same fixed camera as the camp (30 degrees up, 45 round).
Run from apps/godot with the bpy module:

  SAMPLES=64 python3 tools/blender/modern_farm_town.py <assets dir with polyhaven/> tools/town/farm_blender.png
"""


import math
import os
import sys

import bpy  # noqa: I001
import bmesh  # noqa: E402,F401
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icons_modern as im  # noqa: E402
import modern_camp as mc  # noqa: E402

R = math.radians
PPU = float(os.environ.get("PPU", "20"))  # painting px per metre
K = 1.5  # canvas px per painting px
SAMPLES = int(os.environ.get("SAMPLES", "64"))

WALL = (0.92, 0.80, 0.58)
BLUE = (0.05, 0.28, 0.85)
WHITE = (0.93, 0.93, 0.9)


def box(name, x, y, z, w, d, h, m, bevel=0.04, rot=0.0):
    return im.box(name, Vector((x, y, z + h / 2)), (w, d, h), m, rot=(0, 0, R(rot)), bevel=bevel)


def prism(name, x, y, z, w, d, h, m):
    """A triangular gable block: width w (x), depth d (y, the base), height h; ridge along x."""
    def build(bm):
        pts = [(-w / 2, -d / 2, 0), (-w / 2, d / 2, 0), (-w / 2, 0, h), (w / 2, -d / 2, 0), (w / 2, d / 2, 0), (w / 2, 0, h)]
        v = [bm.verts.new(p) for p in pts]
        bm.faces.new((v[0], v[1], v[2]))
        bm.faces.new((v[5], v[4], v[3]))
        bm.faces.new((v[0], v[2], v[5], v[3]))
        bm.faces.new((v[1], v[4], v[5], v[2]))
        bm.faces.new((v[0], v[3], v[4], v[1]))
    o = im.mesh_from(name, build)
    o.location = (x, y, z)
    im.put(o, m, smooth=False)
    return o


def asset(root, folder, at, yaw=0.0, scale=1.0):
    path = os.path.join(root, "polyhaven", folder, f"{folder}_1k.gltf")
    before = {o.name for o in bpy.data.objects}
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o.name not in before]
    top = [o for o in new if o.parent is None]
    for o in top:
        o.rotation_mode = "XYZ"
        o.scale = (scale, scale, scale)
        o.location = Vector(at)
        o.rotation_euler = (o.rotation_euler[0], o.rotation_euler[1], R(yaw))
    return new


def tractor(m, x, y, yaw):
    body = im.mat("tr_body", (0.1, 0.55, 0.2), 0.4, coat=0.3)
    dark = im.mat("tr_dark", (0.08, 0.08, 0.09), 0.7)
    glass = im.mat("tr_glass", (0.55, 0.8, 0.95), 0.1)
    c, s = math.cos(R(yaw)), math.sin(R(yaw))

    def p(a, b):
        return x + a * c - b * s, y + a * s + b * c

    bx, by = p(0.5, 0)
    im.box("t_hood", Vector((bx, by, 0.85)), (1.3, 0.7, 0.55), body, rot=(0, 0, R(yaw)), bevel=0.06)
    cx, cy = p(-0.6, 0)
    im.box("t_cab", Vector((cx, cy, 1.35)), (0.9, 0.85, 1.0), glass, rot=(0, 0, R(yaw)), bevel=0.06)
    rx, ry = p(-0.6, 0)
    im.box("t_roof", Vector((rx, ry, 1.9)), (1.1, 1.05, 0.1), body, rot=(0, 0, R(yaw)), bevel=0.03)
    for a, b, r in ((-0.65, 0.5, 0.42), (-0.65, -0.5, 0.42), (0.75, 0.42, 0.28), (0.75, -0.42, 0.28)):
        wx, wy = p(a, b)
        im.cylinder("t_wheel", Vector((wx, wy, r)), r, 0.24, dark, rot=(R(90), 0, R(yaw)), segs=20)


def hay(x, y, z=0.0):
    straw = im.mat("hay", (0.95, 0.75, 0.2), 0.95, noise=(60, (0.8, 0.6, 0.12)))
    im.cylinder("bale", Vector((x, y, z + 0.4)), 0.42, 0.8, straw, rot=(R(90), 0, 0), segs=20)


def build(root):
    pad = im.mat("pad", (0.72, 0.62, 0.42), 0.95, noise=(30, (0.6, 0.5, 0.33)))
    wall = im.mat("wall", WALL, 0.8, noise=(25, (0.82, 0.7, 0.5)))
    roof = im.mat("roof", BLUE, 0.4, coat=0.25)
    white = im.mat("white", WHITE, 0.45, metal=0.2)
    trim = im.mat("trim", (0.95, 0.95, 0.92), 0.5)
    glass = im.mat("glass", (0.3, 0.6, 0.9), 0.1)
    soil = im.mat("soil", (0.42, 0.24, 0.1), 1.0)
    leaf = im.mat("leaf", (0.3, 0.7, 0.12), 0.8, noise=(40, (0.2, 0.55, 0.08)))
    grass = im.mat("grass", (0.35, 0.58, 0.16), 0.95, noise=(30, (0.28, 0.5, 0.12)))
    steel = im.mat("steel", (0.75, 0.78, 0.82), 0.3, metal=0.8)

    box("pad", 0, 0, 0, 12.0, 9.5, 0.14, pad, bevel=0.05)
    box("lawn", 3.0, -0.2, 0.14, 4.8, 6.0, 0.04, grass, bevel=0.02)
    # Barn at the back left: beige walls, blue gabled roof, a big door.
    bx, by = -2.2, 1.7
    box("barn", bx, by, 0.14, 5.0, 3.6, 2.6, wall, bevel=0.08)
    prism("gable", bx, by, 2.74, 5.0, 3.6, 1.5, wall)
    for sgn in (1, -1):
        im.box("roof", Vector((bx, by + sgn * 0.95, 3.52)), (5.5, 2.45, 0.16), roof, rot=(R(-sgn * 39.8), 0, 0), bevel=0.03)
    box("door", bx + 0.2, by - 1.82, 0.14, 2.0, 0.08, 1.9, roof, bevel=0.02)
    box("door_x", bx + 0.2, by - 1.87, 0.5, 2.0, 0.04, 0.12, trim, bevel=0.0, rot=0)
    for wx in (bx - 1.7, bx + 2.0):
        box("win", wx, by - 1.82, 1.3, 0.6, 0.06, 0.7, glass, bevel=0.0)
    box("loft", bx + 0.2, by - 1.82, 2.9, 0.7, 0.06, 0.6, glass, bevel=0.0)
    # Two grain silos, white with blue caps.
    for k, (sx, sy) in enumerate(((1.4, 2.4), (3.1, 2.4))):
        im.cylinder("silo", Vector((sx, sy, 2.2)), 0.8, 4.2, white, segs=40)
        im.cylinder("cap", Vector((sx, sy, 4.6)), 0.84, 0.6, roof, segs=40, cone_top=0.1)
        for z in (1.0, 2.2, 3.4):
            im.torus("band", Vector((sx, sy, z)), 0.81, 0.03, steel)
    box("pipe", 2.25, 2.4, 1.1, 0.12, 0.12, 3.0, steel, bevel=0.0)
    # Crop rows in front.
    for r in range(4):
        y = -1.5 - r * 0.75
        box("bed", -2.4, y, 0.14, 5.6, 0.5, 0.2, soil, bevel=0.05)
        for q in range(10):
            im.sphere("crop", Vector((-4.7 + q * 0.5, y, 0.5)), (0.27, 0.27, 0.3), leaf, segs=12)
    # Yard: tractor, hay, crates, barrels, fence.
    tractor(None, 2.4, -1.2, 0)
    for hx, hy, hz in ((4.8, -3.3, 0.14), (5.5, -2.6, 0.14), (5.1, -3.0, 0.95)):
        hay(hx, hy, hz)
    asset(root, "wooden_crate_01", (4.9, 0.4, 0.14), 20, 1.4)
    asset(root, "wooden_crate_01", (5.7, -0.4, 0.14), 40, 1.4)
    asset(root, "wooden_crate_02", (5.2, 0.0, 1.0), 10, 1.2)
    asset(root, "wooden_barrels_01", (0.6, -3.6, 0.14), 0, 1.3)
    asset(root, "metal_jerrycan", (2.4, -3.5, 0.14), 30, 1.5)
    for fx in range(-5, 6):
        box("post", fx * 1.0, -4.6, 0.14, 0.1, 0.1, 0.9, trim, bevel=0.01)
    box("rail", 0, -4.6, 0.65, 10.0, 0.05, 0.08, trim, bevel=0.0)
    box("rail2", 0, -4.6, 0.35, 10.0, 0.05, 0.08, trim, bevel=0.0)


def main():
    root, out = sys.argv[-2], sys.argv[-1]
    sc = mc.scene((0, 0, 1, 1))
    sc.cycles.samples = SAMPLES
    before = {o.name for o in bpy.data.objects}
    build(root)
    for o in list(bpy.data.objects):
        if o.name in before or o.type in ("CAMERA", "LIGHT") or o.parent is not None:
            continue
        o.scale = tuple(s * PPU for s in o.scale)
        o.location = (o.location[0] * PPU, o.location[1] * PPU, o.location[2] * PPU)
    w, h = 560, 520
    cx, cy = mc.CENTRE
    mc.frame(sc, (cx - w / 2, cy - h * 0.72, w, h), K)
    sc.render.filepath = out + ".raw.png"
    bpy.ops.render.render(write_still=True)
    from PIL import Image

    im_ = Image.open(sc.render.filepath).convert("RGBA")
    im_.crop(im_.getchannel("A").getbbox()).save(out)
    os.remove(sc.render.filepath)
    print("saved", out)


main()
