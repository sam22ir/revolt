"""The rest of the modern era's batch A (era plan, phase 6), in the style the board approved: a sniper, two logistics trucks (the
external hauler that goes out to the map and the internal one that shuttles inside the base), a water well with its tank, an oil
tank farm with a pumpjack, and a militia fighter (the enemy's placeholder look; no emblems or real-army markings). Run from apps/godot:

  python3 tools/blender/modern_units.py <out_dir> [name ...]     each as <out_dir>/<name>.png (transparent), then units.png
"""

import math
import os
import sys

import bpy  # noqa: I001
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icons_modern as im  # noqa: E402
import modern_board as mb  # noqa: E402

facets, camo, glow, weather = mb.facets, mb.camo, mb.glow, mb.weather
R = math.radians


def soldier(kit, vest, skin=(0.55, 0.38, 0.27), headgear="helmet", rifle="rifle", bag=True, at=(0, 0, 0), yaw=0.0):
    """A stylised standing figure about 1.8 high: boots, legs, torso with a vest, arms holding a long gun, head and headgear."""
    ox, oy, oz = at
    cloth = weather(im.mat("cloth", kit, 0.85), 0.7, 14.0)
    vest_m = weather(im.mat("vest", vest, 0.8), 0.6, 12.0)
    skin_m = im.mat("skin", skin, 0.6)
    boot = im.mat("boot", (0.04, 0.03, 0.025), 0.7)
    steel = im.mat("gun", (0.06, 0.06, 0.065), 0.35, metal=0.9)
    wood = im.mat("stock", (0.25, 0.14, 0.07), 0.55)

    def at_(x, y, z):
        return Vector((ox + x, oy + y, oz + z))

    for s in (-1, 1):
        facets("boot", at_(0, s * 0.12, 0.07), (0.3, 0.14, 0.14), boot, bevel=0.04)
        facets("leg", at_(0, s * 0.12, 0.52), (0.17, 0.17, 0.76), cloth, bevel=0.06)
    facets("hips", at_(0, 0, 0.95), (0.24, 0.5, 0.2), cloth, bevel=0.07)
    facets("torso", at_(0, 0, 1.25), (0.26, 0.5, 0.45), cloth, bevel=0.1)
    facets("vest", at_(0.02, 0, 1.28), (0.3, 0.52, 0.34), vest_m, bevel=0.07)
    for k in (-1, 0, 1):
        facets("pouch", at_(0.18, k * 0.15, 1.18), (0.07, 0.12, 0.14), vest_m, bevel=0.02)
    if bag:
        facets("pack", at_(-0.24, 0, 1.3), (0.22, 0.4, 0.42), vest_m, bevel=0.06)
    for s in (-1, 1):
        facets("arm", at_(0.22, s * 0.3, 1.25), (0.42, 0.12, 0.12), cloth, rot=(0, R(-25), 0), bevel=0.05)
    im.sphere("head", at_(0.03, 0, 1.68), (0.12, 0.1, 0.13), skin_m, segs=16)
    if headgear == "helmet":
        im.sphere("helmet", at_(0.02, 0, 1.74), (0.16, 0.15, 0.1), cloth, segs=16)
    elif headgear == "scarf":
        im.sphere("wrap", at_(0.02, 0, 1.74), (0.15, 0.14, 0.09), im.mat("wrap", (0.55, 0.5, 0.38), 0.9), segs=16)
        facets("mask", at_(0.1, 0, 1.64), (0.05, 0.2, 0.1), im.mat("mask", (0.1, 0.1, 0.1), 0.9), bevel=0.02)
    else:
        im.sphere("cap", at_(0.02, 0, 1.75), (0.15, 0.14, 0.07), cloth, segs=16)
    if rifle == "sniper":
        facets("rifle", at_(0.45, -0.02, 1.2), (1.15, 0.07, 0.09), steel, bevel=0.02)
        facets("rstock", at_(-0.05, -0.02, 1.18), (0.35, 0.08, 0.14), wood, bevel=0.03)
        im.cylinder("scope", at_(0.35, -0.02, 1.31), 0.04, 0.34, steel, rot=(0, R(90), 0), segs=12)
        im.cylinder("barrel", at_(1.1, -0.02, 1.2), 0.025, 0.45, steel, rot=(0, R(90), 0), segs=10)
        for s in (-1, 1):
            facets("bipod", at_(0.9, -0.02 + s * 0.05, 1.08), (0.03, 0.03, 0.22), steel, rot=(R(s * 20), 0, 0), bevel=0.0)
    else:
        facets("rifle", at_(0.38, -0.02, 1.2), (0.78, 0.07, 0.1), steel, bevel=0.02)
        facets("rstock", at_(-0.03, -0.02, 1.18), (0.3, 0.08, 0.13), wood, bevel=0.03)
        facets("mag", at_(0.38, -0.02, 1.07), (0.08, 0.06, 0.2), steel, rot=(0, R(15), 0), bevel=0.01)
        im.cylinder("barrel", at_(0.85, -0.02, 1.2), 0.025, 0.3, steel, rot=(0, R(90), 0), segs=10)


