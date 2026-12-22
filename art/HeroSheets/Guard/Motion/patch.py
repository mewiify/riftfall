"""Make the Black Tower atlas ready for a moving arm, and pack it into src/client/GuardArt/Tower1-9.

The cut was made for a pose where his near arm never moves, so the chest has no torso behind the arm and
the shoulder cloth still carries a strip of the arm. This fills the torso by reflecting the armor, belt and
tabard beside the gap, and clears the arm strip off the cloth. BlackTower/Atlas.png stays the original;
the result is Motion/Atlas.png.

    python art/HeroSheets/Guard/Motion/patch.py           # write Motion/Atlas.png and the Tower modules
    python art/HeroSheets/Guard/Motion/patch.py --check   # only write the atlas and a before/after picture

Needs Python 3 with Pillow, numpy and zstandard.
"""
import base64
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

import rig

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
LAYERS = {layer["name"]: layer for layer in rig.LAYOUT["layers"]}


def cover(atlas, name, ax, ay):
    """Alpha of piece `name` at artboard points (arrays), as drawn in the rest pose."""
    layer = LAYERS[name]
    rx, ry, rw, rh = rig.REGIONS[name]
    u = (ax - layer["left"]) / layer["width"] * rw
    v = (ay - layer["top"]) / layer["height"] * rh
    inside = (u >= 0) & (u < rw) & (v >= 0) & (v < rh)
    ui = np.clip(u.astype(int), 0, rw - 1) + rx
    vi = np.clip(v.astype(int), 0, rh - 1) + ry
    return np.where(inside, atlas[vi, ui, 3], 0)


def grid(name):
    """Artboard coordinates of every pixel of a piece's atlas region."""
    layer = LAYERS[name]
    rx, ry, rw, rh = rig.REGIONS[name]
    xs = layer["left"] + (np.arange(rw) + 0.5) / rw * layer["width"]
    ys = layer["top"] + (np.arange(rh) + 0.5) / rh * layer["height"]
    return np.meshgrid(xs, ys)


def dilate(mask, r):
    img = Image.fromarray((mask * 255).astype(np.uint8))
    return np.array(img.filter(ImageFilter.MaxFilter(r * 2 + 1))) > 0


def fill_chest(atlas):
    rx, ry, rw, rh = rig.REGIONS["Chest"]
    piece = atlas[ry:ry + rh, rx:rx + rw].astype(np.float32)
    ax, ay = grid("Chest")
    arm = (cover(atlas, "Forearm", ax, ay) > 0) | (cover(atlas, "Gauntlet", ax, ay) > 0)
    # Everything the arm hid is replaced, smeared or not, plus what the cloth hid beside the torso.
    cloth = dilate(cover(atlas, "Mantle", ax, ay) > 0, 3) & (ax > 512)
    hole = (dilate(arm, 4) | cloth) & (ay < 1062) & (ay > 630)
    alpha = piece[:, :, 3]
    solid = (alpha >= 250) & ~hole
    out = piece.copy()
    filled = np.zeros_like(hole)
    # Copy the torso beside the gap sideways, one panel's width at a time: pleats stay upright and the
    # belt runs on without a mirrored buckle.
    shift = 58
    for y in range(rh):
        for x in np.nonzero(hole[y])[0]:
            src = x + shift
            while src < rw and not solid[y, src]:
                src += shift // 2
            if src < rw:
                out[y, x, :3] = piece[y, src, :3]
                out[y, x, 3] = 255
                filled[y, x] = True
    # soften the seam: blend the filled pixels and a few beside them with a small blur of the result
    seam = dilate(filled, 2) & (out[:, :, 3] > 0)
    blurred = np.array(Image.fromarray(out.astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.1))).astype(np.float32)
    out[seam, :3] = out[seam, :3] * 0.45 + blurred[seam, :3] * 0.55
    # a touch darker: it sits in the arm's shadow
    out[filled, :3] *= 0.86
    atlas[ry:ry + rh, rx:rx + rw] = np.clip(out, 0, 255).astype(np.uint8)
    return int(filled.sum())


# The outer edge of the cloth's gold border, as (row, column) points in the Mantle's atlas region. Everything
# right of it is the arm the cut carried along.
MANTLE_EDGE = [(0, 142), (15, 137), (25, 120), (37.5, 107.5), (50, 96), (65, 86), (82.5, 77), (95, 74.5),
               (112.5, 71), (125, 67.5), (140, 62.5), (155, 56), (167, 50)]


def clear_mantle(atlas):
    """The cloth hangs over the arm; cut the arm strip off along the cloth's own border."""
    rx, ry, rw, rh = rig.REGIONS["Mantle"]
    piece = atlas[ry:ry + rh, rx:rx + rw].astype(np.float32)
    rows = [p[0] for p in MANTLE_EDGE]
    cols = [p[1] for p in MANTLE_EDGE]
    edge = np.interp(np.arange(rh) + 0.5, rows, cols)[:, None]
    xs = np.arange(rw)[None, :] + 0.5
    # one pixel of antialiasing across the cut
    keep = np.clip(edge - xs + 0.5, 0, 1)
    before = piece[:, :, 3] > 0
    piece[:, :, 3] *= keep
    gone = before & (piece[:, :, 3] <= 0)
    # the cloth has a dark outline everywhere else: give the new edge one too
    rim = (xs > edge - 1.5) & (keep > 0) & (piece[:, :, 3] > 0)
    piece[rim, :3] *= 0.6
    atlas[ry:ry + rh, rx:rx + rw] = np.clip(piece, 0, 255).astype(np.uint8)
    return int(gone.sum())


def pack(atlas):
    import zstandard
    raw = atlas.tobytes()
    text = base64.b64encode(zstandard.ZstdCompressor(level=19).compress(raw)).decode()
    size = 130000
    chunks = [text[i:i + size] for i in range(0, len(text), size)]
    assert len(chunks) <= 9, "the atlas no longer fits in Tower1-9"
    while len(chunks) < 9:
        chunks.append("")
    for i, chunk in enumerate(chunks):
        with open(os.path.join(REPO, "src", "client", "GuardArt", "Tower%d.luau" % (i + 1)), "w", newline="\n") as f:
            f.write('return "%s"\n' % chunk)


def main(argv):
    source = np.array(Image.open(os.path.join(rig.TOWER, "Atlas.png")).convert("RGBA"))
    atlas = source.copy()
    print("chest pixels filled:", fill_chest(atlas))
    print("cloth pixels cleared:", clear_mantle(atlas))
    Image.fromarray(atlas).save(os.path.join(HERE, "Atlas.png"))
    if "--check" not in argv:
        pack(atlas)
        print("packed Tower1-9")


if __name__ == "__main__":
    main(sys.argv[1:])
