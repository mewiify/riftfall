"""Draws what the video's frame cuts off: the pillar and dome above it, the ring's sides, the glow around it.

extend(frame, layer) takes the see-through layer lifted from one video frame and returns it on a larger canvas.
Pixels inside the video's frame stay as they are, apart from its hard side edges. Units are video pixels.
"""
import numpy as np
from scipy import ndimage as nd

LEFT, TOP, SIZE = -108, -566, 1296      # the canvas: a square around the 1080 x 608 picture
SCALE = 1020 / SIZE                     # working size, twice the final one
N = 1020
CX, FLOOR = 540, 372
YELLOW, AMBER, ORANGE, RED, WHITE = (np.array(c, float) for c in
    ((246, 235, 22), (252, 178, 24), (232, 104, 22), (240, 54, 18), (255, 255, 248)))
X, Y = np.meshgrid((np.arange(N) + .5) / SCALE + LEFT, (np.arange(N) + .5) / SCALE + TOP)
X, Y = X.astype(np.float32), Y.astype(np.float32)
FX, FY = round(-LEFT * SCALE), round(-TOP * SCALE)
FW, FH = round(1080 * SCALE), round(608 * SCALE)


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def noise(seed, size):
    """Even 0..1 noise that tiles, stretched upward like flame."""
    r = np.random.default_rng(seed).random((N, N))
    g = sum(w * (lambda q: (q - q.mean()) / q.std())(nd.gaussian_filter(r, (size * k * 1.5, size * k), mode="wrap"))
            for k, w in ((1, 1), (.45, .5), (.2, .22)))
    return np.argsort(np.argsort(g.ravel())).reshape(N, N) / (N * N)


FLAME, BURN = noise(3, 26), noise(8, 34)
wave = lambda t, seed: sum(np.sin(t * f + seed * p) * a for f, p, a in ((1, 1.7, .5), (2.3, 2.9, .3), (4.1, 4.3, .2)))


def over(base, color, alpha):
    """Put a layer on top of base (premultiplied RGBA, 0..1 alpha)."""
    a = alpha[..., None]
    return base * (1 - a) + np.concatenate([np.broadcast_to(color, alpha.shape + (3,)) * a, a], 2)


def toon(base, inside, fill, line=5, glow=26):
    """A flat shape with the video's thin orange outline and soft orange glow. inside: signed pixels, + within."""
    base = over(base, np.array([255., 130, 40]), .55 * np.exp(-np.clip(-inside, 0, None) / glow) * (inside < 0))
    base = over(base, ORANGE, smooth(inside / 2 + .5))
    return over(base, fill, smooth((inside - line) / 2 + .5))


def signed(mask):
    return (nd.distance_transform_edt(mask) - nd.distance_transform_edt(~mask)) / SCALE


def half_width(px, row):
    """How far the solid yellow reaches from the center on one row of the frame."""
    r = px[round(row * SCALE)]
    on = np.where((r[:, 3] > .8) & (r[:, 0] > 200) & (r[:, 1] > 185) & (r[:, 2] < 120))[0]
    return 0 if len(on) < 6 else float(np.clip(max(CX - on[0] / SCALE, on[-1] / SCALE - CX), 0, 520))


def ring(base, f, px):
    """The burst's ring where it is wider than the frame."""
    a = np.interp(f, [190, 193, 199, 203, 211], [542, 522, 545, 555, 588])
    cy = np.interp(f, [190, 193, 195, 199, 203, 211], [235, 200, 187, 150, 131, 108])
    b = 190 if f == 190 else (cy - 6) / np.sqrt(1 - min(half_width(px, 6) / a, .88) ** 2)
    return toon(base, signed(((X - CX) / a) ** 2 + ((Y - cy) / b) ** 2 < 1), YELLOW)


