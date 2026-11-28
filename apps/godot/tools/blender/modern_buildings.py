"""The modern era's buildings, at the detail of Samir's reference base (era plan, batch A): stone, gold trim, blue glass,
lit windows, warm low sun, the game's 2:1 view (camera 30 degrees up, 45 round, orthographic), transparent PNGs.
Run with the bpy module (pip install bpy) or Blender:

  python3 tools/blender/modern_buildings.py <out_dir> [name[:level] ...]     <out_dir>/<name>_<level>.png

Names: hq. Levels 1, 5 and 10 (the three looks the plan asks for). The entrance faces +X: bottom right on screen.
Everything is built from primitives here, so the building changes by editing this file. No flags or emblems (GDD section 6).
"""

import math
import os
import random
import sys

import bpy  # noqa: I001  (bpy first: it puts bmesh and mathutils on the path)
import bmesh
from mathutils import Vector

SIZE = int(os.environ.get("SIZE", "1024"))
SAMPLES = int(os.environ.get("SAMPLES", "96"))
FRAME = 19.0  # ortho scale: a 3x3 building's plot and its tallest tower fit with a little air

STONE = (0.74, 0.60, 0.44)
STONE_DARK = (0.55, 0.47, 0.37)
TRIM = (0.86, 0.78, 0.62)
GOLD = (0.95, 0.66, 0.16)
GLASS = (0.10, 0.30, 0.75)
GLASS_DARK = (0.05, 0.12, 0.30)
BLUE = (0.10, 0.28, 0.72)
WARM = (1.0, 0.72, 0.35)
PAVING = (0.60, 0.57, 0.52)
PAVING_DARK = (0.50, 0.49, 0.47)
ASPHALT = (0.22, 0.23, 0.25)
GRASS = (0.30, 0.48, 0.16)
LEAF = (0.18, 0.38, 0.12)
BARK = (0.35, 0.24, 0.14)
METAL = (0.70, 0.72, 0.75)
DARK = (0.10, 0.10, 0.11)
ROOF = (0.30, 0.32, 0.35)


# ------------------------------------------------------------------ scene

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()  # the reset removed the materials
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
    sc.view_settings.exposure = -0.55
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.68, 0.90, 1)  # blue sky fill in the shadows
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.45
    sc.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = FRAME
    cam.rotation_euler = (math.radians(60), 0, math.radians(45))
    cam.location = cam.rotation_euler.to_matrix() @ Vector((0, 0, 60))
    cam.location.z += 2.2  # lift the frame a little: the towers rise above the plot's centre
    sc.collection.objects.link(cam)
    sc.camera = cam
    # Warm late-afternoon sun from the back left, like the reference: lit roofs, long soft shadows towards the viewer's right.
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.4
    sun.data.angle = math.radians(4)
    sun.data.color = (1.0, 0.88, 0.70)
    sun.rotation_euler = (math.radians(52), 0, math.radians(-75))
    sc.collection.objects.link(sun)
    if os.environ.get("NOSHADOW"):  # a mask of the building alone, to cut a repainted picture out
        return sc
    bpy.ops.mesh.primitive_plane_add(size=FRAME * 3)
    bpy.context.active_object.is_shadow_catcher = True
    return sc


_mats = {}


def mat(colour, rough=0.6, metal=0.0, emit=0.0):
    key = (colour, rough, metal, emit)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("m%d" % len(_mats))
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*colour, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*colour, 1)
        bsdf.inputs["Emission Strength"].default_value = emit
    _mats[key] = m
    return m


def obj_from(build):
    me = bpy.data.meshes.new("m")
    bm = bmesh.new()
    build(bm)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("o", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def finish(o, material, bevel=0.0, smooth=False):
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = smooth
    if bevel:
        mod = o.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
        mod.harden_normals = False
    return o


def box(cx, cy, z0, sx, sy, sz, material, bevel=0.03, rot=0.0):
    """A box standing on z0, centred on (cx, cy)."""
    def build(bm):  # the size goes into the mesh, so the bevel stays the same width on every side
        bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    o = obj_from(build)
    o.location = (cx, cy, z0 + sz / 2)
    o.rotation_euler = (0, 0, rot)
    return finish(o, material, bevel=min(bevel, min(sx, sy, sz) * 0.3))


def cyl(cx, cy, z0, r, h, material, segs=24, top=None, rot=(0, 0, 0), smooth=True):
    o = obj_from(lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r,
                                                  radius2=r if top is None else top, depth=h))
    o.location = (cx, cy, z0 + h / 2)
    o.rotation_euler = rot
    return finish(o, material, smooth=smooth)


