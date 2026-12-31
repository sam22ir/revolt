"""Finds what makes no sense in a camp: things sunk in the ground or hanging over it, standing in water, or inside each other, a building or
the way someone walks. It only prints; run it after moving anything, from apps/godot:

  [LAND=vietnam|island] blender -b -P tools/blender/camp_check.py

Every line gives the thing, its foot on the painting (px) and by how much. Trees may touch trees; the rest of the lines each want a look at
the picture (camp_render.py -- preview).
"""

import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402,F401
from mathutils import Vector  # noqa: E402

import camp_growth as growth  # noqa: E402  (dresses the land first)
import camp_dress as dress  # noqa: E402
import camp_houses as houses  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_plots as plots  # noqa: E402
import camp_render as cr  # noqa: E402
import camp_still as still  # noqa: E402
import camp_supplies as supplies  # noqa: E402
import camp_terrain as old  # noqa: E402
import camp_valley as cv  # noqa: E402

PLANTS = {"cedar", "olive", "bush", "pear", "palm", "cane", "rows", "crops"}
# What crosses water or air on purpose, or lies on the ground flat.
SPANS = {"bridge", "cane_bridge", "pier", "net", "rod", "drying", "gallery", "towers", "reeds", "grow", "fence", "canvas"}
UPWARD = Vector((0, 0, 1))


class Thing:
    def __init__(self, name, kit, v0, f0):
        self.name = name
        self.verts = [v.copy() for v in kit.verts[v0:]]
        self.faces = [[i - v0 for i in f] for f in kit.faces[f0:] if all(i >= v0 for i in f)]
        self.low = min(v.z for v in self.verts)
        self.high = max(v.z for v in self.verts)
        foot = [v for v in self.verts if v.z < self.low + max(3.0, (self.high - self.low) * 0.12)]
        self.foot = foot
        mid = sum(foot, Vector()) / len(foot)
        self.at = Vector((mid.x, mid.y, self.low))
        self.px = tuple(round(v) for v in cr.painting_px(self.at))
        self.tree = growth.tree_of(self.verts, self.faces) if self.faces else None

    def __str__(self):
        return "%s at %d,%d" % (self.name, *self.px)


def record(land):
    """The camp's things, one by one, as they are put down; and a way to get those of any other kit."""
    things, depth = [], [0]

    def watch(owner, name, method=False):
        make = getattr(owner, name)

        def made(*args, **kw):
            kit = next(a for a in args if isinstance(a, (ck.Kit, dress._On)))
            v0, f0 = len(kit.verts), len(kit.faces)
            depth[0] += 1
            try:
                return make(*args, **kw)
            finally:
                depth[0] -= 1
                # What was thrown away again (`left_out`) is not there: the next thing takes its place in the kit.
                while things and things[-1][3] > v0 and depth[0] == 0:
                    things.pop()
                if depth[0] == 0 and len(kit.verts) > v0 + 3:
                    things.append((name, kit, v0, len(kit.verts), f0, len(kit.faces)))
        setattr(owner, name, made)
    plan = sys.modules.get({"vietnam": "camp_plan_lanrei", "island": "camp_plan_isla"}.get(cr.LAND, ""))
    for owner, names in ((dress, ("cedar", "olive", "bush", "pear", "bridge", "lantern", "net", "cart", "stack", "well", "gallery", "dummy", "grow")), (old, ("rack", "logs", "table", "crops", "fence")),
                         (ck.Kit, ("crate", "barrel", "rock", "stone", "sandbags", "dry_wall", "parapet", "lathe", "obox", "prism", "box")),
                         (plan, ("towers", "rows", "cane_bridge", "pier", "jar", "tunnel", "fence", "reeds", "wall", "mill", "cane", "rowboat", "drying", "palm"))):
        for name in names:
            if owner is not None and hasattr(owner, name):
                watch(owner, name)

    def of(make):
        things.clear()
        kit = make()
        out = []
        for name, k, v0, v1, f0, f1 in things:
            part = ck.Kit(1)
            part.verts, part.faces = kit.verts[v0:v1], [[i - v0 for i in f] for f in kit.faces[f0:f1]]
            if len(part.verts) > 3 and part.faces and all(0 <= i < len(part.verts) for f in part.faces for i in f):
                out.append(Thing(name, part, 0, 0))
        return out
    return of(lambda: dress.kit(land)), of


def ground_at(land, p):
    u, b = (p.x + p.y) * ck.S45 + 768.0, (p.y - p.x) * ck.S45
    return land.value(land.z, u, b), land.value(land.water, u, b)


def stands(land, t):
    """What is wrong with where a thing stands: sunk, hanging or wet."""
    out = []
    tall = t.high - t.low
    if t.name in SPANS or tall < 12:
        return out
    over = [ground_at(land, v)[0] - t.low for v in t.foot]
    if max(over) > max(16.0, tall * 0.22) and t.name not in ("dry_wall", "sandbags", "wall", "rock", "cane", "rows"):
        out.append("sunk up to %d of %d" % (max(over), tall))
    if min(over) < -14 or max(over) < -5:
        out.append("hangs %d to %d over the ground" % (-max(over), -min(over)))
    if sum(ground_at(land, v)[1] < -2 for v in t.foot) > len(t.foot) * 0.3 and t.name not in ("rock",):
        out.append("in the water")
    return out


def close(a, b):
    r = max((v - a.at).length for v in a.verts) + max((v - b.at).length for v in b.verts)
    return (a.at - b.at).length < r


