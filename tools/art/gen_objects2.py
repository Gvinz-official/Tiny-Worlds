"""Placeables, part 2 (HD, 32 texels per tile): objects for island levels 3-10.

Same conventions as gen_objects: a strip of frames per object (variants) at
the same size and frame grid as before, anchored at the bottom-centre of the
footprint. Drawn with hd_objects_kit / hd_objects_parts.
"""

from __future__ import annotations

import math

from gen_objects import finish
from hd_objects_kit import KEEP, Sprite, save_strip
from hd_objects_parts import (blade, cone_shade, flower_head, mask_poly, round_floor,
                              shade_under, shingles, stone_blocks, trunk, window)


def mushroom(s: Sprite, cx: float, cy: float, r: float, h: int, cap: str, spot: str | None) -> None:
    s.cyl_v(round(cx) - 2, round(cy), 4, h, "cloth")
    s.hline(round(cx) - 2, round(cx) + 1, round(cy) + h - 1, "cloth", 4)
    s.hline(round(cx) - 2, round(cx) + 1, round(cy) + 1, "cloth", 4)
    s.sphere(cx, cy, r, r * 0.72, cap, 0.1, tilt=0.4)
    s.hline(round(cx - r) + 1, round(cx + r) - 2, round(cy + r * 0.72) - 1, cap, 4)
    if spot:
        for dx, dy in ((-0.45, -0.25), (0.3, -0.35), (0.1, 0.15)):
            x, y = round(cx + dx * r), round(cy + dy * r)
            s.rect(x, y, 2, 2, spot, 1, KEEP)
            s.put(x + 1, y + 1, spot, 2, KEEP)


def mushrooms(variant: int) -> Sprite:
    s = Sprite(32, 32)
    cap, spot = ("red", "petal_white") if variant == 0 else ("plank", "cutwood")
    for cx, cy, r, h in [(10, 16, 6.5, 10), (22, 20, 5.2, 8), (16, 25, 3.6, 5)]:
        mushroom(s, cx, cy, r, h, cap, spot)
    return finish(s)


def garden_bed(variant: int) -> Sprite:
    s = Sprite(32, 32)
    s.rect(2, 12, 28, 18, "darkwood", 2)                # wooden frame
    s.hline(2, 29, 12, "darkwood", 0)
    s.hline(2, 29, 13, "darkwood", 1)
    s.rect(2, 26, 28, 4, "darkwood", 3)
    s.hline(2, 29, 26, "darkwood", 2)
    s.hline(2, 29, 29, "darkwood", 4)
    s.vline(2, 12, 29, "darkwood", 1)
    s.vline(29, 12, 29, "darkwood", 3)
    s.rect(4, 14, 24, 12, "soil", 2)                    # soil with furrows
    s.hline(4, 27, 14, "soil", 4)
    for y in (18, 23):
        s.hline(4, 27, y, "soil", 3)
        s.hline(4, 27, y - 1, "soil", 1)
    for x in (5, 27):
        s.nail(x, 28)
    for x in (8, 16, 24):
        if variant == 0:                                # cabbages
            s.sphere(x, 18, 3.8, 3.2, "leaf", 0.05)
            s.rect(x - 1, 17, 2, 2, "leaf", 4)
            s.put(x - 2, 16, "leaf", 0)
        elif variant == 1:                              # carrots peeking out
            for dx in (-1, 1):
                blade(s, x + dx - 0.5, 15, 6, dx * 1.0, 2, "stem", 2, 0)
            s.rect(x - 2, 16, 4, 4, "red", 2)
            s.hline(x - 2, x + 1, 16, "red", 1)
            s.put(x + 1, 19, "red", 3)
            s.put(x - 2, 16, "plank", 1)
        else:                                           # pumpkins
            blade(s, x, 14, 4, 0.5, 2, "stem", 3, 1)
            s.sphere(x, 19, 4.2, 3.4, "autumn", 0.05)
            s.vline(x - 1, 17, 21, "autumn", 3)
            s.vline(x + 2, 17, 21, "autumn", 3)
    return finish(s, clean=False)