def sniper():
    ground = im.mat("grass", (0.3, 0.33, 0.15), 1.0, noise=(30, (0.2, 0.25, 0.1)))
    facets("patch", (0.2, 0, 0.03), (3.2, 2.6, 0.06), ground, bevel=0.03)
    soldier((0.22, 0.27, 0.12), (0.17, 0.2, 0.08), headgear="cap", rifle="sniper", at=(0, 0, 0.06))
    # A ghillie-style cloak of tufts over the back, a sandbag lip and a spotting mat in front.
    tuft = im.mat("tuft", (0.26, 0.3, 0.13), 1.0)
    for k in range(18):
        a = k * 2.4
        facets("tuft", Vector((-0.35 + 0.18 * math.cos(a), 0.3 * math.sin(a), 1.45 + 0.05 * (k % 4))), (0.2, 0.12, 0.06), tuft, rot=(R(10 * (k % 3)), R(20), R(a * 30)), bevel=0.02)
    sand = im.mat("sand", (0.62, 0.52, 0.36), 0.95)
    for k in range(5):
        facets("bag", (1.25, -0.55 + k * 0.28, 0.2), (0.3, 0.28, 0.22), sand, bevel=0.08)
    facets("mat", (0.9, 0.6, 0.08), (0.5, 0.35, 0.03), im.mat("mat", (0.2, 0.25, 0.12), 1.0), bevel=0.01)
    facets("case", (-0.9, 0.7, 0.14), (0.9, 0.3, 0.16), im.mat("case", (0.1, 0.11, 0.1), 0.6), bevel=0.04)
    return 4.4


def militia():
    ground = im.mat("dirt", (0.42, 0.34, 0.24), 1.0, noise=(25, (0.34, 0.27, 0.18)))
    facets("patch", (0.2, 0, 0.03), (3.4, 2.6, 0.06), ground, bevel=0.03)
    soldier((0.4, 0.36, 0.26), (0.16, 0.14, 0.12), headgear="scarf", rifle="rifle", at=(0.9, -0.9, 0.06), yaw=0)
    soldier((0.3, 0.32, 0.36), (0.2, 0.17, 0.12), skin=(0.45, 0.31, 0.22), headgear="cap", rifle="rifle", at=(-0.4, 0.8, 0.06))
    # Their rough barricade: oil drums and a plank wall, a lashed-up radio on a pole.
    rust = weather(im.mat("drum", (0.38, 0.2, 0.12), 0.7, metal=0.4), 0.9, 8.0)
    for k, (x, y) in enumerate(((1.35, 0.3), (1.35, 0.85), (1.35, -0.25))):
        im.cylinder("drum", Vector((x, y, 0.42)), 0.26, 0.82, rust, segs=24)
    plank = weather(im.mat("plank", (0.36, 0.26, 0.15), 0.9), 0.9, 10.0)
    facets("wall", (-1.2, -0.9, 0.5), (1.6, 0.1, 0.9), plank, bevel=0.02)
    for k in range(4):
        facets("brace", (-1.7 + k * 0.45, -0.95, 0.5), (0.08, 0.06, 0.95), plank, rot=(0, 0, R(5 * k - 8)), bevel=0.01)
    im.cylinder("pole", Vector((-1.9, 0.2, 1.3)), 0.03, 2.6, im.mat("steel", mb.STEEL, 0.4, metal=0.8), segs=8)
    # A plain dark rag on it: no emblem, since the enemy's flag and name wait for the story.
    facets("rag", (-1.75, 0.2, 2.4), (0.6, 0.02, 0.3), im.mat("rag", (0.12, 0.1, 0.1), 0.95), bevel=0.0)
    return 4.6