def dome(cx, cy, z0, r, material, squash=1.0):
    def build(bm):
        bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=r)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -1e-4], context="VERTS")
    o = obj_from(build)
    o.location = (cx, cy, z0)
    o.scale = (1, 1, squash)
    return finish(o, material, smooth=True)


# ------------------------------------------------------------------ architecture

class Block:
    """A storeyed block: walls, a cornice, a parapet, and windows on the two faces the camera sees (+X and -Y)."""

    def __init__(self, cx, cy, z0, sx, sy, floors, wall=STONE, storey=1.05, glass_faces=(), lit=0.35, seed=1):
        self.cx, self.cy, self.z0, self.sx, self.sy = cx, cy, z0, sx, sy
        self.h = floors * storey + 0.3
        self.top = z0 + self.h
        rng = random.Random(seed)
        box(cx, cy, z0, sx, sy, self.h, mat(wall, 0.75))
        box(cx, cy, z0, sx + 0.12, sy + 0.12, 0.35, mat(STONE_DARK, 0.8))          # plinth
        box(cx, cy, self.top - 0.05, sx + 0.3, sy + 0.3, 0.22, mat(TRIM, 0.6))     # cornice
        box(cx, cy, self.top + 0.17, sx + 0.12, sy + 0.12, 0.08, mat(GOLD, 0.3, 0.8))  # gold line
        box(cx, cy, self.top + 0.25, sx, sy, 0.25, mat(wall, 0.75))                 # parapet
        box(cx, cy, self.top + 0.2, sx - 0.3, sy - 0.3, 0.1, mat(ROOF, 0.9))        # roof deck
        for face in ("+x", "-y", "-x", "+y"):
            if face in glass_faces:
                self.curtain(face)
            else:
                self.windows(face, floors, storey, rng, lit)

    def face_frame(self, face):
        """(centre of the face, its along-axis, width)."""
        if face == "+x":
            return Vector((self.cx + self.sx / 2, self.cy, 0)), Vector((0, 1, 0)), Vector((1, 0, 0)), self.sy
        if face == "-x":
            return Vector((self.cx - self.sx / 2, self.cy, 0)), Vector((0, 1, 0)), Vector((-1, 0, 0)), self.sy
        if face == "+y":
            return Vector((self.cx, self.cy + self.sy / 2, 0)), Vector((1, 0, 0)), Vector((0, 1, 0)), self.sx
        return Vector((self.cx, self.cy - self.sy / 2, 0)), Vector((1, 0, 0)), Vector((0, -1, 0)), self.sx

    def windows(self, face, floors, storey, rng, lit):
        centre, along, out, width = self.face_frame(face)
        cols = max(1, int(width / 0.9))
        step = width / cols
        for c in range(cols + 1):  # pilasters between the window columns
            p = centre + along * (-width / 2 + step * c) + out * 0.05
            px, py = (0.1, 0.16) if abs(out.x) > 0 else (0.16, 0.1)
            box(p.x, p.y, self.z0 + 0.35, px, py, self.h - 0.4, mat(TRIM, 0.65), bevel=0)
        for f in range(floors):
            z = self.z0 + 0.45 + f * storey
            for c in range(cols):
                t = -width / 2 + step * (c + 0.5)
                p = centre + along * t + out * 0.02
                warm = rng.random() < lit
                m = mat(WARM, 0.3, emit=2.5) if warm else mat(GLASS_DARK, 0.15, 0.3)
                w, d = step * 0.5, 0.06
                sx, sy = (d, w) if abs(out.x) > 0 else (w, d)
                box(p.x, p.y, z, sx, sy, storey * 0.55, m, bevel=0)
                # sill and lintel in light stone
                lx, ly = (0.14, w + 0.12) if abs(out.x) > 0 else (w + 0.12, 0.14)
                box(p.x, p.y, z - 0.06, lx, ly, 0.07, mat(TRIM, 0.6), bevel=0)
                box(p.x, p.y, z + storey * 0.55, lx, ly, 0.09, mat(TRIM, 0.6), bevel=0)

    def curtain(self, face):
        """A blue glass curtain wall with gold mullions, the reference's signature."""
        centre, along, out, width = self.face_frame(face)
        z0, h = self.z0 + 0.4, self.h - 0.6
        p = centre + out * 0.04
        sx, sy = (0.08, width - 0.5) if abs(out.x) > 0 else (width - 0.5, 0.08)
        box(p.x, p.y, z0, sx, sy, h, mat(GLASS, 0.08, 0.6), bevel=0)
        n = max(2, int((width - 0.5) / 0.7))
        for i in range(n + 1):
            t = -(width - 0.5) / 2 + i * (width - 0.5) / n
            q = centre + along * t + out * 0.08
            mx, my = (0.06, 0.06)
            box(q.x, q.y, z0, mx, my, h, mat(GOLD, 0.35, 0.8), bevel=0)
        for k in range(int(h / 1.05) + 1):
            q = centre + out * 0.08
            bx, by = (0.06, width - 0.5) if abs(out.x) > 0 else (width - 0.5, 0.06)
            box(q.x, q.y, z0 + k * 1.05, bx, by, 0.05, mat(GOLD, 0.35, 0.8), bevel=0)


