"""MOCKUP of the modern era's walled-town base (flat ground, a perimeter wall and gate, roads, the eleven buildings, empty lots,
vehicles and troops). The camera looks straight along the town's long axis (no 45 degree turn) so buildings face the player.
Run from apps/godot with the bpy module:

  SAMPLES=48 SCALE=0.5 python3 tools/blender/modern_town.py <out.png>

Metres in the layout; PIXEL_PER_UNIT turns them into painting px (1 m = 32 px, the ground foreshortened by 0.5 vertically).
"""

import json
import math
import os
import random
import sys

import bpy  # noqa: I001
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icons_modern as im  # noqa: E402
import modern_board as mb  # noqa: E402
import modern_camp as mc  # noqa: E402
import modern_units as mu  # noqa: E402

facets, camo, glow, weather = mb.facets, mb.camo, mb.glow, mb.weather
R = math.radians
UP = math.cos(R(30.0))
PPU = 32.0
SIZE = (2048, 2432)  # painting px; the world origin (town centre) is the picture's centre
SAMPLES = int(os.environ.get("SAMPLES", "48"))
SCALE = float(os.environ.get("SCALE", "0.5"))

# name: (x, y, yaw degrees, label key, height of the label anchor in metres)
LAYOUT = {
    "hq": (0, 47, 0, "Main building", 9.0),
    "watchtower": (19, 62, 0, "Radar tower", 10.0),
    "academy": (-15, 26, 0, "Science building", 5.5),
    "hero_hall": (15, 26, 0, "Heroes' hall", 6.5),
    "barracks": (-15, 5, 0, "Soldiers' barracks", 3.5),
    "infirmary": (15, 5, 0, "Hospital", 3.5),
    "armory": (-15, -16, 0, "Supply store", 3.8),
    "treasury": (15, -16, 0, "Market", 3.2),
    "farm": (-15, -37, 0, "Farm", 4.5),
    "oil_depot": (15, -37, 0, "Oil well", 5.0),
    "well": (15, -55, 0, "Water well", 5.5),
}
LOTS = {"lot1": (-15, 57, "Empty lot"), "lot2": (-15, -55, "Empty lot")}
WALL_X, WALL_Y0, WALL_Y1 = 27.0, -67.0, 69.0


