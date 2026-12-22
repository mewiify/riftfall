"""Turns source.mp4 (Gabr's video) into Pyre's Detonate sheets and src/client/PyreArt/InfernoFrames.luau.

Run from the repo root: python3 art/HeroSheets/Pyre/Inferno/Pack.py   (needs ffmpeg, numpy, scipy, Pillow)

The clip's backdrop is a fixed dark gradient, so each frame is split into see-through fire that gives back
the original picture exactly when it is drawn over that gradient again.
Full*.png hold every drawing for the hero page. Battle*.png hold the short version used in fights.
"""
import subprocess, pathlib, glob
from multiprocessing import Pool
import numpy as np
from PIL import Image
from scipy import ndimage
import extend as ex

HERE = pathlib.Path(__file__).parent
OUT = HERE.parents[3] / "src/client/PyreArt/InfernoFrames.luau"
SW, SH, TOP = 1080, 608, 656      # the picture inside the portrait video; the rest is blur and caption
CELL = 510                        # four whole canvases fit a 1024 sheet with their gutters
SAME = 1.2                        # mean difference below which two frames count as one drawing
WHITE_FROM = 212                  # video frames (from 1) from here on are the last drawing fading to white, then dark
SHEET = 1024
# Video frame shown at each step of the battle version. The first of AFTER lands with the damage.
BEFORE = [24, 26, 28, 31, 88, 98, 103, 104, 107, 112, 114, 119, 122, 130, 141, 150, 160, 175, 187, 189]
AFTER = [191, 193, 195, 197, 199, 201, 203, 205, 207, 209, 211]
BURNS = 7                         # then this many drawings of it burning away
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(HERE / "source.mp4"), "-vf", f"crop={SW}:{SH}:0:{TOP}",
                      "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
video = np.frombuffer(raw, np.uint8).reshape(-1, SH, SW, 3)
quiet = video[46:62]              # small crosshair, so the median over time and width is pure backdrop
back = np.median(np.concatenate([quiet[:, :, :120], quiet[:, :, -120:]], 2), axis=(0, 2))
k = np.ones(25) / 25
back = np.stack([np.convolve(np.pad(back[:, c], 12, "edge"), k, "valid") for c in range(3)], 1)


def small(frame, size):
    return np.asarray(Image.fromarray(frame).resize(size, Image.LANCZOS)).astype(float)


def backdrop(size):
    ys = (np.arange(size[1]) + .5) / size[1] * SH - .5
    return np.stack([np.interp(ys, np.arange(SH), back[:, c]) for c in range(3)], 1)[:, None, :]


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def lift(picture, bg):
    """Smallest see-through layer that turns bg into picture."""
    d = picture - bg
    light = np.clip(d / (255 - bg), 0, None).max(2)
    dark = np.clip(-d / bg, 0, None).max(2)
    need = np.where(light > .15, np.maximum(light, dark), light)   # ignore shade too dark to see
    need = np.where(d.max(2) < 4, 0, need)                          # and video noise
    need += smooth((need - .78) / .12) * (1 - need)                 # solid paint stays fully solid
    a = np.clip(np.ceil(need * 255) / 255, 0, 1)
    color = np.where(a[..., None] > 0, bg + d / np.maximum(a, 1 / 255)[..., None], 0)
    return np.clip(color, 0, 255), a


