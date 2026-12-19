"""HD legendaries (64x64 frames): moon deer, sky whale, star moth.

Moon deer stands on texel row 62 with glowing antlers and moon spots; the
sky whale drifts with cloud puffs and star freckles; the star moth (top
view) has glowing star eyespots. Rows: idle, move, sleep, interact.
"""

from __future__ import annotations

from hd_creatures_ground import breath
from hd_creatures_kit import Sprite


# --- moon deer -------------------------------------------------------------------

DEER_MATS = {"fur": "moon", "belly": "belly", "glow": "glow_blue", "hoof": "night_blue",
             "inner": "pink", "nose": "night_blue"}
DEER_RARE = {"glow": "glow", "fur": "lavender_fur"}


def antlers(s: Sprite, x: float, y: float, k: float = 1.0) -> None:
    """Two branching glowing antlers rooted at (x, y)."""
    for side, dx in ((-1, -1.5), (1, 1.5)):
        bx = x + dx
        top = (bx + side * 5 * k, y - 12 * k)
        s.capsule(bx, y, bx + side * 2 * k, y - 6 * k, 1.3, 1.1, "glow", lift=0.4)
        s.capsule(bx + side * 2 * k, y - 6 * k, top[0], top[1], 1.1, 0.9, "glow", lift=0.4)
        s.capsule(bx + side * 2 * k, y - 6 * k, bx + side * 7 * k, y - 7 * k, 0.9, 0.7, "glow", lift=0.4)
        s.capsule(bx + side * 3.5 * k, y - 9 * k, bx + side * 1 * k, y - 13 * k, 0.9, 0.7, "glow",
                  lift=0.4)
        s.px(round(top[0]), round(top[1]), "glow", 0)


def moon_deer(s: Sprite, row: str, f: int) -> None:
    b = breath(row, f)
    if row == "sleep":
        s.ell(30, 54 - b * 0.4, 18, 8.5 + b * 0.6, "fur", tex="soft")
        s.mark(33, 59, 14, 3, "belly")
        for x, y in ((20, 50), (27, 48), (35, 50), (24, 54)):
            s.mark(x, y - b * 0.4, 1.8, 1.4, "glow", lift=-0.35)
        s.ell(14, 50, 2.8, 2.4, "belly", tex="soft")                       # tail
        s.capsule(38, 60, 50, 60, 2.0, 1.8, "fur", crease=True)              # folded foreleg
        s.ell(51, 60, 2.0, 1.4, "hoof")
        # head resting forward, antlers glowing softly
        antlers(s, 46, 41, 0.8)
        s.ell(46, 46, 6.0, 5.2, "fur", tex="soft", crease=True)
        s.capsule(48, 47.5, 54, 49, 3.2, 2.4, "fur", crease=True)
        s.poly([(40, 44), (34, 40), (41, 41.5)], "fur", crease=True)        # ear
        s.eye(45, 44, 3, closed=True)
        s.px(56, 48, "nose", 1)
        return
    lift = {"move": [0, 1, 0, 1]}.get(row, [0, 0, 0, 0])[f]
    by = 40 - lift
    bow = row == "interact" and f in (1, 2)
    # legs (far pair first)
    near = []
    for i, x in enumerate((19, 22, 38, 41)):
        st = [2.5, 0, -2.5, 0][(f + (i % 2) * 2) % 4] if row == "move" else 0.0
        up = 1.5 if row == "move" and (f + (i % 2) * 2) % 4 == 1 else 0
        if i % 2 == 0:
            s.capsule(x, by + 3, x + st * 0.5, by + 12, 1.8, 1.2, "fur", lift=-0.3)
            s.capsule(x + st * 0.5, by + 12, x + st, 60 - up, 1.1, 0.9, "fur", lift=-0.3)
            s.ell(x + st + 0.5, 61 - up, 1.6, 1.2, "hoof")
        else:
            near.append((x, st, up))
    s.ell(13, by - 3, 3.0, 2.6, "belly", tex="soft")                          # tail
    s.ell(29, by, 15 + b * 0.3, 7.5 + b * 0.4, "fur", tex="soft")
    s.mark(31, by + 5, 12, 2.6, "belly")
    for x, y in ((20, -3), (26, -5), (32, -3), (24, 1), (36, -5)):
        s.mark(x, by + y, 1.8, 1.4, "glow", lift=-0.35)                      # moon spots
    for x, st, up in near:
        s.capsule(x, by + 3, x + st * 0.5, by + 12, 2.0, 1.3, "fur", crease=True)
        s.capsule(x + st * 0.5, by + 12, x + st, 60 - up, 1.2, 1.0, "fur", crease=True)
        s.ell(x + st + 0.5, 61 - up, 1.8, 1.3, "hoof", crease=True)
    # neck and head
    hx, hy = (50, by - 6) if bow else (48, by - 16 + (1 if row == "idle" and f == 2 else 0))
    s.capsule(39, by - 2, hx - 1, hy + 3, 5.0, 3.4, "fur", tex="soft", crease=True)
    s.mark(43, by - 2, 2.6, 4.0, "belly", rot=30)
    antlers(s, hx - 1, hy - 4)
    s.poly([(hx - 4, hy - 1), (hx - 10, hy - 5), (hx - 3, hy - 4)], "fur", crease=True)    # ear
    s.poly([(hx - 5, hy - 2), (hx - 8.5, hy - 4.2), (hx - 4, hy - 3.6)], "inner")
    s.ell(hx, hy, 5.4, 4.6, "fur", tex="soft", crease=True)
    s.capsule(hx + 2, hy + 1, hx + 8, hy + 2.5, 3.0, 2.2, "fur", crease=True)
    s.mark(hx + 5, hy + 3.5, 3.4, 1.4, "belly")
    s.px(round(hx + 10), round(hy + 1.5), "nose", 1)
    s.px(round(hx + 10), round(hy + 2.5), "nose", 2)
    ex, ey = round(hx), round(hy - 2)
    if bow:
        s.eye(ex, ey, 3, happy=True)
        s.heart(56, 18 + f * 2)
    elif row == "idle" and f == 3:
        s.eye(ex, ey - 1, 3, closed=True)
    else:
        s.eye(ex, ey, 3)
    s.px(ex + 3, ey + 4, "inner", 0)
    if f % 2 == 0:                                                             # sparkles
        s.sparkle(8 + f * 2, 18, "glow")
        s.sparkle(58 - f * 2, 8, "glow", big=f == 0)


