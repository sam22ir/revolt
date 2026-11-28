"""Renders the modern era's icons as small 3D models (era plan, phase 5): Cycles, studio light, transparent PNGs. Run with the bpy
module (pip install bpy) or Blender:

  python3 tools/blender/icons_modern.py <out_dir> [name ...]        each icon as <out_dir>/<name>.png, 512 px

Every model is built here from primitives, so the icons can be redrawn and changed by editing this file. No flags or emblems.
"""

import math
import os
import random
import sys

import bpy  # noqa: I001  (bpy first: it puts bmesh and mathutils on the path)
import bmesh
from mathutils import Euler, Vector

SIZE = 512
SAMPLES = int(os.environ.get("SAMPLES", "96"))


# ------------------------------------------------------------------ scene

def reset():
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
    # Standard keeps the colours as saturated as the reference icons; the lights are set so nothing clips.
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "Medium High Contrast"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.6, 0.7, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.35
    sc.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 3.0
    sc.collection.objects.link(cam)
    sc.camera = cam
    look(cam, Vector((0, -8, 3.4)), Vector((0, 0, 0)))
    light("key", Vector((-4, -5, 6)), 520, 4.0, (1.0, 0.95, 0.88))
    light("fill", Vector((5, -4, 2)), 140, 5.0, (0.8, 0.88, 1.0))
    light("rim", Vector((1, 6, 4)), 600, 3.0, (1.0, 1.0, 1.0))
    return sc


def look(obj, at, target):
    obj.location = at
    obj.rotation_euler = (target - at).to_track_quat("-Z", "Y").to_euler()


def light(name, at, power, size, colour):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = power
    data.size = size
    data.color = colour
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    look(obj, at, Vector((0, 0, 0.3)))


