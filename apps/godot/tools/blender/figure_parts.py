"""The figures' bodies: a person dressed as their figure.json says, and what they carry, built on the joints figure_pose.py gives; and
the things that move without a skeleton (the mule, the cooking fire). Painting px, x forward, y to the figure's left. No faces."""

import math

from mathutils import Matrix, Vector
import numpy as np

import camp_figures
import camp_kit as ck
import figure_pose as fp

SKIN, BOOT = ck.rgb("9c6f50"), ck.rgb("40322a")
RIFLE = ck.rgb("6b4630")
# The words a figure.json may use for its colours; a hex code ("8b7458") works too.
CLOTH = {
    "wool": "7a6650", "dark_wool": "59493a", "linen": "cbbd9f", "olive": "74704f", "khaki": "8a7a58", "sand": "b9a67f",
    "ash": "5a3b36", "brick": "a5482f", "white": "e6dfcd", "ochre": "b98a3e", "teal": "4d6f68", "plum": "6d4452",
    "earth": "8b7458", "straw": "d0ac6a", "cream": "d8ccb0", "rust": "8c4a36", "slate": "5d6468", "indigo": "46536b",
}
FLAME, EMBER, ASH = ck.rgb("f0a03c"), ck.rgb("f7d27a"), ck.rgb("6e6258")


def colour(word):
    return ck.rgb(CLOTH.get(word, word))


def V(p):
    return Vector([float(c) for c in p])


def oval(k, at, size, col, axis=None, ink=None, tex=0.3, rings=8, sides=14):
    """A smooth egg centred on `at`, its long axis along `axis`."""
    turn = Vector((0, 0, 1)).rotation_difference(V(axis)).to_matrix() if axis is not None else Matrix.Identity(3)
    pts, faces = [], []
    for i in range(rings + 1):
        a = math.pi * i / rings
        for j in range(sides):
            b = math.tau * j / sides
            p = Vector((math.sin(a) * math.cos(b) * size[0] / 2, math.sin(a) * math.sin(b) * size[1] / 2, -math.cos(a) * size[2] / 2))
            pts.append(V(at) + turn @ p)
    for i in range(rings):
        for j in range(sides):
            n = (j + 1) % sides
            faces.append([i * sides + j, i * sides + n, (i + 1) * sides + n, (i + 1) * sides + j])
    first = len(k.faces)
    k.mesh(pts, faces, col, ink, tex)
    k.smooth.update(range(first, len(k.faces)))


def limb(k, a, b, c, r, col, end_col=None, ink=None):
    """A limb through three joints, rounded at the bend."""
    ink = k.ink() if ink is None else ink
    k.rod(V(a), V(b), r, r * 0.92, col, ink, 12, 0.3)
    k.rod(V(b), V(c), r * 0.92, r * 0.72, col, ink, 12, 0.3)
    oval(k, b, (r * 1.86,) * 3, col, None, ink)
    if end_col is not None:
        oval(k, c, (r * 1.75,) * 3, end_col)


def trunk(k, j, spec, coat):
    """The coat: it follows the back from the hips to the shoulders and hangs over the thighs to its hem."""
    ink = k.ink()
    hips, chest = V(j["hips"]), V(j["chest"])
    up = (chest - hips).normalized()
    across = (V(j["shoulder_l"]) - V(j["shoulder_r"])).normalized()
    fore = across.cross(up).normalized()
    hem = {"short": 7.0, "long": 15.0, "none": 2.0}[spec.get("hem", "short")]
    knees = (V(j["knee_l"]) + V(j["knee_r"])) / 2
    down = (knees - hips).normalized()
    # Seated, the cloth lies over the thighs instead of standing out like a board.
    down = (down * 0.55 - up * 0.45).normalized()
    spread = min(6.0, (V(j["knee_l"]) - V(j["knee_r"])).length * 0.16)
    rows = [(hips + down * hem, 7.6 + spread, 8.4), (hips + down * hem * 0.4, 7.6 + spread * 0.4, 8.2), (hips + up * 4, 7.0, 8.0),
            (hips + up * 12, 7.4, 8.8), (hips + up * 20, 7.2, 9.8), (hips + up * 25, 5.8, 8.6), (hips + up * 28.5, 3.4, 4.6)]
    sides, pts, faces = 18, [], []
    for at, deep, wide in rows:
        for i in range(sides):
            a = math.tau * i / sides
            pts.append(at + fore * math.cos(a) * deep + across * math.sin(a) * wide)
    for r in range(len(rows) - 1):
        for i in range(sides):
            n = (i + 1) % sides
            faces.append([r * sides + i, r * sides + n, (r + 1) * sides + n, (r + 1) * sides + i])
    faces.append(list(range((len(rows) - 1) * sides, len(rows) * sides)))
    faces.append(list(range(sides))[::-1])
    first = len(k.faces)
    k.mesh(pts, faces, coat, ink, 0.45)
    k.smooth.update(range(first, len(k.faces)))
    if spec.get("belt", True):
        belt = []
        for z in (3.0, 6.0):
            for i in range(sides):
                a = math.tau * i / sides
                belt.append(hips + up * z + fore * math.cos(a) * 7.7 + across * math.sin(a) * 8.7)
        k.mesh(belt, [[i, (i + 1) % sides, sides + (i + 1) % sides, sides + i] for i in range(sides)], BOOT, None, 0.2)
    return up, fore, across


