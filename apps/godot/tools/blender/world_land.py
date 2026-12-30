"""The world map's land, in the camp's paint: the rock face its cliffs are cut from and the seamless grounds. The map's shader
(shaders/world_land.gdshader) lays them on the land. Modelled WORLD camp units to a map px, so ink and brushwork are as fine as the camp's.

  cliff   a strip of layered rock, FACE map px, seen square on; it repeats sideways
  grounds sand, steppe, meadow, forest, gravel, field soil: PERIOD map px, repeating both ways
"""

import math

import bpy
import numpy as np
from mathutils import Vector

import camp_ink
import camp_kit as ck
import camp_valley as valley
import map_ground as mg

WORLD = 2.5
FACE = (1024, 168)
STEP = 4.0

COLOURS = {
    "sand": ck.rgb("d9b27c"), "steppe": ck.rgb("c4a767"), "meadow": ck.rgb("9ba556"), "forest": ck.rgb("7c8748"), "gravel": ck.rgb("c2a07a"), "soil": ck.rgb("a9804f"),
}


# Colours of blades and stones that another land swaps for its own ({this land's code: that one's}).
SWAP = {}


def dress_for(land):
    """Paints the same grounds in another land's colours (land_lanrei.GROUNDS and SWAP)."""
    COLOURS.update({n: ck.rgb(c) for n, c in land.GROUNDS.items()})
    SWAP.update(land.SWAP)


def face(mat, width, height):
    """A wall of layered rock `width` x `height` camp units on screen, its top at y 0."""
    nx, nz = int(width / STEP) + 1, int(height / ck.UP / STEP) + 1
    shape = (nz, nx)

    def n(size, seed, tall=1.0):
        a = camp_ink.noise2((max(4, int(nz / tall) + 2), nx), size / STEP, seed, (0, 0))
        return a[np.clip((np.arange(nz) / tall).astype(int), 0, a.shape[0] - 1)]
    z = -np.arange(nz)[:, None] * STEP * np.ones((1, nx))
    x = np.arange(nx)[None, :] * STEP * np.ones((nz, 1))
    # Buttresses and gullies that run down the wall, and layers that stand out or lie back.
    out = 46 * n(230, 3, 4.0) - 26 * np.abs(n(74, 5, 5.0)) ** 0.8 + 9 * n(30, 7, 1.4) + 4 * n(12, 9)
    layer = z / 34.0 + 3.0 * n(500, 11, 0.7) + 0.5 * n(60, 12)
    k = np.floor(layer).astype(int)
    rng = np.random.default_rng(4)
    stand = rng.uniform(-8, 8, 400)[k % 400]
    out = out + stand + np.where((layer - k) < 0.12, -5, 0)
    # The wall leans back a little, so its top catches the light and its foot spreads.
    out = out - z * 0.10
    right, front = np.array((ck.S45, ck.S45, 0)), np.array((ck.S45, -ck.S45, 0))
    origin = np.array(ck.Kit(1).ground(0, 0))
    pts = origin + x[..., None] * right + out[..., None] * front + z[..., None] * np.array((0, 0, 1))
    faces = []
    idx = np.arange(nz * nx).reshape(shape)
    quads = np.stack([idx[:-1, :-1], idx[1:, :-1], idx[1:, 1:], idx[:-1, 1:]], -1).reshape(-1, 4)
    me = bpy.data.meshes.new("face")
    me.from_pydata(pts.reshape(-1, 3).tolist(), faces, quads.tolist())
    col = np.ones((nz * nx, 4), np.float32)
    me.attributes.new("col", "FLOAT_COLOR", "POINT").data.foreach_set("color", col.ravel())
    block = n(40, 21, 0.8)
    tone = 1.02 + 0.10 * np.clip(block * 5, -1, 1) - 0.10 * np.arange(nz)[:, None] / nz
    for key, grid in (("tex", np.ones(shape)), ("rocky", np.ones(shape)), ("tone", tone), ("cap", np.zeros(shape) + 0.1), ("rim", np.full(shape, -40.0))):
        me.attributes.new(key, "FLOAT", "POINT").data.foreach_set("value", np.broadcast_to(grid, shape).astype(np.float32).ravel())
    me.materials.append(valley.rock_material(mat))
    obj = bpy.data.objects.new("face", me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def swapped(code):
    return SWAP.get(code, code)


def ground(k, name):
    """One of the grounds on a square of mg.PERIOD camp units (map_ground.py's scattering repeats at its edges)."""
    s = mg.Scatter(k)
    col = COLOURS[name]
    t = mg.tone
    p, far = mg.PERIOD, 700
    k.land([k.ground(x, y) for x, y in ((-far, p + far), (p + far, p + far), (p + far, -far), (-far, -far))], col, 0.0)

    def patches(n, lo, hi, dark=0.94, light=1.06):
        for _ in range(n):
            mg.patch(k, s, t(col, k.rng.choice((dark, light))), lo, hi)

    def tufts(n, cols, lo=5, hi=12, count=9, spread=5.0):
        for _ in range(n):
            mg.blades(k, s, ck.rgb(swapped(k.rng.choice(cols))), count, lo, hi, spread, 1.0)

    def stones(n, lo, hi, cols=("c49a6b", "b99a78")):
        for _ in range(n):
            mg.pebble(k, s, lo, hi, ck.rgb(swapped(k.rng.choice(cols))))

    def flowers(n, cols):
        for _ in range(n):
            c = ck.rgb(swapped(k.rng.choice(cols)))
            mg.repeat(k, s.each(), lambda at, c=c: k.stone(at + Vector((0, 0, 3)), (3.4, 3.4, 3), 0, c, jitter=0.1, round_=1.1, tex=0.1))
    if name == "sand":
        patches(14, 40, 110, 0.96, 1.05)
        for _ in range(9):
            mg.stroke(k, s, t(col, 0.6), 60, 6, 0.5)
        stones(9, 3, 6)
        tufts(3, ("b59a58",))
    elif name == "steppe":
        patches(20, 30, 90)
        tufts(30, ("a9995a", "93934c", "c7ae62"))
        stones(8, 3, 6)
    elif name == "meadow":
        patches(24, 26, 84, 0.92, 1.08)
        tufts(44, ("7f9247", "8d9d4e", "a9b05e"), 5, 11)
        flowers(12, ("d9553f", "e8c04a", "e9e2cf"))
    elif name == "forest":
        patches(26, 24, 70, 0.9, 1.1)
        tufts(46, ("68773a", "7c8a45", "8f8f4c"), 5, 12)
        stones(5, 3, 7, ("9a9078",))
    elif name == "gravel":
        patches(16, 26, 70)
        stones(46, 3, 8, ("c49a6b", "b0a089", "b58a62"))
        stones(7, 10, 17, ("b59270",))
        tufts(8, ("9a8c50",))
    elif name == "soil":
        patches(14, 30, 80)
        stones(12, 3, 5)
        tufts(10, ("93934c", "a9995a"))
