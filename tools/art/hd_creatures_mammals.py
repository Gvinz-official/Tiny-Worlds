"""HD cat, fox, chicken and owl (32x32 frames), facing right.

Feet rest on texel row 30. Rows: idle (breathing, blink, tail/ear motion),
move (walk/trot or flap for the owl), sleep (curled), interact (happy).
"""

from __future__ import annotations

from hd_creatures_ground import breath
from hd_creatures_kit import Sprite


def legs4(s: Sprite, by: float, row: str, f: int, xs: tuple[float, ...], role: str,
          paw: str | None = None, r: float = 1.5) -> list:
    """Four legs from body (y=by) to the ground; walk cycle on the move row.
    Returns the near legs' draw calls deferred (drawn after the body)."""
    near = []
    for i, x in enumerate(xs):
        stride = 0.0
        if row == "move":
            stride = [1.5, 0.0, -1.5, 0.0][(f + (i % 2) * 2) % 4]
        lift = 1 if row == "move" and ((f + (i % 2) * 2) % 4) == 1 else 0
        far = i % 2 == 0
        call = (x, by, x + stride, 30 - lift, far)
        if far:
            s.capsule(x, by, x + stride, 30 - lift, r, r * 0.85, role, lift=-0.25)
            if paw:
                s.ell(x + stride + 0.5, 30 - lift, r + 0.3, 0.9, paw, lift=-0.25)
        else:
            near.append(call)
    return near


def near_legs(s: Sprite, calls: list, role: str, paw: str | None = None, r: float = 1.6) -> None:
    for x0, y0, x1, y1, _ in calls:
        s.capsule(x0, y0, x1, y1, r, r * 0.85, role, crease=True)
        if paw:
            s.ell(x1 + 0.5, y1, r + 0.3, 0.9, paw, crease=True)


# --- cat -------------------------------------------------------------------------

CAT_MATS = {"fur": "grey_fur", "belly": "belly", "inner": "pink", "stripe": "grey_fur",
            "iris": "frog_green"}
CAT_RARE = {"fur": "orange_fur", "stripe": "orange_fur", "iris": "gold"}


def cat_head(s: Sprite, hx: float, hy: float, mode: str, ear_twitch: int = 0) -> None:
    s.poly([(hx - 4.5, hy - 1), (hx - 3.5 - ear_twitch, hy - 8), (hx - 0.5, hy - 3)], "fur",
           grad=0.2)
    s.poly([(hx + 0.5, hy - 3), (hx + 3, hy - 8.5), (hx + 4.8, hy - 1.5)], "fur", crease=True)
    s.poly([(hx + 1.6, hy - 3.2), (hx + 3, hy - 6.5), (hx + 3.9, hy - 2.6)], "inner", lift=0.1)
    s.ell(hx, hy, 5.4, 4.6, "fur", tex="fur", crease=True)
    s.mark(hx + 2.4, hy + 2.6, 2.6, 1.7, "belly")
    for sx in (-3, -1):
        s.px(round(hx + sx), round(hy - 4), "stripe", 3)
    ex, ey = round(hx), round(hy - 2)
    if mode == "happy":
        s.eye(ex - 1, ey, happy=True)
        s.eye(ex + 3, ey, happy=True)
    elif mode == "closed":
        s.eye(ex - 1, ey - 1, 2, closed=True)
        s.eye(ex + 3, ey - 1, 2, closed=True)
    else:
        for x in (ex - 1, ex + 3):
            s.eye(x, ey, 2)
            s.px(x + 1, ey + 2, "iris", 1)
    s.px(round(hx + 4), round(hy + 1), "inner", 2)
    s.px(round(hx + 1), round(hy + 2), "inner", 0)
    s.line([(round(hx + 3), round(hy + 3)), (round(hx + 4), round(hy + 3))], "fur", 3)


