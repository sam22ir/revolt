"""Renders the world map's art from the models, in the camp's painted look. Run from apps/godot:

  blender -b -P tools/blender/world_render.py -- land [cliff|noise|<ground> ...]   tools/blender/world_lands/<land>/cliff.webp, grounds.webp
  blender -b -P tools/blender/world_render.py -- pieces [name ...]                 working files in $WORK (/tmp/world-pieces)
  blender -b -P tools/blender/world_render.py -- pack                              tools/blender/world_lands/<land>/props.webp, art/map/<place>.webp, data/map-art.json
  then: python3 tools/pack_lands.py                                                the three lands together, for the game
  blender -b -P tools/blender/world_render.py -- look <out.png> <name ...>         some pieces side by side, to look at

Everything is modelled at the camp's own scale, world_land.WORLD camp units to a map px, so its ink is as fine as the camp's.
"""

import json
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import camp_ink  # noqa: E402
import camp_kit as ck  # noqa: E402
import camp_render as cr  # noqa: E402
import world_land as wl  # noqa: E402

import world_pack  # noqa: E402

ART = world_pack.ART
# Picture px per map px of the pieces, and of the cliff strip.
PX = 2
QUICK = bool(os.environ.get("DRAFT"))


def make_land(args):
    import map_ground as mg
    s, mat = cr.setup(), cr.material()
    os.makedirs(ART, exist_ok=True)
    if world_pack.land() is not None:
        wl.dress_for(world_pack.land())
    scale, shrink = (PX / wl.WORLD, 1) if QUICK else (2 * PX / wl.WORLD, 2)
    for name in args or ["cliff", "noise"] + list(wl.COLOURS):
        if name == "cliff":
            camp_ink.PERIOD = None
            blend = 80
            w, h = (wl.FACE[0] + blend) * wl.WORLD, wl.FACE[1] * wl.WORLD
            obj = wl.face(mat, w + 80, h + 60)
            img, _ = cr.shoot(s, (30, 6, w, h), scale, 0.9)
            bpy.data.objects.remove(obj)
            img = camp_ink.shrink(cr.over(img, np.full(img.shape, 0.4, np.float32)), shrink)[..., :3]
            b = blend * PX
            f = np.linspace(0, 1, b, dtype=np.float32)[None, :, None]
            img = img[:, :(wl.FACE[0] + blend) * PX]
            img[:, :b] = img[:, -b:] * (1 - f) + img[:, :b] * f
            if world_pack.land() is not None:
                # The same layers in this land's stone.
                stone = np.array(ck.rgb(world_pack.land().CLIFF), np.float32)
                grey = img @ np.array((0.30, 0.59, 0.11), np.float32)
                img = np.clip(stone * (grey[..., None] / grey.mean()) * 0.98, 0, 1)
            cr.webp(os.path.join(ART, "cliff.webp"), img[:, :-b], 92)
        elif name == "noise":
            # Four fields that tile, each rough at three sizes.
            camp_ink.PERIOD = 256
            img = np.dstack([sum(camp_ink.noise2((256, 256), size, 700 + c * 10 + i) * a for i, (size, a) in enumerate(((64, .55), (25.6, .3), (9.8, .15)))) for c in range(4)]) * 0.5 + 0.5
            camp_ink.write(os.path.join(os.getcwd(), "art", "world", "noise.png"), img)
        else:
            fine = 1 if QUICK else 2
            camp_ink.PERIOD = mg.PERIOD * fine
            kit = ck.Kit(sum(map(ord, name)))
            wl.ground(kit, name)
            obj = cr.add("ground", kit, mat)
            img, _ = cr.shoot(s, (0, 0, mg.PERIOD, mg.PERIOD), fine, 0.8)
            bpy.data.objects.remove(obj)
            img = img[..., :3]
            for i, (size, amount) in enumerate(((120, .035), (48, .025), (15, .012))):
                n = camp_ink.noise2(img.shape[:2], size * fine, 800 + i)
                img = img * (1 + amount * (camp_ink.smooth(-.25, .25, n) * 2 - 1))[..., None]
            img = camp_ink.shrink(np.dstack([img, np.ones(img.shape[:2], np.float32)]), fine)[..., :3]
            n, path = img.shape[0], os.path.join(ART, "grounds.webp")
            names = list(wl.COLOURS)
            strip = cr.load(path)[..., :3] if os.path.exists(path) else np.zeros((n * len(names), n, 3), np.float32)
            at = names.index(name) * n
            strip[at:at + n] = img
            cr.webp(path, strip, 92)
        print("LAND", name, flush=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    kind, rest = args[0], args[1:]
    if kind == "land":
        make_land(rest)
    else:
        import world_pack
        {"pieces": world_pack.make_pieces, "look": world_pack.look, "pack": world_pack.pack}[kind](rest)


if __name__ == "__main__":
    main()
