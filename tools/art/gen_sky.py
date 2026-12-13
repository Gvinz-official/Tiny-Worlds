"""Sky dressing and small HUD icons.

Outputs:
  assets/sprites/fx/cloud_0..2.png        soft drifting clouds (no outline)
  assets/sprites/world/float_rock_0..1.png tiny floating rocks near the island
  assets/sprites/ui/icon_sun.png / icon_moon.png  11x11 outlined clock icons
"""

from __future__ import annotations

import random

from canvas import Canvas


def cloud(w: int, h: int, seed: int) -> Canvas:
    rng = random.Random(seed)
    c = Canvas(w, h)
    base_y = h - 3
    # A row of overlapping puffs, bigger in the middle.
    puffs = []
    x = 4.0
    while x < w - 4:
        t = x / w
        r = (h * 0.32) * (0.6 + 0.8 * (1 - abs(t - 0.5) * 2)) + rng.uniform(-1, 1)
        puffs.append((x, base_y - r * 0.6, r))
        x += r * rng.uniform(0.9, 1.3)
    for px, py, r in puffs:          # shadow underneath
        c.ellipse(px, py + 1.5, r, r * 0.8, "light_water")
    for px, py, r in puffs:          # body
        c.ellipse(px, py, r, r * 0.8, "ui_light_cream")
    for px, py, r in puffs:          # highlight
        c.ellipse(px - r * 0.25, py - r * 0.3, r * 0.45, r * 0.3, "white")
    # Flatten the bottom, then shade the lowest two rows.
    for yy in range(base_y + 1, h):
        for xx in range(w):
            c.px[xx, yy] = (0, 0, 0, 0)
    for yy in (base_y - 1, base_y):
        for xx in range(w):
            if c.get_alpha(xx, yy):
                c.set(xx, yy, "light_water")
    return c


def float_rock(seed: int, size: int) -> Canvas:
    rng = random.Random(seed)
    c = Canvas(size + 2, size + 4)
    cx = (size + 2) / 2
    # Grass cap, soil body tapering down.
    c.ellipse(cx, 3, size / 2, 1.8, "grass")
    for y in range(4, size + 3):
        t = (y - 4) / max(1, size - 1)
        half = (size / 2) * (1 - t) ** 0.8
        for x in range(round(cx - half), round(cx + half)):
            c.set(x, y, "soil_dark" if x >= cx or t > 0.6 else "soil")
    c.set(round(cx - 1), 2, "light_green")
    if rng.random() < 0.7:
        c.set(round(cx + 1), 2, "flower_pink")
    c.outline("ui_dark")
    return c


def sun() -> Canvas:
    c = Canvas(9, 9)
    for x, y in [(4, 0), (4, 8), (0, 4), (8, 4), (1, 1), (7, 1), (1, 7), (7, 7)]:
        c.set(x, y, "gold")
    c.ellipse(4.5, 4.5, 2.6, 2.6, "flower_yellow")
    c.set(3, 3, "white")
    return c


def with_outline(icon: Canvas) -> Canvas:
    """Pad by 1px and outline so the icon reads on light UI panels."""
    out = Canvas(icon.width + 2, icon.height + 2)
    out.blit(icon, 1, 1)
    out.outline("ui_dark")
    return out


def moon() -> Canvas:
    c = Canvas(9, 9)
    c.ellipse(4.5, 4.5, 3.6, 3.6, "ui_light_cream")
    c.ellipse(6.2, 3.4, 3.0, 3.0, "ui_dark")
    # Turn the bite back into transparency.
    for y in range(9):
        for x in range(9):
            if c.is_color(x, y, "ui_dark"):
                c.px[x, y] = (0, 0, 0, 0)
    c.set(3, 5, "ui_cream")
    c.set(7, 1, "flower_yellow")
    return c


def main() -> None:
    for i, (w, h) in enumerate([(48, 18), (32, 14), (64, 22)]):
        print(cloud(w, h, seed=100 + i).save(f"assets/sprites/fx/cloud_{i}.png"))
    for i, size in enumerate([6, 9]):
        print(float_rock(200 + i, size).save(f"assets/sprites/world/float_rock_{i}.png"))
    print(with_outline(sun()).save("assets/sprites/ui/icon_sun.png"))
    print(with_outline(moon()).save("assets/sprites/ui/icon_moon.png"))


if __name__ == "__main__":
    main()
