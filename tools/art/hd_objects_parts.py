"""Compound shapes shared by the HD object generators.

Trunks, fruit, flower heads, shingle roofs, windows, doors, stonework and
grass blades, all drawn with the tone-space ``Sprite`` of hd_objects_kit so
every object shares the same light (top-left) and outline rules.
"""

from __future__ import annotations

import math
import random

from hd_objects_kit import KEEP, NO_OUTLINE, Sprite, lit, tone_for


def trunk(s: Sprite, cx: int, top: int, bottom: int, w: int, seed: int,
          ramp: str = "bark", flare: int = 3, knots: tuple = ()) -> None:
    """Upright trunk with bark grooves, a root flare and a contact shade."""
    x0 = cx - w // 2
    s.cyl_v(x0, top, w, bottom - top, ramp)
    for k in range(flare + 2):
        y = bottom - flare - 2 + k
        grow = (k * flare) // (flare + 1)
        s.cyl_v(x0 - grow, y, w + 2 * grow, 1, ramp)
    s.bark_lines(x0, top, w, bottom - top - 1, seed, ramp)
    for kx, ky in knots:
        s.knot(kx, ky, ramp)
    s.hline(x0 - flare + 1, x0 + w + flare - 2, bottom - 1, ramp, 4)


def shade_under(s: Sprite, x0: int, x1: int, y0: int, y1: int, ramp: str) -> None:
    """Shade cast by a canopy on the top of the trunk below it."""
    for y in range(y0, y1):
        for x in range(x0, x1):
            if s.is_ramp(x, y, ramp):
                s.shift(x, y, 2 if y < y0 + (y1 - y0) // 2 else 1, hi=4)


def apple(s: Sprite, x: int, y: int, ramp: str = "red") -> None:
    """A 4x4 round fruit with a highlight and a stalk."""
    s.rect(x, y + 1, 4, 2, ramp, 2, KEEP)
    s.rect(x + 1, y, 2, 4, ramp, 2, KEEP)
    s.put(x + 1, y + 1, ramp, 0, KEEP)
    s.put(x + 2, y + 3, ramp, 3, KEEP)
    s.put(x + 3, y + 2, ramp, 3, KEEP)
    s.put(x + 2, y - 1, "bark", 3, KEEP)


def berry_cluster(s: Sprite, x: int, y: int, ramp: str) -> None:
    """Three berries in a little triangle (2x2 each)."""
    for bx, by in ((x, y), (x + 2, y + 1), (x, y + 2)):
        s.rect(bx, by, 2, 2, ramp, 2, KEEP)
        s.put(bx, by, ramp, 0, KEEP)
        s.put(bx + 1, by + 1, ramp, 3, KEEP)


def flower_head(s: Sprite, x: int, y: int, ramp: str, centre: str = "yellow",
                big: bool = False) -> None:
    """Small top-down flower: four lit petals around a centre (centre x,y)."""
    if big:
        for dx, dy in ((-2, -1), (1, -2), (2, 1), (-1, 2)):
            s.rect(x + dx - (dx < 0), y + dy - (dy < 0), 2, 2, ramp, 1, KEEP)
        s.rect(x - 1, y - 1, 2, 2, ramp, 2, KEEP)
        s.put(x - 2, y - 2, ramp, 0, KEEP)
        s.put(x + 2, y + 2, ramp, 3, KEEP)
        s.put(x - 1, y - 1, centre, 1, KEEP)
        s.put(x, y - 1, centre, 2, KEEP)
        s.put(x - 1, y, centre, 2, KEEP)
        s.put(x, y, centre, 3, KEEP)
    else:
        for dx, dy, t in ((0, -1, 0), (-1, 0, 1), (1, 0, 2), (0, 1, 3)):
            s.put(x + dx, y + dy, ramp, t, KEEP)
        s.put(x, y, centre, 2, KEEP)


def blade(s: Sprite, x: float, base: int, height: int, lean: float, width: int, ramp: str,
          tone_lo: int, tone_hi: int, curve: float = 1.6) -> None:
    """A grass blade or stem: tapers to a point and bends with ``lean``."""
    for k in range(height):
        t = k / max(1, height - 1)
        xx = x + lean * (t ** curve) * height * 0.35
        w = max(1, round(width * (1 - t * 0.75)))
        tone = round(tone_lo + (tone_hi - tone_lo) * t)
        for i in range(w):
            s.put(round(xx) + i, base - k, ramp, tone if i == 0 else min(4, tone + 1))


def mask_poly(w: int, h: int, pts: list[tuple[float, float]]) -> set[tuple[int, int]]:
    tmp = Sprite(w, h)
    tmp.poly(pts, "stone", 2)
    return {(x, y) for y in range(h) for x in range(w) if tmp.ramp[y][x]}


def shingles(s: Sprite, area: set[tuple[int, int]], ramp: str, y0: int, row_h: int = 5,
             sw: int = 7, seed: int = 0, cx: float | None = None, right_dark: float = 0.7) -> None:
    """Fill an area with rows of offset shingles: a lit lower lip on each
    shingle, the shadow line under the row above, darker towards the right."""
    rng = random.Random(seed)
    xs = [p[0] for p in area]
    x_min, x_max = min(xs), max(xs)
    width = max(1, x_max - x_min)
    lighter: dict[tuple[int, int], int] = {}
    for x, y in area:
        row = (y - y0) // row_h
        ly = (y - y0) % row_h
        off = (row % 2) * (sw // 2)
        col = (x + off) // sw
        lx = (x + off) % sw
        key = (row, col)
        if key not in lighter:
            lighter[key] = rng.choice((0, 0, 0, -1, 1))
        rel = (x - x_min) / width
        bias = 1 if rel > right_dark else 0
        if ly == row_h - 1:
            t = 1
        elif ly == 0:
            t = 4
        elif lx == 0:
            t = 3
        else:
            t = 2 + lighter[key]
            if lx == 1 and ly == 1:
                t -= 1
        s.put(x, y, ramp, max(0, min(4, t + bias)))


def window(s: Sprite, x: int, y: int, w: int, h: int, frame: str = "plank",
           glass: str = "glass", cross: bool = True, sill: bool = True, warm: bool = False) -> None:
    """Framed window: lit frame, glass with a diagonal glint, mullions, sill."""
    s.rect(x, y, w, h, frame, 3)
    s.hline(x, x + w - 1, y, frame, 1)
    s.vline(x, y, y + h - 1, frame, 2)
    gx, gy, gw, gh = x + 2, y + 2, w - 4, h - 4
    for yy in range(gy, gy + gh):
        for xx in range(gx, gx + gw):
            t = 2 if (yy - gy) > gh * 0.45 else 1
            if warm:
                t = 1 if (yy - gy) < gh * 0.5 else 2
            s.put(xx, yy, "lamp" if warm else glass, t)
    s.hline(gx, gx + gw - 1, gy, "lamp" if warm else glass, 3)       # shade under lintel
    for k in range(min(gw, gh) // 2 + 1):                          # glint
        s.put(gx + 1 + k, gy + gh - 2 - k, "lamp" if warm else glass, 0, KEEP)
        s.put(gx + 2 + k, gy + gh - 2 - k, "lamp" if warm else glass, 0, KEEP)
    if cross:
        s.vline(x + w // 2, gy, gy + gh - 1, frame, 3)
        s.hline(gx, gx + gw - 1, y + h // 2, frame, 3)
    if sill:
        s.hline(x - 1, x + w, y + h, frame, 1)
        s.hline(x - 1, x + w, y + h + 1, frame, 3)


def stone_blocks(s: Sprite, area: set[tuple[int, int]], ramp: str = "stone", y0: int = 0,
                 row_h: int = 5, bw: int = 8, seed: int = 0, base: int = 2) -> None:
    """Coursed stonework: rounded blocks with lit tops and dark mortar."""
    rng = random.Random(seed)
    var: dict[tuple[int, int], int] = {}
    for x, y in area:
        row = (y - y0) // row_h
        ly = (y - y0) % row_h
        off = (row % 2) * (bw // 2) + (row * 3) % 2
        col = (x + off) // bw
        lx = (x + off) % bw
        key = (row, col)
        if key not in var:
            var[key] = rng.choice((0, 0, -1, 1))
        if ly == row_h - 1 or lx == bw - 1:
            t = 4
        elif ly == 0:
            t = base - 1
        elif ly == row_h - 2 or lx == bw - 2:
            t = base + 1
        else:
            t = base + var[key]
        s.put(x, y, ramp, max(0, min(4, t)))


def crack(s: Sprite, x: int, y: int, pts: list[tuple[int, int]], ramp: str = "stone") -> None:
    """A crack polyline in deep shade with a lit lower lip."""
    px, py = x, y
    for dx, dy in pts:
        nx, ny = px + dx, py + dy
        steps = max(abs(dx), abs(dy))
        for i in range(steps + 1):
            cx = round(px + dx * i / steps)
            cy = round(py + dy * i / steps)
            if s.is_ramp(cx, cy, ramp):
                s.put(cx, cy, ramp, 4)
                if s.is_ramp(cx, cy + 1, ramp) and s.tone[cy + 1][cx] < 4:
                    s.put(cx, cy + 1, ramp, max(0, s.tone[cy + 1][cx] - 1))
        px, py = nx, ny


def moss(s: Sprite, cx: float, cy: float, rx: float, ry: float, on: str, seed: int) -> None:
    """A lumpy moss cap that only grows on pixels of material ``on``."""
    rng = random.Random(seed)
    lumps = [(cx, cy, rx, ry)] + [(cx + rng.uniform(-rx, rx) * 0.8, cy + rng.uniform(-ry, ry) * 0.5,
                                   rx * 0.4, ry * 0.7) for _ in range(3)]
    for lx, ly, lrx, lry in lumps:
        for x, y, dx, dy in s.ellipse_px(lx, ly, lrx, lry):
            if s.is_ramp(x, y, on) or s.is_ramp(x, y, "leaf"):
                s.put(x, y, "leaf", tone_for(lit(dx, dy - 0.4, 0.8), 0.05))


def ground_petals(s: Sprite, pts: list[tuple[int, int]], ramp: str) -> None:
    for x, y in pts:
        s.put(x, y, ramp, 1, KEEP | NO_OUTLINE)
        s.put(x + 1, y, ramp, 2, KEEP | NO_OUTLINE)


def round_floor(s: Sprite, cx: float, cy: float, rx: float, ry: float, ramp: str,
                rim: int = 3) -> None:
    """A low round disc (plinth, floor): lit top, shaded rim face below."""
    s.ellipse(cx, cy + rim, rx, ry, ramp, 3)
    for x, y, dx, dy in s.ellipse_px(cx, cy + rim, rx, ry):
        if dx > 0.55:
            s.put(x, y, ramp, 4)
    s.ellipse(cx, cy, rx, ry, ramp, 1)
    for x, y, dx, dy in s.ellipse_px(cx, cy, rx, ry):
        if dx * 0.6 + dy * 0.8 > 0.55:
            s.put(x, y, ramp, 2)
        elif dx * 0.6 + dy * 0.8 < -0.75:
            s.put(x, y, ramp, 0)


def cone_shade(dx: float, up: float = 0.35) -> int:
    """Tone for a point on an upright cone / tapered tower at -1..1 across."""
    dx = max(-1.0, min(1.0, dx))
    return tone_for(lit(dx, -up, math.sqrt(max(0.0, 1 - dx * dx))))
