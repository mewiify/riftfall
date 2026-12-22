"""Guard's moves. A heavy, steady tank: weight first, small anticipations, solid plants, no spin.

Poses are keyed whole (see `poses`), then breathing and sway are layered on as waves; the pennant, cape
and mantle swing on springs in motion.bake. Units: artboard pixels and degrees. Positive rotation is
clockwise on screen, so Chest.r > 0 leans toward the enemy, ShieldArm.r < 0 swings the shield up and
forward, Forearm.r > 0 swings the near fist back and up, Gauntlet.r < 0 bends the elbow forward.

Effect cues: x, y are artboard pixels from the point between his boots (y up is negative), which moves with
the x and y channels. With on=Bone the point rides that bone. Kinds: dust, ring, clang, glint, rise, stars, streak, ward.
"""
import math

from motion import Clip, GLOBAL, wave, times

# Where things are in the rest pose, from the ground point.
SHIELD_FACE = (220, -431)
SHIELD_EDGE = (382, -470)   # the leading rim, where a bash lands
SHIELD_FOOT = (228, -40)    # the point of the kite, where it meets the floor
HELM_TOP = (14, -1150)
FIST = (-106, -350)
BACK_FOOT, FRONT_FOOT = (-96, 0), (150, 0)

# A little drag so nothing arrives on the same frame: head, forearm and shield settle after the body.
LAG = {"Helm.r": 0.035, "Forearm.r": 0.025, "Gauntlet.r": 0.06, "Shield.r": 0.04, "Grip.r": 0.03,
       "Pauldron.r": 0.02}

PROUD = {"Chest.r": -2, "Chest.y": -2, "Helm.r": -3, "ShieldArm.r": 1.5, "Forearm.r": 2, "Gauntlet.r": -2}
GUARD = {"Chest.r": 4, "Chest.y": 8, "ShieldArm.r": -8, "Shield.r": 3, "Helm.r": 3, "Forearm.r": -10,
         "Gauntlet.r": -15}
SLUMP = {"Chest.r": 7, "Chest.y": 14, "Helm.r": 9, "ShieldArm.r": 4, "Shield.r": 4, "Forearm.r": -3,
         "Gauntlet.r": 4, "Pauldron.r": 3}
KNEEL = {"Chest.r": 14, "Chest.y": 50, "Helm.r": 18, "ShieldArm.r": 0, "Shield.r": 9, "Forearm.r": -4,
         "Gauntlet.r": 10}
SALUTE = {"Forearm.r": 12, "Gauntlet.r": -100}


def poses(c, *frames, lag=True):
    """Key whole poses: (time, {channel: value}, ease into it). A channel left out of a pose is at rest."""
    names = set()
    for f in frames:
        names |= set(f[1])
    for ch in sorted(names):
        rest = GLOBAL.get(ch, 0.0)
        delay = LAG.get(ch, 0.0) if lag and not c.loop else 0.0
        keys = []
        for i, f in enumerate(frames):
            t = f[0] if i == 0 else min(c.length, f[0] + delay)
            keys.append((t, f[1].get(ch, rest)) + ((f[2],) if len(f) > 2 else ()))
        c.k(ch, *keys)
    return c


def hold(c, pose):
    """A constant base pose for a loop."""
    for ch, v in pose.items():
        c.k(ch, (0, v), (c.length, v))
    return c


def mix(*parts, **extra):
    out = {}
    for p in parts:
        out.update(p)
    out.update(extra)
    return out


def breathe(c, period, amp=1.0, weight=None):
    """Inhale lifts the chest and shoulders; the helm and near arm follow a beat late."""
    def add(ch, fn):
        c.w(ch, fn if weight is None else times(fn, weight))
    add("Chest.y", wave(period, -3.2 * amp))
    add("sy", wave(period, 0.004 * amp))
    add("Chest.r", wave(period, -0.5 * amp, 0.08))
    add("Helm.r", wave(period, -0.8 * amp, 0.3))
    add("Pauldron.y", wave(period, -1.4 * amp, 0.05))
    add("ShieldArm.r", wave(period, 0.6 * amp, 0.2))
    add("Forearm.r", wave(period, 1.1 * amp, 0.22))
    add("Gauntlet.r", wave(period, 1.0 * amp, 0.36))
    return c


