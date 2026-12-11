"""Turns a product photo into a transparent PNG sprite for the app.

    pip install "rembg[cpu]" pillow scipy numpy
    python tools/cutout.py photo.jpg assets/jewellery/my_ring.png
    python tools/cutout.py photo.jpg out.png --crop 100,50,600,700        # x0,y0,x1,y1 (pixels)
    python tools/cutout.py set.jpg out.png --seed 377,727 --seed 424,402  # keep only the pieces
                                                                          # touching these points
    python tools/cutout.py photo.jpg out.png --list                       # print the separate pieces
    python tools/cutout.py set.jpg out.png --piece 1 --piece 2            # keep pieces by number
    python tools/cutout.py wire.jpg out.png --hole-area 0 --alpha-cut 110 # thin wire: no hole fill, no haze

Works best on a photo with a plain background and the piece shot straight on.
The first run downloads a ~180 MB model (needs internet, only once).

After cutting, add the sprite to lib/data/catalog.dart (see README "Add your own jewellery").
"""
import argparse

import numpy as np
from PIL import Image
from scipy import ndimage as ndi


def cut(src, dst, crop=None, seeds=None, pieces=None, max_side=900, hole_area=0.0015, alpha_cut=0, list_only=False):
    from rembg import new_session, remove

    im = Image.open(src).convert("RGB")
    alpha = np.array(remove(im, session=new_session("isnet-general-use")).getchannel("A"))
    if alpha_cut:  # drop faint haze / shadows (useful for thin wire pieces)
        alpha = np.where(alpha < alpha_cut, 0, alpha).astype(np.uint8)
        lab0, n0 = ndi.label(alpha > 0)
        sizes = ndi.sum(alpha > 0, lab0, range(1, n0 + 1))
        for i, sz in enumerate(sizes, 1):  # remove specks smaller than 3 % of the biggest part
            if sz < 0.03 * max(sizes):
                alpha[lab0 == i] = 0
    hard = alpha > 30

    # Separate pieces: join parts that are close together (e.g. chain + pendant).
    joined = ndi.binary_dilation(hard, iterations=9)
    labels, n = ndi.label(joined)
    if list_only:
        for i, sl in enumerate(ndi.find_objects(labels), 1):
            area = int((labels[sl] == i).sum())
            if area > 400:
                print(f"piece {i}: x {sl[1].start}-{sl[1].stop}, y {sl[0].start}-{sl[0].stop}, area {area}")
        return
    keep = np.ones_like(hard)
    if seeds or pieces:
        keep = np.zeros_like(hard)
        for i in pieces or []:
            keep |= labels == i
    if seeds:
        for x, y in seeds:
            lab = labels[y, x]
            if lab == 0:  # seed landed on a gap: pick the closest piece
                ys, xs = np.nonzero(joined)
                j = np.argmin((xs - x) ** 2 + (ys - y) ** 2)
                lab = labels[ys[j], xs[j]]
            keep |= labels == lab
    keep &= ndi.binary_dilation(hard, iterations=12)

    # White pearls / clear crystals are "see-through" to the model: fill small holes
    # (but not big gaps such as the inside of a bracelet).
    solid = ndi.binary_closing(hard & keep, iterations=2)
    empty, m = ndi.label(~solid)
    limit = hole_area * hard.size
    for i in range(1, m + 1):
        comp = empty == i
        touches_border = comp[0].any() or comp[-1].any() or comp[:, 0].any() or comp[:, -1].any()
        if not touches_border and comp.sum() < limit:
            solid |= comp
    out_alpha = np.where(solid, 255, alpha)
    out_alpha = np.where(keep, out_alpha, 0).astype(np.uint8)

    rgba = Image.fromarray(np.dstack([np.array(im), out_alpha]), "RGBA")
    if crop:
        rgba = rgba.crop(crop)
    bbox = rgba.getbbox()
    if bbox:
        rgba = rgba.crop(bbox)
    rgba.thumbnail((max_side, max_side), Image.LANCZOS)
    rgba.save(dst)
    print("saved", dst, rgba.size)


def _point(s):
    x, y = s.split(",")
    return int(x), int(y)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("src")
    p.add_argument("dst", nargs="?")
    p.add_argument("--crop", type=lambda s: tuple(int(v) for v in s.split(",")))
    p.add_argument("--seed", action="append", type=_point)
    p.add_argument("--piece", action="append", type=int, help="keep piece number N from --list")
    p.add_argument("--max-side", type=int, default=900)
    p.add_argument("--hole-area", type=float, default=0.0015, help="fill holes smaller than this share of the image (0 = off)")
    p.add_argument("--alpha-cut", type=int, default=0, help="e.g. 110 removes faint shadows / haze")
    p.add_argument("--list", action="store_true", dest="list_only")
    a = p.parse_args()
    if not a.list_only and not a.dst:
        p.error("dst is required unless --list is used")
    cut(a.src, a.dst, a.crop, a.seed, a.piece, a.max_side, a.hole_area, a.alpha_cut, list_only=a.list_only)
