"""The modern era's base picture (era plan, phase 6): the same fixed camera as the camp (30 degrees up, 45 round, 1 unit = 1 painting
px, the world's origin at the painting's centre), a paved compound with the eleven buildings, rendered the way the style board was.
Run from apps/godot with the bpy module (pip install bpy):

  python3 tools/blender/modern_camp.py ground                      art/camp_modern/ground/<col>_<row>.webp
  python3 tools/blender/modern_camp.py buildings [id ...]          art/camp_modern/buildings/, cards/, data/camp-art-modern.json
  python3 tools/blender/modern_camp.py preview <out.png> <ids ...> a quick look at some buildings on the ground

Each building has one look (it does not grow with its level): a body, the shade it throws, its tap outline and the corners of its foot.
No flags, emblems or real-army markings. Models are in metres; PIXEL_PER_UNIT scales them to painting px.
"""

import json
import math
import os
import sys

import bpy  # noqa: I001
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icons_modern as im  # noqa: E402
import modern_board as mb  # noqa: E402
import modern_units as mu  # noqa: E402

facets, camo, glow, weather = mb.facets, mb.camo, mb.glow, mb.weather
R = math.radians
S45 = math.sqrt(0.5)
UP = math.cos(R(30.0))
CENTRE = (768.0, 1376.0)
SIZE = (1536, 2752)
PIXEL_PER_UNIT = 32.0
SAMPLES = int(os.environ.get("SAMPLES", "64"))
ART = os.path.join(os.getcwd(), "art", "camp_modern")
DATA = os.path.join(os.getcwd(), "data", "camp-art-modern.json")
COLS, ROWS = 3, 4

# Where each building's foot centre stands, in painting px, and how big its footprint is in metres (x along +X, y along +Y).
PLACES = {
    "hq": ((768, 520), (10.4, 8.4)),
    "watchtower": ((1240, 760), (5.0, 5.0)),
    "barracks": ((330, 930), (9.0, 6.0)),
    "armory": ((1160, 1120), (8.0, 6.0)),
    "academy": ((760, 1300), (6.5, 6.5)),
    "hero_hall": ((330, 1560), (8.5, 7.0)),
    "treasury": ((1180, 1650), (8.0, 6.0)),
    "farm": ((780, 1900), (10.0, 8.0)),
    "infirmary": ((320, 2130), (8.0, 6.0)),
    "well": ((1200, 2180), (7.0, 6.0)),
    "oil_depot": ((760, 2470), (9.0, 7.0)),
}


def ground_xy(px, py, z=0.0):
    """The ground-plane point (world units) that shows at painting px (px, py) for height z."""
    sx, sy = px - CENTRE[0], CENTRE[1] - py - z * UP
    return ((sx - 2 * sy) / (2 * S45), (sx + 2 * sy) / (2 * S45))


def screen_xy(x, y, z=0.0):
    return (CENTRE[0] + S45 * (x + y), CENTRE[1] - S45 * 0.5 * (y - x) - z * UP)


