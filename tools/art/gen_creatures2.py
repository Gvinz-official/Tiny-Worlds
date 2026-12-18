"""Creature sheets, part 2 (milestone 14): 14 more species and 3 legendaries.

Same layout as gen_creatures: 4 frames x 4 rows (idle, move, sleep,
interact), facing right. Small fliers 10x10, ground/water animals 16x16,
owl and fox 16x16 too (they read well at that size), legendaries 32x32.
"""

from __future__ import annotations

import math

from canvas import Canvas
from gen_creatures import sheet


def heart(c: Canvas, row: str, f: int, x: int, y: int) -> None:
    if row == "interact" and f in (1, 2):
        c.set(x, y, "flower_red")
        c.set(x + 1, y - 1 + (f - 1), "flower_red")


def bob(row: str, f: int, amp: int = 1) -> int:
    if row == "sleep":
        return 0
    return [0, -amp, 0, amp][f] if row in ("idle", "interact") else [0, -amp, -amp, 0][f]


# --- fliers (10x10) ----------------------------------------------------------

def ladybug(c: Canvas, row: str, f: int) -> None:
    by = 6 + bob(row, f)
    flying = row == "move" and f % 2 == 0
    if flying:
        c.ellipse(3, by - 3, 1.6, 1.2, "white")
        c.ellipse(7, by - 3, 1.6, 1.2, "white")
    c.ellipse(5, by, 3.0, 2.4, "flower_red")
    c.set(5, by - 2, "ui_dark")
    c.rect(5, by - 1, 1, 3, "ui_dark")                     # wing split
    c.set(3, by, "ui_dark")
    c.set(7, by + 1, "ui_dark")
    c.set(4, by - 1, "white")
    c.ellipse(8.5, by, 1.4, 1.4, "ui_dark")                # head
    if row != "sleep":
        c.set(9, by - 1, "white")
    heart(c, row, f, 1, 2)


def sparrow(c: Canvas, row: str, f: int) -> None:
    by = 6 + bob(row, f)
    if row == "sleep":
        c.ellipse(5, 7, 3.4, 2.4, "wood")
        c.ellipse(5, 7.6, 2.6, 1.4, "sand")
        c.ellipse(7, 5.4, 1.8, 1.6, "dark_wood")
        c.hline(7, 8, 5, "ui_dark")
        return
    wing_up = row == "move" and f in (0, 2)
    c.ellipse(4.6, by, 3.2, 2.2, "wood")                   # body
    c.ellipse(5, by + 0.8, 2.4, 1.2, "sand")               # belly
    c.set(1, by - 1, "dark_wood")                          # tail
    c.set(2, by - 1, "dark_wood")
    c.ellipse(7.4, by - 1.6, 1.8, 1.6, "dark_wood")        # head
    c.set(8, by - 2, "ui_dark")                            # eye
    c.set(9, by - 1, "gold")                               # beak
    if wing_up:
        c.ellipse(4, by - 3, 2.2, 1.0, "dark_wood")
    else:
        c.ellipse(4.4, by - 0.4, 2.0, 1.0, "dark_wood")
    heart(c, row, f, 1, 1)


def dragonfly(c: Canvas, row: str, f: int) -> None:
    by = 5 + bob(row, f)
    open_ = row != "sleep" and f % 2 == 0
    c.hline(1, 6, by, "water")                             # long body
    c.set(0, by, "deep_water")
    c.ellipse(7.4, by, 1.6, 1.4, "deep_water")             # head
    c.set(8, by - 1, "light_water")
    if open_:
        c.ellipse(4, by - 2, 2.4, 0.9, "ui_light_cream")
        c.ellipse(4, by + 2, 2.4, 0.9, "ui_light_cream")
    else:
        c.ellipse(3.6, by - 1.4, 2.6, 0.7, "light_water")
    heart(c, row, f, 8, 2)



# --- swimmers (16x16: they sit low, half under the surface) --------------------

def ripple(c: Canvas, y: int, f: int, x0: int = 2, x1: int = 13) -> None:
    for x in range(x0, x1 + 1):
        if (x + f) % 4 != 0:
            c.set(x, y, "light_water")


