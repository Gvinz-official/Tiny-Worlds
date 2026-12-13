"""Obstacles to clear (milestone 4), the water lily, and their icons.

Obstacles: stump, boulder (2x2), thicket, crate, log (2x1).
Outputs assets/sprites/objects/<id>.png strips and assets/sprites/icons/<id>.png.
"""

from __future__ import annotations

import random

from canvas import Canvas, REPO_ROOT
from gen_objects import blob_canopy, make_icon, strip


def stump(variant: int) -> Canvas:
    c = Canvas(16, 20)
    # Roots spreading on the ground.
    for x, y in [(2, 18), (3, 17), (13, 18), (12, 17), (5, 19), (11, 19)]:
        c.set(x, y, "dark_wood")
    c.rect(4, 10, 8, 9, "dark_wood")
    c.rect(4, 10, 2, 9, "wood")
    for y in range(11, 18, 3):                     # bark grooves
        c.set(8, y, "soil")
        c.set(10, y + 1, "soil")
    # Cut top with growth rings.
    c.ellipse(8, 10, 4.5, 2.6, "sand")
    c.ellipse(8, 10, 3.0, 1.6, "cream")
    c.ellipse(8, 10, 1.6, 0.9, "sand")
    c.set(8, 10, "wood")
    if variant == 1:                               # mushrooms on the side
        c.rect(11, 14, 3, 1, "flower_red")
        c.set(12, 13, "flower_red")
        c.set(12, 14, "white")
        c.set(12, 15, "cream")
        c.set(3, 16, "flower_red")
        c.set(3, 17, "cream")
    else:                                          # a moss patch
        c.rect(5, 15, 2, 2, "forest")
        c.set(5, 15, "grass")
    c.outline("ui_dark")
    return c


def boulder(variant: int) -> Canvas:
    c = Canvas(32, 30)
    blobs = [(16, 19, 13, 9), (10, 21, 7, 6), (22, 21, 8, 6)] if variant == 0 else \
        [(15, 18, 12, 10), (24, 22, 6, 5)]
    for cx, cy, rx, ry in blobs:
        c.ellipse(cx, cy, rx, ry, "stone_dark")
    for cx, cy, rx, ry in blobs:
        c.ellipse(cx - 1, cy - 1.5, rx - 1.5, ry - 1.8, "stone")
    rng = random.Random(40 + variant)
    for _ in range(9):                             # cracks and pits
        x, y = rng.randint(6, 26), rng.randint(14, 26)
        if c.is_color(x, y, "stone"):
            c.set(x, y, "stone_dark")
    c.set(9, 13, "white")
    c.set(10, 12, "white")
    c.set(11, 12, "ui_cream")
    if variant == 1:                               # mossy cap
        c.ellipse(14, 10.5, 7, 2.4, "forest")
        c.ellipse(13, 10, 5, 1.6, "grass")
        c.set(11, 9, "light_green")
        c.set(19, 12, "forest")
        c.set(20, 13, "forest")
    c.outline("ui_dark")
    return c


def thicket(variant: int) -> Canvas:
    c = Canvas(16, 20)
    blobs = [(8, 12, 6.5), (4, 15, 4), (12, 15, 4), (8, 8, 4.5)]
    blob_canopy(c, blobs, seed=60 + variant, dark="darkest_green", base="deep_green",
                light="forest", speck="grass")
    rng = random.Random(70 + variant)
    for _ in range(7):                             # thorny twigs poking out
        x, y = rng.randint(2, 13), rng.randint(5, 17)
        if c.get_alpha(x, y):
            c.set(x, y, "dark_wood")
    if variant == 1:                               # wild berries
        for x, y in [(5, 11), (10, 9), (11, 14)]:
            c.set(x, y, "flower_violet")
    c.outline("ui_dark")
    return c


def crate(variant: int) -> Canvas:
    c = Canvas(16, 18)
    c.rect(2, 5, 12, 12, "dark_wood")
    c.rect(3, 6, 10, 10, "wood")
    for y in (9, 13):                              # plank seams
        c.hline(3, 12, y, "dark_wood")
    c.rect(2, 5, 12, 2, "dark_wood")               # lid edge
    c.hline(3, 12, 5, "sand")
    for x in (3, 12):                              # corner posts
        c.rect(x, 6, 1, 10, "dark_wood")
    for x, y in [(4, 7), (11, 7), (4, 15), (11, 15)]:
        c.set(x, y, "soil_dark")                   # nails
    if variant == 1:                               # broken corner + moss
        for x, y in [(11, 10), (12, 10), (12, 11), (11, 11), (12, 12)]:
            c.set(x, y, "soil_dark")
        c.rect(3, 15, 4, 2, "forest")
        c.set(4, 15, "grass")
    c.outline("ui_dark")
    return c


def log(variant: int) -> Canvas:
    c = Canvas(32, 16)
    c.rect(4, 6, 24, 8, "dark_wood")
    c.rect(4, 6, 24, 3, "wood")
    for x in range(6, 26, 4):                      # bark lines
        c.set(x, 10, "soil")
        c.set(x + 1, 11, "soil")
    # Cut end with rings (right side).
    c.ellipse(27, 10, 2.6, 4.0, "sand")
    c.ellipse(27, 10, 1.5, 2.4, "cream")
    c.set(27, 10, "wood")
    if variant == 1:                               # moss and a sprout
        c.rect(9, 6, 7, 1, "grass")
        c.rect(10, 5, 4, 1, "forest")
        c.set(18, 4, "grass")
        c.set(18, 5, "forest")
        c.set(19, 3, "light_green")
    c.outline("ui_dark")
    return c


def lily(variant: int) -> Canvas:
    c = Canvas(16, 16)
    pads = [[(8, 10, 5, 3.2)], [(7, 10, 5, 3.2)], [(6, 9, 4, 2.6), (11, 12, 3.6, 2.4)]][variant]
    for cx, cy, rx, ry in pads:
        c.ellipse(cx, cy + 0.6, rx, ry, "deep_green")
        c.ellipse(cx, cy, rx, ry - 0.4, "forest")
        c.ellipse(cx - 1, cy - 0.6, rx * 0.5, ry * 0.4, "grass")
        # The notch: a wedge cut from the centre to the right edge.
        for x in range(round(cx), round(cx + rx) + 1):
            for y in (round(cy), round(cy) - 1 if x > cx + 2 else round(cy)):
                c.img.putpixel((x, y), (0, 0, 0, 0))
    if variant == 1:                               # pink blossom
        c.ellipse(7, 7.5, 2.4, 1.8, "flower_pink")
        c.set(6, 6, "white")
        c.set(8, 6, "white")
        c.set(7, 7, "flower_yellow")
    c.outline("darkest_green")
    return c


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
        frames = [fn(i) for i in range(count)]
        print(strip(frames).save(f"assets/sprites/objects/{oid}.png"))
        icon_path = REPO_ROOT / f"assets/sprites/icons/{oid}.png"
        make_icon(frames[0]).save(icon_path)


if __name__ == "__main__":
    main()
