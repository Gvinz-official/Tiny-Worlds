"""Sky dressing and small HUD icons.

Outputs:
  assets/sprites/fx/cloud_0..2.png        soft drifting clouds (no outline)
  assets/sprites/world/float_rock_0..1.png tiny floating rocks near the island
                                          (2 texels per world unit, shown at scale 0.5)
  assets/sprites/ui/icon_sun.png / icon_moon.png  11x11 outlined clock icons
"""

from __future__ import annotations

import random

import palette
from canvas import Canvas

# Rock shades for the floating islets (same as GroundPalette in the game).
palette.register({
    "hd_ground_rock_light": "#8A6E66",
    "hd_ground_rock_mid": "#6B5052",
    "hd_ground_rock_deep": "#33252F",
    "hd_ground_rock_outline": "#291E27",
})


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
    """A tiny floating islet at 2 texels per world unit (shown at scale 0.5):
    grass cap with a lit rim and a little overhang, a strip of soil, then a
    tapering rock body with lit left facets and shaded right ones."""
    rng = random.Random(seed)
    w, h = (size + 2) * 2, (size + 4) * 2
    c = Canvas(w, h)
    cx = w / 2
    top = 3
    cap_rx = size - 0.2
    # Rock body (drawn first, the cap covers its top).
    body_top = top + 4
    body_h = h - body_top - 2
    for y in range(body_top, h - 1):
        t = min(1.0, (y - body_top) / max(1, body_h - 1))
        half = cap_rx * (1 - t) ** 0.85
        jag = rng.choice((0, 0, 0.5, -0.5))
        for x in range(round(cx - half + jag), round(cx + half + jag)):
            side = (x + 0.5 - cx) / max(1.0, half)          # -1 left .. 1 right
            if y < body_top + 3:
                col = "soil" if side < 0.35 else "soil_dark"
            elif side < -0.45:
                col = "hd_ground_rock_light"
            elif side < 0.3:
                col = "hd_ground_rock_mid"
            else:
                col = "soil_deep"
            if t > 0.7 and col != "soil_deep":
                col = "hd_ground_rock_mid" if side < -0.3 else "soil_deep"
            c.set(x, y, col)
    # Facet cracks: short dark diagonals.
    for _ in range(size // 4):
        x = round(cx + rng.uniform(-size * 0.5, size * 0.3))
        y = rng.randint(body_top + 4, body_top + max(5, body_h // 2))
        for k in range(rng.randint(2, 3)):
            if c.get_alpha(x + k, y + k):
                c.set(x + k, y + k, "hd_ground_rock_deep")
    # Soil seam with a pebble and a root.
    px = round(cx - size * 0.3)
    c.set(px, body_top + 1, "stone")
    c.set(px + 1, body_top + 1, "stone_dark")
    rx = round(cx + rng.uniform(-2, 3))
    for k in range(rng.randint(2, 3)):
        if c.get_alpha(rx, body_top + 2 + k):
            c.set(rx, body_top + 2 + k, "dark_wood")
    # Grass cap: dark underside, body, lit top-left rim.
    c.ellipse(cx, top + 2.4, cap_rx, 2.6, "deep_green")
    c.ellipse(cx, top + 1.6, cap_rx, 2.4, "grass")
    c.ellipse(cx - 1, top + 0.8, cap_rx * 0.7, 1.2, "light_green")
    # Overhang tongues below the cap.
    for x in range(round(cx - cap_rx) + 1, round(cx + cap_rx) - 1):
        if rng.random() < 0.45:
            y = top + 4
            while c.is_color(x, y, "deep_green") or c.is_color(x, y, "grass"):
                y += 1
            if c.get_alpha(x, y):
                c.set(x, y, "forest")
    # A tuft and maybe a flower.
    c.set(round(cx - 2), top - 1, "light_green")
    c.set(round(cx - 3), top, "grass")
    if rng.random() < 0.8:
        fx = round(cx + 2)
        c.set(fx, top - 1, "flower_pink")
        c.set(fx + 1, top - 1, "flower_pink")
        c.set(fx, top, "forest")
    c.outline("hd_ground_rock_outline")
    # Greener outline around the grass cap.
    for y in range(0, top + 4):
        for x in range(w):
            if c.is_color(x, y, "hd_ground_rock_outline"):
                c.set(x, y, "darkest_green")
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
