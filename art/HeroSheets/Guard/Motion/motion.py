"""Clip authoring for Guard: eased keys, waves, spring follow-through, and the 60 fps bake.

A clip is a set of channels. Each channel is the sum of its key tracks and waves:
  c.k("Chest.r", (0, 0), (0.2, -6, "io"), (0.4, 9, "out"))   # time, value, ease into this key
  c.w("Chest.y", wave(2.4, 3))                                 # any function of time
Cloth (pennant, cape, mantle) then gets springs on top, driven by how its hinge actually moves.
"""
import math

import rig

FPS = 60

GLOBAL = {"x": 0.0, "y": 0.0, "sx": 1.0, "sy": 1.0, "fade": 1.0, "dash": 0.0, "shade": 0.0}


def _back(t):
    c1 = 1.70158
    c3 = c1 + 1
    return 1 + c3 * (t - 1) ** 3 + c1 * (t - 1) ** 2


EASE = {
    "lin": lambda t: t,
    "in": lambda t: t * t,
    "in3": lambda t: t * t * t,
    "out": lambda t: 1 - (1 - t) ** 2,
    "out3": lambda t: 1 - (1 - t) ** 3,
    "io": lambda t: 4 * t ** 3 if t < 0.5 else 1 - (-2 * t + 2) ** 3 / 2,
    "sine": lambda t: -(math.cos(math.pi * t) - 1) / 2,
    "back": _back,
    "hold": lambda t: 0.0 if t < 1 else 1.0,
}


def track_value(keys, t):
    if t <= keys[0][0]:
        return keys[0][1]
    for i in range(1, len(keys)):
        k = keys[i]
        if t <= k[0]:
            a = keys[i - 1]
            span = k[0] - a[0]
            u = 1.0 if span <= 0 else (t - a[0]) / span
            ease = EASE[k[2] if len(k) > 2 else "io"]
            return a[1] + (k[1] - a[1]) * ease(u)
    return keys[-1][1]


def wave(period, amp, phase=0.0):
    return lambda t: amp * math.sin(2 * math.pi * (t / period + phase))


def envelope(keys):
    """A 0..1 weight over time, for fading a wave in and out."""
    return lambda t: track_value(keys, t)


def times(fn, weight):
    return lambda t: fn(t) * weight(t)


# Cloth that trails behind the figure: hinge stiffness, damping, how hard motion pushes it, limits.
CLOTH = {
    "Pennant": {"freq": 2.3, "damp": 0.32, "gain": 0.55, "follow": 0.85, "low": -34, "high": 30},
    "Cape": {"freq": 2.8, "damp": 0.42, "gain": 0.32, "follow": 0.55, "low": -14, "high": 16},
    "Mantle": {"freq": 3.4, "damp": 0.45, "gain": 0.22, "follow": 0.4, "low": -5, "high": 4},
}
_PIECE = {p["name"]: p for p in rig.PIECES}


class Clip:
    def __init__(self, name, length, about, loop=False, hold=False, contact=None, stop=None,
                 after=None, blend=None, cloth=1.0):
        self.name, self.length, self.about = name, length, about
        self.loop, self.hold, self.contact, self.stop, self.after = loop, hold, contact, stop, after
        self.blend = blend  # seconds to ease in from the previous pose
        self.cloth = cloth  # how much the springs react in this clip
        self.tracks, self.waves, self.effects = {}, [], []
        self.faces = None

    def k(self, channel, *keys):
        self.tracks.setdefault(channel, []).append(keys)
        return self

    def w(self, channel, fn):
        self.waves.append((channel, fn))
        return self

    def fx(self, t, kind, **args):
        """An effect cue. x, y are artboard pixels from his feet; positive y is down."""
        self.effects.append((t, kind, args))
        return self

    def channels(self):
        names = set(self.tracks) | {c for c, _ in self.waves}
        return names

    def pose(self, t):
        p = dict(GLOBAL)
        for ch, lists in self.tracks.items():
            if ch in GLOBAL:
                # global tracks are written as absolute values (sy 1 is rest); several tracks add offsets
                p[ch] = GLOBAL[ch] + sum(track_value(keys, t) - GLOBAL[ch] for keys in lists)
            else:
                p[ch] = sum(track_value(keys, t) for keys in lists)
        for ch, fn in self.waves:
            p[ch] = p.get(ch, GLOBAL.get(ch, 0.0)) + fn(t)
        return p


