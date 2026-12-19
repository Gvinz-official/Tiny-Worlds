"""HD ground animals (32x32 frames): frog, rabbit, squirrel.

Facing right; feet rest on texel row 30 (outline row 31). Rows: idle
(breathing + blink), move (hop/run cycle with squash and stretch), sleep
(curled, slow breathing), interact (happy hop with a heart).
"""

from __future__ import annotations

from hd_creatures_kit import Sprite


def breath(row: str, f: int) -> float:
    """Tiny chest swell for idle / sleep."""
    if row == "idle":
        return [0.0, 0.3, 0.5, 0.3][f]
    if row == "sleep":
        return [0.0, 0.3, 0.6, 0.3][f]
    return 0.0


# --- frog ------------------------------------------------------------------------

FROG_MATS = {"skin": "frog_green", "belly": "frog_belly", "cheek": "pink", "spot": "frog_green",
             "sclera": "belly"}
FROG_RARE = {"skin": "coral", "belly": "cream_fur", "spot": "coral", "cheek": "yellow"}


def frog(s: Sprite, row: str, f: int) -> None:
    lift = {"idle": [0, 0, 0, 0], "move": [0, 4, 6, 1], "sleep": [0, 0, 0, 0],
            "interact": [0, 5, 7, 2]}[row][f]
    squash = {"move": [1, -1, -1, 1], "interact": [1, -1, -1, 1]}.get(row, [0, 0, 0, 0])[f]
    air = lift >= 4
    sleep = row == "sleep"
    b = breath(row, f)
    by = 25 - lift + (1 if sleep else 0)
    # back leg (folded thigh, or stretched out behind while airborne)
    if air:
        s.capsule(9, by + 1, 3, by + 4, 2.6, 1.8, "skin", crease=False)
        s.ell(3, by + 5, 2.4, 1.2, "skin")
    # body: a soft squat dome
    rx = 10.0 + squash * 0.8 + b * 0.4
    ry = (6.4 if not sleep else 5.6) - squash * 0.7 + b * 0.5
    s.ell(15, by - 1, rx, ry, "skin", tex="soft")
    s.mark(18, by + 2.5, 6.5, 3.2, "belly", lift=0.15)          # pale belly/throat
    throat = row == "idle" and f in (1, 2)
    if throat:
        s.ell(21, by + 1.5, 3.6 + (f - 1) * 0.6, 2.4, "belly", lift=0.2)
    # back spots
    for sx, sy, r in ((10, -4, 1.5), (14, -5.5, 1.1), (8, -1, 1.0)):
        s.mark(sx, by + sy, r + 0.4, r, "spot", lift=-0.55)
    if not air:
        s.ell(8.5, by + 2.5, 4.6, 3.4, "skin", tex="soft", crease=True)   # thigh
        s.ell(10, by + 5.2, 3.4, 1.2, "skin", lift=-0.1)                 # foot
    # front leg
    fx = 21 if not air else 22
    s.capsule(fx, by + 2, fx + (1 if not air else 2), by + 5 - (1 if air else 0), 1.4, 1.2,
              "skin", crease=True)
    s.ell(fx + 1.5, by + 5.5 - (1 if air else 0), 1.8, 0.9, "skin", lift=0.1)
    # eye bumps on top of the head
    ey = by - 6 + (1 if sleep else 0)
    s.ell(14.5, ey, 3.4, 3.2, "skin", crease=True)
    s.ell(20.5, ey - 0.5, 3.6, 3.4, "skin", crease=True)
    blink = row == "idle" and f == 3
    for ex in (14, 20):
        if sleep or blink:
            s.eye(ex - 1, ey - 1, 2, closed=True, role="skin")
        elif row == "interact" and f in (1, 2):
            s.eye(ex - 1, ey - 1, happy=True, role="skin")
        else:
            s.ell(ex + 0.5, ey + 0.2, 2.2, 2.3, "sclera", lift=0.25)
            s.eye(ex, ey - 1, 2)
    # wide smile and blush
    if not sleep:
        s.line([(20, by + 0), (21, by + 1), (22, by + 1), (23, by + 1), (24, by + 0)], "skin", 4)
        s.px(23, by - 2, "cheek", 1)
        s.px(24, by - 2, "cheek", 1)
    else:
        s.line([(21, by + 0), (22, by + 1), (23, by + 1)], "skin", 4)
    if row == "interact" and f in (1, 2, 3):
        s.heart(26, 3 + (2 - f) if f < 3 else 2)