def truck_external():
    """The hauler that drives out to the map's depots: a long cab-over truck with a flatbed carrying a sealed container."""
    paint = camo("camo", mb.OLIVE, mb.OLIVE_DARK, mb.SAND, 1.6)
    steel = im.mat("steel", mb.STEEL, 0.35, metal=0.8)
    rubber = im.mat("rubber", mb.RUBBER, 0.8)
    glass = glow("glass", mb.GLASS, 0.15)
    box = weather(im.mat("box", (0.34, 0.37, 0.22), 0.55, metal=0.2), 0.8, 5.0)
    facets("chassis", (0, 0, 0.8), (7.2, 1.5, 0.28), steel, bevel=0.05)
    facets("cab", (2.6, 0, 1.75), (1.7, 1.9, 1.5), paint, bevel=0.14)
    facets("hood", (2.6, 0, 2.5), (1.7, 1.8, 0.1), paint, rot=(0, R(-4), 0), bevel=0.04)
    facets("windshield", (3.46, 0, 2.0), (0.04, 1.6, 0.7), glass, rot=(0, R(6), 0), bevel=0.0)
    for s in (-1, 1):
        facets("window", (2.7, s * 0.97, 2.0), (0.9, 0.04, 0.6), glass, bevel=0.0)
        im.cylinder("mirror", Vector((3.4, s * 1.1, 2.05)), 0.04, 0.45, steel, segs=8)
        im.sphere("light", Vector((3.5, s * 0.6, 1.2)), (0.1, 0.1, 0.1), glow("lamp", (1, 0.85, 0.5), 1.4), segs=12)
        facets("tank", (0.8, s * 0.95, 0.72), (1.6, 0.4, 0.5), steel, bevel=0.1)
    facets("grille", (3.46, 0, 1.15), (0.05, 1.5, 0.6), steel, bevel=0.02)
    for k in range(7):
        facets("bar", (3.5, -0.6 + k * 0.2, 1.15), (0.03, 0.05, 0.5), steel, bevel=0.0)
    facets("bumper", (3.55, 0, 0.75), (0.25, 1.9, 0.25), steel, bevel=0.04)
    facets("bed", (-0.9, 0, 1.0), (5.0, 2.0, 0.14), steel, bevel=0.03)
    facets("container", (-0.9, 0, 2.2), (4.6, 1.95, 2.1), box, bevel=0.06)
    for k in range(14):
        facets("rib", (-3.0 + k * 0.33, 0, 2.2), (0.06, 2.02, 2.14), box, bevel=0.01)
    facets("door", (-3.22, 0, 2.2), (0.06, 1.7, 1.9), steel, bevel=0.02)
    for s in (-0.35, 0.35):
        im.cylinder("bar", Vector((-3.26, s, 2.2)), 0.03, 1.8, steel, segs=8)
    facets("stripe", (-0.9, 1.0, 2.2), (4.2, 0.02, 0.18), im.mat("stripe", (0.8, 0.65, 0.2), 0.6), bevel=0.0)
    for x in (2.6, -0.8, -2.0, -3.1):
        for s in (-1, 1):
            im.cylinder("tyre", Vector((x, s * 0.95, 0.55)), 0.55, 0.44, rubber, rot=(R(90), 0, 0), segs=32, bevel=0.04)
            im.cylinder("rim", Vector((x, s * 1.14, 0.55)), 0.3, 0.06, steel, rot=(R(90), 0, 0), segs=20)
    im.cylinder("stack", Vector((1.5, 1.1, 2.0)), 0.07, 1.6, steel, segs=12)
    return 10.0


