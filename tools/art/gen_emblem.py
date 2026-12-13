"""Floating-island emblem: game icon and title-screen art.

Outputs:
  assets/icon.png                         32x32 upscaled x8 (256x256) app icon
  assets/sprites/ui/title_island.png      64x56 title-screen island (1x)
"""

from __future__ import annotations

import random

from canvas import Canvas


def draw_island(w: int, h: int, seed: int, detail: int) -> Canvas:
    """Draw a floating island filling a w*h canvas (1px margin for outline).

    detail: 1 = icon (few big shapes), 2 = title art (more props).
    """
    rng = random.Random(seed)
    c = Canvas(w, h)
    cx = w / 2
    rx = w / 2 - 1.5
    top_cy = h * 0.36
    ry = h * 0.17
    lip = max(2, h // 14)          # visible grass/soil side thickness
    tip_y = h - 2

    # Underside: tapered soil cone with a slightly ragged silhouette.
    base_y = int(top_cy + lip)
    for y in range(base_y, tip_y + 1):
        t = (y - base_y) / max(1, tip_y - base_y)
        half = rx * (1.0 - t) ** 0.75 * 0.92 + rng.choice((0, 0, 0.5, -0.5))
        if half < 0.6:
            continue
        x0, x1 = round(cx - half), round(cx + half) - 1
        for x in range(x0, x1 + 1):
            # light from top-left: right third darker, deep bottom darker
            shade = "soil_dark" if (x - cx) > half * 0.35 or t > 0.82 else "soil"
            c.set(x, y, shade)
    # Embedded stones in the soil.
    for _ in range(3 * detail):
        y = rng.randint(base_y + 2, int(base_y + (tip_y - base_y) * 0.6))
        t = (y - base_y) / max(1, tip_y - base_y)
        half = rx * (1.0 - t) ** 0.75 * 0.92
        x = round(cx + rng.uniform(-half * 0.6, half * 0.3))
        c.set(x, y, "stone_dark")
        c.set(x - 1, y, "stone")

    # Grass side (lip) then grass top.
    for i in range(lip, 0, -1):
        c.ellipse(cx, top_cy + i, rx, ry, "forest" if i > 1 else "grass")
    c.ellipse(cx, top_cy, rx, ry, "grass")
    # Lit rim on the upper-left of the top surface.
    c.ellipse(cx - 1, top_cy - 1, rx - 2, ry - 1.5, "grass")
    for _ in range(6 * detail):
        x = round(cx + rng.uniform(-rx * 0.8, rx * 0.8))
        y = round(top_cy + rng.uniform(-ry * 0.6, ry * 0.6))
        if c.is_color(x, y, "grass"):
            c.set(x, y, "light_green")

    # Tree on the left half: trunk + layered canopy.
    tx = round(cx - rx * 0.35)
    ty = round(top_cy)
    trunk_h = max(3, h // 9)
    c.rect(tx, ty - trunk_h, 2, trunk_h + 1, "dark_wood")
    c.set(tx, ty - trunk_h + 1, "wood")
    crx = max(4.0, w * 0.15)
    cry = crx * 0.85
    ccy = ty - trunk_h - cry * 0.55
    c.ellipse(tx + 1, ccy + 1, crx, cry, "deep_green")
    c.ellipse(tx + 0.5, ccy, crx - 1, cry - 1, "forest")
    c.ellipse(tx - 0.5, ccy - 1, crx * 0.5, cry * 0.45, "grass")
    c.set(round(tx - crx * 0.3), round(ccy - cry * 0.45), "light_green")

    # Flowers on the right half.
    flower_colors = ["flower_pink", "flower_yellow", "flower_violet", "flower_red"]
    spots = [(0.30, -0.15), (0.52, 0.25), (0.15, 0.35)][: 1 + detail]
    for (fx, fy), col in zip(spots, flower_colors):
        x = round(cx + rx * fx)
        y = round(top_cy + ry * fy)
        c.set(x, y, col)
        if detail > 1:
            c.set(x, y - 1, col)
            c.set(x - 1, y, "deep_green")

    # A small rock and, for the title art, a tiny pond.
    rx_rock = round(cx + rx * 0.55)
    ry_rock = round(top_cy - ry * 0.35)
    c.rect(rx_rock, ry_rock, 2, 1, "stone")
    c.set(rx_rock + 1, ry_rock + 1, "stone_dark")
    if detail > 1:
        px, py = round(cx + rx * 0.05), round(top_cy + ry * 0.45)
        c.ellipse(px, py, 3.2, 1.6, "deep_water")
        c.ellipse(px - 0.5, py - 0.3, 2.4, 1.0, "water")
        c.set(px - 1, py - 1, "light_water")

    c.outline("ui_dark")
    return c


def main() -> None:
    icon = draw_island(32, 32, seed=7, detail=1)
    print(icon.save("assets/icon.png", scale=8))
    title = draw_island(64, 56, seed=11, detail=2)
    print(title.save("assets/sprites/ui/title_island.png"))


if __name__ == "__main__":
    main()
