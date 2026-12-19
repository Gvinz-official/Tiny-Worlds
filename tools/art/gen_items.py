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


# --- lures: small jars / bundles that attract one more animal ------------------

def _jar(c: Canvas, fill: str, shade: str) -> None:
    c.rect(3, 4, 6, 7, "ui_light_cream")         # glass
    c.rect(4, 5, 4, 5, fill)
    c.rect(4, 8, 4, 2, shade)
    c.set(4, 5, "white")
    c.rect(3, 2, 6, 2, "dark_wood")              # cork / lid
    c.hline(3, 8, 2, "wood")


def lure_nectar() -> Canvas:
    c = Canvas(12, 12)
    _jar(c, "flower_yellow", "gold")
    c.set(7, 6, "flower_pink")
    c.set(10, 3, "flower_pink")
    c.set(10, 5, "flower_pink")
    c.set(11, 4, "flower_pink")
    c.set(9, 4, "flower_pink")
    c.set(10, 4, "flower_yellow")                # a little flower on the side
    return c


def lure_pond() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 8, 5.2, 2.8, "dark_wood")       # wooden bowl
    c.ellipse(6, 7, 4.4, 1.8, "water")
    c.hline(3, 5, 7, "light_water")
    c.rect(5, 2, 2, 2, "ui_secondary")           # a fly hovering over it
    c.set(4, 1, "ui_light_cream")
    c.set(7, 1, "ui_light_cream")
    return c


def lure_carrot() -> Canvas:
    c = Canvas(12, 12)
    for i in range(7):
        w = max(1, 3 - i // 2)
        c.rect(6 - w // 2 + (i // 3), 4 + i, w, 1, "wood")
    c.set(5, 6, "sand")
    c.set(6, 8, "dark_wood")
    c.rect(4, 1, 2, 3, "forest")
    c.rect(6, 0, 2, 4, "grass")
    c.set(8, 2, "forest")
    return c


def lure_glow() -> Canvas:
    c = Canvas(12, 12)
    _jar(c, "soft_green", "light_green")
    c.set(5, 6, "white")
    c.set(6, 8, "flower_yellow")
    c.set(10, 6, "flower_yellow")
    c.set(1, 8, "flower_yellow")
    return c


def lure_nut() -> Canvas:
    c = Canvas(12, 12)
    for cx, cy in [(3.5, 7.5), (8.5, 7.5)]:
        c.ellipse(cx, cy, 2.6, 3.0, "wood")
        c.ellipse(cx + 0.6, cy + 0.6, 1.8, 2.2, "dark_wood")
        c.ellipse(cx, cy - 0.4, 1.8, 2.0, "wood")
        c.set(round(cx) - 1, round(cy) - 1, "sand")
        c.rect(round(cx) - 2, round(cy) - 4, 4, 2, "forest")   # leafy husk
        c.set(round(cx) - 1, round(cy) - 5, "grass")
    return c


# --- animal products (milestone 14) ---------------------------------------------

def honey() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 7.5, 4.2, 3.6, "wood")          # clay pot
    c.ellipse(6, 7, 3.4, 2.8, "sand")
    c.rect(3, 3, 6, 2, "dark_wood")
    c.ellipse(6, 3.5, 2.6, 1.0, "gold")          # honey on the rim
    c.set(4, 5, "flower_yellow")
    c.set(4, 6, "flower_yellow")
    c.set(7, 7, "ui_light_cream")
    return c


def glow_pollen() -> Canvas:
    c = Canvas(12, 12)
    _jar(c, "flower_yellow", "light_water")
    c.set(5, 6, "white")
    c.set(7, 8, "white")
    c.set(10, 2, "flower_yellow")
    c.set(1, 6, "light_water")
    return c


def feather() -> Canvas:
    c = Canvas(12, 12)
    # vane: a long oval along the diagonal, quill down the middle
    for y in range(12):
        for x in range(12):
            u = (x + (11 - y)) / 2.0 - 5.5      # along the feather
            v = (x - (11 - y)) / 2.0            # across
            if (u / 5.2) ** 2 + (v / 1.9) ** 2 <= 1.0:
                c.set(x, y, "ui_light_cream" if v < 0 else "white")
    for i in range(10):
        c.set(1 + i, 10 - i, "dark_wood" if i < 3 else "ui_cream")
    c.set(6, 3, "ui_cream")
    c.set(8, 6, "ui_cream")
    return c


def shell() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 7, 4.6, 3.6, "flower_pink")
    for x in (3, 5, 7, 9):
        c.rect(x, 5, 1, 5, "cream")              # ridges
    c.rect(5, 10, 3, 1, "flower_red")
    c.set(4, 5, "white")
    return c


def egg() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 6.5, 3.4, 4.4, "ui_cream")
    c.ellipse(5.6, 6, 2.6, 3.6, "ui_light_cream")
    c.set(4, 4, "white")
    c.set(5, 4, "white")
    c.set(8, 9, "sand")
    return c


def star_shard() -> Canvas:
    c = Canvas(12, 12)
    rows = ["     #     ", "     #     ", "    ###    ", "###########",
            " ######### ", "  #######  ", "  ###.###  ", " ###   ### ", " ##     ## "]
    for y, line in enumerate(rows):
        for x, ch in enumerate(line):
            if ch in "#.":
                c.set(x, y + 1, "flower_yellow" if ch == "#" else "gold")
    c.set(5, 4, "white")
    c.set(5, 5, "white")
    c.set(1, 1, "light_water")
    c.set(10, 10, "light_water")
    return c


