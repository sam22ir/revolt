"""MOCKUP 2 of the modern walled-town base: the same fixed diagonal camera as the camp (30 degrees up, 45 round), a wide walled
compound on flat desert with pines and rocks around it. Our own layout and models; the picture the player gave only set the mood.
  SAMPLES=48 SCALE=0.5 python3 tools/blender/modern_town_iso.py <out.png>
"""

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
import modern_town as mt  # noqa: E402
import modern_units as mu  # noqa: E402

R = math.radians
S45 = math.sqrt(0.5)
UP = math.cos(R(30.0))
PPU = 22.0
SIZE = (2600, 1480)
SAMPLES = int(os.environ.get("SAMPLES", "48"))
SCALE = float(os.environ.get("SCALE", "0.5"))
mt.PPU = PPU
box, Group, weather, glow, facets = mt.box, mt.Group, mb.weather, mb.glow, mb.facets

WX, WY0, WY1 = 44.0, -32.0, 32.0  # the wall: x from -WX to WX, y from WY0 to WY1
GATE_X = 24.0
OX, OY = 0.0, 0.0  # world point shown at the picture's centre

# name: (x, y, yaw, label, label height m, scale)
LAYOUT = {
    "hq": (0, 3, 0, "Main building", 10.0, 1.35),
    "watchtower": (-39, 26, 0, "Radar tower", 11.0, 1.1),
    "hero_hall": (-14, 20, 0, "Heroes' hall", 7.5, 1.3),
    "academy": (13, -10, 0, "Science building", 6.5, 1.35),
    "barracks": (22, 20, 90, "Soldiers' barracks", 4.5, 1.3),
    "infirmary": (34, -10, 90, "Hospital", 4.5, 1.3),
    "armory": (-13, -11, 0, "Supply store", 4.5, 1.3),
    "treasury": (-28, 0, 0, "Market", 4.0, 1.3),
    "farm": (-32, -24, 0, "Farm", 5.0, 1.15),
    "oil_depot": (-12, -25, 0, "Oil well", 6.0, 1.15),
    "well": (6, -25, 0, "Water well", 6.0, 1.15),
}
LOTS = {"airfield": (-30, 17, "Empty lot", 1.7), "lot2": (-37, -10, "Empty lot", 1.0), "lot3": (38, 22, "Empty lot", 1.0)}


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.render.image_settings.file_format = "PNG"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "Medium High Contrast"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.68, 0.8, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    sc.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.clip_end = 100000
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.rotation_euler = (R(60), 0, R(45))
    sc.render.resolution_x, sc.render.resolution_y = int(SIZE[0] * SCALE), int(SIZE[1] * SCALE)
    cam.data.ortho_scale = max(SIZE)
    cam.location = Vector((OX * PPU, OY * PPU, 0)) + Vector((S45 * UP, -S45 * UP, 0.5)) * 8000
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 4.6
    sun.angle = R(4)
    sun.color = (1.0, 0.94, 0.82)
    so = bpy.data.objects.new("sun", sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (R(48), R(8), R(-35))


def ground():
    plane = im.mesh_from("ground", lambda bm: __import__("bmesh").ops.create_cube(bm, size=1))
    plane.scale = (9000, 9000, 4)
    plane.location = (0, 0, -2.0)
    m = bpy.data.materials.new("desert")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.95
    coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 0.006
    noise.inputs["Detail"].default_value = 6
    nt.links.new(coord.outputs["Object"], noise.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.42
    ramp.color_ramp.elements[0].color = (0.55, 0.38, 0.2, 1)
    ramp.color_ramp.elements[1].position = 0.6
    ramp.color_ramp.elements[1].color = (0.72, 0.55, 0.32, 1)
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    im.put(plane, m, smooth=False)
    dirt = im.mat("compound", (0.58, 0.45, 0.28), 0.95, noise=(12, (0.5, 0.38, 0.22)))
    asphalt = im.mat("asphalt", (0.17, 0.18, 0.19), 0.9, noise=(10, (0.12, 0.13, 0.14)))
    line = im.mat("line", (0.8, 0.78, 0.6), 0.7)
    grass = im.mat("grassp", (0.3, 0.38, 0.14), 1.0, noise=(20, (0.22, 0.3, 0.1)))
    with Group():
        box("floor", 0, 0, 0, WX * 2, WY1 - WY0, 0.1, dirt, 0.0)
        # Grid of streets: along X at these y, along Y at these x, a ring just inside the wall and the road out of the gate.
        for y in (-17, 12):
            box("sx", 0, y, 0.1, WX * 2 - 6, 4.2, 0.06, asphalt, 0.0)
        for x in (-20, 5, 28):
            box("sy", x, 0, 0.13, 4.2, WY1 - WY0 - 6, 0.06, asphalt, 0.0)
        box("ringN", 0, WY1 - 2.5, 0.1, WX * 2 - 4, 3.4, 0.06, asphalt, 0.0)
        box("ringS", 0, WY0 + 2.5, 0.1, WX * 2 - 4, 3.4, 0.06, asphalt, 0.0)
        for x in (-WX + 2.5, WX - 2.5):
            box("ringE", x, 0, 0.1, 3.4, WY1 - WY0 - 4, 0.06, asphalt, 0.0)
        box("exit", GATE_X, WY0 - 20, 0, 6.0, 44, 0.1, asphalt, 0.0)
        for x in range(-40, 41, 5):
            for y in (-17, 12):
                box("d", x, y, 0.17, 2.0, 0.22, 0.03, line, 0.0)
        for y in range(-26, 27, 5):
            for x in (-20, 5, 28):
                box("d", x, y, 0.2, 0.22, 2.0, 0.03, line, 0.0)
        for y in range(int(WY0) - 20, int(WY0) + 3, 5):
            box("d", GATE_X, y, 0.15, 0.22, 2.0, 0.03, line, 0.0)
        # The plaza in front of the HQ and grass islands between blocks.
        box("plaza", 0, 3, 0.1, 22, 18, 0.08, im.mat("plaza", (0.38, 0.37, 0.34), 0.85), 0.0)
        for gx, gy, w, d in ((-7, 25, 8, 4), (9, 26, 8, 4), (20, -1, 5, 6), (-2, -9, 4, 4), (-24, -9, 4, 4)):
            box("gr", gx, gy, 0.1, w, d, 0.05, grass, 0.0)
        # The parade ground (right) and the training yard marks.
        box("parade", 36, 4, 0.1, 10, 16, 0.07, im.mat("parade", (0.45, 0.4, 0.3), 0.95), 0.0)


def walls():
    concrete = weather(im.mat("wallc", (0.55, 0.52, 0.46), 0.8, noise=(20, (0.47, 0.44, 0.38))), 0.7, 5.0)
    cap = im.mat("wallcap", (0.34, 0.34, 0.33), 0.7)
    roof = im.mat("tower_roof", (0.25, 0.26, 0.28), 0.8)
    glass = glow("tglass", mb.GLASS, 0.25)
    olive = weather(im.mat("tolive", mb.OLIVE, 0.6), 0.7, 8.0)
    steel = im.mat("gatesteel", (0.2, 0.21, 0.22), 0.4, metal=0.7)
    red = im.mat("boomred", (0.75, 0.15, 0.1), 0.5)
    H, T, gh = 2.6, 1.0, 4.4
    with Group():
        for x0, x1 in ((-WX, GATE_X - gh), (GATE_X + gh, WX)):
            box("wf", (x0 + x1) / 2, WY0, 0, x1 - x0, T, H, concrete, 0.03)
            box("wfc", (x0 + x1) / 2, WY0, H, x1 - x0 + 0.2, T + 0.3, 0.25, cap, 0.02)
        box("wb", 0, WY1, 0, WX * 2, T, H, concrete, 0.03)
        box("wbc", 0, WY1, H, WX * 2 + 0.2, T + 0.3, 0.25, cap, 0.02)
        for sx in (-WX, WX):
            box("ws", sx, 0, 0, T, WY1 - WY0, H, concrete, 0.03)
            box("wsc", sx, 0, H, T + 0.3, WY1 - WY0 + 0.2, 0.25, cap, 0.02)
        for x in range(-int(WX) + 8, int(WX), 10):
            box("btb", x, WY1 - 0.6, 0, 1.0, 0.8, H - 0.2, concrete, 0.03)
            if abs(x - GATE_X) > 7:
                box("btf", x, WY0 + 0.6, 0, 1.0, 0.8, H - 0.2, concrete, 0.03)
        for y in range(int(WY0) + 8, int(WY1), 10):
            for sx, d in ((-WX, 1), (WX, -1)):
                box("bts", sx + 0.6 * d, y, 0, 0.8, 1.0, H - 0.2, concrete, 0.03)
        for tx, ty in ((-WX, WY0), (WX, WY0), (-WX, WY1), (WX, WY1), (-WX, 0), (WX, 0), (0, WY1), (-22, WY0), (-WX + 0, 16)):
            mt.tower(tx, ty, concrete, cap, roof, glass, olive)
        for tx in (GATE_X - gh - 1.8, GATE_X + gh + 1.8):
            mt.tower(tx, WY0, concrete, cap, roof, glass, olive, size=3.4, height=6.0)
        box("lintel", GATE_X, WY0, 4.6, gh * 2, 1.4, 0.9, concrete, 0.04)
        box("lintel_t", GATE_X, WY0, 5.5, gh * 2 + 0.2, 1.6, 0.2, cap, 0.02)
        box("post", GATE_X - gh + 0.8, WY0 - 3, 0, 0.5, 0.5, 1.1, steel, 0.03)
        box("boom", GATE_X + 0.4, WY0 - 3, 1.0, 7.4, 0.18, 0.18, red, 0.0)
        sand = im.mat("sand", (0.62, 0.52, 0.36), 0.95)
        for k in range(6):
            box("sb", GATE_X - gh - 4 - 0.9 * (k % 3), WY0 - 3.4 + 0.5 * (k // 3), 0.35 * (k // 3), 0.9, 0.5, 0.4, sand, 0.1)
        box("hut", GATE_X + gh + 5, WY0 - 3, 0, 3.0, 2.4, 2.4, olive, 0.06)
        box("hut_r", GATE_X + gh + 5, WY0 - 3, 2.4, 3.4, 2.8, 0.15, roof, 0.02)
        for y in (-18, 0, 18):
            for sx, d in ((-WX + 1.0, 1), (WX - 1.0, -1)):
                im.cylinder("lamp", Vector((sx, y, 3.0)), 0.07, 6.0, steel, segs=8)
                box("lamph", sx + 0.5 * d, y, 5.9, 1.0, 0.4, 0.2, steel, 0.02)


def surroundings():
    rnd = random.Random(11)
    rocks = im.mat("rock", (0.5, 0.36, 0.24), 0.95, noise=(12, (0.42, 0.3, 0.2)))
    rocks2 = im.mat("rock2", (0.6, 0.45, 0.3), 0.95, noise=(12, (0.5, 0.38, 0.25)))
    for _ in range(150):
        x, y = rnd.uniform(-95, 95), rnd.uniform(-70, 75)
        if abs(x) < WX + 5 and WY0 - 5 < y < WY1 + 5:
            continue
        if abs(x - GATE_X) < 6 and y < WY0:
            continue
        mt.pine(x, y, rnd.uniform(0.8, 1.5))
    # Low mesas and boulders behind (top corners) and at the sides.
    for _ in range(70):
        x, y = rnd.uniform(-100, 100), rnd.uniform(-75, 85)
        if abs(x) < WX + 6 and WY0 - 6 < y < WY1 + 6:
            continue
        if abs(x - GATE_X) < 7 and y < WY0:
            continue
        big = (y > 40 or x < -60 or x > 60) and rnd.random() < 0.7
        s = rnd.uniform(3, 6) if big else rnd.uniform(1, 2.4)
        with Group(x, y, rnd.uniform(0, 90)):
            box("rock", 0, 0, 0, s * 1.4, s, s * (0.8 if big else 0.5), rocks if rnd.random() < 0.5 else rocks2, 0.3 if not big else 0.8)
    for x, y in ((-40, 12), (40, 14), (-5, 29), (6, 29), (-30, -29.5), (-4, 12.6), (26, 12.6), (-20, -12.6)):
        mt.pine(x, y, 0.8)


def troops_and_vehicles():
    kit, vest = (0.22, 0.27, 0.12), (0.17, 0.2, 0.08)
    # Parade ground: rows of infantry facing the barracks.
    for r in range(5):
        for c in range(8):
            with Group(32.5 + c * 1.1, -1.5 + r * -1.4 + 7 + c * 0, 90, s=1.2):
                mu.soldier(kit, vest, at=(0, 0, 0), yaw=0)
    # Two tanks and trucks along the south wall, near the gate.
    with Group(14, -26, 0, s=1.2):
        mb.tank()
    with Group(20, -28.5, 0, s=1.2):
        mb.tank()
    with Group(GATE_X, -45, 90, s=1.15):
        mu.truck_external()
    with Group(GATE_X, -12, 90, s=1.15):
        mu.truck_internal()
    with Group(-4, -17, 0, s=1.15):
        mb.truck()
    with Group(-1, 12, 0, s=1.15):
        mu.truck_internal()
    with Group(31, 12, 0, s=1.1):
        mb.truck()
    for gx, gy in ((GATE_X - 6, WY0 - 4), (GATE_X + 6.5, WY0 - 4), (-6, 9), (6, 9), (-8, 12.2), (9, -17.4), (-22, 10), (-20, -14)):
        with Group(gx, gy, 0, s=1.4):
            mu.soldier(kit, vest, headgear="cap", at=(0, 0, 0), yaw=0)
    with Group(-24.5, 26, 0, s=1.2):
        mu.sniper()
    # Crates by the supply store and barrels.
    crate = im.mat("crate", (0.34, 0.28, 0.16), 0.9)
    with Group():
        for k, (x, y) in enumerate(((-7.5, -13), (-6.4, -13.6), (-7.2, -14.4), (-6.0, -12.8), (-20, 9), (-21.2, 9.5))):
            box("crate", x, y, 0.5 * (k == 2), 1.0, 1.0, 1.0, crate, 0.05)


def build():
    ground()
    walls()
    surroundings()
    for name, (x, y, yaw, _, _, s) in LAYOUT.items():
        with Group(x, y, yaw, s=s):
            mc.MODELS[name]()
    for lx, ly, _, s in LOTS.values():
        with Group(lx, ly, 0, s=1.0):
            pass
        mt.empty_lot(lx, ly) if s == 1.0 else big_lot(lx, ly, s)
    troops_and_vehicles()


def big_lot(x, y, s):
    """The airfield slot: a long locked apron with a runway stripe."""
    pad = im.mat("lotpad", (0.3, 0.3, 0.31), 0.95, noise=(18, (0.25, 0.25, 0.26)))
    stripe = im.mat("lotstripe", (0.85, 0.65, 0.12), 0.6)
    white = im.mat("rwy", (0.8, 0.8, 0.75), 0.7)
    with Group(x, y):
        box("pad", 0, 0, 0.1, 16, 30, 0.06, pad, 0.0)
        for k in range(8):
            box("dash", 0, -12 + k * 3.4, 0.16, 0.5, 1.6, 0.03, white, 0.0)
        for sx in (-8, 8):
            for sy in (-15, 15):
                box("cor", sx, sy, 0.1, 1.1, 1.1, 0.4, stripe, 0.03)
        for k in range(10):
            box("edge", -8, -13.5 + k * 3, 0.16, 0.3, 1.2, 0.03, stripe, 0.0)


def label_pos(x, y, z=0.0):
    return (SIZE[0] / 2 + S45 * ((x - OX) + (y - OY)) * PPU, SIZE[1] / 2 - S45 * 0.5 * ((y - OY) - (x - OX)) * PPU - z * UP * PPU)


def labels(png, out):
    from PIL import Image, ImageDraw, ImageFont

    img = Image.open(png).convert("RGBA")
    k = img.width / SIZE[0]
    d = ImageDraw.Draw(img)
    fdir = os.path.join(os.getcwd(), "fonts")
    fonts = sorted(f for f in os.listdir(fdir) if f.lower().endswith((".ttf", ".otf")))
    font = ImageFont.truetype(os.path.join(fdir, fonts[0]), int(34 * k))
    items = [(x, y, h, t, "b") for (x, y, _, t, h, _) in LAYOUT.values()] + [(x, y, 2.5, t, "l") for x, y, t, _ in LOTS.values()]
    items.append((GATE_X, WY0, 8.0, "Main gate", "g"))
    for x, y, h, text, kind in items:
        sx, sy = label_pos(x, y, h)
        sx, sy = sx * k, sy * k
        tw = d.textlength(text, font=font)
        p = 11 * k
        d.rounded_rectangle((sx - tw / 2 - p, sy - 24 * k, sx + tw / 2 + p, sy + 18 * k), radius=9 * k, fill=(14, 22, 40, 215),
                            outline=(214, 170, 70, 255) if kind != "l" else (150, 150, 150, 255), width=max(1, int(3 * k)))
        d.text((sx - tw / 2, sy - 19 * k), text, font=font, fill=(235, 235, 235, 255) if kind != "l" else (170, 170, 170, 255))
    img.convert("RGB").save(out)


def main():
    out = sys.argv[1]
    scene()
    build()
    raw = out.replace(".png", "-raw.png")
    bpy.context.scene.render.filepath = raw
    bpy.ops.render.render(write_still=True)
    labels(raw, out)
    print("done", out)


if __name__ == "__main__":
    main()