# --- rabbit ----------------------------------------------------------------------

RABBIT_MATS = {"fur": "cream_fur", "belly": "belly", "inner": "pink", "nose": "pink"}
RABBIT_RARE = {"fur": "brown_fur", "belly": "sand"}


def rabbit(s: Sprite, row: str, f: int) -> None:
    if row == "sleep":
        # Curled into a round loaf: head up and resting, ears flat on the back.
        b = breath(row, f)
        s.ell(6.5, 25.5, 2.8, 2.6, "belly", tex="fur")                  # tail puff
        s.ell(13.5, 25 - b * 0.3, 7.6, 5.6 + b * 0.5, "fur", tex="fur")  # round body
        s.ell(9.5, 27, 4.2, 3.0, "fur", tex="fur", crease=True)         # haunch
        s.mark(16, 29, 5, 1.6, "belly")
        s.ell(23, 21.5, 4.8, 4.4, "fur", tex="fur", crease=True)        # head, raised
        s.ell(21, 28.8, 2.4, 1.1, "fur", crease=True)                   # tucked paw
        s.mark(26, 23.4, 2.2, 1.6, "belly")                             # muzzle
        s.capsule(21, 18.4, 11, 19.2 - b * 0.4, 1.8, 1.2, "fur", crease=True, lift=-0.25)  # far ear
        s.capsule(22, 19.6, 12.5, 21.2 - b * 0.4, 1.9, 1.3, "fur", crease=True)  # near ear
        s.capsule(21, 19.6, 13.5, 20.9 - b * 0.4, 0.8, 0.6, "inner")
        s.eye(24, 21, 2, closed=True, role="fur")
        s.px(27.5, 22, "nose", 1)
        s.px(25, 23, "inner", 0)                                         # blush
        return
    hop = {"idle": [0, 0, 0, 0], "move": [0, 3, 5, 2], "interact": [0, 4, 5, 1]}[row][f]
    stretch = row == "move" and f in (1, 2)
    by = 25 - hop
    b = breath(row, f)
    # tail puff
    s.ell(5.5, by - 1, 2.8, 2.6, "belly", tex="fur")
    # haunch + body
    if stretch:
        s.ell(14, by - 0.5, 9.5, 5.0, "fur", tex="fur", rot=-8)
    else:
        s.ell(13.5, by, 8.5 + b * 0.3, 6.2 + b * 0.4, "fur", tex="fur")
    s.mark(17, by + 3.5, 6, 2.8, "belly")
    # hind leg
    if stretch:
        s.capsule(9, by + 2, 3, by + 4, 2.2, 1.4, "fur", crease=True)
    else:
        s.ell(10, by + 3, 4.5, 3.2, "fur", tex="fur", crease=True)
        s.ell(11, by + 5.4, 3.8, 1.1, "fur", lift=-0.1)
    # front paws
    px_ = 20 if not stretch else 22
    s.capsule(px_, by + 2, px_ + (2 if stretch else 0), by + 5, 1.4, 1.2, "fur", crease=True)
    # head
    hx, hy = 22.5, by - 5.5
    tilt = row == "interact" and f in (1, 2)
    # ears (far ear first, flops on blink frame)
    flop = row == "idle" and f == 2
    s.capsule(22.5, hy - 3, 24 - (3 if flop else 0), hy - 12 + (3 if flop else 0), 1.8, 1.6, "fur",
              lift=-0.2)
    s.capsule(19.5, hy - 2, 17, hy - 12 - (1 if tilt else 0), 2.0, 1.8, "fur", tex="soft",
              crease=True)
    s.capsule(19.2, hy - 3.5, 17.2, hy - 10.5 - (1 if tilt else 0), 0.7, 0.8, "inner", lift=0.2)
    s.ell(hx, hy, 5.4, 4.8, "fur", tex="fur", crease=True)
    s.mark(hx + 3.5, hy + 2.5, 2.4, 1.8, "belly")                     # muzzle
    if row == "interact" and f in (1, 2):
        s.eye(23, hy - 2, happy=True, role="fur")
    elif row == "idle" and f == 3:
        s.hline(23, 24, hy, "fur", 4)
    else:
        s.eye(23, hy - 2, 2)
    s.px(27, hy + 1, "nose", 1)
    s.px(27, hy + 2, "nose", 2)
    s.px(25, hy + 2, "inner", 0)                                     # blush
    if row == "interact" and f in (1, 2):
        s.heart(27, 4 + f)