def skirt(k, j, spec, fore, across):
    """A dress: from the waist to the ankles, wide enough for the step she takes, with a border at the hem."""
    ink, col = k.ink(), colour(spec.get("dress", "brick"))
    hips = V(j["hips"])
    feet = [V(j["ankle_l"]), V(j["ankle_r"])]
    knees = [V(j["knee_l"]), V(j["knee_r"])]
    mid_f, mid_k = (feet[0] + feet[1]) / 2, (knees[0] + knees[1]) / 2
    step_f = abs((feet[0] - feet[1]).dot(fore)) / 2
    step_k = abs((knees[0] - knees[1]).dot(fore)) / 2
    floor = max(2.0, min(feet[0].z, feet[1].z) - 1.0)
    rows = [(hips + Vector((0, 0, 7)), 7.2, 8.4), (hips, 8.0, 9.2), (mid_k, 8.2 + step_k, 10.2),
            (Vector((mid_f.x, mid_f.y, floor + 3.4)), 8.8 + step_f * 0.9, 11.4), (Vector((mid_f.x, mid_f.y, floor)), 9.0 + step_f * 0.9, 11.6)]
    sides, pts, faces, hem, front = 20, [], [], [], []
    for at, deep, wide in rows:
        for i in range(sides):
            a = math.tau * i / sides
            fold = 1.0 + 0.035 * math.sin(a * 5)
            pts.append(at + fore * math.cos(a) * deep * fold + across * math.sin(a) * wide * fold)
    for r in range(len(rows) - 1):
        for i in range(sides):
            n = (i + 1) % sides
            ahead = "apron" in spec and r < 3 and (i < 3 or i >= sides - 3)
            (hem if r == len(rows) - 2 else front if ahead else faces).append([r * sides + i, r * sides + n, (r + 1) * sides + n, (r + 1) * sides + i])
    first = len(k.faces)
    k.mesh(pts, faces, col, ink, 0.45)
    k.mesh(pts, hem, colour(spec.get("border", "ochre")), ink, 0.3)
    if front:
        k.mesh(pts, front, colour(spec["apron"]), k.ink(), 0.3)
    k.smooth.update(range(first, len(k.faces)))


def cloak(k, j, spec, up, fore, across):
    """A burnous: a wide wool cloak from the shoulders to the shins, open in front, its hood down the back."""
    col, ink = colour(spec["cloak"]), k.ink()
    chest, hips = V(j["chest"]), V(j["hips"])
    rows = [(chest + up * 5.5, 4.6, 6.0), (chest + up * 1.5, 8.2, 11.6), (chest - up * 8, 10.2, 13.0), (hips, 11.6, 13.6),
            (hips - Vector((0, 0, 13)) - fore * 1.0, 13.0, 14.6), (hips - Vector((0, 0, 24)) - fore * 1.6, 13.6, 15.2)]
    sides, pts, faces = 22, [], []
    for r, (at, deep, wide) in enumerate(rows):
        gap = 0.0 if r == 0 else 0.30 + 0.05 * r
        for i in range(sides + 1):
            a = gap + (math.tau - 2 * gap) * i / sides
            fold = 1.0 + (0.03 * math.sin(a * 7) if r > 2 else 0.0)
            pts.append(at + fore * math.cos(a) * deep * fold + across * math.sin(a) * wide * fold)
    w = sides + 1
    for r in range(len(rows) - 1):
        for i in range(sides):
            faces.append([r * w + i, r * w + i + 1, (r + 1) * w + i + 1, (r + 1) * w + i])
    first = len(k.faces)
    k.mesh(pts, faces, col, ink, 0.5)
    k.smooth.update(range(first, len(k.faces)))
    if spec.get("head") != "hood":
        oval(k, chest - fore * 8.6 + up * 1.0, (6.5, 11.0, 14.0), k.shade(col, -0.05), up, None, 0.4)


