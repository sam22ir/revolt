"""Cinematic pictures: the opening movie's shots and the title screen's key art, in the camp's own painted look but seen through a
perspective camera, lit by dawn, night and fire, and graded. Run from apps/godot:

  ~/bpyenv/bin/python tools/blender/bpy_run.py tools/blender/cine_render.py test <out.png> <cam x,y,z> <look x,y,z> <fov> [w h]

Units are painting px, as everywhere in tools/blender. A point is given as the painting px and height it shows at (Kit.ground).
"""

import math
import os
import sys
import tempfile
import time

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402


def world(px, py, z=0.0):
    return ck.Kit(1).ground(px, py, z)


def camera(s, pos, look, fov, w, h):
    """A perspective camera at `pos` looking at `look`, `fov` degrees across the picture's height."""
    cam = bpy.data.cameras.new("cine")
    cam.type, cam.clip_start, cam.clip_end = "PERSP", 5.0, 60000.0
    cam.sensor_fit = "VERTICAL"
    cam.angle_y = math.radians(fov)
    obj = bpy.data.objects.new("cine", cam)
    obj.location = pos
    obj.rotation_euler = (look - pos).to_track_quat("-Z", "Y").to_euler()
    s.collection.objects.link(obj)
    s.camera = obj
    s.render.resolution_x, s.render.resolution_y = w, h
    return obj


def render(s, scale, grade=None, gap=60.0):
    with tempfile.TemporaryDirectory() as folder:
        s.render.filepath = os.path.join(folder, "passes.exr")
        bpy.ops.render.render(write_still=True)
        return camp_ink.paint(s.render.filepath, scale, (0, 0), grade=grade, gap=gap)


class View:
    """A camera's rays, to put a world position and a direction on every pixel."""

    def __init__(self, pos, look, fov, w, h):
        self.pos, self.w, self.h = Vector(pos), w, h
        self.f = (Vector(look) - self.pos).normalized()
        self.right = self.f.cross(Vector((0, 0, 1))).normalized()
        self.up = self.right.cross(self.f)
        self.tany = math.tan(math.radians(fov) / 2)
        self.tanx = self.tany * w / h
        x = (np.arange(w) + 0.5) / w * 2 - 1
        y = 1 - (np.arange(h) + 0.5) / h * 2
        gx, gy = np.meshgrid(x * self.tanx, y * self.tany)
        f, r, u = (np.array(v, np.float32) for v in (self.f, self.right, self.up))
        # Rays with a length along the view axis of 1, so position = camera + ray * Z pass.
        self.ray = (f + gx[..., None] * r + gy[..., None] * u).astype(np.float32)
        self.dir = self.ray / np.linalg.norm(self.ray, axis=-1, keepdims=True)

    def position(self, z):
        return np.array(self.pos, np.float32) + self.ray * z[..., None]

    def screen(self, point):
        """Where a world point lands, in px (x, y); may be off the picture."""
        d = Vector(point) - self.pos
        depth = d.dot(self.f)
        return ((d.dot(self.right) / depth / self.tanx + 1) / 2 * self.w, (1 - d.dot(self.up) / depth / self.tany) / 2 * self.h)

    def toward(self, azimuth, elevation):
        """The world direction `azimuth` degrees right of the view's heading and `elevation` degrees above the horizon."""
        h = Vector((self.f.x, self.f.y, 0)).normalized()
        r = Vector((h.y, -h.x, 0))
        a, e = math.radians(azimuth), math.radians(elevation)
        return (h * math.cos(a) + r * math.sin(a)) * math.cos(e) + Vector((0, 0, math.sin(e)))


def srgb(a):
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * np.maximum(a, 1e-6) ** (1 / 2.4) - 0.055)


def mix(a, b, t):
    return a * (1 - t) + b * t


def smooth(lo, hi, v):
    return camp_ink.smooth(lo, hi, v)