# --- squirrel --------------------------------------------------------------------

SQUIRREL_MATS = {"fur": "orange_fur", "belly": "belly", "tail": "orange_fur",
                 "nut": "gold", "cap": "wood", "inner": "pink"}
SQUIRREL_RARE = {"fur": "silver", "tail": "silver", "belly": "moon"}


def squirrel_tail(s: Sprite, x: float, y: float, sway: float, curl: bool = False) -> None:
    """Big bushy S-shaped tail, base at (x, y)."""
    s.ell(x - 3 + sway * 0.3, y - 5, 4.6, 6.4, "tail", tex="fur", rot=-12)
    s.ell(x - 3.5 + sway, y - 13, 5.0, 4.8, "tail", tex="fur", crease=True)
    s.ell(x - 1 + sway * 1.3, y - 16, 3.0, 2.6, "tail", tex="fur", crease=True)
    s.mark(x - 5 + sway, y - 15, 2.4, 2.4, "belly", lift=0.1)     # pale tail tip


def squirrel(s: Sprite, row: str, f: int) -> None:
    if row == "sleep":
        b = breath(row, f)
        s.ell(17, 25.5 - b * 0.3, 8.5, 5.5 + b * 0.5, "fur", tex="fur")
        s.ell(23, 24.5, 4.6, 4.2, "fur", tex="fur", crease=True)
        s.capsule(21, 21, 20, 18.5, 1.4, 0.9, "fur", crease=True)       # ear
        s.eye(22, 23, 2, closed=True, role="fur")
        s.px(27, 25, "inner", 2)
        s.ell(12, 22.5, 7.5, 6.2, "tail", tex="fur", crease=True, rot=-10)  # tail wrapped over
        s.ell(17, 19.5, 4.2, 3.0, "tail", tex="fur", crease=True)
        s.mark(19, 19, 2.4, 2.0, "belly", lift=0.1)
        return
    lift = {"idle": [0, 0, 0, 0], "move": [0, 3, 4, 1], "interact": [0, 1, 1, 0]}[row][f]
    sway = {"idle": [0, 1, 2, 1], "move": [2, 0, -1, 0], "interact": [0, 1, 0, 1]}[row][f]
    b = breath(row, f)
    by = 25 - lift
    run = row == "move" and f in (1, 2)
    squirrel_tail(s, 11, by + 3, sway)
    s.ell(16, by - 1, 5.6 + b * 0.2, 6.2 + b * 0.3, "fur", tex="fur", rot=-15 if run else -5)
    s.mark(18.5, by, 3.0, 4.4, "belly", rot=-10)
    # haunch and big hind foot
    if run:
        s.capsule(13, by + 3, 8, by + 4, 2.4, 1.4, "fur", crease=True)
    else:
        s.ell(13.5, by + 2.5, 4.0, 3.6, "fur", tex="fur", crease=True)
        s.ell(16, by + 5.2, 3.6, 1.1, "fur", lift=-0.05)
    # head
    hx, hy = 21.5, by - 9
    s.capsule(19.5, hy - 3, 19, hy - 7.5, 1.7, 1.0, "fur", crease=True)        # ear + tuft
    s.capsule(19.6, hy - 4, 19.3, hy - 6, 0.5, 0.5, "inner", lift=0.1)
    s.ell(hx, hy, 4.8, 4.4, "fur", tex="fur", crease=True)
    s.mark(hx + 2.5, hy + 2.6, 2.6, 1.8, "belly")
    happy = row == "interact" and f in (1, 2)
    if happy:
        s.eye(22, hy - 2, happy=True)
    elif row == "idle" and f == 3:
        s.eye(22, hy - 2, 2, closed=True)
    else:
        s.eye(22, hy - 2, 2)
    s.px(26, hy + 1, "inner", 3)
    s.px(24, hy + 2, "inner", 0)
    # front paws (holding an acorn on interact)
    if row == "interact":
        s.ell(23.5, by - 2.5, 2.2, 2.6, "nut", lift=0.1)
        s.ell(23.5, by - 4.5, 2.4, 1.2, "cap", tex="soft")
        s.px(23, by - 6, "cap", 3)
        s.ell(21.5, by - 2, 1.6, 1.3, "fur", crease=True)
    else:
        s.capsule(20.5, by - 3, 22.5 + (1 if run else 0), by + (0 if run else -1), 1.3, 1.1, "fur",
                  crease=True)
    if happy:
        s.heart(26, 3 + f)


