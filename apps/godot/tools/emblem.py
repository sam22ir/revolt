"""Draws the game's emblem (the flag's eight-pointed star on its two colours, in a wreath) and what Android needs of it:
art/brand/emblem.png (the title), art/brand/splash_icon.png (the phone's own start screen, drawn inside the circle Android keeps)
and art/app_icon/layer_mono_432.png (the one-colour icon of themed launchers; without it Android shows the engine's robot).

  pip install cairosvg pillow && python3 tools/emblem.py      (from apps/godot)
"""
import io
import math
import cairosvg
from PIL import Image

INK = "#1d110a"


def star(cx, cy, long, short, inner):
    """Eight points, the four straight ones longer."""
    out = []
    for i in range(16):
        a = math.radians(-90 + i * 22.5)
        r = inner if i % 2 else (long if i % 4 == 0 else short)
        out.append(f"{cx + r * math.cos(a):.1f},{cy + r * math.sin(a):.1f}")
    return " ".join(out)


def star_facets(cx, cy, long, short, inner):
    """The shaded half of every point, as on a cut star."""
    out = []
    for i in range(0, 16, 2):
        a, b = math.radians(-90 + i * 22.5), math.radians(-90 + (i + 1) * 22.5)
        r = long if i % 4 == 0 else short
        out.append(f"M{cx},{cy} L{cx + r * math.cos(a):.1f},{cy + r * math.sin(a):.1f} L{cx + inner * math.cos(b):.1f},{cy + inner * math.sin(b):.1f} Z")
    return " ".join(out)


def leaf(r, deg, turn, length, width, side, mono=False):
    """A leaf growing from the wreath's stem at `deg` (0 = down), leaning along it."""
    a = math.radians(90 - side * deg)
    x, y = 512 + r * math.cos(a), 512 + r * math.sin(a)
    along = math.degrees(a) - side * 90 + side * turn
    d = f"M0,0 C{length * .25},{-width} {length * .7},{-width} {length},0 C{length * .7},{width} {length * .25},{width} 0,0 Z"
    half = f"M0,0 C{length * .25},{width} {length * .7},{width} {length},0 Z"
    g = f'<g transform="translate({x:.1f},{y:.1f}) rotate({along:.1f})">'
    if mono:
        return g + f'<path d="{d}" fill="#fff"/></g>'
    return g + f'<path d="{d}" fill="url(#leaf)" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/><path d="{half}" fill="#a86a17" opacity=".5"/><path d="M{length * .12},0 L{length * .82},0" stroke="{INK}" stroke-width="4" opacity=".6"/></g>'


def wreath(mono=False):
    stem = "#fff" if mono else "#c98a24"
    arcs = []
    for side in (1, -1):
        x0, y0 = 512 + side * 412 * math.sin(math.radians(3)), 512 + 412 * math.cos(math.radians(3))
        x1, y1 = 512 + side * 412 * math.sin(math.radians(146)), 512 + 412 * math.cos(math.radians(146))
        arcs.append(f"M{x0:.1f},{y0:.1f} A412,412 0 0 {0 if side > 0 else 1} {x1:.1f},{y1:.1f}")
    d = " ".join(arcs)
    out = [] if mono else [f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="26" stroke-linecap="round"/>']
    out.append(f'<path d="{d}" fill="none" stroke="{stem}" stroke-width="10" stroke-linecap="round"/>')
    for side in (1, -1):
        for i in range(8, -1, -1):
            deg = 10 + i * 16.5
            size = 1.0 - 0.03 * i
            out.append(leaf(408, deg, -30, 118 * size, 37 * size, side, mono))
            out.append(leaf(416, deg + 4, 36, 112 * size, 37 * size, side, mono))
    if not mono:
        out.append(f'<path d="M462,930 L562,900 M462,900 L562,930" stroke="{INK}" stroke-width="44" stroke-linecap="round"/><path d="M462,930 L562,900 M462,900 L562,930" stroke="#c0301e" stroke-width="26" stroke-linecap="round"/>')
    return "".join(out)


def emblem():
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">
<defs>
<linearGradient id="leaf" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffeaa0"/><stop offset="1" stop-color="#e3a535"/></linearGradient>
<linearGradient id="ring" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffe9a6"/><stop offset=".45" stop-color="#e0a636"/><stop offset="1" stop-color="#8f5a17"/></linearGradient>
<linearGradient id="top" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f6b92f"/><stop offset="1" stop-color="#e98a1e"/></linearGradient>
<linearGradient id="low" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#cf3a22"/><stop offset="1" stop-color="#8d1f16"/></linearGradient>
<radialGradient id="dark" cx=".5" cy=".42" r=".58"><stop offset=".62" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".42"/></radialGradient>
<clipPath id="disc"><circle cx="512" cy="512" r="300"/></clipPath>
</defs>
{wreath()}
<circle cx="512" cy="512" r="352" fill="{INK}"/>
<circle cx="512" cy="512" r="341" fill="url(#ring)"/>
<circle cx="512" cy="512" r="309" fill="{INK}"/>
<g clip-path="url(#disc)">
<rect x="200" y="200" width="624" height="624" fill="url(#top)"/>
<path d="M200,556 C300,500 400,500 512,540 C624,580 724,580 830,520 L830,830 L200,830 Z" fill="url(#low)"/>
<path d="M200,556 C300,500 400,500 512,540 C624,580 724,580 830,520" fill="none" stroke="{INK}" stroke-width="9"/>
<path d="M250,330 C340,290 420,290 500,318 M560,282 C640,300 700,306 770,280 M240,690 C330,650 420,652 500,684 M560,742 C640,764 710,758 780,726" fill="none" stroke="{INK}" stroke-width="6" opacity=".28" stroke-linecap="round"/>
<circle cx="512" cy="512" r="300" fill="url(#dark)"/>
</g>
<polygon points="{star(512, 512, 244, 186, 84)}" fill="#fff3d2" stroke="{INK}" stroke-width="16" stroke-linejoin="round"/>
<path d="{star_facets(512, 512, 234, 177, 82)}" fill="#d9a95a" opacity=".62"/>
</svg>'''


def mono():
    """The same shapes in one colour: wreath, ring, and the star standing free in it."""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">{wreath(True)}
<circle cx="512" cy="512" r="330" fill="none" stroke="#fff" stroke-width="40"/>
<polygon points="{star(512, 512, 250, 190, 84)}" fill="#fff"/></svg>'''


def render(svg, size):
    return Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(), output_width=size * 2, output_height=size * 2))).convert("RGBA").resize((size, size), Image.LANCZOS)


def on_canvas(picture, size):
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    at = (size - picture.width) // 2
    out.paste(picture, (at, at))
    return out


render(emblem(), 512).save("art/brand/emblem.png")
# Android cuts the start icon to a circle two thirds of the canvas wide, and a themed icon to about the same.
on_canvas(render(emblem(), 540), 864).save("art/brand/splash_icon.png")
on_canvas(render(mono(), 236), 432).save("art/app_icon/layer_mono_432.png")
