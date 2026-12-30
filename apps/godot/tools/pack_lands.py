"""One world map wears the grounds, rock and props of three lands (docs/world-map.md): this puts what tools/blender/world_render.py made for each
land (tools/blender/world_lands/<land>/) into the pictures the game loads. Run from apps/godot after `world_render.py land` or `pack`:

  python3 tools/pack_lands.py     art/world/grounds.webp (6 slices a land), cliff.webp (one slice a land), props.webp, data/world-art.json
"""

import json
import os

from PIL import Image

LANDS = ("algeria", "vietnam", "island")  # the order the shader and LandLook.IDS count them in
FROM = os.path.join("tools", "blender", "world_lands")


def stack(name, mode, quality):
    parts = [Image.open(os.path.join(FROM, land, name)).convert(mode) for land in LANDS]
    out = Image.new(mode, (max(p.width for p in parts), sum(p.height for p in parts)))
    tops, y = [], 0
    for p in parts:
        out.paste(p, (0, y))
        tops.append(y)
        y += p.height
    out.save(os.path.join("art", "world", name), quality=quality, method=6, **({"exact": True} if mode == "RGBA" else {}))
    return out.size, tops


def main():
    stack("grounds.webp", "RGB", 93)
    stack("cliff.webp", "RGB", 93)
    (w, h), tops = stack("props.webp", "RGBA", 93)
    frames, px = {}, None
    for land, top in zip(LANDS, tops):
        data = json.load(open(os.path.join(FROM, land, "world-art.json")))
        px = data["px"]
        for name, f in data["frames"].items():
            frames["%s/%s" % (land, name)] = {**f, "y": f["y"] + top}
    json.dump({"px": px, "w": w, "h": h, "frames": frames}, open(os.path.join("data", "world-art.json"), "w"), indent=1, sort_keys=True)
    print("lands packed", w, h, len(frames), "props")


if __name__ == "__main__":
    main()
