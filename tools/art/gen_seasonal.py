"""Seasonal and holiday decorations (HD, 32 texels per tile).

snowman (winter), festive_tree (New Year), pumpkin_lantern (Halloween),
flower_arch (spring) -> assets/sprites/objects/<id>.png. Run
tools/art/gen_object_icons.py and normals.py after.
"""

from __future__ import annotations

from gen_objects import finish, pine
from hd_objects_kit import KEEP, Sprite, save_strip


def snowman() -> Sprite:
    s = Sprite(32, 48)
    s.sphere(16, 38, 10, 8.5, "petal_white")                 # base
    s.sphere(16, 25, 7.5, 6.5, "petal_white")                # middle
    s.sphere(16, 14, 5.5, 5, "petal_white")                  # head
    s.rect(11, 6, 10, 2, "darkwood", 4)                      # hat brim
    s.rect(12, 1, 8, 6, "darkwood", 4)                       # hat
    s.hline(12, 19, 5, "red", 2)                             # hat band
    s.put(14, 13, "darkwood", 5, KEEP)                       # eyes
    s.put(18, 13, "darkwood", 5, KEEP)
    s.hline(16, 19, 15, "autumn", 2, KEEP)                   # carrot nose
    s.put(20, 15, "autumn", 3, KEEP)
    s.hline(10, 22, 19, "red", 2)                            # scarf
    s.hline(10, 22, 20, "red", 3)
    s.rect(19, 20, 3, 5, "red", 3)
    for y in (23, 26, 29):                                   # buttons
        s.put(16, y, "darkwood", 5, KEEP)
    s.line(9, 24, 2, 19, "bark", 3)                          # stick arms
    s.line(23, 24, 30, 19, "bark", 3)
    return finish(s, clean=False)


def festive_tree() -> Sprite:
    s = pine(0)
    lights = [(10, 30), (22, 26), (16, 38), (8, 44), (24, 42), (13, 50), (20, 50), (17, 20), (12, 36), (21, 34)]
    colors = ["red", "yellow", "glow_cyan", "violet"]
    for i, (x, y) in enumerate(lights):
        if y < s.h and s.opaque(x, y):
            s.put(x, y, colors[i % 4], 0, KEEP)
            s.put(x + 1, y, colors[i % 4], 1, KEEP)
            s.put(x, y + 1, colors[i % 4], 2, KEEP)
            s.put(x + 1, y + 1, colors[i % 4], 3, KEEP)
    top = min(y for y in range(s.h) for x in range(s.w) if s.opaque(x, y))
    cx = s.w // 2
    s.put(cx, top, "gold", 0, KEEP)                          # star on top
    s.put(cx - 1, top + 1, "gold", 1, KEEP)
    s.put(cx + 1, top + 1, "gold", 1, KEEP)
    s.put(cx, top + 1, "gold", 0, KEEP)
    s.put(cx, top + 2, "gold", 2, KEEP)
    return s


def pumpkin_lantern() -> Sprite:
    s = Sprite(32, 32)
    s.sphere(10, 21, 7, 8, "pumpkin")                        # three lobes
    s.sphere(22, 21, 7, 8, "pumpkin")
    s.sphere(16, 21, 8, 9, "pumpkin")
    for x in (11, 21):
        s.vline(x, 15, 27, "pumpkin", 4)
    s.rect(15, 9, 3, 5, "stem", 3)                           # stem
    s.put(18, 10, "leaf", 2, KEEP)
    for x, y in ((12, 19), (20, 19)):                        # glowing eyes
        s.poly([(x - 2, y + 1), (x + 2, y + 1), (x, y - 2)], "darkwood", 5, KEEP)
        s.rect(x - 1, y, 2, 1, "lamp", 1, KEEP)
    s.rect(15, 21, 2, 2, "lamp", 2, KEEP)                    # nose
    s.hline(10, 22, 24, "darkwood", 5, KEEP)                 # grin
    s.hline(11, 21, 25, "lamp", 1, KEEP)
    s.hline(12, 20, 26, "darkwood", 5, KEEP)
    for x in (13, 16, 19):
        s.put(x, 25, "darkwood", 5, KEEP)
    return finish(s, clean=False)


def flower_arch() -> Sprite:
    s = Sprite(64, 64)
    for x in (6, 54):                                        # posts
        s.cyl_v(x, 18, 5, 44, "plank")
    for i in range(0, 49):                                   # arched beam
        x = 8 + i
        y = int(14 + ((i - 24) / 24.0) ** 2 * 8)
        s.rect(x, y, 1, 4, "plank", 2)
    s.canopy([(10, 18, 6), (20, 13, 6), (32, 11, 7), (44, 13, 6), (54, 18, 6),
              (8, 30, 4), (56, 30, 4), (8, 42, 4), (56, 42, 4)], "leaf", seed=11)
    flowers = [(10, 14), (18, 10), (27, 8), (36, 9), (45, 11), (53, 15), (7, 28), (57, 27),
               (9, 40), (55, 39), (23, 15), (40, 15), (32, 14)]
    for i, (x, y) in enumerate(flowers):
        ramp = ["blossom", "yellow", "petal_white", "violet"][i % 4]
        s.put(x, y, ramp, 1, KEEP)
        s.put(x + 1, y, ramp, 2, KEEP)
        s.put(x, y + 1, ramp, 2, KEEP)
        s.put(x + 1, y + 1, ramp, 3, KEEP)
    return finish(s, clean=False)


def main() -> None:
    save_strip("snowman", [snowman()])
    save_strip("festive_tree", [festive_tree()])
    save_strip("pumpkin_lantern", [pumpkin_lantern()])
    save_strip("flower_arch", [flower_arch()])


if __name__ == "__main__":
    main()
