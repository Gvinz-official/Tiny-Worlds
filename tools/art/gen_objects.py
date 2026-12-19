"""Placeable objects (HD, 32 texels per tile): nature, decor and buildings.

Each object is a horizontal strip of frames (rotations or visual variants),
saved to assets/sprites/objects/<id>.png at the same size and frame grid as
before. Sprites are anchored by the game at the bottom-centre of their
footprint, so every object stands on the bottom rows of its frame.

Drawing goes through hd_objects_kit (tone-space sprites, top-left light,
selective outlines) and hd_objects_parts (trunks, roofs, windows...).
The 18x18 catalog icons in assets/sprites/icons/ are left as they are.
"""

from __future__ import annotations

import math
import random

from hd_objects_kit import KEEP, NO_OUTLINE, Sprite, lit, save_strip, tone_for
from hd_objects_parts import (apple, berry_cluster, blade, cone_shade, crack, flower_head,
                              ground_petals, mask_poly, moss, round_floor, shade_under,
                              shingles, stone_blocks, trunk, window)


def finish(s: Sprite, clean: bool = True) -> Sprite:
    if clean:
        s.cleanup()
    s.outline()
    return s


# --- nature -----------------------------------------------------------------

OAK_LAYOUTS = [
    [(22, 32, 11), (41, 30, 12), (31, 21, 11), (13, 47, 11), (51, 46, 11), (31, 40, 14),
     (20, 60, 11), (44, 59, 12), (31, 63, 11)],
    [(21, 31, 11), (42, 31, 11), (31, 20, 12), (12, 48, 10), (52, 47, 10), (30, 41, 14),
     (19, 61, 11), (44, 60, 11), (32, 64, 10)],
]


def oak(variant: int) -> Sprite:
    s = Sprite(64, 96)
    trunk(s, 32, 64, 95, 10, 3 + variant, knots=((35, 84),))
    s.canopy(OAK_LAYOUTS[variant], "leaf", seed=10 + variant)
    shade_under(s, 24, 40, 68, 74, "bark")
    if variant == 1:                            # apples ready to pick
        for x, y in [(13, 46), (25, 38), (43, 34), (49, 52), (34, 58), (20, 62), (37, 23), (28, 50)]:
            apple(s, x, y)
    return finish(s)


