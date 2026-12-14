"""Bag item icons, 12x12 with an outline (14x14 files).

Outputs assets/sprites/items/<id>.png
"""

from __future__ import annotations

from canvas import Canvas
from gen_sky import with_outline


def berries() -> Canvas:
    c = Canvas(12, 12)
    for cx, cy in [(4, 7), (8, 7), (6, 9.5), (6, 5)]:
        c.ellipse(cx, cy, 2.2, 2.2, "flower_violet")
        c.set(round(cx) - 1, round(cy) - 1, "white")
    c.rect(5, 1, 2, 2, "forest")
    c.set(7, 2, "grass")
    return c


def acorn(golden: bool = False) -> Canvas:
    c = Canvas(12, 12)
    body, shade, cap = ("flower_yellow", "gold", "dark_wood") if golden else ("wood", "dark_wood", "soil")
    c.ellipse(6, 7.5, 3.6, 3.8, shade)
    c.ellipse(5.5, 7, 3.0, 3.2, body)
    c.ellipse(6, 4, 4.4, 2.0, cap)
    c.hline(3, 8, 4, "dark_wood" if not golden else "soil")
    c.rect(6, 0, 1, 2, "soil")
    c.set(4, 6, "white")
    if golden:
        c.set(9, 9, "white")
    return c


def pinecone() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 6.5, 3.4, 5.0, "dark_wood")
    for y in range(3, 11, 2):
        for x in range(4, 9, 2):
            if c.get_alpha(x, y):
                c.set(x, y, "wood")
    c.set(6, 1, "forest")
    return c


def petals() -> Canvas:
    c = Canvas(12, 12)
    for cx, cy, col in [(4, 5, "flower_pink"), (8, 5, "flower_pink"), (4, 8, "flower_pink"),
                        (8, 8, "flower_pink"), (6, 3.5, "flower_red")]:
        c.ellipse(cx, cy, 2.0, 1.8, col)
    c.ellipse(6, 6.5, 1.4, 1.4, "flower_yellow")
    return c


def wood() -> Canvas:
    c = Canvas(12, 12)
    for y0 in (3, 7):
        c.rect(1, y0, 9, 3, "dark_wood")
        c.hline(1, 9, y0, "wood")
        c.ellipse(10, y0 + 1, 1.5, 1.5, "sand")
        c.set(10, y0 + 1, "wood")
    return c


def stone() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 7, 5, 3.6, "stone_dark")
    c.ellipse(5.5, 6.3, 4.2, 2.9, "stone")
    c.set(4, 5, "white")
    c.set(7, 8, "stone_dark")
    return c


def fiber() -> Canvas:
    c = Canvas(12, 12)
    for i, x in enumerate(range(2, 10, 2)):
        for y in range(1, 11):
            c.set(x + (1 if y > 5 + i % 2 else 0), y, "grass" if y % 3 else "forest")
    c.hline(2, 10, 6, "flower_yellow")
    c.hline(2, 10, 7, "sand")
    return c


def old_coin() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 6, 4.6, 4.6, "gold")
    c.ellipse(5.6, 5.6, 3.6, 3.6, "flower_yellow")
    c.ellipse(6, 6, 2.0, 2.0, "gold")
    c.set(4, 3, "white")
    c.set(5, 3, "white")
    return c


def amber() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 6.5, 4, 4.5, "gold")
    c.ellipse(5.5, 6, 3, 3.6, "flower_yellow")
    c.set(6, 7, "dark_wood")                     # tiny insect inside
    c.set(7, 7, "soil")
    c.set(4, 4, "white")
    return c


def dev_hat() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 6, 4.5, 4, "flower_red")
    c.rect(1, 7, 10, 2, "flower_red")
    c.hline(1, 10, 8, "soil_dark")
    c.ellipse(6, 1.8, 1.3, 1.3, "white")         # pompom
    for x, y in [(4, 5), (6, 4), (8, 5)]:
        c.set(x, y, "flower_yellow")             # stars
    return c


ITEMS = {
    "berries": berries, "acorn": acorn, "pinecone": pinecone, "petals": petals,
    "wood": wood, "stone": stone, "fiber": fiber, "old_coin": old_coin,
    "amber": amber, "golden_acorn": lambda: acorn(True), "dev_hat": dev_hat,
}


def main() -> None:
    for iid, fn in ITEMS.items():
        print(with_outline(fn()).save(f"assets/sprites/items/{iid}.png"))


if __name__ == "__main__":
    main()
