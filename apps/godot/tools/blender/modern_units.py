"""Style board for the modern era's army and first building (era plan, batch A): stylized low poly, the game's 2:1 view
(camera 30 degrees up, 45 round, orthographic), Cycles, transparent PNGs. Run with the bpy module (pip install bpy) or Blender:

  python3 tools/blender/modern_units.py <out_dir> [name ...]          each model as <out_dir>/<name>.png
  python3 tools/blender/modern_units.py <out_dir> turn <name>         <name> in 8 directions, <out_dir>/<name>_<0..7>.png

Names: infantry, sniper, tank, truck_internal, truck_external, tank_factory. Everything is built from primitives here, so a
model changes by editing this file. No flags, emblems or real insignia (GDD section 6).
"""

import math
import os
import sys

import bpy  # noqa: I001  (bpy first: it puts bmesh and mathutils on the path)
import bmesh
from mathutils import Vector

SIZE = int(os.environ.get("SIZE", "512"))
SAMPLES = int(os.environ.get("SAMPLES", "48"))
# Ortho scale per kind, so a soldier, a tank and a building keep their sizes relative to one another inside a kind.
FRAME = {"unit": 3.2, "vehicle": 7.0, "building": 16.0}

# Palette: sand, olive and steel; the gold of the modern kit as the only accent.
SAND = (0.72, 0.60, 0.42)
OLIVE = (0.24, 0.27, 0.13)
OLIVE_DARK = (0.13, 0.15, 0.08)
KHAKI = (0.55, 0.50, 0.33)
STEEL = (0.30, 0.33, 0.36)
DARK = (0.08, 0.08, 0.08)
SKIN = (0.55, 0.38, 0.26)
CONCRETE = (0.62, 0.60, 0.56)
ROOF = (0.38, 0.42, 0.46)
GOLD = (0.85, 0.62, 0.18)
CANVAS = (0.60, 0.56, 0.40)
GLASS = (0.25, 0.38, 0.48)
WOOD = (0.50, 0.34, 0.18)


# ------------------------------------------------------------------ scene

def reset(kind):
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
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.66, 0.72, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    sc.world = world
    # The game's camera: 30 degrees above the ground, looking 45 degrees round; a 2:1 diamond on screen.
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = FRAME[kind]
    cam.rotation_euler = (math.radians(60), 0, math.radians(45))
    cam.location = cam.rotation_euler.to_matrix() @ Vector((0, 0, 40))
    cam.location.z += FRAME[kind] * 0.04
    sc.collection.objects.link(cam)
    sc.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.2
    sun.data.angle = math.radians(6)
    sun.data.color = (1.0, 0.95, 0.86)
    sun.rotation_euler = (math.radians(38), 0, math.radians(-30))
    sc.collection.objects.link(sun)
    shadow_catcher(FRAME[kind] * 3)
    return sc


def shadow_catcher(size):
    bpy.ops.mesh.primitive_plane_add(size=size)
    plane = bpy.context.active_object
    plane.is_shadow_catcher = True


def mat(name, colour, rough=0.7, metal=0.0):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*colour, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    return m


def link(obj, colour, name, rough=0.7, metal=0.0, parent=None):
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat(name, colour, rough, metal))
    for p in obj.data.polygons:
        p.use_smooth = False  # flat shading: the low-poly look
    if parent:
        obj.parent = parent
    return obj


def mesh(name, build):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    bm.to_mesh(me)
    bm.free()
    return bpy.data.objects.new(name, me)


def box(at, size, colour, cname, rot=(0, 0, 0), taper=None, parent=None, **kw):
    """A box; `taper` = (sx, sy) scales its top face, for sloped hulls and roofs."""
    def build(bm):
        bmesh.ops.create_cube(bm, size=1)
        if taper:
            for v in bm.verts:
                if v.co.z > 0:
                    v.co.x *= taper[0]
                    v.co.y *= taper[1]
    o = mesh("box", build)
    o.location, o.scale, o.rotation_euler = at, size, rot
    return link(o, colour, cname, parent=parent, **kw)


def cyl(at, radius, depth, colour, cname, rot=(0, 0, 0), segs=10, top=None, parent=None, **kw):
    o = mesh("cyl", lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=radius,
                                                     radius2=radius if top is None else top, depth=depth))
    o.location, o.rotation_euler = at, rot
    return link(o, colour, cname, parent=parent, **kw)


def ball(at, radius, colour, cname, scale=(1, 1, 1), parent=None, **kw):
    o = mesh("ball", lambda bm: bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius))
    o.location, o.scale = at, scale
    return link(o, colour, cname, parent=parent, **kw)


def root(name):
    o = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(o)
    return o


