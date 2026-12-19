"""HD small fliers (20x20 frames): butterfly, bee, firefly, ladybug, sparrow,
dragonfly. Facing right (the butterfly is seen from above).

Rows: idle (hover: wings keep beating), move (fast wing cycle), sleep
(wings folded, resting low, slow breathing), interact (happy + heart).
"""

from __future__ import annotations

from hd_creatures_kit import Sprite


def hover(row: str, f: int) -> int:
    if row == "sleep":
        return 2
    return [0, -1, 0, 1][f] if row in ("idle", "interact") else [0, -1, -1, 0][f]


# --- butterfly (top view) --------------------------------------------------------

BUTTERFLY_MATS = {"wing": "pink", "hind": "violet", "body": "ink", "spot": "belly",
                  "edge": "violet"}
BUTTERFLY_RARE = {"wing": "light_water", "hind": "water", "edge": "water"}

FORE = [(0, -1), (-4, -6), (-8, -7), (-9, -4), (-7, 0), (0, 1)]
HIND = [(0, 1), (-6, 1), (-7, 4), (-5, 7), (-2, 7), (0, 3)]


def butterfly(s: Sprite, row: str, f: int) -> None:
    k = {"idle": [1.0, 0.7, 0.4, 0.7], "move": [1.0, 0.55, 0.3, 0.55],
         "sleep": [0.3, 0.32, 0.34, 0.32], "interact": [1.0, 0.85, 1.0, 0.85]}[row][f]
    cx, cy = 10, 10 + hover(row, f) - (1 if row == "sleep" else 0)
    for sgn in (-1, 1):
        hp = [(cx + sgn * x * k, cy + y) for x, y in HIND]
        fp = [(cx + sgn * x * k, cy + y) for x, y in FORE]
        s.poly(hp, "hind", grad=0.3, lift=-0.05 if sgn > 0 else 0.05)
        s.poly(fp, "wing", grad=0.3, crease=True, lift=-0.05 if sgn > 0 else 0.08)
        if k > 0.6:
            s.mark(cx + sgn * 5 * k, cy - 3.5, 1.6 * k, 1.4, "spot", lift=0.2)
            s.mark(cx + sgn * 8 * k, cy - 5, 1.0, 1.0, "edge", lift=-0.5)
            s.mark(cx + sgn * 4 * k, cy + 4.5, 1.2, 1.2, "edge", lift=-0.2)
    s.capsule(cx - 0.5, cy - 3, cx - 0.5, cy + 5, 1.0, 0.8, "body", lift=0.2, crease=True)
    s.ell(cx - 0.5, cy - 4, 1.4, 1.3, "body", lift=0.3, crease=True)
    s.line([(cx - 2, cy - 6), (cx - 3, cy - 7), (cx + 1, cy - 6), (cx + 2, cy - 7)], "body", 2)
    s.px(cx - 4, cy - 8, "body", 1)
    s.px(cx + 3, cy - 8, "body", 1)
    if row == "interact" and f in (1, 2):
        s.heart(15, 0 + f)


# --- bee -------------------------------------------------------------------------

BEE_MATS = {"fur": "yellow", "stripe": "ink", "head": "ink", "wing": "light_water"}
BEE_RARE = {"fur": "rose_gold"}


def bee(s: Sprite, row: str, f: int) -> None:
    sleep = row == "sleep"
    cx, cy = 9, 11 + hover(row, f)
    wing_up = not sleep and f % 2 == 0
    # far wing, body, near wing
    if not sleep:
        s.ell(cx - 1 + (0 if wing_up else 1), cy - (6 if wing_up else 3), 2.4, 1.6 if wing_up else 1.2,
              "wing", lift=0.15, rot=-30 if wing_up else 0)
    s.capsule(cx - 5, cy + 1, cx - 6.5, cy + 1.5, 0.6, 0.3, "head")         # stinger
    s.ell(cx, cy, 5.2, 4.2 + (0.3 if sleep and f == 2 else 0), "fur", tex="fur")
    for sx in (-2.5, 0.5):
        s.mark(cx + sx, cy, 0.9, 5, "stripe", lift=0.1)
    s.ell(cx + 5, cy - 1, 2.9, 2.8, "head", lift=0.2, crease=True)
    s.capsule(cx + 5, cy - 3.5, cx + 6.5, cy - 6, 0.5, 0.5, "head")
    s.px(round(cx + 7), round(cy - 6), "head", 0)
    if sleep:
        s.eye(round(cx + 5), round(cy - 2), 2, closed=True, role="fur")
        s.ell(cx - 1, cy - 4, 3.0, 1.2, "wing", lift=0.1, crease=True)
    else:
        if row == "interact" and f in (1, 2):
            s.eye(round(cx + 5), round(cy - 2), happy=True, role="fur")
        else:
            s.color(round(cx + 6), round(cy - 2), "hd_cr_shine")
            s.color(round(cx + 6), round(cy - 1), "hd_cr_shine", "head")
        s.ell(cx + (0 if wing_up else 1), cy - (6 if wing_up else 3) + 0.5, 2.8, 1.8 if wing_up else 1.3,
              "wing", lift=0.3, rot=-30 if wing_up else 0, crease=True)
    s.px(round(cx + 7), round(cy + 0), "fur", 1)                              # blush/face
    if row == "interact" and f in (1, 2):
        s.heart(15, 1 + f)