def cat(s: Sprite, row: str, f: int) -> None:
    b = breath(row, f)
    if row == "sleep":
        s.capsule(6, 28, 21, 30, 1.6, 1.6, "fur", tex="fur")            # tail around
        s.ell(15, 25.5 - b * 0.3, 9.5, 5.2 + b * 0.5, "fur", tex="fur")
        for x in (11, 14, 17):
            s.mark(x, 21.5, 0.8, 2.0, "stripe", lift=-0.6)
        s.mark(17, 29, 7, 1.8, "belly")
        s.ell(23, 25, 4.8, 4.2, "fur", tex="fur", crease=True)
        s.poly([(19.5, 23), (20, 18), (23, 21.5)], "fur", crease=True)
        s.poly([(23.5, 21), (26.5, 18.5), (27.5, 23)], "fur", crease=True)
        s.eye(20, 24, 2, closed=True)
        s.eye(24, 24, 2, closed=True)
        s.px(27, 26, "inner", 2)
        s.capsule(19, 30, 26, 29.5, 1.4, 1.4, "fur", crease=True)       # tail tip on paws
        return
    lift = {"move": [0, 1, 0, 1]}.get(row, [0, 0, 0, 0])[f]
    by = 23 - lift
    sway = [0, 1, 2, 1][f]
    up = row == "interact"
    s.capsule(8, by - 1, 5 - sway * 0.5, by - 8, 1.6, 1.5, "fur", tex="soft")    # tail
    s.capsule(5 - sway * 0.5, by - 8, 6 + sway * 0.5 + (1 if up else 0), by - 12, 1.5, 1.4, "fur",
              tex="soft")
    near = legs4(s, by + 2, row, f, (10, 12, 18, 20), "fur", r=1.5)
    s.ell(15, by, 7.8 + b * 0.2, 4.6 + b * 0.3, "fur", tex="fur")
    for x in (11, 14, 17):
        s.mark(x, by - 3.5, 0.8, 2.0, "stripe", lift=-0.6)
    s.mark(17, by + 3, 5, 1.8, "belly")
    near_legs(s, near, "fur", r=1.6)
    for x0, y0, x1, y1, _ in near:
        s.ell(x1 + 0.5, y1, 1.8, 0.9, "belly", crease=False)
    mode = "happy" if up and f in (1, 2) else "closed" if row == "idle" and f == 3 else "open"
    cat_head(s, 22.5, by - 6 + (1 if up and f in (1, 2) else 0), mode,
             ear_twitch=1 if row == "idle" and f == 2 else 0)
    if up and f in (1, 2):
        s.heart(27, 2 + f)


# --- fox -------------------------------------------------------------------------

FOX_MATS = {"fur": "orange_fur", "belly": "belly", "sock": "dark_brown", "tip": "belly",
            "inner": "dark_brown", "nose": "ink"}
FOX_RARE = {"fur": "moon", "sock": "silver", "inner": "stone"}


def fox_tail(s: Sprite, x: float, y: float, sway: float) -> None:
    s.capsule(x, y, x - 4, y - 2 + sway, 2.4, 3.6, "fur", tex="fur")
    s.ell(x - 5.5, y - 2.5 + sway * 1.3, 3.4, 3.0, "fur", tex="fur")
    s.ell(x - 7.8, y - 3 + sway * 1.5, 2.0, 2.0, "tip", tex="fur", crease=True)