def feeder(variant: int) -> Sprite:
    s = Sprite(32, 64)
    roof_ramp = "roof_red" if variant == 0 else "roof_blue"
    s.cyl_v(14, 28, 5, 34, "darkwood")                  # post
    s.bark_lines(14, 32, 5, 28, 9, "darkwood")
    s.hline(13, 19, 61, "darkwood", 4)
    s.rect(4, 24, 24, 6, "plank", 2)                    # tray with seeds
    s.hline(4, 27, 24, "plank", 1)
    s.hline(4, 27, 29, "plank", 4)
    s.rect(6, 21, 20, 3, "gold", 2)
    for x in (7, 11, 15, 19, 23):
        s.put(x, 21, "gold", 0, KEEP)
        s.put(x + 1, 22, "cutwood", 3, KEEP)
    for x in (6, 24):                                   # corner posts
        s.rect(x, 18, 2, 6, "darkwood", 2)
        s.vline(x, 18, 23, "darkwood", 1)
    roof = mask_poly(32, 64, [(12, 7), (20, 7), (30, 19), (2, 19)])
    shingles(s, roof, roof_ramp, 7, row_h=4, sw=5, seed=variant)
    s.hline(12, 19, 7, roof_ramp, 0)
    s.hline(2, 29, 19, roof_ramp, 4)
    return finish(s, clean=False)


def tulips(variant: int) -> Sprite:
    s = Sprite(32, 32)
    ramp = ["red", "yellow", "violet"][variant]
    for x, h in ((6, 14), (12, 18), (19, 16), (25, 12)):
        s.rect(x, 31 - h, 2, h, "stem", 2)
        s.vline(x, 31 - h, 31, "stem", 1)
        blade(s, x + 2, 31, 8, 1.2, 2, "stem", 3, 1)
        top = 31 - h
        s.rect(x - 2, top - 5, 6, 6, ramp, 2)           # cup
        s.vline(x - 2, top - 5, top, ramp, 1)
        s.vline(x + 3, top - 5, top, ramp, 3)
        s.hline(x - 1, x + 2, top, ramp, 3)
        for px in (x - 2, x, x + 3):                    # petal tips
            s.rect(px, top - 7, 1 if px != x else 2, 2, ramp, 1 if px < x + 2 else 2)
        s.put(x, top - 4, ramp, 0, KEEP)
        s.put(x, top - 3, ramp, 0, KEEP)
    return finish(s, clean=False)


BIRCH_LAYOUTS = [[(24, 30, 9), (14, 38, 8), (34, 38, 8), (24, 18, 9), (24, 42, 10)],
                 [(24, 31, 10), (12, 40, 8), (36, 41, 8), (24, 17, 9), (24, 44, 10)]]


def birch(variant: int) -> Sprite:
    s = Sprite(48, 88)
    s.cyl_v(21, 44, 6, 43, "birch_bark")                 # white trunk with dark marks
    s.hline(20, 27, 86, "birch_bark", 4)
    for y, x, w in ((52, 21, 3), (58, 24, 3), (64, 21, 2), (70, 23, 4), (77, 21, 3), (82, 24, 2)):
        s.hline(x, x + w - 1, y, "iron", 4)
        s.put(x, y + 1, "iron", 3)
    s.line(24, 50, 16, 42, "birch_bark", 2)
    if variant == 0:
        s.canopy(BIRCH_LAYOUTS[0], "birch_leaf", seed=40, micro=2.2)
    else:
        s.canopy(BIRCH_LAYOUTS[1], "autumn", seed=41, micro=2.2)
    shade_under(s, 18, 30, 52, 57, "birch_bark")
    return finish(s)


