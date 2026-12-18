"""Placeables, part 2 (milestone 14): objects for island levels 3-10.

Same conventions as gen_objects: a strip of frames per object (variants),
anchored at the bottom-centre of the footprint, plus an 18x18 catalog icon.
"""

from __future__ import annotations

import math
import random

from canvas import REPO_ROOT, Canvas
from gen_objects import blob_canopy, make_icon, strip


def mushrooms(variant: int) -> Canvas:
    c = Canvas(16, 16)
    cap, spot = ("flower_red", "white") if variant == 0 else ("wood", "sand")
    for cx, cy, r, h in [(5, 8, 3.2, 5), (11, 10, 2.6, 4), (8, 12.5, 1.8, 2)]:
        c.rect(round(cx) - 1, round(cy), 2, h, "ui_light_cream")
        c.ellipse(cx, cy, r, r * 0.7, cap)
        c.set(round(cx - r * 0.4), round(cy) - 1, spot)
        c.set(round(cx + r * 0.3), round(cy), spot)
    c.outline("ui_dark")
    return c


def garden_bed(variant: int) -> Canvas:
    c = Canvas(16, 16)
    c.rect(1, 6, 14, 9, "dark_wood")            # wooden frame
    c.rect(2, 7, 12, 7, "soil")
    for x in range(3, 14, 2):
        c.set(x, 9, "soil_dark")
        c.set(x + 1, 12, "soil_dark")
    crop = ["forest", "flower_red", "gold"][variant]
    for x in (4, 8, 12):
        if variant == 0:                        # cabbages
            c.ellipse(x, 9, 1.8, 1.4, "light_green")
            c.set(x, 9, "forest")
        else:                                   # carrots / pumpkins peeking out
            c.rect(x, 6, 1, 3, "grass")
            c.ellipse(x, 10, 1.4, 1.2, crop)
    c.outline("ui_dark")
    return c


def feeder(variant: int) -> Canvas:
    c = Canvas(16, 32)
    c.rect(7, 14, 2, 17, "dark_wood")           # post
    c.rect(7, 14, 1, 17, "wood")
    c.rect(2, 12, 12, 3, "wood")                # tray with seeds
    c.rect(3, 11, 10, 1, "gold")
    for x in (4, 7, 10):
        c.set(x, 11, "sand")
    for y in range(4, 10):                      # little roof
        half = 2 + (y - 4) * 1.2
        c.hline(round(8 - half), round(8 + half), y, "flower_red" if variant == 0 else "deep_water")
    c.rect(3, 10, 1, 2, "dark_wood")
    c.rect(12, 10, 1, 2, "dark_wood")
    c.outline("ui_dark")
    return c


def tulips(variant: int) -> Canvas:
    c = Canvas(16, 16)
    color = ["flower_red", "flower_yellow", "flower_violet"][variant]
    for x, h in ((3, 7), (6, 9), (9, 8), (12, 6)):
        c.rect(x, 15 - h, 1, h, "forest")
        c.set(x + 1, 13, "grass")
        top = 15 - h
        c.rect(x - 1, top - 2, 3, 3, color)
        c.set(x, top - 3, color)
        c.set(x - 1, top - 3, color)
        c.set(x + 1, top - 3, color)
        c.set(x, top - 1, "white" if color != "flower_yellow" else "gold")
    c.outline("ui_dark")
    return c


def birch(variant: int) -> Canvas:
    c = Canvas(24, 44)
    c.rect(11, 24, 3, 19, "ui_light_cream")     # white trunk with dark marks
    for y in (27, 31, 35, 39):
        c.set(11 + (y % 2), y, "ui_dark")
        c.set(13, y + 1, "stone_dark")
    layouts = [[(12, 14, 7), (7, 19, 5), (17, 19, 5), (12, 8, 5)],
               [(12, 15, 8), (6, 20, 5), (18, 21, 5), (12, 8, 5)]]
    light = "light_green" if variant == 0 else "flower_yellow"
    base = "grass" if variant == 0 else "gold"
    blob_canopy(c, layouts[variant], seed=40 + variant, dark="forest", base=base,
                light=light, speck="white" if variant == 0 else "sand")
    c.outline("ui_dark")
    return c


def old_oak(variant: int) -> Canvas:
    c = Canvas(48, 64)
    c.rect(20, 38, 9, 25, "dark_wood")          # thick old trunk
    c.rect(20, 38, 2, 25, "wood")
    c.rect(16, 58, 4, 5, "dark_wood")           # roots
    c.rect(29, 58, 4, 5, "dark_wood")
    c.ellipse(25, 48, 2.0, 2.6, "soil_dark")    # hollow (owls love it)
    c.ellipse(25, 48.6, 1.2, 1.6, "ui_dark")
    blobs = [(24, 26, 15), (11, 31, 10), (37, 31, 10), (16, 16, 10), (32, 16, 10), (24, 9, 8)]
    blob_canopy(c, blobs, seed=99 + variant)
    if variant == 1:                            # moss and a swing of ivy
        for y in range(36, 52, 3):
            c.set(29, y, "light_green")
        c.rect(20, 40, 1, 6, "light_green")
    c.outline("ui_dark")
    return c