def lure_seed() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 8, 5.0, 2.6, "dark_wood")       # small sack, open
    c.ellipse(6, 7, 4.0, 1.6, "gold")
    for x, y in ((4, 6), (6, 6), (8, 7), (5, 7)):
        c.set(x, y, "wood")
    c.rect(4, 9, 4, 1, "wood")
    return c


def lure_shell() -> Canvas:
    c = shell()
    c.set(10, 2, "light_water")
    c.set(9, 1, "light_water")
    c.set(1, 3, "light_water")
    return c


def lure_moss() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 8, 5.0, 2.8, "stone_dark")      # a damp stone with moss
    c.ellipse(6, 7, 4.2, 2.0, "forest")
    c.set(4, 6, "light_green")
    c.set(7, 6, "light_green")
    c.ellipse(8, 4, 1.4, 1.0, "flower_red")      # a little mushroom
    c.rect(8, 5, 1, 1, "ui_light_cream")
    return c


def lure_treat() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(6, 8, 5.0, 2.4, "flower_red")      # a little bowl
    c.ellipse(6, 7, 4.0, 1.4, "dark_wood")
    c.ellipse(5, 6, 1.4, 1.0, "flower_red")      # fish treats
    c.ellipse(8, 6, 1.4, 1.0, "light_water")
    c.set(6, 2, "flower_red")                    # heart
    c.set(7, 3, "flower_red")
    c.set(5, 3, "flower_red")
    return c


def lure_star() -> Canvas:
    c = Canvas(12, 12)
    _jar(c, "ui_secondary", "flower_violet")
    c.set(5, 6, "flower_yellow")
    c.set(7, 8, "white")
    c.set(6, 7, "flower_yellow")
    c.set(10, 2, "flower_yellow")
    c.set(1, 5, "white")
    return c


def fish(body: str, shade: str, belly: str, fin: str, spots: str | None = None,
         glow: bool = False, long: bool = False) -> Canvas:
    """A little fish swimming right: tail on the left, eye on the right."""
    c = Canvas(12, 12)
    rx = 4.6 if long else 3.8
    c.ellipse(6.5, 6.5, rx, 2.6, shade)             # body, shaded underside
    c.ellipse(6.5, 6.0, rx - 0.4, 2.0, body)
    c.hline(5, 9, 8, belly)                          # pale belly
    for y, (x0, x1) in zip(range(4, 10), [(1, 1), (1, 2), (2, 3), (2, 3), (1, 2), (1, 1)]):
        c.hline(x0, x1, y, fin)                      # forked tail
    c.hline(5, 7, 3, fin)                            # dorsal fin
    c.set(6, 2, fin)
    c.set(9, 5, "ui_dark")                           # eye
    c.set(10, 6, shade)                              # mouth
    if spots:
        for x, y in ((5, 5), (7, 7), (8, 5)):
            c.set(x, y, spots)
    if glow:
        c.set(5, 5, "white")
        c.set(7, 6, "white")
    return c


def driftwood() -> Canvas:
    c = Canvas(12, 12)
    c.rect(1, 6, 10, 3, "dark_wood")
    c.hline(2, 9, 6, "wood")
    c.set(8, 5, "dark_wood")
    c.set(9, 4, "dark_wood")
    c.set(3, 9, "forest")
    c.set(4, 9, "grass")
    return c


ITEMS = {
    "berries": berries, "acorn": acorn, "pinecone": pinecone, "petals": petals,
    "wood": wood, "stone": stone, "fiber": fiber, "old_coin": old_coin,
    "amber": amber, "golden_acorn": lambda: acorn(True), "dev_hat": dev_hat,
    "lure_nectar": lure_nectar, "lure_pond": lure_pond, "lure_carrot": lure_carrot,
    "lure_glow": lure_glow, "lure_nut": lure_nut,
    "honey": honey, "glow_pollen": glow_pollen, "feather": feather, "shell": shell,
    "egg": egg, "star_shard": star_shard, "lure_seed": lure_seed, "lure_shell": lure_shell,
    "lure_moss": lure_moss, "lure_treat": lure_treat, "lure_star": lure_star,
    "fish_crucian": lambda: fish("gold", "dark_wood", "cream", "wood"),
    "fish_perch": lambda: fish("grass", "forest", "cream", "flower_red", spots="deep_green"),
    "fish_trout": lambda: fish("stone", "stone_dark", "white", "stone_dark", spots="flower_pink", long=True),
    "fish_catfish": lambda: fish("soil", "soil_dark", "sand", "soil_dark", long=True),
    "fish_koi": lambda: fish("white", "stone", "white", "flower_red", spots="flower_red"),
    "fish_glow": lambda: fish("light_water", "water", "white", "water", glow=True),
    "fish_golden": lambda: fish("flower_yellow", "gold", "white", "gold", glow=True),
    "driftwood": driftwood,
}


def main() -> None:
    for iid, fn in ITEMS.items():
        print(with_outline(fn()).save(f"assets/sprites/items/{iid}.png"))


if __name__ == "__main__":
    main()
