"""HD hats for the player character (fixed colours, drawn over the hair).

Every hat is placed from the head centre and is big enough to sit over the
tallest hairstyles (spiky tips, curly puff). Each material has its own
small ramp lit from the top-left and a selective outline.
"""

from __future__ import annotations

import math

from canvas import Canvas
import palette
from hd_people_geom import FH, FW, Pose, head_center, outline2

HATS = ["straw", "flower_crown", "beanie", "bow", "wizard", "dev_cap"]

palette.register({
    "hd_hat_straw_3": "#C99A5E",
    "hd_hat_straw_4": "#9C7048",
    "hd_hat_red_1": "#EE9A8E",
    "hd_hat_red_3": "#B14F58",
    "hd_hat_red_4": "#843B4A",
    "hd_hat_violet_1": "#C7B3E0",
    "hd_hat_violet_3": "#7E66A3",
    "hd_hat_violet_4": "#5B4A7D",
    "hd_hat_pink_3": "#C9766E",
    "hd_hat_pink_4": "#A05A57",
    "hd_hat_leaf_4": "#2F6A48",
})

RAMP = {  # highlight, base, shade, deep
    "straw": ("flower_yellow", "sand", "hd_hat_straw_3", "hd_hat_straw_4"),
    "red": ("hd_hat_red_1", "flower_red", "hd_hat_red_3", "hd_hat_red_4"),
    "violet": ("hd_hat_violet_1", "flower_violet", "hd_hat_violet_3", "hd_hat_violet_4"),
    "pink": ("white", "flower_pink", "hd_hat_pink_3", "hd_hat_pink_4"),
    "cream": ("white", "ui_light_cream", "ui_cream", "gold"),
}


def tone(ramp: str, light: float) -> str:
    r = RAMP[ramp]
    if light > 0.78:
        return r[0]
    if light > 0.48:
        return r[1]
    if light > 0.22:
        return r[2]
    return r[3]


def ball_light(x: int, y: int, cx: float, cy: float, rx: float, ry: float) -> float:
    nx = (x + 0.5 - cx) / rx
    ny = (y + 0.5 - cy) / ry
    nz2 = 1.0 - nx * nx - ny * ny
    nz = math.sqrt(nz2) if nz2 > 0 else 0.0
    return max(0.0, nx * -0.55 + ny * -0.62 + nz * 0.56)


def dome(c: Canvas, cx: float, cy: float, rx: float, ry: float, ramp: str, y_max: float, ribs: int = 0) -> None:
    """Upper part of an ellipsoid down to row y_max, shaded."""
    for y in range(int(cy - ry) - 1, int(y_max) + 1):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            dx = (x + 0.5 - cx) / rx
            dy = (y + 0.5 - cy) / ry
            if dx * dx + dy * dy > 1.0:
                continue
            light = ball_light(x, y, cx, cy, rx, ry)
            if ribs and (x - int(cx)) % ribs == 0:
                light -= 0.22
            c.set(x, y, tone(ramp, light))


def brim(c: Canvas, cx: float, cy: float, rx: float, ry: float, ramp: str) -> None:
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            dx = (x + 0.5 - cx) / rx
            dy = (y + 0.5 - cy) / ry
            if dx * dx + dy * dy > 1.0:
                continue
            light = 0.62 - dx * 0.3 - dy * 0.35
            if dx * dx + dy * dy > 0.72 and dy > 0:
                light -= 0.3          # underside edge of the brim
            c.set(x, y, tone(ramp, light))


def flower(c: Canvas, x: int, y: int, petal: str, centre: str = "flower_yellow") -> None:
    for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
        c.set(x + dx, y + dy, petal)
    c.set(x, y, centre)