def main():
    land = cv.land()
    things, of = record(land)
    print("CHECK %s: %d things" % (cr.LAND or "algeria", len(things)))
    for t in things:
        for wrong in stands(land, t):
            print("GROUND", t, wrong)
    solid = [t for t in things if t.name not in ("grow", "reeds", "rows", "towers") and t.high - t.low > 9 and t.tree]
    for i, a in enumerate(solid):
        for b in solid[i + 1:]:
            if a.name in PLANTS and b.name in PLANTS or a.name == b.name and a.name in ("stone", "rock", "dry_wall") or not close(a, b):
                continue
            hit = len(a.tree.overlap(b.tree))
            if hit > 6:
                print("EACH OTHER", a, "|", b, hit)
    for name in houses.PLACES:
        for look in (1, 2, 3, 4):
            # What belongs to the building: only what stands on the ground beside it (its roofs and shelves do not).
            for t in of(lambda: houses.kit(name, look)):
                if t.name in ("crate", "barrel", "sandbags", "lathe", "parapet", "dry_wall", "jar", "stack") and t.low < houses.PLACES[name][1] + 12:
                    for wrong in stands(land, t):
                        print("OF THE BUILDING %s %d" % (name, look), t, wrong)
            k = houses.kit(name, look)
            # The hill behind it must not come through its roof or its upper walls.
            base = houses.PLACES[name][1]
            high = [v for v in k.verts if v.z > base + 60]
            deep = [ground_at(land, v)[0] - v.z for v in high]
            if sum(d > 4 for d in deep) > 3:
                print("IN THE HILL %s %d: %d of %d points, up to %d" % (name, look, sum(d > 4 for d in deep), len(high), max(deep)))
            tree = growth.tree_of(k.verts, k.faces)
            for t in solid:
                hit = len(tree.overlap(t.tree))
                if hit > 4:
                    print("BUILDING %s %d" % (name, look), t, hit)
    for module, names in ((plots, plots.NAMES), (supplies, supplies.NAMES)):
        for name in names:
            k = module.kit(land, name)
            tree = growth.tree_of(k.verts, k.faces)
            for t in solid:
                hit = len(tree.overlap(t.tree))
                if hit > 4:
                    print("%s %s" % ("PLOT" if module is plots else "SUPPLY", name), t, hit)
    people(land, solid)
    print("DONE")


def people(land, solid):
    """Those who walk or stand (scripts/base/camp_places.gd) inside something, behind something they are drawn over, or off the ground."""
    text = open(os.path.join(os.getcwd(), "scripts", "base", "camp_places.gd")).read()
    table = growth.table_of(text)
    spots = {}
    for name, line in list(table["routes"].items()) + [(n, table[n]) for n in ("way_out", "run", "water_way", "child_way", "child_two")]:
        for i, (a, b) in enumerate(zip(line, line[1:])):
            for s in range(5):
                spots["%s %d.%d" % (name, i, s * 2)] = [a[j] + (b[j] - a[j]) * s / 5 for j in (0, 1)]
    for n in ("drill", "wounded", "tea", "welcome", "line", "meeting"):
        for i, p in enumerate(table[n]):
            spots["%s %d" % (n, i)] = p
    for n in ("fire", "yamina", "zohra", "salah", "kaddour", "kaddour_night", "letter"):
        spots[n] = table[n]
    for s in table["standing"]:
        spots[s["kind"]] = s["at"]
    for t in table["tents"]:
        spots["tent %d" % t["hq"]] = t["at"]
    for n, p in table["piles"].items():
        spots["pile " + n] = p
    view = Vector((ck.S45 * ck.UP, -ck.S45 * ck.UP, 0.5)).normalized()
    levels = sorted({z for z, _, _ in cv.LEVELS} | {0.0})
    for name, (x, y) in spots.items():
        # The ground seen at this point: the one nearest to the viewer.
        best = None
        for z in range(-300, 480, 4):
            p = ck.Kit(1).ground(x * 2, y * 2, float(z))
            if abs(ground_at(land, p)[0] - z) < 4:
                best = p if best is None or (p - best).dot(view) > 0 else best
        if best is None:
            continue
        z, wet = ground_at(land, best)
        around = [ground_at(land, best + Vector((dx, dy, 0)))[0] - z for dx, dy in ((14, 0), (-14, 0), (0, 14), (0, -14))]
        if max(abs(v) for v in around) > 22 and not name.startswith(("road", "cave", "way_out", "run")):
            print("PEOPLE %s at %d,%d on a slope or an edge (%d)" % (name, x, y, max(around, key=abs)))
        on = [t for t in solid if t.name in SPANS and t.tree.find_nearest(best, 40)[0] is not None]
        if wet < -4 and not on:
            print("PEOPLE %s at %d,%d in the water" % (name, x, y))
        r = 13 if name.startswith("tent") else 5
        for t in solid:
            if t.name in ("bridge", "cane_bridge", "pier"):
                continue
            near = min((d for d in (t.tree.find_nearest(best + UPWARD * h, 60)[3] for h in (10, 26)) if d is not None), default=99)
            if near < r:
                print("PEOPLE %s at %d,%d touches %s (%.0f)" % (name, x, y, t, near))
            elif t.tree.ray_cast(best + UPWARD * 24, view)[0] is not None:
                print("PEOPLE %s at %d,%d should be hidden by %s" % (name, x, y, t))


if __name__ == "__main__":
    main()