# --- sky whale -------------------------------------------------------------------

WHALE_MATS = {"skin": "water", "belly": "light_water", "fin": "water", "cloud": "moon",
              "freckle": "glow", "cheek": "pink", "groove": "light_water"}
WHALE_RARE = {"skin": "violet", "belly": "lavender_fur", "fin": "violet", "groove": "lavender_fur"}


def sky_whale(s: Sprite, row: str, f: int) -> None:
    sleep = row == "sleep"
    by = 33 + (0 if sleep else [0, -1, -1, 0][f])
    tail = [0, -2, 0, 2][f] if not sleep else 0
    if row == "move":
        tail *= 1.5
    # flukes
    s.capsule(14, by - 1, 6, by - 2 + tail * 0.5, 5.0, 2.4, "skin", tex="soft")
    s.poly([(7, by - 2 + tail * 0.5), (0, by - 10 + tail), (3, by - 2 + tail * 0.5),
            (1, by + 5 + tail), (8, by + tail * 0.5)], "fin", grad=0.3, crease=True)
    # body
    s.ell(32, by, 24 + (0 if not sleep else 0), 13 + (0.5 if sleep and f == 2 else 0), "skin",
          tex="soft")
    s.mark(34, by + 7, 20, 6, "belly")
    for x in range(20, 50, 4):
        s.line([(x, by + 6), (x + 1, by + 7)], "groove", 3)
    for x, y in ((18, -8), (26, -10), (36, -10), (22, -4), (44, -6)):
        s.px(x, by + y, "freckle", 0)
        s.px(x + 1, by + y, "freckle", 1)
    # pectoral fin
    flap = [0, 1, 2, 1][f] if not sleep else 0
    s.poly([(32, by + 5), (24, by + 13 + flap), (28, by + 14 + flap), (37, by + 7)], "fin",
           crease=True)
    ex, ey = 47, by - 3
    if sleep:
        s.eye(ex, ey, 3, closed=True, role="skin")
    elif row == "interact" and f in (1, 2):
        s.eye(ex, ey, 3, happy=True, role="skin")
        s.heart(54, 10 + f)
    elif row == "idle" and f == 3:
        s.eye(ex, ey - 1, 3, closed=True, role="skin")
    else:
        s.eye(ex, ey - 1, 3)
    s.px(ex + 4, ey + 3, "cheek", 0)
    s.px(ex + 5, ey + 3, "cheek", 1)
    s.line([(50, by + 3), (51, by + 4), (53, by + 4), (54, by + 3)], "skin", 4)    # smile
    # spout of cloud
    if not sleep:
        puff = f % 2
        s.ell(38, by - 17 - puff, 3.6, 2.8, "cloud", tex="soft")
        s.ell(42.5, by - 18 - puff, 3.0, 2.4, "cloud", tex="soft")
        s.ell(40, by - 21 - puff * 2, 2.6, 2.2, "cloud", tex="soft")
        s.capsule(40, by - 13, 40, by - 15, 0.8, 0.8, "cloud")
    else:
        s.ell(52, 14 + f, 2.6, 2.0, "cloud", tex="soft")