def straw(c: Canvas, direction: str, cx: float, cy: float) -> None:
    side = direction == "side"
    brim(c, cx, cy - 8, 15.5 if side else 18.0, 4.2, "straw")
    dome(c, cx, cy - 11.5, 10.5 if not side else 10.0, 7.5, "straw", cy - 9)
    # weave: short shaded dashes in alternating rows
    for y in range(int(cy - 18), int(cy - 8)):
        for x in range(int(cx - 18), int(cx + 18)):
            if c.get_alpha(x, y) and (y % 2 == 0) and ((x + (y // 2) * 2) % 4 == 0):
                if c.px[x, y][:3] != palette.rgba("hd_hat_straw_4")[:3]:
                    c.set(x, y, "hd_hat_straw_3")
    # red band round the crown, and a little leaf
    band = int(cy - 11)
    for x in range(int(cx - 10), int(cx + 11)):
        if c.get_alpha(x, band):
            c.set(x, band, "flower_red")
            c.set(x, band + 1, "hd_hat_red_3")
    if direction != "up":
        lx = int(cx + 5) if direction == "down" else int(cx + 3)
        c.set(lx, band - 1, "forest")
        c.set(lx + 1, band - 1, "light_green")
        c.set(lx + 1, band - 2, "light_green")
        c.set(lx + 2, band - 2, "forest")


def flower_crown(c: Canvas, direction: str, cx: float, cy: float) -> None:
    span = 13 if direction != "side" else 11
    sign = 1 if direction != "up" else -1
    pts = []
    for i in range(-span, span + 1):
        t = i / span
        y = cy - 10.5 + sign * t * t * 3.0
        if direction == "side":
            y = cy - 11 + t * 2.0
        pts.append((int(cx) + i, round(y)))
    for x, y in pts:
        c.set(x, y, "forest")
        c.set(x, y + 1, "deep_green")
    # leaves along the vine
    for k, (x, y) in enumerate(pts):
        if k % 3 == 1:
            c.set(x, y - 1, "light_green")
    petals = ["flower_pink", "white", "flower_violet", "flower_yellow", "flower_red"]
    step = 5
    for n, (x, y) in enumerate(pts[2::step]):
        petal = petals[n % len(petals)]
        flower(c, x, y - 1, petal, "flower_yellow" if petal != "flower_yellow" else "flower_red")


def beanie(c: Canvas, direction: str, cx: float, cy: float) -> None:
    rx = 13.6 if direction != "side" else 13.0
    dome(c, cx, cy - 6.5, rx, 12.5, "red", cy - 7, ribs=3)
    # folded cuff
    for y in range(int(cy - 8), int(cy - 4)):
        for x in range(int(cx - rx - 0.5), int(cx + rx + 1)):
            u = (x + 0.5 - (cx - rx)) / (2 * rx)
            light = 0.75 - u * 0.6 - (0.25 if y == int(cy - 5) else 0)
            if (x - int(cx)) % 2 == 0:
                light -= 0.15
            c.set(x, y, tone("red", light))
    # pompom
    py = cy - 18.0
    for y in range(int(py) - 4, int(py) + 5):
        for x in range(int(cx) - 4, int(cx) + 5):
            if (x + 0.5 - cx) ** 2 + (y + 0.5 - py) ** 2 <= 12.5:
                light = ball_light(x, y, cx, py, 3.6, 3.6)
                c.set(x, y, tone("cream", light + 0.1))
    c.set(int(cx) - 1, int(py) - 1, "white")


def bow(c: Canvas, direction: str, cx: float, cy: float) -> None:
    if direction == "down":
        bx, by = int(cx) + 8, int(cy) - 11
    elif direction == "up":
        bx, by = int(cx), int(cy) - 8
    else:
        bx, by = int(cx) + 4, int(cy) - 12
    loop_l = ["..xx", ".xxx", "xxxx", ".xxx", "..xx"]
    for j, row in enumerate(loop_l):
        for i, ch in enumerate(row):
            if ch == "x":
                l = 0.9 - i * 0.12 - j * 0.12
                c.set(bx - 5 + i, by - 2 + j, tone("pink", l))
                c.set(bx + 4 - i, by - 2 + j, tone("pink", l - 0.25))
    c.rect(bx - 1, by - 1, 2, 3, "flower_red")
    c.set(bx - 1, by - 1, "hd_hat_red_1")
    # ribbon tails
    c.set(bx - 2, by + 2, "hd_hat_pink_3")
    c.set(bx - 2, by + 3, "hd_hat_pink_4")
    c.set(bx + 1, by + 2, "hd_hat_pink_3")
    c.set(bx + 2, by + 3, "hd_hat_pink_4")
    c.set(bx - 4, by - 1, "white")


def wizard(c: Canvas, direction: str, cx: float, cy: float) -> None:
    brim(c, cx, cy - 9, 16.5 if direction != "side" else 15.0, 3.6, "violet")
    base_y = cy - 10
    tip_y = 2.0 + (cy - 25.0)
    h = base_y - tip_y
    lean = 1 if direction != "side" else 3
    for y in range(int(tip_y), int(base_y) + 1):
        t = (base_y - y) / h            # 0 at the base, 1 at the tip
        half = 10.5 * (1 - t) ** 0.9
        mx = cx + lean * t * t * 3
        for x in range(int(mx - half) - 1, int(mx + half) + 2):
            if abs(x + 0.5 - mx) > half + 0.3:
                continue
            u = (x + 0.5 - (mx - half)) / max(1.0, 2 * half)
            c.set(x, y, tone("violet", 0.85 - u * 0.75 + (0.05 if t > 0.5 else 0)))
    # gold band and stars
    for x in range(int(cx - 11), int(cx + 12)):
        if c.get_alpha(x, int(base_y) - 1):
            c.set(x, int(base_y) - 1, "gold")
            c.set(x, int(base_y) - 2, "flower_yellow" if x < cx else "gold")
    for sx, sy in ((-4, -6), (3, -11), (1, -17)):
        x, y = int(cx) + sx + (0 if direction != "side" else 1), int(base_y) + sy
        if c.get_alpha(x, y):
            c.set(x, y, "flower_yellow")
            c.set(x + 1, y, "flower_yellow") if sy == -6 else None
            c.set(x, y + 1, "gold") if sy == -6 else None


def dev_cap(c: Canvas, direction: str, cx: float, cy: float) -> None:
    rx = 13.4 if direction != "side" else 12.8
    dome(c, cx, cy - 7.0, rx, 11.5, "red", cy - 6)
    # panel seams and top button
    for y in range(int(cy - 17), int(cy - 6)):
        c.set(int(cx), y, "hd_hat_red_3")
    c.rect(int(cx) - 1, int(cy) - 19, 2, 1, "hd_hat_red_3")
    if direction == "down":
        # bill seen from the front
        for x in range(int(cx) - 11, int(cx) + 11):
            c.set(x, int(cy) - 6, "flower_red" if x < cx + 5 else "hd_hat_red_3")
            c.set(x, int(cy) - 5, "hd_hat_red_4")
        c.hline(int(cx) - 10, int(cx) + 9, int(cy) - 7, "hd_hat_red_1")
        # badge  </>
        bx, by = int(cx) - 3, int(cy) - 13
        c.rect(bx, by, 6, 4, "white")
        c.set(bx + 1, by + 1, "ui_secondary")
        c.set(bx + 1, by + 2, "ui_secondary")
        c.set(bx + 3, by + 1, "ui_secondary")
        c.set(bx + 2, by + 2, "ui_secondary")
        c.set(bx + 4, by + 2, "ui_secondary")
    elif direction == "side":
        for x in range(int(cx) - 19, int(cx) - 8):
            c.set(x, int(cy) - 8, "flower_red" if x > cx - 17 else "hd_hat_red_1")
            c.set(x, int(cy) - 7, "hd_hat_red_4")
    else:
        # adjustable strap at the back
        c.hline(int(cx) - 3, int(cx) + 2, int(cy) - 8, "ui_light_cream")
        c.hline(int(cx) - 3, int(cx) + 2, int(cy) - 7, "ui_cream")


DRAW = {"straw": straw, "flower_crown": flower_crown, "beanie": beanie, "bow": bow,
        "wizard": wizard, "dev_cap": dev_cap}
LINE = {"straw": "hd_hat_straw_4", "flower_crown": "hd_hat_leaf_4", "beanie": "hd_hat_red_4",
        "bow": "hd_hat_pink_4", "wizard": "hd_hat_violet_4", "dev_cap": "hd_hat_red_4"}


def draw_hat(hat: str, direction: str, p: Pose) -> Canvas:
    c = Canvas(FW, FH)
    cx, cy = head_center(direction, p)
    DRAW[hat](c, direction, cx, cy)
    outline2(c, LINE[hat])
    return c
