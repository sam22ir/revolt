"""The modern era's style board (era plan, phase 6): the headquarters, a tank and a transport truck, modelled from primitives and
rendered with the camp's isometric camera (30 degrees up, 45 round) so modern pieces sit on the same map. Run with the bpy module
(pip install bpy) from apps/godot:

  python3 tools/blender/modern_board.py <out_dir> [name ...]     each model as <out_dir>/<name>.png (transparent), then board.png

Samir approves the look from this board before the rest of batch A is modelled. No flags, emblems or real-army markings.
"""

import math
import os
import sys

import bpy  # noqa: I001  (bpy first: it puts bmesh and mathutils on the path)
from mathutils import Euler, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icons_modern as im  # noqa: E402  (its helpers: mat, box, cylinder, sphere, put, mesh_from)

SIZE = int(os.environ.get("SIZE", "1024"))
SAMPLES = int(os.environ.get("SAMPLES", "192"))

OLIVE = (0.2, 0.26, 0.1)
OLIVE_DARK = (0.1, 0.13, 0.05)
SAND = (0.55, 0.45, 0.28)
CONCRETE = (0.5, 0.48, 0.43)
STEEL = (0.18, 0.19, 0.2)
GLASS = (0.05, 0.16, 0.3)
RUBBER = (0.03, 0.03, 0.03)


