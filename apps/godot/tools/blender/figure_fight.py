"""How a fighter moves in the battle picture (visuals/figures/fighter and the others there): taking cover, rising to fire, working the bolt,
pointing the way. The motion library has nobody who crouches behind a rock, so these are built here, joint by joint. What it does have
(a run, a stagger, a fall, a blow, a cheer) is taken from it, with a rifle put in the hands. Units and joints as in figure_pose.py. No
Blender here.

A clip says "motion": "fight:<name>" for one built here, or any of the library's, with "gun": how the rifle is held in it."""

import math

import numpy as np

import figure_pose as fp

V = np.array


def ease(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def at(t, keys):
    """A value that goes through `keys`, [(time, value)], smoothly."""
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            k = ease((t - t0) / max(1e-6, t1 - t0))
            return tuple(x + (y - x) * k for x, y in zip(a, b)) if isinstance(a, tuple) else a + (b - a) * k
    return keys[-1][1]


def leg(hip, ankle, out):
    """The knee of a leg that reaches from a hip to an ankle: it bends forwards and a little outwards."""
    d = ankle - hip
    dist = min(float(np.linalg.norm(d)), fp.THIGH + fp.SHIN - 0.3)
    along = (fp.THIGH ** 2 - fp.SHIN ** 2 + dist ** 2) / (2 * dist)
    off = math.sqrt(max(0.0, fp.THIGH ** 2 - along ** 2))
    n = fp.unit(d)
    bend = V((1.0, out, 0.25))
    return hip + n * along + fp.unit(bend - n * float(np.dot(bend, n))) * off


def body(hips, lean, feet, hands, look=0.0, twist=0.0, gun=None):
    """A whole figure. `hips` (x, height), `lean` forwards in radians, `feet` [(x, side, height) left, right], `hands` the same, `look` how far
    the head is lifted from the lean, `twist` how far the left shoulder is ahead (radians), `gun` (butt, muzzle)."""
    out = {"hips": V((hips[0], 0.0, hips[1]))}
    out["chest"] = out["hips"] + V((math.sin(lean), 0, math.cos(lean))) * fp.TRUNK
    a = lean * 0.7 - look
    out["head"] = out["chest"] + V((math.sin(a), 0, math.cos(a))) * fp.NECK
    for side, s, foot, hand in (("l", 1, feet[0], hands[0]), ("r", -1, feet[1], hands[1])):
        out["hip_" + side] = out["hips"] + V((math.sin(twist * 0.5) * s, math.cos(twist * 0.5) * s, 0)) * fp.HIP_HALF
        out["shoulder_" + side] = out["chest"] + V((math.sin(twist) * s, math.cos(twist) * s, 0)) * fp.SHOULDER_HALF
        out["ankle_" + side] = V((foot[0], foot[1], foot[2] + fp.ANKLE_HEIGHT))
        out["knee_" + side] = leg(out["hip_" + side], out["ankle_" + side], 0.2 * s)
        down = foot[3] if len(foot) > 3 else 0.0
        out["toe_" + side] = out["ankle_" + side] + V((math.cos(down), 0.0, -math.sin(down))) * fp.FOOT
        out["elbow_" + side], out["hand_" + side] = fp.reach(out["shoulder_" + side], V(hand, float))
    if gun is not None:
        out["gun"] = (V(gun[0], float), V(gun[1], float))
    return out


# --- behind cover -------------------------------------------------------------------------------------------------------------------

# Down behind it: one knee on the ground, the back bent, the rifle upright against the shoulder.
DOWN = {"hips": (-4.0, 12.5), "lean": 0.86, "twist": 0.3, "look": 0.3}
# Up on the knee with the rifle levelled.
AIM = {"hips": (-3.0, 20.0), "lean": 0.16, "twist": 0.75, "look": 0.06}
KNEEL = [(11.0, 6.0, 0.0), (-17.0, -5.0, 1.5, 1.0)]


def gun_at(k, kick=0.0):
    """Where the rifle is between upright behind cover (0) and levelled (1), and the two hands on it."""
    butt = V((6.0, -7.0, 15.0)) * (1 - k) + V((1.5 - kick, -6.0, 41.5)) * k
    angle = (1 - k) * 0.95 + k * (0.02 + kick * 0.035)
    way = V((math.cos(angle), 0.12 * k, math.sin(angle)))
    muzzle = butt + fp.unit(way) * 47.0
    return butt, muzzle, butt + fp.unit(way) * 23.0, butt + fp.unit(way) * 9.5


def kneeling(k, kick=0.0, bob=0.0):
    mix = {n: (tuple(a + (b - a) * k for a, b in zip(DOWN[n], AIM[n])) if isinstance(DOWN[n], tuple) else DOWN[n] + (AIM[n] - DOWN[n]) * k) for n in DOWN}
    butt, muzzle, left, right = gun_at(k, kick)
    hips = (mix["hips"][0] - kick * 0.5, mix["hips"][1] + bob)
    return body(hips, mix["lean"] - kick * 0.03, KNEEL, [left, right], mix["look"], mix["twist"], (butt, muzzle))


def crouch(t):
    """Keeping down, breathing."""
    return kneeling(0.0, 0.0, 0.9 * math.sin(math.tau * t))


def shoot(t):
    """Up, a breath, fire, and down again. The shot is at 0.5."""
    return kneeling(at(t, [(0, 0.0), (0.26, 1.0), (0.78, 1.0), (1.0, 0.0)]), at(t, [(0, 0.0), (0.49, 0.0), (0.55, 4.2), (0.72, 0.0), (1, 0.0)]))


def reload(t):
    """Down, the right hand works the bolt twice."""
    j = kneeling(0.12)
    pull = 0.5 - 0.5 * math.cos(math.tau * 2 * t)
    butt, muzzle = j["gun"]
    way = fp.unit(muzzle - butt)
    j["elbow_r"], j["hand_r"] = fp.reach(j["shoulder_r"], butt + way * (16.0 - 7.0 * pull) + V((2.0, -3.0, 1.0)))
    j["head"] = j["head"] + V((1.0, 0, -1.2))
    return j


def fire(t):
    """Standing, on the way forward: the rifle levelled, one shot at 0.4."""
    kick = at(t, [(0, 0.0), (0.38, 0.0), (0.46, 4.5), (0.75, 0.0), (1, 0.0)])
    butt = V((1.5 - kick, -6.0, 56.0))
    way = fp.unit(V((math.cos(0.02 + kick * 0.03), 0.12, math.sin(0.02 + kick * 0.03))))
    return body((-1.0 - kick * 0.4, 32.0), 0.12 - kick * 0.02, [(11.0, 5.5, 0.0), (-10.0, -5.5, 0.0, 0.25)], [butt + way * 23.0, butt + way * 9.5], 0.05, 0.75, (butt, butt + way * 47.0))


def order(t):
    """Who leads points the way: the arm goes up, then forward, and stays."""
    up = at(t, [(0, 0.0), (0.3, 1.0), (1.0, 1.0)])
    swing = at(t, [(0, 0.0), (0.35, 0.0), (0.6, 1.0), (1.0, 1.0)])
    high, ahead = V((4.0, -9.0, 84.0)), V((25.0, -5.0, 62.0))
    hand = V((6.0, -11.0, 34.0)) * (1 - up) + (high * (1 - swing) + ahead * swing) * up
    return body((1.5 * swing, 33.0), 0.05 + 0.12 * swing, [(9.0 + 3.0 * swing, 5.5, 0.0), (-8.0, -5.5, 0.0, 0.2)], [V((2.0, 11.5, 33.0)), hand], 0.1, -0.3 * swing)


def plant(t):
    """Down on a knee, both hands set a bundle on the ground ahead."""
    k = at(t, [(0, 0.0), (0.35, 1.0), (0.7, 1.0), (1.0, 0.2)])
    hand = V((12.0, 0.0, 34.0)) * (1 - k) + V((23.0, 0.0, 9.0)) * k
    return body((-2.0 * k, 32.0 - 15.0 * k), 0.25 + 0.55 * k, [(10.0, 6.0, 0.0), (-9.0 - 6.0 * k, -5.0, 0.0, 0.9 * k)], [hand + V((0, 4.5, 0)), hand - V((0, 4.5, 0))], 0.1)


def strike(t):
    """Near enough to touch: the rifle swung by its barrel like a club, over the shoulder and down. It lands at 0.55."""
    k = at(t, [(0, 0.35), (0.3, 0.0), (0.55, 1.0), (0.75, 1.0), (1.0, 0.35)])
    angle = 2.25 - 2.55 * k
    way = V((math.cos(angle), 0.18 - 0.3 * k, math.sin(angle)))
    hand = V((9.0, -3.0, 58.0)) * (1 - k) + V((18.0, 0.0, 41.0)) * k
    step = 8.0 * k
    return body((3.0 * k, 32.5 - 3.0 * k), -0.1 + 0.5 * k, [(8.0 + step, 5.5, 0.0), (-9.0, -5.5, 0.0, 0.3 * k)], [hand - way * 3.0, hand + way * 4.0], 0.1, 0.45 - 0.9 * k,
                (hand + way * 39.0, hand - way * 8.0))


def cheer(t):
    """It is over: the rifle goes up and down over the head in one hand, with a spring in the knees."""
    k = 0.5 - 0.5 * math.cos(math.tau * 2 * t)
    hand = V((5.0, -10.0, 72.0 + 12.0 * k))
    way = fp.unit(V((0.45, -0.1, 0.9)))
    return body((0.0, 31.5 + 1.6 * k), -0.04 - 0.06 * k, [(5.0, 6.5, 0.0), (-4.0, -6.5, 0.0)], [V((5.0, 15.0, 52.0 + 10.0 * k)), hand], 0.16, 0.0, (hand - way * 20.0, hand + way * 27.0))


def stand(t):
    """At ease, the rifle across the body."""
    b = 0.5 * math.sin(math.tau * t)
    butt, way = V((1.0, -12.0, 32.0 + b)), fp.unit(V((0.35, 0.62, 0.62)))
    return body((0.0, 32.6), 0.03, [(4.0, 5.5, 0.0), (-3.0, -5.5, 0.0)], [butt + way * 25.0 + V((1.5, 0, 0)), butt + way * 9.0 + V((1.5, 0, 0))], 0.0, 0.0, (butt + V((6, 0, 0)), butt + V((6, 0, 0)) + way * 47.0))


BUILT = {"crouch": crouch, "shoot": shoot, "reload": reload, "fire": fire, "order": order, "plant": plant, "strike": strike, "cheer": cheer, "stand": stand}


# --- the library's, with a rifle -----------------------------------------------------------------------------------------------------

def flat(j):
    """Someone who has fallen lies on the ground: the source's big head and boots hold its body up in the air."""
    up = fp.unit(j["chest"] - j["hips"])[2]
    k = ease((0.62 - up) / 0.5)
    if k <= 0.0:
        return j
    out = {}
    for name, v in j.items():
        rest = {"hips": 6.5, "chest": 7.5, "head": 6.5}.get(name[:5] if name.startswith("chest") else name, 4.0)
        if name.startswith("shoulder"):
            rest = 7.0
        elif name.startswith("hip_"):
            rest = 6.0
        elif name.startswith("knee"):
            rest = 6.5
        out[name] = V((v[0], v[1], v[2] * (1 - k) + min(v[2], rest) * k))
    return out


def armed(j, hold, t):
    """Puts a rifle in the hands of a pose: `port` across the chest, `hands` along the line from one hand to the other, `high` held up in one hand, `trail` in the right hand as it is."""
    chest, hips = j["chest"], j["hips"]
    up = fp.unit(chest - hips)
    if hold == "port":
        sway = 1.6 * math.sin(math.tau * 2 * t)
        r, l = hips + V((9.5, -7.5, 9.0 + sway)), chest + V((11.0, 6.0, -5.0 + sway))
        j["elbow_r"], j["hand_r"] = fp.reach(j["shoulder_r"], r)
        j["elbow_l"], j["hand_l"] = fp.reach(j["shoulder_l"], l)
    if hold in ("port", "hands"):
        way = fp.unit(j["hand_l"] - j["hand_r"])
        j["gun"] = (j["hand_r"] - way * 12.0, j["hand_r"] + way * 35.0)
    elif hold == "high":
        way = fp.unit(V((0.5, 0.15, 0.85)))
        j["gun"] = (j["hand_r"] - way * 20.0, j["hand_r"] + way * 27.0)
    elif hold == "trail":
        fore = fp.unit(j["hand_r"] - j["elbow_r"])
        way = fp.unit(V((0.9, 0.0, 0.25)) + fore * 0.2)
        j["gun"] = (j["hand_r"] - way * 18.0, j["hand_r"] + way * 29.0)
    return j


def pose(clip, t):
    """The joints of a battle clip at phase t. `from` and `to` take a part of the library's clip, `lean` bends the runner forward."""
    motion = clip["motion"]
    if motion.startswith("fight:"):
        return BUILT[motion[6:]](t)
    a, b = clip.get("from", 0.0), clip.get("to", 1.0)
    j = fp.pose(motion, a + (b - a) * t, float(clip.get("calm", 1.0)), clip.get("ease"))
    lean = clip.get("lean", 0.0)
    if lean:
        pivot = j["hips"]
        c, s = math.cos(lean), math.sin(lean)
        for name in ("chest", "head", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r", "hand_l", "hand_r"):
            v = j[name] - pivot
            j[name] = pivot + V((v[0] * c + v[2] * s, v[1], v[2] * c - v[0] * s))
    if clip.get("flat"):
        j = flat(j)
    if clip.get("gun"):
        j = armed(j, clip["gun"], t)
    return j