def scene(rect, scale=1.0):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "Medium High Contrast"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.52, 0.62, 0.78, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    sc.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.clip_end = 100000
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.rotation_euler = (R(60), 0, R(45))
    frame(sc, rect, scale)
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 4.2
    sun.angle = R(4)
    sun.color = (1.0, 0.95, 0.85)
    so = bpy.data.objects.new("sun", sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (R(48), R(8), R(-35))
    return sc


def frame(sc, rect, scale=1.0):
    """Points the camera at `rect` (painting px)."""
    x, y, w, h = rect
    sc.render.resolution_x, sc.render.resolution_y = int(w * scale), int(h * scale)
    sc.camera.data.ortho_scale = max(w, h)
    right, up = Vector((S45, S45, 0)), Vector((-S45 * 0.5, S45 * 0.5, UP))
    back = Vector((S45 * UP, -S45 * UP, 0.5))
    sc.camera.location = right * (x + w / 2 - CENTRE[0]) + up * (CENTRE[1] - (y + h / 2)) + back * 8000


# ------------------------------------------------------------------ the buildings (metres, centred on the foot)

def slab(w, d, colour=(0.4, 0.4, 0.38)):
    facets("slab", (0, 0, 0.06), (w, d, 0.12), im.mat("slab", colour, 0.9), bevel=0.02)


def common():
    return {
        "wall": weather(im.mat("concrete", mb.CONCRETE, 0.8, noise=(22, (0.5, 0.48, 0.43))), 0.8, 4.0),
        "trim": im.mat("trim", (0.28, 0.3, 0.32), 0.5, metal=0.4),
        "olive": weather(im.mat("olive", mb.OLIVE, 0.6), 0.7, 8.0),
        "roof": im.mat("roof", (0.22, 0.23, 0.24), 0.85),
        "glass": glow("glass", mb.GLASS, 0.25),
        "steel": im.mat("steel", mb.STEEL, 0.35, metal=0.8),
        "sand": im.mat("sand", (0.62, 0.52, 0.36), 0.95),
        "crate": im.mat("crate", (0.34, 0.28, 0.16), 0.9),
    }


def windows(m, x0, y, z0, rows, cols, step, size=0.6, face="-y"):
    for r in range(rows):
        for c in range(cols):
            x = x0 + c * step
            z = z0 + r * 1.25
            if face == "-y":
                facets("w", (x, y, z), (size, 0.05, size), m["glass"], bevel=0.0)
            else:
                facets("w", (y, x, z), (0.05, size, size), m["glass"], bevel=0.0)


def barracks():
    m = common()
    slab(9.0, 6.0)
    for k, y in enumerate((-1.2, 1.4)):
        facets("block", (0, y, 1.2), (7.6, 2.2, 2.2), m["olive"], bevel=0.08)
        facets("roof", (0, y, 2.35), (7.9, 2.5, 0.16), m["roof"], bevel=0.03)
        windows(m, -3.0, y - 1.12, 1.0, 1, 6, 1.2, 0.5)
        facets("door", (-3.4 + k * 6.8, y - 1.13, 0.9), (0.7, 0.05, 1.4), m["steel"], bevel=0.01)
    facets("link", (0, 0.1, 1.0), (1.2, 1.2, 1.7), m["wall"], bevel=0.05)
    for x in (-3.5, 3.5):
        facets("sb", (x, -2.6, 0.3), (0.9, 0.4, 0.4), m["sand"], bevel=0.1)
    im.cylinder("pole", Vector((4.1, -2.6, 2.0)), 0.04, 4.0, m["steel"], segs=8)
    facets("ac", (2.5, 1.4, 2.6), (0.8, 0.6, 0.4), m["steel"], bevel=0.03)
    return (9.0, 6.0)


def armory():
    m = common()
    slab(8.0, 6.0)
    facets("hall", (0, 0, 1.7), (6.8, 4.6, 3.2), im.mat("tan", (0.55, 0.5, 0.36), 0.8, noise=(18, (0.45, 0.4, 0.28))), bevel=0.1)
    facets("rf", (0, 0, 3.4), (7.1, 4.9, 0.2), m["roof"], rot=(R(2), 0, 0), bevel=0.03)
    for k in range(4):
        facets("rib", (-2.7 + k * 1.8, -2.32, 1.7), (0.12, 0.06, 3.0), m["trim"], bevel=0.0)
    facets("shutter", (-1.2, -2.34, 1.2), (2.6, 0.06, 2.2), m["steel"], bevel=0.02)
    for k in range(6):
        facets("slat", (-2.3 + k * 0.38, -2.38, 1.2), (0.03, 0.03, 2.1), im.mat("dark", (0.02, 0.02, 0.02), 0.9), bevel=0.0)
    facets("ramp", (-1.2, -3.0, 0.2), (3.0, 1.2, 0.24), m["wall"], rot=(R(8), 0, 0), bevel=0.03)
    for k, (x, y) in enumerate(((2.2, -2.9), (2.9, -2.9), (2.5, -3.0), (3.2, -2.5))):
        facets("crate", (x, y, 0.35 + 0.4 * (k == 2)), (0.6, 0.6, 0.55), m["crate"], rot=(0, 0, R(k * 9)), bevel=0.04)
    im.cylinder("vent", Vector((1.5, 1.0, 3.9)), 0.3, 0.8, m["steel"], segs=16)
    facets("tag", (2.9, -2.34, 2.1), (0.9, 0.04, 0.5), im.mat("sign", (0.7, 0.55, 0.15), 0.6), bevel=0.0)
    return (8.0, 6.0)


def treasury():
    m = common()
    slab(8.0, 6.0)
    facets("shop", (-1.5, 0.8, 1.4), (4.6, 3.2, 2.6), m["wall"], bevel=0.08)
    facets("rf", (-1.5, 0.8, 2.78), (4.9, 3.5, 0.16), m["roof"], bevel=0.03)
    windows(m, -3.0, -0.82, 1.0, 1, 4, 1.4, 0.8)
    facets("door", (-1.5, -0.82, 0.9), (1.0, 0.05, 1.6), m["glass"], bevel=0.0)
    # Market stalls: striped awnings over tables, with crates and sacks.
    stripes = (im.mat("s1", (0.55, 0.12, 0.1), 0.9), im.mat("s2", (0.85, 0.8, 0.7), 0.9))
    for k in range(3):
        x = -2.6 + k * 2.6
        for j in range(6):
            facets("awn", (x - 1.0 + j * 0.4, -2.0, 2.2 - 0.0), (0.4, 1.8, 0.07), stripes[j % 2], rot=(R(-12), 0, 0), bevel=0.0)
        for px_ in (-1.0, 1.0):
            im.cylinder("post", Vector((x + px_, -2.8, 1.0)), 0.04, 2.0, m["steel"], segs=8)
        facets("table", (x, -2.1, 0.7), (1.9, 0.8, 0.12), im.mat("wood", (0.35, 0.24, 0.12), 0.8), bevel=0.02)
        for q in range(3):
            facets("goods", (x - 0.6 + q * 0.6, -2.1, 0.95), (0.3, 0.3, 0.3), m["crate"] if q % 2 else m["sand"], bevel=0.05)
    facets("sign", (-1.5, -0.86, 2.4), (2.4, 0.06, 0.4), im.mat("gold", (0.75, 0.55, 0.15), 0.4, metal=0.6), bevel=0.0)
    return (8.0, 6.0)


def farm():
    m = common()
    slab(10.0, 8.0, (0.36, 0.34, 0.28))
    # Rows of crops in raised beds, a silo and a long greenhouse.
    soil = im.mat("soil", (0.22, 0.14, 0.08), 1.0)
    leaf = im.mat("leaf", (0.25, 0.42, 0.12), 0.9, noise=(40, (0.15, 0.3, 0.08)))
    for k in range(5):
        facets("bed", (-3.2 + k * 1.2, 1.4, 0.22), (0.8, 4.4, 0.24), soil, bevel=0.04)
        for q in range(9):
            im.sphere("crop", Vector((-3.2 + k * 1.2, -0.6 + q * 0.5, 0.45)), (0.28, 0.22, 0.25), leaf, segs=12)
    glass = im.mat("gh", (0.7, 0.85, 0.8), 0.15)
    facets("gh_base", (2.8, -1.3, 0.35), (3.4, 4.0, 0.6), m["wall"], bevel=0.04)
    hull = im.cylinder("gh_roof", Vector((2.8, -1.3, 0.9)), 1.9, 3.4, glass, rot=(0, R(90), 0), segs=24)
    hull.scale = (0.7, 1.0, 1.0)
    for k in range(5):
        im.torus("rib", Vector((1.4 + k * 0.7, -1.3, 0.9)), 1.9, 0.04, m["steel"], rot=(0, R(90), 0)).scale = (0.7, 1.0, 1.0)
    im.cylinder("silo", Vector((-3.6, -2.6, 2.0)), 0.95, 4.0, im.mat("silo", (0.7, 0.7, 0.66), 0.5, metal=0.4), segs=32)
    im.cylinder("cap", Vector((-3.6, -2.6, 4.25)), 0.95, 0.5, im.mat("silo2", (0.7, 0.7, 0.66), 0.5, metal=0.4), segs=32, cone_top=0.1)
    for z in (1.0, 2.2, 3.4):
        im.torus("band", Vector((-3.6, -2.6, z)), 0.96, 0.03, m["steel"])
    facets("shed", (-0.3, -3.1, 0.9), (2.4, 1.6, 1.6), m["olive"], bevel=0.06)
    facets("shed_roof", (-0.3, -3.1, 1.75), (2.6, 1.8, 0.12), m["roof"], bevel=0.02)
    return (10.0, 8.0)


def hero_hall():
    m = common()
    slab(8.5, 7.0, (0.46, 0.45, 0.4))
    stone = weather(im.mat("stone", (0.62, 0.58, 0.5), 0.75, noise=(16, (0.5, 0.46, 0.4))), 0.6, 4.0)
    facets("steps", (0, -2.6, 0.2), (5.0, 1.4, 0.3), stone, bevel=0.03)
    facets("steps2", (0, -2.2, 0.45), (4.4, 1.0, 0.25), stone, bevel=0.03)
    facets("hall", (0, 0.4, 2.3), (4.2, 4.6, 3.6), stone, bevel=0.1)
    for k in range(5):
        im.cylinder("col", Vector((-2.0 + k * 1.0, -2.0, 1.7)), 0.18, 3.0, stone, segs=16)
    facets("pediment", (0, -2.0, 3.35), (5.2, 0.9, 0.35), stone, bevel=0.04)
    facets("pedi_tri", (0, -2.0, 3.75), (3.6, 0.8, 0.45), stone, rot=(0, 0, 0), bevel=0.04)
    facets("door", (0, -1.85, 1.0), (1.5, 0.08, 1.9), m["trim"], bevel=0.02)
    dome = im.sphere("dome", Vector((0, 0.4, 4.1)), (2.0, 2.0, 1.6), im.mat("copper", (0.25, 0.45, 0.4), 0.35, metal=0.7), segs=32)
    im.cylinder("lantern", Vector((0, 0.4, 5.8)), 0.35, 0.8, stone, segs=16)
    im.sphere("tip", Vector((0, 0.4, 6.35)), (0.2, 0.2, 0.2), im.mat("gold", (0.85, 0.65, 0.2), 0.3, metal=0.9), segs=12)
    for x in (-3.3, 3.3):
        facets("urn", (x, -2.8, 0.7), (0.5, 0.5, 0.9), stone, bevel=0.1)
    # Monument: a plain obelisk (no emblem).
    facets("obelisk", (3.2, 1.8, 1.6), (0.7, 0.7, 3.0), stone, bevel=0.06)
    facets("ob_top", (3.2, 1.8, 3.35), (0.5, 0.5, 0.5), stone, rot=(0, 0, R(45)), bevel=0.05)
    return (8.5, 7.0)


def watchtower():
    m = common()
    slab(5.0, 5.0)
    # A radar tower: a lattice mast carrying a cabin and a big dish, with a small plant room.
    legs = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)]
    for lx, ly in legs:
        im.cylinder("leg", Vector((lx * 0.6, ly * 0.6, 3.4)), 0.07, 6.8, m["steel"], rot=(R(-ly * 3.0), R(lx * 3.0), 0), segs=8)
    for z in (1.2, 2.8, 4.4, 6.0):
        for a, b in zip(legs, legs[1:] + legs[:1]):
            k = 1.0 - z * 0.02
            facets("brace", ((a[0] + b[0]) * 0.3 * k, (a[1] + b[1]) * 0.3 * k, z), (abs(a[0] - b[0]) * 0.6 * k + 0.05, abs(a[1] - b[1]) * 0.6 * k + 0.05, 0.06), m["steel"], bevel=0.0)
    facets("cabin", (0, 0, 7.3), (1.8, 1.8, 1.3), m["wall"], bevel=0.08)
    facets("cab_win", (0, -0.91, 7.4), (1.4, 0.04, 0.6), m["glass"], bevel=0.0)
    facets("cab_win2", (0.91, 0, 7.4), (0.04, 1.4, 0.6), m["glass"], bevel=0.0)
    facets("cab_roof", (0, 0, 8.0), (2.0, 2.0, 0.12), m["roof"], bevel=0.02)
    im.cylinder("mast", Vector((0, 0, 8.6)), 0.05, 1.2, m["steel"], segs=8)
    dish = im.cylinder("dish", Vector((0.1, 0.0, 9.5)), 1.1, 0.12, m["steel"], rot=(R(55), 0, R(-30)), segs=36, cone_top=0.6)
    im.cylinder("feed", Vector((0.55, -0.3, 9.9)), 0.04, 0.8, m["steel"], rot=(R(55), 0, R(-30)), segs=8)
    im.sphere("beacon", Vector((0, 0, 9.35)), (0.12, 0.12, 0.12), glow("beacon", (1, 0.2, 0.1), 5.0), segs=12)
    facets("plant", (1.8, 1.4, 0.8), (1.4, 1.2, 1.4), m["olive"], bevel=0.06)
    facets("plant_roof", (1.8, 1.4, 1.55), (1.6, 1.4, 0.1), m["roof"], bevel=0.02)
    return (5.0, 5.0)