# --- snail -----------------------------------------------------------------------

SNAIL_MATS = {"skin": "snail_skin", "shell": "wood", "eyeball": "snail_skin"}
SNAIL_RARE = {"shell": "violet", "skin": "mint", "eyeball": "mint"}

SPIRAL = [(15, 21), (14, 21), (13, 20), (13, 19), (14, 18), (16, 18), (17, 19), (18, 20),
          (18, 22), (17, 24), (15, 25), (13, 25), (11, 24), (10, 22), (10, 20), (10, 19)]


def snail(s: Sprite, row: str, f: int) -> None:
    stretch = {"move": [0, 1, 2, 1]}.get(row, [0, 0, 0, 0])[f]
    hide = row == "sleep"
    b = breath(row, f)
    # foot
    s.capsule(6, 29, 22 + stretch, 29, 1.8, 2.2, "skin", tex="soft")
    if not hide:
        nod = {"idle": [0, 0, 1, 0], "interact": [0, -1, -2, -1]}.get(row, [0, 0, 0, 0])[f]
        hx = 24 + stretch
        s.capsule(hx - 1, 28, hx, 23 + nod, 2.6, 2.4, "skin", tex="soft")
        for ex, ey, tip in ((hx - 0.5, 23 + nod, (hx - 2, 16 + nod)),
                            (hx + 1, 23 + nod, (hx + 3, 17 + nod - (1 if f % 2 else 0)))):
            s.capsule(ex, ey, tip[0], tip[1], 0.8, 0.7, "skin", crease=True)
            s.ell(tip[0], tip[1], 1.4, 1.4, "eyeball", lift=0.15)
            s.color(round(tip[0]), round(tip[1]), "hd_cr_eye")
        if row == "interact" and f in (1, 2):
            s.line([(hx, 26 + nod), (hx + 1, 27 + nod), (hx + 2, 26 + nod)], "skin", 4)
            s.heart(27, 6 + f)
        else:
            s.px(hx + 1, 26 + nod, "skin", 4)
    # shell (drawn last so it sits in front of the foot)
    s.ell(14, 21.5 - b * 0.3, 7.6, 7.4, "shell", tex="soft", crease=True)
    s.line(SPIRAL, "shell", 3)
    s.px(14, 21, "shell", 0)
    s.px(11, 17, "shell", 0)
    s.px(12, 16, "shell", 0)