class Group:
    """Everything built inside is moved to (x, y) with a turn of `yaw`, and scaled from metres to painting px."""

    def __init__(self, x=0.0, y=0.0, yaw=0.0, z=0.0, s=1.0):
        self.m = Matrix.Translation(Vector((x * PPU, y * PPU, z * PPU))) @ Matrix.Rotation(R(yaw), 4, "Z") @ Matrix.Scale(PPU * s, 4)

    def __enter__(self):
        self.before = {o.name for o in bpy.data.objects}
        return self

    def __exit__(self, *a):
        for o in bpy.data.objects:
            if o.name not in self.before and o.type not in ("CAMERA", "LIGHT") and o.parent is None:
                o.matrix_basis = self.m @ o.matrix_basis


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.render.film_transparent = False
    sc.render.image_settings.file_format = "PNG"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "Medium High Contrast"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.65, 0.8, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    sc.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.clip_end = 100000
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.rotation_euler = (R(60), 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = int(SIZE[0] * SCALE), int(SIZE[1] * SCALE)
    cam.data.ortho_scale = SIZE[0] if SIZE[0] >= SIZE[1] else SIZE[1]
    cam.location = Vector((0, -UP, 0.5)) * 8000
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 4.2
    sun.angle = R(4)
    sun.color = (1.0, 0.95, 0.85)
    so = bpy.data.objects.new("sun", sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (R(52), R(8), R(-30))
    return sc


def box(name, x, y, z, w, d, h, material, bevel=0.05, rot=0.0):
    return facets(name, (x, y, z + h / 2), (w, d, h), material, rot=(0, 0, R(rot)), bevel=bevel)


# ------------------------------------------------------------------ the town

def ground():
    """Flat dry plain: a big ground, then a paved compound floor inside the wall and the roads on it."""
    plane = im.mesh_from("ground", lambda bm: __import__("bmesh").ops.create_cube(bm, size=1))
    plane.scale = (9000, 9000, 4)
    plane.location = (0, 0, -2.0)
    im.put(plane, mc.ground_material(), smooth=False)
    dirt = im.mat("compound", (0.5, 0.43, 0.3), 0.95, noise=(14, (0.42, 0.36, 0.25)))
    asphalt = im.mat("asphalt", (0.17, 0.18, 0.19), 0.9, noise=(10, (0.12, 0.13, 0.14)))
    kerb = im.mat("kerb", (0.5, 0.48, 0.44), 0.8)
    line = im.mat("line", (0.8, 0.78, 0.6), 0.7)
    with Group():
        cy = (WALL_Y0 + WALL_Y1) / 2
        box("floor", 0, cy, 0, WALL_X * 2, WALL_Y1 - WALL_Y0, 0.1, dirt, 0.0)
        # The spine road from the gate to the plaza, the cross streets between building rows, the ring road along the wall.
        box("spine", 0, (WALL_Y0 + 40) / 2, 0.13, 6.0, 40 - WALL_Y0, 0.06, asphalt, 0.0)
        for y in (15, -6, -26, -46):
            box("cross", 0, y, 0.1, WALL_X * 2 - 6, 5.0, 0.06, asphalt, 0.0)
        for x in (-WALL_X + 2.5, WALL_X - 2.5):
            box("ring", x, cy, 0.1, 4.0, WALL_Y1 - WALL_Y0 - 6, 0.06, asphalt, 0.0)
        box("ringb", 0, WALL_Y1 - 3.5, 0.1, WALL_X * 2 - 6, 4.0, 0.06, asphalt, 0.0)
        box("plaza", 0, 46, 0.1, 26, 22, 0.08, im.mat("plaza", (0.36, 0.35, 0.33), 0.85), 0.0)
        box("plaza_in", 0, 46, 0.18, 22, 18, 0.04, im.mat("plaza2", (0.44, 0.42, 0.38), 0.85), 0.0)
        for y in range(-64, 34, 6):
            box("dash", 0, y, 0.2, 0.25, 2.6, 0.03, line, 0.0)
        for y in (15, -6, -26, -46):
            for x in range(-24, 25, 6):
                if abs(x) > 5:
                    box("dash", x, y, 0.17, 2.6, 0.25, 0.03, line, 0.0)
        # Kerbs along the spine, and the gate apron outside the wall.
        for sx in (-3.2, 3.2):
            box("kerb", sx, (WALL_Y0 + 40) / 2, 0.13, 0.4, 40 - WALL_Y0, 0.1, kerb, 0.01)
        box("apron", 0, WALL_Y0 - 14, 0, 7.0, 30, 0.1, asphalt, 0.0)


def walls():
    concrete = weather(im.mat("wallc", (0.55, 0.52, 0.46), 0.8, noise=(20, (0.47, 0.44, 0.38))), 0.7, 5.0)
    cap = im.mat("wallcap", (0.34, 0.34, 0.33), 0.7)
    roof = im.mat("tower_roof", (0.25, 0.26, 0.28), 0.8)
    glass = glow("tglass", mb.GLASS, 0.25)
    olive = weather(im.mat("tolive", mb.OLIVE, 0.6), 0.7, 8.0)
    with Group():
        H, T = 2.6, 1.0
        gate_half = 4.2
        # Front wall with a gate gap; side walls; back wall.
        for x0, x1 in ((-WALL_X, -gate_half), (gate_half, WALL_X)):
            box("wf", (x0 + x1) / 2, WALL_Y0, 0, x1 - x0, T, H, concrete, 0.03)
            box("wfc", (x0 + x1) / 2, WALL_Y0, H, x1 - x0 + 0.2, T + 0.3, 0.25, cap, 0.02)
        box("wb", 0, WALL_Y1, 0, WALL_X * 2, T, H, concrete, 0.03)
        box("wbc", 0, WALL_Y1, H, WALL_X * 2 + 0.2, T + 0.3, 0.25, cap, 0.02)
        for sx in (-WALL_X, WALL_X):
            box("ws", sx, (WALL_Y0 + WALL_Y1) / 2, 0, T, WALL_Y1 - WALL_Y0, H, concrete, 0.03)
            box("wsc", sx, (WALL_Y0 + WALL_Y1) / 2, H, T + 0.3, WALL_Y1 - WALL_Y0 + 0.2, 0.25, cap, 0.02)
        # Buttresses every 10 m on the side and back walls.
        for y in range(int(WALL_Y0) + 10, int(WALL_Y1), 10):
            for sx in (-WALL_X, WALL_X):
                box("bt", sx + (-0.6 if sx > 0 else 0.6), y, 0, 0.8, 1.0, H - 0.2, concrete, 0.03)
        for x in range(-20, 21, 10):
            box("bt", x, WALL_Y1 - 0.6, 0, 1.0, 0.8, H - 0.2, concrete, 0.03)
        # Corner towers and gate towers.
        for tx, ty in ((-WALL_X, WALL_Y0), (WALL_X, WALL_Y0), (-WALL_X, WALL_Y1), (WALL_X, WALL_Y1)):
            tower(tx, ty, concrete, cap, roof, glass, olive)
        for tx in (-gate_half - 1.8, gate_half + 1.8):
            tower(tx, WALL_Y0, concrete, cap, roof, glass, olive, size=3.4, height=6.0)
        # Gate: a lintel bridge between the gate towers with a boom barrier at the road.
        box("lintel", 0, WALL_Y0, 4.6, gate_half * 2, 1.4, 0.9, concrete, 0.04)
        box("lintel_t", 0, WALL_Y0, 5.5, gate_half * 2 + 0.2, 1.6, 0.2, cap, 0.02)
        steel = im.mat("gatesteel", (0.2, 0.21, 0.22), 0.4, metal=0.7)
        red = im.mat("boomred", (0.75, 0.15, 0.1), 0.5)
        box("boom_post", -gate_half + 0.8, WALL_Y0 - 2.5, 0, 0.5, 0.5, 1.1, steel, 0.03)
        box("boom", 0.4, WALL_Y0 - 2.5, 1.0, 7.4, 0.18, 0.18, red, 0.0)
        # Sandbag nests and a guard hut at the gate.
        box("hut", gate_half + 5.2, WALL_Y0 - 3.0, 0, 3.0, 2.4, 2.4, olive, 0.06)
        box("hut_r", gate_half + 5.2, WALL_Y0 - 3.0, 2.4, 3.4, 2.8, 0.15, roof, 0.02)
        sand = im.mat("sand", (0.62, 0.52, 0.36), 0.95)
        for k in range(6):
            box("sb", -gate_half - 4.2 - 0.9 * (k % 3), WALL_Y0 - 3.4 + 0.5 * (k // 3), 0.35 * (k // 3), 0.9, 0.5, 0.4, sand, 0.1)
        # Floodlights along the wall.
        for y in range(int(WALL_Y0) + 20, int(WALL_Y1) - 5, 20):
            for sx, d in ((-WALL_X + 1.0, 1), (WALL_X - 1.0, -1)):
                im.cylinder("lamp", Vector((sx, y, 3.0)), 0.07, 6.0, steel, segs=8)
                box("lamphead", sx + 0.5 * d, y, 5.9, 1.0, 0.4, 0.2, steel, 0.02)


def tower(x, y, concrete, cap, roof, glass, olive, size=4.0, height=5.2):
    box("tw", x, y, 0, size, size, height, concrete, 0.06)
    box("tw_top", x, y, height, size + 0.8, size + 0.8, 0.3, cap, 0.03)
    box("tw_cab", x, y, height + 0.3, size - 0.6, size - 0.6, 1.5, olive, 0.05)
    box("tw_win", x, y - (size - 0.6) / 2 - 0.02, height + 0.8, size - 1.4, 0.05, 0.6, glass, 0.0)
    box("tw_roof", x, y, height + 1.8, size + 0.6, size + 0.6, 0.18, roof, 0.03)


def empty_lot(x, y):
    with Group(x, y, s=1.35):
        pad = im.mat("lotpad", (0.36, 0.34, 0.3), 0.95, noise=(18, (0.3, 0.28, 0.24)))
        stripe = im.mat("lotstripe", (0.85, 0.65, 0.12), 0.6)
        box("pad", 0, 0, 0.1, 9.0, 7.0, 0.06, pad, 0.0)
        for sx in (-4.5, 4.5):
            for sy in (-3.5, 3.5):
                box("cor", sx, sy, 0.1, 0.9, 0.9, 0.35, stripe, 0.03)
        for k in range(8):
            box("edge", -3.5 + k, -3.5, 0.16, 0.5, 0.2, 0.03, stripe, 0.0)
        box("sign", 0, -3.9, 0, 0.12, 0.12, 1.4, im.mat("poles", (0.2, 0.2, 0.22), 0.4, metal=0.7), 0.0)
        box("board", 0, -3.95, 1.3, 1.6, 0.08, 0.7, stripe, 0.0)


def pine(x, y, s=1.0):
    trunk = im.mat("trunk", (0.25, 0.16, 0.09), 0.9)
    needles = im.mat("needles", (0.1, 0.25, 0.1), 0.9, noise=(30, (0.07, 0.18, 0.06)))
    with Group(x, y):
        im.cylinder("trunk", Vector((0, 0, 0.8 * s)), 0.18 * s, 1.6 * s, trunk, segs=8)
        for k, (r, z) in enumerate(((1.6, 1.8), (1.25, 3.0), (0.85, 4.1))):
            im.cylinder("cone", Vector((0, 0, z * s)), r * s, 2.0 * s, needles, segs=12, cone_top=0.05)


def landscape():
    rnd = random.Random(7)
    spots = []
    for _ in range(110):
        x = rnd.uniform(-70, 70)
        y = rnd.uniform(-86, 86)
        if abs(x) < WALL_X + 6 and WALL_Y0 - 6 < y < WALL_Y1 + 6:
            continue
        if abs(x) < 7 and y < WALL_Y0:
            continue
        spots.append((x, y))
    for x, y in spots:
        pine(x, y, rnd.uniform(0.8, 1.5))
    # A few trees inside, along the ring road and by the housing-ish gaps.
    for x, y in ((-24, 36), (24, 36), (-24, -4), (24, -4), (-24, -27), (24, -27), (-24, 64), (24, 40), (-8, 62), (8, 63), (-24, 14), (24, 14), (-7, 14), (7, -6), (-24, -46), (24, -46), (-7, -26)):
        pine(x, y, 0.9)
    rocks = im.mat("rock", (0.45, 0.4, 0.33), 0.95, noise=(14, (0.38, 0.33, 0.27)))
    for _ in range(40):
        x, y = rnd.uniform(-70, 70), rnd.uniform(-86, 86)
        if abs(x) < WALL_X + 4 and WALL_Y0 - 4 < y < WALL_Y1 + 4:
            continue
        with Group(x, y, rnd.uniform(0, 90)):
            box("rock", 0, 0, 0, rnd.uniform(0.8, 2.2), rnd.uniform(0.8, 1.8), rnd.uniform(0.5, 1.1), rocks, 0.25)


def vehicles_and_troops():
    kit, vest = (0.22, 0.27, 0.12), (0.17, 0.2, 0.08)
    with Group(-8, -6, 0, s=1.15):
        mb.tank()
    with Group(-21, -6, 180, s=1.15):
        mb.tank()
    with Group(8, -26, 0, s=1.15):
        mb.truck()
    with Group(0.0, -53, 90, s=1.15):
        mu.truck_external()
    with Group(1.2, 3, 90, s=1.15):
        mu.truck_internal()
    with Group(-8, -46, 180, s=1.15):
        mu.truck_internal()
    with Group(22, -26, 180, s=1.15):
        mb.truck()
    with Group(8.5, 15, 0, s=1.15):
        mb.tank()
    for r in range(2):
        for c in range(7):
            with Group(-21 + c * 1.5, -0.8 + r * -1.4, 0, s=1.15):
                mu.soldier(kit, vest, at=(0, 0, 0), yaw=0)
    for gx in (-5.5, 5.5):
        with Group(gx, -64.5, 0, s=1.15):
            mu.soldier(kit, vest, at=(0, 0, 0), yaw=0)
    for gx, gy in ((-8, 37), (8, 37), (-6, 55), (6, 55), (-9, 15.8), (11, 16.5), (3, -6.8)):
        with Group(gx, gy, 0, s=1.15):
            mu.soldier(kit, vest, headgear="cap", at=(0, 0, 0), yaw=0)
    with Group(-4.5, 28, 90, s=1.15):
        mu.sniper()


def add_fences_and_props():
    steel = im.mat("fence", (0.3, 0.31, 0.33), 0.5, metal=0.6)
    with Group():
        # Low fence around the training yard.
        for x in (-23, -7):
            box("fp", x, -1.2, 0, 0.1, 4.6, 1.0, steel, 0.0)
        box("fr", -15, -3.4, 0.9, 16, 0.08, 0.08, steel, 0.0)
        # Crates by the supply store, barrels by the oil yard.
        crate = im.mat("crate", (0.34, 0.28, 0.16), 0.9)
        for k, (x, y) in enumerate(((-8.5, -19), (-7.4, -19.6), (-8.2, -20.2), (-7.0, -18.8))):
            box("crate", x, y, 0.4 * (k == 2), 0.9, 0.9, 0.9, crate, 0.05)


def build():
    ground()
    walls()
    landscape()
    for name, (x, y, yaw, _, _) in LAYOUT.items():
        with Group(x, y, yaw, s=1.35 if name != "hq" else 1.3):
            mc.MODELS[name]()
    for lx, ly, _ in LOTS.values():
        empty_lot(lx, ly)
    vehicles_and_troops()
    add_fences_and_props()


def screen(x, y, z=0.0):
    """Painting px (origin top-left) of world metres (x, y, z)."""
    return (SIZE[0] / 2 + x * PPU, SIZE[1] / 2 - y * PPU * 0.5 - z * PPU * UP)


def labels(png, out):
    from PIL import Image, ImageDraw, ImageFont

    img = Image.open(png).convert("RGBA")
    k = img.width / SIZE[0]
    d = ImageDraw.Draw(img)
    font_path = os.path.join(os.getcwd(), "fonts")
    fonts = [f for f in os.listdir(font_path) if f.lower().endswith((".ttf", ".otf"))] if os.path.isdir(font_path) else []
    try:
        font = ImageFont.truetype(os.path.join(font_path, sorted(fonts)[0]), int(40 * k))
    except Exception:  # noqa: BLE001
        font = ImageFont.load_default()
    items = [(x, y, h, t, "b") for (x, y, _, t, h) in LAYOUT.values()] + [(x, y, 2.0, t, "l") for x, y, t in LOTS.values()]
    items += [(0, -67, 7.5, "Main gate", "g")]
    for x, y, h, text, kind in items:
        sx, sy = screen(x, y, h)
        sx, sy = sx * k, sy * k
        tw = d.textlength(text, font=font)
        pad = 12 * k
        box_ = (sx - tw / 2 - pad, sy - 28 * k, sx + tw / 2 + pad, sy + 22 * k)
        d.rounded_rectangle(box_, radius=10 * k, fill=(14, 22, 40, 215), outline=(214, 170, 70, 255) if kind != "l" else (150, 150, 150, 255), width=max(1, int(3 * k)))
        d.text((sx - tw / 2, sy - 22 * k), text, font=font, fill=(235, 235, 235, 255) if kind != "l" else (170, 170, 170, 255))
    img.convert("RGB").save(out)


def main():
    out = sys.argv[1]
    scene()
    build()
    raw = out.replace(".png", "-raw.png")
    bpy.context.scene.render.filepath = raw
    bpy.ops.render.render(write_still=True)
    labels(raw, out)
    json.dump({n: list(v[:3]) for n, v in LAYOUT.items()}, open(out.replace(".png", "-layout.json"), "w"))
    print("done", out)


if __name__ == "__main__":
    main()