def dome(base, f, px):
    """The burst above the frame, sitting inside the ring."""
    grow = np.interp(f, [190, 191, 193, 195, 198, 201, 205, 211], [0, 150, 250, 320, 375, 395, 405, 418])
    half = half_width(px, 6)
    if grow <= 0 or half <= 0: return base
    t = f * .16
    wide = max(half * .95, np.interp(f, [191, 195, 199], [235, 330, 360]))
    foot = 70
    ang = np.arctan2((foot - Y) / (grow + foot), (X - CX) / wide)
    # Round puffs along the edge, slowly rolling, with a few taller licks of flame between them.
    puff = .105 * np.abs(np.sin(ang * 4.5 + .35 * np.sin(t))) ** .7 + .05 * np.abs(np.sin(ang * 10 + 1.1 + t)) ** .8
    lick = .10 * np.clip(np.sin(ang * 13 - 2 * t) + wave(ang * 5 + t, 2) - .75, 0, 1)
    rise = smooth((foot - Y) / 160)
    r = (np.abs((X - CX) / wide) ** 2.25 + (np.abs(Y - foot) / (grow + foot)) ** 2.1) ** (1 / 2.17)
    limit = 1 + (puff + lick - .06) * rise + np.clip(490 / wide - 1, 0, .2) * smooth((Y + 55) / 100) ** 2   # flares out into the ring at its foot
    inside = signed((r < limit) & (Y < foot + 4))
    shape = toon(np.zeros((N, N, 4)), inside, YELLOW)
    # Amber shade under the puffs and hot streaks torn out of the shell, drawn like the video's dark notches.
    drift = np.roll(FLAME, -int(f * 9), 0)
    up = smooth((-Y - 25) / 120)
    shade = smooth((r - (limit - .02 - .17 * up * (.35 + drift))) / .015) * up
    shape = over(shape, AMBER, shade * smooth((inside - 5) / 2 + .5))
    tear = (drift > .90 - .05 * smooth((r - .5) / .4)) & (r > .42)
    tear = smooth(signed(tear) / 2 + .5) * up * smooth((inside - 12) / 3)
    shape = over(shape, ORANGE, tear)
    out = shape + base * (1 - shape[..., 3:])
    ringed = (base[..., 3] > .97) & (np.abs(base[..., 1] - YELLOW[1]) < 14) & (inside < 7)
    out[ringed] = base[ringed]                              # the dome's outline and glow stop at the ring
    return out


def embers(base, f):
    rng = np.random.default_rng(5)
    for i in range(22):
        side, speed, lift, born, size = rng.uniform(-1, 1), rng.uniform(.6, 1), rng.uniform(.6, 1), rng.uniform(192, 202), rng.uniform(5, 13)
        a = (f - born) / 24
        life = rng.uniform(.6, 1.1)
        if not 0 < a < life: continue
        k = 1 - np.exp(-3.2 * a)
        x, y = CX + side * (330 + 260 * speed * k), 60 - lift * 640 * k + 260 * a * a
        s = size * (1 - (a / life) ** 2)
        d = s - np.hypot(X - x, (Y - y) * .7)
        if s > 1.5: base = toon(base, d, YELLOW, 2.5, 7)
    return base


def pillar(base, f, px):
    """Carry whatever solid fire crosses the top edge upward, tapering into tongues."""
    row = px[2:7].mean(0)
    rgb = row[:, :3]
    solid = ((row[:, 3] > .75) | ((f >= 118) & (row[:, 3] > .45) & (rgb.max(1) - rgb.min(1) > 195))) & ((rgb.max(1) - rgb.min(1) > (108 if 105 <= f <= 107 else 150)) | (rgb.min(1) > 215))
    late = 150 <= f < 190                                   # one pillar left, with a white core that splits it
    if late: solid &= np.abs(np.arange(FW) / SCALE - 540) < 60
    solid = nd.binary_closing(np.pad(solid, 14), iterations=12 if late else 4)[14:-14]
    marks, count = nd.label(solid)
    for i in range(1, count + 1):
        on = np.where(marks == i)[0]
        w = len(on) / SCALE
        if w < 6 or w > 420: continue
        c = (on[0] + on[-1] + 1) / 2 / SCALE
        star = f < 24
        below = px[round(5 * SCALE):round(45 * SCALE), max(int(c * SCALE) - 2, 0):int(c * SCALE) + 3, 3].mean(1).min()
        height = np.clip(w * 4.2, 60, 200) if star else np.clip(w * 5.5, 70, 480)
        if not star and below < .4: height = w * .9           # a loose drop just gets its round top back
        t = np.clip(-Y / height, 0, 1.2)
        lean = (c - 568) / 262 * -Y if star else 0          # the star's rays keep pointing away from its middle
        sway = wave(t * 5 - f * .5, i) * w * .13 * smooth(t * 2.5)
        slim = np.clip(1 - t, 0, 1) ** .5 * (1 + .2 * wave(t * 9 + f * .7, i + 3) * smooth(t * 3))
        at = c + (X - c - lean - sway) / np.maximum(slim, .02)
        room = 10 / np.maximum(slim, .25)
        col = np.clip((at * SCALE).astype(int), 0, FW - 1)
        live = (np.abs(at - c) < w / 2 + room) & (Y < 11) & (t < 1)
        base = over(base, row[col][..., :3], row[col][..., 3] * live)
    return base


def wide_ring(f):
    return f == 190 or f >= 193


def side_cut(f):
    """Where the usable picture starts at its left edge: later frames have a hard cut inside the frame."""
    return 28 if wide_ring(f) else 5