X90 = (math.radians(90), 0, 0)
Y90 = (0, math.radians(90), 0)


# ------------------------------------------------------------------ models (facing +X)

def soldier(r, kneel=False, hood=False, uniform=OLIVE):
    """A low-poly soldier standing (or kneeling) at the origin, facing +X."""
    hip = 0.42 if kneel else 0.78
    if kneel:
        box((0.05, 0.13, 0.22), (0.38, 0.15, 0.16), OLIVE_DARK, "trousers", parent=r)   # shin on the ground
        box((0.25, 0.13, 0.36), (0.14, 0.15, 0.4), OLIVE_DARK, "trousers", parent=r)    # thigh up to the knee
        box((0.12, -0.13, 0.22), (0.16, 0.15, 0.44), OLIVE_DARK, "trousers", parent=r)  # upright leg
        box((0.18, -0.13, 0.03), (0.26, 0.15, 0.08), DARK, "boots", parent=r)
    else:
        for y in (0.12, -0.12):
            box((0, y, 0.42), (0.17, 0.15, 0.72), OLIVE_DARK, "trousers", parent=r)
            box((0.04, y, 0.04), (0.26, 0.17, 0.09), DARK, "boots", parent=r)
    box((0, 0, hip + 0.3), (0.3, 0.46, 0.62), uniform, "uniform", taper=(1.0, 1.08), parent=r)
    box((-0.2, 0, hip + 0.38), (0.14, 0.34, 0.38), KHAKI, "pack", parent=r)          # backpack
    box((0.04, 0, hip + 0.06), (0.32, 0.48, 0.08), WOOD, "belt", parent=r)
    box((0.02, 0, hip + 0.68), (0.12, 0.14, 0.1), SKIN, "skin", parent=r)             # neck
    ball((0.03, 0, hip + 0.85), 0.15, SKIN, "skin", scale=(1, 0.9, 1.05), parent=r)
    if hood:
        # A ghillie hood and cape in sand and olive tatters: reads as a sniper from far away.
        ball((-0.01, 0, hip + 0.9), 0.2, KHAKI, "ghillie", scale=(1.1, 1.05, 1.0), parent=r)
        box((-0.1, 0, hip + 0.42), (0.34, 0.56, 0.7), KHAKI, "ghillie", taper=(0.7, 0.75), parent=r)
    else:
        ball((0.0, 0, hip + 0.93), 0.19, OLIVE, "helmet", scale=(1.08, 1.0, 0.62), parent=r)
        cyl((0.0, 0, hip + 0.9), 0.21, 0.03, OLIVE_DARK, "helmet_rim", segs=10, parent=r)
    # Arms reach forward to the weapon.
    for y in (0.27, -0.27):
        box((0.16, y * 0.85, hip + 0.4), (0.4, 0.12, 0.12), uniform, "uniform", rot=(0, math.radians(20), 0), parent=r)


def rifle(r, at, length, scope=False):
    x, y, z = at
    box((x + length * 0.25, y, z), (length, 0.05, 0.07), DARK, "gun", metal=0.6, rough=0.4, parent=r)
    box((x - length * 0.3, y, z - 0.03), (length * 0.3, 0.06, 0.12), WOOD, "stock", parent=r)
    if scope:
        cyl((x + length * 0.1, y, z + 0.08), 0.035, 0.32, DARK, "gun", rot=Y90, segs=8, metal=0.6, rough=0.4, parent=r)
        for dx in (-0.06, 0.06):  # bipod
            box((x + length * 0.62, y + dx, z - 0.12), (0.02, 0.02, 0.22), DARK, "gun", parent=r)


def infantry():
    r = root("infantry")
    soldier(r)
    rifle(r, (0.32, -0.12, 1.2), 0.7)
    return r


def sniper():
    r = root("sniper")
    soldier(r, kneel=True, hood=True)
    rifle(r, (0.3, -0.05, 0.84), 1.15, scope=True)
    return r


def tracks(r, length, y, height):
    box((0, y, height / 2), (length, 0.45, height), DARK, "track", rough=0.9, parent=r)
    for i in range(6):
        x = -length / 2 + 0.35 + i * (length - 0.7) / 5
        cyl((x, y + (0.24 if y > 0 else -0.24), height * 0.45), 0.2, 0.06, STEEL, "wheel", rot=X90, segs=8, metal=0.5, parent=r)


