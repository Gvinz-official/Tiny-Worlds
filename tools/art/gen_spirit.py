"""The island spirit: a small glowing wisp with a leaf sprout on its head.

Sheet: 4 frames of 24x28 in one row (gentle bob, swaying tail and sprout,
a blink on frame 3). Outputs assets/sprites/characters/spirit.png.
The glow is drawn as a soft ramp (cool rim, warm white core); the engine
adds its own light around it.
"""

from __future__ import annotations

import math

from canvas import Canvas
import palette
from hd_people_geom import outline2

W, H = 24, 28
FRAMES = 4

palette.register({
    "hd_spirit_rim": "#7FCFE0",      # between water and light_water
    "hd_spirit_core": "#E6F7F2",     # pale glow next to the white core
})


def body_tone(x: int, y: int, cx: float, cy: float, rx: float, ry: float) -> str:
    nx = (x + 0.5 - cx) / rx
    ny = (y + 0.5 - cy) / ry
    d = math.hypot(nx + 0.25, ny + 0.3)      # brightest up and to the left
    if d < 0.38:
        return "white"
    if d < 0.62:
        return "hd_spirit_core"
    if d < 0.9:
        return "light_water"
    return "hd_spirit_rim"


def frame(f: int) -> Canvas:
    c = Canvas(W, H)
    dy = [0, -1, -2, -1][f]
    sway = [0, 1, 0, -1][f]
    cx, cy = 12.0, 15.0 + dy
    rx, ry = 7.6, 6.8
    # wisp tail curling down and to the side
    for i in range(7):
        t = i / 6
        tx = cx + 0.5 + math.sin(t * 2.6 + f * 1.4) * 2.2 * t + sway * t
        ty = cy + 5 + i * 1.1
        r = 3.0 * (1 - t) + 0.7
        c.ellipse(tx, ty, r, r * 0.8, "hd_spirit_rim" if i > 2 else "light_water")
    # body
    for y in range(H):
        for x in range(W):
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                c.set(x, y, body_tone(x, y, cx, cy, rx, ry))
    # face: eyes with a glint (closed on the blink frame), cheeks, tiny smile
    ey = int(cy) - 1
    for ex in (8, 14):
        if f == 3:
            c.hline(ex, ex + 1, ey + 2, "ui_dark")
        else:
            c.rect(ex, ey, 2, 3, "ui_dark")
            c.set(ex, ey, "white")
    c.hline(6, 7, ey + 3, "flower_pink")
    c.hline(16, 17, ey + 3, "flower_pink")
    c.set(11, ey + 3, "ui_secondary")
    c.set(12, ey + 3, "ui_secondary")
    # selective outline: soft on the lit side, deeper below/right
    outline2(c, "water", "deep_water")
    # leaf sprout: a stem and two leaves, swaying a little (own green outline)
    lc = Canvas(W, H)
    top = int(cy - ry)
    sx = int(cx) + (1 if sway > 0 else 0)
    lc.set(sx, top, "forest")
    lc.set(sx, top - 1, "forest")
    lc.set(sx + sway, top - 2, "forest")
    lx, ly = sx + sway, top - 3
    for dx, dy2, col in ((1, 0, "light_green"), (2, 0, "light_green"), (3, -1, "soft_green"), (2, -1, "light_green"),
                         (1, -1, "light_green"), (4, -1, "forest"), (3, 0, "forest"), (2, 1, "forest")):
        lc.set(lx + dx, ly + dy2, col)
    for dx, dy2, col in ((-1, 0, "light_green"), (-2, -1, "soft_green"), (-3, -1, "light_green"), (-2, 0, "forest"),
                         (-1, 1, "forest")):
        lc.set(lx + dx, ly + dy2, col)
    outline2(lc, "forest", "deep_green")
    c.blit(lc, 0, 0)
    # two little sparkles orbiting
    for k, (ox, oy) in enumerate(((-9, -5), (8, 3))):
        a = f * math.pi / 2 + k * math.pi
        px = int(cx + ox + math.cos(a) * 1.5)
        py = int(cy + oy + math.sin(a) * 1.5)
        col = "flower_yellow" if k == 0 else "white"
        if (f + k) % 2 == 0:
            for ddx, ddy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                if not c.get_alpha(px + ddx, py + ddy):
                    c.set(px + ddx, py + ddy, col if (ddx, ddy) == (0, 0) else "light_water")
        else:
            if not c.get_alpha(px, py):
                c.set(px, py, col)
                c.set(px + 1, py, "light_water") if not c.get_alpha(px + 1, py) else None
    return c


def main() -> None:
    out = Canvas(W * FRAMES, H)
    for f in range(FRAMES):
        out.blit(frame(f), f * W, 0)
    print(out.save("assets/sprites/characters/spirit.png"))


if __name__ == "__main__":
    main()
