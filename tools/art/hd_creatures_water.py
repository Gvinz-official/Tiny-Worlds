"""HD swimmers (32x32 frames): duck and fish, facing right.

They float at the surface: the water line is texel row 27 and the part of
the body under it is hidden; light ripples (no outline) mark the surface.
Rows: idle (bobbing, blink), move (paddling / tail beats), sleep (tucked
in), interact (duck dips its head, fish jumps out with a heart).
"""

from __future__ import annotations

from hd_creatures_kit import Sprite, ramp_name

WATER_LINE = 27


def ripple(s: Sprite, f: int, x0: int, x1: int, role: str = "ripple") -> None:
    """Broken surface line around the body, drawn as an overlay (no outline)."""
    ramp = s.ramp(role)
    for x in range(x0, x1 + 1):
        k = (x + f * 2) % 7
        if k in (0, 1, 2, 4):
            s.overlay.append((x, WATER_LINE + 1, ramp_name(ramp, 0 if k < 2 else 1)))
    for x in (x0 - 2, x0 - 1, x1 + 1, x1 + 2):
        if (x + f) % 3:
            s.overlay.append((x, WATER_LINE, ramp_name(ramp, 1)))


def sink(s: Sprite) -> None:
    """Hide everything below the water line."""
    for key in [k for k in s.cells if k[1] > WATER_LINE]:
        del s.cells[key]


# --- duck ------------------------------------------------------------------------

DUCK_MATS = {"feather": "white_feather", "wing": "white_feather", "beak": "gold",
             "ripple": "light_water", "cheek": "pink"}
DUCK_RARE = {"feather": "brown_fur", "wing": "dark_brown", "cheek": "sand"}


def duck(s: Sprite, row: str, f: int) -> None:
    sleep = row == "sleep"
    bobv = 0 if sleep else [0, 0, 1, 1][f]
    by = 23 + bobv
    paddle = row == "move"
    s.poly([(7, by - 1), (2, by - 6 - (1 if paddle and f % 2 else 0)), (4, by - 7), (9, by - 4)],
           "feather", tex="feather")                                           # tail tip
    s.ell(14, by + 1, 10.0, 5.6 + (0.3 if sleep and f == 2 else 0), "feather", tex="feather")
    s.ell(12, by, 5.6, 3.2, "wing", tex="feather", crease=True, rot=8)
    s.line([(9, by + 1), (10, by + 2), (12, by + 2)], "wing", 3)
    if sleep:
        s.ell(20, by - 4, 4.6, 4.2, "feather", tex="feather", crease=True)
        s.ell(15.5, by - 3, 2.6, 1.6, "beak", crease=True)                    # beak tucked in
        s.eye(19, by - 6, 2, closed=True, role="feather")
    else:
        dip = row == "interact" and f in (1, 2)
        hx, hy = (25, by - 1) if dip else (21 + (1 if paddle and f in (1, 2) else 0), by - 10)
        if not dip:
            s.capsule(19, by - 3, hx, hy + 2, 2.8, 2.4, "feather", tex="feather")
        s.ell(hx, hy, 4.4, 4.0, "feather", tex="feather", crease=True)
        s.ell(hx + 4.5, hy + 1.2, 2.6, 1.3, "beak", crease=True)
        s.line([(round(hx + 3), round(hy + 1)), (round(hx + 5), round(hy + 1))], "beak", 3)
        if dip:
            s.eye(round(hx - 1), round(hy - 2), happy=True, role="feather")
            s.heart(27, 4 + f)
        elif row == "idle" and f == 3:
            s.eye(round(hx), round(hy - 2), 2, closed=True, role="feather")
        else:
            s.eye(round(hx + 1), round(hy - 2), 2)
        s.px(round(hx), round(hy + 1), "cheek", 0)
    sink(s)
    ripple(s, f, 4, 25)


# --- fish ------------------------------------------------------------------------

FISH_MATS = {"scale": "coral", "belly": "yellow", "fin": "red", "ripple": "light_water"}
FISH_RARE = {"scale": "light_water", "belly": "moon", "fin": "water"}


def fish(s: Sprite, row: str, f: int) -> None:
    jump = row == "interact" and f in (1, 2)
    sleep = row == "sleep"
    by = 25 + ([0, -1, 0, 1][f] if row == "idle" else 0) - (12 if jump else 0) + (1 if sleep else 0)
    beat = [0, 1, 0, -1][f] * (2 if row == "move" else 1) if not sleep else 0
    rot = -15 if jump and f == 1 else 15 if jump else 0
    # tail fin
    s.poly([(8, by), (3, by - 4 + beat), (4, by + beat * 0.5), (3, by + 4 + beat), (8, by + 1)],
           "fin", grad=0.3)
    s.poly([(13, by - 3), (16, by - 7), (20, by - 4)], "fin", grad=0.3)        # dorsal fin
    s.ell(16, by, 8.4, 4.8, "scale", tex="soft", rot=rot, crease=True, lift=-0.15 if sleep else 0)
    s.mark(17, by + 2.6, 6, 2.0, "belly", rot=rot)
    for x, y in ((12, -1), (15, -2), (14, 1), (18, 0)):
        s.px(x, by + y, "scale", 3)
        s.px(x - 1, by + y, "scale", 0)
    s.poly([(15, by + 1), (12, by + 3), (16, by + 3)], "fin", crease=True)       # side fin
    if sleep:
        s.eye(20, by - 3, 2, closed=True, role="scale")
    elif jump:
        s.eye(20, by - 3, happy=True, role="scale")
        s.heart(26, by - 8)
    else:
        s.eye(21, by - 3, 2)
    s.line([(23, by + 1), (24, by + 1)], "scale", 4)
    if not jump:
        sink(s)
        ripple(s, f, 5, 25)
    else:
        for x, y in ((6, 28), (25, 27), (9, 26)):
            s.overlay.append((x, y + (f - 1), ramp_name(s.ramp("ripple"), 0)))