def head(k, j, spec, fore):
    at, chest = V(j["head"]), V(j["chest"])
    up = (at - chest).normalized()
    scarf, wear = colour(spec.get("scarf", "sand")), spec.get("head", "cheche")
    oval(k, at, (11.6, 11.0, 13.6), SKIN, up)
    # The scarf's end covers the lower face and the neck; where people wear hats, a kerchief lies round the neck.
    if wear in ("cone", "palm", "hair", "bun", "wrap"):
        oval(k, at - up * 8.2 + fore * 0.2, (12.6, 13.2, 6.0), colour(spec.get("coat", "wool")) if wear == "wrap" else scarf, up)
    else:
        oval(k, at - up * 5.6 + fore * 0.6, (13.6, 13.6, 8.6), scarf, up)
    if wear == "cheche":
        oval(k, at + up * 4.6 - fore * 0.6, (15.0, 14.8, 8.8), scarf, up + fore * 0.12)
        oval(k, at + up * 7.6 - fore * 0.8, (11.6, 11.4, 6.2), k.shade(scarf, 0.05), up)
    elif wear == "shawl":
        # A woman's headscarf: close round the head, its folds on the shoulders and down the back.
        oval(k, at + up * 1.8 - fore * 1.4, (14.6, 14.2, 15.8), scarf, up)
        oval(k, at + up * 0.4 + fore * 3.6, (8.2, 8.8, 10.4), SKIN, up)
        oval(k, at - up * 6.2 - fore * 1.0, (14.6, 17.0, 9.0), scarf, up)
        oval(k, at - up * 12.0 - fore * 6.4, (5.0, 13.0, 17.0), k.shade(scarf, -0.04), up)
        if spec.get("band"):
            oval(k, at + up * 5.4 - fore * 0.6, (14.4, 14.0, 4.2), colour(spec["band"]), up + fore * 0.15)
        return
    elif wear == "cap":
        oval(k, at + up * 4.8 - fore * 0.4, (13.4, 13.0, 8.6), colour(spec.get("cap", "khaki")), up)
        oval(k, at + up * 3.2 + fore * 6.4, (6.6, 9.6, 1.8), colour(spec.get("cap", "khaki")), up)
    elif wear == "hood":
        oval(k, at + up * 1.6 - fore * 1.8, (15.2, 15.0, 17.4), colour(spec.get("coat", "wool")), up)
        oval(k, at + up * 0.8 + fore * 3.4, (8.6, 9.4, 11.0), SKIN, up)
        oval(k, at - up * 4.0 + fore * 3.2, (9.6, 11.0, 6.6), scarf, up)
    elif wear == "straw":
        turn = Vector((0, 0, 1)).rotation_difference(up).to_matrix().to_4x4()
        keep = k.frame
        k.frame = keep @ Matrix.Translation(at + up * 3.4) @ turn
        straw = colour("straw")
        k.lathe((0, 0, 0), [(14.6, 0, None), (14.2, 1.4, straw), (7.4, 2.6, straw), (6.2, 8.2, straw), (0.1, 9.4, straw)], straw, sides=22, tex=0.6)
        k.frame = keep
    elif wear in ("cone", "palm"):
        # The wide cone of the rice country, woven to its point; the island's palm hat with a band round a flat crown.
        turn = Vector((0, 0, 1)).rotation_difference(up).to_matrix().to_4x4()
        keep = k.frame
        k.frame = keep @ Matrix.Translation(at + up * 2.6) @ turn
        if wear == "cone":
            straw = ck.rgb("d8bc84")
            k.lathe((0, 0, 0), [(17.0, 0, None), (16.6, 1.0, straw), (11.4, 5.0, straw), (5.8, 9.6, straw), (0.1, 13.6, straw)], straw, sides=24, tex=0.7)
        else:
            straw, band = ck.rgb("e3cf9c"), colour(spec.get("scarf", "brick"))
            k.lathe((0, 0, 0), [(16.4, 0.6, None), (16.0, 2.0, straw), (7.8, 1.8, straw), (7.6, 1.8, band), (7.4, 4.2, band), (7.2, 4.4, straw), (6.4, 9.6, straw), (0.1, 10.0, straw)], straw, sides=24, tex=0.6)
        k.frame = keep
    elif wear in ("hair", "bun"):
        hair = ck.rgb("33261f")
        oval(k, at + up * 3.2 - fore * 1.4, (13.6, 13.0, 10.6), hair, up - fore * 0.25)
        if wear == "bun":
            oval(k, at + up * 1.6 - fore * 8.2, (7.2, 7.6, 7.4), hair, up)
    elif wear == "wrap":
        # A headwrap knotted over the brow.
        oval(k, at + up * 4.4 - fore * 1.0, (14.4, 14.0, 9.6), scarf, up - fore * 0.2)
        oval(k, at + up * 9.6 - fore * 0.6, (9.4, 9.0, 7.4), k.shade(scarf, 0.05), up)
        oval(k, at + up * 8.4 + fore * 5.4, (4.2, 7.0, 4.0), k.shade(scarf, 0.08), up)
    elif wear == "bandage":
        oval(k, at + up * 3.4 - fore * 0.4, (13.2, 12.8, 7.0), colour("cream"), up)
        oval(k, at + up * 6.6 - fore * 0.6, (10.4, 10.2, 5.0), BOOT, up)


