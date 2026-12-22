"""Guard's bone rig, built from the Black Tower cut (BlackTower/layout.json) and its atlas regions.

Every layer is one rigid piece on its own bone. A bone turns about its hinge and can slide in its
parent's space. Units are 1440 px artboard pixels, the same space the first Guard motion used.
"""
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
TOWER = os.path.join(HERE, "..", "BlackTower")

with open(os.path.join(TOWER, "layout.json")) as f:
    LAYOUT = json.load(f)
with open(os.path.join(TOWER, "motion.json")) as f:
    REGIONS = json.load(f)["regions"]

GROUND = tuple(LAYOUT["anchor"])  # between his boots, on the floor

# Parents before children. Root carries the whole figure and turns about the ground point.
ORDER = ["Root", "Chest", "Helm", "Pennant", "ShieldArm", "Grip", "Shield",
         "Pauldron", "Forearm", "Gauntlet", "Mantle", "Cape", "LeftBoot", "RightBoot"]

_layers = {layer["name"]: layer for layer in LAYOUT["layers"]}
BONES = []  # (name, parent index or 0, hinge x, hinge y); index is 1-based like Luau
for name in ORDER:
    if name == "Root":
        BONES.append(("Root", 0, GROUND[0], GROUND[1]))
        continue
    layer = _layers[name]
    parent = ORDER.index(layer["parent"]) + 1
    BONES.append((name, parent, layer["hinge"][0], layer["hinge"][1]))
INDEX = {b[0]: i for i, b in enumerate(BONES)}  # 0-based

# Pieces in drawing order (back to front), each on the bone with its own name.
PIECES = []
for layer in sorted(LAYOUT["layers"], key=lambda l: l["z"]):
    name = layer["name"]
    rx, ry, rw, rh = REGIONS[name]
    cx = layer["left"] + layer["width"] / 2
    cy = layer["top"] + layer["height"] / 2
    PIECES.append({"name": name, "bone": INDEX[name], "rect": (rx, ry, rw, rh),
                   "center": (cx, cy), "size": (layer["width"], layer["height"])})

# Small effect sprites, painted at run time into the empty corner of the 896 px atlas.
SPRITES = {
    "dot": (564, 668, 64, 64),
    "puff": (632, 668, 96, 96),
    "ring": (732, 668, 96, 96),
    "star": (564, 768, 64, 64),
    "streak": (632, 768, 96, 24),
    "chip": (732, 768, 32, 32),
    "spark": (768, 768, 64, 16),
}


def solve(pose):
    """World transform of every bone for one pose: list of (cos, sin, tx, ty), ground point excluded.

    pose maps "Bone.r" (degrees), "Bone.x", "Bone.y" to values; missing channels are 0.
    """
    out = []
    for i, (name, parent, hx, hy) in enumerate(BONES):
        r = math.radians(pose.get(name + ".r", 0.0))
        dx, dy = pose.get(name + ".x", 0.0), pose.get(name + ".y", 0.0)
        c, s = math.cos(r), math.sin(r)
        # local: p -> h + R(p - h) + d
        lx = hx - (c * hx - s * hy) + dx
        ly = hy - (s * hx + c * hy) + dy
        if parent == 0:
            out.append((c, s, lx, ly))
            continue
        pc, ps, px, py = out[parent - 1]
        out.append((pc * c - ps * s, ps * c + pc * s, pc * lx - ps * ly + px, ps * lx + pc * ly + py))
    return out


def place(pose, world, point, bone):
    """Where an artboard point on a bone ends up, with root motion and squash."""
    c, s, tx, ty = world[bone]
    x, y = c * point[0] - s * point[1] + tx, s * point[0] + c * point[1] + ty
    gx, gy = GROUND
    sx, sy = pose.get("sx", 1.0), pose.get("sy", 1.0)
    return (gx + pose.get("x", 0.0) + (x - gx) * sx, gy + pose.get("y", 0.0) + (y - gy) * sy)


def angle(world, bone):
    c, s = world[bone][0], world[bone][1]
    return math.degrees(math.atan2(s, c))