def bake(clip):
    """Sample at 60 fps and add the cloth springs. Returns {channel: [values per frame]}."""
    frames = int(round(clip.length * FPS)) + 1
    poses = [clip.pose(i / FPS) for i in range(frames)]
    cycles = 4 if clip.loop else 1
    dt = 1 / FPS
    cloth = {}
    for name, cfg in CLOTH.items():
        bone = rig.INDEX[name]
        parent = rig.BONES[bone][1] - 1
        hinge = (rig.BONES[bone][2], rig.BONES[bone][3])
        center = _PIECE[name]["center"]
        rest = math.atan2(center[1] - hinge[1], center[0] - hinge[0])
        length = math.hypot(center[0] - hinge[0], center[1] - hinge[1])
        # where the hinge is and how the parent is turned, frame by frame, from the authored pose
        track = []
        for p in poses:
            world = rig.solve(p)
            track.append((rig.place(p, world, hinge, parent), math.radians(rig.angle(world, parent))))
        n = len(track)

        def at(i):
            if clip.loop:
                return track[i % (n - 1)]
            return track[max(0, min(n - 1, i))]

        theta, omega = 0.0, 0.0
        w0 = 2 * math.pi * cfg["freq"]
        out = []
        total = (n - 1) * cycles + 1 if clip.loop else n
        for step in range(total):
            (x0, y0), a0 = at(step - 1)
            (x1, y1), a1 = at(step)
            (x2, y2), a2 = at(step + 1)
            ax, ay = (x2 - 2 * x1 + x0) / (dt * dt), (y2 - 2 * y1 + y0) / (dt * dt)
            alpha = (a2 - 2 * a1 + a0) / (dt * dt)
            direction = rest + a1 + theta
            dx, dy = math.cos(direction), math.sin(direction)
            push = (dx * -ay - dy * -ax) / length * cfg["gain"] * clip.cloth
            acc = -w0 * w0 * theta - 2 * cfg["damp"] * w0 * omega + push - alpha * cfg["follow"]
            omega += acc * dt
            theta += omega * dt
            lo, hi = math.radians(cfg["low"]), math.radians(cfg["high"])
            if theta < lo:
                theta, omega = lo, max(0.0, omega)
            elif theta > hi:
                theta, omega = hi, min(0.0, omega)
            out.append(math.degrees(theta))
        if clip.loop:
            last = out[-n:]
            # close the loop exactly: ease the small leftover difference out over the last quarter
            gap = last[-1] - last[0]
            span = max(2, n // 4)
            for j in range(span):
                last[n - span + j] -= gap * EASE["sine"]((j + 1) / span)
            out = last
        cloth[name] = out

    baked = {}
    names = set()
    for p in poses:
        names |= set(p)
    for ch in names:
        baked[ch] = [p.get(ch, GLOBAL.get(ch, 0.0)) for p in poses]
    for name, values in cloth.items():
        ch = name + ".r"
        base = baked.get(ch, [0.0] * len(values))
        baked[ch] = [b + v for b, v in zip(base, values)]
    return baked


def simplify(values, tolerance):
    """Keep the fewest frames whose straight lines stay within tolerance of every frame."""
    n = len(values)
    keep = [False] * n
    keep[0] = keep[-1] = True
    stack = [(0, n - 1)]
    while stack:
        a, b = stack.pop()
        if b - a < 2:
            continue
        worst, at = -1.0, -1
        for i in range(a + 1, b):
            v = values[a] + (values[b] - values[a]) * (i - a) / (b - a)
            err = abs(values[i] - v)
            if err > worst:
                worst, at = err, i
        if worst > tolerance:
            keep[at] = True
            stack.append((a, at))
            stack.append((at, b))
    return [(i, values[i]) for i in range(n) if keep[i]]


TOLERANCE = {"r": 0.06, "x": 0.2, "y": 0.2, "sx": 0.0003, "sy": 0.0003, "fade": 0.004, "dash": 0.002,
             "shade": 0.004}