# --- hedgehog --------------------------------------------------------------------

HEDGEHOG_MATS = {"spines": "dark_brown", "face": "sand", "nose": "ink", "inner": "pink"}
HEDGEHOG_RARE = {"spines": "cream_fur", "face": "belly", "nose": "pink"}


def spikes(s: Sprite, cx: float, cy: float, rx: float, ry: float, a0: float, a1: float,
           n: int) -> None:
    """Little spine triangles around the top of a dome, from angle a0 to a1 (deg)."""
    import math
    for i in range(n):
        a = math.radians(a0 + (a1 - a0) * i / max(1, n - 1))
        bx, by = cx + math.cos(a) * rx * 0.86, cy + math.sin(a) * ry * 0.86
        tx, ty = cx + math.cos(a - 0.35) * (rx + 2.6), cy + math.sin(a - 0.35) * (ry + 2.6)
        s.capsule(bx, by, tx, ty, 1.3, 0.3, "spines", lift=-0.05)


def hedgehog(s: Sprite, row: str, f: int) -> None:
    b = breath(row, f)
    if row == "sleep":
        spikes(s, 16, 24, 8.5, 6.5, 170, 370, 12)
        s.ell(16, 24 - b * 0.3, 9.0, 6.6 + b * 0.4, "spines", tex="fur")
        s.ell(19, 28, 5.0, 2.4, "face", crease=True)
        s.eye(19, 26, 2, closed=True, role="face")
        s.px(23, 28, "nose", 1)
        for x, y in ((10, 20), (14, 19), (18, 20), (12, 24), (16, 23)):
            s.px(x, y, "spines", 0)
        return
    lift = {"move": [0, 1, 0, 1]}.get(row, [0, 0, 0, 0])[f]
    by = 25 - lift
    step = {"move": [1, 0, -1, 0]}.get(row, [0, 0, 0, 0])[f]
    for lx, ph in ((10, 1), (19, -1)):
        s.ell(lx + step * ph, 29.5, 1.8, 1.2, "face", lift=-0.2)
    spikes(s, 14, by - 1, 9.0, 6.6, 150, 330, 10)
    s.ell(14, by - 1, 9.4, 6.4 + b * 0.3, "spines", tex="fur")
    for x, y in ((8, -5), (12, -6), (16, -5), (10, -2), (14, -3), (18, -2), (7, 1)):
        s.px(x, by + y, "spines", 0)
        s.px(x + 1, by + y + 1, "spines", 3)
    # face
    sniff = row == "idle" and f in (1, 2)
    s.ell(22, by + 1.5, 5.2, 4.2, "face", tex="soft", crease=True)
    s.ell(26.5 + (0.5 if sniff else 0), by + 2.5, 2.6, 1.8, "face", crease=True)
    s.px(28 + (1 if sniff else 0), by + 2, "nose", 0)
    s.px(29 + (1 if sniff else 0), by + 2, "nose", 1)
    s.px(29 + (1 if sniff else 0), by + 3, "nose", 2)
    s.ell(19.5, by - 2, 1.4, 1.2, "face", crease=True)                # ear
    if row == "interact" and f in (1, 2):
        s.eye(22, by - 0, happy=True, role="face")
        s.heart(25, 5 + f)
    elif row == "idle" and f == 3:
        s.eye(22, by - 0, 2, closed=True, role="face")
    else:
        s.eye(23, by - 1, 2)
    s.px(24, by + 3, "inner", 0)


# --- vole ------------------------------------------------------------------------

VOLE_MATS = {"fur": "brown_fur", "belly": "belly", "inner": "pink", "seed": "gold"}
VOLE_RARE = {"fur": "silver", "belly": "moon"}