# --- firefly ---------------------------------------------------------------------

FIREFLY_MATS = {"body": "slate", "head": "ink", "wing": "belly", "glow": "glow",
                "dim": "gold"}
FIREFLY_RARE = {"glow": "glow_blue", "dim": "water"}


def firefly(s: Sprite, row: str, f: int) -> None:
    sleep = row == "sleep"
    cx, cy = 10, 10 + hover(row, f)
    bright = {"idle": [1, 1, 0, 1], "move": [1, 1, 1, 0], "sleep": [0, 0, 0, 0],
              "interact": [1, 1, 1, 1]}[row][f]
    wing_up = not sleep and f % 2 == 0
    # glowing abdomen (back, lower left) – the engine adds a light here
    s.ell(cx - 4, cy + 1.5, 3.4 + (0.4 if bright else 0), 3.0 + (0.3 if bright else 0),
          "glow" if bright else "dim", lift=0.45 if bright else 0.0)
    if bright:
        s.mark(cx - 4.5, cy + 1, 1.6, 1.4, "glow", lift=0.6)
    s.ell(cx + 0.5, cy - 0.5, 3.6, 2.6, "body", tex="soft", crease=True)
    s.ell(cx + 4, cy - 1, 2.2, 2.1, "head", lift=0.2, crease=True)
    s.line([(cx + 5, cy - 3), (cx + 6, cy - 4), (cx + 7, cy - 5)], "head", 2)
    if sleep:
        s.eye(cx + 3, cy - 2, 2, closed=True, role="body")
        s.ell(cx, cy - 2.5, 3.6, 1.2, "wing", lift=0.1, crease=True)
    else:
        if row == "interact" and f in (1, 2):
            s.eye(cx + 3, cy - 2, happy=True, role="body")
        else:
            s.color(cx + 5, cy - 2, "hd_cr_shine")
        s.ell(cx - (0 if wing_up else 1), cy - (5 if wing_up else 2.5), 3.2, 1.5, "wing", lift=0.15,
              rot=-25 if wing_up else 10, crease=True)
    if row == "interact" and f in (1, 2):
        s.heart(15, 1 + f)
    if bright and row != "sleep" and f == 0:
        s.sparkle(cx - 8, cy - 3)


# --- ladybug ---------------------------------------------------------------------

LADYBUG_MATS = {"shell": "red", "head": "ink", "spot": "ink", "wing": "light_water"}
LADYBUG_RARE = {"shell": "gold"}


def ladybug(s: Sprite, row: str, f: int) -> None:
    cx, cy = 9, 12 + hover(row, f)
    flying = row == "move"
    if flying:
        flap = f % 2 == 0
        s.poly([(cx - 1, cy - 3), (cx - 8, cy - (8 if flap else 4)), (cx - 6, cy - (4 if flap else 1)),
                (cx, cy - 1)], "wing", lift=0.15)
    s.ell(cx + 5.5, cy + 0.5, 2.8, 2.6, "head", lift=0.2)
    s.ell(cx, cy, 5.8, 4.6, "shell", tex="soft", rot=-8 if flying else 0, crease=True)
    s.hline(cx - 5, cx + 3, cy - 1 - (1 if flying else 0), "shell", 4)        # wing split
    for sx, sy in ((-3, -3), (1, -3), (-3, 2), (2, 1)):
        s.mark(cx + sx, cy + sy, 1.3, 1.1, "spot", lift=0.3)
    s.color(cx - 3, cy - 4, "hd_cr_shine", "shell")
    if row == "sleep":
        s.eye(cx + 5, cy - 1, 2, closed=True, role="head")
    elif row == "interact" and f in (1, 2):
        s.eye(cx + 5, cy - 1, happy=True, role="head")
    else:
        s.color(cx + 6, cy - 1, "hd_cr_shine")
        s.color(cx + 7, cy, "hd_cr_shine")
    s.line([(cx + 7, cy - 2), (cx + 8, cy - 3)], "head", 2)
    if row == "interact" and f in (1, 2):
        s.heart(1, 1 + f)