def glow(px, f):
    """What carries on past the frame's edges: soft light everywhere, and solid fire at the sides as short tongues."""
    cut = side_cut(f)
    pre = np.dstack([px[..., :3] * px[..., 3:], px[..., 3]])
    rgb = px[..., :3]
    solid = (px[..., 3] > .5) & (((rgb.min(2) < 70) & (rgb.max(2) - rgb.min(2) > 110)) | (rgb.min(2) > 215))
    solid &= (np.arange(FH) / SCALE < FLOOR - 15)[:, None]
    shell = solid & (px[..., 1] > .8 * px[..., 0]) & (px[..., 2] < 60) if wide_ring(f) else solid
    soft = np.where(shell[..., None], np.array([255 * .3, 130 * .3, 40 * .3, .3]), pre)
    top = nd.gaussian_filter1d(soft[5:9].mean(0), 14 if f >= 118 else 5, axis=0, mode="nearest") * (f > 23)
    lx, rx = round(cut * SCALE), round((1080 - cut) * SCALE)
    left = nd.gaussian_filter1d(soft[:, lx:lx + 5].mean(1), 5, axis=0, mode="nearest")
    right = nd.gaussian_filter1d(soft[:, rx - 5:rx].mean(1), 5, axis=0, mode="nearest")
    xi = np.clip(np.arange(N) - FX, lx, rx - 1)
    yi = np.clip(np.arange(N) - FY, 0, FH - 1)
    out = np.where((Y < 11)[..., None], top[xi][None], 0)
    out = np.where(((X < cut + 42) & (Y >= 11))[..., None], left[yi][:, None], out)
    out = np.where(((X > 1038 - cut) & (Y >= 11))[..., None], right[yi][:, None], out)
    bottom = nd.gaussian_filter1d(pre[FH - 8:FH - 3].mean(0), 5, axis=0, mode="nearest")
    out = np.where(((Y > 598) & (X >= cut + 6) & (X <= 1074 - cut))[..., None], bottom[xi][None], out)
    x = np.clip(np.abs(X - CX) - 510, 0, None)
    up = np.clip(-Y, 0, None) * (1 if f < 118 else 4) * (1 + (np.abs(X - CX) / 360) ** 2)     # rounder toward the sides
    out = out * (np.exp(-(up / 150) ** 2) * smooth(1 - x / 138))[..., None]
    return out


def taper(px, f):
    """The picture's left and right ends drawn out to a point, so nothing stops at a straight edge."""
    pre = np.dstack([px[..., :3] * px[..., 3:], px[..., 3]]).astype(np.float32)
    lo, hi = (-95, 150) if f < 118 else (-70, 46 if f < 127 else 85)
    mid = 330
    if f >= 127:                                            # aim at the ring's own tip
        tip = (px[..., 1] > .72 * px[..., 0]) & (px[..., 0] > 120) & (px[..., 2] < 100) & (px[..., 3] > .4)
        ys, xs = np.where(tip[round(60 * SCALE):round(340 * SCALE), :round(60 * SCALE)])
        if len(ys) > 40: mid = np.clip(ys[xs <= xs.min() + 12].mean() / SCALE + 60, 180, 335)
    out = np.zeros((N, N, 4), np.float32)
    for left in (True, False):
        x = X if left else 1080 - X
        t = np.clip((x - lo) / (hi - lo), 0, 1)
        slim = np.clip(t * (2 - t), 1e-6, 1) ** (.8 if f < 118 else .55)
        sx = np.maximum(x, 7)
        slim = slim + (1 - slim) * smooth((Y - mid) / (FLOOR + 12 - mid))    # the floor light is not pinched
        sy = mid + (Y - mid) / slim
        up = np.clip(6 - sy, 0, None) * slim * (1 if f < 118 else 4) * (1 + (np.abs(X - CX) / 360) ** 2)
        above = np.exp(-(up / 150) ** 2)
        if f >= 118:                                        # past the frame only the ring's tip and floor light carry on
            start = 60 if f < 191 else 24
            above = above * (1 - smooth((start - x) / (start - 7)) * (1 - smooth((75 - (mid - sy)) / 30)))
        sy = np.clip(sy, 6, 603)
        at = [(sy * SCALE - .5), ((sx if left else 1080 - sx) * SCALE - .5)]
        use = (x < hi) & (x > lo)
        fade = smooth((x - lo) / (7 - lo)) if f >= 118 else smooth((x - lo) / 70)
        fade = fade * above
        for c in range(4):
            out[..., c][use] = nd.map_coordinates(pre[..., c], [at[0][use], at[1][use]], order=1, mode="nearest") * fade[use]
    return out, (X < hi) | (X > 1080 - hi)