def old_oak(variant: int) -> Sprite:
    s = Sprite(96, 128)
    trunk(s, 50, 74, 127, 18, 99, flare=6, knots=((44, 112),))
    for d in (-1, 1):                                    # big roots
        s.poly([(50 + d * 8, 112), (50 + d * 19, 127), (50 + d * 6, 127)], "bark", 3 if d > 0 else 2)
        s.line(50 + d * 9, 115, 50 + d * 16, 126, "bark", 4 if d > 0 else 1)
    s.hline(30, 70, 127, "bark", 4)
    s.ellipse(51, 96, 4, 5.5, "bark", 4)                 # hollow (owls love it)
    s.ellipse(51, 97, 2.6, 4, "bark", 5)
    s.hline(48, 54, 90, "bark", 1)
    clumps = [(26, 34, 15), (70, 34, 15), (48, 20, 16), (14, 58, 14), (82, 58, 14),
              (48, 46, 20), (30, 68, 15), (66, 68, 15), (48, 72, 13)]
    s.canopy(clumps, "leaf", seed=99 + variant, micro=2.8)
    shade_under(s, 36, 66, 80, 88, "bark")
    if variant == 1:                                     # moss and a swing of ivy
        for x, y0, ln in ((43, 84, 22), (57, 86, 16)):
            for k in range(ln):
                xx = x + round(math.sin(k / 3) * 1.2)
                s.put(xx, y0 + k, "stem", 3)
                if k % 4 == 0:
                    s.rect(xx - 2, y0 + k, 2, 2, "leaf", 1, KEEP)
                    s.put(xx - 1, y0 + k + 1, "leaf", 3, KEEP)
                elif k % 4 == 2:
                    s.rect(xx + 1, y0 + k, 2, 2, "leaf", 2, KEEP)
                    s.put(xx + 2, y0 + k + 1, "leaf", 3, KEEP)
        for x in range(38, 64, 5):                       # moss on the root flare
            s.rect(x, 118 + (x % 3), 3, 2, "leaf", 2)
            s.hline(x, x + 1, 118 + (x % 3), "leaf", 1)
    return finish(s)


def coop(variant: int) -> Sprite:
    s = Sprite(64, 80)
    roof_ramp = "roof_red" if variant == 0 else "roof_blue"
    s.planks_v(8, 40, 48, 34, "plank", board=6, seed=12)  # walls of planks
    s.rect(8, 40, 48, 3, "plank", 4)
    s.vline(55, 40, 73, "plank", 4)
    found = mask_poly(64, 80, [(7, 72), (57, 72), (57, 77), (7, 77)])
    stone_blocks(s, found, "stone", y0=72, row_h=3, bw=7, seed=3)
    s.rect(26, 52, 12, 20, "darkwood", 4)                # little arched door + ramp
    s.ellipse(32, 52, 6, 4, "darkwood", 4)
    s.rect(28, 54, 8, 18, "darkwood", 5)
    s.vline(26, 50, 71, "darkwood", 2)
    s.poly([(24, 72), (40, 72), (42, 79), (22, 79)], "plank", 1)
    for y in (74, 77):
        s.hline(23, 41, y, "plank", 3)
    window(s, 12, 48, 9, 9, frame="darkwood", cross=False, sill=False)
    s.rect(14, 50, 5, 5, "gold", 2)
    s.hline(14, 18, 50, "gold", 0)
    s.rect(46, 66, 3, 4, "petal_white", 1, KEEP)          # an egg by the wall
    s.put(48, 69, "petal_white", 3, KEEP)
    roof = mask_poly(64, 80, [(26, 10), (38, 10), (63, 41), (1, 41)])
    shingles(s, roof, roof_ramp, 10, row_h=5, sw=7, seed=6 + variant)
    s.rect(26, 9, 12, 2, roof_ramp, 0)
    s.rect(1, 40, 62, 2, "darkwood", 2)
    s.hline(1, 62, 42, "darkwood", 4)
    return finish(s, clean=False)