# --- star moth (top view) --------------------------------------------------------

MOTH_MATS = {"wing": "violet", "edge": "night_blue", "hind": "night_blue", "body": "slate",
             "fuzz": "belly", "star": "glow", "antenna": "gold"}
MOTH_RARE = {"wing": "water", "edge": "slate", "hind": "slate", "star": "glow_blue"}

M_FORE = [(1, -3), (7, -15), (17, -20), (26, -17), (28, -9), (21, -1), (1, 1)]
M_HIND = [(1, 1), (15, 1), (21, 7), (19, 16), (10, 19), (2, 11)]


def star_moth(s: Sprite, row: str, f: int) -> None:
    k = {"idle": [1.0, 0.85, 0.7, 0.85], "move": [1.0, 0.65, 0.35, 0.65],
         "sleep": [0.3, 0.3, 0.32, 0.3], "interact": [1.0, 0.92, 1.0, 0.92]}[row][f]
    cx = 32
    cy = 35 + ([0, -1, -2, -1][f] if row != "sleep" else 2)
    for sgn in (-1, 1):
        hp = [(cx + sgn * x * k, cy + y) for x, y in M_HIND]
        fp = [(cx + sgn * x * k, cy + y) for x, y in M_FORE]
        s.poly(hp, "hind", grad=0.35, lift=0.05 if sgn < 0 else -0.05, tex="soft")
        s.poly(fp, "wing", grad=0.35, crease=True, lift=0.08 if sgn < 0 else -0.04, tex="soft")
        if k > 0.5:
            s.mark(cx + sgn * 23 * k, cy - 15, 4.2 * k, 3.0, "edge", lift=-0.2)
            s.mark(cx + sgn * 15 * k, cy - 10, 3.6 * k, 3.6, "edge", lift=0.0)
            s.mark(cx + sgn * 12 * k, cy + 10, 3.0 * k, 3.0, "edge", lift=-0.1)
            sx = round(cx + sgn * 15 * k - (1 if sgn < 0 else 0))
            s.sparkle(sx, cy - 10, "star", big=k > 0.9)                  # glowing star eyespot
            s.sparkle(round(cx + sgn * 12 * k - (1 if sgn < 0 else 0)), cy + 10, "star")
            s.px(round(cx + sgn * 22 * k), cy - 4, "star", 2)
    # fuzzy body
    s.capsule(cx - 0.5, cy - 6, cx - 0.5, cy + 10, 2.6, 1.6, "body", tex="fur", crease=True)
    for y in (0, 3, 6):
        s.hline(cx - 2, cx + 1, cy + y, "body", 3)
    s.ell(cx - 0.5, cy - 6, 3.6, 2.8, "fuzz", tex="fur", crease=True)
    s.ell(cx - 0.5, cy - 9.5, 2.8, 2.4, "body", tex="fur", crease=True)
    if row == "sleep":
        s.eye(cx - 3, cy - 11, 2, closed=True, role="body")
        s.eye(cx + 1, cy - 11, 2, closed=True, role="body")
    elif row == "interact" and f in (1, 2):
        s.eye(cx - 3, cy - 11, happy=True, role="body")
        s.eye(cx + 1, cy - 11, happy=True, role="body")
        s.heart(46, 6 + f)
    else:
        s.eye(cx - 3, cy - 11, 2)
        s.eye(cx + 1, cy - 11, 2)
    # feathery antennae
    for sgn in (-1, 1):
        s.capsule(cx - 0.5 + sgn * 1.5, cy - 12, cx + sgn * 6, cy - 19, 0.7, 0.6, "antenna", lift=0.3)
        for i in range(3):
            s.px(round(cx + sgn * (3 + i * 1.3)), round(cy - 15 - i * 1.6) + 1, "antenna", 1)
        s.px(round(cx + sgn * 6), cy - 20, "antenna", 0)
    if row != "sleep" and f % 2 == 0:                                       # star dust
        s.sparkle(8 + f, cy + 18, "star")
        s.sparkle(55 - f, cy + 14, "star")
