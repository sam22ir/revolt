"""Cuts the modern vehicles (tank, canvas truck, container hauler, flatbed) out of the era style boards into
art/camp_modern/vehicles/*.webp: keys out the navy backdrop and its shadow, keeps the biggest pieces, fades the edge. Boards in the
project files: era-modern-models/style-board-v2.png and batch-a-board.png. Needs Pillow, numpy and scipy; run from apps/godot."""

import os
from PIL import Image, ImageFilter
import numpy as np
from scipy import ndimage as ndi
def key(path, box, name, width):
    im=Image.open(path).convert("RGB").crop(box)
    a=np.asarray(im).astype(float)
    bg=np.array([22,30,46.])
    d=np.sqrt(((a-bg)**2).sum(2))
    bluish=(a[...,2]-a[...,0])>14
    shadow=(a.sum(2)<bg.sum()+10)&(bluish|(a.sum(2)<70))
    m=(d>28)&~shadow
    m=ndi.binary_opening(m,iterations=2)
    lab,n=ndi.label(m)
    sizes=ndi.sum(m,lab,range(1,n+1))
    keep=np.isin(lab,[i+1 for i,s in enumerate(sizes) if s>sizes.max()*0.01])
    keep=ndi.binary_fill_holes(keep)
    al=Image.fromarray((keep*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
    out=im.convert("RGBA"); out.putalpha(al)
    bb=out.getchannel("A").point(lambda v:255 if v>20 else 0).getbbox()
    out=out.crop(bb)
    h=round(out.height*width/out.width)
    out=out.resize((width,h),Image.LANCZOS)
    out.save(name, quality=90, method=6); print(name,out.size)
S="/mnt/project-files/era-modern-models/"
BOARDS = os.environ.get("BOARDS", "/mnt/project-files/era-modern-models/")
OUT = "art/camp_modern/vehicles/"
if __name__ == "__main__":
    key(BOARDS + "style-board-v2.png", (1150, 200, 2080, 820), OUT + "tank.webp", 120)
    key(BOARDS + "style-board-v2.png", (2150, 200, 2960, 820), OUT + "truck.webp", 126)
    key(BOARDS + "batch-a-board.png", (1105, 90, 1470, 400), OUT + "hauler.webp", 120)
    key(BOARDS + "batch-a-board.png", (1620, 150, 1960, 390), OUT + "flatbed.webp", 102)
