"""Small UI icons: currencies and terrain brushes.

Outputs:
  assets/sprites/ui/currency_leaves.png / _stardust.png / _diamonds.png (outlined)
  assets/sprites/icons/brush_<id>.png  18x18 catalog icons for the Land tab
"""

from __future__ import annotations

from canvas import Canvas
from gen_sky import with_outline


def leaf() -> Canvas:
    c = Canvas(9, 9)
    for y in range(9):
        for x in range(9):
            # An ellipse tilted 45 degrees, along the / diagonal.
            u = (x + y - 8) / 1.414
            v = (x - y) / 1.414
            if (u / 2.1) ** 2 + (v / 5.2) ** 2 <= 1.0:
                c.set(x, y, "grass" if u < 0.3 else "forest")
    for i in range(2, 8):                         # midrib
        c.set(i, 8 - i, "deep_green")
    c.set(1, 7, "dark_wood")                      # stem
    c.set(0, 8, "dark_wood")
    c.set(3, 3, "light_green")
    c.set(4, 2, "light_green")
    return c


def stardust() -> Canvas:
    c = Canvas(9, 9)
    for i in range(9):
        c.set(4, i, "flower_yellow")
        c.set(i, 4, "flower_yellow")
    for x, y in [(3, 3), (5, 3), (3, 5), (5, 5)]:
        c.set(x, y, "gold")
    for i in range(3, 6):
        c.set(4, i, "white")
        c.set(i, 4, "white")
    for x, y in [(1, 1), (7, 7)]:                 # tiny sparkles
        c.set(x, y, "flower_yellow")
    return c


def diamond() -> Canvas:
    c = Canvas(9, 9)
    rows = [(2, 6), (1, 7), (0, 8), (1, 7), (2, 6), (3, 5), (4, 4)]
    for y, (x0, x1) in enumerate(rows, start=1):
        for x in range(x0, x1 + 1):
            c.set(x, y, "water" if x >= 4 else "light_water")
    c.hline(2, 6, 1, "light_water")
    c.set(3, 1, "white")
    c.set(2, 2, "white")
    for y in range(3, 8):
        if c.get_alpha(6, y):
            c.set(6, y, "deep_water")
    c.hline(0, 8, 3, "deep_water")
    c.set(1, 3, "light_water")
    return c


# --- brush icons --------------------------------------------------------------

def swatch(fill) -> Canvas:
    """A rounded 14x14 tile on an 18x18 icon, painted by fill(c, x, y)."""
    c = Canvas(18, 18)
    for y in range(2, 16):
        for x in range(2, 16):
            if (x in (2, 15)) and (y in (2, 15)):
                continue
            fill(c, x, y)
    c.outline("ui_dark")
    return c


def water_fill(c: Canvas, x: int, y: int) -> None:
    key = "deep_water" if 5 <= x <= 12 and 6 <= y <= 13 else "water"
    if y == 2:
        key = "soil"
    elif y == 3:
        key = "dark_water"
    if (x, y) in {(6, 8), (7, 8), (10, 11), (11, 11)}:
        key = "light_water"
    c.set(x, y, key)


def pond(size: int) -> Canvas:
    c = Canvas(18, 18)
    r = 4.5 if size == 2 else 6.5
    c.ellipse(9, 9.5, r + 1.2, r * 0.8 + 1.2, "grass")
    c.ellipse(9, 9.5, r, r * 0.8, "water")
    c.ellipse(9, 10.5, r - 1.6, r * 0.8 - 1.8, "deep_water")
    top = round(9.5 - r * 0.8)
    for x in range(18):
        if c.is_color(x, top, "water"):
            c.set(x, top, "soil")
    c.set(8, 10, "light_water")
    c.set(9, 10, "light_water")
    c.outline("ui_dark")
    return c


def dirt_fill(c: Canvas, x: int, y: int) -> None:
    c.set(x, y, "cream" if (x * 7 + y * 3) % 11 == 0 else ("wood" if (x + y * 5) % 13 == 0 else "sand"))


def sand_fill(c: Canvas, x: int, y: int) -> None:
    h = (x * 7 + y * 13) % 17
    c.set(x, y, "flower_pink" if h == 0 and x % 5 == 2 else ("sand" if h < 4 else "cream"))


def stone_fill(c: Canvas, x: int, y: int) -> None:
    row = y // 5
    lx = (x + (3 if row % 2 == 0 else 0)) % 6
    c.set(x, y, "stone_dark" if y % 5 == 0 or lx == 0 else ("ui_cream" if y % 5 == 1 and lx == 1 else "stone"))


def plank_fill(c: Canvas, x: int, y: int) -> None:
    board = y // 4
    lx = (x + board * 7) % 16
    key = "dark_wood" if y % 4 == 0 or lx == 0 else "wood"
    if y % 4 == 2 and lx in (2, 14):
        key = "soil_dark"
    c.set(x, y, key)


def eraser() -> Canvas:
    c = Canvas(18, 18)
    c.ellipse(9, 13.5, 7.5, 2.6, "grass")         # the patch it clears
    c.rect(3, 6, 12, 6, "flower_pink")            # rubber
    c.rect(3, 6, 5, 6, "ui_light_cream")          # paper sleeve
    c.hline(3, 14, 6, "white")
    c.hline(8, 14, 11, "flower_red")
    c.rect(7, 6, 1, 6, "ui_secondary")
    c.outline("ui_dark")
    return c


BRUSH_ICONS = {
    "water": lambda: swatch(water_fill),
    "pond_2": lambda: pond(2),
    "pond_3": lambda: pond(3),
    "path_dirt": lambda: swatch(dirt_fill),
    "path_stone": lambda: swatch(stone_fill),
    "path_wood": lambda: swatch(plank_fill),
    "sand": lambda: swatch(sand_fill),
    "eraser": eraser,
}


def main() -> None:
    for name, fn in (("leaves", leaf), ("stardust", stardust), ("diamonds", diamond)):
        print(with_outline(fn()).save(f"assets/sprites/ui/currency_{name}.png"))
    for bid, fn in BRUSH_ICONS.items():
        print(fn().save(f"assets/sprites/icons/brush_{bid}.png"))


if __name__ == "__main__":
    main()