def held(k, hand, axis, length, r, col, back=0.0):
    a = V(hand) - axis * back
    k.rod(a, a + axis * length, r, r * 0.92, col, None, 8)
    return a + axis * length


def rifle(k, butt, muzzle):
    """A plain rifle of no army: a long dark barrel in a wooden stock."""
    way = (muzzle - butt).normalized()
    low = Vector((0, 0, -1)) - way * way.dot(Vector((0, 0, -1)))
    low = low.normalized() if low.length > 0.01 else Vector((1, 0, 0))
    k.rod(butt + low * 2.4, butt + way * 11, 2.9, 2.0, RIFLE, None, 8, 0.4)
    k.rod(butt + way * 11, butt + way * 33, 2.0, 1.6, RIFLE, None, 8, 0.4)
    k.rod(butt + way * 30, muzzle, 1.3, 1.15, ck.IRON, None, 8, 0.2)
    k.rod(butt + way * 14 - low * 1.2, butt + way * 20 - low * 1.2, 1.5, 1.5, ck.IRON, None, 6, 0.2)


def bundle(k, at):
    """The wrapped bundle a saboteur sets at a gate."""
    keep = k.frame
    k.frame = keep @ Matrix.Translation(at)
    k.box(-5, 5, -7, 7, -4.5, 4.5, ck.rgb("8a6a44"), None, 0.5)
    for y in (-3.4, 3.4):
        k.box(-5.5, 5.5, y - 1, y + 1, -5, 5, BOOT, None, 0.2)
    k.frame = keep