def fox(s: Sprite, row: str, f: int) -> None:
    b = breath(row, f)
    if row == "sleep":
        s.ell(15, 25.5 - b * 0.3, 9.5, 5.0 + b * 0.5, "fur", tex="fur")
        s.mark(17, 29, 7, 1.6, "belly")
        s.ell(22.5, 24, 4.6, 4.0, "fur", tex="fur", crease=True)
        s.capsule(24, 25, 27.5, 25.8, 1.8, 1.2, "fur", crease=True)
        s.mark(25, 26.5, 2.6, 1.0, "belly")
        s.px(28, 25, "nose", 1)
        s.poly([(19, 22), (19.5, 16.5), (22.5, 20.5)], "fur", crease=True)
        s.px(20, 18, "inner", 2)
        s.eye(21, 22, 2, closed=True)
        # tail wraps over the nose
        s.ell(15.5, 28.6, 8.5, 2.3, "fur", tex="fur", crease=True)
        s.ell(23.5, 28.6, 2.6, 2.1, "tip", tex="fur", crease=True)
        return
    lift = {"move": [0, 1, 0, 1]}.get(row, [0, 0, 0, 0])[f]
    by = 23 - lift
    sway = [0, 1, 0, -1][f]
    up = row == "interact"
    fox_tail(s, 10.5, by, sway)
    near = legs4(s, by + 2, row, f, (11, 13, 18, 20), "sock", r=1.3)
    s.ell(15, by, 7.2 + b * 0.2, 4.2 + b * 0.3, "fur", tex="fur")
    s.mark(18.5, by + 2.5, 4, 2.0, "belly")
    near_legs(s, near, "sock", r=1.4)
    hx, hy = 22.5, by - 5 + (1 if up and f in (1, 2) else 0)
    tw = 1 if row == "idle" and f == 2 else 0
    s.poly([(hx - 4, hy - 1), (hx - 3.5 - tw, hy - 9), (hx - 0.5, hy - 3)], "fur", grad=0.2)
    s.poly([(hx + 0.2, hy - 3), (hx + 2, hy - 9.5), (hx + 4, hy - 2)], "fur", crease=True)
    s.poly([(hx + 1.2, hy - 4), (hx + 2, hy - 8.5), (hx + 2.9, hy - 3.5)], "inner")
    s.ell(hx, hy, 4.8, 4.2, "fur", tex="fur", crease=True)
    s.capsule(hx + 2, hy + 1.2, hx + 6.5, hy + 1.8, 2.0, 1.2, "fur", crease=True)     # snout
    s.mark(hx + 2.5, hy + 2.6, 4.0, 1.4, "belly")
    s.mark(hx - 1.5, hy + 2.8, 2.2, 1.4, "belly")
    s.px(round(hx + 7), round(hy + 1), "nose", 1)
    s.px(round(hx + 7), round(hy + 2), "nose", 2)
    ex, ey = round(hx), round(hy - 2)
    if up and f in (1, 2):
        s.eye(ex, ey, happy=True)
        s.heart(27, 2 + f)
    elif row == "idle" and f == 3:
        s.eye(ex, ey - 1, 2, closed=True)
    else:
        s.eye(ex + 1, ey, 2)


# --- chicken ---------------------------------------------------------------------

CHICKEN_MATS = {"feather": "white_feather", "comb": "red", "beak": "gold", "leg": "gold",
                "wing": "white_feather"}
CHICKEN_RARE = {"feather": "rust", "wing": "brown_fur"}


def chicken(s: Sprite, row: str, f: int) -> None:
    b = breath(row, f)
    sleep = row == "sleep"
    peck = row == "interact" and f in (1, 2)
    lift = {"move": [0, 1, 0, 1]}.get(row, [0, 0, 0, 0])[f]
    by = 22 - lift + (2 if sleep else 0)
    if not sleep:
        for i, lx in enumerate((13, 17)):
            st = [1, 0, -1, 0][(f + i * 2) % 4] if row == "move" else 0
            s.capsule(lx, by + 4, lx + st, 29.5, 0.7, 0.7, "leg")
            s.hline(lx + st - 1, lx + st + 2, 30, "leg", 2)
    # tail feathers
    s.poly([(9, by - 1), (4, by - 9), (6.5, by - 10), (11, by - 4)], "feather", tex="feather")
    s.poly([(9, by), (2.5, by - 5), (4, by - 7.5), (10, by - 3)], "feather", crease=True)
    s.ell(14.5, by + (1 if sleep else 0), 7.5 + b * 0.3, 6.0 + b * 0.4 - (0 if not sleep else 0.5),
          "feather", tex="feather")
    s.ell(13, by + 0.5, 4.6, 3.2, "wing", tex="feather", crease=True, rot=10)
    s.px(10, by + 2, "wing", 3)
    s.px(12, by + 3, "wing", 3)
    if sleep:
        s.ell(20, by - 3, 3.8, 3.6, "feather", tex="feather", crease=True)
        s.ell(19, by - 7, 1.4, 1.2, "comb")
        s.ell(21, by - 6.6, 1.3, 1.2, "comb")
        s.eye(19, by - 4, 2, closed=True, role="feather")
        s.poly([(23, by - 3), (25, by - 2), (23, by - 1)], "beak")
        return
    if peck:
        hx, hy = 23, by - 1 + (f - 1)
    else:
        bobx = {"move": [0, 1, 0, 1], "idle": [0, 0, 1, 0]}.get(row, [0, 0, 0, 0])[f]
        hx, hy = 19.5 + bobx, by - 8
        s.capsule(17, by - 3, hx, hy + 2, 2.8, 2.4, "feather", tex="feather")
    s.ell(hx - 0.5, hy - 4.2, 1.5, 1.4, "comb")
    s.ell(hx + 1.3, hy - 4.0, 1.4, 1.4, "comb")
    s.ell(hx - 2, hy - 3.4, 1.2, 1.2, "comb")
    s.ell(hx, hy, 3.8, 3.8, "feather", tex="feather", crease=True)
    s.poly([(hx + 3, hy - 0.5), (hx + 6, hy + 0.8), (hx + 3, hy + 2)], "beak", crease=True)
    s.ell(hx + 2.4, hy + 3.4, 1.0, 1.4, "comb")                          # wattle
    if peck:
        s.eye(round(hx), round(hy - 2), happy=True, role="feather")
        s.heart(27, 2 + f)
    elif row == "idle" and f == 3:
        s.eye(round(hx), round(hy - 2), 2, closed=True, role="feather")
    else:
        s.eye(round(hx + 1), round(hy - 2), 2)
    s.px(round(hx - 1), round(hy + 1), "comb", 0)


