"""Creature sprite sheets.

Each sheet: 4 columns (frames) x 4 rows (idle, move, sleep, interact),
facing right (the game mirrors for left). Small fliers are 10x10, ground
animals 16x16. Outputs assets/sprites/creatures/<id>.png.
"""

from __future__ import annotations

from canvas import Canvas

ROWS = ["idle", "move", "sleep", "interact"]
FRAMES = 4


def sheet(w: int, h: int, draw) -> Canvas:
    out = Canvas(w * FRAMES, h * len(ROWS))
    for r, row in enumerate(ROWS):
        for f in range(FRAMES):
            c = Canvas(w, h)
            draw(c, row, f)
            c.outline("ui_dark")
            out.blit(c, f * w, r * h)
    return out


# --- fliers (10x10) ------------------------------------------------------------

def butterfly(c: Canvas, row: str, f: int) -> None:
    dy = [0, -1, 0, 1][f] if row in ("idle", "move") else 0
    # wing openness: 2 open, 1 half, 0 closed
    open_ = {"idle": [2, 2, 1, 2], "move": [2, 1, 0, 1], "sleep": [0, 0, 0, 0],
             "interact": [2, 2, 2, 2]}[row][f]
    by = 5 + dy
    if open_ == 2:
        c.ellipse(3, by - 2, 2.2, 2.0, "flower_pink")
        c.ellipse(3, by + 1.5, 1.6, 1.4, "flower_violet")
        c.ellipse(7, by - 2, 2.2, 2.0, "flower_pink")
        c.ellipse(7, by + 1.5, 1.6, 1.4, "flower_violet")
        c.set(3, by - 2, "white")
        c.set(7, by - 2, "white")
    elif open_ == 1:
        c.ellipse(4, by - 2, 1.4, 2.0, "flower_pink")
        c.ellipse(6, by - 2, 1.4, 2.0, "flower_pink")
        c.set(4, by, "flower_violet")
        c.set(6, by, "flower_violet")
    else:
        c.ellipse(5, by - 2, 1.2, 2.2, "flower_pink")
    c.rect(5, by - 2, 1, 5, "ui_dark")
    c.set(6, by - 3, "ui_dark")                    # antenna
    if row == "interact" and f % 2 == 1:
        c.set(8, 1, "flower_red")                  # little heart spark


def bee(c: Canvas, row: str, f: int) -> None:
    dy = [0, -1, 0, -1][f] if row != "sleep" else 1
    by = 6 + dy
    wings = row != "sleep" and f % 2 == 0
    if wings or row == "idle":
        c.ellipse(4, by - 3, 1.6, 1.4, "white")
        c.ellipse(6, by - 3, 1.6, 1.4, "ui_light_cream")
    c.ellipse(5, by, 3.2, 2.2, "flower_yellow")
    c.rect(4, by - 2, 1, 5, "ui_dark")
    c.rect(6, by - 2, 1, 5, "ui_dark")
    c.set(8, by, "ui_dark")                        # stinger side = head right
    c.set(8, by - 1, "ui_dark")
    c.set(1, by, "soil")                           # stinger
    if row == "sleep":
        c.set(7, by - 1, "flower_yellow")
    if row == "interact":
        c.set(9 - f % 2, 1, "flower_red")


def firefly(c: Canvas, row: str, f: int) -> None:
    dy = [0, -1, -1, 0][f] if row != "sleep" else 1
    by = 5 + dy
    glow = {"idle": [2, 1, 2, 1], "move": [2, 2, 1, 2], "sleep": [0, 0, 0, 0],
            "interact": [2, 2, 2, 2]}[row][f]
    if row != "sleep" and f % 2 == 0:
        c.ellipse(5, by - 2, 2.0, 1.2, "ui_light_cream")
    c.ellipse(6, by, 2.0, 1.4, "ui_secondary")
    c.set(8, by - 1, "ui_dark")
    tail = {2: "flower_yellow", 1: "gold", 0: "soil"}[glow]
    c.ellipse(3, by + 1, 1.6, 1.4, tail)
    if glow == 2:
        c.set(2, by + 1, "white")


# --- ground animals (16x16) -----------------------------------------------------

def frog(c: Canvas, row: str, f: int) -> None:
    lift = {"idle": [0, 0, 0, 0], "move": [0, 2, 3, 1], "sleep": [0, 0, 0, 0],
            "interact": [0, 3, 4, 1]}[row][f]
    stretch = row in ("move", "interact") and f in (1, 2)
    by = 12 - lift
    if stretch:                                     # legs out while hopping
        c.rect(2, by + 1, 3, 1, "forest")
        c.rect(11, by + 2, 3, 1, "forest")
    else:
        c.ellipse(4, by + 1, 2.2, 1.4, "forest")
        c.ellipse(12, by + 1, 2.2, 1.4, "forest")
    c.ellipse(8, by - 1, 5.0, 3.6, "forest")
    c.ellipse(8, by - 1.6, 4.2, 2.8, "grass")
    throat = row == "idle" and f in (1, 2)
    c.ellipse(9.5, by + 0.6, 2.6 if throat else 2.0, 1.4 if throat else 1.0, "light_green")
    for ex in (6, 10):                              # eyes on top
        c.ellipse(ex, by - 4, 1.6, 1.6, "grass")
        if row == "sleep":
            c.hline(ex - 1, ex + 1, by - 4, "ui_dark")
        else:
            c.set(ex, by - 4, "ui_dark")
            c.set(ex - 1, by - 5, "white")
    c.set(12, by - 1, "deep_green")                 # mouth corner
    if row == "interact" and f >= 1:
        c.set(13, 2, "flower_red")
        c.set(14, 3, "flower_red")