def person(k, spec, j, t):
    """A person: `spec` is the "wears" of a figure.json, `j` the joints, `t` the clip's phase (for what is not in the clip)."""
    j = dict(j)
    coat, trousers = colour(spec.get("coat", "wool")), colour(spec.get("trousers", "earth"))
    carries = spec.get("carries", "")
    chest, hips = j["chest"], j["hips"]
    fore, left = np.array((1.0, 0, 0)), np.array((0, 1.0, 0))
    up = fp.unit(chest - hips)

    def put(side, at, **bend):
        j["elbow_" + side], j["hand_" + side] = fp.reach(j["shoulder_" + side], np.array(at, float), **bend)
    if carries == "crate":
        box = chest * 0.45 + hips * 0.55 + fore * 16.5 + np.array((0, 0, 2.0))
        put("l", box + left * 11.5 - np.array((3, 0, 5)))
        put("r", box - left * 11.5 - np.array((3, 0, 5)))
    elif carries == "pack":
        put("l", chest + fore * 9 + left * 5.5 - up * 6)
        put("r", chest + fore * 9 - left * 5.5 - up * 6)
    elif carries == "staff":
        put("r", hips + fore * 11 - left * 11 + np.array((0, 0, 15.0)))
    elif carries == "shoulder_staff":
        put("r", chest + fore * 9 - left * 8.5 - up * 9)
    elif carries == "hoe":
        # Both hands on the shaft: it points where the swinging arm points, and stops at the ground.
        shaft = fp.unit(fp.unit(j["hand_r"] - j["shoulder_r"]) + fore * 0.55)
        if j["hand_r"][2] + shaft[2] * 32 < 2.0:
            shaft[2] = 0.0
            drop = min(0.95, (j["hand_r"][2] - 2.0) / 32)
            shaft = fp.unit(shaft) * math.sqrt(1 - drop * drop) - np.array((0, 0, drop))
        put("l", j["hand_r"] + shaft * 9)
    elif carries == "sling":
        put("l", chest + fore * 7.5 - left * 3 - up * 11)
    elif carries == "jar":
        put("l", chest + left * 12.5 + up * 13 + fore * 1.5, bend=(0.2, 1.0, -0.2))
    elif carries == "basket":
        put("l", hips + left * 13 + fore * 5 + np.array((0, 0, 9.0)))
    elif carries == "rod":
        put("r", hips + fore * 13 - left * 4 + np.array((0, 0, 7.0)))
        put("l", hips + fore * 17 + left * 1 + np.array((0, 0, 11.0)))
    elif carries == "bow":
        # Hands folded in front, for a minute's silence.
        put("l", hips + fore * 9.5 + left * 1.5 + np.array((0, 0, 4.0)))
        put("r", hips + fore * 9.5 - left * 1.5 + np.array((0, 0, 4.0)))
        j["head"] = chest + fp.unit(up + fore * 0.75) * fp.NECK

    for side in "lr":
        # Under a dress only the feet show.
        if "dress" not in spec:
            limb(k, j["hip_" + side], j["knee_" + side], j["ankle_" + side], 4.4, trousers)
        ankle, toe = V(j["ankle_" + side]), V(j["toe_" + side])
        if "dress" not in spec:
            k.rod(V(j["knee_" + side]).lerp(ankle, 0.62), ankle, 3.9, 3.7, BOOT, None, 12, 0.2)
        oval(k, ankle.lerp(toe, 0.42) - Vector((0, 0, 0.4)), (6.6, 6.0, 12.0), BOOT, toe - ankle)
    trunk_up, trunk_fore, across = trunk(k, j, spec, coat)
    if "dress" in spec:
        skirt(k, j, spec, trunk_fore, across)
    for side in "lr":
        limb(k, V(j["shoulder_" + side]) - trunk_up * 1.0, j["elbow_" + side], j["hand_" + side], 3.6, coat, SKIN)
    head(k, j, spec, trunk_fore)
    if "cloak" in spec:
        cloak(k, j, spec, trunk_up, trunk_fore, across)
    if "apron" in spec and "dress" not in spec:
        at = V(hips) + trunk_fore * 8.6
        k.mesh([at + trunk_up * 7 + across * 6, at + trunk_up * 7 - across * 6, at - Vector((0, 0, 21)) + trunk_fore * 1.6 - across * 7.4,
                at - Vector((0, 0, 21)) + trunk_fore * 1.6 + across * 7.4], [[0, 1, 2, 3]], colour(spec["apron"]), None, 0.3)
    if spec.get("satchel"):
        bag = V(hips) - across * 10.5 + trunk_up * 1.0
        oval(k, bag, (10.5, 4.6, 9.5), colour(spec["satchel"]), trunk_up, None, 0.4)
        k.rod(bag + trunk_up * 4, V(chest) + across * 7.0 + trunk_up * 4, 1.0, 1.0, BOOT, ck.THIN, 6)

    if "gun" in j:
        # A plain rifle of no army: a long dark barrel in a wooden stock.
        butt, muzzle = V(j["gun"][0]), V(j["gun"][1])
        way = (muzzle - butt).normalized()
        low = Vector((0, 0, -1)) - way * way.dot(Vector((0, 0, -1)))
        low = low.normalized() if low.length > 0.01 else Vector((1, 0, 0))
        k.rod(butt + low * 2.2, butt + way * 11, 2.7, 1.9, RIFLE, None, 8, 0.4)
        k.rod(butt + way * 11, butt + way * 33, 1.9, 1.5, RIFLE, None, 8, 0.4)
        k.rod(butt + way * 30, muzzle, 1.15, 1.0, ck.IRON, None, 8, 0.2)
        k.rod(butt + way * 14 - low * 1.0, butt + way * 20 - low * 1.0, 1.5, 1.5, ck.IRON, None, 6, 0.2)
    if spec.get("charge") and j.get("charge") is not False:
        # The bundle a saboteur sets.
        mid = (V(j["hand_l"]) + V(j["hand_r"])) * 0.5
        k.frame, keep = k.frame @ Matrix.Translation(mid), k.frame
        k.box(-4.5, 4.5, -6.5, 6.5, -4, 4, ck.rgb("8a6a44"), None, 0.5)
        for y in (-3.2, 3.2):
            k.box(-4.9, 4.9, y - 0.9, y + 0.9, -4.4, 4.4, BOOT, None, 0.2)
        k.frame = keep
    if "gun" in j:
        rifle(k, V(j["gun"][0]), V(j["gun"][1]))
    if spec.get("charge"):
        bundle(k, (V(j["hand_l"]) + V(j["hand_r"])) * 0.5)
    if carries == "crate":
        keep = k.frame
        k.frame = keep @ Matrix.Translation(V(box))
        k.box(-8.5, 8.5, -11.5, 11.5, -7, 7, k.shade(ck.WOOD, 0.04), None, 0.7)
        for z in (-6.6, 3.8):
            k.box(-9.3, 9.3, -12.3, 12.3, z, z + 2.8, ck.rgb("7d583c"), None, 0.6)
        k.frame = keep
    elif carries == "pack":
        at = V(chest) - trunk_fore * 11.5 - trunk_up * 5
        oval(k, at, (14, 19, 23), ck.SACK, trunk_up, tex=0.7)
        keep = k.frame
        k.frame = keep @ Matrix.Translation(at + trunk_up * 13.5)
        k.rod((0, -13, 0), (0, 13, 0), 5.0, 5.0, colour("wool"), None, 12, 0.5)
        for y in (-7, 7):
            k.rod((0, y - 0.9, 0), (0, y + 0.9, 0), 5.4, 5.4, BOOT, None, 12, 0.2)
        k.frame = keep
        for s in (1, -1):
            k.rod(at + trunk_up * 12 + across * s * 6 + trunk_fore * 4, V(chest) + trunk_fore * 7.4 + across * s * 6 - trunk_up * 4, 1.2, 1.2, BOOT, ck.THIN, 6)
    elif carries == "staff":
        hand = V(j["hand_r"])
        k.rod((hand.x + 1.0, hand.y - 0.6, 1.0), (hand.x - 1.0, hand.y + 0.4, hand.z + 34), 1.5, 1.4, ck.WOOD, None, 8)
    elif carries == "rod":
        # A long cane that dips now and then, its line straight down to the float.
        hand = V(j["hand_r"])
        dip = 5.0 * max(0.0, math.sin(math.tau * t)) ** 6
        butt, tip = hand + Vector((-9, 0, -5)), hand + Vector((43, 3, 27 - dip))
        mid = butt.lerp(tip, 0.6) + Vector((0, 0, 3.5))
        k.rod(butt, mid, 1.7, 1.2, ck.rgb("b58f52"), None, 7)
        k.rod(mid, tip, 1.2, 0.6, ck.rgb("b58f52"), None, 6)
        k.rod(tip, (tip.x + 1, tip.y, -5), 0.45, 0.45, ck.rgb("e9e2cc"), ck.THIN, 4)
    elif carries == "shoulder_staff":
        hand = V(j["hand_r"])
        back = V(j["shoulder_r"]) + trunk_up * 4 - across * 0.5
        axis = (back - hand).normalized()
        k.rod(hand - axis * 7, hand + axis * 50, 1.6, 1.5, ck.WOOD, None, 8)
    elif carries == "jar":
        # A clay water jar on the shoulder.
        at = V(chest) + across * 11.5 + trunk_up * 8.5
        clay = ck.rgb("b06a44")
        oval(k, at, (12.5, 12.5, 16.5), clay, trunk_up + across * 0.25, None, 0.5)
        k.rod(at + trunk_up * 6.5, at + trunk_up * 11.5, 2.8, 3.8, clay, None, 12, 0.4)
    elif carries == "basket":
        at = V(j["hand_l"]) - Vector((0, 0, 4.5))
        oval(k, at, (13, 11, 8), colour("straw"), None, None, 0.8)
        oval(k, at + Vector((0, 0, 3.0)), (11, 9, 4), colour(spec.get("goods", "white")), None, None, 0.4)
    elif carries == "hammer":
        # The tool stands out of the fist, square to the forearm, in the plane the arm swings in.
        hand = V(j["hand_r"])
        fist = (hand - V(j["elbow_r"])).normalized()
        ahead = Vector((1, 0, 0.35))
        axis = ((ahead - fist * fist.dot(ahead)).normalized() + fist * 0.45).normalized()
        tip = held(k, hand, axis, 15, 1.4, ck.WOOD, 3)
        edge = axis.cross(Vector((0, 1, 0))).normalized()
        k.rod(tip - edge * 5, tip + edge * 5, 3.0, 3.0, ck.IRON, None, 8, 0.2)
    elif carries == "hoe":
        tip = held(k, j["hand_r"], V(shaft), 46, 1.4, ck.WOOD, 14)
        edge = V(shaft).cross(Vector((0, 1, 0))).normalized()
        k.rod(tip, tip + edge * 9, 4.0, 5.2, ck.IRON, None, 4, 0.2)
    elif carries == "sling":
        k.rod(V(j["hand_l"]) + Vector((1, 0, 1)), V(chest) - across * 5 + trunk_up * 4, 2.4, 2.2, colour("cream"), None, 8)
        k.rod(V(j["hand_l"]) + Vector((1, 0, 0)), V(j["elbow_l"]), 3.9, 3.9, colour("cream"), None, 10)


