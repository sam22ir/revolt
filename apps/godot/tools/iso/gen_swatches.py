"""Generate the seven painted material swatches for the iso test scene with gpt-image-2 through the Relay.

Run from the repo root (Python 3, Pillow):  python3 apps/godot/tools/iso/gen_swatches.py [kind ...]
Writes art/raw/iso_test/materials/<kind>.webp (1024 px). Existing files are skipped unless named on the command line.
Each call is one paid generation: the budget is decided by the caller. The Relay key is injected by the network proxy,
so the request sends the placeholder Bearer value only; never store a real key in this file or in the repo.
"""
import base64
import io
import json
import os
import sys
import urllib.error
import urllib.request

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
OUT = os.path.join(ROOT, "art", "raw", "iso_test", "materials")
URL = "https://codex-relay.codes/v1/images/generations"

STYLE = (
    "Seamless tileable square texture, front-on, flat even light, no objects, no text, no ornament or mosaic; "
    "painted with LARGE soft gouache brush strokes, very low contrast, few details, muted dusty colours like a "
    "sunlit dusty mountain camp; reads well when small. "
)
SWATCHES = {
    "roof": "Muted dusty terracotta clay roof tiles, large tiles, faded, not saturated.",
    "wall": "Warm lime whitewash wall, warm cream to light ochre (not green, not yellow-green, not grey), with soft broad streaks of dust at the bottom.",
    "wood": "Sun-bleached warm grey-brown planks, broad strokes.",
    "canvas": "Plain woven canvas cloth, pale dusty ochre, soft large brush strokes, very low contrast, no pattern, no checks, no squares, no mosaic, no grid, no texture of tiles.",
    "stone": "Warm sandstone blocks, soft.",
    "foliage": "Muted olive-green pine needles, mid value, soft clumps of one green, no camouflage blotches, no grey or purple patches.",
    "cloth": "Dusty khaki burlap.",
    "ash": "Ash-grey wool cloth, a cool neutral grey with a faint warm tint (not olive, not green, not khaki), soft broad brush strokes, very low contrast, no pattern.",
}


def generate(prompt: str) -> bytes:
    body = json.dumps({"model": "gpt-image-2", "prompt": prompt, "size": "1024x1024", "n": 1}).encode()
    req = urllib.request.Request(URL, data=body, method="POST", headers={
        "Authorization": "Bearer proxy-injected", "Content-Type": "application/json"})
    try:
        resp = urllib.request.urlopen(req, timeout=400)
        data = resp.read()
    except urllib.error.HTTPError as err:
        raise SystemExit(f"HTTP {err.code}: {err.read()[:300]!r}")
    j = json.loads(data)
    if "error" in j or not j.get("data"):
        raise SystemExit(f"relay error body: {str(j)[:300]}")
    item = j["data"][0]
    if item.get("b64_json"):
        return base64.b64decode(item["b64_json"])
    return urllib.request.urlopen(item["url"], timeout=120).read()


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    named = sys.argv[1:]
    for kind in named or list(SWATCHES):
        path = os.path.join(OUT, kind + ".webp")
        if not named and os.path.exists(path):
            print("skip", kind, flush=True)
            continue
        raw = generate(STYLE + SWATCHES[kind])
        img = Image.open(io.BytesIO(raw)).convert("RGB").resize((1024, 1024), Image.LANCZOS)
        img.save(path, "WEBP", quality=90, method=6)
        print("saved", path, os.path.getsize(path), flush=True)


if __name__ == "__main__":
    main()