def infirmary():
    m = common()
    slab(8.0, 6.0)
    white = weather(im.mat("white", (0.86, 0.86, 0.82), 0.7), 0.5, 5.0)
    teal = im.mat("teal", (0.1, 0.42, 0.45), 0.5)
    facets("wing", (-1.0, 0.4, 1.5), (5.6, 3.6, 2.8), white, bevel=0.1)
    facets("wing2", (2.4, -0.2, 1.1), (2.4, 3.0, 2.0), white, bevel=0.08)
    facets("rf", (-1.0, 0.4, 3.0), (5.9, 3.9, 0.16), m["roof"], bevel=0.03)
    facets("rf2", (2.4, -0.2, 2.1), (2.7, 3.3, 0.14), m["roof"], bevel=0.03)
    facets("stripe", (-1.0, -1.42, 2.4), (5.6, 0.04, 0.25), teal, bevel=0.0)
    windows(m, -3.0, -1.42, 0.9, 1, 5, 1.2, 0.6)
    facets("door", (2.4, -1.72, 0.8), (1.2, 0.05, 1.5), m["glass"], bevel=0.0)
    facets("canopy", (2.4, -2.5, 1.8), (2.4, 1.4, 0.12), teal, bevel=0.03)
    for x in (1.4, 3.4):
        im.cylinder("pil", Vector((x, -3.0, 0.9)), 0.07, 1.7, m["steel"], segs=10)
    # A helipad on the roof of the wing, painted H, and an ambulance bay.
    facets("pad", (-1.0, 0.4, 3.12), (2.4, 2.4, 0.04), im.mat("padc", (0.15, 0.17, 0.2), 0.8), bevel=0.0)
    for dx, dy, sx, sy in ((-0.6, 0, 0.12, 1.2), (0.6, 0, 0.12, 1.2), (0, 0, 1.2, 0.12)):
        facets("h", (-1.0 + dx, 0.4 + dy, 3.15), (sx, sy, 0.02), im.mat("hm", (0.9, 0.9, 0.85), 0.6), bevel=0.0)
    ambulance = im.mat("amb", (0.9, 0.9, 0.88), 0.4)
    facets("amb", (-3.0, -2.5, 0.8), (2.0, 1.0, 1.1), ambulance, bevel=0.1)
    facets("amb_cab", (-1.9, -2.5, 0.75), (0.7, 0.95, 0.8), ambulance, bevel=0.08)
    facets("amb_s", (-3.0, -3.0, 0.9), (2.0, 0.03, 0.2), teal, bevel=0.0)
    im.sphere("amb_l", Vector((-2.9, -2.5, 1.4)), (0.1, 0.3, 0.06), glow("amb_l", (0.2, 0.4, 1.0), 4.0), segs=12)
    return (8.0, 6.0)