def mule(k, spec, t):
    """The loaded mule, from the old sheets' model, at any phase of its walk."""
    camp_figures.mule(k, t * camp_figures.STEPS)


def fire(k, spec, t):
    """The cooking fire: stones, wood and a pot on a tripod that keep still, and flames that lick up and back once a cycle."""
    import camp_still
    first = len(k.faces)
    camp_still.fire(k)
    # Out with the still flames.
    keep = [i for i in range(len(k.faces)) if i < first or k.cols[i] not in _flames(k, first)]
    for name in ("faces", "cols", "inks", "texs"):
        values = getattr(k, name)
        setattr(k, name, [values[i] for i in keep])
    for n, (x, y, z, r, col) in enumerate(((0, 0, 6, 7.5, FLAME), (4.5, -3, 7, 5.5, FLAME), (-4, 3, 7, 5.8, FLAME), (0.5, 0, 8, 4.6, EMBER), (3, 1, 7, 3.2, EMBER))):
        p = math.tau * (t * (1 + n % 2) + n * 0.37)
        tall = r * (2.6 + 0.9 * math.sin(p))
        lean = Vector((math.sin(p + 1) * 0.22, math.cos(p * 1.0 + n) * 0.22, 1))
        # Flames give light: they take none of the ink the solid things get.
        oval(k, Vector((x, y, z + tall * 0.3)) + lean * 2, (r * 1.8, r * 1.8, tall * 1.15), col, lean, None, 0.0)