def scene(scale, mid):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.render.resolution_x = sc.render.resolution_y = SIZE
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "Medium High Contrast"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.52, 0.62, 0.78, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    sc.cycles.use_fast_gi = False
    sc.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = scale
    cam.data.clip_end = 1000
    cam.location = Vector((0, 0, 0))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.rotation_euler = (math.radians(60), 0, math.radians(45))
    back = Vector((0, 0, 1))
    back.rotate(cam.rotation_euler)
    cam.location = back * 60 + Vector((0, 0, mid))
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 4.2
    sun.angle = math.radians(4)
    sun.color = (1.0, 0.95, 0.85)
    so = bpy.data.objects.new("sun", sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (math.radians(48), math.radians(8), math.radians(-35))
    # A shadow on nothing: the ground is only there to catch the sun, so the PNG keeps a soft shadow under the model.
    ground = im.mesh_from("ground", lambda bm: __import__("bmesh").ops.create_cube(bm, size=1))
    ground.scale = (40, 40, 0.02)
    ground.location = (0, 0, -0.01)
    ground.is_shadow_catcher = True
    im.put(ground, None, smooth=False)
    return sc


def facets(name, at, size, material, rot=(0, 0, 0), bevel=0.05):
    return im.box(name, Vector(at), size, material, rot=rot, bevel=bevel)


def camo(name, base, dark, sand, scale=2.2):
    """Painted three-tone patches: a noise cut into bands, so the edges are hard like paint."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.6
    coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 1.5
    nt.links.new(coord.outputs["Object"], noise.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (*dark, 1)
    e1 = ramp.color_ramp.elements.new(0.42)
    e1.color = (*base, 1)
    e2 = ramp.color_ramp.elements.new(0.62)
    e2.color = (*sand, 1)
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    return weather(m, 0.7, 9.0)


def weather(m, amount=0.55, scale=6.0):
    """Dirt and wear on any material: a fine noise darkens the base colour and raises the roughness in patches."""
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 8
    nt.links.new(coord.outputs["Object"], noise.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.38
    ramp.color_ramp.elements[0].color = (0.32, 0.29, 0.25, 1)
    ramp.color_ramp.elements[1].position = 0.7
    ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    base = bsdf.inputs["Base Color"]
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = amount
    if base.links:
        nt.links.new(base.links[0].from_socket, mix.inputs[6])
    else:
        mix.inputs[6].default_value = base.default_value
    nt.links.new(ramp.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], base)
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.25
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def glow(name, colour, strength):
    m = im.mat(name, colour, 0.2)
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Emission Color"].default_value = (*colour, 1)
    b.inputs["Emission Strength"].default_value = strength
    return m


# ------------------------------------------------------------------ models

def tank():
    paint = camo("camo", OLIVE, OLIVE_DARK, SAND)
    steel = im.mat("steel", STEEL, 0.35, metal=0.8)
    rubber = im.mat("rubber", RUBBER, 0.8)
    # Hull, a low wedge with a sloped front plate.
    facets("hull", (0, 0, 0.62), (4.0, 2.3, 0.7), paint, bevel=0.08)
    facets("glacis", (2.0, 0, 0.78), (0.9, 2.2, 0.5), paint, rot=(0, math.radians(-22), 0), bevel=0.06)
    facets("deck", (-1.2, 0, 1.03), (1.4, 1.9, 0.18), paint, bevel=0.04)
    # Tracks: a long rounded block each side, road wheels and a sprocket, skirt armour above.
    for side in (-1, 1):
        y = side * 1.3
        facets("track", (0, y, 0.5), (4.5, 0.62, 0.8), rubber, bevel=0.2)
        for k in range(7):
            x = -1.9 + k * 0.63
            im.cylinder("wheel", Vector((x, y + side * 0.34, 0.45)), 0.34, 0.14, steel, rot=(math.radians(90), 0, 0), segs=24)
            im.cylinder("hub", Vector((x, y + side * 0.42, 0.45)), 0.13, 0.08, paint, rot=(math.radians(90), 0, 0), segs=16)
        im.cylinder("sprocket", Vector((2.15, y + side * 0.34, 0.62)), 0.4, 0.14, steel, rot=(math.radians(90), 0, 0), segs=24)
        im.cylinder("idler", Vector((-2.15, y + side * 0.34, 0.62)), 0.38, 0.14, steel, rot=(math.radians(90), 0, 0), segs=24)
        facets("skirt", (0, y + side * 0.4, 0.98), (4.3, 0.1, 0.46), paint, bevel=0.03)
    # Turret: a low wide wedge, a mantlet and a long barrel with a muzzle brake.
    facets("turret", (-0.25, 0, 1.45), (2.2, 1.7, 0.62), paint, bevel=0.14)
    facets("turret_nose", (0.85, 0, 1.45), (0.9, 1.3, 0.55), paint, rot=(0, math.radians(-8), 0), bevel=0.1)
    facets("mantlet", (1.35, 0, 1.5), (0.35, 0.8, 0.5), steel, bevel=0.06)
    im.cylinder("barrel", Vector((3.1, 0, 1.52)), 0.11, 3.2, steel, rot=(0, math.radians(90), 0), segs=24)
    im.cylinder("brake", Vector((4.62, 0, 1.52)), 0.17, 0.4, steel, rot=(0, math.radians(90), 0), segs=24)
    im.cylinder("sleeve", Vector((1.9, 0, 1.52)), 0.17, 0.9, steel, rot=(0, math.radians(90), 0), segs=24)
    # Commander's cupola with a machine gun, loader's hatch, a radio mast.
    im.cylinder("cupola", Vector((-0.6, 0.45, 1.9)), 0.3, 0.22, steel, segs=24, bevel=0.02)
    im.cylinder("mg", Vector((-0.2, 0.45, 2.05)), 0.03, 0.6, steel, rot=(0, math.radians(90), 0), segs=12)
    im.cylinder("hatch", Vector((-0.7, -0.5, 1.8)), 0.26, 0.08, steel, segs=24)
    im.cylinder("mast", Vector((-1.6, -0.7, 2.3)), 0.025, 1.6, steel, rot=(math.radians(4), 0, math.radians(-3)), segs=8)
    # Stowage on the back deck.
    facets("box", (-1.75, 0.6, 1.2), (0.5, 0.45, 0.3), paint, bevel=0.03)
    facets("roll", (-1.7, -0.6, 1.2), (0.45, 0.45, 0.3), im.mat("tarp", (0.32, 0.27, 0.16), 0.9), bevel=0.1)
    # Detail: track links and return rollers, fenders, tow cables, jerrycans, smoke launchers, sights, exhaust, engine grille.
    for side in (-1, 1):
        y = side * 1.3
        for k in range(30):
            x = -2.25 + k * 0.155
            facets("cleat", (x, y, 0.06), (0.09, 0.66, 0.1), steel, bevel=0.015)
            facets("cleat_top", (x, y, 0.92), (0.09, 0.66, 0.06), steel, bevel=0.015)
        for k in range(28):
            x = -2.2 + k * 0.165
            facets("link", (x, y, 0.95), (0.12, 0.66, 0.04), steel, bevel=0.01)
        for k in range(4):
            im.cylinder("roller", Vector((-1.2 + k * 0.85, y + side * 0.34, 0.95)), 0.1, 0.12, steel, rot=(math.radians(90), 0, 0), segs=12)
        facets("fender", (1.9, y + side * 0.4, 1.0), (0.7, 0.55, 0.05), paint, rot=(0, math.radians(-12), 0), bevel=0.02)
        for k in range(3):
            facets("bolt", (0.6 - k * 1.2, y + side * 0.455, 1.0), (0.1, 0.03, 0.1), steel, bevel=0.01)
    for side in (-1, 1):
        for k in range(3):
            im.cylinder("smoke", Vector((0.3 - k * 0.0, side * 1.05, 1.28 + k * 0.1)), 0.05, 0.35, steel, rot=(math.radians(90), math.radians(20), 0), segs=10)
        facets("jerry1", (-1.55, 0.0, 1.35), (0.26, 0.4, 0.34), im.mat("jerry", (0.28, 0.3, 0.15), 0.6), bevel=0.03)
        facets("jerry2", (-1.55, -0.3, 1.35), (0.26, 0.4, 0.34), im.mat("jerry", (0.28, 0.3, 0.15), 0.6), bevel=0.03)
    facets("grille", (-2.05, 0, 0.98), (0.04, 1.4, 0.4), steel, bevel=0.0)
    for k in range(6):
        facets("slat", (-2.08, -0.55 + k * 0.22, 0.98), (0.03, 0.04, 0.34), im.mat("dark", (0.01, 0.01, 0.01), 0.9), bevel=0.0)
    im.cylinder("exhaust", Vector((-2.0, 0.9, 1.15)), 0.08, 0.5, steel, rot=(0, math.radians(90), 0), segs=12)
    facets("sight", (0.75, -0.55, 1.78), (0.28, 0.2, 0.2), steel, bevel=0.03)
    im.sphere("lens", Vector((0.92, -0.55, 1.8)), (0.06, 0.06, 0.06), glow("lens", (0.3, 0.7, 1.0), 2.0), segs=12)
    facets("antenna_base", (-1.6, -0.7, 1.4), (0.16, 0.16, 0.12), steel, bevel=0.02)
    facets("splash", (1.9, 0, 0.98), (0.3, 1.7, 0.04), steel, rot=(0, math.radians(35), 0), bevel=0.01)
    for k in range(5):
        facets("armour_bolt", (0.35, -0.7 + k * 0.35, 1.78), (0.06, 0.06, 0.04), steel, bevel=0.01)
    return 8.2


def truck():
    paint = camo("camo", OLIVE, OLIVE_DARK, SAND, 1.6)
    canvas = im.mat("canvas", (0.46, 0.44, 0.3), 0.9, noise=(60, (0.38, 0.36, 0.24)))
    steel = im.mat("steel", STEEL, 0.35, metal=0.8)
    rubber = im.mat("rubber", RUBBER, 0.8)
    glass = glow("glass", GLASS, 0.15)
    # Chassis and cab (cab forward, a short bonnet), cargo bed with a canvas hoop cover.
    facets("chassis", (0, 0, 0.78), (5.6, 1.5, 0.28), steel, bevel=0.05)
    facets("bonnet", (2.3, 0, 1.2), (1.2, 1.4, 0.7), paint, bevel=0.1)
    facets("cab", (1.1, 0, 1.55), (1.6, 1.6, 1.25), paint, bevel=0.14)
    facets("windshield", (1.93, 0, 1.78), (0.04, 1.35, 0.55), glass, rot=(0, math.radians(8), 0), bevel=0.0)
    for side in (-1, 1):
        facets("window", (1.1, side * 0.81, 1.78), (0.9, 0.04, 0.5), glass, bevel=0.0)
        im.cylinder("mirror", Vector((1.95, side * 0.95, 1.9)), 0.04, 0.4, steel, segs=8)
    facets("bumper", (2.95, 0, 0.8), (0.2, 1.7, 0.22), steel, bevel=0.04)
    for side in (-1, 1):
        im.sphere("light", Vector((2.92, side * 0.5, 1.05)), (0.07, 0.07, 0.07), glow("lamp", (1, 0.85, 0.5), 1.2), segs=12)
    facets("bed", (-1.4, 0, 1.1), (3.4, 1.7, 0.18), paint, bevel=0.03)
    for side in (-1, 1):
        facets("side", (-1.4, side * 0.85, 1.4), (3.4, 0.1, 0.5), paint, bevel=0.03)
    facets("tail", (-3.1, 0, 1.4), (0.1, 1.7, 0.5), paint, bevel=0.03)
    # The cover: half a cylinder along the bed.
    cover = im.cylinder("cover", Vector((-1.4, 0, 1.65)), 0.95, 3.3, canvas, rot=(0, math.radians(90), 0), segs=32)
    cover.scale = (1.0, 0.95, 1.0)
    cover.scale = (0.8, 0.95, 1.0)
    for k in range(5):
        x = -2.75 + k * 0.82
        torus = im.torus("rib", Vector((x, 0, 1.65)), 0.97, 0.03, steel, rot=(0, math.radians(90), 0))
        torus.scale = (0.8, 1.0, 1.0)
    # Wheels: two at the front, two pairs behind.
    for x in (2.1, -1.2, -2.3):
        for side in (-1, 1):
            im.cylinder("tyre", Vector((x, side * 0.9, 0.5)), 0.5, 0.42, rubber, rot=(math.radians(90), 0, 0), segs=32, bevel=0.04)
            im.cylinder("rim", Vector((x, side * 1.08, 0.5)), 0.27, 0.06, steel, rot=(math.radians(90), 0, 0), segs=20)
    for side in (-1, 1):
        facets("fender", (2.1, side * 0.9, 0.98), (1.2, 0.5, 0.08), paint, bevel=0.03)
    # Detail: grille bars, door handles, steps, fuel tank, spare wheel, tow hook, tail lights, ladder frame, wheel arches, load straps.
    for k in range(7):
        facets("bar", (3.0, -0.45 + k * 0.15, 1.15), (0.03, 0.05, 0.4), steel, bevel=0.0)
    for side in (-1, 1):
        facets("handle", (1.35, side * 0.83, 1.5), (0.18, 0.03, 0.04), steel, bevel=0.01)
        facets("step", (1.1, side * 0.95, 0.85), (0.5, 0.2, 0.05), steel, bevel=0.01)
        im.cylinder("tank", Vector((-0.4, side * 0.95, 0.75)), 0.26, 0.9, steel, rot=(0, math.radians(90), 0), segs=24)
        facets("arch", (-1.75, side * 0.93, 0.98), (1.6, 0.04, 0.06), steel, bevel=0.01)
        facets("taillight", (-3.12, side * 0.7, 1.25), (0.04, 0.2, 0.1), glow("tail", (1, 0.1, 0.05), 1.5), bevel=0.0)
        facets("mudflap", (-2.9, side * 0.9, 0.55), (0.04, 0.3, 0.35), rubber, bevel=0.01)
    im.cylinder("spare", Vector((0.25, 0.0, 0.62)), 0.4, 0.3, rubber, rot=(math.radians(90), 0, 0), segs=32, bevel=0.03)
    facets("hook", (3.1, 0, 0.62), (0.18, 0.1, 0.1), steel, bevel=0.02)
    for x in (-2.4, -1.6, -0.8):
        facets("strap", (x, 0, 1.6), (0.07, 1.85, 0.04), steel, bevel=0.0)
    for k in range(3):
        facets("crossmember", (-2.2 + k * 1.3, 0, 0.62), (0.12, 1.4, 0.1), steel, bevel=0.01)
    facets("plate", (3.07, 0, 0.82), (0.03, 0.4, 0.14), im.mat("plate", (0.7, 0.7, 0.62), 0.5), bevel=0.0)
    return 8.4


def hq():
    wall = weather(im.mat("concrete", CONCRETE, 0.8, noise=(22, (0.5, 0.48, 0.43))), 0.8, 4.0)
    trim = im.mat("trim", (0.28, 0.3, 0.32), 0.5, metal=0.4)
    olive = im.mat("olive", OLIVE, 0.6)
    roof = im.mat("roof", (0.22, 0.23, 0.24), 0.85)
    glass = glow("glass", GLASS, 0.25)
    lit = glow("lit", (1.0, 0.85, 0.5), 2.2)
    sand = im.mat("sand", (0.62, 0.52, 0.36), 0.95)
    steel = im.mat("steel", STEEL, 0.35, metal=0.8)
    # The ground plate, a slab of concrete.
    facets("slab", (0, 0, 0.06), (10.4, 8.4, 0.12), im.mat("slab", (0.4, 0.4, 0.38), 0.9), bevel=0.02)
    # The main block: three floors with window bands on the two faces the camera sees (+y and -x are hidden; -y and +x show).
    facets("block", (-0.4, 0, 2.1), (6.0, 4.0, 4.0), wall, bevel=0.1)
    facets("cornice", (-0.4, 0, 4.15), (6.3, 4.3, 0.22), trim, bevel=0.04)
    facets("roofslab", (-0.4, 0, 4.32), (5.9, 3.9, 0.12), roof, bevel=0.02)
    for floor in range(3):
        z = 0.9 + floor * 1.25
        for k in range(6):
            x = -2.7 + k * 0.97
            facets("w", (x, -2.02, z + 0.45), (0.62, 0.05, 0.62), glass, bevel=0.0)
            facets("wf", (x, -2.03, z + 0.45), (0.74, 0.03, 0.74), trim, bevel=0.0)
        for k in range(4):
            y = -1.4 + k * 0.95
            facets("w2", (2.62, y, z + 0.45), (0.05, 0.62, 0.62), glass, bevel=0.0)
            facets("wf2", (2.63, y, z + 0.45), (0.03, 0.74, 0.74), trim, bevel=0.0)
    # Entrance: a canopy over a glazed door, with steps.
    facets("door", (-0.4, -2.03, 0.8), (1.4, 0.06, 1.4), glass, bevel=0.0)
    facets("canopy", (-0.4, -2.7, 1.75), (2.8, 1.2, 0.16), trim, bevel=0.04)
    for x in (-1.6, 0.8):
        im.cylinder("pillar", Vector((x, -3.15, 0.9)), 0.1, 1.7, trim, segs=16)
    facets("steps", (-0.4, -3.1, 0.25), (2.6, 0.9, 0.25), wall, bevel=0.03)
    # A tower at the back corner, a radar dish and a mast.
    facets("tower", (1.7, 1.2, 5.4), (1.5, 1.5, 2.8), wall, bevel=0.08)
    facets("tower_cap", (1.7, 1.2, 6.85), (1.8, 1.8, 0.16), trim, bevel=0.03)
    for z in (5.0, 5.9):
        facets("tw", (1.7, 0.43, z), (1.0, 0.05, 0.5), glass, bevel=0.0)
        facets("tw2", (2.46, 1.2, z), (0.05, 1.0, 0.5), glass, bevel=0.0)
    im.cylinder("mast", Vector((1.7, 1.2, 8.2)), 0.045, 2.6, steel, segs=10)
    im.sphere("beacon", Vector((1.7, 1.2, 9.55)), (0.1, 0.1, 0.1), glow("beacon", (1, 0.2, 0.1), 5.0), segs=12)
    dish = im.cylinder("dish", Vector((-2.3, 0.9, 5.0)), 0.7, 0.08, steel, rot=(math.radians(60), 0, math.radians(-20)), segs=32, cone_top=0.4)
    dish.scale = (1, 1, 1)
    im.cylinder("dish_post", Vector((-2.3, 0.9, 4.65)), 0.06, 0.6, steel, segs=8)
    # Roof plant: two air units.
    facets("ac1", (-1.6, -0.6, 4.65), (0.9, 0.7, 0.5), steel, bevel=0.04)
    facets("ac2", (-0.3, -0.7, 4.6), (0.7, 0.6, 0.4), steel, bevel=0.04)
    # A low annex with a sloped roof, an olive vehicle bay with a roller door.
    facets("annex", (3.9, -0.6, 1.0), (2.4, 3.0, 1.8), wall, bevel=0.06)
    facets("annex_roof", (3.9, -0.6, 1.95), (2.6, 3.2, 0.14), roof, bevel=0.03)
    facets("bay", (5.12, -0.6, 0.95), (0.06, 2.2, 1.5), olive, bevel=0.0)
    # Perimeter: sandbag and barrier lines at the front, a vehicle barrier, light poles.
    for k in range(9):
        facets("bag", (-4.4 + k * 0.62, -4.0, 0.3), (0.58, 0.34, 0.26), sand, rot=(0, 0, math.radians((k % 3) * 2 - 2)), bevel=0.1)
        facets("bag2", (-4.1 + k * 0.62, -4.0, 0.55), (0.58, 0.34, 0.26), sand, bevel=0.1)
    for k in range(6):
        facets("bag3", (4.9, -4.1 + k * 0.62, 0.3), (0.34, 0.58, 0.26), sand, bevel=0.1)
    for x in (-4.6, 4.6):
        im.cylinder("pole", Vector((x, 3.6, 1.6)), 0.05, 3.2, steel, segs=10)
        im.sphere("lamp", Vector((x, 3.6, 3.25)), (0.18, 0.18, 0.1), lit, segs=16)
    # A plain pole with no flag: the national colours are the player's to choose later.
    im.cylinder("flagpole", Vector((-4.4, -3.0, 2.2)), 0.04, 4.2, steel, segs=8)
    # Detail: window mullions and sills, floor bands, roof parapet, pipes, generator, satellite dish, antennas, guard booth, jersey barriers, crates, vehicle, cable runs.
    for floor in range(3):
        z = 0.9 + floor * 1.25
        for k in range(6):
            x = -2.7 + k * 0.97
            facets("sill", (x, -2.06, z + 0.1), (0.8, 0.12, 0.05), trim, bevel=0.01)
            facets("mull", (x, -2.05, z + 0.45), (0.03, 0.04, 0.62), trim, bevel=0.0)
    for k in range(3):
        facets("band", (-0.4, 0, 1.55 + k * 1.25), (6.12, 4.12, 0.05), trim, bevel=0.01)
    for y in (-1.8, 1.8):
        facets("parapet", (-0.4, y, 4.5), (5.9, 0.18, 0.3), wall, bevel=0.02)
    for x in (-3.2, 2.4):
        facets("parapet", (x, 0, 4.5), (0.18, 3.9, 0.3), wall, bevel=0.02)
    im.cylinder("pipe", Vector((3.0, -2.15, 2.0)), 0.07, 4.0, steel, segs=10)
    im.cylinder("pipe2", Vector((-3.25, -2.1, 2.0)), 0.07, 4.0, steel, segs=10)
    facets("generator", (4.2, 2.3, 0.55), (1.6, 0.9, 0.9), olive, bevel=0.06)
    for k in range(5):
        facets("gen_vent", (3.5 + k * 0.3, 1.83, 0.6), (0.18, 0.03, 0.5), steel, bevel=0.0)
    im.cylinder("gen_pipe", Vector((4.8, 2.3, 1.3)), 0.07, 0.5, steel, segs=10)
    facets("booth", (-4.1, -2.0, 0.9), (1.0, 1.0, 1.6), wall, bevel=0.05)
    facets("booth_roof", (-4.1, -2.0, 1.75), (1.2, 1.2, 0.1), roof, bevel=0.02)
    facets("booth_win", (-3.59, -2.0, 1.1), (0.04, 0.7, 0.5), glass, bevel=0.0)
    for k in range(4):
        facets("jersey", (-1.5 + k * 1.1, -5.0, 0.35), (0.95, 0.4, 0.7), wall, bevel=0.06)
        facets("jersey_base", (-1.5 + k * 1.1, -5.0, 0.1), (1.0, 0.55, 0.2), wall, bevel=0.03)
    for k, (cx, cy) in enumerate(((4.3, -3.0), (4.9, -3.0), (4.5, -3.0))):
        facets("crate", (cx, cy, 0.3 + (0.3 if k == 2 else 0)), (0.5, 0.5, 0.5), im.mat("crate", (0.34, 0.28, 0.16), 0.9), bevel=0.03)
    for x, y in ((0.9, 1.0), (1.3, 1.6)):
        im.cylinder("wire", Vector((x, y, 6.0)), 0.015, 3.5, steel, rot=(math.radians(70), 0, math.radians(30)), segs=6)
    sat = im.cylinder("sat", Vector((-1.2, 0.8, 5.0)), 0.35, 0.06, steel, rot=(math.radians(55), 0, math.radians(30)), segs=24, cone_top=0.2)
    im.cylinder("sat_post", Vector((-1.2, 0.8, 4.75)), 0.04, 0.5, steel, segs=8)
    facets("hvac", (-2.6, -0.3, 4.65), (0.8, 0.8, 0.45), steel, bevel=0.03)
    for k in range(4):
        im.cylinder("fan", Vector((-2.6 + k * 0.0, -0.3 - k * 0.0, 4.9)), 0.28, 0.03, glow("fan", (0.05, 0.05, 0.05), 0.0), segs=20) if k == 0 else None
    return 15.5


MODELS = {"hq": hq, "tank": tank, "truck": truck}


def render(name, out):
    scale, mid = {"hq": (14.0, 3.9), "tank": (7.6, 1.0), "truck": (8.0, 1.2)}[name]
    sc = scene(scale, mid)
    MODELS[name]()
    sc.render.filepath = os.path.join(out, f"{name}.png")
    bpy.ops.render.render(write_still=True)


def board(out, names):
    from PIL import Image, ImageDraw

    w, h = SIZE, SIZE
    sheet = Image.new("RGBA", (w * len(names), h + 60), (22, 30, 46, 255))
    d = ImageDraw.Draw(sheet)
    for i, n in enumerate(names):
        sheet.alpha_composite(Image.open(os.path.join(out, f"{n}.png")).convert("RGBA"), (i * w, 0))
        d.text((i * w + 20, h + 20), n.upper(), fill=(230, 200, 120, 255))
    sheet.convert("RGB").save(os.path.join(out, "board.png"))


def main():
    argv = sys.argv[1:]
    out = argv[0]
    names = argv[1:] or list(MODELS)
    os.makedirs(out, exist_ok=True)
    for n in names:
        render(n, out)
        print("rendered", n)
    board(out, names)


if __name__ == "__main__":
    main()