def bleed(color, a):
    """Give clear pixels their neighbours' color so scaling never shows a dark rim."""
    solid = a > 0
    color = color.copy()
    for _ in range(3):
        total, count = np.zeros_like(color), np.zeros(a.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            s = np.roll(solid, (dy, dx), (0, 1))
            total += np.roll(color, (dy, dx), (0, 1)) * s[..., None]
            count += s
        new = ~solid & (count > 0)
        color[new] = total[new] / count[new][:, None]
        solid |= new
    return color


def box(a):
    ys, xs = np.where(a > 0.03)
    return max(xs.min() - 2, 0), max(ys.min() - 2, 0), min(xs.max() + 3, a.shape[1]), min(ys.max() + 3, a.shape[0])


def pack(tiles):
    """Tallest first onto shelves; a tile also goes above a shorter one on the same shelf if it fits."""
    order = sorted(range(len(tiles)), key=lambda i: (-tiles[i].shape[0], -tiles[i].shape[1]))
    free, place = [], {}
    for i in order:
        h, w = tiles[i].shape[0], tiles[i].shape[1]
        best = min((f for f in free if f[3] >= w and f[4] >= h), key=lambda f: (f[0], f[4] - h, f[3] - w), default=None)
        if best is None:
            sheet = 1 + max((f[0] for f in place.values()), default=0)
            best = [sheet, 0, 0, SHEET, SHEET]
        else:
            free.remove(best)
        s, x, y, fw, fh = best
        place[i] = (s, x, y)
        if fw - w > 8: free.append([s, x + w, y, fw - w, h])
        if fh - h > 8: free.append([s, x, y + h, fw, fh - h])
    return place


def layer(f, pool, step=None):
    """One video frame on the larger canvas, at the final size."""
    size = (ex.FW, ex.FH)
    clean = ndimage.median_filter(small(video[f - 1], size), (3, 3, 1))     # drops the video's compression specks
    color, a = lift(clean, backdrop(size))
    color, a = ex.extend(f, bleed(color, a), a, pool)
    if step is not None: color, a = ex.burn(color, a, step)
    pre = np.dstack([color * a[..., None], a * 255]).reshape(CELL, 2, CELL, 2, 4).mean((1, 3))
    a = pre[..., 3] / 255
    a[a < .012] = 0
    return pre[..., :3] / np.maximum(a, 1e-6)[..., None] * (a > 0)[..., None], a


def write(name, frames, pool):
    for old in glob.glob(str(HERE / f"{name}*.png")): pathlib.Path(old).unlink()
    tiles, rects = [], []
    with Pool() as workers:
        layers = workers.starmap(layer, [f if isinstance(f, tuple) else (f, pool) for f in frames], 1)
    for color, a in layers:
        color = bleed(color, a)
        x0, y0, x1, y1 = box(a)
        tile = np.dstack([np.clip(color, 0, 255), a * 255])[y0:y1, x0:x1]
        tiles.append(np.pad(tile, ((1, 1), (1, 1), (0, 0)), "edge"))   # one pixel gutter
        rects.append((x0, y0, x1 - x0, y1 - y0))
    place = pack(tiles)
    count = max(p[0] for p in place.values())
    sheets = np.zeros((count, SHEET, SHEET, 4), np.uint8)
    rows = []
    for i, t in enumerate(tiles):
        s, x, y = place[i]
        sheets[s - 1, y:y + t.shape[0], x:x + t.shape[1]] = np.round(t)
        r = rects[i]
        rows.append((s, x + 1, y + 1, r[2], r[3], r[0], r[1]))
    for s in range(count):
        Image.fromarray(sheets[s]).save(HERE / f"{name}{s + 1}.png", optimize=True)
    print(name, len(frames), "drawings", count, "sheets")
    return rows, count


# Hero page: one drawing per distinct frame.
unique, show, last = [], [], None
for f in range(1, WHITE_FROM):
    tiny = small(video[f - 1], (270, 152))
    if last is None or np.abs(tiny - last).mean() >= SAME:
        unique.append(f)
        last = tiny
    show.append(len(unique))
full, fullSheets = write("Full", unique, False)

# How white (or, at the end, how bright) each closing frame is.
hold = video[WHITE_FROM - 2].astype(float)
white = np.median(video[214], axis=(0, 1)).astype(float)
wash = []
for f in range(WHITE_FROM, len(video) + 1):
    now = video[f - 1].astype(float)
    base = hold if f < 214 else np.broadcast_to(back[:, None, :], hold.shape)
    d = white - base
    wash.append(round(float((d * (now - base)).sum() / (d * d).sum()), 3))

uses = BEFORE + AFTER + [(211, True, (i + 1) / (BURNS + 1)) for i in range(BURNS)]
battle, battleSheets = write("Battle", uses, True)

line = lambda r: "\t{ " + ", ".join(str(int(v)) for v in r) + " },\n"
rgb = lambda v: "Color3.fromRGB(%d, %d, %d)" % tuple(int(round(c)) for c in v)
stops = [0, .25, .5, .625, .75, 1]
with open(OUT, "w", newline="\n") as o:
    o.write("-- Generated by art/HeroSheets/Pyre/Inferno/Pack.py. Do not edit by hand.\n")
    o.write("-- Each drawing: sheet, x, y, width, height on the sheet, then its left and top inside the picture.\n")
    o.write("local Frames = {}\nFrames.FPS = 24\n")
    o.write("Frames.white = " + rgb(white) + "\n")
    o.write("-- The clip's own backdrop, top to bottom.\nFrames.backdrop = {\n")
    for s in stops: o.write("\t{ %s, %s },\n" % (s, rgb(back[min(int(s * SH), SH - 1)])))
    o.write("}\n")
    o.write("-- Drawings sit on a square canvas. This is where the video's own picture is inside it, as shares of its side.\n")
    o.write("Frames.picture = { left = %.5f, top = %.5f, width = %.5f, height = %.5f }\n" % (-ex.LEFT / ex.SIZE, -ex.TOP / ex.SIZE, 1080 / ex.SIZE, 608 / ex.SIZE))
    o.write("Frames.full = {\n\tsheets = %d, size = %d,\n" % (fullSheets, CELL))
    o.write("\t-- Drawing shown on each video frame, then how white the picture is on the frames after those.\n")
    o.write("\tshow = { " + ", ".join(map(str, show)) + " },\n\twash = { " + ", ".join(map(str, wash)) + " },\n")
    o.write("\tdrawings = {\n" + "".join("\t" + line(r) for r in full) + "\t},\n}\n")
    o.write("-- hit is the drawing that lands with the damage.\n")
    o.write("Frames.battle = {\n\tsheets = %d, size = %d, hit = %d,\n" % (battleSheets, CELL, len(BEFORE) + 1))
    o.write("\tdrawings = {\n" + "".join("\t" + line(r) for r in battle) + "\t},\n}\nreturn Frames\n")
print("wash", wash, "backdrop", back[::120].round(1).tolist())