def cattle(k, spec, t):
    """A water buffalo, or with `hump` the island's humped ox, grazing: the head goes down to the grass and up again, the tail swings."""
    hide, horn = ck.rgb(spec["hide"]), ck.rgb(spec.get("horns", "d8cbb0"))
    dark = tuple(c * 0.72 for c in hide)
    pale = tuple(min(1.0, c * 1.22) for c in hide)
    # One ink for all of the hide, so no line is drawn where its parts meet.
    skin = 0.6
    breath = 0.5 * math.sin(math.tau * t * 2)
    z = 40.0
    for x, side in ((21, 1), (21, -1), (-24, 1), (-24, -1)):
        knee = Vector((x + (2 if x > 0 else -3), side * 9, 20))
        k.rod((x, side * 8.5, z - 4), knee, 6.4, 4.4, hide, skin, 12, 0.4)
        k.rod(knee, (x, side * 9, 4), 4.2, 3.6, dark, None, 12, 0.4)
        k.rod((x + 0.6, side * 9, 5), (x + 1.4, side * 9, 0), 4.4, 5.0, BOOT, None, 12, 0.2)
    oval(k, (0, 0, z + breath * 0.4), (62, 31, 32), hide, Vector((0.12, 0, 1)), skin, 0.5, 12, 22)
    oval(k, (22, 0, z + 3), (30, 29, 31), hide, None, skin, 0.5, 12, 20)
    oval(k, (-22, 0, z + 2), (28, 29, 29), hide, None, skin, 0.5, 12, 20)
    if spec.get("hump"):
        oval(k, (17, 0, z + 18), (19, 14, 17), hide, None, skin, 0.5, 10, 16)
    # Up for the first part of the round, then down in the grass.
    down = 0.5 - 0.5 * math.cos(math.tau * min(1.0, max(0.0, (t - 0.25) / 0.75)))
    chew = 0.8 * math.sin(math.tau * t * 8)
    neck, head = Vector((30, 0, z + 6)), Vector((52, 2 + chew * 0.4, z + 13)).lerp(Vector((49, 3 + chew, 15)), down)
    k.rod(neck - Vector((6, 0, 2)), head, 11.5, 7.8, hide, skin, 16, 0.4)
    face = Vector((0.94, 0, -0.34)).lerp(Vector((0.5, 0, -0.87)), down).normalized()
    over = Vector((-face.z, 0, face.x)).normalized()
    if over.z < 0:
        over = -over
    k.rod(head - face * 3, head + face * 14, 7.6, 5.2, hide, skin, 16, 0.4)
    oval(k, head + face * 15, (10, 11, 9), pale if not spec.get("hump") else dark, None, None, 0.3)
    for side in (1, -1):
        base = head - face * 2 + over * 5 + Vector((0, side * 4.5, 0))
        if spec.get("hump"):
            bend, tip = base + Vector((0, side * 6, 0)) + over * 6, base + Vector((0, side * 7, 0)) + over * 15
        else:
            # Wide and swept back, as a buffalo's are.
            bend, tip = base + Vector((0, side * 14, 0)) - face * 4 + over * 3, base + Vector((0, side * 17, 0)) - face * 15 + over * 9
        k.rod(base, bend, 2.9, 2.2, horn, None, 9, 0.3)
        k.rod(bend, tip, 2.2, 0.6, horn, None, 9, 0.3)
        ear = head - face * 1 + Vector((0, side * 7, 0))
        k.rod(ear, ear + Vector((-1, side * 9, -2)), 2.6, 1.0, dark, None, 8, 0.3)
    swing = math.sin(math.tau * t * 2) * 7
    k.rod((-35, 0, z + 9), (-41, swing * 0.4, z - 8), 1.9, 1.5, dark, None, 8)
    k.rod((-41, swing * 0.4, z - 8), (-41, swing, z - 23), 1.5, 2.8, dark, None, 8)