def col(code):
    return np.array([int(code[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


# What a time of day is made of: where the sun (or moon) is (degrees right of the view, degrees up), its light and the light in the
# shade, the sky from the zenith down to the horizon and the sun's glow, the haze, and the grade. `lights` are points of light in the
# scene (fire, lanterns): {"at": world point, "col": colour, "power": reach in px}; `stars` is how many.
DAWN = dict(
    sun=(125, 9), sun_col=col("ffb878"), shade=col("7b789f"), top=col("4a6aa6"), mid=col("d79aa6"), low=col("ffc08a"), glow=col("ffe2b0"),
    fog=col("f0b898"), fog_far=9000.0, haze=0.5, lift=col("1c1830"), gain=col("fff0dc"), vignette=0.3, lights=[], stars=0,
)
BLUE = dict(  # the hour before: the light is blue and even, the sky pale at the horizon
    sun=(40, 12), sun_col=col("a8b4e0"), shade=col("5a638f"), top=col("1f2d5e"), mid=col("5a6c9e"), low=col("e8a889"), glow=col("ffd2a6"),
    fog=col("8e97c0"), fog_far=7000.0, haze=0.6, lift=col("141a38"), gain=col("e6eaff"), vignette=0.38, lights=[], stars=60,
)
NIGHT = dict(  # moonlight: cold and dim, the warm places are the fire and the lamps
    sun=(-20, 28), glow_k=0.14, disc=(0.9995, 0.99985), sun_col=col("7e93d6"), shade=col("2a3157"), top=col("070b1f"), mid=col("141c40"), low=col("2b3a66"), glow=col("c8d6ff"),
    fog=col("27325c"), fog_far=6500.0, haze=0.55, lift=col("04060f"), gain=col("c8d4ff"), vignette=0.5, lights=[], stars=520,
)


# sRGB of the colours that glow in the camp's models: flame, ember, the lamp's glass.
EMISSIVE = [np.array([int(c[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32) for c in ("e8a04a", "f4d27a", "e9c47a", "f6dc9a")]


def lit_grade(view, look, sun, cap):
    """The painter's colour step: the passes lit by the sun and the sky, quantised in the camp's soft bands, then misted with depth."""
    sun_np = np.array(sun, np.float32)

    def grade(p, img, tone):
        z = np.minimum(p["Depth.Z"], 1e5)
        cap["z"] = z
        n = np.dstack([p["Normal." + c] for c in "XYZ"])
        albedo = srgb(np.dstack([p["Diffuse Color." + c] for c in "RGB"]))
        ndl = n @ sun_np
        vis = np.clip(p["Diffuse Direct.G"] * math.pi / (3.0 * np.maximum(ndl, 0.05)), 0, 1)
        v = camp_ink.blur(np.where(ndl > 0.02, vis, 0.0) * smooth(0.0, 0.35, ndl), 1)
        band = smooth(0.12, 0.2, v) * 0.55 + smooth(0.45, 0.6, v) * 0.45
        ao = camp_ink.blur(p["Ambient Occlusion.G"], 2)
        sky = (0.45 + 0.55 * smooth(-0.6, 0.9, n[..., 2]))[..., None]
        ambient = (look["shade"] * sky + look["low"] * 0.12 * (1 - sky)) * (0.55 + 0.45 * smooth(0.1, 0.9, ao))[..., None]
        light = ambient + look["sun_col"] * band[..., None] * 1.15
        pos = view.position(z)
        for lamp in look["lights"]:
            to = np.array(lamp["at"], np.float32) - pos
            dist = np.linalg.norm(to, axis=-1)
            facing = np.clip((n * (to / np.maximum(dist, 1e-3)[..., None])).sum(-1), 0, 1)
            x = facing * 1.0 / (1.0 + (dist / lamp["power"]) ** 3) * 1.4
            x = camp_ink.blur(x, 1)
            band_l = smooth(0.06, 0.14, x) * 0.5 + smooth(0.24, 0.36, x) * 0.5
            light = light + lamp["col"] * band_l[..., None] * lamp.get("k", 1.0)
        # A rim of sun on edges that turn away from the camera when the sun is in front of it (people and ridges against the dawn).
        facing = np.clip(-(n * view.dir).sum(-1), 0, 1)
        rim = (1 - facing) ** 2.2 * smooth(-0.05, 0.45, view.dir @ sun_np) * look.get("rim", 0.0)
        light = light + look["sun_col"] * rim[..., None] * 1.3
        out = albedo * light * look.get("exposure", 1.0)
        # Things that give light: flames, embers, the lamp's glass.
        glow_amount = np.zeros(z.shape, np.float32)
        for code in EMISSIVE:
            glow_amount = np.maximum(glow_amount, smooth(0.09, 0.03, np.abs(albedo - code).max(-1)))
        out = mix(out, np.minimum((albedo * 1.35 + 0.12) * look.get("emit", np.ones(3, np.float32)), 1.0), glow_amount[..., None])
        # Mist: far things are paler and take the horizon's colour.
        dist = np.linalg.norm(pos - np.array(view.pos, np.float32), axis=-1)
        fog = (1 - np.exp(-dist / look["fog_far"] * 2.2)) * look["haze"]
        return mix(out, look["fog"], np.clip(fog, 0, 0.9)[..., None])
    return grade


def ridge(az, seed, base, amp):
    """A mountain skyline as a height (degrees of elevation) for each azimuth (degrees)."""
    rng = np.random.default_rng(seed)
    out = np.full_like(az, base)
    for size, a in ((38.0, 1.0), (13.0, 0.42), (4.5, 0.15), (1.6, 0.05)):
        knots = np.arange(-400, 400, size)
        out = out + np.interp(az, knots, rng.uniform(-1, 1, len(knots))) * amp * a
    return out


def sky_plate(view, look, scale):  # noqa: C901
    """The sky and the far mountains behind the picture, as an opaque image: a gradient to the sun's side, soft clouds lit from below,
    the sun's glow, and four ranges of hills, each hazier than the one before."""
    d = view.dir
    el = np.degrees(np.arcsin(np.clip(d[..., 2], -1, 1)))
    az = np.degrees(np.arctan2(d[..., 1], d[..., 0]))
    sun = np.array(view.toward(*look["sun"]), np.float32)
    near_sun = np.clip(d @ sun, -1, 1)
    h, w = el.shape
    t = smooth(0, 38, el)[..., None]
    img = mix(look["low"], mix(look["mid"], look["top"], smooth(0.35, 1.0, t)), smooth(0.0, 0.45, t))
    img = mix(img, look["glow"], (smooth(0.55, 1.0, near_sun) ** 2 * 0.55 * look.get("glow_k", 1.0))[..., None])
    lo, hi = look.get("disc", (0.985, 0.9995))
    img = mix(img, look["glow"], (smooth(lo, hi, near_sun) * 0.9)[..., None])
    # Clouds: long and flat, dark on top and gold underneath where the sun reaches them.
    def long_noise(size, seed, stretch=5):
        n = camp_ink.noise2((h, (w + stretch - 1) // stretch), size * scale / stretch, seed)
        return np.repeat(n, stretch, axis=1)[:, :w]
    cl = long_noise(150, 5) * 0.55 + long_noise(60, 6) * 0.3 + long_noise(24, 7) * 0.15 + long_noise(300, 8, 3) * 0.2
    cloud = smooth(0.12, 0.45, cl) * smooth(2, 12, el) * smooth(50, 22, el)
    under = smooth(0.0, 0.8, near_sun) * smooth(0.3, 0.1, cl)
    cloud_col = mix(look["mid"] * 0.9, look["glow"], np.clip(under + smooth(0.8, 1.0, near_sun) * 0.5, 0, 1)[..., None])
    img = mix(img, cloud_col, (cloud * (0.8 if not look["stars"] else 0.45))[..., None])
    if look["stars"]:
        rng = np.random.default_rng(11)
        sky_only = smooth(-2, 6, el)
        for i in range(look["stars"]):
            y, x = rng.integers(0, h), rng.integers(0, w)
            b = rng.uniform(0.35, 1.0) * float(smooth(4, 40, el[y, x])) * (1 - cloud[y, x] * 0.8)
            r = 1 if rng.random() < 0.85 else 2
            img[max(0, y - r + 1):y + r, max(0, x - r + 1):x + r] = mix(img[max(0, y - r + 1):y + r, max(0, x - r + 1):x + r], np.array([1, 0.96, 0.88], np.float32), b * 0.9)
        moon = smooth(0.99978, 0.99989, near_sun) if look is NIGHT or look.get('moon') else 0.0
        img = mix(img, look["glow"], (moon * sky_only)[..., None])
    # Ranges of hills, far to near: paler and bluer the farther they are.
    for i, (base, amp, depth) in enumerate(((5.5, 3.4, 0.82), (3.2, 3.8, 0.62), (0.9, 4.2, 0.42), (-1.2, 4.0, 0.22))):
        top = ridge(az, 40 + i * 11, base, amp)
        inside = el < top
        grad = np.clip((top - el) / 7.0, 0, 1)[..., None]
        body = mix(look["shade"] * 0.8, look["top"], 0.25) * (1.0 - 0.12 * grad)
        body = mix(body, look["fog"], depth)
        body = mix(body, look["sun_col"] * 0.6, (smooth(0.5, 1.0, near_sun) * 0.35 * (1 - depth))[..., None] * smooth(0, 4, top - el)[..., None])
        edge = (np.abs(el - top) < 0.12 * (1.1 - depth))[..., None]
        img = np.where(inside[..., None], np.where(edge, mix(body, look["glow"], 0.5 * (1 - depth)), body), img)
    return np.clip(img, 0, 1)


def glows(img, view, z, lamps, scale):
    """The glow round each light, where it is not hidden: a soft halo and a bright core."""
    h, w = img.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    for lamp in lamps:
        sx, sy = view.screen(lamp["at"])
        depth = (Vector(lamp["at"]) - view.pos).dot(view.f)
        if depth <= 0 or not (-w < sx < 2 * w and -h < sy < 2 * h):
            continue
        r = lamp.get("glow", 30.0) * w / (view.tanx * depth * 2)
        px, py = int(np.clip(sx, 0, w - 1)), int(np.clip(sy, 0, h - 1))
        seen = 1.0 if (0 <= sx < w and 0 <= sy < h and z[py, px] > depth - 25) else 0.0
        d = np.hypot(xx - sx, yy - sy) / max(r, 1.0)
        halo = np.exp(-d * d * 1.6) * 0.55 + np.exp(-d * 5.0) * 0.45
        img = img + lamp["col"] * (halo * lamp.get("strength", 0.7) * (0.35 + 0.65 * seen))[..., None]
        if lamp.get("core"):
            rc = lamp["core"] * w / (view.tanx * depth * 2)
            hot = smooth(1.0, 0.45, np.hypot(xx - sx, yy - sy) / max(rc, 1.0)) * seen
            img = mix(img, np.array([1.0, 0.93, 0.7], np.float32), (hot * 0.85)[..., None])
    return img


def dof(img, z, focus, spread, scale):
    """Depth of field: blur grows with the distance from `focus` (world units), up to `spread` px."""
    out = img.copy()
    blurred = [img]
    for r in (2, 4, 7, 11):
        blurred.append(np.dstack([camp_ink.blur(img[..., c], max(1, int(r * scale))) for c in range(3)]))
    amount = np.clip(np.abs(z - focus) / focus * spread, 0, len(blurred) - 1.001)
    lo = np.floor(amount).astype(np.int32)
    t = (amount - lo)[..., None]
    stack = np.stack(blurred)
    yy, xx = np.mgrid[0:z.shape[0], 0:z.shape[1]]
    return stack[lo, yy, xx] * (1 - t) + stack[np.minimum(lo + 1, len(blurred) - 1), yy, xx] * t


def god_rays(view, look, sky_mask, strength=0.5, steps=28):
    """Shafts of light from the sun's place on the picture through whatever does not block it."""
    sx, sy = view.screen(view.pos + Vector(view.toward(*look["sun"])) * 5000)
    h, w = sky_mask.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    acc = np.zeros((h, w), np.float32)
    for i in range(steps):
        f = (i + 1) / steps * 0.9
        x = np.clip((xx + (sx - xx) * f).astype(np.int32), 0, w - 1)
        y = np.clip((yy + (sy - yy) * f).astype(np.int32), 0, h - 1)
        acc += sky_mask[y, x] * (1 - i / steps) ** 1.5
    acc /= steps * 0.4
    fall = np.clip(1 - np.hypot(xx - sx, yy - sy) / (1.5 * max(w, h)), 0, 1) ** 1.3
    return acc * fall * strength


def finish(img, look, seed=1):
    """Vignette, a lifted-shadow, gold-highlight grade and a little grain."""
    h, w = img.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.hypot((xx / w - 0.5) * 1.1, (yy / h - 0.5) * 0.9)
    img = img * (1 - look["vignette"] * smooth(0.35, 0.85, r))[..., None]
    img = look["lift"] * 0.25 * (1 - img) + img * mix(np.ones(3, np.float32), look["gain"], 0.55)
    grain = np.random.default_rng(seed).normal(0, 0.012, (h, w, 1)).astype(np.float32)
    return np.clip(img + grain, 0, 1)


def scene_camp(mat, looks=None):
    import camp_houses
    cr.ground(mat)
    for name, look in (looks or {"hq": 2, "barracks": 2, "armory": 2, "watchtower": 2, "farm": 2, "hero_hall": 2}).items():
        cr.add(name, camp_houses.kit(name, look), mat)


def shot(build, look, pos, target, fov, w, h, scale, rays=0.0, focus=None, spread=2.2, anchors=None):
    """Renders the scene `build(mat)` from `pos` to `target` (world points): the finished picture, and where the named world points
    `anchors` land on it (px)."""
    s, mat = cr.setup(), cr.material()
    build(mat)
    pos, target = Vector(pos), Vector(target)
    view = View(pos, target, fov, w, h)
    camera(s, pos, target, fov, w, h)
    sun = view.toward(*look["sun"])
    for o in s.collection.objects:
        if o.type == "LIGHT":
            o.rotation_euler = Vector(sun).to_track_quat("Z", "Y").to_euler()
    cap = {}
    img, _ = render(s, scale, grade=lit_grade(view, look, sun, cap))
    z = np.where(img[..., 3] > 0.5, cap["z"], 1e5)
    back = sky_plate(view, look, scale)
    a = img[..., 3:4]
    out = img[..., :3] * a + back * (1 - a)
    if rays:
        out = out + look["glow"] * god_rays(view, look, 1 - img[..., 3], rays)[..., None] * 0.5
    out = glows(out, view, z, look["lights"], scale)
    if focus:
        out = dof(out, z, focus, spread, scale)
    found = {k: [round(v, 1) for v in view.screen(p)] for k, p in (anchors or {}).items()}
    return finish(out, look), found


def test(args):
    out = args[0]
    pos, target = [world(*[float(v) for v in a.split(",")]) for a in args[1:3]]
    fov = float(args[3])
    w, h = (int(args[4]), int(args[5])) if len(args) > 5 else (540, 960)
    look = dict({"dawn": DAWN, "blue": BLUE, "night": NIGHT}[os.environ.get("LOOK", "dawn")])
    if os.environ.get("SUN"):
        look["sun"] = tuple(float(v) for v in os.environ["SUN"].split(","))
    camp_ink.write(out, shot(scene_camp, look, pos, target, fov, w, h, w / 720.0)[0])


if __name__ == "__main__":
    t = time.time()
    args = sys.argv[sys.argv.index("--") + 1:]
    {"test": test}[args[0]](args[1:])
    print("DONE %.0fs" % (time.time() - t))