def truck_internal():
    """The base's own shuttle: a short box truck with a lift gate that moves supplies between buildings."""
    paint = camo("camo", mb.OLIVE, mb.OLIVE_DARK, mb.SAND, 1.6)
    steel = im.mat("steel", mb.STEEL, 0.35, metal=0.8)
    rubber = im.mat("rubber", mb.RUBBER, 0.8)
    glass = glow("glass", mb.GLASS, 0.15)
    crate = im.mat("crate", (0.34, 0.28, 0.16), 0.9)
    facets("chassis", (0, 0, 0.62), (4.2, 1.4, 0.22), steel, bevel=0.05)
    facets("cab", (1.4, 0, 1.25), (1.3, 1.5, 1.0), paint, bevel=0.12)
    facets("windshield", (2.06, 0, 1.4), (0.04, 1.3, 0.5), glass, rot=(0, R(8), 0), bevel=0.0)
    for s in (-1, 1):
        facets("window", (1.4, s * 0.77, 1.4), (0.7, 0.04, 0.45), glass, bevel=0.0)
        im.sphere("light", Vector((2.08, s * 0.5, 0.85)), (0.08, 0.08, 0.08), glow("lamp", (1, 0.85, 0.5), 1.4), segs=12)
    facets("bumper", (2.15, 0, 0.62), (0.2, 1.6, 0.2), steel, bevel=0.04)
    facets("bed", (-0.7, 0, 0.8), (2.8, 1.6, 0.12), steel, bevel=0.03)
    for s in (-1, 1):
        facets("rail", (-0.7, s * 0.78, 1.0), (2.8, 0.05, 0.3), paint, bevel=0.02)
    facets("rail", (-2.08, 0, 1.0), (0.05, 1.6, 0.3), paint, bevel=0.02)
    facets("rail", (0.68, 0, 1.0), (0.05, 1.6, 0.3), paint, bevel=0.02)
    for k, (x, y, z) in enumerate(((-1.6, -0.35, 1.2), (-1.0, -0.35, 1.2), (-1.3, 0.35, 1.2), (-0.6, 0.3, 1.2), (-1.3, -0.35, 1.6))):
        facets("crate", (x, y, z), (0.55, 0.55, 0.5), crate, rot=(0, 0, R(k * 7)), bevel=0.03)
    facets("liftgate", (-2.25, 0, 0.55), (0.45, 1.5, 0.06), steel, bevel=0.01)
    for x in (1.4, -1.3):
        for s in (-1, 1):
            im.cylinder("tyre", Vector((x, s * 0.82, 0.42)), 0.42, 0.36, rubber, rot=(R(90), 0, 0), segs=28, bevel=0.04)
            im.cylinder("rim", Vector((x, s * 0.98, 0.42)), 0.22, 0.06, steel, rot=(R(90), 0, 0), segs=18)
    im.cylinder("beacon", Vector((1.4, 0, 1.82)), 0.08, 0.12, glow("beacon", (1.0, 0.55, 0.1), 3.0), segs=12)
    return 7.0