def vole(s: Sprite, row: str, f: int) -> None:
    b = breath(row, f)
    if row == "sleep":
        s.capsule(9, 29, 18, 30, 0.7, 0.7, "inner")                       # tail around
        s.ell(15, 26 - b * 0.3, 7.0, 4.4 + b * 0.4, "fur", tex="fur")
        s.mark(16, 29, 5, 1.6, "belly")
        s.ell(20, 26, 3.8, 3.4, "fur", tex="fur", crease=True)
        s.ell(18, 22.5, 1.9, 1.7, "fur", crease=True)
        s.mark(18, 22.6, 0.9, 0.8, "inner")
        s.eye(19, 24, 2, closed=True)
        s.px(23, 27, "inner", 1)
        return
    lift = {"move": [0, 1, 2, 1]}.get(row, [0, 0, 0, 0])[f]
    by = 27 - lift
    step = {"move": [1, 0, -1, 0]}.get(row, [0, 0, 0, 0])[f]
    s.capsule(9, by + 1, 3, by + 2 + (step if row == "move" else 0), 0.8, 0.6, "inner")  # tail
    for lx, ph in ((12, 1), (19, -1)):
        s.ell(lx + step * ph, 30, 1.6, 0.9, "inner", lift=-0.1)
    s.ell(14, by - 0.5, 6.8 + b * 0.2, 4.4 + b * 0.3, "fur", tex="fur")
    s.mark(16, by + 2.6, 5, 1.8, "belly")
    nib = row == "interact" and f in (1, 2)
    hx, hy = 20.5, by - 2 + (1 if nib else 0)
    s.ell(hx, hy, 4.2, 3.6, "fur", tex="fur", crease=True)
    s.ell(hx + 3.2, hy + 1, 1.8, 1.5, "fur", crease=True)              # snout
    s.ell(18.5, hy - 3.6, 2.2, 2.0, "fur", crease=True)                # round ear
    s.mark(18.6, hy - 3.4, 1.0, 1.0, "inner")
    if nib:
        s.eye(20, hy - 2, happy=True)
        s.ell(25, hy + 2.5, 1.4, 1.4, "seed", lift=0.1)
        s.heart(25, 7 + f)
    elif row == "idle" and f == 3:
        s.eye(20, hy - 2, 2, closed=True)
    else:
        s.eye(21, hy - 2, 2)
    s.px(25, hy + 0, "inner", 2)
    s.px(23, hy + 2, "inner", 0)


# --- turtle ----------------------------------------------------------------------

TURTLE_MATS = {"shell": "shell_green", "skin": "leaf_skin", "rim": "sand"}
TURTLE_RARE = {"shell": "gold", "rim": "wood", "skin": "cream_fur"}

PLATES = [(15, 18), (10, 21), (20, 21), (15, 24), (9, 26), (21, 26)]


def turtle(s: Sprite, row: str, f: int) -> None:
    step = {"move": [1, 0, -1, 0]}.get(row, [0, 0, 0, 0])[f]
    hide = row == "sleep"
    b = breath(row, f)
    for lx, ph in ((8, 1), (20, -1)):                                   # back legs
        if not hide:
            s.ell(lx + step * ph + 1, 29, 2.4, 1.8, "skin", lift=-0.2)
    if not hide:
        nod = {"idle": [0, 0, 1, 0], "interact": [0, -2, -3, -1]}.get(row, [0, 0, 0, 0])[f]
        s.capsule(22, 26, 26, 23 + nod, 2.4, 2.6, "skin", tex="soft")
        s.ell(27, 22.5 + nod, 3.4, 3.0, "skin", tex="soft", crease=True)
        if row == "interact" and f in (1, 2):
            s.eye(27, 21 + nod, happy=True, role="skin")
            s.heart(26, 6 + f)
        elif row == "idle" and f == 3:
            s.eye(27, 20 + nod, 2, closed=True, role="skin")
        else:
            s.eye(28, 20 + nod, 2)
        s.line([(28, 24 + nod), (29, 24 + nod)], "skin", 3)
        s.capsule(5, 27, 3, 28, 1.0, 0.6, "skin")                       # tail
    # shell
    s.ell(15, 26.5, 10.5, 2.6, "rim", crease=False)
    s.ell(15, 22.5 - b * 0.3, 9.6, 7.0 + b * 0.3, "shell", tex="soft", crease=True)
    for px_, py_ in PLATES:
        s.mark(px_, py_ - b * 0.3, 2.4, 1.8, "shell", lift=0.25)
    s.hline(6, 24, 27, "rim", 3)
    for lx, ph in ((11, -1), (23, 1)):                                  # front legs
        if not hide:
            s.ell(lx + step * ph, 29.5, 2.6, 1.6, "skin", lift=-0.1, crease=True)


