"""The little SVG drawing kit the UI frame scripts share: an Icon collects shapes with gradients, the functions below write paths."""
import math
import random

INK = "#1a1109"
LINE = "#3a2412"

BRASS = ["#fff3c4", "#ecc873", "#b98538", "#6d431a"]
GOLD = ["#fff8d2", "#fbd765", "#d8962a", "#8a5212"]
STEEL = ["#fbfaf4", "#c3c4c0", "#83868a", "#454a52"]
IRON = ["#a9a9a6", "#70716f", "#474848", "#262729"]
WOOD = ["#dba367", "#b0713a", "#7c4822", "#4a2812"]
DARKWOOD = ["#a96c3c", "#7f4a25", "#573017", "#331a0b"]
PAPER = ["#fff6dc", "#f0dcae", "#d6b67c", "#a07c48"]
TERRA = ["#ee9a6a", "#cc6a3d", "#9c4424", "#642713"]
WHITE = ["#fffdf5", "#efe4cd", "#cdb894", "#8f7855"]
OLIVE = ["#b4ba76", "#818b46", "#565f2c", "#33391a"]
OCHRE = ["#f3cd80", "#d39b43", "#9c6a26", "#5e3c13"]
COPPER = ["#ffd0a8", "#dc8a55", "#a0532a", "#5c2a12"]
WAX = ["#ee7a5c", "#c13a28", "#8a2118", "#54100c"]
TEAL = ["#8fc0ba", "#4f8a88", "#2b5a5e", "#153539"]
SKIN = ["#d9a273", "#b27a4d", "#875634", "#553320"]
GREY = ["#e6dfd0", "#bdb29c", "#8b7f69", "#544a3a"]