def academy():
    m = common()
    slab(6.5, 6.5)
    # A glass cube lab with a concrete core, antennas on the roof and a small solar array.
    facets("core", (0, 0.2, 2.2), (4.2, 4.2, 4.0), m["wall"], bevel=0.1)
    facets("glass_front", (0, -1.95, 2.2), (3.6, 0.06, 3.4), im.mat("curtain", (0.2, 0.4, 0.55), 0.15, metal=0.4), bevel=0.0)
    facets("glass_side", (2.15, 0.2, 2.2), (0.06, 3.6, 3.4), im.mat("curtain", (0.2, 0.4, 0.55), 0.15, metal=0.4), bevel=0.0)
    for z in (1.0, 2.0, 3.0):
        facets("fl", (0, -1.99, z), (3.6, 0.04, 0.05), m["trim"], bevel=0.0)
        facets("fl", (2.19, 0.2, z), (0.04, 3.6, 0.05), m["trim"], bevel=0.0)
    for x in (-1.2, 0.0, 1.2):
        facets("mull", (x, -1.99, 2.2), (0.05, 0.04, 3.4), m["trim"], bevel=0.0)
    facets("rf", (0, 0.2, 4.28), (4.5, 4.5, 0.16), m["roof"], bevel=0.03)
    for dx, h in ((-1.4, 2.4), (-0.4, 3.4), (1.2, 1.8)):
        im.cylinder("ant", Vector((dx, 1.0, 4.4 + h / 2)), 0.04, h, m["steel"], segs=8)
    for k in range(3):
        facets("panel", (-1.2 + k * 1.2, -0.5, 4.5), (1.0, 1.4, 0.06), im.mat("pv", (0.06, 0.1, 0.25), 0.2, metal=0.5), rot=(R(-20), 0, 0), bevel=0.0)
    facets("door", (0, -1.98, 0.9), (1.2, 0.07, 1.6), m["glass"], bevel=0.0)
    im.sphere("globe", Vector((-2.7, -2.6, 0.9)), (0.7, 0.7, 0.7), im.mat("globe", (0.2, 0.45, 0.65), 0.3, metal=0.3), segs=24)
    facets("plinth", (-2.7, -2.6, 0.3), (0.5, 0.5, 0.5), m["wall"], bevel=0.05)
    return (6.5, 6.5)


