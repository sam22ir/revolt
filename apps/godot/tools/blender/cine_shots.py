"""The opening movie's shots and the title screen's key art, built on the camp's own models. Run from apps/godot:

  ~/bpyenv/bin/python tools/blender/bpy_run.py tools/blender/cine_shots.py draft <shot ...>   540 x 960 looks in /tmp-like scratch
  ~/bpyenv/bin/python tools/blender/bpy_run.py tools/blender/cine_shots.py final [shot ...]    art/cinematic/<shot>.webp, data/cinematic-art.json

A shot is a plate a little larger than the screen (so the game can move the camera over it) and the places on it the game puts
smoke, embers and light on (anchors, in plate px). The story is in docs/GDD.md 4.12.
"""

import json
import math
import os
import sys
import time

import bpy  # noqa: F401  (mathutils comes with it)
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import camp_figures as cf  # noqa: E402
import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402
import camp_still as cs  # noqa: E402
import cine_render as cine  # noqa: E402
import guide_pieces as gp  # noqa: E402

PLATE = (1296, 2304)  # the plate: the 1080 x 1920 screen and a tenth of margin each side
DRAFT = (540, 960)
HQ, YARD = 305.0, 0.0
FLAG = ck.rgb("b8412f")


def col_(code):
    return cine.col(code)


def at(px, py, z=0.0):
    return cine.world(px, py, z)