def rabbit(c: Canvas, row: str, f: int) -> None:
    if row == "sleep":
        c.ellipse(8, 12, 5.5, 3.0, "cream")
        c.ellipse(8, 11.4, 4.6, 2.2, "ui_light_cream")
        c.ellipse(12, 10, 2.6, 2.2, "ui_light_cream")
        c.hline(9, 13, 8, "cream")                  # ears lying back
        c.hline(9, 12, 9, "cream")
        c.set(13, 10, "ui_dark")                    # closed eye line
        c.set(12, 10, "ui_dark")
        c.set(3, 11, "white")                       # tail
        return
    lift = {"idle": [0, 0, 0, 0], "move": [0, 2, 3, 1], "interact": [0, 3, 3, 0]}[row][f]
    by = 12 - lift
    c.ellipse(7, by, 4.6, 3.2, "cream")
    c.ellipse(6.6, by - 0.6, 3.8, 2.4, "ui_light_cream")
    c.set(2, by - 1, "white")                       # tail
    c.set(2, by, "white")
    hy = by - 4
    c.ellipse(11, hy, 2.8, 2.4, "ui_light_cream")
    ear = 1 if (row == "idle" and f == 2) else 0
    c.rect(10, hy - 5 + ear, 1, 4 - ear, "ui_light_cream")
    c.rect(12, hy - 5, 1, 4, "cream")
    c.set(10, hy - 4 + ear, "flower_pink")
    c.set(12, hy - 4, "flower_pink")
    c.set(12, hy, "ui_dark")                        # eye
    c.set(13, hy + 1, "flower_pink")                # nose
    if row == "move" and f in (1, 2):
        c.rect(3, by + 2, 3, 1, "cream")            # hind legs stretched
        c.rect(9, by + 2, 2, 1, "cream")
    else:
        c.rect(5, by + 3, 2, 1, "cream")
        c.rect(9, by + 3, 2, 1, "cream")
    if row == "interact" and f in (1, 2):
        c.set(14, 2, "flower_red")


def squirrel(c: Canvas, row: str, f: int) -> None:
    if row == "sleep":
        c.ellipse(9, 11, 4.0, 3.0, "wood")          # curled body
        c.ellipse(5, 10, 3.6, 4.2, "dark_wood")     # tail wrapped over
        c.ellipse(5, 9.5, 2.4, 3.0, "wood")
        c.ellipse(11, 12, 2.2, 1.8, "sand")
        c.hline(11, 12, 11, "ui_dark")
        return
    lift = {"idle": [0, 0, 0, 0], "move": [0, 1, 2, 1], "interact": [0, 1, 1, 0]}[row][f]
    by = 12 - lift
    swish = {"idle": [0, 1, 0, -1], "move": [1, 0, -1, 0], "interact": [0, 1, 0, 1]}[row][f]
    # bushy tail curling up behind
    c.ellipse(4 + swish * 0.5, by - 4, 3.0, 4.4, "dark_wood")
    c.ellipse(4 + swish * 0.5, by - 4.6, 2.0, 3.2, "wood")
    c.set(3, by - 7, "sand")
    c.ellipse(9, by, 3.2, 2.8, "wood")
    c.ellipse(9.4, by + 0.6, 2.0, 1.8, "sand")      # belly
    c.ellipse(11.6, by - 3, 2.4, 2.2, "wood")       # head
    c.set(11, by - 6, "dark_wood")                  # ear
    c.set(12, by - 3, "ui_dark")                    # eye
    c.set(14, by - 2, "soil")                       # nose
    c.rect(8, by + 3, 2, 1, "dark_wood")
    c.rect(11, by + 3, 2, 1, "dark_wood")
    if row == "interact":                           # holding an acorn
        c.ellipse(13, by, 1.4, 1.4, "dark_wood")
        c.set(13, by - 1, "soil")


SPECIES = {
    "butterfly": (10, 10, butterfly),
    "bee": (10, 10, bee),
    "firefly": (10, 10, firefly),
    "frog": (16, 16, frog),
    "rabbit": (16, 16, rabbit),
    "squirrel": (16, 16, squirrel),
}


# Rare colourings (palette swaps): golden bee, pink frog, ... One per species.
RARE = {
    "butterfly": {"flower_pink": "light_water", "flower_violet": "water"},
    "bee": {"flower_yellow": "wood", "soil": "dark_wood"},
    "firefly": {"flower_yellow": "light_water", "gold": "water"},
    "frog": {"forest": "flower_red", "grass": "flower_pink", "light_green": "cream",
             "deep_green": "soil"},
    "rabbit": {"cream": "wood", "ui_light_cream": "sand", "white": "cream"},
    "squirrel": {"dark_wood": "stone_dark", "wood": "stone", "sand": "ui_light_cream",
                 "soil": "ui_secondary"},
}


def main() -> None:
    for sid, (w, h, fn) in SPECIES.items():
        base = sheet(w, h, fn)
        print(base.save(f"assets/sprites/creatures/{sid}.png"))
        if sid in RARE:
            print(base.recolored(RARE[sid]).save(f"assets/sprites/creatures/{sid}_rare.png"))


if __name__ == "__main__":
    main()
