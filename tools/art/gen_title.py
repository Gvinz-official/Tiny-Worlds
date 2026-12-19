"""Main-menu art: a big detailed floating island (UI density, shown 1:1).

Outputs:
  assets/sprites/ui/menu_island.png   176x136 island with house, trees, pond
  assets/sprites/ui/menu_fall.png     6x24 x4 frames waterfall strip
"""

from __future__ import annotations

import math
import random

from canvas import Canvas

W, H = 176, 136


def _noise(rng: random.Random, n: int) -> list[float]:
    return [rng.uniform(-1, 1) for _ in range(n)]


def island(seed: int = 21) -> Canvas:
    rng = random.Random(seed)
    c = Canvas(W, H)
    cx, top_cy = W / 2, 46.0
    rx, ry = W / 2 - 3, 24.0
    lip = 7
    tip_y = H - 3
    base_y = int(top_cy + lip)
    wob = _noise(rng, 64)

    # Underside: tapered cone with strata, ragged silhouette.
    for y in range(base_y - 2, tip_y + 1):
        t = max(0.0, (y - base_y) / (tip_y - base_y))
        half = rx * (1.0 - t) ** 0.8 * 0.95 + wob[y % 64] * 1.2
        if half < 0.8:
            continue
        for x in range(round(cx - half), round(cx + half)):
            u = (x - cx) / max(half, 1)
            band = int((y + 3 * math.sin(x * 0.12)) / 7) % 3
            col = ("soil", "soil_dark", "soil")[band]
            if u > 0.45 or t > 0.78:
                col = "soil_dark" if col == "soil" else "soil_deep"
            if t > 0.9:
                col = "soil_deep"
            if u < -0.6 and t < 0.5 and col == "soil":
                col = "dark_wood"            # lit edge on the left
            c.set(x, y, col)
    # Stones in the cliff.
    for _ in range(26):
        y = rng.randint(base_y + 3, int(base_y + (tip_y - base_y) * 0.7))
        t = (y - base_y) / (tip_y - base_y)
        half = rx * (1.0 - t) ** 0.8 * 0.9
        x = round(cx + rng.uniform(-half * 0.8, half * 0.7))
        if c.get_alpha(x, y) and c.get_alpha(x + 2, y + 1):
            c.rect(x, y, 2, 2, "stone_dark")
            c.set(x, y, "stone")
    # Hanging roots.
    for _ in range(14):
        x = round(cx + rng.uniform(-rx * 0.85, rx * 0.85))
        y = base_y + 1
        for k in range(rng.randint(4, 12)):
            if not c.get_alpha(x, y + k + 1):
                break
            c.set(x, y + k, "soil_deep")
        if rng.random() < 0.5:
            c.set(x, y + 2, "forest")

    # Grass lip and top.
    for i in range(lip, 0, -1):
        c.ellipse(cx, top_cy + i, rx, ry, "darkest_green" if i > 4 else "deep_green" if i > 2 else "forest")
    c.ellipse(cx, top_cy, rx, ry, "grass")
    c.ellipse(cx - 6, top_cy - 3, rx - 16, ry - 7, "grass")
    # Grass texture: light tufts and dark specks.
    for _ in range(170):
        a = rng.uniform(0, math.tau)
        r = math.sqrt(rng.random())
        x = round(cx + math.cos(a) * rx * 0.95 * r)
        y = round(top_cy + math.sin(a) * ry * 0.92 * r)
        if c.is_color(x, y, "grass"):
            if rng.random() < 0.55:
                c.set(x, y, "light_green")
                if rng.random() < 0.4:
                    c.set(x, y - 1, "light_green")
            else:
                c.set(x, y, "forest")
    # Grass fringe hanging over the lip.
    for x in range(int(cx - rx) + 2, int(cx + rx) - 1, 3):
        dy = ry * math.sqrt(max(0.0, 1 - ((x - cx) / rx) ** 2))
        y = round(top_cy + dy + lip)
        if rng.random() < 0.7:
            c.set(x, y, "deep_green")
            c.set(x, y + 1, "darkest_green")

    # Dirt path from the front up to the house.
    for k in range(26):
        t = k / 25
        px = cx + 30 * t - 6 * math.sin(t * 3)
        py = top_cy + 18 - 22 * t
        c.ellipse(px, py, 2.6, 1.4, "sand")
        if k % 3 == 0:
            c.set(round(px - 1), round(py), "cream")

    # Pond with a waterfall notch on the front-left rim.
    pcx, pcy = cx - 24, top_cy + 9
    c.ellipse(pcx, pcy + 1, 15, 6.5, "stone_dark")
    c.ellipse(pcx, pcy, 14, 6, "dark_water")
    c.ellipse(pcx, pcy - 0.5, 12.5, 5, "deep_water")
    c.ellipse(pcx - 1, pcy - 1, 10, 3.6, "water")
    for dx in (-6, -2, 3):
        c.hline(round(pcx + dx), round(pcx + dx + 2), round(pcy - 2), "light_water")
    # Lily pads.
    for lx, ly in ((pcx + 5, pcy + 1), (pcx - 7, pcy + 2)):
        c.ellipse(lx, ly, 1.8, 1.0, "forest")
        c.set(round(lx), round(ly) - 1, "flower_pink")
    # Stream from the pond to the rim.
    for y in range(round(pcy + 5), round(top_cy + ry * 0.93 + lip) + 1):
        c.rect(round(pcx - 2), y, 4, 1, "deep_water")
        c.set(round(pcx - 1), y, "water")

    # House (right side).
    hx, hy = round(cx + 30), round(top_cy - 16)
    c.rect(hx - 1, hy + 9, 26, 15, "ui_dark")                 # outline body
    c.rect(hx, hy + 10, 24, 13, "cream")                       # walls
    c.rect(hx, hy + 20, 24, 3, "ui_cream")                     # foundation shade
    for xx in range(hx, hx + 24, 4):                           # plank lines
        c.rect(xx, hy + 10, 1, 10, "ui_cream")
    c.rect(hx + 10, hy + 15, 5, 8, "dark_wood")                # door
    c.rect(hx + 11, hy + 16, 3, 7, "wood")
    c.set(hx + 13, hy + 19, "gold")
    for wx in (hx + 3, hx + 17):                               # windows
        c.rect(wx - 1, hy + 13, 6, 6, "ui_dark")
        c.rect(wx, hy + 14, 4, 4, "light_water")
        c.rect(wx + 2, hy + 14, 1, 4, "ui_dark")
        c.set(wx, hy + 14, "white")
    # Roof: stepped triangle.
    for i in range(12):
        y = hy + i
        x0, x1 = hx + 11 - i - 2, hx + 13 + i + 2
        c.hline(x0 - 1, x1 + 1, y, "ui_dark")
    for i in range(1, 12):
        y = hy + i
        x0, x1 = hx + 11 - i - 1, hx + 13 + i + 1
        col = "flower_red" if (i // 2) % 2 == 0 else "flower_pink"
        c.hline(x0, x1, y, col)
        c.set(x1, y, "soil")
    c.rect(hx + 18, hy - 4, 3, 7, "ui_dark")                   # chimney
    c.rect(hx + 19, hy - 3, 1, 6, "stone")

    # Trees.
    def oak(tx: int, ty: int, s: float) -> None:
        c.rect(tx - 1, ty - round(8 * s), 4, round(8 * s) + 1, "ui_dark")
        c.rect(tx, ty - round(8 * s), 2, round(8 * s), "dark_wood")
        c.set(tx, ty - 3, "wood")
        r = 11 * s
        cy = ty - 8 * s - r * 0.6
        for ox, oy, rr in ((0, 0, r), (-r * 0.6, r * 0.25, r * 0.7), (r * 0.6, r * 0.25, r * 0.7), (0, -r * 0.5, r * 0.75)):
            c.ellipse(tx + 1 + ox, cy + oy + 1, rr + 1, rr * 0.85 + 1, "ui_dark")
        for ox, oy, rr in ((0, 0, r), (-r * 0.6, r * 0.25, r * 0.7), (r * 0.6, r * 0.25, r * 0.7), (0, -r * 0.5, r * 0.75)):
            c.ellipse(tx + 1 + ox, cy + oy + 1, rr, rr * 0.85, "deep_green")
        for ox, oy, rr in ((0, -1, r * 0.85), (-r * 0.6, r * 0.1, r * 0.55), (0, -r * 0.6, r * 0.6)):
            c.ellipse(tx + ox, cy + oy, rr, rr * 0.8, "forest")
        for ox, oy, rr in ((-r * 0.35, -r * 0.55, r * 0.4), (-r * 0.75, 0, r * 0.25)):
            c.ellipse(tx + ox, cy + oy, rr, rr * 0.7, "grass")
        for _ in range(int(10 * s)):
            x = round(tx + rng.uniform(-r, r * 0.4))
            y = round(cy + rng.uniform(-r, r * 0.2))
            if c.is_color(x, y, "grass") or c.is_color(x, y, "forest"):
                c.set(x, y, "light_green")

    def pine(tx: int, ty: int, s: float) -> None:
        c.rect(tx, ty - 3, 2, 4, "dark_wood")
        for i in range(4):
            w = (8 - i * 1.6) * s
            y0 = ty - 3 - i * 5 * s
            for k in range(round(7 * s)):
                half = w * (k / (7 * s))
                y = round(y0 - 7 * s + k)
                c.hline(round(tx + 1 - half) - 1, round(tx + 1 + half) + 1, y, "ui_dark")
            for k in range(round(7 * s)):
                half = w * (k / (7 * s))
                y = round(y0 - 7 * s + k)
                c.hline(round(tx + 1 - half), round(tx + 1 + half), y, "deep_green")
                c.hline(round(tx + 1 - half), round(tx + 1), y, "forest")

    pine(round(cx - 60), round(top_cy + 2), 1.0)
    oak(round(cx - 46), round(top_cy - 8), 1.0)
    pine(round(cx + 62), round(top_cy + 4), 0.8)
    oak(round(cx + 4), round(top_cy - 14), 0.75)

    # Flower beds and bushes.
    cols = ["flower_pink", "flower_yellow", "flower_violet", "flower_red", "white"]
    for _ in range(30):
        x = round(cx + rng.uniform(-rx * 0.8, rx * 0.8))
        y = round(top_cy + rng.uniform(-ry * 0.2, ry * 0.8))
        if c.is_color(x, y, "grass") or c.is_color(x, y, "light_green"):
            c.set(x, y, rng.choice(cols))
            c.set(x, y + 1, "deep_green")
    for bx, by in ((cx + 22, top_cy + 6), (cx + 58, top_cy + 6), (cx - 4, top_cy + 16)):
        c.ellipse(bx, by + 1, 4.5, 3, "ui_dark")
        c.ellipse(bx, by + 1, 3.6, 2.4, "deep_green")
        c.ellipse(bx - 1, by, 2.4, 1.6, "forest")
        c.set(round(bx + 1), round(by), "flower_red")

    # Fence along the front right.
    fy = round(top_cy + 14)
    for i, fx in enumerate(range(round(cx + 36), round(cx + 66), 5)):
        yy = fy - round(i * 0.8)
        c.rect(fx, yy - 4, 2, 5, "ui_dark")
        c.set(fx, yy - 3, "wood")
        c.set(fx, yy - 2, "wood")
        if i:
            c.hline(fx - 4, fx - 1, yy - 2, "wood")

    c.outline("ui_dark")
    return c


def waterfall() -> Canvas:
    """4 frames side by side, each 8x28: a falling ribbon with moving streaks."""
    fw, fh, n = 8, 28, 4
    c = Canvas(fw * n, fh)
    for f in range(n):
        ox = f * fw
        for y in range(fh):
            fade = y > fh - 6
            for x in range(2, 6):
                col = "water" if x in (3, 4) else "deep_water"
                if (y + f * 3 + x * 2) % 7 == 0:
                    col = "light_water"
                if fade and (x + y + f) % 2:
                    continue
                c.set(ox + x, y, col)
        for k in range(3):                     # mist at the bottom
            c.set(ox + 1 + (f + k * 2) % 6, fh - 1 - k, "white")
    return c


def main() -> None:
    print(island().save("assets/sprites/ui/menu_island.png"))
    print(waterfall().save("assets/sprites/ui/menu_fall.png"))


if __name__ == "__main__":
    main()