class Icon:
    def __init__(self, name):
        self.name, self.defs, self.backs, self.body, self.n = name, [], [], [], 0
        self.layers, self.layer_tf = [], ""
        self.rng = random.Random(name)

    def uid(self):
        self.n += 1
        return f"g{self.n}"

    def _stops(self, colours):
        last = len(colours) - 1
        return "".join(f'<stop offset="{i / last:.3g}" stop-color="{c}"/>' for i, c in enumerate(colours))

    def lin(self, colours, x1, y1, x2, y2):
        i = self.uid()
        self.defs.append(f'<linearGradient id="{i}" gradientUnits="userSpaceOnUse" x1="{x1:.4g}" y1="{y1:.4g}" x2="{x2:.4g}" y2="{y2:.4g}">{self._stops(colours)}</linearGradient>')
        return f"url(#{i})"

    def rad(self, colours, cx, cy, r):
        i = self.uid()
        self.defs.append(f'<radialGradient id="{i}" gradientUnits="userSpaceOnUse" cx="{cx:.4g}" cy="{cy:.4g}" r="{r:.4g}">{self._stops(colours)}</radialGradient>')
        return f"url(#{i})"

    def clip(self, d, tf=""):
        i = self.uid()
        t = f' transform="{tf}"' if tf else ""
        self.defs.append(f'<clipPath id="{i}"><path d="{d}"{t}/></clipPath>')
        return i

    def shape(self, d, fill, line=LINE, lw=2.5, back=True, tf="", bw=15):
        t = f' transform="{tf}"' if tf else ""
        if back:
            self.backs.append(f'<path d="{d}"{t} stroke-width="{bw}"/>')
        s = f' stroke="{line}" stroke-width="{lw}" stroke-linejoin="round"' if lw else ""
        self.body.append(f'<path d="{d}" fill="{fill}"{s}{t}/>')

    def line(self, d, colour, w, op=1.0, tf="", clip=None, back=False, bw=12):
        t = f' transform="{tf}"' if tf else ""
        o = f' stroke-opacity="{op}"' if op < 1 else ""
        p = f'<path d="{d}" fill="none" stroke="{colour}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"{o}{t}/>'
        if back:
            self.backs.append(f'<path d="{d}" fill="none" stroke-width="{w + bw}"{t}/>')
        self.body.append(f'<g clip-path="url(#{clip})">{p}</g>' if clip else p)

    def fill(self, d, colour, op=1.0, tf="", clip=None):
        t = f' transform="{tf}"' if tf else ""
        o = f' fill-opacity="{op}"' if op < 1 else ""
        p = f'<path d="{d}" fill="{colour}"{o}{t}/>'
        self.body.append(f'<g clip-path="url(#{clip})">{p}</g>' if clip else p)

    def rivet(self, x, y, r=4.5, colours=BRASS, tf=""):
        self.shape(circ(x, y, r), self.rad(colours, x - r * .35, y - r * .4, r * 1.5), INK, 1.6, False, tf)
        self.fill(circ(x - r * .3, y - r * .35, r * .3), "#fff", .85, tf)

    def grain(self, x0, y0, x1, y1, n, colour, op=.45, clip=None, tf="", wob=3, horizontal=True):
        """Wavy wood-grain strokes inside a box."""
        for _ in range(n):
            r = self.rng
            if horizontal:
                y = r.uniform(y0, y1)
                a = r.uniform(x0, x0 + (x1 - x0) * .5)
                b = a + r.uniform(.25, .6) * (x1 - x0)
                m = (a + b) / 2
                d = f"M{a:.1f} {y:.1f}Q{m:.1f} {y + r.uniform(-wob, wob):.1f} {b:.1f} {y + r.uniform(-wob / 2, wob / 2):.1f}"
            else:
                x = r.uniform(x0, x1)
                a = r.uniform(y0, y0 + (y1 - y0) * .5)
                b = a + r.uniform(.25, .6) * (y1 - y0)
                d = f"M{x:.1f} {a:.1f}Q{x + r.uniform(-wob, wob):.1f} {(a + b) / 2:.1f} {x + r.uniform(-wob / 2, wob / 2):.1f} {b:.1f}"
            self.line(d, colour, round(r.uniform(1.1, 2.4), 1), op, tf, clip)

    def layer(self, tf=""):
        """Starts a new layer: what comes next has its own dark outline, over everything drawn so far, and is moved by `tf`."""
        self.layers.append((self.backs, self.body, self.layer_tf))
        self.backs, self.body, self.layer_tf = [], [], tf


def circ(x, y, r):
    return ell(x, y, r, r)


def ell(x, y, rx, ry):
    return f"M{x - rx:.2f} {y:.2f}a{rx:.2f} {ry:.2f} 0 1 0 {2 * rx:.2f} 0a{rx:.2f} {ry:.2f} 0 1 0 {-2 * rx:.2f} 0z"


def rect(x, y, w, h, r=0):
    if not r:
        return f"M{x:.1f} {y:.1f}h{w:.1f}v{h:.1f}h{-w:.1f}z"
    return f"M{x + r:.1f} {y:.1f}h{w - 2 * r:.1f}a{r} {r} 0 0 1 {r} {r}v{h - 2 * r:.1f}a{r} {r} 0 0 1 {-r} {r}h{-(w - 2 * r):.1f}a{r} {r} 0 0 1 {-r} {-r}v{-(h - 2 * r):.1f}a{r} {r} 0 0 1 {r} {-r}z"


def poly(pts):
    return "M" + "L".join(f"{x:.2f} {y:.2f}" for x, y in pts) + "z"


def pol(cx, cy, r, deg):
    a = math.radians(deg)
    return cx + r * math.cos(a), cy + r * math.sin(a)


def ring(cx, cy, r0, r1):
    return circ(cx, cy, r1) + f"M{cx - r0:.2f} {cy:.2f}a{r0:.2f} {r0:.2f} 0 1 1 {2 * r0:.2f} 0a{r0:.2f} {r0:.2f} 0 1 1 {-2 * r0:.2f} 0z"