def mat(name, colour, rough=0.45, metal=0.0, coat=0.0, wave=None, noise=None):
    """A Principled material. `wave` = (scale, dark colour) adds wood-like bands; `noise` = (scale, dark colour) mottles it."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Coat Weight"].default_value = coat
    rgb = (*colour, 1)
    if wave or noise:
        tex = nt.nodes.new("ShaderNodeTexWave" if wave else "ShaderNodeTexNoise")
        scale, dark = wave or noise
        tex.inputs["Scale"].default_value = scale
        if wave:
            tex.inputs["Distortion"].default_value = 1.5
            tex.inputs["Detail"].default_value = 2
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (*dark, 1)
        ramp.color_ramp.elements[1].color = rgb
        nt.links.new(tex.outputs["Fac"], ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = rgb
    return m


def put(obj, material=None, smooth=True, bevel=0.0):
    bpy.context.scene.collection.objects.link(obj) if obj.name not in bpy.context.scene.collection.objects else None
    if material:
        obj.data.materials.append(material)
    if bevel:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 3
        mod.limit_method = "ANGLE"
    if smooth and obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = True
    return obj


def mesh_from(name, build):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    bm.to_mesh(me)
    bm.free()
    return bpy.data.objects.new(name, me)


def sphere(name, at, scale, material, rot=(0, 0, 0), segs=32):
    o = mesh_from(name, lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=segs // 2, radius=1))
    o.location, o.scale, o.rotation_euler = at, scale, rot
    return put(o, material)


def box(name, at, size, material, rot=(0, 0, 0), bevel=0.04):
    o = mesh_from(name, lambda bm: bmesh.ops.create_cube(bm, size=1))
    o.location, o.scale, o.rotation_euler = at, size, rot
    return put(o, material, smooth=False, bevel=bevel / max(min(size), 1e-3))


def cylinder(name, at, radius, depth, material, rot=(0, 0, 0), segs=32, bevel=0.0, cone_top=None):
    r2 = radius if cone_top is None else cone_top
    o = mesh_from(name, lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=radius, radius2=r2, depth=depth))
    o.location, o.rotation_euler = at, rot
    return put(o, material, smooth=True, bevel=bevel)


def torus(name, at, major, minor, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=at, rotation=rot, major_segments=48, minor_segments=16)
    o = bpy.context.active_object
    return put(o, material)


# ------------------------------------------------------------------ icons

def wheat():
    gold = mat("gold", (1.0, 0.7, 0.16), 0.45, noise=(14, (0.78, 0.45, 0.08)))
    stalk = mat("stalk", (0.92, 0.7, 0.26), 0.5)
    band = mat("band", (0.7, 0.1, 0.06), 0.4, coat=0.5)
    for i, lean in enumerate((-0.5, -0.25, 0.0, 0.25, 0.5)):
        rot = Euler((0, lean, 0))
        base = Vector((lean * 0.25, 0.1 - abs(lean) * 0.2, -1.35))
        up = Vector((0, 0, 1))
        up.rotate(rot)
        length = 1.25 - abs(lean) * 0.25
        top = base + up * length
        cylinder(f"s{i}", (base + top) / 2, 0.045, length, stalk, rot=rot, segs=12)
        # The ear: two rows of plump grains up the top, each with an awn.
        for k in range(8):
            t = 0.06 + k * 0.14
            at = top + up * t
            size = 0.16 * (1 - k * 0.07)
            for side in (-1, 1):
                tilt = Euler((0, lean + side * 0.5, 0))
                off = Vector((side * 0.085, 0, 0))
                off.rotate(Euler((0, lean, 0)))
                sphere(f"g{i}{k}{side}", at + off, (size * 0.62, size * 0.55, size), gold, rot=tilt, segs=20)
                awn = Vector((0, 0, 1))
                awn.rotate(tilt)
                cylinder(f"a{i}{k}{side}", at + off + awn * (size + 0.16), 0.01, 0.32, stalk, rot=tilt, segs=6)
        sphere(f"tip{i}", top + up * 1.16, (0.08, 0.08, 0.14), gold, rot=rot, segs=20)
    cylinder("band", Vector((0, 0.06, -0.85)), 0.2, 0.2, band, rot=(math.radians(-8), 0, 0), segs=32, bevel=0.03)
    bpy.context.scene.camera.data.ortho_scale = 3.5


def water():
    blue = mat("blue", (0.02, 0.36, 0.98), 0.05, coat=1.0)
    def drop(at, s):
        def build(bm):
            bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=32, radius=1)
            for v in bm.verts:
                if v.co.z > 0:
                    k = (1 - v.co.z) ** 1.15
                    v.co.x *= k
                    v.co.y *= k
                    v.co.z *= 1.75
        o = mesh_from("drop", build)
        o.location, o.scale = at, (s, s, s)
        put(o, blue)
    drop(Vector((-0.1, 0, -0.25)), 0.85)
    drop(Vector((0.85, -0.2, -0.95)), 0.22)
    drop(Vector((-0.95, -0.1, -0.85)), 0.16)


def crates():
    wood = mat("wood", (0.33, 0.42, 0.1), 0.5, wave=(1.6, (0.2, 0.26, 0.06)))
    steel = mat("steel", (0.3, 0.32, 0.34), 0.3, metal=1.0)
    dark = mat("slot", (0.06, 0.07, 0.04), 0.8)

    def crate(at, s, yaw):
        box("c", at, (s, s, s * 0.8), wood, rot=(0, 0, yaw), bevel=0.03)
        rot = Euler((0, 0, yaw))
        for dx in (-1, 1):
            for dz in (-1, 1):
                off = Vector((dx * (s / 2 - 0.06), -s / 2 + 0.06, dz * (s * 0.4 - 0.06)))
                off.rotate(rot)
                box("k", at + off, (0.2, 0.2, 0.2), steel, rot=(0, 0, yaw), bevel=0.025)
        for dz in (-0.18, 0.18):
            off = Vector((0, -s / 2 - 0.005, dz * s))
            off.rotate(rot)
            box("p", at + off, (s * 0.92, 0.01, 0.025), dark, rot=(0, 0, yaw), bevel=0.0)
        off = Vector((0, -s / 2 - 0.01, 0))
        off.rotate(rot)
        box("h", at + off, (s * 0.34, 0.04, 0.09), steel, rot=(0, 0, yaw), bevel=0.015)
    crate(Vector((-0.55, 0.1, -0.75)), 1.15, math.radians(-12))
    crate(Vector((0.65, 0.2, -0.85)), 0.95, math.radians(14))
    crate(Vector((-0.2, 0.15, 0.25)), 1.0, math.radians(6))
    bpy.context.scene.camera.data.ortho_scale = 3.3


def population():
    skins = [(0.72, 0.5, 0.35), (0.55, 0.36, 0.24), (0.8, 0.6, 0.45)]
    shirts = [(0.05, 0.3, 0.85), (0.05, 0.55, 0.25), (0.85, 0.15, 0.08)]
    eye = mat("eye", (0.03, 0.02, 0.02), 0.3)
    hair = mat("hair", (0.06, 0.04, 0.03), 0.5)
    for i, (x, y, s) in enumerate(((-0.75, 0.6, 0.85), (0.75, 0.6, 0.85), (0.0, -0.2, 1.0))):
        body = mat(f"shirt{i}", shirts[i], 0.6)
        skin = mat(f"skin{i}", skins[i], 0.45)
        sphere("b", Vector((x, y, -0.95 * s - 0.25)), (0.62 * s, 0.45 * s, 0.75 * s), body)
        sphere("n", Vector((x, y, -0.2 * s - 0.25)), (0.14 * s, 0.14 * s, 0.14 * s), skin)
        sphere("h", Vector((x, y, 0.18 * s - 0.25)), (0.36 * s, 0.36 * s, 0.4 * s), skin)
        sphere("hr", Vector((x, y + 0.04, 0.3 * s - 0.25)), (0.375 * s, 0.37 * s, 0.32 * s), hair)
        for ex in (-0.13, 0.13):
            sphere("e", Vector((x + ex * s, y - 0.33 * s, 0.14 * s - 0.25)), (0.045 * s, 0.03 * s, 0.06 * s), eye, segs=12)
    bpy.context.scene.camera.data.ortho_scale = 3.4
    bpy.context.scene.camera.location.z -= 0.3


def map_picture(path):
    """The map printed on the folds: land, a river, roads and a dashed route to a red cross. Drawn with Pillow, 768 x 512."""
    from PIL import Image, ImageDraw, ImageFilter
    w, h = 768, 512
    img = Image.new("RGB", (w, h), (236, 220, 170))
    d = ImageDraw.Draw(img)
    rng = random.Random(7)
    for _ in range(14):
        x, y, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(40, 110)
        d.ellipse((x - r, y - r * 0.7, x + r, y + r * 0.7), fill=(118, 172, 82))
    img = img.filter(ImageFilter.GaussianBlur(10))
    d = ImageDraw.Draw(img)
    river = [(x, 330 + 70 * math.sin(x / 110) + 30 * math.sin(x / 37)) for x in range(-10, w + 20, 10)]
    d.line(river, fill=(40, 120, 220), width=22, joint="curve")
    d.line(river, fill=(110, 180, 245), width=8, joint="curve")
    for pts in ([(0, 120), (250, 160), (420, 90), (768, 140)], [(300, 0), (330, 200), (280, 512)]):
        d.line(pts, fill=(140, 95, 50), width=9, joint="curve")
        d.line(pts, fill=(235, 205, 150), width=3, joint="curve")
    route = [(90, 440), (200, 360), (330, 300), (470, 250), (600, 170)]
    for (x1, y1), (x2, y2) in zip(route, route[1:]):
        for t in range(0, 10, 2):
            a, b = t / 10, (t + 1) / 10
            d.line((x1 + (x2 - x1) * a, y1 + (y2 - y1) * a, x1 + (x2 - x1) * b, y1 + (y2 - y1) * b), fill=(200, 30, 25), width=8)
    d.line((585, 150, 625, 190), fill=(200, 30, 25), width=12)
    d.line((625, 150, 585, 190), fill=(200, 30, 25), width=12)
    d.rectangle((0, 0, w - 1, h - 1), outline=(150, 110, 60), width=10)
    img.save(path)
    return path


def map_tab():
    import tempfile
    picture = bpy.data.images.load(map_picture(os.path.join(tempfile.gettempdir(), "icon-map.png")))
    paper = bpy.data.materials.new("map")
    paper.use_nodes = True
    nt = paper.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.75
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = picture
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    # Three folds in a zigzag, each showing its third of the picture.
    w, h, n = 0.95, 1.9, 3
    at = Vector((-w * n * 0.94 / 2, 0, 0))
    for i in range(n):
        yaw = math.radians(-22 if i % 2 == 0 else 22)
        step = Vector((math.cos(yaw) * w, math.sin(yaw) * w, 0))
        a, b = at.copy(), at + step

        def build(bm, a=a, b=b, i=i):
            uv = bm.loops.layers.uv.new()
            vs = [bm.verts.new((a.x, a.y, -h / 2 - 0.3)), bm.verts.new((b.x, b.y, -h / 2 - 0.3)),
                  bm.verts.new((b.x, b.y, h / 2 - 0.3)), bm.verts.new((a.x, a.y, h / 2 - 0.3))]
            f = bm.faces.new(vs)
            for loop, (u, v) in zip(f.loops, ((i / n, 0), ((i + 1) / n, 0), ((i + 1) / n, 1), (i / n, 1))):
                loop[uv].uv = (u, v)
        o = mesh_from(f"fold{i}", build)
        sol = o.modifiers.new("thick", "SOLIDIFY")
        sol.thickness = 0.03
        put(o, paper, smooth=False)
        at = b
    red = mat("pin", (0.85, 0.08, 0.06), 0.2, coat=1.0)
    white = mat("pinw", (1, 1, 1), 0.3)
    cylinder("pinb", Vector((0.05, -0.35, 0.35)), 0.3, 0.75, red, rot=(math.radians(180), 0, 0), segs=48, cone_top=0.02)
    sphere("pinh", Vector((0.05, -0.35, 0.78)), (0.36, 0.36, 0.36), red)
    sphere("pinc", Vector((0.05, -0.62, 0.82)), (0.13, 0.08, 0.13), white)


def heroes():
    gold = mat("gold", (1.0, 0.72, 0.25), 0.22, metal=1.0)
    enamel = mat("enamel", (0.1, 0.25, 0.65), 0.15, coat=1.0)
    red = mat("ribbon", (0.72, 0.1, 0.08), 0.55)
    navy = mat("ribbon2", (0.08, 0.14, 0.32), 0.55)

    def star(name, r1, r2, depth, at, material):
        def build(bm):
            pts = []
            for k in range(10):
                a = math.pi / 2 + k * math.pi / 5
                r = r1 if k % 2 == 0 else r2
                pts.append(bm.verts.new((r * math.cos(a), r * math.sin(a), 0)))
            centre = bm.verts.new((0, 0, depth))
            back = bm.verts.new((0, 0, -depth * 0.3))
            for k in range(10):
                bm.faces.new((pts[k], pts[(k + 1) % 10], centre))
                bm.faces.new((pts[(k + 1) % 10], pts[k], back))
        o = mesh_from(name, build)
        o.location = at
        o.rotation_euler = (math.radians(90), 0, 0)
        return put(o, material, smooth=False)
    # The ribbon behind, in two tails.
    for side, m in ((-1, red), (1, navy)):
        box("t", Vector((side * 0.38, 0.3, -0.7)), (0.5, 0.05, 1.4), m, rot=(0, side * math.radians(-20), 0), bevel=0.01)
    cylinder("disc", Vector((0, 0.05, 0.1)), 0.95, 0.14, gold, rot=(math.radians(90), 0, 0), segs=64, bevel=0.03)
    cylinder("en", Vector((0, -0.03, 0.1)), 0.8, 0.06, enamel, rot=(math.radians(90), 0, 0), segs=64)
    star("star", 0.72, 0.3, 0.16, Vector((0, -0.08, 0.1)), gold)


def finish(path, out_size=256):
    """A game icon's edge: a dark outline round the shape and a soft shadow under it, then scaled down (sharper than rendering small)."""
    from PIL import Image, ImageFilter
    img = Image.open(path).convert("RGBA")
    alpha = img.getchannel("A")
    ring = alpha.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(1.2))
    outline = Image.new("RGBA", img.size, (5, 8, 15, 255))
    outline.putalpha(ring.point(lambda v: min(255, int(v * 1.6))))
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 255))
    shadow.putalpha(alpha.filter(ImageFilter.GaussianBlur(10)).point(lambda v: int(v * 0.55)))
    canvas = Image.new("RGBA", img.size, (0, 0, 0, 0))
    canvas.alpha_composite(shadow, (0, 10))
    canvas.alpha_composite(outline)
    canvas.alpha_composite(img)
    canvas.resize((out_size, out_size), Image.LANCZOS).save(path)


ICONS = {"wheat": wheat, "water": water, "crates": crates, "population": population, "map": map_tab, "heroes": heroes}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    out = argv[0]
    names = argv[1:] or list(ICONS)
    os.makedirs(out, exist_ok=True)
    for name in names:
        sc = reset()
        ICONS[name]()
        sc.render.filepath = os.path.join(out, f"{name}.png")
        bpy.ops.render.render(write_still=True)
        finish(sc.render.filepath)
        print("rendered", name)


if __name__ == "__main__":
    main()