def bird(k, spec, t):
    """A big white bird on the wing, black at the wings' ends."""
    white, black, bill = ck.rgb(spec.get("feathers", "f4efe2")), ck.rgb(spec.get("tips", "3a3632")), ck.rgb("d98a3e")
    beat = math.sin(math.tau * t)
    z = 30.0 - beat * 1.6
    oval(k, (0, 0, z), (22, 8, 7.5), white, None, None, 0.2)
    k.rod((8, 0, z + 0.5), (17, 0, z + 1.6), 2.6, 1.8, white, None, 9, 0.1)
    k.rod((17, 0, z + 1.6), (25, 0, z + 0.8), 1.5, 0.4, bill, None, 7, 0.1)
    k.mesh([(-9, -2.5, z), (-9, 2.5, z), (-21, 4.2, z - 0.4), (-21, -4.2, z - 0.4)], [[0, 1, 2, 3], [3, 2, 1, 0]], white, None, 0.1)
    for side in (1, -1):
        # The outer half follows the inner one a little late, as wings do.
        a, b = 0.62 * beat + 0.10, 0.62 * math.sin(math.tau * t - 0.9) + 0.02
        elbow = Vector((2, side * 17 * math.cos(a), z + 1.5 + 17 * math.sin(a)))
        tip = elbow + Vector((-5, side * 19 * math.cos(b), 19 * math.sin(b)))
        root = Vector((3, side * 2.5, z + 1.5))
        inner = [root + Vector((5, 0, 0)), elbow + Vector((5, 0, 0)), elbow + Vector((-6, 0, 0)), root + Vector((-7, 0, 0))]
        k.mesh(inner, [[0, 1, 2, 3], [3, 2, 1, 0]], white, None, 0.1)
        k.mesh([elbow + Vector((5, 0, 0)), tip + Vector((2, 0, 0)), tip + Vector((-4, 0, 0)), elbow + Vector((-6, 0, 0))], [[0, 1, 2, 3], [3, 2, 1, 0]], black, None, 0.1)


def _flames(k, first):
    out = set()
    for i in range(first, len(k.faces)):
        r, g, b = k.cols[i]
        if r > 0.55 and b < 0.45 and r > b * 2.0:
            out.add(k.cols[i])
    return out


WITHOUT_BONES = {"mule": mule, "fire": fire, "cattle": cattle, "bird": bird}
