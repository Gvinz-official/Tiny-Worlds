"""Creature homes (HD, 32 texels per tile).

insect_hotel, nest_box, burrow, pond_house -> assets/sprites/objects/<id>.png
(one frame each). Run tools/art/gen_object_icons.py and normals.py after.
"""

from __future__ import annotations

from gen_objects import finish
from hd_objects_kit import KEEP, Sprite, save_strip
from hd_objects_parts import mask_poly, shingles


def insect_hotel() -> Sprite:
    s = Sprite(32, 48)
    for x in (5, 25):                                       # legs
        s.rect(x, 38, 3, 9, "darkwood", 3)
    s.box(4, 14, 24, 26, 2, "plank")                        # frame
    s.rect(6, 17, 20, 21, "darkwood", 4)                    # dark inside
    # compartments: log ends, reeds, pinecone, straw
    for cx, cy in ((10, 21), (16, 21), (22, 21)):
        s.sphere(cx, cy, 2.6, 2.6, "cutwood")
        s.put(cx, cy, "cutwood", 4)
    s.hline(6, 25, 25, "plank", 2)
    for x in range(7, 25, 2):                               # reed tubes
        s.rect(x, 27, 2, 4, "yellow", 2)
        s.put(x, 28, "yellow", 5)
    s.hline(6, 25, 32, "plank", 2)
    for x in range(7, 25, 3):                               # straw
        s.vline(x, 33, 37, "yellow", 1)
        s.vline(x + 1, 34, 37, "yellow", 3)
    roof = mask_poly(32, 48, [(16, 3), (31, 15), (1, 15)])
    shingles(s, roof, "roof_green", 3, row_h=4, sw=5, seed=2)
    s.hline(1, 30, 15, "roof_green", 4)
    s.put(15, 9, "yellow", 1, KEEP)                         # a bee on the roof
    s.put(16, 9, "darkwood", 4, KEEP)
    return finish(s, clean=False)


def nest_box() -> Sprite:
    s = Sprite(32, 64)
    s.cyl_v(14, 26, 5, 37, "darkwood")                      # post
    s.bark_lines(14, 30, 5, 30, 4, "darkwood")
    s.hline(13, 19, 62, "darkwood", 4)
    s.cyl_v(8, 10, 17, 18, "bark")                          # hollow log box
    s.bark_lines(8, 12, 17, 16, 7, "bark")
    s.ellipse(16, 17, 3.5, 3.5, "darkwood", 5)              # entrance hole
    s.ellipse(15.5, 16.5, 2.5, 2.5, "darkwood", 4)
    s.rect(15, 22, 3, 1, "darkwood", 2)                     # perch
    s.poly([(5, 11), (27, 11), (24, 4), (8, 4)], "plank", 2)    # lid
    s.hline(8, 23, 4, "plank", 0)
    s.hline(5, 26, 11, "plank", 4)
    s.hline(9, 22, 6, "plank", 1)
    s.rect(20, 1, 3, 3, "leaf", 2)                          # a twig with leaves
    s.put(22, 1, "leaf", 0, KEEP)
    return finish(s, clean=False)


def burrow() -> Sprite:
    s = Sprite(32, 32)
    s.ellipse(16, 22, 14, 8, "leaf", 3)                     # grassy mound
    s.ellipse(15, 20, 12, 7, "leaf", 2)
    s.ellipse(12, 17, 7, 3, "leaf", 1)
    s.ellipse(16, 24, 6, 4.5, "soil", 3)                    # the hole
    s.ellipse(16, 25, 4.5, 3.5, "soil", 5)
    s.hline(11, 21, 21, "soil", 1)
    for x, y in ((6, 15), (24, 15), (9, 12), (21, 13)):     # tufts
        s.vline(x, y, y + 3, "stem", 1)
        s.vline(x + 1, y + 1, y + 3, "stem", 3)
    s.put(26, 19, "red", 1, KEEP)                           # a little flower
    s.put(5, 22, "yellow", 1, KEEP)
    return finish(s)


def pond_house() -> Sprite:
    s = Sprite(32, 48)
    for x in (5, 24):                                       # stilts
        s.rect(x, 34, 3, 13, "darkwood", 3)
    s.rect(3, 32, 26, 3, "plank", 2)                        # deck
    s.hline(3, 28, 32, "plank", 1)
    s.box(7, 18, 18, 14, 2, "plank")                        # hut
    s.planks_v(7, 20, 18, 12, "plank", board=4, seed=4)
    s.rect(13, 24, 6, 8, "darkwood", 5)                     # door
    s.ellipse(16, 24, 3, 2, "darkwood", 5)
    roof = mask_poly(32, 48, [(16, 6), (30, 19), (2, 19)])
    shingles(s, roof, "roof_brown", 6, row_h=4, sw=5, seed=5)
    s.hline(2, 29, 19, "roof_brown", 4)
    s.sphere(25, 29, 2.5, 2, "leaf")                        # lily leaf by the door
    s.put(25, 28, "petal_white", 0, KEEP)
    return finish(s, clean=False)


def main() -> None:
    save_strip("insect_hotel", [insect_hotel()])
    save_strip("nest_box", [nest_box()])
    save_strip("burrow", [burrow()])
    save_strip("pond_house", [pond_house()])


if __name__ == "__main__":
    main()