def duck(c: Canvas, row: str, f: int) -> None:
    by = 11 + (0 if row == "sleep" else [0, 0, 1, 0][f])
    c.ellipse(7, by, 5.0, 2.6, "ui_light_cream")           # body on the water
    c.ellipse(6, by - 0.6, 3.6, 1.6, "white")
    c.set(2, by - 2, "ui_light_cream")                     # tail tip
    if row == "sleep":
        c.ellipse(9, by - 2, 2.4, 2.0, "white")            # head tucked
        c.set(10, by - 2, "gold")
        c.hline(9, 10, by - 3, "ui_dark")
    else:
        dip = row == "interact" and f in (1, 2)
        hy = by - (2 if dip else 5)
        c.rect(10, hy + 1, 2, 3, "white")                  # neck
        c.ellipse(11, hy, 2.2, 2.0, "white")
        c.set(12, hy - 1, "ui_dark")
        c.rect(13, hy, 2, 1, "gold")                       # beak
    c.ellipse(6, by - 1, 2.0, 1.0, "ui_cream")             # wing
    ripple(c, by + 3, f)


def fish(c: Canvas, row: str, f: int) -> None:
    by = 11 + bob(row, f)
    jump = row == "interact" and f in (1, 2)
    if jump:
        by -= 5
    tail = [0, 1, 0, -1][f] if row != "sleep" else 0
    c.ellipse(8, by, 4.0, 2.2, "flower_red" if row != "sleep" else "wood")
    c.ellipse(8, by + 0.8, 3.0, 1.0, "gold")
    c.set(3, by - 1 + tail, "flower_red")
    c.set(3, by + 1 + tail, "flower_red")
    c.set(4, by + tail, "flower_red")
    c.set(11, by - 1, "ui_dark")
    c.set(8, by - 2, "flower_yellow")                      # fin
    if not jump:
        ripple(c, 13, f, 3, 12)


# --- ground animals (16x16) ----------------------------------------------------

def snail(c: Canvas, row: str, f: int) -> None:
    stretch = [0, 1, 1, 0][f] if row == "move" else 0
    by = 13
    c.ellipse(9 + stretch * 0.5, by, 5.0 + stretch, 1.4, "sand")          # foot
    c.ellipse(7, by - 4, 3.6, 3.6, "wood")                 # shell
    c.ellipse(7, by - 4, 2.4, 2.4, "dark_wood")
    c.ellipse(7, by - 4, 1.2, 1.2, "wood")
    if row == "sleep":
        return                                             # hidden in its shell
    hx = 13 + stretch
    c.rect(hx - 1, by - 3, 2, 3, "sand")
    c.set(hx - 1, by - 5, "sand")
    c.set(hx, by - 5, "sand")
    c.set(hx - 1, by - 6, "ui_dark")
    c.set(hx + 1, by - 6, "ui_dark")
    heart(c, row, f, 13, 3)