def gazebo(variant: int) -> Sprite:
    s = Sprite(64, 88)
    roof_ramp = "roof_green" if variant == 0 else "roof_violet"
    round_floor(s, 32, 74, 28, 7, "stone", rim=5)       # round floor
    round_floor(s, 32, 73, 24, 5, "plaster", rim=0)
    for x in (8, 24, 40, 54):                           # columns
        s.cyl_v(x, 36, 5, 39, "plaster")
        s.rect(x - 1, 36, 7, 2, "plaster", 1)
        s.rect(x - 1, 72, 7, 2, "plaster", 3)
    s.rect(7, 60, 52, 2, "plank", 1)                    # railing
    s.hline(7, 58, 62, "plank", 4)
    for x in range(11, 58, 4):
        if s.is_ramp(x, 64, "plaster"):
            continue
        s.vline(x, 63, 71, "plank", 3)
    for y in range(6, 38):                              # dome roof with shingle rows
        t = (y - 6) / 31
        half = 4 + 27 * math.sqrt(t)
        for x in range(round(32 - half), round(32 + half)):
            dx = (x + 0.5 - 32) / half
            tone = cone_shade(dx, 0.5 - t * 0.5)
            ly = (y - 6) % 5
            if ly == 4:
                tone = min(4, tone + 1)
            elif ly == 0:
                tone = max(0, tone - 1)
            if (x + (y // 5) * 3) % 7 == 0 and ly < 4:
                tone = min(4, tone + 1)
            s.put(x, y, roof_ramp, tone)
    s.rect(2, 36, 60, 2, roof_ramp, 3)
    s.hline(2, 61, 38, roof_ramp, 4)
    s.rect(30, 0, 4, 6, "gold", 2)                      # finial
    s.vline(30, 0, 5, "gold", 0)
    s.vline(33, 0, 5, "gold", 3)
    for x in range(8, 58, 8):                           # hanging flowers
        flower_head(s, x, 40, "blossom")
    return finish(s, clean=False)


def stone_lantern(variant: int) -> Sprite:
    s = Sprite(32, 64)
    s.box(7, 54, 18, 8, 2, "stone", side=4)             # base
    s.hline(7, 24, 61, "stone", 4)
    s.cyl_v(12, 34, 8, 20, "stone")
    s.hline(12, 19, 53, "stone", 4)
    s.box(6, 26, 20, 9, 2, "stone", side=4)             # light box
    s.rect(10, 28, 12, 5, "lamp", 1)
    s.rect(10, 28, 4, 2, "lamp", 0, KEEP)
    s.vline(16, 28, 32, "stone", 3)
    roof = mask_poly(32, 64, [(13, 13), (19, 13), (31, 25), (1, 25)])   # pagoda roof
    for x, y in roof:
        dx = (x - 16) / 15
        s.put(x, y, "stone", cone_shade(dx, 0.6) if y < 24 else 4)
    s.hline(1, 30, 24, "stone", 3)
    s.rect(14, 9, 4, 4, "stone", 2)
    s.hline(14, 17, 9, "stone", 0)
    s.put(17, 11, "stone", 3)
    s.put(4, 23, "leaf", 2)
    s.hline(5, 7, 23, "leaf", 1)
    return finish(s, clean=False)


def windmill(variant: int) -> Sprite:
    s = Sprite(64, 128)
    for y in range(52, 124):                            # tapering plastered tower
        half = 16 + (y - 52) * 0.12
        for x in range(round(32 - half), round(32 + half)):
            dx = (x + 0.5 - 32) / half
            tone = cone_shade(dx, 0.1)
            if (y // 8) % 2 == 0 and tone > 0:
                tone -= 0 if dx < 0.4 else 0
            ramp = "plaster" if (y // 8) % 2 else "plaster_warm"
            if y % 8 == 7:
                tone = min(4, tone + 1)
            s.put(x, y, ramp, tone)
    found = mask_poly(64, 128, [(13, 122), (51, 122), (51, 127), (13, 127)])
    stone_blocks(s, found, "stone", y0=122, row_h=3, bw=6, seed=1)
    s.rect(25, 100, 14, 22, "darkwood", 4)
    s.ellipse(32, 100, 7, 5, "darkwood", 4)
    s.planks_v(27, 100, 10, 22, "plank", board=5, seed=3)
    s.ellipse(32, 100, 5, 3, "plank", 2)
    window(s, 27, 68, 10, 10, frame="darkwood", cross=True, sill=False)
    roof = mask_poly(64, 128, [(26, 30), (38, 30), (52, 54), (12, 54)])   # cap
    shingles(s, roof, "roof_brown", 30, row_h=4, sw=5, seed=7)
    s.hline(12, 51, 54, "roof_brown", 4)
    hub = (32, 44)
    angle = 0.35 if variant == 0 else 1.1
    sails = Sprite(64, 128)
    for k in range(4):                                  # four sails: spar + framed cloth
        a = angle + k * math.pi / 2
        ca, sa = math.cos(a), math.sin(a)
        px, py = -sa, ca                                # cloth hangs on one side
        lit = (px * -0.6 + py * -0.8) > 0               # faces the top-left light
        for t10 in range(40, 320):                      # cloth first, spar on top
            t = t10 / 10
            if t < 8.0 or t > 31.0:
                continue
            x, y = hub[0] + ca * t, hub[1] + sa * t
            for w10 in range(15, 80):
                w = w10 / 10
                sx, sy = round(x + px * w), round(y + py * w)
                edge = w10 >= 74 or t < 8.6 or t > 30.4
                bar = abs((t - 8.0) % 7.5) < 0.6       # few, light cross battens
                if edge:
                    sails.put(sx, sy, "darkwood", 3)
                elif bar:
                    sails.put(sx, sy, "cloth", 3)
                else:
                    # gentle billow: brighter in the middle of each panel
                    belly = math.sin(((t - 8.0) % 7.5) / 7.5 * math.pi) * math.sin(w / 8.0 * math.pi)
                    tone = 1 if belly > 0.55 else 2
                    if not lit:
                        tone += 1
                    sails.put(sx, sy, "cloth", tone)
        for t10 in range(30, 330):                      # the wooden spar
            t = t10 / 10
            x, y = hub[0] + ca * t, hub[1] + sa * t
            for w10 in (-6, 6):
                w = w10 / 10
                sails.put(round(x + px * w), round(y + py * w), "darkwood", 2 if w10 < 0 else 4)
    s.blit(sails, cast=True)
    s.sphere(32, 44, 4, 4, "gold", 0.05)
    return finish(s, clean=False)


def star_beacon(variant: int) -> Sprite:
    s = Sprite(32, 96)
    for y in range(36, 92):                             # slim tower with stripes
        half = 6 + (y - 36) * 0.08
        ramp = "red" if (y // 12) % 2 == 1 else "plaster"
        for x in range(round(16 - half), round(16 + half)):
            dx = (x + 0.5 - 16) / half
            s.put(x, y, ramp, cone_shade(dx, 0.1))
    found = mask_poly(32, 96, [(6, 90), (26, 90), (26, 95), (6, 95)])
    stone_blocks(s, found, "stone", y0=90, row_h=3, bw=5, seed=2)
    s.rect(13, 80, 6, 10, "darkwood", 4)
    s.rect(14, 81, 4, 9, "darkwood", 5)
    window(s, 13, 52, 6, 7, frame="iron", cross=False, sill=False, warm=True)
    s.rect(6, 34, 20, 3, "iron", 2)                     # gallery
    s.hline(6, 25, 34, "iron", 1)
    s.hline(6, 25, 36, "iron", 4)
    s.rect(9, 22, 14, 12, "iron", 3)                    # lamp room
    s.rect(11, 24, 10, 9, "lamp", 1)
    s.rect(11, 24, 4, 4, "lamp", 0, KEEP)
    s.vline(16, 24, 32, "iron", 3)
    roof = mask_poly(32, 96, [(14, 10), (18, 10), (27, 22), (5, 22)])
    for x, y in roof:
        s.put(x, y, "roof_blue", cone_shade((x - 16) / 11, 0.6) if y < 21 else 4)
    s.rect(14, 4, 4, 6, "gold", 2)
    s.vline(14, 4, 9, "gold", 0)
    s.rect(15, 1, 2, 3, "yellow", 1, KEEP)
    return finish(s, clean=False)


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
        save_strip(oid, [fn(i) for i in range(count)])


if __name__ == "__main__":
    main()