def hq():
    mb.hq()
    return (10.4, 8.4)


def well():
    mu.water()
    return (7.0, 6.0)


def oil_depot():
    mu.oil()
    return (9.0, 7.0)


MODELS = {"hq": hq, "watchtower": watchtower, "barracks": barracks, "armory": armory, "academy": academy, "hero_hall": hero_hall,
          "treasury": treasury, "farm": farm, "infirmary": infirmary, "well": well, "oil_depot": oil_depot}


# ------------------------------------------------------------------ placing and rendering

def place(name, objs_before):
    """Scales what was just built to painting px and moves it to its place in the painting."""
    (px, py), _ = PLACES[name]
    ox, oy = ground_xy(px, py)
    for o in bpy.data.objects:
        if o.name in objs_before or o.type in ("CAMERA", "LIGHT"):
            continue
        o.scale = tuple(s * PIXEL_PER_UNIT for s in o.scale)
        o.location = (o.location[0] * PIXEL_PER_UNIT + ox, o.location[1] * PIXEL_PER_UNIT + oy, o.location[2] * PIXEL_PER_UNIT)


def build_one(name):
    before = {o.name for o in bpy.data.objects}
    MODELS[name]()
    place(name, before)
    return [o for o in bpy.data.objects if o.name not in before]


def ground_material():
    m = bpy.data.materials.new("ground")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.95
    coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 0.0035
    noise.inputs["Detail"].default_value = 6
    nt.links.new(coord.outputs["Object"], noise.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.40
    ramp.color_ramp.elements[0].color = (0.22, 0.32, 0.12, 1)
    ramp.color_ramp.elements[1].position = 0.62
    ramp.color_ramp.elements[1].color = (0.52, 0.44, 0.30, 1)
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    fine = nt.nodes.new("ShaderNodeTexNoise")
    fine.inputs["Scale"].default_value = 0.12
    fine.inputs["Detail"].default_value = 8
    nt.links.new(coord.outputs["Object"], fine.inputs["Vector"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 0.7
    nt.links.new(ramp.outputs["Color"], mix.inputs[6])
    nt.links.new(fine.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    return m


def build_ground():
    """A dirt-and-grass plain with a paved road grid under the buildings, painted by noise, a few trees at the edges."""
    plane = im.mesh_from("ground", lambda bm: __import__("bmesh").ops.create_cube(bm, size=1))
    plane.scale = (9000, 9000, 4)
    plane.location = (0, 0, -2.0)
    im.put(plane, ground_material(), smooth=False)
    asphalt = im.mat("asphalt", (0.16, 0.17, 0.18), 0.9, noise=(12, (0.12, 0.13, 0.14)))
    line = im.mat("line", (0.8, 0.78, 0.6), 0.7)
    # The main road follows the painting's vertical middle (X = -Y); cross streets run between the building rows.
    for y in (700, 1000, 1360, 1650, 1900, 2200):
        x0, y0 = ground_xy(768, y)
        dirv = Vector((1, 1, 0)).normalized()
        road = facets("cross", (x0, y0, 0.5), (3000, 36, 1.0), asphalt, rot=(0, 0, R(45)), bevel=0.0) if False else None
    cx, cy = ground_xy(768, 1376)
    spine = facets("spine", (cx, cy, 0.4), (60, 7000, 0.8), asphalt, rot=(0, 0, R(45)), bevel=0.0)
    spine.rotation_euler = (0, 0, R(45))
    for k in range(-60, 60):
        dash = facets("dash", (cx + k * 90 * -S45, cy + k * 90 * S45, 0.9), (3, 34, 0.2), line, rot=(0, 0, R(45)), bevel=0.0)
    for py_ in (700, 1040, 1420, 1760, 2040, 2330):
        x0, y0 = ground_xy(768, py_)
        facets("street", (x0, y0, 0.45), (3400, 44, 0.7), asphalt, rot=(0, 0, R(45) + R(90) * 0), bevel=0.0)


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def do_ground():
    sc = scene((0, 0, *SIZE))
    build_ground()
    path = "/tmp/modern_ground.png"
    render(path)
    from PIL import Image

    img = Image.open(path).convert("RGB")
    tw, th = SIZE[0] // COLS, SIZE[1] // ROWS
    os.makedirs(os.path.join(ART, "ground"), exist_ok=True)
    for r in range(ROWS):
        for c in range(COLS):
            img.crop((c * tw, r * th, (c + 1) * tw, (r + 1) * th)).save(os.path.join(ART, "ground", f"{c}_{r}.webp"), quality=90, method=6)
    print("ground", img.size)


def window_for(name):
    (px, py), (fx, fy) = PLACES[name]
    return (px - 330, py - 520, 660, 640)


def hull(points):
    pts = sorted(set(points))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def do_building(name, data):
    from PIL import Image, ImageFilter

    rect = window_for(name)
    x0, y0, w, h = rect
    sc = scene(rect)
    objs = build_one(name)
    body_path, shade_path = f"/tmp/modern_{name}.png", f"/tmp/modern_{name}_shade.png"
    render(body_path)
    # The shade: the same sun on a ground that catches only shadows, the building itself hidden from the camera.
    ground = im.mesh_from("catch", lambda bm: __import__("bmesh").ops.create_cube(bm, size=1))
    ground.scale = (3000, 3000, 2)
    ground.location = (0, 0, -1.0)
    ground.is_shadow_catcher = True
    im.put(ground, None, smooth=False)
    for o in objs:
        o.visible_camera = False
    render(shade_path)
    body = Image.open(body_path).convert("RGBA")
    alpha = np.array(body)[..., 3]
    ys, xs = np.nonzero(alpha > 8)
    pad = 6
    bx0, by0, bx1, by1 = max(0, xs.min() - pad), max(0, ys.min() - pad), min(w, xs.max() + 1 + pad), min(h, ys.max() + 1 + pad)
    out = os.path.join(ART, "buildings")
    os.makedirs(out, exist_ok=True)
    body.crop((bx0, by0, bx1, by1)).save(os.path.join(out, f"{name}_1.webp"), quality=92, method=6)
    sh = np.array(Image.open(shade_path).convert("RGBA")).astype(np.float32)
    # A caught shadow is black with the shadow's strength as its alpha.
    shade_alpha = np.clip(sh[..., 3] / 255.0 * 0.62, 0, 1)
    shade_rgba = np.zeros((h, w, 4), np.uint8)
    shade_rgba[..., 3] = (shade_alpha * 255).astype(np.uint8)
    sys_, sxs = np.nonzero(shade_alpha > 0.04)
    if len(sxs) == 0:
        sx0, sy0, sx1, sy1 = bx0, by0, bx0 + 1, by0 + 1
    else:
        sx0, sy0, sx1, sy1 = sxs.min(), sys_.min(), sxs.max() + 1, sys_.max() + 1
    Image.fromarray(shade_rgba).crop((sx0, sy0, sx1, sy1)).save(os.path.join(out, f"{name}_1_shade.webp"), quality=90, method=6)
    # The tap outline: the convex hull of the body with thin parts (masts, poles) opened away.
    solid = Image.fromarray(((alpha > 100) * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(9))
    sy2, sx2 = np.nonzero(np.array(solid) > 0)
    pts = list(zip((sx2[::4] + x0).tolist(), (sy2[::4] + y0).tolist()))
    poly = hull(pts) or hull(list(zip((xs[::6] + x0).tolist(), (ys[::6] + y0).tolist())))
    (px, py), (fx, fy) = PLACES[name]
    ox, oy = ground_xy(px, py)
    left = screen_xy(ox - fx * PIXEL_PER_UNIT / 2, oy - fy * PIXEL_PER_UNIT / 2)
    front = screen_xy(ox + fx * PIXEL_PER_UNIT / 2, oy - fy * PIXEL_PER_UNIT / 2)
    right = screen_xy(ox + fx * PIXEL_PER_UNIT / 2, oy + fy * PIXEL_PER_UNIT / 2)
    r1 = lambda v: round(float(v), 1)  # noqa: E731
    data[f"{name}_1"] = {
        "base": [[r1(left[0]), r1(left[1])], [r1(front[0]), r1(front[1])], [r1(right[0]), r1(right[1])]],
        "body": [int(x0 + bx0), int(y0 + by0), int(bx1 - bx0), int(by1 - by0)],
        "outline": [[r1(a), r1(b)] for a, b in poly],
        "shade": [int(x0 + sx0), int(y0 + sy0), int(sx1 - sx0), int(sy1 - sy0)],
    }
    if name == "farm":
        data["farm_1"]["chimney"] = [r1(ox_ := screen_xy(ox - 3.6 * PIXEL_PER_UNIT, oy - 2.6 * PIXEL_PER_UNIT, 4.5 * PIXEL_PER_UNIT)[0]), r1(screen_xy(ox - 3.6 * PIXEL_PER_UNIT, oy - 2.6 * PIXEL_PER_UNIT, 4.5 * PIXEL_PER_UNIT)[1])]
    # The scaffold picture is the body under a construction net: the same picture, dimmed and striped.
    scaf = body.crop((bx0, by0, bx1, by1)).copy()
    arr = np.array(scaf).astype(np.float32)
    stripe = ((np.add.outer(np.arange(arr.shape[0]), np.arange(arr.shape[1])) // 7) % 2).astype(np.float32)
    arr[..., :3] = arr[..., :3] * (0.55 + 0.25 * stripe[..., None]) + np.array([40, 34, 10]) * (1 - stripe[..., None]) * 0.4
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(os.path.join(out, f"{name}_scaffold.webp"), quality=90, method=6)
    data[f"{name}_scaffold"] = {"body": data[f"{name}_1"]["body"]}
    # A square card of the building for the sheets.
    side = max(bx1 - bx0, by1 - by0) + 40
    card = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    card.alpha_composite(body.crop((bx0, by0, bx1, by1)), ((side - (bx1 - bx0)) // 2, (side - (by1 - by0)) // 2 + 6))
    cdir = os.path.join(ART, "cards")
    os.makedirs(cdir, exist_ok=True)
    bg = Image.new("RGBA", (side, side), (34, 44, 62, 255))
    bg.alpha_composite(card)
    bg.resize((384, 384), Image.LANCZOS).convert("RGB").save(os.path.join(cdir, f"{name}_1.webp"), quality=90, method=6)
    print("built", name, body.size)


def do_buildings(names):
    names = names or list(PLACES)
    data = {}
    if os.path.exists(DATA):
        data = json.load(open(DATA))
    for n in names:
        do_building(n, data)
        os.makedirs(os.path.dirname(DATA), exist_ok=True)
        json.dump(data, open(DATA, "w"), separators=(",", ":"))


def do_preview(out, names):
    rect = (0, 0, *SIZE)
    sc = scene(rect, 0.5)
    build_ground()
    for n in names or list(PLACES):
        build_one(n)
    render(out)


def main():
    argv = sys.argv[1:]
    cmd = argv[0]
    if cmd == "ground":
        do_ground()
    elif cmd == "buildings":
        do_buildings(argv[1:])
    elif cmd == "preview":
        do_preview(argv[1], argv[2:])


if __name__ == "__main__":
    main()
