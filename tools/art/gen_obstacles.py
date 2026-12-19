"""Obstacles to clear and the water lily (HD, 32 texels per tile).

Obstacles: stump, boulder (2x2), thicket, crate, log (2x1), two variants
each; lily pads in three variants. Outputs assets/sprites/objects/<id>.png
strips at the same size and frame grid as before. Drawn with
hd_objects_kit / hd_objects_parts; catalog icons are left as they are.
"""

from __future__ import annotations

import random

from gen_objects import finish, stone_mass
from hd_objects_kit import KEEP, Sprite, save_strip
from hd_objects_parts import berry_cluster, crack, moss
from gen_objects2 import mushroom


def rings(s: Sprite, cx: float, cy: float, rx: float, ry: float) -> None:
    """Cut wood face: bark rim, growth rings, a darker heart."""
    s.ellipse(cx, cy, rx, ry, "bark", 2)
    s.ellipse(cx, cy, rx - 1, ry - 0.8, "cutwood", 1)
    for k, t in ((0.7, 2), (0.45, 1), (0.22, 3)):
        s.ellipse(cx + 0.3, cy + 0.2, (rx - 1) * k + 0.4, (ry - 0.8) * k + 0.3, "cutwood", t)
        if k > 0.3:
            s.ellipse(cx + 0.3, cy + 0.2, (rx - 1) * k - 0.6, (ry - 0.8) * k - 0.5, "cutwood", 1)
    s.line(cx + 1, cy, cx + rx - 2, cy + ry * 0.5, "cutwood", 3)   # drying crack


def stump(variant: int) -> Sprite:
    s = Sprite(32, 40)
    for d in (-1, 1):                                 # roots spreading on the ground
        s.poly([(16 + d * 5, 28), (16 + d * 14, 38), (16 + d * 4, 38)], "bark", 2 if d < 0 else 3)
    s.cyl_v(8, 20, 16, 18, "bark")
    s.bark_lines(8, 23, 16, 14, 5 + variant)
    s.hline(4, 27, 38, "bark", 4)
    rings(s, 16, 20, 8.5, 4.6)
    if variant == 1:                                  # mushrooms on the side
        mushroom(s, 23, 27, 3.6, 4, "red", "petal_white")
        mushroom(s, 6, 33, 2.6, 3, "red", None)
    else:                                             # a moss patch
        moss(s, 12, 31, 3.5, 2.5, "bark", 4)
    return finish(s)


def boulder(variant: int) -> Sprite:
    s = Sprite(64, 60)
    shapes = [(32, 38, 26, 18), (20, 43, 14, 12), (45, 43, 16, 12)] if variant == 0 else \
        [(30, 36, 24, 20), (49, 45, 12, 10)]
    stone_mass(s, shapes, seed=40 + variant, facets=6)
    for x in range(64):                               # contact shade
        for y in range(59, 50, -1):
            if s.opaque(x, y):
                s.put(x, y, "stone", 4)
                break
    crack(s, 34, 30, [(3, 5), (-2, 5), (2, 4)])
    crack(s, 16, 40, [(4, 3), (2, 4)])
    if variant == 1:                                  # mossy cap
        moss(s, 27, 22, 13, 4.5, "stone", 7)
        moss(s, 40, 28, 4, 2, "stone", 8)
    return finish(s)


def thicket(variant: int) -> Sprite:
    s = Sprite(32, 40)
    rng = random.Random(70 + variant)
    for _ in range(6):                                # thorny twigs poking out behind
        x0, y0 = rng.randint(6, 26), rng.randint(14, 30)
        x1, y1 = x0 + rng.choice((-1, 1)) * rng.randint(7, 10), y0 - rng.randint(4, 9)
        s.line(x0, y0, x1, y1, "darkwood", 2)
        s.put(x1, y1 - 1, "darkwood", 1)
    clumps = [(16, 17, 8), (9, 26, 8), (23, 26, 8), (16, 30, 9)]
    s.canopy(clumps, "thorn", seed=60 + variant, micro=2.2)
    for x, y in [(7, 20), (24, 18), (14, 33), (26, 31), (18, 12)]:   # thorns on the front
        if s.opaque(x, y):
            s.put(x, y, "darkwood", 1, KEEP)
            s.put(x + 1, y + 1, "darkwood", 3, KEEP)
    if variant == 1:                                  # wild berries
        for x, y in [(9, 22), (19, 18), (21, 29), (11, 31)]:
            berry_cluster(s, x, y, "violet")
    return finish(s)