def coop(variant: int) -> Canvas:
    c = Canvas(32, 40)
    c.rect(4, 20, 24, 17, "wood")               # walls of planks
    for x in range(4, 28, 4):
        c.rect(x, 20, 1, 17, "dark_wood")
    c.rect(4, 36, 24, 2, "stone_dark")
    c.rect(13, 26, 6, 10, "soil_dark")          # little door + ramp
    c.ellipse(16, 25, 3, 2, "soil_dark")
    c.rect(12, 36, 8, 2, "dark_wood")
    c.rect(6, 24, 4, 4, "dark_wood")            # window with straw
    c.rect(7, 25, 2, 2, "gold")
    for y in range(6, 21):                      # roof
        half = 4 + (y - 6) * 0.9
        for x in range(round(16 - half), round(16 + half)):
            c.set(x, y, ("flower_red" if variant == 0 else "deep_water") if (x + y) % 5 else "soil")
    c.rect(1, 20, 30, 1, "soil")
    c.set(24, 34, "ui_light_cream")             # an egg by the wall
    c.outline("ui_dark")
    return c


def gazebo(variant: int) -> Canvas:
    c = Canvas(32, 44)
    c.ellipse(16, 38, 14, 4, "stone")           # round floor
    c.ellipse(16, 37, 12, 3, "ui_cream")
    for x in (4, 12, 20, 27):                   # columns
        c.rect(x, 18, 2, 20, "ui_light_cream")
        c.rect(x + 1, 18, 1, 20, "ui_cream")
    c.rect(3, 30, 26, 1, "wood")                # railing
    for y in range(3, 19):                      # dome roof
        half = 3 + math.sqrt(max(0, 16 - (18 - y) * 0.9)) * 3.4
        for x in range(round(16 - half), round(16 + half)):
            c.set(x, y, ("forest" if variant == 0 else "flower_violet") if (x // 3 + y) % 4 else "deep_green")
    c.rect(15, 0, 2, 3, "gold")
    for x in range(5, 28, 4):                   # hanging flowers
        c.set(x, 19, "flower_pink")
    c.outline("ui_dark")
    return c


def stone_lantern(variant: int) -> Canvas:
    c = Canvas(16, 32)
    c.rect(4, 27, 8, 4, "stone_dark")           # base
    c.rect(6, 17, 4, 10, "stone")
    c.rect(3, 13, 10, 4, "stone")               # light box
    c.rect(5, 14, 6, 2, "flower_yellow")
    c.set(7, 14, "white")
    for y in range(7, 13):                      # pagoda roof
        half = 2 + (y - 7)
        c.hline(8 - half, 7 + half, y, "stone_dark" if y == 12 else "stone")
    c.rect(7, 5, 2, 2, "stone")
    c.outline("ui_dark")
    return c


def windmill(variant: int) -> Canvas:
    c = Canvas(32, 64)
    for y in range(26, 62):                     # tapering tower
        half = 8 + (y - 26) * 0.12
        c.hline(round(16 - half), round(15 + half), y, "ui_cream" if (y // 4) % 2 else "cream")
    c.rect(13, 50, 6, 12, "dark_wood")
    c.rect(14, 34, 4, 4, "light_water")
    for y in range(16, 27):                     # cap
        half = 3 + (y - 16) * 0.65
        c.hline(round(16 - half), round(15 + half), y, "soil")
    # four sails around the hub
    hub = (16, 22)
    angle = 0.35 if variant == 0 else 1.1
    for k in range(4):
        a = angle + k * math.pi / 2
        for t in range(3, 15):
            x = hub[0] + math.cos(a) * t
            y = hub[1] + math.sin(a) * t
            c.set(round(x), round(y), "dark_wood")
            if t > 5:
                px = -math.sin(a)
                py = math.cos(a)
                for w in (1, 2, 3):
                    c.set(round(x + px * w), round(y + py * w), "ui_light_cream")
    c.ellipse(16, 22, 1.6, 1.6, "gold")
    c.outline("ui_dark")
    return c


def star_beacon(variant: int) -> Canvas:
    c = Canvas(16, 48)
    for y in range(18, 46):                     # slim white tower with stripes
        half = 3 + (y - 18) * 0.08
        key = "flower_red" if (y // 6) % 2 == 0 else "ui_light_cream"
        c.hline(round(8 - half), round(7 + half), y, key)
    c.rect(3, 45, 10, 2, "stone_dark")
    c.rect(4, 12, 8, 6, "deep_water")           # lamp room
    c.rect(5, 13, 6, 4, "flower_yellow")
    c.set(7, 14, "white")
    c.set(8, 15, "white")
    for y in range(6, 12):
        c.hline(8 - (y - 5), 7 + (y - 5), y, "deep_water")
    c.rect(7, 3, 2, 3, "gold")
    c.set(7, 1, "flower_yellow")
    c.outline("ui_dark")
    return c


OBJECTS = {
    "mushrooms": (mushrooms, 2),
    "garden_bed": (garden_bed, 3),
    "feeder": (feeder, 2),
    "tulips": (tulips, 3),
    "birch": (birch, 2),
    "old_oak": (old_oak, 2),
    "coop": (coop, 2),
    "gazebo": (gazebo, 2),
    "stone_lantern": (stone_lantern, 1),
    "windmill": (windmill, 2),
    "star_beacon": (star_beacon, 1),
}


def main() -> None:
    for oid, (fn, count) in OBJECTS.items():
        frames = [fn(i) for i in range(count)]
        print(strip(frames).save(f"assets/sprites/objects/{oid}.png"))
        make_icon(frames[0]).save(REPO_ROOT / f"assets/sprites/icons/{oid}.png")


if __name__ == "__main__":
    main()