# --- owl -------------------------------------------------------------------------

OWL_MATS = {"feather": "brown_fur", "face": "sand", "chest": "belly", "iris": "gold",
            "beak": "gold", "talon": "gold", "wing": "dark_brown"}
OWL_RARE = {"feather": "white_feather", "face": "moon", "chest": "moon", "wing": "silver"}


def owl(s: Sprite, row: str, f: int) -> None:
    b = breath(row, f)
    sleep = row == "sleep"
    flap = row == "move"
    by = 29 + ({"idle": [0, 0, 0, 0], "move": [0, -2, -3, -1], "interact": [0, -1, -2, -1]}
               .get(row, [0, 0, 0, 0])[f])
    fluff = 0.8 if sleep else 0.0
    if not flap:
        s.ell(13.5, by, 1.6, 0.9, "talon")
        s.ell(18.5, by, 1.6, 0.9, "talon")
    # wings: spread on the move row (up / mid / down / mid)
    if flap:
        ang = [-1, 0, 1, 0][f]
        for sgn in (-1, 1):
            tip_y = by - 14 + ang * 6
            s.poly([(16 + sgn * 4, by - 13), (16 + sgn * 15, tip_y - 2), (16 + sgn * 14, tip_y + 3),
                    (16 + sgn * 5, by - 5)], "wing", tex="feather", grad=0.25)
    s.ell(16, by - 9, 7.4 + fluff + b * 0.2, 8.6 + b * 0.3, "feather", tex="feather")
    s.mark(16, by - 6, 4.4, 4.6, "chest")
    for x, y in ((14, -8), (17, -8), (15, -5), (18, -5), (13, -5), (16, -3)):
        s.px(x, by + y, "feather", 2)
        s.px(x + 1, by + y + 1, "feather", 2)
    if not flap:
        for sgn in (-1, 1):
            s.ell(16 + sgn * 6.5, by - 8, 2.6, 5.6, "wing", tex="feather", crease=True,
                  rot=sgn * -10)
    # ear tufts and facial discs
    s.poly([(10, by - 15), (9.5, by - 21), (13.5, by - 16.5)], "feather", grad=0.2)
    s.poly([(18.5, by - 16.5), (22.5, by - 21), (22, by - 15)], "feather", crease=True)
    for ex in (13, 19):
        s.ell(ex, by - 14, 3.2, 3.0, "face", lift=0.1, crease=True)
    for ex in (13, 19):
        if sleep or (row == "idle" and f == 3):
            s.eye(ex - 1, by - 15, 2, closed=True, role="face")
        elif row == "interact" and f in (1, 2):
            s.eye(ex - 1, by - 15, happy=True, role="face")
        else:
            s.ell(ex, by - 14, 2.0, 2.0, "iris", lift=0.15)
            s.eye(ex - 1, by - 15, 2)
    s.poly([(15, by - 13), (17, by - 13), (16, by - 10.5)], "beak")
    if row == "interact" and f in (1, 2):
        s.heart(25, 2 + f)