# --- sparrow ---------------------------------------------------------------------

SPARROW_MATS = {"feather": "wood", "cap": "dark_brown", "belly": "belly", "wing": "brown_fur",
                "beak": "gold", "leg": "dark_brown"}
SPARROW_RARE = {"feather": "water", "cap": "night_blue", "wing": "water", "belly": "light_water"}


def sparrow(s: Sprite, row: str, f: int) -> None:
    sleep = row == "sleep"
    cy = 11 + hover(row, f) - (1 if sleep else 0)
    flying = row == "move"
    if not flying:
        s.line([(8, cy + 5), (8, cy + 6), (11, cy + 5), (11, cy + 6)], "leg", 2)
    s.poly([(6, cy), (1, cy - 3), (1, cy - 1), (6, cy + 3)], "wing", tex="feather")   # tail
    s.ell(9, cy + 1, 5.6 + (0.6 if sleep else 0), 4.4 + (0.4 if sleep and f == 2 else 0), "feather",
          tex="feather")
    s.mark(11, cy + 3, 3.6, 2.2, "belly")
    hx, hy = (13, cy - 2) if not sleep else (12.5, cy - 1)
    s.ell(hx, hy, 3.6, 3.4, "feather", tex="feather", crease=True)
    s.mark(hx - 0.5, hy - 2.2, 3.2, 1.6, "cap")
    s.mark(hx + 1, hy + 1.8, 2.0, 1.2, "belly")
    s.poly([(hx + 3, hy - 0.5), (hx + 5.5, hy + 0.5), (hx + 3, hy + 1.5)], "beak")
    if sleep:
        s.eye(hx, hy - 1, 2, closed=True, role="feather")
    elif row == "interact" and f in (1, 2):
        s.eye(hx, hy - 1, happy=True, role="feather")
    else:
        s.eye(hx + 1, hy - 1, 2)
    if flying:
        ang = [-1, 0, 1, 0][f]
        s.poly([(7, cy - 1), (5, cy - 1 - 6 * (1 - ang) / 2 - 1), (11, cy - 2 - 4 * (1 - ang) / 2),
                (11, cy)], "wing", tex="feather", crease=True)
    else:
        s.ell(8, cy + 0.5, 3.6, 2.4, "wing", tex="feather", crease=True, rot=10)
        s.px(6, cy + 1, "wing", 3)
    if row == "interact" and f in (1, 2):
        s.heart(1, 1 + f)


# --- dragonfly -------------------------------------------------------------------

DRAGONFLY_MATS = {"body": "water", "head": "teal", "eye": "glow_blue", "wing": "light_water"}
DRAGONFLY_RARE = {"body": "red", "head": "coral", "eye": "yellow"}


def dragonfly(s: Sprite, row: str, f: int) -> None:
    cy = 9 + hover(row, f)
    sleep = row == "sleep"
    up = not sleep and f % 2 == 0
    if not sleep:
        s.ell(11, cy - (4 if up else -3), 4.2, 1.2, "wing", lift=0.2, rot=-35 if up else 25)
    s.capsule(1.5, cy + 1, 10, cy, 0.8, 1.2, "body", tex="soft")
    for x in (3, 5, 7):
        s.px(x, cy + 1, "body", 3)
    s.ell(12, cy, 2.2, 1.8, "body", crease=True)
    s.ell(15, cy - 0.5, 2.2, 2.2, "head", crease=True)
    s.ell(15.6, cy - 1.2, 1.4, 1.4, "eye", lift=0.3)
    if sleep:
        s.eye(15, cy - 2, 2, closed=True, role="head")
        s.ell(7, cy - 1.5, 4.5, 1.0, "wing", lift=0.15, crease=True)
    else:
        if row == "interact" and f in (1, 2):
            s.eye(15, cy - 2, happy=True, role="head")
        else:
            s.color(16, cy - 1, "hd_cr_eye")
            s.color(15, cy - 2, "hd_cr_shine")
        s.ell(10, cy - (5 if up else -4), 4.6, 1.3, "wing", lift=0.3, rot=-25 if up else 20,
              crease=True)
    if row == "interact" and f in (1, 2):
        s.heart(2, 1 + f)