def tank():
    r = root("tank")
    tracks(r, 3.6, 0.85, 0.62)
    tracks(r, 3.6, -0.85, 0.62)
    box((0, 0, 0.72), (3.9, 2.1, 0.4), OLIVE, "hull", taper=(0.92, 0.95), parent=r)       # hull and track guards
    box((1.55, 0, 0.58), (0.7, 1.3, 0.35), OLIVE, "hull", rot=(0, math.radians(-30), 0), parent=r)  # sloped glacis
    box((-1.5, 0.55, 1.0), (0.5, 0.5, 0.2), OLIVE_DARK, "hull_dark", parent=r)           # engine deck
    box((-1.5, -0.55, 1.0), (0.5, 0.5, 0.2), OLIVE_DARK, "hull_dark", parent=r)
    box((-0.2, 0, 1.18), (1.7, 1.45, 0.5), OLIVE, "hull", taper=(0.75, 0.8), parent=r)    # turret
    cyl((-0.45, 0.35, 1.5), 0.2, 0.14, OLIVE_DARK, "hull_dark", segs=8, parent=r)        # hatch
    box((-1.15, 0, 1.2), (0.45, 1.1, 0.34), KHAKI, "stowage", parent=r)                  # stowage bin at the back
    cyl((1.55, 0, 1.2), 0.08, 2.2, STEEL, "barrel", rot=Y90, segs=8, metal=0.5, rough=0.45, parent=r)
    cyl((0.7, 0, 1.2), 0.15, 0.4, OLIVE_DARK, "hull_dark", rot=Y90, segs=8, parent=r)    # mantlet
    cyl((2.6, 0, 1.2), 0.12, 0.2, DARK, "barrel_tip", rot=Y90, segs=8, parent=r)
    cyl((-0.65, -0.35, 1.75), 0.015, 0.7, DARK, "antenna", segs=4, parent=r)
    return r


def truck_base(r, length, cab_colour):
    for x in (length / 2 - 0.55, -length / 2 + 0.8, -length / 2 + 0.25):
        for y in (0.62, -0.62):
            cyl((x, y, 0.32), 0.32, 0.22, DARK, "tyre", rot=X90, segs=10, rough=0.95, parent=r)
            cyl((x, y + (0.12 if y > 0 else -0.12), 0.32), 0.15, 0.02, STEEL, "hub", rot=X90, segs=8, parent=r)
    box((0, 0, 0.55), (length, 1.05, 0.2), DARK, "chassis", parent=r)
    cab_x = length / 2 - 0.55
    box((cab_x + 0.05, 0, 0.95), (0.95, 1.3, 0.7), cab_colour, "cab", parent=r)                   # bonnet
    box((cab_x - 0.2, 0, 1.4), (0.6, 1.3, 0.62), cab_colour, "cab", taper=(0.85, 1.0), parent=r)  # cabin
    box((cab_x + 0.06, 0, 1.45), (0.04, 1.1, 0.36), GLASS, "glass", rough=0.15, parent=r)
    box((cab_x + 0.54, 0, 0.82), (0.04, 0.9, 0.3), DARK, "grille", parent=r)
    return length / 2 - 1.05  # where the cargo bed ends at the front


def truck_internal():
    """The internal truck: small and open, moving crates from production to the stores inside the camp."""
    r = root("truck_internal")
    front = truck_base(r, 3.0, SAND)
    bed = front - (-1.5)
    centre = (front - 1.5) / 2
    box((centre, 0, 0.72), (bed, 1.25, 0.12), WOOD, "bed", parent=r)
    for y in (0.6, -0.6):
        box((centre, y, 0.9), (bed, 0.05, 0.3), WOOD, "bed", parent=r)
    for i, (dx, dy, dz) in enumerate(((-0.35, 0.28, 0), (-0.35, -0.28, 0), (0.3, 0.28, 0), (-0.35, 0.0, 0.42))):
        box((centre + dx, dy, 1.0 + dz), (0.5, 0.5, 0.42), KHAKI if i % 2 else WOOD, "crate", parent=r)
    return r


def truck_external():
    """The external truck: long and covered, gathering on the map; carries a lot, does not fight, burns oil."""
    r = root("truck_external")
    front = truck_base(r, 4.0, OLIVE)
    rear = -2.0
    bed = front - rear
    centre = (front + rear) / 2
    box((centre, 0, 0.72), (bed, 1.3, 0.12), OLIVE_DARK, "hull_dark", parent=r)
    box((centre, 0, 1.25), (bed, 1.3, 0.95), CANVAS, "canvas", rough=0.95, parent=r)          # the tarp
    cyl((centre, 0, 1.72), 0.65, bed, CANVAS, "canvas", rot=Y90, segs=12, rough=0.95, parent=r)  # rounded top
    for i in range(4):  # hoops showing through the canvas
        x = rear + 0.15 + i * (bed - 0.3) / 3
        cyl((x, 0, 1.72), 0.67, 0.06, OLIVE_DARK, "hull_dark", rot=Y90, segs=12, parent=r)
    box((rear + 0.6, 0.72, 0.75), (0.5, 0.15, 0.32), STEEL, "jerrycan", metal=0.3, parent=r)    # oil for the trip
    return r


