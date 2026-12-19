"""Treasure hunt sprites (HD, 32 texels per tile).

Outputs assets/sprites/objects/treasure_bottle.png (2 frames: glint off/on),
treasure_spot.png (a mound with a red X) and treasure_chest.png (open chest).
"""

from __future__ import annotations

from hd_objects_kit import KEEP, Sprite, save_strip


def finish(s: Sprite) -> Sprite:
    s.cleanup()
    s.outline()
    return s


def bottle(frame: int) -> Sprite:
    s = Sprite(32, 32)
    # lying bottle, neck to the right, half sunk in sand
    s.ellipse(15, 25, 11, 3, "yellow", 3)                     # wet sand ring
    s.cyl_h(5, 15, 16, 10, "glass", bias=-0.2)               # body
    s.rect(21, 17, 6, 6, "glass", 2)                          # neck
    s.hline(21, 26, 17, "glass", 1)
    s.rect(27, 17, 3, 6, "bark", 2)                           # cork
    s.vline(27, 17, 22, "bark", 1)
    # rolled paper inside
    s.rect(8, 18, 11, 4, "cloth", 1)
    s.hline(8, 18, 18, "cloth", 0)
    s.hline(9, 17, 21, "cloth", 3)
    s.rect(12, 18, 2, 4, "red", 2)                            # ribbon
    # glass highlight
    s.hline(7, 18, 16, "glass", 0, KEEP)
    if frame == 1:
        for x, y in [(10, 13), (10, 12), (9, 13), (11, 13), (10, 14)]:
            s.put(x, y, "petal_white", 0, KEEP)
    return finish(s)


def spot() -> Sprite:
    s = Sprite(32, 32)
    s.ellipse(16, 22, 12, 5, "soil", 3)
    s.ellipse(15, 21, 10, 4, "soil", 2)
    s.ellipse(12, 20, 5, 2, "soil", 1)
    for i in range(-6, 7):                                    # bold red X
        y = 21 + round(i * 0.45)
        for w in (-1, 0, 1):
            tone = 1 if w < 0 else 2 if w == 0 else 3
            s.put(16 + i + w, y, "red", tone, KEEP)
            s.put(16 - i + w, y, "red", tone, KEEP)
    return finish(s)


def chest() -> Sprite:
    s = Sprite(32, 32)
    s.ellipse(16, 28, 14, 3, "soil", 4)                       # dug hole
    s.rect(6, 3, 20, 10, "darkwood", 3)                       # lid, opened back
    s.planks_h(6, 3, 20, 10, "darkwood", board=3, seed=5, grain=False)
    s.hline(6, 25, 3, "gold", 1)
    s.rect(6, 12, 20, 2, "gold", 2)
    s.rect(5, 14, 22, 4, "soil", 5)                           # dark inside
    for x, y in [(9, 15), (13, 14), (17, 15), (21, 14), (15, 16), (11, 16), (19, 16)]:
        s.sphere(x, y, 2.2, 1.6, "gold")                      # coins
    s.put(13, 13, "petal_white", 0, KEEP)
    s.put(21, 13, "petal_white", 0, KEEP)
    s.sphere(24, 15, 1.6, 1.6, "glow_cyan")                   # a gem
    s.rect(5, 18, 22, 10, "plank", 2)                         # front
    s.planks_h(5, 18, 22, 10, "plank", board=3, seed=3, grain=False)
    for x in (5, 25):
        s.rect(x, 18, 2, 10, "gold", 2)
    s.hline(5, 26, 18, "gold", 1)
    s.rect(14, 20, 4, 5, "gold", 1)                           # lock
    s.put(15, 22, "gold", 5)
    s.put(16, 22, "gold", 5)
    return finish(s)


def main() -> None:
    save_strip("treasure_bottle", [bottle(0), bottle(1)])
    save_strip("treasure_spot", [spot()])
    save_strip("treasure_chest", [chest()])


if __name__ == "__main__":
    main()