def hedgehog(c: Canvas, row: str, f: int) -> None:
    if row == "sleep":
        c.ellipse(8, 11, 5.0, 3.6, "soil_dark")            # a spiky ball
        for x in range(4, 13, 2):
            c.set(x, 7 + (x % 3), "soil")
        c.ellipse(8, 12.4, 3.0, 1.4, "sand")
        return
    lift = [0, 1, 0, 1][f] if row == "move" else 0
    by = 12 - lift
    c.ellipse(7, by - 1, 5.2, 3.8, "soil_dark")            # spines
    for x in range(3, 12, 2):
        c.set(x, by - 4 - (x // 2) % 2, "soil")
    c.ellipse(11.8, by, 2.4, 2.0, "sand")                  # face
    c.set(14, by + 1, "ui_dark")                           # nose
    c.set(12, by - 1, "ui_dark")
    c.rect(5, by + 3, 2, 1, "dark_wood")
    c.rect(9, by + 3, 2, 1, "dark_wood")
    heart(c, row, f, 13, 3)


def vole(c: Canvas, row: str, f: int) -> None:
    lift = [0, 1, 0, 1][f] if row == "move" else 0
    by = 13 - lift
    if row == "sleep":
        c.ellipse(8, 12, 3.6, 2.4, "wood")
        c.ellipse(10, 11.4, 1.6, 1.4, "dark_wood")
        c.hline(3, 5, 13, "flower_pink")
        return
    c.ellipse(7.5, by - 1, 3.6, 2.4, "wood")
    c.ellipse(7.5, by, 2.6, 1.2, "sand")
    c.ellipse(10.6, by - 2, 2.0, 1.6, "wood")
    c.set(10, by - 4, "dark_wood")                         # ear
    c.set(11, by - 2, "ui_dark")
    c.set(12, by - 1, "flower_pink")
    c.hline(2, 4, by, "flower_pink")                       # tail
    if row == "interact" and f in (1, 2):                  # nibbling a seed
        c.set(13, by - 1, "gold")
    heart(c, row, f, 12, 4)


def turtle(c: Canvas, row: str, f: int) -> None:
    step = [0, 1, 0, -1][f] if row == "move" else 0
    by = 12
    c.ellipse(8, by - 1, 5.0, 3.4, "forest")               # shell
    c.ellipse(8, by - 1.6, 3.6, 2.2, "grass")
    c.set(6, by - 2, "deep_green")
    c.set(10, by - 2, "deep_green")
    c.hline(4, 12, by + 1, "deep_green")
    c.rect(4 + step, by + 2, 2, 1, "light_green")          # feet
    c.rect(10 - step, by + 2, 2, 1, "light_green")
    if row == "sleep":
        c.set(13, by, "light_green")
        return
    c.ellipse(13.4, by - 1, 1.8, 1.6, "light_green")       # head
    c.set(14, by - 2, "ui_dark")
    heart(c, row, f, 14, 4)


def crab(c: Canvas, row: str, f: int) -> None:
    by = 12 + (1 if row == "sleep" else 0)
    side = [0, 1, 0, -1][f] if row == "move" else 0
    c.ellipse(8 + side, by - 1, 4.4, 2.6, "flower_red")
    c.ellipse(8 + side, by - 1.6, 3.2, 1.4, "wood")
    for lx in (4, 6, 10, 12):                              # legs
        c.set(lx + side, by + 2, "flower_red")
    up = row == "interact" and f in (1, 2)
    for cx in (3, 13):                                     # claws
        c.ellipse(cx + side, by - (4 if up else 2), 1.4, 1.4, "flower_red")
    if row != "sleep":
        c.set(7 + side, by - 4, "ui_dark")
        c.set(9 + side, by - 4, "ui_dark")
        c.set(7 + side, by - 3, "flower_red")
        c.set(9 + side, by - 3, "flower_red")


def cat(c: Canvas, row: str, f: int) -> None:
    if row == "sleep":
        c.ellipse(8, 12, 5.0, 2.8, "stone")                # curled up loaf
        c.ellipse(8, 11.4, 4.0, 1.8, "ui_cream")
        c.ellipse(11.6, 10.6, 2.4, 2.0, "stone")
        c.set(10, 8, "stone")
        c.set(13, 8, "stone")
        c.hline(11, 12, 10, "ui_dark")
        c.hline(3, 6, 13, "stone_dark")                    # tail around
        return
    lift = [0, 1, 0, 1][f] if row == "move" else 0
    by = 12 - lift
    tail = [0, -1, 0, 1][f]
    c.rect(2, by - 5 + tail, 1, 4, "stone_dark")           # tail up
    c.ellipse(7, by - 1, 4.4, 2.6, "stone")
    c.ellipse(7, by - 0.2, 3.0, 1.2, "ui_cream")
    c.ellipse(11.4, by - 4, 2.6, 2.4, "stone")             # head
    c.set(10, by - 7, "stone")                             # ears
    c.set(13, by - 7, "stone")
    c.set(10, by - 6, "stone_dark")
    c.set(13, by - 6, "stone_dark")
    if row == "interact":
        c.hline(11, 12, by - 4, "ui_dark")                 # happy closed eyes
    else:
        c.set(11, by - 4, "light_green")
        c.set(13, by - 4, "light_green")
    c.set(12, by - 3, "flower_pink")
    for lx in (4, 6, 9, 11):
        c.set(lx, by + 2, "stone_dark")
    heart(c, row, f, 14, 3)


def chicken(c: Canvas, row: str, f: int) -> None:
    peck = row == "interact" and f in (1, 2)
    lift = [0, 1, 0, 1][f] if row == "move" else 0
    by = 12 - lift
    c.ellipse(7, by - 2, 4.4, 3.4, "white")
    c.ellipse(6, by - 2, 2.6, 1.8, "ui_light_cream")       # wing
    c.set(2, by - 5, "white")                              # tail
    c.set(3, by - 6, "white")
    if row == "sleep":
        c.ellipse(9, by - 4, 2.2, 2.0, "white")
        c.set(9, by - 6, "flower_red")
        c.hline(9, 10, by - 4, "ui_dark")
    else:
        hy = by - (2 if peck else 6)
        hx = 12 if peck else 10
        c.ellipse(hx, hy, 2.0, 2.0, "white")
        c.set(hx, hy - 2, "flower_red")                    # comb
        c.set(hx + 1, hy - 2, "flower_red")
        c.set(hx + 1, hy, "ui_dark")
        c.set(hx + 2, hy + 1, "gold")                      # beak
        c.set(hx + 1, hy + 2, "flower_red")                # wattle
    c.set(6, by + 2, "gold")
    c.set(8, by + 2, "gold")


def fox(c: Canvas, row: str, f: int) -> None:
    if row == "sleep":
        c.ellipse(8, 12, 5.4, 3.0, "wood")
        c.ellipse(5, 12, 3.4, 2.4, "soil")            # tail curled over
        c.ellipse(4, 12, 1.4, 1.2, "ui_light_cream")
        c.ellipse(11.4, 10.8, 2.4, 2.0, "wood")
        c.set(11, 8, "wood")
        c.set(13, 8, "wood")
        c.hline(11, 12, 11, "ui_dark")
        return
    lift = [0, 1, 0, 1][f] if row == "move" else 0
    by = 12 - lift
    sway = [0, 1, 0, -1][f]
    c.ellipse(3, by - 2 + sway * 0.5, 2.6, 1.8, "wood")    # bushy tail
    c.set(1, by - 2, "ui_light_cream")
    c.ellipse(7.6, by - 1, 4.0, 2.4, "wood")
    c.ellipse(8, by, 2.6, 1.0, "ui_light_cream")
    c.ellipse(12, by - 4, 2.4, 2.2, "wood")                # head
    c.set(11, by - 7, "wood")
    c.set(13, by - 7, "wood")
    c.set(11, by - 6, "ui_dark")
    c.set(13, by - 6, "ui_dark")
    c.rect(13, by - 3, 2, 1, "ui_light_cream")             # snout
    c.set(15, by - 3, "ui_dark")
    c.set(12, by - 4, "ui_dark")
    for lx in (5, 7, 9, 11):
        c.set(lx, by + 2, "ui_dark")
    heart(c, row, f, 14, 2)


def owl(c: Canvas, row: str, f: int) -> None:
    flap = row == "move" and f in (0, 2)
    by = 12 + bob(row, f)
    c.ellipse(8, by - 4, 4.2, 4.8, "dark_wood")
    c.ellipse(8, by - 3, 2.8, 3.2, "sand")                 # chest
    for y in (by - 4, by - 2):
        c.set(7, y, "wood")
        c.set(9, y, "wood")
    c.set(5, by - 9, "dark_wood")                          # ear tufts
    c.set(11, by - 9, "dark_wood")
    if row == "sleep":
        c.hline(6, 7, by - 6, "ui_dark")
        c.hline(9, 10, by - 6, "ui_dark")
    else:
        for ex in (6, 10):
            c.ellipse(ex, by - 6, 1.4, 1.4, "ui_light_cream")
            c.set(ex, by - 6, "ui_dark")
    c.set(8, by - 5, "gold")                               # beak
    if flap:
        c.ellipse(3, by - 6, 1.6, 2.6, "dark_wood")
        c.ellipse(13, by - 6, 1.6, 2.6, "dark_wood")
    c.set(7, by + 1, "gold")
    c.set(9, by + 1, "gold")
    heart(c, row, f, 13, 2)


# --- legendaries (32x32) ---------------------------------------------------------

def moon_deer(c: Canvas, row: str, f: int) -> None:
    if row == "sleep":
        c.ellipse(16, 25, 10.0, 4.4, "ui_light_cream")
        c.ellipse(16, 24, 8.0, 3.0, "white")
        c.ellipse(24, 21, 3.4, 3.0, "ui_light_cream")
        c.hline(23, 25, 21, "ui_dark")
        for i in range(4):                                 # antlers at rest
            c.set(22 + i, 17 - i % 2, "light_water")
        return
    lift = [0, 1, 0, 1][f] if row == "move" else 0
    by = 24 - lift
    legs = [(9, 0), (12, 1), (19, 0), (22, 1)]
    for lx, ph in legs:
        stride = (1 if (f + ph) % 2 else -1) if row == "move" else 0
        c.rect(lx + stride, by + 1, 1, 5, "ui_cream")
        c.set(lx + stride, by + 5, "stone_dark")
    c.ellipse(15, by - 1, 9.0, 4.4, "ui_light_cream")      # body
    c.ellipse(15, by - 2, 7.0, 2.6, "white")
    for sx, sy in ((11, -2), (15, -3), (19, -1)):          # moon spots
        c.set(sx, by + sy, "light_water")
    for i in range(5):                                     # neck, leaning forward
        c.rect(21 + i // 2, by - 3 - i, 3, 1, "ui_light_cream")
    hy = by - 8 + (2 if row == "interact" and f in (1, 2) else 0)
    c.ellipse(25, hy, 2.8, 2.2, "ui_light_cream")          # head
    c.rect(27, hy, 2, 2, "ui_light_cream")                 # muzzle
    c.set(29, hy + 1, "ui_dark")
    c.set(25, hy - 1, "ui_dark")
    c.set(23, hy - 2, "ui_cream")                          # ear
    for i in range(6):                                     # glowing antlers
        c.set(23 - i // 2, hy - 3 - i, "light_water")
        c.set(26 + i // 3, hy - 3 - i, "light_water")
    c.set(21, hy - 7, "white")
    c.set(28, hy - 8, "white")
    c.set(6, by - 3, "white")                              # tail
    if f % 2 == 0:
        c.set(4 + f, 6, "white")                           # sparkles
        c.set(28 - f, 4, "light_water")


def sky_whale(c: Canvas, row: str, f: int) -> None:
    by = 17 + (0 if row == "sleep" else [0, -1, -1, 0][f])
    c.ellipse(15, by, 12.0, 6.4, "water")                  # body
    c.ellipse(15, by + 2.4, 10.0, 3.4, "light_water")      # belly
    for x in range(8, 24, 3):
        c.set(x, by + 3, "water")                          # grooves
    tail = [0, -1, 0, 1][f] if row != "sleep" else 0
    c.ellipse(2, by - 2 + tail, 2.4, 1.6, "water")         # tail flukes
    c.ellipse(2, by + 2 + tail, 2.4, 1.6, "water")
    c.ellipse(15, by + 5, 3.0, 1.2, "deep_water")          # fin
    if row == "sleep":
        c.hline(23, 25, by - 1, "ui_dark")
    else:
        c.set(24, by - 1, "ui_dark")
        c.set(24, by - 2, "white")
    c.set(26, by + 1, "flower_pink")
    if row != "sleep":                                     # a puff of cloud
        c.ellipse(18, by - 9 - f % 2, 2.0, 1.4, "white")
        c.ellipse(16, by - 10, 1.4, 1.2, "ui_light_cream")
    for sx in (6, 12, 20):
        c.set(sx, by - 4, "ui_light_cream")                # star freckles


def star_moth(c: Canvas, row: str, f: int) -> None:
    by = 16 + bob(row, f, 2)
    span = {"idle": [10, 9, 8, 9], "move": [10, 7, 4, 7], "sleep": [3, 3, 3, 3],
            "interact": [10, 10, 10, 10]}[row][f]
    for side in (-1, 1):
        cx = 16 + side * (2 + span * 0.5)
        c.ellipse(cx, by - 3, span * 0.55 + 1, 5.0, "ui_secondary")
        c.ellipse(cx, by - 3, span * 0.4 + 0.5, 3.6, "flower_violet")
        c.ellipse(cx, by + 3, span * 0.35 + 1, 2.6, "ui_secondary")
        if span > 5:
            c.set(round(cx), by - 4, "flower_yellow")      # star eyespots
            c.set(round(cx) + side, by - 3, "white")
    c.rect(15, by - 6, 2, 11, "ui_dark")                   # body
    c.set(15, by - 8, "flower_yellow")                     # feathery antennae
    c.set(17, by - 8, "flower_yellow")
    c.set(14, by - 9, "flower_yellow")
    c.set(18, by - 9, "flower_yellow")
    if row != "sleep" and f % 2 == 0:
        c.set(4, by + 8, "flower_yellow")                  # star dust trail
        c.set(27, by + 6, "white")


SPECIES = {
    "ladybug": (10, 10, ladybug),
    "sparrow": (10, 10, sparrow),
    "dragonfly": (10, 10, dragonfly),
    "duck": (16, 16, duck),
    "fish": (16, 16, fish),
    "snail": (16, 16, snail),
    "hedgehog": (16, 16, hedgehog),
    "vole": (16, 16, vole),
    "turtle": (16, 16, turtle),
    "crab": (16, 16, crab),
    "cat": (16, 16, cat),
    "chicken": (16, 16, chicken),
    "fox": (16, 16, fox),
    "owl": (16, 16, owl),
    "moon_deer": (32, 32, moon_deer),
    "sky_whale": (32, 32, sky_whale),
    "star_moth": (32, 32, star_moth),
}

RARE = {
    "ladybug": {"flower_red": "gold"},
    "sparrow": {"wood": "light_water", "dark_wood": "water", "sand": "ui_light_cream"},
    "dragonfly": {"water": "flower_red", "deep_water": "soil", "light_water": "flower_yellow"},
    "duck": {"white": "wood", "ui_light_cream": "sand", "ui_cream": "dark_wood"},
    "fish": {"flower_red": "light_water", "gold": "white", "flower_yellow": "water"},
    "snail": {"wood": "flower_violet", "dark_wood": "ui_secondary"},
    "hedgehog": {"soil_dark": "ui_light_cream", "soil": "cream"},
    "vole": {"wood": "stone", "dark_wood": "stone_dark", "sand": "ui_light_cream"},
    "turtle": {"forest": "gold", "grass": "flower_yellow", "deep_green": "wood"},
    "crab": {"flower_red": "water", "wood": "light_water"},
    "cat": {"stone": "wood", "stone_dark": "dark_wood", "ui_cream": "sand"},
    "chicken": {"white": "wood", "ui_light_cream": "dark_wood"},
    "fox": {"wood": "ui_light_cream", "soil": "stone"},
    "owl": {"dark_wood": "ui_light_cream", "sand": "white", "wood": "stone"},
    "moon_deer": {"light_water": "flower_yellow"},
    "sky_whale": {"water": "flower_violet", "light_water": "flower_pink", "deep_water": "ui_secondary"},
    "star_moth": {"ui_secondary": "deep_water", "flower_violet": "water"},
}


def main() -> None:
    for sid, (w, h, fn) in SPECIES.items():
        base = sheet(w, h, fn)
        print(base.save(f"assets/sprites/creatures/{sid}.png"))
        print(base.recolored(RARE[sid]).save(f"assets/sprites/creatures/{sid}_rare.png"))


if __name__ == "__main__":
    main()