def tree(x, y, s=1.0, seed=0):
    rng = random.Random(seed)
    cyl(x, y, 0.25, 0.08 * s, 0.6 * s, mat(BARK, 0.9), segs=8)
    for i in range(3):
        dx, dy = rng.uniform(-0.15, 0.15) * s, rng.uniform(-0.15, 0.15) * s
        o = obj_from(lambda bm: bmesh.ops.create_icosphere(bm, subdivisions=2, radius=(0.45 - i * 0.08) * s))
        o.location = (x + dx, y + dy, 0.25 + (0.75 + i * 0.3) * s)
        finish(o, mat(tuple(c * rng.uniform(0.85, 1.15) for c in LEAF), 0.85))


def lamp(x, y):
    cyl(x, y, 0.25, 0.04, 1.2, mat(DARK, 0.4, 0.6), segs=8)
    o = obj_from(lambda bm: bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.1))
    o.location = (x, y, 1.5)
    finish(o, mat(WARM, 0.3, emit=6.0))


def stairs(x0, cy, width, steps, rise, run, material):
    for i in range(steps):
        box(x0 + (steps - i) * run / 2, cy, 0.25, (steps - i) * run, width, rise * (i + 1), material, bevel=0)


def satellite_dish(x, y, z, r):
    cyl(x, y, z, 0.12, 0.6, mat(METAL, 0.4, 0.7), segs=10)
    def build(bm):
        bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=14, radius=r)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > -r * 0.45], context="VERTS")
    o = obj_from(build)
    o.location = (x, y, z + 0.6 + r * 0.95)
    o.rotation_euler = (math.radians(50), 0, math.radians(45))  # the bowl opens towards the camera
    finish(o, mat((0.95, 0.95, 0.93), 0.35), smooth=True)
    o.modifiers.new("shell", "SOLIDIFY").thickness = 0.06
    feed = o.location + o.rotation_euler.to_matrix() @ Vector((0, 0, r * 0.2))
    cyl(feed.x, feed.y, feed.z - r * 0.4, 0.04, r * 0.8, mat(DARK, 0.5), segs=6, rot=(math.radians(50), 0, math.radians(45)))


def plot(half):
    """The paved plaza with lawns, a road edge and trees at the corners."""
    box(0, 0, 0, half * 2 + 0.6, half * 2 + 0.6, 0.12, mat(ASPHALT, 0.9), bevel=0)
    box(0, 0, 0.12, half * 2, half * 2, 0.13, mat(PAVING, 0.85), bevel=0.02)
    for i in range(-int(half), int(half) + 1):  # paving joints on the two faces in view
        box(i * 1.0, 0, 0.25, 0.03, half * 2, 0.005, mat(PAVING_DARK, 0.9), bevel=0)
    for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1)):
        box(sx * (half - 1.3), sy * (half - 1.3), 0.25, 2.2, 2.2, 0.08, mat(GRASS, 0.9), bevel=0)
        tree(sx * (half - 1.3), sy * (half - 1.3), 1.0, seed=sx * 3 + sy)
        tree(sx * (half - 0.9), sy * (half - 2.0), 0.7, seed=sx * 5 + sy * 7)
    for t in (-1, 1):  # hedges and flower beds along the two edges in view
        for k in (-1, 1):
            box(half - 0.35, k * (half - 4.3), 0.25, 0.4, 3.4, 0.35, mat(LEAF, 0.9), bevel=0.05)
            box(k * (half - 4.3), -(half - 0.35), 0.25, 3.4, 0.4, 0.35, mat(LEAF, 0.9), bevel=0.05)
        break
    rng = random.Random(4)
    for i in range(12):  # flowers in the hedges
        o = obj_from(lambda bm: bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.09))
        y = rng.uniform(-half + 2.6, half - 2.6)
        o.location = (half - 0.35, y if abs(y) > 2.6 else y + 3, 0.62)
        finish(o, mat(rng.choice([(0.9, 0.2, 0.2), (0.95, 0.8, 0.2), (0.95, 0.95, 0.9)]), 0.6))