def water():
    """A drilled well with a pump house and a raised storage tank on a steel frame."""
    wall = weather(im.mat("concrete", mb.CONCRETE, 0.8), 0.8, 4.0)
    steel = im.mat("steel", mb.STEEL, 0.35, metal=0.8)
    blue = weather(im.mat("tank", (0.18, 0.32, 0.5), 0.45, metal=0.3), 0.6, 6.0)
    pipe = im.mat("pipe", (0.3, 0.32, 0.34), 0.4, metal=0.7)
    facets("slab", (0, 0, 0.06), (7.0, 6.0, 0.12), im.mat("slab", (0.4, 0.4, 0.38), 0.9), bevel=0.02)
    im.cylinder("ring", Vector((-1.8, -1.2, 0.35)), 0.8, 0.5, wall, segs=32)
    im.cylinder("well", Vector((-1.8, -1.2, 0.55)), 0.55, 0.15, im.mat("dark", (0.01, 0.02, 0.03), 0.2), segs=32)
    for s in (-1, 1):
        im.cylinder("post", Vector((-1.8 + s * 0.7, -1.2, 1.4)), 0.05, 1.7, steel, segs=8)
    im.cylinder("crossbar", Vector((-1.8, -1.2, 2.2)), 0.05, 1.5, steel, rot=(0, R(90), 0), segs=8)
    im.cylinder("pulley", Vector((-1.8, -1.2, 2.0)), 0.22, 0.1, steel, rot=(R(90), 0, 0), segs=20)
    for x, y in ((0.8, 0.2), (2.4, 0.2), (0.8, 1.8), (2.4, 1.8)):
        im.cylinder("leg", Vector((x, y, 1.6)), 0.08, 3.2, steel, segs=10)
    for z in (1.0, 2.2):
        facets("brace", (1.6, 0.2, z), (1.6, 0.05, 0.05), steel, bevel=0.0)
        facets("brace", (1.6, 1.8, z), (1.6, 0.05, 0.05), steel, bevel=0.0)
    im.cylinder("storage", Vector((1.6, 1.0, 4.0)), 1.1, 1.6, blue, segs=40)
    im.cylinder("dome", Vector((1.6, 1.0, 4.9)), 1.1, 0.3, blue, segs=40, cone_top=0.3)
    for k in range(3):
        im.torus("band", Vector((1.6, 1.0, 3.5 + k * 0.5)), 1.11, 0.03, steel)
    im.cylinder("riser", Vector((1.6, 1.0, 2.1)), 0.1, 3.0, pipe, segs=12)
    facets("ladder", (2.72, 1.0, 2.4), (0.04, 0.4, 4.2), steel, bevel=0.0)
    im.cylinder("feed", Vector((-0.2, -0.2, 0.45)), 0.1, 3.0, pipe, rot=(0, R(90), R(20)), segs=12)
    facets("pumphouse", (-0.4, 1.8, 0.9), (1.8, 1.6, 1.6), wall, bevel=0.06)
    facets("pump_roof", (-0.4, 1.8, 1.75), (2.0, 1.8, 0.12), im.mat("roof", (0.22, 0.23, 0.24), 0.85), bevel=0.02)
    facets("pump_door", (0.52, 1.8, 0.8), (0.04, 0.6, 1.3), steel, bevel=0.01)
    for k in range(3):
        im.sphere("valve", Vector((-1.3 + k * 0.3, 2.62, 0.5)), (0.09, 0.09, 0.09), glow("valve", (0.9, 0.1, 0.1), 0.5), segs=12)
    return 9.0


