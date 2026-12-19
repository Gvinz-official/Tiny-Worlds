"""Bag icons for the hats (assets/sprites/items/hat_<id>.png, 16x16 UI art).

The UI stays at its original pixel size, so these icons keep the original
low-resolution hat drawings; gen_character.py calls `save_icons()`.
"""

from __future__ import annotations

from canvas import Canvas

FW, FH = 24, 32
HEAD_CX, HEAD_CY, HEAD_RY = 12.0, 12.5, 5.5


class _Pose:
    lean = 0
    body_dy = 0


def head_center(direction: str, p) -> tuple[float, float]:
    cx = HEAD_CX - (0.5 if direction == "side" else 0.0) + p.lean
    return cx, HEAD_CY + p.body_dy


def draw_hat(hat: str, direction: str, p: Pose) -> Canvas:
    c = Canvas(FW, FH)
    cx, cy = head_center(direction, p)
    top = round(cy - HEAD_RY) - 1            # just above the hair
    x = round(cx)
    side = direction == "side"
    if hat == "straw":
        c.ellipse(cx, top + 4, 8.5 if not side else 7.5, 1.6, "sand")
        c.rect(x - 4, top, 8, 4, "flower_yellow")
        c.rect(x - 4, top + 3, 8, 1, "flower_red")
        c.rect(x - 3, top, 3, 1, "white")
    elif hat == "flower_crown":
        colours = ["flower_pink", "flower_yellow", "white", "flower_violet", "flower_red"]
        span = range(x - 6, x + 6) if not side else range(x - 5, x + 5)
        for i, fx in enumerate(span):
            y = top + 2 + (1 if i in (0, len(span) - 1) else 0)
            c.set(fx, y + 1, "forest")
            if i % 2 == 0:
                c.set(fx, y, colours[(i // 2) % len(colours)])
    elif hat == "beanie":
        c.ellipse(cx, top + 2, 6.5, 4, "flower_red")
        c.rect(x - 6, top + 3, 13, 2, "cream")
        c.set(x, top - 2, "white")
        c.set(x - 1, top - 1, "white")
        c.set(x + 1, top - 1, "white")
        if direction == "up":
            c.rect(x - 6, top + 3, 13, 3, "cream")
    elif hat == "bow":
        bx = x + 4 if direction != "side" else x + 2
        if direction == "up":
            bx = x
        for dx, dy in [(-2, 0), (-1, 0), (-2, 1), (-1, 1), (-2, -1), (1, 0), (2, 0), (1, 1), (2, 1), (1, -1), (2, -1)]:
            c.set(bx + dx, top + 2 + dy, "flower_pink")
        c.set(bx, top + 2, "flower_red")
    elif hat == "wizard":
        c.ellipse(cx, top + 4, 8, 1.5, "flower_violet")
        for i in range(10):
            w = max(0, 4 - i // 2)
            lean = i // 4
            c.rect(x - w + lean, top + 3 - i, 2 * w + 1, 1, "flower_violet")
        c.set(x - 1, top + 1, "flower_yellow")
        c.set(x + 2, top - 2, "flower_yellow")
        c.set(x + 2, top - 6, "gold")
    elif hat == "dev_cap":
        c.ellipse(cx, top + 2.5, 6.4, 3.6, "flower_red")
        if direction == "down":
            c.rect(x - 5, top + 4, 11, 1, "ui_dark")    # bill seen from the front
            c.rect(x - 1, top + 1, 3, 1, "white")       # the badge
        elif direction == "side":
            c.rect(x - 8, top + 4, 5, 1, "flower_red")  # bill pointing forward (left)
        c.set(x, top - 1, "ui_dark")
    c.outline("ui_dark")
    return c



def save_icons(hats: list[str]) -> None:
    for hat in hats:
        if hat == "dev_cap":
            continue                     # the secret dev_hat item has its own icon
        icon = Canvas(16, 16)
        frame = draw_hat(hat, "down", _Pose())
        xs = [x for x in range(FW) for y in range(FH) if frame.get_alpha(x, y)]
        ys = [y for x in range(FW) for y in range(FH) if frame.get_alpha(x, y)]
        ox = (16 - (max(xs) - min(xs) + 1)) // 2 - min(xs)
        oy = (16 - (max(ys) - min(ys) + 1)) // 2 - min(ys)
        icon.blit(frame, ox, oy)
        print(icon.save(f"assets/sprites/items/hat_{hat}.png"))