# --- crab ------------------------------------------------------------------------

CRAB_MATS = {"shell": "red", "eyeball": "belly", "claw": "red"}
CRAB_RARE = {"shell": "water", "claw": "water"}


def crab(s: Sprite, row: str, f: int) -> None:
    side = {"move": [0, 1, 0, -1]}.get(row, [0, 0, 0, 0])[f]
    sleep = row == "sleep"
    up = row == "interact"
    snap = row == "interact" and f in (1, 3)
    by = 25 + (1 if sleep else 0)
    cx = 16 + side
    # legs (three per side)
    for i, dx in enumerate((4, 6, 8)):
        kick = (1 if (i + f) % 2 else 0) if row == "move" else 0
        for sgn in (-1, 1):
            s.capsule(cx + sgn * dx, by + 1, cx + sgn * (dx + 3), 30 - kick, 0.9, 0.7, "shell",
                      lift=-0.15)
    # eye stalks
    if not sleep:
        for ex in (-3, 3):
            s.capsule(cx + ex, by - 3, cx + ex, by - 8, 0.8, 0.8, "shell", lift=0.1)
    # arms and claws
    for sgn in (-1, 1):
        ay = by - (8 if up else 4) - (1 if snap else 0)
        ax = cx + sgn * (11 if not sleep else 9)
        s.capsule(cx + sgn * 6, by, ax, ay + 2, 1.3, 1.2, "claw")
        s.ell(ax, ay, 3.4, 3.0, "claw", tex="soft", crease=True)
        if not snap:
            s.erase(ax + sgn * 1.5, ay - 2.2, 1.5, 1.4)                   # open pincer
    # body
    s.ell(cx, by, 9.0, 5.4, "shell", tex="soft", crease=True)
    s.mark(cx - 1, by - 2.5, 6.0, 2.0, "shell", lift=0.2)
    for x in (-5, 0, 5):
        s.px(cx + x, by - 1, "shell", 0)
    if sleep:
        s.eye(cx - 4, by - 2, 2, closed=True, role="shell")
        s.eye(cx + 2, by - 2, 2, closed=True, role="shell")
        s.line([(cx - 1, by + 2), (cx, by + 2)], "shell", 4)
        return
    for ex in (-3, 3):
        s.ell(cx + ex, by - 8.5, 1.8, 1.8, "eyeball", lift=0.25)
        if up and f in (1, 2):
            s.eye(cx + ex - 1, by - 10, happy=True, role="shell")
        else:
            s.color(cx + ex, by - 9, "hd_cr_eye")
            s.color(cx + ex, by - 8, "hd_cr_eye")
    s.line([(cx - 2, by + 1), (cx - 1, by + 2), (cx, by + 2), (cx + 1, by + 1)], "shell", 4)
    s.px(cx - 5, by + 1, "shell", 0)
    s.px(cx + 5, by + 1, "shell", 0)
    if up and f in (1, 2):
        s.heart(cx + 6, 2 + f)