def flutter(c, amp=1.0):
    """The pennant never quite hangs still. Periods divide the clip so loops close."""
    n = max(1, round(c.length / 1.1))
    c.w("Pennant.r", wave(c.length / n, 1.8 * amp, 0.1))
    c.w("Pennant.r", wave(c.length / (n * 2), 0.6 * amp, 0.4))
    c.w("Cape.r", wave(c.length / max(1, n // 2), 0.7 * amp, 0.3))
    return c


def gait(c, stride, lift, bob, lean, arm, squash=0.0):
    """A heavy two-step cycle over the clip. The front boot is planted forward at t = 0."""
    T = c.length
    tau = 2 * math.pi

    def phase(t):
        return tau * t / T
    c.w("RightBoot.x", lambda t: stride * math.cos(phase(t)))
    c.w("LeftBoot.x", lambda t: -stride * math.cos(phase(t)))
    c.w("RightBoot.y", lambda t: -lift * max(0.0, -math.sin(phase(t))) ** 1.3)
    c.w("LeftBoot.y", lambda t: -lift * max(0.0, math.sin(phase(t))) ** 1.3)
    # down on each plant, up as the legs pass
    c.w("y", lambda t: bob * math.cos(2 * phase(t) - 0.35))
    c.w("Chest.y", lambda t: bob * 0.35 * math.cos(2 * phase(t) - 0.9))
    c.w("Chest.r", lambda t: lean + 1.2 * math.sin(2 * phase(t) - 0.6))
    c.w("Helm.r", lambda t: -lean * 0.45 + 1.1 * math.sin(2 * phase(t) - 1.4))
    c.w("Forearm.r", lambda t: -arm * math.cos(phase(t) - 0.15))
    c.w("Gauntlet.r", lambda t: -arm * 0.55 * math.cos(phase(t) - 0.6) - arm * 0.25)
    c.w("ShieldArm.r", lambda t: 1.6 * math.cos(2 * phase(t) - 1.0))
    c.w("Shield.r", lambda t: 1.4 * math.sin(phase(t) - 0.5))
    c.w("Chest.x", lambda t: 2.5 * math.sin(phase(t)))
    if squash:
        c.w("sy", lambda t: -squash * max(0.0, math.cos(2 * phase(t) - 0.3)))
        c.w("sx", lambda t: squash * 0.5 * max(0.0, math.cos(2 * phase(t) - 0.3)))
    return c


# ---------------------------------------------------------------- resting
def breathe_clip():
    c = Clip("Breathe", 2.8, "Breathe. A slow, steady breath behind the shield.", loop=True)
    breathe(c, 2.8, 1.0)
    flutter(c, 0.8)
    return c


def idle():
    c = Clip("Idle", 4.4, "Idle. Breathes, shifts his weight, glances up and resets his grip on the shield.",
             loop=True)
    breathe(c, 2.2, 1.0)
    flutter(c)
    c.w("Chest.x", wave(4.4, 3.0))
    c.w("Chest.r", wave(4.4, 0.6, 0.25))
    c.k("Helm.r", (0, 0), (0.9, 0), (1.3, -3.2), (2.0, -3.0, "sine"), (2.45, 0.7), (2.75, 0, "sine"), (4.4, 0))
    # re-seat the shield: lift a hair, set it down with a small settle
    c.k("ShieldArm.r", (0, 0), (2.7, 0), (2.95, -3.6), (3.2, -3.4, "sine"), (3.5, 0.8, "in"), (3.8, 0, "sine"),
        (4.4, 0))
    c.k("Shield.r", (0, 0), (2.75, 0), (3.0, -1.6), (3.55, 0.9, "in"), (3.9, 0, "sine"), (4.4, 0))
    c.k("Chest.y", (0, 0), (3.45, 0), (3.6, 1.6, "out"), (3.95, 0, "sine"), (4.4, 0))
    c.k("Gauntlet.r", (0, 0), (2.8, 0), (3.1, -5), (3.7, -5, "sine"), (4.1, 0), (4.4, 0))
    return c


def focus():
    c = Clip("Focus", 3.6, "Focus. Shield up, weight forward, watching over the rim.", loop=True)
    hold(c, GUARD)
    breathe(c, 1.8, 0.8)
    flutter(c, 0.7)
    c.w("Chest.x", wave(3.6, 4.0))
    c.w("Shield.r", wave(3.6, 0.8, 0.3))
    c.w("Helm.r", wave(1.8, 0.7, 0.5))
    return c


def flourish():
    c = Clip("Flourish", 2.3, "Flourish. Lifts the shield, drives it into the ground, then a fist-to-chest salute.")
    poses(c,
          (0, {}),
          (0.22, {"Chest.y": 8, "Chest.r": -3, "ShieldArm.r": 4, "Helm.r": 2, "sy": 0.985}),
          (0.5, {"Chest.r": -5, "Chest.y": -6, "ShieldArm.r": -13, "ShieldArm.y": -44, "Shield.r": -2, "Helm.r": -4, "sy": 1.015,
                 "Forearm.r": 8}, "out"),
          (0.62, {"Chest.r": -5.5, "Chest.y": -7, "ShieldArm.r": -14, "ShieldArm.y": -48, "Shield.r": -2.5, "Helm.r": -4.5, "sy": 1.017,
                  "Forearm.r": 9}, "sine"),
          (0.74, {"Chest.r": 5, "Chest.y": 12, "ShieldArm.r": 3, "Shield.r": 1.5, "Helm.r": 4, "sy": 0.975,
                  "sx": 1.012, "Forearm.r": -4}, "in3"),
          (0.92, {"Chest.r": 2, "Chest.y": 6, "ShieldArm.r": 0.5, "Helm.r": 2, "sy": 0.992}, "out"),
          (1.32, mix(SALUTE, {"Chest.r": -2, "Chest.y": -2, "Helm.r": 6, "ShieldArm.r": 1}), "back"),
          (1.8, mix(SALUTE, {"Chest.r": -2, "Chest.y": -1, "Helm.r": 1, "Gauntlet.r": -97, "ShieldArm.r": 1})),
          (2.08, {"Forearm.r": -2, "Gauntlet.r": 3}, "io"),
          (2.3, {}, "sine"))
    flutter(c, 0.6)
    c.fx(0.74, "dust", x=SHIELD_FOOT[0], y=0, size=1.0, n=5)
    c.fx(0.74, "ring", x=SHIELD_FOOT[0], y=0, size=0.8, color="dust")
    c.fx(0.75, "clang", x=SHIELD_FOOT[0], y=SHIELD_FOOT[1], on="Shield", size=0.6)
    c.fx(1.4, "glint", x=SHIELD_FACE[0] + 20, y=SHIELD_FACE[1] - 230, on="Shield", size=0.9)
    return c


# ---------------------------------------------------------------- moving
def walk():
    c = Clip("Walk", 0.95, "Walk. A heavy march, shield carried level.", loop=True)
    gait(c, stride=18, lift=22, bob=4.5, lean=3, arm=12)
    c.w("Pennant.r", wave(0.95 / 2, 2.0, 0.2))
    return c


def run_clip():
    c = Clip("Run", 0.6, "Run. Leaning in behind the shield.", loop=True)
    hold(c, {"ShieldArm.r": -10, "Shield.r": 3})
    gait(c, stride=30, lift=36, bob=9, lean=9, arm=24, squash=0.02)
    c.w("Pennant.r", wave(0.3, 3.0, 0.2))
    return c


def dash():
    c = Clip("Dash", 0.95, "Dash. A short shield-first burst, a skid, and a hop back to his mark.")
    poses(c,
          (0, {}),
          (0.12, {"Chest.y": 14, "Chest.r": 5, "sy": 0.96, "sx": 1.01, "ShieldArm.r": 2, "Helm.r": 2, "x": -14,
                  "Forearm.r": 10}),
          (0.3, {"x": 150, "Chest.r": 13, "Chest.y": 4, "sy": 1.02, "sx": 0.99, "ShieldArm.r": -12, "Shield.r": 4,
                 "Helm.r": -2, "Forearm.r": -22, "Gauntlet.r": -10, "RightBoot.x": 26, "LeftBoot.x": -30,
                 "LeftBoot.y": -16}, "out3"),
          (0.46, {"x": 178, "Chest.r": 6, "Chest.y": 10, "sy": 0.97, "ShieldArm.r": -6, "Shield.r": 2,
                  "RightBoot.x": 18, "LeftBoot.x": -14, "Forearm.r": -6}, "out"),
          (0.7, {"x": 24, "Chest.r": 1, "Chest.y": 2}, "io"),
          (0.95, {}, "sine"))
    c.k("y", (0, 0), (0.46, 0), (0.58, -16, "out"), (0.7, 0, "in"))
    c.fx(0.12, "dust", x=BACK_FOOT[0], y=0, size=0.8, n=3)
    c.fx(0.2, "streak", x=-200, y=-520, n=4)
    c.fx(0.46, "dust", x=FRONT_FOOT[0], y=0, size=1.0, n=4)
    return c


def jump():
    c = Clip("Jump", 1.15, "Jump. Deep crouch, a heavy hop, a landing that shakes the floor.")
    poses(c,
          (0, {}),
          (0.18, {"Chest.y": 22, "Chest.r": 6, "sy": 0.93, "sx": 1.03, "Helm.r": 3, "ShieldArm.r": 4,
                  "Forearm.r": 10}),
          (0.26, {"sy": 1.06, "sx": 0.97, "Chest.y": -6, "Chest.r": 2, "y": -40}, "in"),
          (0.5, {"y": -230, "sy": 1.01, "Chest.r": -2, "Chest.y": -4, "LeftBoot.y": -18, "RightBoot.y": -12,
                 "RightBoot.x": 8, "ShieldArm.r": -8, "Shield.r": -3, "Forearm.r": 25, "Gauntlet.r": 10,
                 "Helm.r": -3}, "out"),
          (0.76, {"y": 0, "sy": 1.03, "Chest.r": 1, "LeftBoot.y": -4, "RightBoot.y": -2, "ShieldArm.r": -4,
                  "Forearm.r": 12}, "in"),
          (0.82, {"sy": 0.92, "sx": 1.04, "Chest.y": 20, "Chest.r": 6, "ShieldArm.r": 4, "Shield.r": 2,
                  "Helm.r": 4, "Forearm.r": -6}, "out"),
          (0.99, {"sy": 1.008, "Chest.y": -2, "Chest.r": -1, "Helm.r": -1}, "out"),
          (1.15, {}, "sine"))
    c.fx(0.26, "dust", x=0, y=0, size=0.8, n=4)
    c.fx(0.77, "dust", x=0, y=0, size=1.2, n=6)
    c.fx(0.77, "ring", x=30, y=0, size=1.1, color="dust")
    return c


# ---------------------------------------------------------------- taking hits
def hit():
    c = Clip("Hit", 0.62, "Hit. Takes it on the shield and braces; his passive armor soaks the rest.", blend=0.05)
    poses(c,
          (0, {}),
          (0.07, {"x": -16, "Chest.r": -5, "Chest.x": -6, "ShieldArm.r": 7, "Shield.r": -5, "Grip.r": -2,
                  "Helm.r": -5, "sy": 0.985, "Forearm.r": 6, "Gauntlet.r": 6}, "out3"),
          (0.2, {"x": -12, "Chest.r": -2, "ShieldArm.r": 3, "Shield.r": -2, "Helm.r": -1.5, "Forearm.r": 3}, "io"),
          (0.38, {"x": -3, "Chest.r": 1.5, "ShieldArm.r": -1, "Shield.r": 0.8, "Helm.r": 1.2}, "io"),
          (0.62, {}, "sine"), lag=False)
    c.fx(0.03, "clang", x=SHIELD_EDGE[0] - 60, y=SHIELD_EDGE[1], on="Shield", size=0.8)
    return c


def heavy_hit():
    c = Clip("HeavyHit", 1.25, "Heavy hit. Knocked back a step, boots dragging, then sets his feet again.",
             blend=0.05)
    poses(c,
          (0, {}),
          (0.08, {"x": -44, "Chest.r": -11, "Chest.x": -10, "ShieldArm.r": 16, "Shield.r": -11, "Grip.r": -4,
                  "Helm.r": -12, "Forearm.r": 28, "Gauntlet.r": 18, "sy": 0.97, "RightBoot.x": -10,
                  "Pauldron.r": -3}, "out3"),
          (0.3, {"x": -60, "Chest.r": -7, "ShieldArm.r": 10, "Shield.r": -7, "Helm.r": -6, "Forearm.r": 16,
                 "Gauntlet.r": 10, "RightBoot.x": -20, "RightBoot.y": -18, "sy": 0.99}, "out"),
          (0.45, {"x": -58, "Chest.r": 2, "Chest.y": 14, "ShieldArm.r": 2, "Shield.r": -1, "Helm.r": 4,
                  "Forearm.r": 2, "RightBoot.x": -26, "sy": 0.97}, "in"),
          (0.75, {"x": -30, "Chest.r": 1, "Chest.y": 5, "ShieldArm.r": -2, "Shield.r": 1, "Helm.r": -2,
                  "RightBoot.x": -12}, "io"),
          (0.95, {"x": -10, "Helm.r": 2, "RightBoot.x": -4}, "io"),
          (1.25, {}, "sine"), lag=False)
    c.fx(0.03, "clang", x=SHIELD_EDGE[0] - 40, y=SHIELD_EDGE[1] + 40, on="Shield", size=1.25)
    c.fx(0.45, "dust", x=FRONT_FOOT[0] - 60, y=0, size=0.9, n=4)
    return c


def block():
    c = Clip("Block", 0.8, "Block. Snaps the shield up and plants against the blow.")
    poses(c,
          (0, {}),
          (0.12, {"ShieldArm.r": -14, "Shield.r": 4, "Grip.r": 2, "Chest.r": 6, "Chest.y": 10, "Helm.r": 4,
                  "sy": 0.985, "Forearm.r": -8, "Gauntlet.r": -10, "x": 4}, "out3"),
          (0.2, {"ShieldArm.r": -11, "Shield.r": 2, "Chest.r": 3, "Chest.y": 12, "Helm.r": 2, "x": -8, "sy": 0.98,
                 "Forearm.r": -6, "Gauntlet.r": -8}, "out"),
          (0.5, {"ShieldArm.r": -12, "Shield.r": 3, "Chest.r": 4.5, "Chest.y": 10, "Helm.r": 3, "x": -6,
                 "Forearm.r": -7, "Gauntlet.r": -9}, "io"),
          (0.8, {}, "io"))
    c.fx(0.17, "clang", x=SHIELD_EDGE[0] - 30, y=SHIELD_EDGE[1] - 60, on="Shield", size=1.0)
    return c


def dodge():
    c = Clip("Dodge", 0.75, "Dodge. A short heavy hop back, shield kept up.")
    poses(c,
          (0, {}),
          (0.09, {"Chest.y": 10, "Chest.r": 4, "sy": 0.96, "x": 4, "ShieldArm.r": -4}),
          (0.3, {"x": -95, "y": -34, "Chest.r": -7, "Chest.y": -2, "sy": 1.03, "ShieldArm.r": -10, "Shield.r": -3,
                 "Helm.r": -3, "Forearm.r": 14, "LeftBoot.y": -16, "RightBoot.y": -10, "RightBoot.x": -8}, "out"),
          (0.42, {"x": -110, "Chest.r": 3, "Chest.y": 14, "sy": 0.95, "sx": 1.02, "ShieldArm.r": -6, "Helm.r": 3,
                  "Forearm.r": 4}, "in"),
          (0.6, {"x": -36, "Chest.y": 4, "Chest.r": 1}, "io"),
          (0.75, {}, "sine"))
    c.fx(0.42, "dust", x=0, y=0, size=0.9, n=4)
    return c


def low_health():
    c = Clip("LowHealth", 1.7, "Low health. Hunched over the shield, breathing hard.", loop=True)
    hold(c, SLUMP)
    breathe(c, 0.85, 1.8)
    flutter(c, 0.5)
    c.w("Helm.r", wave(1.7, 1.4, 0.2))
    c.w("Chest.x", wave(1.7, 2.0, 0.1))
    return c


def stunned():
    c = Clip("Stunned", 1.9, "Stunned. Reels on his feet with stars round the helm.", loop=True)
    hold(c, {"Chest.r": 3, "Chest.y": 8, "ShieldArm.r": 5, "Shield.r": 3, "Helm.r": 5, "Forearm.r": -2})
    c.w("Chest.r", wave(1.9, 3.2))
    c.w("Chest.x", wave(1.9, 7.0, 0.25))
    c.w("x", wave(1.9, 5.0, 0.25))
    c.w("Helm.r", wave(1.9, 5.0, 0.15))
    c.w("Helm.r", wave(0.95, 2.0))
    c.w("Shield.r", wave(1.9, 2.0, 0.1))
    c.w("ShieldArm.r", wave(1.9, 2.5, 0.3))
    c.w("Forearm.r", wave(1.9, 4.0, 0.2))
    c.w("sy", wave(0.95, 0.006))
    c.fx(0, "stars", x=HELM_TOP[0], y=HELM_TOP[1] + 40, on="Helm", length=1.9, size=1.0)
    return c


def defeat():
    c = Clip("Defeat", 2.3, "Defeat. Reels, drops to his knees over the shield and fades.", hold=True)
    poses(c,
          (0, {}),
          (0.1, {"x": -30, "Chest.r": -9, "Helm.r": -10, "ShieldArm.r": 12, "Shield.r": -8, "Forearm.r": 20,
                 "Gauntlet.r": 12, "sy": 0.98}, "out3"),
          (0.45, {"x": -46, "Chest.r": -4, "Chest.y": 6, "Helm.r": -4, "ShieldArm.r": 6, "Shield.r": -3,
                  "Forearm.r": 8, "Gauntlet.r": 4, "RightBoot.x": -14}, "io"),
          (0.85, mix(KNEEL, {"x": -40, "Chest.r": 12, "Chest.y": 54, "Helm.r": 14, "ShieldArm.r": -2, "Shield.r": 7,
                             "Grip.r": 2, "Forearm.r": -6, "Gauntlet.r": 6, "sy": 0.97, "RightBoot.x": -6}), "in"),
          (0.97, mix(KNEEL, {"x": -40, "Chest.y": 46, "Chest.r": 11, "sy": 0.985, "RightBoot.x": -6}), "out"),
          (1.45, mix(KNEEL, {"x": -40, "RightBoot.x": -6}), "io"),
          (2.3, mix(KNEEL, {"x": -40, "y": 8, "Chest.r": 18, "Chest.y": 58, "Helm.r": 22, "RightBoot.x": -6}), "io"))
    c.k("fade", (0, 1), (1.55, 1), (2.15, 0, "in"), (2.3, 0))
    c.k("shade", (0, 0), (1.2, 0), (2.1, 0.55, "in"))
    c.fx(0.05, "clang", x=SHIELD_EDGE[0] - 40, y=SHIELD_EDGE[1], on="Shield", size=1.0)
    c.fx(0.85, "dust", x=0, y=0, size=1.1, n=5)
    c.fx(1.6, "rise", size=1.0, n=7, color="steel")
    return c


def revive():
    c = Clip("Revive", 1.5, "Revive. Light finds him on his knees; he stands and sets the shield.")
    poses(c,
          (0, mix(KNEEL)),
          (0.45, mix(KNEEL, {"Chest.r": 12, "Chest.y": 46, "Helm.r": 10})),
          (0.8, {"Chest.r": -3, "Chest.y": -6, "Helm.r": -5, "ShieldArm.r": -8, "Shield.r": -3, "sy": 1.02,
                 "Forearm.r": 6}, "out"),
          (1.0, {"Chest.r": 2, "Chest.y": 6, "ShieldArm.r": 1, "Shield.r": 1, "Helm.r": 2, "sy": 0.985}, "in"),
          (1.5, {}, "sine"))
    c.k("fade", (0, 0), (0.3, 1, "out"))
    c.k("shade", (0, 0.6), (0.6, 0, "io"))
    c.fx(0.05, "rise", size=1.0, n=8, color="gold")
    c.fx(1.0, "dust", x=SHIELD_FOOT[0], y=0, size=0.8, n=4)
    c.fx(1.0, "clang", x=SHIELD_FOOT[0], y=SHIELD_FOOT[1], on="Shield", size=0.6, color="gold")
    return c


# ---------------------------------------------------------------- showing off
def victory():
    c = Clip("Victory", 2.6, "Victory. Fist in the air, twice, then the shield goes down like a wall.",
             after="VictoryLoop")
    poses(c,
          (0, {}),
          (0.2, {"Chest.y": 10, "Chest.r": 4, "Helm.r": 3, "ShieldArm.r": 3, "Forearm.r": -6, "Gauntlet.r": -8,
                 "sy": 0.97}),
          (0.55, {"Chest.r": -5, "Chest.y": -8, "Helm.r": -7, "sy": 1.02, "ShieldArm.r": -6, "Shield.r": -2,
                  "Forearm.r": 148, "Gauntlet.r": 22, "Pauldron.r": -6}, "out3"),
          (0.7, {"Chest.r": -4, "Chest.y": -6, "Helm.r": -6, "sy": 1.015, "ShieldArm.r": -6, "Shield.r": -2,
                 "Forearm.r": 140, "Gauntlet.r": 30, "Pauldron.r": -5}),
          (0.85, {"Chest.r": -5, "Chest.y": -8, "Helm.r": -7, "sy": 1.02, "ShieldArm.r": -6, "Shield.r": -2,
                  "Forearm.r": 153, "Gauntlet.r": 16, "Pauldron.r": -6}, "out"),
          (1.3, {"Chest.r": -4, "Chest.y": -6, "Helm.r": -6, "sy": 1.015, "ShieldArm.r": -5, "Shield.r": -2,
                 "Forearm.r": 146, "Gauntlet.r": 24, "Pauldron.r": -5}),
          (1.75, {"Chest.r": -3, "Chest.y": -6, "ShieldArm.r": -11, "ShieldArm.y": -40, "Shield.r": -2, "Forearm.r": 10,
                  "Gauntlet.r": -4, "Helm.r": -3}, "io"),
          (1.95, {"Chest.r": 4, "Chest.y": 10, "ShieldArm.r": 4, "Shield.r": 2, "Helm.r": 3, "sy": 0.975,
                  "Forearm.r": -4}, "in3"),
          (2.25, PROUD, "out"),
          (2.6, PROUD, "sine"))
    flutter(c, 0.8)
    c.fx(0.55, "glint", x=FIST[0], y=FIST[1], on="Gauntlet", size=1.0)
    c.fx(0.86, "glint", x=FIST[0] + 10, y=FIST[1] + 10, on="Gauntlet", size=0.7)
    c.fx(1.95, "dust", x=SHIELD_FOOT[0], y=0, size=1.0, n=5)
    c.fx(1.95, "ring", x=SHIELD_FOOT[0], y=0, size=0.9, color="gold")
    c.fx(1.96, "clang", x=SHIELD_FOOT[0], y=SHIELD_FOOT[1], on="Shield", size=0.7, color="gold")
    return c


def victory_loop():
    c = Clip("VictoryLoop", 3.2, "Victory loop. Stands proud behind the planted shield.", loop=True)
    hold(c, PROUD)
    breathe(c, 1.6, 1.0)
    flutter(c, 1.0)
    c.w("Helm.r", wave(3.2, 1.2))
    c.w("Chest.x", wave(3.2, 2.0, 0.25))
    return c


def select():
    c = Clip("Select", 0.95, "Select. A quick lift and set of the shield, and a nod: ready.")
    poses(c,
          (0, {}),
          (0.12, {"Chest.y": 6, "ShieldArm.r": 2, "Helm.r": 2, "sy": 0.985}),
          (0.3, {"ShieldArm.r": -7, "ShieldArm.y": -30, "Shield.r": -1, "Chest.r": -3, "Chest.y": -6, "Helm.r": -4, "sy": 1.015,
                 "Gauntlet.r": -12, "Forearm.r": -4}, "out3"),
          (0.42, {"ShieldArm.r": 2, "Shield.r": 1, "Chest.r": 3, "Chest.y": 6, "Helm.r": 3.5, "sy": 0.985,
                  "Gauntlet.r": -6}, "in3"),
          (0.62, {"Chest.r": 0.5, "Chest.y": 1, "Helm.r": -1, "Gauntlet.r": -2}, "out"),
          (0.95, {}, "sine"))
    c.fx(0.42, "dust", x=SHIELD_FOOT[0], y=0, size=0.6, n=3)
    c.fx(0.43, "clang", x=SHIELD_FOOT[0], y=SHIELD_FOOT[1], on="Shield", size=0.45)
    return c


def level_up():
    c = Clip("LevelUp", 1.7, "Level up. Springs up tall, shield high and fist raised, in a ring of light.")
    poses(c,
          (0, {}),
          (0.25, {"Chest.y": 18, "Chest.r": 5, "sy": 0.94, "sx": 1.02, "Helm.r": 4, "ShieldArm.r": 4,
                  "Forearm.r": -4}),
          (0.55, {"y": -40, "sy": 1.05, "sx": 0.985, "Chest.y": -10, "Chest.r": -5, "Helm.r": -7, "ShieldArm.r": -16,
                  "Shield.r": -4, "Forearm.r": 140, "Gauntlet.r": 24}, "out3"),
          (0.8, {"y": -46, "sy": 1.04, "Chest.y": -10, "Chest.r": -5, "Helm.r": -7, "ShieldArm.r": -16,
                 "Shield.r": -4, "Forearm.r": 146, "Gauntlet.r": 20}, "sine"),
          (1.1, {"sy": 0.97, "Chest.y": 8, "Chest.r": 3, "ShieldArm.r": 2, "Forearm.r": 8, "Helm.r": 2}, "in"),
          (1.4, {"sy": 1.005, "Chest.y": -1, "Helm.r": -1}, "out"),
          (1.7, {}, "sine"))
    flutter(c, 0.8)
    c.fx(0.45, "rise", size=1.1, n=10, color="gold")
    c.fx(0.5, "ring", x=20, y=0, size=1.2, color="gold")
    c.fx(0.6, "glint", x=FIST[0], y=FIST[1], on="Gauntlet", size=1.1)
    c.fx(1.1, "dust", x=0, y=0, size=0.8, n=4)
    return c


# ---------------------------------------------------------------- battle
def attack():
    c = Clip("Attack", 1.0, "Shield bash. Leans back, charges in behind the shield, rams it home and hops back.",
             contact=0.4, stop=600)
    poses(c,
          (0, {}),
          (0.18, {"Chest.r": -7, "Chest.y": 10, "x": -16, "ShieldArm.r": 9, "Shield.r": -5, "Grip.r": -2,
                  "Helm.r": -2, "Forearm.r": 18, "Gauntlet.r": 10, "sy": 0.975, "RightBoot.x": 4,
                  "LeftBoot.x": -6}),
          (0.32, {"Chest.r": 12, "Chest.y": 4, "x": 10, "ShieldArm.r": -8, "Shield.r": 4, "Helm.r": 3,
                  "Forearm.r": -18, "Gauntlet.r": -16, "sy": 1.01, "RightBoot.x": 26, "RightBoot.y": -14,
                  "LeftBoot.x": -24}, "in"),
          (0.4, {"Chest.r": 15, "Chest.y": 6, "x": 34, "ShieldArm.r": -22, "Shield.r": 9, "Grip.r": 3, "Helm.r": 5,
                 "Forearm.r": -26, "Gauntlet.r": -20, "sy": 0.985, "sx": 1.015, "RightBoot.x": 34,
                 "LeftBoot.x": -30}, "out3"),
          (0.52, {"Chest.r": 13, "Chest.y": 7, "x": 30, "ShieldArm.r": -19, "Shield.r": 7, "Helm.r": 4,
                  "Forearm.r": -22, "Gauntlet.r": -16, "RightBoot.x": 32, "LeftBoot.x": -28}, "sine"),
          (0.7, {"Chest.r": -2, "Chest.y": -2, "x": -6, "y": -14, "ShieldArm.r": 2, "Shield.r": -1, "Helm.r": -2,
                 "Forearm.r": 6, "Gauntlet.r": 4, "RightBoot.x": 8, "LeftBoot.x": -6, "LeftBoot.y": -8}, "io"),
          (0.84, {"Chest.r": 2, "Chest.y": 7, "sy": 0.985, "ShieldArm.r": 1, "Helm.r": 1.5}, "in"),
          (1.0, {}, "sine"))
    c.k("dash", (0, 0), (0.18, 0), (0.4, 1, "in"), (0.52, 1), (0.86, 0, "io"))
    c.fx(0.2, "dust", x=BACK_FOOT[0], y=0, size=0.8, n=3)
    c.fx(0.24, "streak", x=-180, y=-560, n=3)
    c.fx(0.4, "clang", x=SHIELD_EDGE[0], y=SHIELD_EDGE[1], on="Shield", size=1.2)
    c.fx(0.84, "dust", x=0, y=0, size=0.6, n=3)
    return c


def protect():
    c = Clip("Protect", 1.1, "Protect. Raises the shield high and drives it down; the ward goes to the weakest ally.",
             contact=0.5)
    poses(c,
          (0, {}),
          (0.18, {"Chest.y": 9, "Chest.r": 3, "ShieldArm.r": 6, "Shield.r": -2, "Helm.r": 3, "sy": 0.98,
                  "Forearm.r": -6, "Gauntlet.r": -10}),
          (0.38, {"Chest.r": -4, "Chest.y": -8, "sy": 1.025, "ShieldArm.r": -17, "ShieldArm.y": -62, "Shield.r": -5, "Grip.r": -2,
                  "Helm.r": -5, "Forearm.r": 16, "Gauntlet.r": 8}, "out3"),
          (0.44, {"Chest.r": -4.5, "Chest.y": -9, "sy": 1.028, "ShieldArm.r": -18, "ShieldArm.y": -66, "Shield.r": -5.5, "Grip.r": -2,
                  "Helm.r": -5.5, "Forearm.r": 17, "Gauntlet.r": 9}, "sine"),
          (0.5, {"Chest.r": 5, "Chest.y": 12, "sy": 0.975, "sx": 1.01, "ShieldArm.r": 3, "Shield.r": 2, "Helm.r": 4,
                 "Forearm.r": -4, "Gauntlet.r": -2}, "in3"),
          (0.7, {"Chest.r": 3, "Chest.y": 7, "ShieldArm.r": 1, "Shield.r": 1, "Helm.r": 2, "sy": 0.99}, "out"),
          (1.1, {}, "sine"), lag=False)
    flutter(c, 0.6)
    c.fx(0.5, "clang", x=SHIELD_FOOT[0], y=SHIELD_FOOT[1], on="Shield", size=0.8, color="gold")
    c.fx(0.5, "ring", x=SHIELD_FOOT[0], y=0, size=1.0, color="gold")
    c.fx(0.52, "ward", x=SHIELD_FACE[0], y=SHIELD_FACE[1], on="Shield", size=1.0)
    c.fx(0.66, "glint", x=SHIELD_FACE[0] + 30, y=SHIELD_FACE[1] - 250, on="Shield", size=0.9)
    return c


def battle_enter():
    c = Clip("BattleEnter", 1.2, "Battle entrance. Drops onto the field and lands like a falling wall.")
    poses(c,
          (0, {"Chest.r": -3, "Chest.y": -6, "sy": 1.04, "sx": 0.98, "ShieldArm.r": -10, "Shield.r": -4,
               "Forearm.r": 24, "Gauntlet.r": 14, "LeftBoot.y": -14, "RightBoot.y": -8, "Helm.r": -4}),
          (0.34, {"Chest.r": -1, "sy": 1.05, "sx": 0.975, "ShieldArm.r": -6, "LeftBoot.y": -6, "RightBoot.y": -4,
                  "Forearm.r": 16, "Gauntlet.r": 8}, "in"),
          (0.42, {"sy": 0.9, "sx": 1.05, "Chest.y": 26, "Chest.r": 7, "ShieldArm.r": 5, "Shield.r": 2, "Helm.r": 6,
                  "Forearm.r": -8, "Gauntlet.r": -4}, "out"),
          (0.62, {"sy": 0.985, "Chest.y": 10, "Chest.r": 3, "Helm.r": 3, "ShieldArm.r": 1}, "io"),
          (0.85, {"sy": 1.012, "Chest.y": -4, "Chest.r": -2, "Helm.r": -3, "ShieldArm.r": -1}, "io"),
          (1.2, {}, "sine"), lag=False)
    c.k("y", (0, -560), (0.36, 0, "in"))
    c.k("fade", (0, 0), (0.1, 1, "out"))
    flutter(c, 0.6)
    c.fx(0.36, "dust", x=0, y=0, size=1.3, n=7)
    c.fx(0.36, "ring", x=30, y=0, size=1.3, color="dust")
    return c


def summon():
    c = Clip("Summon", 1.6, "Summon. Steps out of the dark, plants the shield and salutes.", after="SummonLoop")
    poses(c,
          (0, {"Chest.y": 14, "Chest.r": 6, "Helm.r": 8, "sy": 0.97, "ShieldArm.r": 3, "Forearm.r": -4}),
          (0.45, {"Chest.y": -4, "Chest.r": -3, "Helm.r": -4, "sy": 1.02, "ShieldArm.r": -11, "ShieldArm.y": -40, "Shield.r": -2,
                  "Forearm.r": 8}, "io"),
          (0.62, {"Chest.y": 10, "Chest.r": 4, "Helm.r": 3, "sy": 0.975, "ShieldArm.r": 3, "Shield.r": 1.5,
                  "Forearm.r": -4}, "in3"),
          (0.92, mix(PROUD, SALUTE, {"Helm.r": 4}), "back"),
          (1.25, mix(PROUD, SALUTE, {"Gauntlet.r": -97}), "sine"),
          (1.6, PROUD, "io"))
    c.k("fade", (0, 0), (0.25, 1, "out"))
    c.k("shade", (0, 1), (0.55, 0, "io"))
    flutter(c, 0.8)
    c.fx(0.62, "dust", x=SHIELD_FOOT[0], y=0, size=1.0, n=5)
    c.fx(0.62, "ring", x=SHIELD_FOOT[0], y=0, size=1.0, color="gold")
    c.fx(0.63, "clang", x=SHIELD_FOOT[0], y=SHIELD_FOOT[1], on="Shield", size=0.7, color="gold")
    return c


def summon_loop():
    c = Clip("SummonLoop", 4.0, "Summon loop. At attention behind the planted shield.", loop=True)
    hold(c, PROUD)
    breathe(c, 2.0, 1.0)
    flutter(c, 1.0)
    c.w("Helm.r", wave(4.0, 1.0, 0.3))
    c.w("Chest.x", wave(4.0, 2.5))
    return c


def ALL():
    return [breathe_clip(), idle(), focus(), flourish(), walk(), run_clip(), dash(), jump(), hit(), heavy_hit(),
            block(), dodge(), low_health(), stunned(), defeat(), revive(), victory(), victory_loop(), select(),
            level_up(), attack(), protect(), battle_enter(), summon(), summon_loop()]