def tank_factory(level=1):
    """The tank factory, level 1/5/10: a concrete apron, an arched hangar, then workshops and a crane as it grows."""
    r = root("tank_factory")
    size = 9.0
    box((0, 0, 0.1), (size, size, 0.2), CONCRETE, "concrete", rough=0.95, parent=r)
    for i in range(5):  # painted lane lines leading out of the door
        box((2.6 + i * 0.4, 0, 0.21), (0.2, 1.8, 0.01), GOLD, "paint", parent=r)
    hangar_len = 5.0 + (1.2 if level >= 5 else 0)
    # Arched hangar: half a cylinder lying along Y, its door facing +X.
    arch = cyl((0, 0, 0.2), 2.4, hangar_len, ROOF, "roof", rot=X90, segs=16, metal=0.4, rough=0.5, parent=r)
    arch.location = (-0.6, 0.0, 0.2)
    arch.scale = (1, 1, 1)
    box((-0.6, 0, 0.1), (5.0, hangar_len, 0.2), CONCRETE, "concrete", parent=r)  # hides the half below ground
    box((1.79, 0, 1.15), (0.06, 2.6, 1.9), OLIVE_DARK, "door", parent=r)
    for z in (0.55, 1.05, 1.55):
        box((1.83, 0, z), (0.02, 2.6, 0.05), DARK, "door_ribs", parent=r)
    box((1.75, 0, 2.2), (0.12, 3.4, 0.2), GOLD, "paint", parent=r)  # the modern kit's gold, as a lintel stripe
    # Office block at the side.
    box((-0.4, -3.3, 0.9), (2.0, 1.4, 1.4), SAND, "plaster", parent=r)
    box((-0.4, -3.3, 1.66), (2.2, 1.6, 0.12), ROOF, "roof", parent=r)
    for x in (-1.0, -0.4, 0.2):
        box((x, -2.58, 1.0), (0.32, 0.04, 0.4), GLASS, "glass", rough=0.15, parent=r)
    cyl((-2.6, 2.9, 1.8), 0.28, 3.2, STEEL, "chimney", segs=10, metal=0.3, parent=r)
    cyl((-2.6, 2.9, 3.45), 0.32, 0.12, GOLD, "paint", segs=10, parent=r)
    if level >= 5:  # a second workshop and fuel tanks
        box((-3.2, -1.0, 0.8), (1.6, 2.2, 1.2), SAND, "plaster", parent=r)
        box((-3.2, -1.0, 1.45), (1.8, 2.4, 0.12), ROOF, "roof", parent=r)
        for y in (2.8, 3.6):
            cyl((2.8, y, 0.75), 0.4, 1.1, STEEL, "tankfuel", segs=12, metal=0.4, parent=r)
    if level >= 10:  # a gantry crane over the yard and a finished tank on the apron
        for y in (-3.8, -2.0):
            box((3.2, y, 1.7), (0.18, 0.18, 3.0), GOLD, "crane", metal=0.3, parent=r)
        box((3.2, -2.9, 3.2), (0.25, 2.2, 0.25), GOLD, "crane", metal=0.3, parent=r)
        t = tank()
        t.parent = r
        t.scale = (0.75, 0.75, 0.75)
        t.location = (3.0, 1.2, 0.2)
    return r


MODELS = {
    "infantry": ("unit", infantry),
    "sniper": ("unit", sniper),
    "tank": ("vehicle", tank),
    "truck_internal": ("vehicle", truck_internal),
    "truck_external": ("vehicle", truck_external),
    "tank_factory": ("building", lambda: tank_factory(1)),
    "tank_factory_5": ("building", lambda: tank_factory(5)),
    "tank_factory_10": ("building", lambda: tank_factory(10)),
}


def render(name, out, turn=0.0):
    kind, build = MODELS[name]
    sc = reset(kind)
    r = build()
    # Units and vehicles: direction 0 faces down-left on screen; each next direction turns 45 degrees anticlockwise.
    r.rotation_euler = (0, 0, math.radians(-90 + turn) if kind != "building" else 0)
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)
    print("wrote", out)


def main(argv):
    out_dir = argv[0]
    os.makedirs(out_dir, exist_ok=True)
    if len(argv) >= 3 and argv[1] == "turn":
        for i in range(8):
            render(argv[2], os.path.join(out_dir, f"{argv[2]}_{i}.png"), i * 45.0)
        return
    for name in argv[1:] or list(MODELS):
        render(name, os.path.join(out_dir, f"{name}.png"))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(args)