def crate(variant: int) -> Sprite:
    s = Sprite(32, 36)
    s.rect(4, 8, 24, 5, "plank", 1)                   # lid
    s.hline(4, 27, 8, "plank", 0)
    s.hline(4, 27, 12, "plank", 3)
    s.planks_h(4, 13, 24, 21, "plank", board=7, seed=4 + variant)
    s.vline(27, 13, 33, "plank", 4)
    for x in (4, 25):                                 # corner posts
        s.rect(x, 13, 3, 21, "darkwood", 2)
        s.vline(x, 13, 33, "darkwood", 1)
    s.line(7, 31, 24, 15, "darkwood", 2)              # diagonal brace
    s.line(7, 32, 24, 16, "darkwood", 3)
    for x, y in [(5, 16), (26, 16), (5, 31), (26, 31)]:
        s.nail(x, y)
    s.hline(4, 27, 34, "plank", 4)
    if variant == 1:                                  # broken corner + moss
        for y in range(19, 26):
            for x in range(21, 25 - (y - 19) // 2):
                s.put(x, y, "darkwood", 5 if y > 20 else 4)
        s.rect(20, 18, 4, 1, "plank", 0)
        moss(s, 9, 32, 5, 2, "plank", 2)
    return finish(s, clean=False)


def log(variant: int) -> Sprite:
    s = Sprite(64, 32)
    s.cyl_h(8, 12, 48, 16, "bark")
    s.hline(8, 55, 27, "bark", 4)
    rng = random.Random(9 + variant)
    for x in range(10, 52, 5):                        # bark lines along the log
        y = rng.randint(14, 22)
        ln = rng.randint(4, 7)
        s.hline(x, x + ln, y, "bark", 4)
        s.hline(x + 1, x + ln - 1, y - 1, "bark", 1 if y < 19 else 2)
    s.knot(24, 20)
    s.ellipse(8.5, 20, 3, 8, "bark", 4)               # far end
    rings(s, 55, 20, 5.2, 8.2)                        # cut end with rings (right side)
    if variant == 1:                                  # moss and a sprout
        moss(s, 25, 12, 9, 2.2, "bark", 3)
        s.vline(36, 6, 11, "stem", 2)
        s.rect(37, 5, 3, 2, "leaf", 1)
        s.rect(33, 7, 3, 2, "leaf", 2)
    return finish(s)


def lily(variant: int) -> Sprite:
    s = Sprite(32, 32)
    pads = [[(16, 20, 10, 6.4)], [(14, 20, 10, 6.4)], [(12, 18, 8, 5.2), (22, 24, 7.2, 4.8)]][variant]
    for cx, cy, rx, ry in pads:
        s.ellipse(cx, cy + 1, rx, ry, "leaf", 4)                   # pad edge
        for x, y, dx, dy in s.ellipse_px(cx, cy, rx, ry - 0.6):
            t = 2 if dx * 0.6 + dy * 0.8 > -0.2 else 1
            if dx * 0.6 + dy * 0.8 < -0.7:
                t = 0
            s.put(x, y, "leaf", t)
        for k in range(1, 4):                                       # veins
            s.line(cx, cy, cx - rx * 0.7 + k * rx * 0.25, cy - ry * 0.8, "leaf", 3)
        # The notch: a wedge cut from the centre to the right edge.
        for x in range(round(cx), round(cx + rx) + 2):
            spread = (x - cx) * 0.35
            for y in range(round(cy - spread), round(cy + spread) + 1):
                s.erase(x, y)
    if variant == 1:                                               # pink blossom
        for dx, dy, t in ((-3, -1, 1), (3, -1, 2), (0, -4, 0), (-2, 2, 2), (2, 2, 3)):
            s.ellipse(14 + dx, 15 + dy, 2.6, 2, "blossom", t)
        s.rect(13, 14, 2, 2, "yellow", 1, KEEP)
    return finish(s)


OBJECTS = {
    "stump": (stump, 2),
    "boulder": (boulder, 2),
    "thicket": (thicket, 2),
    "crate": (crate, 2),
    "log": (log, 2),
    "lily": (lily, 3),
}


def main() -> None:
    for oid, (fn, count) in OBJECTS.items():
        save_strip(oid, [fn(i) for i in range(count)])


if __name__ == "__main__":
    main()