def extend(f, color, alpha, pool):
    """pool: soften the floor light into a pool, for fights, instead of a full floor."""
    px = np.dstack([color, alpha])
    if f >= 118:                                            # the ring is symmetric; its right side is dimmed by the video
        flip = px[:, np.clip(round(2 * CX * SCALE) - 1 - np.arange(FW), 0, FW - 1)]
        k = smooth((np.arange(FW) / SCALE - 905) / 30)[None, :, None]
        pre, preflip = (np.dstack([p[..., :3] * p[..., 3:], p[..., 3]]) for p in (px, flip))
        mix = pre * (1 - k) + preflip * k
        px = np.dstack([mix[..., :3] / np.maximum(mix[..., 3:], 1e-6), mix[..., 3]])
    small = f < 104
    out = np.zeros((N, N, 4)) if small and f > 23 else glow(px, f)
    if f < 191: out = pillar(out, f, px)
    cut = side_cut(f)
    inside = smooth(np.minimum(np.minimum(X - cut, 1080 - cut - X) / (40 if wide_ring(f) else 5), np.minimum(Y - 5, 606 - Y) / 5))[..., None] if not small or f < 24 else 1.
    burst = np.zeros((N, N, 4))
    if f >= 190: burst = embers(burst, f)
    if wide_ring(f): burst = ring(burst, f, px)
    if f >= 191: burst = dome(burst, f, px)
    whole = np.zeros((N, N, 4))
    whole[FY:FY + FH, FX:FX + FW] = np.dstack([px[..., :3] * px[..., 3:], px[..., 3]])
    if not small and not wide_ring(f):
        ends, where = taper(px, f)
        whole[where] = ends[where]
        out[where] = 0
        inside = np.where(where[..., None], 1., inside)
    if f >= 191:                                            # paint out the ring's top outline where the dome rises from it
        paint = (whole[..., 3] > .9) & (whole[..., 1] > 190) & (whole[..., 2] < 150)
        paint &= nd.uniform_filter1d(paint.astype(np.float32), 9, axis=0, origin=-4) > .95
        edge = np.where(paint.any(0), Y[paint.argmax(0), 0], -999)
        solid = nd.gaussian_filter(((burst[..., 3] > .97) & (np.abs(burst[..., 1] - YELLOW[1]) < 14)).astype(np.float32), 2)
        front = smooth((edge[None] + 20 - Y) / 10) * smooth((solid - .5) / .4)
        whole = over(whole, YELLOW, front * (Y < 90))
    if wide_ring(f):                                        # and its ragged side outline, where the clean ring covers it
        ringed = nd.gaussian_filter(((burst[..., 3] > .97) & (np.abs(burst[..., 1] - YELLOW[1]) < 14)).astype(np.float32), 2)
        whole = over(whole, YELLOW, smooth((ringed - .5) / .4) * smooth((92 - np.minimum(X, 1080 - X)) / 30))
    # Near the frame's top and sides the burst still shows behind the picture, so the two meet without a gap.
    near = np.maximum(smooth((85 - Y) / 25), smooth((100 - np.minimum(X, 1080 - X)) / 60))
    whole = whole + burst * (1 - whole[..., 3:]) * near[..., None]
    # Past the edge the carried-on fire, inside it only the picture.
    out = burst + out * (1 - burst[..., 3:])
    out = out * (1 - inside) + whole * inside
    if not small:
        if pool:
            reach = 175 * np.sqrt(np.clip(1 - ((X - CX) / 640) ** 2, 0.0001, 1))
            out = out * smooth(1 - (Y - FLOOR) / reach)[..., None]
        else:
            out = out * smooth((SIZE + TOP - Y) / 118)[..., None]
    out[..., :3] /= np.maximum(out[..., 3:], 1e-6)
    return np.clip(out[..., :3], 0, 255), np.clip(out[..., 3], 0, 1)


def burn(color, alpha, step):
    """The last drawing burning away from its edges inward. step runs from 0 to 1."""
    far = np.hypot((X - CX) / 620, (Y - 330) / 880)
    solid = alpha > .8
    field = .5 * np.roll(BURN, -int(step * 120), 0) + .72 * far
    left = 1.0 - .86 * step - field                       # how long each spot still has
    out = color.copy()
    for reach, tone in ((.34, YELLOW), (.17, AMBER), (.10, ORANGE), (.045, RED)):
        out = np.where((left[..., None] < reach) & solid[..., None], tone, out)
    return out, alpha * np.where(solid, smooth(left / .012 + .5), 1 - smooth(step * (6 - 4.7 * smooth((Y - FLOOR + 50) / 60))))