def hq(level):
    """The main building. Level 1: a two-storey hall with a portico. Level 5: wings and glass side towers.
    Level 10: a central tower with a satellite dish and a blue dome, as in the reference."""
    half = 7.5
    plot(half)
    # The approach: a path and stairs up to the portico on +X.
    box(half - 1.2, 0, 0.25, 2.4, 2.8, 0.02, mat(PAVING_DARK, 0.8), bevel=0)
    for y in (-1.8, 1.8):
        lamp(half - 0.8, y)
    if level >= 5:
        main = Block(-1.2, 0, 0.25, 6.0, 7.0, 4, seed=2, lit=0.4)
        for side in (-1, 1):
            Block(0.9, side * 4.3, 0.25, 2.8, 2.6, 6, glass_faces=("+x", "-y" if side < 0 else "+y"), seed=3 + side)
            box(0.9 + 1.42, side * 4.3, 2.0, 0.05, 0.7, 3.5, mat(BLUE, 0.6), bevel=0)  # plain blue banner, no emblem
            box(0.9 + 1.43, side * 4.3, 5.4, 0.06, 0.8, 0.1, mat(GOLD, 0.3, 0.8), bevel=0)
    else:
        main = Block(-1.0, 0, 0.25, 5.0, 6.0, 2, seed=2, lit=0.4)
    # Front wing with the entrance.
    wing_x = main.cx + main.sx / 2 + 1.1
    front = Block(wing_x, 0, 0.25, 2.2, 4.4, 2, glass_faces=("+x",), seed=7)
    # Portico: columns, a pediment slab, gold lettering band (blank), stairs.
    px = wing_x + 1.1 + 0.55
    box(px, 0, 0.25, 1.1, 3.6, 0.3, mat(TRIM, 0.6))
    for y in (-1.5, -0.5, 0.5, 1.5):
        cyl(px + 0.3, y, 0.55, 0.14, 2.0, mat(TRIM, 0.5), segs=14)
    box(px, 0, 2.55, 1.3, 3.9, 0.35, mat(TRIM, 0.6))
    box(px + 0.66, 0, 2.62, 0.03, 2.0, 0.2, mat(GOLD, 0.3, 0.8), bevel=0)
    box(px - 0.3, 0, 0.55, 0.05, 1.2, 1.5, mat(WARM, 0.3, emit=3.0), bevel=0)  # lit doorway
    stairs(px + 0.55, 0, 3.4, 4, 0.075, 0.25, mat(TRIM, 0.7))
    if level >= 10:
        tower = Block(main.cx - 0.4, 0, main.top + 0.5, 3.2, 3.4, 3, glass_faces=("+x",), seed=11, lit=0.5)
        satellite_dish(tower.cx - 0.3, tower.cy, tower.top + 0.45, 1.7)
        cyl(tower.cx + 1.1, tower.cy - 1.2, tower.top + 0.45, 0.03, 2.0, mat(DARK, 0.4, 0.6), segs=6)  # antenna mast
        # The right tower (+Y on screen right) gets the blue dome with a gold finial.
        tz = 0.25 + 6 * 1.05 + 0.3 + 0.5
        cyl(0.9, 4.3, tz, 1.0, 0.3, mat(TRIM, 0.6), segs=24)
        dome(0.9, 4.3, tz + 0.3, 0.95, mat(BLUE, 0.25, 0.4), squash=1.2)
        cyl(0.9, 4.3, tz + 1.4, 0.06, 0.6, mat(GOLD, 0.3, 0.9), segs=8)
    # Rooftop clutter: AC units and vents on the main block.
    rng = random.Random(level)
    for _ in range(4 if level < 10 else 3):
        x = main.cx + rng.uniform(-main.sx / 2 + 0.8, main.sx / 2 - 0.8)
        y = main.cy + rng.uniform(-main.sy / 2 + 0.8, main.sy / 2 - 0.8)
        if level >= 10 and abs(y) < 2.2:
            continue
        box(x, y, main.top + 0.25, 0.7, 0.5, 0.4, mat(METAL, 0.5, 0.4), bevel=0.02)


BUILDINGS = {"hq": hq}


def render(name, level, out):
    sc = reset()
    BUILDINGS[name](level)
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)
    print("wrote", out)


def main(argv):
    out_dir = argv[0]
    os.makedirs(out_dir, exist_ok=True)
    for spec in argv[1:] or ["hq:1", "hq:5", "hq:10"]:
        name, _, level = spec.partition(":")
        for lv in ([int(level)] if level else [1, 5, 10]):
            render(name, lv, os.path.join(out_dir, f"{name}_{lv}.png"))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