def pine_tier(s: Sprite, cx: int, base: int, half: float, height: int, seed: int,
              snow: bool) -> None:
    """One drooping tier of a pine: lit left, needle strokes, scalloped hem."""
    rng = random.Random(seed)
    top = base - height
    hem = [rng.choice((0, 1)) for _ in range(64)]
    tier = Sprite(s.w, s.h)
    for y in range(top, base + 3):
        t = (y - top) / height
        w = max(0.8, half * min(1.0, t))
        for x in range(round(cx - w), round(cx + w)):
            dx = (x + 0.5 - cx) / (half + 0.5)
            if y > base:                     # scalloped drooping tips
                ph = (x - cx) % 7
                if not (ph in (2, 3, 4) and y <= base + 1 + hem[(x - cx) // 7 + 20]) or abs(dx) > 0.95:
                    continue
            tone = cone_shade(dx * 0.9, 0.5 - t * 0.6)
            k = (y * 2 + abs(x - cx)) % 7      # needle strokes running down-out
            if k == 0:
                tone = max(0, tone - 1) if x < cx else min(4, tone + 1)
            if y >= base:
                tone = min(4, tone + 1)
            tier.put(x, y, "pine", tone)
    if snow:
        for y in range(top + 2, base + 1):
            t = (y - top) / height
            w = half * min(1.0, t)
            for x in range(round(cx - w), round(cx + w * 0.3)):
                if tier.opaque(x, y) and not tier.opaque(x, y - 1) and tier.opaque(x, y + 1):
                    tier.put(x, y, "petal_white", 1)
                    tier.put(x, y + 1, "petal_white", 2 if x < cx - 2 else 3)
        for y in range(base - 3, base):
            for x in range(round(cx - half * 0.85), round(cx - 1)):
                if (x - cx) % 7 in (3, 4) and tier.opaque(x, y):
                    tier.put(x, y, "petal_white", 1 if y < base - 1 else 2)
    s.blit(tier, cast=True)


def pine(variant: int) -> Sprite:
    s = Sprite(48, 88)
    trunk(s, 24, 70, 87, 6, 7, flare=2)
    for i, (base, half) in enumerate([(74, 22), (58, 18), (43, 14), (29, 9)]):
        pine_tier(s, 24, base, half, 24 if i < 3 else 22, 20 + i + variant * 7, snow=variant == 1)
    s.put(23, 4, "pine", 1)
    s.put(24, 4, "pine", 2)
    return finish(s)


def bush(variant: int, berries: bool = False) -> Sprite:
    s = Sprite(32, 32)
    clumps = [(10, 19, 8), (22, 19, 8), (16, 15, 8), (9, 24, 6), (23, 24, 6), (16, 22, 9)]
    s.canopy(clumps, "leaf", seed=30 + variant, micro=2.2)
    for x in range(4, 28):                     # contact shade where it meets the ground
        if s.opaque(x, 30) and not s.opaque(x, 31):
            s.shift(x, 30, 1, hi=4)
    if berries:
        ramp = ["red", "violet"][variant % 2]
        for x, y in [(7, 17), (19, 12), (14, 22), (23, 20), (6, 24), (17, 27), (25, 26)]:
            berry_cluster(s, x, y, ramp)
    elif variant == 1:
        for x, y in [(9, 16), (20, 13), (15, 22), (24, 21), (7, 25)]:
            flower_head(s, x, y, "blossom", big=True)
    elif variant == 2:
        for x, y in [(11, 19), (21, 17), (16, 12), (8, 25), (22, 25)]:
            flower_head(s, x, y, "yellow", "plank", big=True)
    return finish(s)


FLOWER_COLORS = [("blossom", "yellow"), ("yellow", "plank"), ("violet", "yellow"),
                 ("red", "yellow"), ("petal_white", "yellow")]


def flowers(variant: int) -> Sprite:
    petal, centre = FLOWER_COLORS[variant]
    s = Sprite(32, 32)
    spots = [(8, 14), (22, 10), (16, 22), (26, 24), (6, 26)]
    for i, (x, y) in enumerate(spots):          # stems and leaves first
        s.vline(x, y + 2, y + 5, "stem", 3, NO_OUTLINE)
        s.vline(x - 1, y + 3, y + 5, "stem", 2, NO_OUTLINE)
        lx = 1 if i % 2 else -3
        s.rect(x + lx, y + 4, 3, 2, "stem", 1, NO_OUTLINE)
        s.put(x + lx + (2 if lx > 0 else 0), y + 5, "stem", 3, NO_OUTLINE)
    for x, y in spots:
        flower_head(s, x, y, petal, centre, big=True)
    s.outline()
    return s


def tall_grass(variant: int) -> Sprite:
    rng = random.Random(50 + variant)
    s = Sprite(32, 32)
    n = 10 + variant * 2
    for i in range(n):                          # back blades darker, front lighter
        x = 3 + (i * 26 / n) + rng.uniform(-1, 1)
        h = rng.randint(11, 21)
        back = i % 2 == 0
        blade(s, x, 31 - (0 if back else 0), h, rng.uniform(-1.2, 1.2), 3, "stem",
              4 if back else 3, 2 if back else 0)
    for i in range(n // 2):
        x = 5 + i * 5 + rng.uniform(-1, 1)
        blade(s, x, 31, rng.randint(7, 12), rng.uniform(-1, 1), 3, "stem", 3, 1)
    if variant == 2:                            # seed heads
        for x, y in [(8, 12), (17, 10), (24, 14), (12, 17)]:
            s.rect(x, y, 2, 4, "gold", 1, KEEP)
            s.put(x + 1, y + 3, "gold", 3, KEEP)
            s.put(x, y, "gold", 0, KEEP)
    s.cleanup(1)
    s.outline()
    return s


def stone_mass(s: Sprite, shapes: list[tuple[float, float, float, float]], seed: int,
               facets: float = 4.0, ramp: str = "stone") -> None:
    """Rounded rock lumps with chunky facets (Voronoi planes)."""
    rng = random.Random(seed)
    cells = []
    for cx, cy, rx, ry in shapes:
        for _ in range(int(rx * ry / (facets * facets)) + 3):
            cells.append((cx + rng.uniform(-rx, rx), cy + rng.uniform(-ry, ry),
                          rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.25)))
    for cx, cy, rx, ry in shapes:
        for x, y, dx, dy in s.ellipse_px(cx, cy, rx, ry):
            fx, fy, px, py = min(cells, key=lambda c: (c[0] - x) ** 2 + (c[1] - y) ** 2)
            nx, ny, nz = dx + px * 0.6, dy * 1.1 + py * 0.6 - 0.25, math.sqrt(max(0.05, 1 - dx * dx - dy * dy))
            t = tone_for(lit(nx, ny, nz), -0.12)
            if dy > 0.7:
                t = max(t, 3)
            s.put(x, y, ramp, t)


def rock(variant: int) -> Sprite:
    s = Sprite(32, 32)
    shapes = [[(16, 22, 11, 8)], [(12, 24, 8, 6.5), (22, 22, 7.5, 7)], [(16, 21, 12, 9.5)]]
    stone_mass(s, shapes[variant], seed=5 + variant)
    if variant == 0:
        crack(s, 18, 18, [(2, 3), (1, 3)])
    if variant == 1:
        crack(s, 10, 22, [(2, 2), (-1, 3)])
    if variant == 2:                            # mossy top
        moss(s, 14, 15, 7, 3, "stone", 3)
        crack(s, 20, 22, [(-2, 3), (1, 3)])
    return finish(s)


# --- decor ------------------------------------------------------------------

# Fence pieces connect to their neighbours: frame index = mask of
# N=1, E=2, S=4, W=8 (which neighbouring tiles hold fence too).
FENCE_N, FENCE_E, FENCE_S, FENCE_W = 1, 2, 4, 8


def fence(mask: int) -> Sprite:
    s = Sprite(32, 40)
    # Rails running north / south: seen from above as a plank band behind.
    if mask & FENCE_N:
        s.planks_v(14, 0, 4, 16, board=4, seed=mask, grain=False)
        s.vline(14, 0, 15, "plank", 1)
        s.vline(17, 0, 15, "plank", 3)
    if mask & FENCE_S:
        s.rect(14, 36, 4, 4, "plank", 2)
        s.vline(14, 36, 39, "plank", 1)
        s.vline(17, 36, 39, "plank", 3)
    # Rails running east / west at two heights.
    for y in (17, 27):
        x0 = 0 if mask & FENCE_W else 14
        x1 = 32 if mask & FENCE_E else 18
        if x1 - x0 > 4:
            s.rect(x0, y, x1 - x0, 1, "plank", 1)
            s.rect(x0, y + 1, x1 - x0, 2, "plank", 2)
            s.rect(x0, y + 3, x1 - x0, 1, "plank", 4)
            for gx in range(x0 + 2, x1 - 4, 9):
                s.hline(gx, gx + 3, y + 2, "plank", 3)
    # The post: square, lit left face, a cap and nails at the rails.
    s.rect(11, 14, 10, 24, "plank", 2)
    s.rect(11, 14, 2, 24, "plank", 1)
    s.rect(19, 14, 2, 24, "plank", 3)
    s.vline(15, 20, 25, "plank", 3)
    s.vline(16, 29, 34, "plank", 3)
    s.rect(11, 11, 10, 3, "plank", 0)
    s.hline(11, 20, 13, "plank", 1)
    s.put(19, 11, "plank", 1)
    s.put(20, 11, "plank", 2)
    s.put(20, 12, "plank", 2)
    s.hline(11, 20, 14, "plank", 4)
    s.hline(11, 20, 37, "plank", 4)
    if mask & (FENCE_E | FENCE_W):
        for y in (19, 29):
            s.nail(13, y)
            s.nail(18, y)
    return finish(s, clean=False)


def bench(rotation: int) -> Sprite:
    s = Sprite(64, 64)
    if rotation == 0:                           # 2x1, faces the camera
        for x in (8, 52):                       # back posts
            s.rect(x, 24, 4, 16, "darkwood", 2)
            s.vline(x, 24, 39, "darkwood", 1)
        s.planks_h(6, 26, 52, 12, "plank", board=6, seed=1)   # backrest
        for x in (9, 54):
            s.nail(x, 29)
            s.nail(x, 35)
        s.rect(4, 40, 56, 3, "plank", 0)                     # seat top
        s.planks_h(4, 43, 56, 8, "plank", board=4, seed=2, bias=0)
        s.hline(4, 59, 50, "plank", 4)
        for x in (8, 50):                                     # legs
            s.rect(x, 51, 6, 11, "darkwood", 2)
            s.vline(x, 51, 61, "darkwood", 1)
            s.vline(x + 5, 51, 61, "darkwood", 3)
            s.hline(x, x + 5, 51, "darkwood", 4)
            s.hline(x, x + 5, 61, "darkwood", 4)
    else:                                       # 1x2, side on
        s.rect(37, 4, 6, 56, "darkwood", 2)     # backrest
        s.vline(37, 4, 59, "darkwood", 1)
        s.vline(42, 4, 59, "darkwood", 3)
        s.hline(37, 42, 4, "darkwood", 0)
        s.planks_h(20, 8, 17, 50, "plank", board=6, seed=3)
        s.vline(20, 8, 57, "plank", 1)
        s.vline(36, 8, 57, "plank", 3)
        for y in range(10, 56, 6):
            s.nail(22, y + 2)
        for y in (10, 50):                      # legs peeking out
            s.rect(22, y + 8, 4, 4, "darkwood", 3)
        s.hline(20, 36, 58, "plank", 4)
    return finish(s, clean=False)


def lantern(variant: int) -> Sprite:
    s = Sprite(32, 64)
    round_floor(s, 16, 58, 6, 2.5, "stone", rim=3)     # stone foot
    s.cyl_v(14, 22, 5, 36, "iron")
    s.rect(13, 54, 7, 3, "iron", 3)
    s.hline(13, 19, 54, "iron", 1)
    s.rect(12, 21, 9, 2, "iron", 2)
    s.rect(8, 8, 16, 14, "iron", 3)                    # lamp housing
    s.rect(10, 10, 12, 10, "lamp", 2)
    s.rect(10, 10, 12, 4, "lamp", 1)
    s.rect(11, 11, 3, 3, "lamp", 0, KEEP)
    s.vline(16, 10, 19, "iron", 3)
    s.hline(10, 21, 15, "iron", 3)
    s.vline(8, 8, 21, "iron", 1)
    s.poly([(5, 8), (27, 8), (22, 3), (10, 3)], "iron", 2)   # cap
    s.hline(10, 21, 3, "iron", 1)
    s.hline(5, 26, 7, "iron", 4)
    s.hline(7, 16, 5, "iron", 1)
    s.rect(15, 0, 3, 3, "iron", 2)
    s.put(15, 0, "iron", 1)
    return finish(s, clean=False)


def signpost(variant: int) -> Sprite:
    s = Sprite(32, 48)
    s.cyl_v(14, 22, 5, 25, "darkwood")
    s.bark_lines(14, 26, 5, 20, 4, "darkwood")
    s.hline(13, 19, 46, "darkwood", 4)
    s.poly([(3, 8), (25, 8), (30, 15), (25, 22), (3, 22)], "plank", 2)    # arrow board
    s.planks_h(3, 8, 28, 15, "plank", board=5, seed=6, grain=False)
    s.poly([(26, 8), (32, 15), (26, 23), (31, 23), (31, 8)], "plank", 2)
    for y in range(8, 23):
        for x in range(25, 32):
            if abs(y - 15) > (31 - x) + 0.5:
                s.erase(x, y)
    s.hline(7, 18, 12, "darkwood", 3)                   # carved "writing"
    s.hline(7, 22, 17, "darkwood", 3)
    s.hline(7, 18, 13, "plank", 0)
    s.hline(7, 22, 18, "plank", 0)
    s.nail(16, 10)
    s.nail(16, 20)
    return finish(s, clean=False)


def notice_board(variant: int) -> Sprite:
    """2x1 tiles: two posts, a little roof and pinned notes."""
    s = Sprite(64, 64)
    for x in (8, 52):                                     # posts
        s.cyl_v(x, 16, 5, 46, "darkwood")
        s.hline(x, x + 4, 61, "darkwood", 4)
    s.rect(4, 22, 56, 30, "darkwood", 3)                  # board frame
    s.hline(4, 59, 22, "darkwood", 1)
    s.vline(4, 22, 51, "darkwood", 2)
    s.planks_h(6, 24, 52, 26, "plank", board=6, seed=8)
    s.hline(4, 59, 51, "darkwood", 4)
    notes = [(10, 28, 13, 16, "plaster"), (26, 30, 12, 14, "yellow"), (42, 28, 13, 18, "plaster")]
    for x, y, w, h, ramp in notes:
        s.rect(x, y, w, h, ramp, 1)
        s.vline(x + w - 1, y, y + h - 1, ramp, 2)
        s.hline(x, x + w - 1, y + h - 1, ramp, 3)
        s.put(x + w - 1, y + h - 1, ramp, 3)
        s.put(x + w - 2, y + h - 2, ramp, 3)
        for ly in range(y + 4, y + h - 3, 3):
            s.hline(x + 2, x + w - 3 - (ly % 2) * 3, ly, "iron", 2)
        s.rect(x + w // 2 - 1, y - 1, 2, 2, "red", 2, KEEP)     # pin
        s.put(x + w // 2 - 1, y - 1, "red", 0, KEEP)
    roof = mask_poly(64, 64, [(10, 7), (54, 7), (63, 19), (1, 19)])
    shingles(s, roof, "roof_green", 7, row_h=4, sw=6, seed=9)
    s.hline(1, 62, 19, "darkwood", 2)
    s.hline(1, 62, 20, "darkwood", 4)
    s.hline(10, 53, 6, "roof_green", 1)
    return finish(s, clean=False)


def barrel(variant: int) -> Sprite:
    s = Sprite(32, 40)
    for y in range(10, 38):                             # staves with a bulge
        t = (y - 10) / 27
        bulge = 1.4 * math.sin(t * math.pi)
        x0, x1 = round(4.5 - bulge), round(27.5 + bulge)
        for x in range(x0, x1):
            dx = ((x + 0.5 - x0) / (x1 - x0)) * 2 - 1
            tone = tone_for(lit(dx, -0.1, math.sqrt(max(0, 1 - dx * dx))))
            if (x - 4) % 5 == 4:
                tone = min(4, tone + 1)
            s.put(x, y, "plank", tone)
    for y in (15, 31):                                  # iron hoops
        for x in range(2, 30):
            if s.opaque(x, y):
                dx = (x - 16) / 14
                s.put(x, y, "iron", 2 if dx < -0.3 else (3 if dx < 0.5 else 4))
                s.put(x, y + 1, "iron", 3 if dx < 0.5 else 4)
                if s.opaque(x, y - 1):
                    s.put(x, y - 1, "iron", 1 if dx < 0 else 2)
    s.hline(4, 27, 37, "plank", 4)
    s.ellipse(16, 10, 12, 4.6, "plank", 1)              # rim
    s.ellipse(16, 10.5, 10, 3.4, "darkwood", 3)
    if variant == 0:
        s.ellipse(16, 11, 9, 2.8, "darkwood", 4)
        s.ellipse(15, 11.5, 6, 1.6, "darkwood", 5)
    else:                                               # full of rain water
        s.ellipse(16, 11, 9, 2.8, "water", 2)
        s.hline(10, 14, 10, "water", 0, KEEP)
        s.hline(16, 21, 12, "water", 3)
    return finish(s, clean=False)


# --- special (sold by traders, placed from the bag) ----------------------------

def cherry_tree(variant: int) -> Sprite:
    s = Sprite(64, 96)
    trunk(s, 32, 62, 93, 9, 31, knots=((30, 80),))
    s.line(32, 66, 20, 56, "bark", 3)                   # branches into the canopy
    s.line(33, 66, 44, 54, "bark", 3)
    s.canopy(OAK_LAYOUTS[0], "blossom", seed=31)
    shade_under(s, 24, 40, 66, 72, "bark")
    rng = random.Random(32)
    for _ in range(14):                                 # brighter blossom tufts
        x, y = rng.randint(8, 54), rng.randint(14, 64)
        if s.is_ramp(x, y, "blossom") and s.tone[y][x] <= 2:
            s.rect(x, y, 2, 2, "blossom", 0, KEEP)
            s.put(x + 1, y + 1, "blossom", 1, KEEP)
    ground_petals(s, [(8, 88), (17, 92), (45, 90), (54, 86), (12, 80), (50, 93)], "blossom")
    s.cleanup()
    s.outline()
    return s


def sunflower(variant: int) -> Sprite:
    s = Sprite(32, 64)
    s.rect(15, 24, 3, 38, "stem", 2)
    s.vline(15, 24, 61, "stem", 1)
    s.vline(17, 24, 61, "stem", 3)
    for x, y, d in [(7, 40, 1), (19, 48, -1), (8, 54, 1)]:   # leaves
        pts = [(15, y + 3), (x, y), (x - 2 * d if d < 0 else x, y + 2), (15, y + 6)] if d > 0 else \
            [(18, y + 3), (x + 9, y), (x + 9, y + 2), (18, y + 6)]
        s.poly(pts, "stem", 2)
        s.line(pts[0][0], pts[0][1] + 1, pts[1][0] + (1 if d > 0 else -1), pts[1][1] + 1, "stem", 3)
        s.line(pts[0][0], pts[0][1] - 1, pts[1][0] + (2 if d > 0 else -2), pts[1][1], "stem", 1)
    for k in range(14):                                 # petals around the head
        a = k / 14 * math.tau
        px, py = 16 + math.cos(a) * 10, 15 + math.sin(a) * 10
        s.ellipse(px, py, 3.2, 3.2, "yellow", 1 if (math.cos(a) + math.sin(a)) < -0.4 else
                  (3 if (math.cos(a) + math.sin(a)) > 0.8 else 2))
    s.sphere(16, 15, 8, 8, "yellow", 0.15)
    s.sphere(16, 15, 6.5, 6.5, "darkwood", -0.05)       # seed disc
    for y in range(9, 22):
        for x in range(10, 23):
            if s.is_ramp(x, y, "darkwood") and (x + y * 2) % 4 == 0:
                s.shift(x, y, 1, hi=4)
    s.rect(12, 11, 2, 2, "darkwood", 0, KEEP)
    return finish(s)


def glow_mushrooms(variant: int) -> Sprite:
    s = Sprite(32, 32)
    cap = "glow_cyan" if variant == 0 else "glow_violet"
    for cx, cy, r, h in [(10, 17, 6, 9), (22, 21, 5, 7), (16, 26, 3.6, 4)]:
        s.cyl_v(round(cx) - 2, round(cy), 4, h, "cloth")
        s.hline(round(cx) - 2, round(cx) + 1, round(cy) + h - 1, "cloth", 4)
        s.hline(round(cx) - 2, round(cx) + 1, round(cy) + 1, "cloth", 3)
        s.sphere(cx, cy, r, r * 0.72, cap, 0.18, tilt=0.4)
        s.hline(round(cx - r) + 1, round(cx + r) - 2, round(cy + r * 0.72) - 1, cap, 3)
        s.rect(round(cx - r * 0.5), round(cy - r * 0.4), 2, 2, cap, 0, KEEP)
        s.put(round(cx + r * 0.35), round(cy - r * 0.2), cap, 0, KEEP)
    return finish(s)


def reeds(variant: int) -> Sprite:
    rng = random.Random(70 + variant)
    s = Sprite(32, 48)
    for i in range(8):
        x = 4 + i * 3 + rng.randint(0, 1)
        h = rng.randint(24, 40)
        back = i % 2 == 1
        blade(s, x, 47, h, rng.uniform(-0.5, 0.5), 2, "stem", 4 if back else 3,
              3 if back else 1, curve=2.2)
    for i in range(0, 8, 2):                            # cattail heads
        x = 4 + i * 3 + rng.randint(0, 1)
        y = rng.randint(8, 18)
        s.rect(x, y, 3, 8, "darkwood", 2, KEEP)
        s.vline(x, y + 1, y + 6, "darkwood", 1, KEEP)
        s.vline(x + 2, y, y + 7, "darkwood", 3, KEEP)
        s.vline(x + 1, y - 3, y - 1, "stem", 2)
    s.cleanup(1)
    return finish(s, clean=False)


def fountain(variant: int) -> Sprite:
    s = Sprite(64, 64)
    round_floor(s, 32, 46, 29, 11, "stone", rim=6)      # basin
    s.ellipse(32, 46, 24, 8, "stone", 3)
    s.ellipse(32, 47, 23, 7, "water", 2)
    for x, y, dx, dy in s.ellipse_px(32, 47, 23, 7):
        if dy < -0.5:
            s.put(x, y, "water", 3)
    for x0, y0, ln in [(16, 46, 8), (36, 50, 6), (24, 51, 5), (42, 45, 5)]:  # ripples
        s.hline(x0, x0 + ln, y0, "water", 0, KEEP)
    for x, y, dx, dy in s.ellipse_px(32, 52, 29, 11):   # stones on the rim face
        if y >= 54 and (x // 6 + (y // 3)) % 2 == 0 and x % 6 == 0:
            s.vline(x, y, y + 1, "stone", 4)
    s.cyl_v(28, 22, 8, 24, "stone")                     # column
    s.hline(28, 35, 45, "stone", 4)
    round_floor(s, 32, 21, 10, 3.5, "stone", rim=2)     # upper bowl
    s.ellipse(32, 21, 7.5, 2.4, "water", 2)
    s.hline(28, 31, 20, "water", 0, KEEP)
    s.rect(30, 12, 4, 8, "water", 1)                    # spout and spray
    s.rect(31, 8, 2, 4, "water", 0, KEEP)
    for x, y in [(23, 14), (40, 14), (20, 22), (43, 22), (26, 9), (37, 9), (18, 30), (45, 30)]:
        s.rect(x, y, 2, 2, "water", 1, KEEP)
        s.put(x + 1, y + 1, "water", 2, KEEP)
    return finish(s, clean=False)


STAR = ["..X..", ".XXX.", "XXXXX", ".XXX.", ".X.X."]


def statue(variant: int) -> Sprite:
    s = Sprite(32, 64)
    s.box(4, 48, 24, 14, 3, "stone", side=6, tones=(1, 2, 3))   # plinth
    s.hline(4, 27, 61, "stone", 4)
    s.hline(6, 21, 55, "stone", 3)
    s.hline(4, 27, 51, "stone", 3)
    moss(s, 8, 50, 4, 1.4, "stone", 2)
    robe = mask_poly(32, 64, [(12, 24), (21, 24), (24, 48), (8, 48)])
    for x, y in robe:                                   # robed figure with folds
        dx = (x - 16) / 8
        t = cone_shade(dx, 0.2)
        if (x - 9) % 5 == 0 and y > 30:
            t = min(4, t + 1)
        s.put(x, y, "stone", t)
    s.hline(8, 23, 47, "stone", 4)
    s.cyl_v(18, 26, 4, 10, "stone", -0.1)               # arm folded at the front
    s.sphere(16, 18, 5.5, 6, "stone", 0.0)              # hooded head
    s.rect(14, 19, 4, 4, "stone", 3)
    s.put(14, 19, "stone", 4)
    s.line(11, 26, 7, 16, "stone", 2)                   # raised arm
    s.line(12, 26, 8, 16, "stone", 3)
    s.line(10, 26, 6, 17, "stone", 1)
    for j, row in enumerate(STAR):                      # the gold star it holds up
        for i, ch in enumerate(row):
            if ch == "X":
                s.put(4 + i, 9 + j, "gold", 1 if i + j < 4 else (2 if i + j < 6 else 3), KEEP)
    s.put(6, 10, "gold", 0, KEEP)
    return finish(s)


# --- buildings ----------------------------------------------------------------

def well(variant: int) -> Sprite:
    s = Sprite(64, 80)
    ring = mask_poly(64, 80, [(4, 52), (60, 52), (60, 70), (4, 70)])
    ring |= {(x, y) for x, y, _, _ in s.ellipse_px(32, 70, 28, 8)}
    stone_blocks(s, ring, "stone", y0=52, row_h=6, bw=9, seed=4)
    for x, y in list(ring):                             # round the wall: shade sides
        dx = (x - 32) / 28
        if dx > 0.6:
            s.shift(x, y, 1, hi=4)
        elif dx < -0.75:
            s.shift(x, y, -1)
    round_floor(s, 32, 52, 28, 8, "stone", rim=0)       # rim top
    s.ellipse(32, 52, 22, 5.5, "stone", 4)
    s.ellipse(32, 53, 20, 4.5, "water", 4)
    s.ellipse(31, 54, 14, 2.6, "water", 3)
    s.hline(24, 30, 54, "water", 1, KEEP)
    for x in (8, 52):                                   # posts
        s.cyl_v(x, 18, 5, 36, "darkwood")
        s.bark_lines(x, 22, 5, 30, x, "darkwood")
    s.cyl_h(12, 26, 40, 4, "darkwood")                  # crank axle
    s.rect(52, 24, 6, 2, "iron", 2)
    s.rect(56, 24, 2, 8, "iron", 3)
    s.vline(30, 30, 39, "cloth", 2)                     # rope and bucket
    s.vline(31, 30, 39, "cloth", 3)
    s.rect(25, 40, 12, 9, "plank", 2)
    s.vline(25, 40, 48, "plank", 1)
    s.vline(36, 40, 48, "plank", 3)
    s.hline(25, 36, 42, "iron", 2)
    s.hline(25, 36, 46, "iron", 3)
    s.hline(24, 37, 40, "plank", 0)
    roof = mask_poly(64, 80, [(26, 2), (38, 2), (62, 19), (2, 19)])
    shingles(s, roof, "roof_red", 2, row_h=4, sw=6, seed=5)
    s.hline(26, 37, 2, "roof_red", 0)
    s.rect(2, 19, 60, 2, "darkwood", 2)
    s.hline(2, 61, 21, "darkwood", 4)
    return finish(s, clean=False)


def house(variant: int) -> Sprite:
    s = Sprite(96, 128)
    wall = "plaster" if variant == 0 else "plaster_warm"
    roof_ramp = "roof_red" if variant == 0 else "roof_blue"
    # walls with timber corners and a stone foundation
    s.rect(10, 62, 76, 58, wall, 2)
    for y in range(62, 120):
        for x in range(10, 86):
            if (x * 7 + y * 3) % 23 == 0 and (y % 4) == 0:
                s.put(x, y, wall, 3)
                s.put(x + 1, y, wall, 3)
    s.rect(10, 62, 76, 4, wall, 4)                      # eave shadow
    s.rect(10, 66, 76, 2, wall, 3)
    s.rect(10, 62, 4, 58, "darkwood", 1)
    s.rect(82, 62, 4, 58, "darkwood", 3)
    s.vline(13, 62, 119, "darkwood", 2)
    s.vline(85, 62, 119, "darkwood", 4)
    found = mask_poly(96, 128, [(9, 116), (87, 116), (87, 127), (9, 127)])
    stone_blocks(s, found, "stone", y0=116, row_h=4, bw=8, seed=7)
    s.hline(9, 86, 127, "stone", 4)
    # door with a stone step
    s.rect(37, 86, 22, 32, "darkwood", 3)
    s.planks_v(39, 89, 18, 27, "plank", board=6, seed=11)
    s.poly([(37, 90), (48, 82), (59, 90)], "darkwood", 2)
    s.hline(39, 56, 89, "plank", 4)
    s.rect(52, 103, 2, 2, "gold", 1, KEEP)
    s.put(53, 104, "gold", 3, KEEP)
    s.hline(41, 54, 98, "iron", 2)
    s.hline(41, 54, 108, "iron", 2)
    s.rect(35, 118, 26, 3, "stone", 1)
    s.hline(35, 60, 120, "stone", 3)
    # windows with flower boxes
    for wx in (18, 64):
        window(s, wx, 76, 16, 16, frame="plank", sill=False)
        s.rect(wx - 2, 92, 20, 4, "plank", 2)
        s.hline(wx - 2, wx + 17, 92, "plank", 1)
        s.hline(wx - 2, wx + 17, 95, "plank", 4)
        for fx, ramp in ((wx, "blossom"), (wx + 6, "yellow"), (wx + 12, "blossom")):
            s.rect(fx, 89, 4, 3, "leaf", 2)
            flower_head(s, fx + 2, 89, ramp)
    # roof
    roof = mask_poly(96, 128, [(36, 6), (60, 6), (95, 62), (1, 62)])
    shingles(s, roof, roof_ramp, 6, row_h=6, sw=10, seed=3 + variant)
    for y in range(6, 63):                              # lit left verge, dark right verge
        for x in range(0, 96):
            if s.is_ramp(x, y, roof_ramp):
                s.put(x, y, roof_ramp, 1)
                s.put(x + 1, y, roof_ramp, 1)
                break
        for x in range(95, -1, -1):
            if s.is_ramp(x, y, roof_ramp):
                s.put(x, y, roof_ramp, 4)
                break
    s.rect(36, 5, 24, 3, roof_ramp, 0)                   # ridge cap
    s.hline(36, 59, 8, roof_ramp, 3)
    s.rect(1, 60, 94, 3, "darkwood", 2)                  # fascia board
    s.hline(1, 94, 60, "darkwood", 1)
    s.hline(1, 94, 63, "darkwood", 4)
    # chimney
    ch = mask_poly(96, 128, [(64, 8), (75, 8), (75, 32), (64, 32)])
    stone_blocks(s, ch, "stone", y0=8, row_h=4, bw=6, seed=2)
    s.vline(74, 8, 31, "stone", 4)
    s.rect(62, 5, 15, 4, "stone", 1)
    s.hline(62, 76, 8, "stone", 3)
    s.rect(65, 4, 9, 1, "stone", 4)
    return finish(s, clean=False)


OBJECTS = {
    # id: (draw function, frame count)
    "oak": (oak, 2),
    "pine": (pine, 2),
    "bush": (lambda v: bush(v), 3),
    "berry_bush": (lambda v: bush(v, berries=True), 2),
    "flowers": (flowers, 5),
    "tall_grass": (tall_grass, 3),
    "rock": (rock, 3),
    "fence": (fence, 16),
    "bench": (bench, 2),
    "lantern": (lantern, 1),
    "signpost": (signpost, 1),
    "barrel": (barrel, 2),
    "notice_board": (notice_board, 1),
    "cherry_tree": (cherry_tree, 1),
    "sunflower": (sunflower, 1),
    "glow_mushrooms": (glow_mushrooms, 2),
    "reeds": (reeds, 2),
    "fountain": (fountain, 1),
    "statue": (statue, 1),
    "well": (well, 1),
    "house": (house, 2),
}


def main() -> None:
    for oid, (fn, count) in OBJECTS.items():
        save_strip(oid, [fn(i) for i in range(count)])


if __name__ == "__main__":
    main()