def oil():
    """A fuel depot: two round storage tanks, a pumpjack over a well, pipes and a loading gantry."""
    steel = im.mat("steel", mb.STEEL, 0.35, metal=0.8)
    tank = weather(im.mat("tank", (0.55, 0.55, 0.52), 0.5, metal=0.5), 0.8, 4.0)
    red = weather(im.mat("red", (0.5, 0.12, 0.08), 0.55, metal=0.3), 0.7, 6.0)
    pipe = im.mat("pipe", (0.25, 0.26, 0.28), 0.4, metal=0.7)
    facets("slab", (0, 0, 0.06), (9.0, 7.0, 0.12), im.mat("slab", (0.32, 0.31, 0.3), 0.95), bevel=0.02)
    facets("berm", (0, -3.2, 0.2), (8.6, 0.3, 0.3), im.mat("sand", (0.55, 0.47, 0.3), 1.0), bevel=0.1)
    for x, y, r in ((-2.4, 1.2, 1.45), (0.7, 1.4, 1.2)):
        im.cylinder("tank", Vector((x, y, 1.6)), r, 3.0, tank, segs=40)
        im.cylinder("roof", Vector((x, y, 3.25)), r, 0.35, tank, segs=40, cone_top=r * 0.25)
        for k in range(3):
            im.torus("ring", Vector((x, y, 0.8 + k * 0.9)), r + 0.01, 0.03, steel)
        facets("tladder", (x + r + 0.02, y, 1.7), (0.05, 0.4, 3.2), steel, bevel=0.0)
        facets("stripe", Vector((x, y - r - 0.01, 1.0)), (r * 0.5, 0.02, 0.3), red, bevel=0.0) if False else None
        im.cylinder("band", Vector((x, y, 1.0)), r + 0.02, 0.35, red, segs=40)
    # Pumpjack: a base, a samson post, a rocking beam with a horse-head and a counterweight, a motor.
    facets("pj_base", (3.2, -1.2, 0.3), (2.6, 1.0, 0.3), steel, bevel=0.04)
    for s in (-1, 1):
        facets("post", (3.2, -1.2 + s * 0.2, 1.4), (0.1, 0.1, 2.3), red, rot=(R(s * 8), 0, 0), bevel=0.02)
    facets("beam", (3.2, -1.2, 2.7), (3.0, 0.22, 0.3), red, rot=(0, R(-8), 0), bevel=0.04)
    facets("head", (4.65, -1.2, 2.5), (0.5, 0.24, 0.8), red, rot=(0, R(-20), 0), bevel=0.08)
    facets("weight", (1.7, -1.2, 2.6), (0.5, 0.3, 0.7), steel, bevel=0.04)
    im.cylinder("rod", Vector((4.85, -1.2, 1.5)), 0.04, 2.0, steel, segs=8)
    facets("motor", (2.2, -1.2, 0.65), (0.8, 0.5, 0.5), steel, bevel=0.05)
    for s, (x, z) in enumerate(((-1.0, 0.45), (0.1, 0.45))):
        im.cylinder("pipe", Vector((x - 0.6, -0.4, z)), 0.08, 5.0, pipe, rot=(R(90), 0, 0), segs=10)
    im.cylinder("pipe_x", Vector((0.5, -1.0, 0.45)), 0.08, 5.5, pipe, rot=(0, R(90), 0), segs=10)
    # Loading gantry with a hose, and a warning light.
    for y in (-2.4, -1.6):
        im.cylinder("gpost", Vector((-3.8, y, 1.2)), 0.07, 2.4, steel, segs=8)
    facets("gbeam", (-3.8, -2.0, 2.4), (0.15, 1.1, 0.15), steel, bevel=0.01)
    im.cylinder("hose", Vector((-3.8, -2.0, 1.8)), 0.04, 1.2, im.mat("rubber", mb.RUBBER, 0.8), segs=8)
    im.sphere("warn", Vector((-3.8, -2.4, 2.55)), (0.1, 0.1, 0.1), glow("warn", (1, 0.5, 0.05), 4.0), segs=12)
    return 10.5


UNITS = {"sniper": (sniper, 4.4, 1.0), "militia": (militia, 4.6, 1.0), "truck_external": (truck_external, 10.0, 1.4),
         "truck_internal": (truck_internal, 7.0, 0.9), "water": (water, 9.0, 2.2), "oil": (oil, 10.5, 1.6)}


def render(name, out):
    fn, scale, mid = UNITS[name]
    sc = mb.scene(scale, mid)
    fn()
    sc.render.filepath = os.path.join(out, f"{name}.png")
    bpy.ops.render.render(write_still=True)


def main():
    out = sys.argv[1]
    names = sys.argv[2:] or list(UNITS)
    os.makedirs(out, exist_ok=True)
    for n in names:
        render(n, out)
        print("rendered", n)
    mb.board(out, names) if False else None
    from PIL import Image

    w = mb.SIZE
    sheet = Image.new("RGBA", (w * min(3, len(names)), w * ((len(names) + 2) // 3)), (22, 30, 46, 255))
    for i, n in enumerate(names):
        sheet.alpha_composite(Image.open(os.path.join(out, f"{n}.png")).convert("RGBA"), ((i % 3) * w, (i // 3) * w))
    sheet.convert("RGB").save(os.path.join(out, "units.png"))


if __name__ == "__main__":
    main()
