"""The island spirit: a small glowing wisp with a leaf sprout.

Sheet: 4 frames of 12x14 in one row (gentle bob, a blink on frame 3).
Outputs assets/sprites/characters/spirit.png.
"""

from __future__ import annotations

from canvas import Canvas

W, H = 12, 14
FRAMES = 4


def frame(f: int) -> Canvas:
    c = Canvas(W, H)
    dy = [0, -1, -1, 0][f]
    cy = 8 + dy
    # trailing wisp tail
    c.ellipse(6, cy + 3.2, 1.6, 1.4, "light_water")
    c.set(5 + (f % 2), cy + 5, "light_water")
    # body: soft glow with a bright core
    c.ellipse(6, cy, 4.2, 3.8, "light_water")
    c.ellipse(5.6, cy - 0.6, 2.8, 2.4, "white")
    # leaf sprout
    c.set(6, cy - 4, "forest")
    c.set(7, cy - 5, "light_green")
    c.set(8, cy - 5, "light_green")
    c.set(5, cy - 5, "soft_green")
    # eyes (closed on the blink frame)
    if f == 3:
        c.set(4, cy, "ui_dark")
        c.set(7, cy, "ui_dark")
    else:
        c.rect(4, cy - 1, 1, 2, "ui_dark")
        c.rect(7, cy - 1, 1, 2, "ui_dark")
    # rosy cheeks
    c.set(3, cy + 1, "flower_pink")
    c.set(8, cy + 1, "flower_pink")
    c.outline("water")
    return c


def main() -> None:
    out = Canvas(W * FRAMES, H)
    for f in range(FRAMES):
        out.blit(frame(f), f * W, 0)
    print(out.save("assets/sprites/characters/spirit.png"))


if __name__ == "__main__":
    main()