def place(k, px, py, z, turn=0.0, scale=1.0):
    k.frame = Matrix.Translation(at(px, py, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(scale, 4)


def place_world(k, v, turn=0.0, scale=1.0):
    k.frame = Matrix.Translation(Vector(v)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(scale, 4)


def face_to(a, b):
    """The turn (degrees) that makes a figure at `a` look at `b` (figures look along +x)."""
    return math.degrees(math.atan2(b.y - a.y, b.x - a.x))


def flag(k, top, length=70.0, height=44.0, toward=cs.TOWARDS, wave=10.0):
    """A cloth hung from the top of a pole and blown out to the screen's right: a ribbon that ripples up and down and droops at the end."""
    right = Vector((ck.S45, ck.S45, 0))
    n = 18
    top = Vector(top)

    def rip(t):
        return wave * math.sin(math.tau * 1.3 * t + 0.4) * t ** 0.8 - 4.0 * t * t

    for i in range(n):
        a, b = i / n, (i + 1) / n
        quad = []
        for t in (a, b):
            quad.append(top + right * (t * length) + Vector((0, 0, rip(t))))
        quad += [top + right * (b * length) + Vector((0, 0, rip(b) - height * (1 - 0.14 * b))),
                 top + right * (a * length) + Vector((0, 0, rip(a) - height * (1 - 0.14 * a)))]
        f = 1.0 + 0.2 * math.cos(math.tau * 1.3 * (a + b) / 2 + 0.4)
        cs.face(k, quad, tuple(c * f for c in FLAG), None, 0.4, toward)


def figures(mat, spots, seed=5):
    """People standing, walking or sitting: spots are (px, py, z, turn, kind, step, scale)."""
    k = ck.Kit(seed, ck.BODY)
    for px, py, z, turn, kind, step, scale in spots:
        place(k, px, py, z, turn, scale)
        k.rng.seed(seed + int(px))
        (cf.seated if kind in ("sitting", "wounded") else cf.person)(k, kind, step, *([] if kind in ("sitting", "wounded") else [kind not in ("guard", "worker")]))
    k.frame = Matrix.Identity(4)
    cr.add("people", k, mat)


def camp(looks, extras=()):
    """The whole camp with the buildings at `looks` ({id: look}), and whatever `extras(mat)` adds."""
    def build(mat):
        import camp_houses
        cr.ground(mat)
        for name, look in looks.items():
            cr.add(name, camp_houses.kit(name, look), mat)
        for e in extras:
            e(mat)
    return build


def pole_flag(mat):
    foot = at(446, 394, HQ)
    k = ck.Kit(9, ck.BODY)
    flag(k, foot + Vector((0, 0, 418)), 92.0, 56.0)
    cr.add("flag", k, mat)


HUT_AT, HUT_TURN, HUT_SCALE = (695, 380), -10, float(os.environ.get("HUT", 3.0))


def hut_pole_top():
    """Where the hut's flagpole ends, in the world."""
    m = Matrix.Translation(at(*HUT_AT, HQ)) @ Matrix.Rotation(math.radians(HUT_TURN), 4, "Z") @ Matrix.Scale(HUT_SCALE, 4)
    return m @ Vector((0, 24 + 7 - 3, 28 + 17 + 30))


def hut(mat):
    """The plain house the opening starts with, on its pad, where the command post will stand; its flag blows in the wind."""
    k = ck.Kit(31, ck.BODY)
    place(k, *HUT_AT, HQ, HUT_TURN, HUT_SCALE)
    cs.site(k, gp.SITE_HALF, detail=0.62, pegs=False, spread=0.66, ropes=(2, 3))
    gp.hut(k, 30.0, 24.0, 28.0, 17.0, flag=False)
    k.frame = Matrix.Identity(4)
    flag(k, hut_pole_top() - Vector((0, 0, 2)), 62.0, 38.0)
    cr.add("hut", k, mat)


def lantern(k, base, flame_col=cs.FLAME):
    """A hurricane lamp: a tin base and cap, a glass chimney with a flame, a ring to carry it."""
    b = Vector(base)
    k.lathe(b, [(7, 0, None), (7.6, 1.5, ck.IRON), (6.4, 4, ck.IRON), (5, 6, ck.IRON)], ck.IRON, sides=14, tex=0.3)
    k.lathe(b + Vector((0, 0, 6)), [(5, 0, None), (5.8, 4, ck.rgb("e9c47a")), (5.8, 13, ck.rgb("e9c47a")), (4.2, 18, ck.rgb("f6dc9a"))], ck.rgb("e9c47a"), sides=14, tex=0.1)
    k.stone(b + Vector((0, 0, 11)), (4.4, 4.4, 8), 0, flame_col, jitter=0.05, round_=1.0, tex=0.1)
    k.lathe(b + Vector((0, 0, 24)), [(4.6, 0, None), (5.6, 1.5, ck.IRON), (2.4, 5, ck.IRON), (0.1, 6.5, ck.IRON)], ck.IRON, sides=12, tex=0.3)
    k.rod(b + Vector((-4, 0, 25)), b + Vector((4, 0, 25)), 0.9, 0.9, ck.IRON, ck.THIN, 4)


def table_map(k, base, size=(118, 84), turn=0.0):
    """A plank table with a map on it: parchment, hills drawn as chevrons, a river, a dashed route in red, a ring at each village, stones on the corners."""
    b = Vector(base)
    w, d = size
    top = 40.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            k.obox(b + Vector((sx * (w / 2 - 5), sy * (d / 2 - 5), 0)), (7, 7, top), turn, k.shade(ck.WOOD, 0.08), None, 0.8)
    for i in range(4):
        k.obox(b + Vector((0, (i - 1.5) * d / 4, top)), (w + 4, d / 4 - 0.8, 2.6), turn, k.shade(cs.PLANK, 0.12), None, 0.8)
    paper = ck.rgb("cdb682")
    k.obox(b + Vector((0, 0, top + 2.6)), (w * 0.86, d * 0.84, 0.8), turn - 3, paper, None, 0.5)
    ink = ck.rgb("4a3828")
    rng = ck.random.Random(3)
    z = top + 3.8
    for x, y in ((-34, 18), (-24, 6), (-10, 21), (4, 24), (22, 17), (36, 5), (14, -2), (-4, -6), (-28, -16), (30, -22), (8, -24)):
        s_ = rng.uniform(0.9, 1.25)
        for dx, ang in ((-2.25 * s_, 58), (2.25 * s_, -58)):
            k.obox(b + Vector((x + dx, y, z)), (8.4 * s_, 1.5, 0.6), ang + turn, ink, ck.THIN, 0.2)
    river = [(-46, -6), (-30, -9), (-14, -2), (2, -12), (18, -8), (34, -14), (46, -10)]
    for (ax, ay), (bx, by) in zip(river, river[1:]):
        length = math.hypot(bx - ax, by - ay)
        k.obox(b + Vector(((ax + bx) / 2, (ay + by) / 2, z)), (length + 1, 1.5, 0.5), math.degrees(math.atan2(by - ay, bx - ax)) + turn, ck.rgb("5f7fa0"), ck.THIN, 0.2)
    route = [(-38, 14), (-20, -2), (-2, 10), (16, -4), (36, 8)]
    for (ax, ay), (bx, by) in zip(route, route[1:]):
        length = math.hypot(bx - ax, by - ay)
        ang = math.degrees(math.atan2(by - ay, bx - ax))
        n = max(2, int(length / 7))
        for j in range(n):
            f = (j + 0.5) / n
            k.obox(b + Vector((ax + (bx - ax) * f, ay + (by - ay) * f, z + 0.3)), (4.6, 1.7, 0.6), ang + turn, cs.RAG, ck.THIN, 0.2)
    for x, y in route:
        k.obox(b + Vector((x, y, z + 0.3)), (4.4, 4.4, 0.7), 45 + turn, cs.RAG, ck.THIN, 0.2)
    for x, y in ((-w * 0.42, -d * 0.4), (w * 0.42, d * 0.4)):
        k.stone(b + Vector((x, y, top + 6.5)), (9, 8, 6), rng.uniform(0, 90), ck.STONE, jitter=0.1, round_=0.5, tex=0.8)
    k.lathe(b + Vector((w * 0.4, -d * 0.36, top + 2.6)), [(3.6, 0, None), (3.8, 1, ck.IRON), (3.8, 6, ck.IRON), (3.1, 6.5, ck.rgb("2a1f1a"))], ck.IRON, sides=12, tex=0.3)


def crest(x, y, x0, x1, y0, y1, base, height, seed=4):
    """The ground's height at a world point: a long crest across y, with hills in front and the noise of the ranges along x."""
    u = (x - x0) / (x1 - x0)
    hump = math.exp(-((y - 2950) / 300.0) ** 2)
    front = 0.35 * math.exp(-((y - 1500) / 700.0) ** 2)
    return (base + height * hump * (0.75 + 0.5 * noise_at(u * 3.0, seed)) + 110 * front * (0.6 + noise_at(u * 5.0 + y / 800, seed + 2))
            + 14 * noise_at(u * 9.0 + y / 400, seed + 1) + 40 * (1 - y / y1) * noise_at(u * 2.0 + y / 900, seed + 5))


def noise_at(x, seed):
    from mathutils import noise
    return noise.noise(Vector((x, seed * 3.7, 0.5)))


def ridge_land(mat, box, base, height, seed=4):
    """A long bare ridge, a noisy grid in world px: where the column walks."""
    x0, x1, y0, y1 = box
    k = ck.Kit(seed, ck.GROUND)
    nx, ny = 110, 50
    pts = []
    for j in range(ny + 1):
        for i in range(nx + 1):
            x, y = x0 + (x1 - x0) * i / nx, y0 + (y1 - y0) * j / ny
            pts.append(Vector((x, y, crest(x, y, x0, x1, y0, y1, base, height, seed))))
    for j in range(ny):
        for i in range(nx):
            q = j * (nx + 1) + i
            k.mesh([pts[q], pts[q + 1], pts[q + nx + 2], pts[q + nx + 1]], [[0, 1, 2, 3]], k.shade(ck.rgb("8a6a50"), 0.05), ck.LAND, 0.9)
    cr.add("ridge", k, mat)


# ---------------------------------------------------------------------------------------------------------------------------------
# The shots. Each returns what `shot()` needs: scene builder, look, camera, anchors.

def look(base, **kw):
    out = dict(base)
    out.update(kw)
    return out


def shot_camp():
    """The camp at sunrise, from the lower terrace: the key art, and the movie's last shot."""
    pos, tgt = at(690, 1700, 70), at(760, 430, 322)
    lk = look(cine.DAWN, sun=(128, 10))
    def life(mat):
        figures(mat, [(540, 1030, YARD, 20, "worker", 1, 1.0), (585, 1048, YARD, 200, "guard", 0, 1.0), (880, 1062, YARD, 120, "farmer", 2, 1.0),
                      (610, 446, HQ, 160, "guard", 0, 1.0), (668, 456, HQ, 330, "worker", 3, 1.0), (975, 640, 262, 80, "guard", 0, 1.0)])
    return dict(build=camp({"hq": 3, "barracks": 2, "armory": 2, "watchtower": 2, "farm": 2, "hero_hall": 2},
                           (pole_flag, life)), look=lk, pos=pos, target=tgt, fov=52,
                anchors={"smoke_hq": at(560, 395, HQ + 190), "flag": at(446, 394, HQ + 418), "sun": pos + Vector(cine.View(pos, tgt, 52, 9, 16).toward(*lk["sun"])) * 3000})


def shot_house():
    """The plain house on its pad at first light, the flag over it: a long lens from the yard."""
    pos, tgt = at(700, 2100, 150), at(698, 396, 372)
    lk = look(cine.DAWN, sun=(140, 7))

    def keeper(mat):
        m = Matrix.Translation(at(*HUT_AT, HQ)) @ Matrix.Rotation(math.radians(HUT_TURN), 4, "Z")
        p = m @ Vector((HUT_SCALE * 20, -HUT_SCALE * 40, 0))
        figures(mat, [(0, 0, 0, 0, "guard", 0, 1.0)][:0])
        k = ck.Kit(70, ck.BODY)
        place_world(k, p, 100, 1.05)
        cf.person(k, "guard", 0, False)
        k.frame = Matrix.Identity(4)
        cr.add("keeper", k, mat)
    return dict(build=camp({"barracks": 1, "armory": 1, "watchtower": 1}, (hut, keeper)), look=lk, pos=pos, target=tgt, fov=11,
                anchors={"smoke": at(700, 380, HQ + 130), "flag": at(446, 394, HQ + 418)})


FIRE_AT = (640, 1110)


def _fire(mat):
    f = at(*FIRE_AT, YARD)
    k = ck.Kit(21, ck.BODY)
    place_world(k, f, 0, 2.3)
    cs.fire(k)
    # People sitting round it on the far side, looking in; one at the edge, turned to the others.
    people = ck.Kit(22, ck.BODY)
    for ang, step, kind, sc in ((118, 1, "sitting", 1.5), (148, 3, "sitting", 1.55), (176, 0, "sitting", 1.5), (95, 2, "sitting", 1.45), (30, 4, "sitting", 1.5)):
        a = math.radians(ang)
        p = f + Vector((math.cos(a) * 92, math.sin(a) * 92, 0))
        place_world(people, p, face_to(p, f) + (0 if ang != 30 else 30), sc)
        people.rng.seed(int(ang))
        cf.seated(people, kind, step)
    people.frame = Matrix.Identity(4)
    k.frame = Matrix.Identity(4)
    cr.add("fire", k, mat)
    cr.add("round_the_fire", people, mat)


def shot_fire():
    """Night, low by the fire: people round it, a cave and a cliff behind."""
    f = at(*FIRE_AT, YARD)
    d = Vector((0.85, -0.45, 0.0)).normalized()
    pos, tgt = f + d * 430 + Vector((0, 0, 100)), f + Vector((0, 0, 92))
    lk = look(cine.NIGHT, sun=(-34, 24), rim=0.0, emit=np.array([1.0, 0.74, 0.42], np.float32), lights=[
        dict(at=f + Vector((0, 0, 40)), col=np.array([1.0, 0.55, 0.22], np.float32), power=135.0, glow=70.0, strength=0.8, core=22.0, k=0.95)])
    return dict(build=camp({"barracks": 1, "armory": 1, "watchtower": 1}, (_fire,)), look=lk, pos=pos, target=tgt, fov=40, focus=None,
                anchors={"fire": f + Vector((0, 0, 40))})


TABLE_AT = (790, 1080)


def _table(mat):
    b = at(*TABLE_AT, YARD)
    k = ck.Kit(41, ck.BODY)
    table_map(k, b, turn=-8)
    lantern(k, b + Vector((-34, 22, 43.5)))
    cr.add("table", k, mat)


def shot_map():
    """Night: a lamp, a map on a plank table, a red route across the hills."""
    b = at(*TABLE_AT, YARD)
    d = Vector((0.5, -0.55, 0.0)).normalized()
    pos, tgt = b + d * 120 + Vector((0, 0, 95)), b + Vector((6, 0, 42))
    lamp = b + Vector((-34, 22, 55))
    lk = look(cine.NIGHT, sun=(-30, 24), lights=[
        dict(at=lamp, col=np.array([1.0, 0.68, 0.32], np.float32), power=95.0, glow=15.0, strength=0.85)])
    return dict(build=camp({"barracks": 1, "armory": 1, "watchtower": 1}, (_table,)), look=lk, pos=pos, target=tgt, fov=46, focus=125.0,
                anchors={"lamp": lamp})


def shot_column():
    """The hour before dawn: a line of people with packs and a mule walking a ridge against the light, mist in the valleys."""
    box = (-3200, 3200, 30, 3700)
    base, height = -40.0, 420.0

    def build(mat):
        ridge_land(mat, box, base, height)
        k = ck.Kit(51, ck.BODY)
        kinds = ("pack", "crate", "pack", "mule", "pack", "crate", "pack")
        x = 560.0
        for i, kind in enumerate(kinds):
            y = 2950 + 26 * math.sin(i * 1.3)
            zc = crest(x, y, *box, base, height)
            place_world(k, Vector((x, y, zc - 3)), 180 + 4 * math.sin(i * 2.1), 3.0)
            k.rng.seed(60 + i)
            if kind == "mule":
                cf.mule(k, (i * 2) % 6)
            else:
                cf.person(k, kind, (i * 2) % 6, True)
            x -= 150 + 30 * math.sin(i * 1.7)
        k.frame = Matrix.Identity(4)
        cr.add("column", k, mat)
    pos, tgt = Vector((0, 0, 40)), Vector((0, 3000, 420))
    sun_az, sun_el = 7, 12.5
    lk = look(cine.BLUE, sun=(sun_az, sun_el), sun_col=col_("ffb070"), shade=col_("2c2a4c"), rim=1.4, exposure=0.5, fog=col_("a47c92"), haze=0.3,
              fog_far=9500.0, stars=40, glow=col_("ffd6a4"), top=col_("2c3f78"), mid=col_("b27a98"), low=col_("ffb27c"))
    return dict(build=build, look=lk, pos=pos, target=tgt, fov=34,
                anchors={"sun": pos + Vector(cine.View(pos, tgt, 34, 9, 16).toward(sun_az, sun_el)) * 3000})


def shot_night():
    """The first shot: the mountain at night from far below, stars, a moon, and two small lights where the camp is hidden."""
    pos, tgt = at(600, 2800, -60), at(760, 520, 250)
    lk = look(cine.NIGHT, sun=(-8, 27), stars=900, lights=[
        dict(at=at(660, 1090, 30), col=np.array([1.0, 0.55, 0.22], np.float32), power=70.0, glow=60.0, strength=1.0, core=9.0),
        dict(at=at(710, 470, HQ + 40), col=np.array([1.0, 0.7, 0.35], np.float32), power=60.0, glow=46.0, strength=1.0, core=8.0)])
    return dict(build=camp({"hq": 1, "barracks": 1, "armory": 1, "watchtower": 1}, ()), look=lk, pos=pos, target=tgt, fov=58,
                anchors={"moon": pos + Vector(cine.View(pos, tgt, 58, 9, 16).toward(-8, 27)) * 3000, "fire": at(660, 1090, 30),
                         "lamp": at(710, 470, HQ + 40)})


SHOTS = {"night": shot_night, "fire": shot_fire, "map": shot_map, "column": shot_column, "house": shot_house, "camp": shot_camp}


def render(name, size, scale):
    spec = SHOTS[name]()
    cam = os.environ.get("CAM")  # "px,py,z;px,py,z;fov": try another camera
    if cam:
        a, b, fov = cam.split(";")
        spec["pos"], spec["target"], spec["fov"] = at(*[float(v) for v in a.split(",")]), at(*[float(v) for v in b.split(",")]), float(fov)
    w, h = size
    img, anchors = cine.shot(spec["build"], spec["look"], spec["pos"], spec["target"], spec["fov"], w, h, scale,
                             rays=spec.get("rays", 0.0), focus=spec.get("focus"), anchors=spec.get("anchors"))
    return img, anchors


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    mode, names = args[0], args[1:] or list(SHOTS)
    t = time.time()
    path = os.path.join(os.getcwd(), "data", "cinematic-art.json")
    data = json.load(open(path)) if mode == "final" and os.path.exists(path) else {}
    for name in names:
        if mode == "draft":
            img, _ = render(name, DRAFT, DRAFT[0] / 720.0 * 1.0)
            camp_ink.write("/home/claude/shots/cine_%s.png" % name, img)
        else:
            img, anchors = render(name, PLATE, PLATE[0] / 720.0)
            cr.webp(os.path.join(os.getcwd(), "art", "cinematic", name + ".webp"), img, 90)
            data[name] = {"size": list(PLATE), "anchors": anchors}
        print("SHOT", name, "%.0fs" % (time.time() - t), flush=True)
    if mode == "final":
        json.dump(data, open(path, "w"), indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
