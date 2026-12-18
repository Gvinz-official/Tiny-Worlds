"""Layered player character sprite sheets.

Every layer is drawn with recolour keys (key_1..key_4) where the player can
pick colours; a palette-swap shader maps keys to the chosen ramp at runtime.
Fixed colours (eyes, blush, shoes, outline) are drawn directly.

Sheet layout (shared by every layer, must match CharacterVisual.gd):
  frame 24x32, feet on y = 30, body centred on x = 12
  columns = frame index (max 6)
  rows    = anim * 3 + dir   anims: idle(4) walk(6) run(6)   dirs: down, up, side
  side frames face LEFT; the game mirrors them for RIGHT.

Outputs (assets/sprites/characters/):
  body_f.png body_m.png                  skin layer (head, hands, face)
  outfit_<style>.png                     clothes
  hair_<style>_front.png / _back.png     hair in front of / behind the body
  hat_<id>.png                           hats (fixed colours, drawn over the hair)
  shadow.png
"""

from __future__ import annotations

from dataclasses import dataclass

from canvas import Canvas

FW, FH = 24, 32
COLS = 6
ANIMS = [("idle", 4), ("walk", 6), ("run", 6), ("action", 4)]
DIRS = ["down", "up", "side"]
HAIR_STYLES = ["short", "spiky", "bob", "long", "ponytail", "curly"]
OUTFIT_STYLES = ["tunic", "dress", "overalls", "hoodie"]
HATS = ["straw", "flower_crown", "beanie", "bow", "wizard", "dev_cap"]

HEAD_CX, HEAD_CY, HEAD_RX, HEAD_RY = 12.0, 12.5, 6.0, 5.5


@dataclass
class Pose:
    body_dy: int = 0        # torso/head/arms vertical shift (feet stay)
    leg_a: int = 0          # down/up: left leg extension; side: front leg dx
    leg_b: int = 0          # down/up: right leg extension; side: back leg dx
    arm_a: int = 0          # down/up: left arm dy; side: hand dx
    arm_b: int = 0          # down/up: right arm dy; side: hand dy
    lean: int = 0           # side: forward lean (px toward facing)
    blink: bool = False


def clamp1(v: int) -> int:
    return max(-1, min(1, v))


def pose_for(anim: str, direction: str, f: int) -> Pose:
    if anim == "idle":
        return Pose(body_dy=[0, 0, 1, 1][f], blink=(f == 3))
    if anim == "action":
        # Wind up, raise, strike, recover: used for clearing and gathering.
        if direction == "side":
            return Pose(body_dy=[0, -1, 1, 0][f], arm_a=[0, -1, 3, 2][f],
                        arm_b=[-3, -5, 0, -1][f], lean=[0, -1, 1, 0][f],
                        leg_a=[0, 0, 1, 1][f], leg_b=[0, 0, -1, -1][f])
        dy = [-3, -5, 1, 0][f]
        return Pose(body_dy=[0, -1, 1, 0][f], arm_a=dy, arm_b=dy, blink=(f == 2))
    if direction == "side":
        if anim == "walk":
            front = [-2, -1, 0, 2, 1, 0][f]
            return Pose(body_dy=[0, 0, -1, 0, 0, -1][f], leg_a=front, leg_b=-front,
                        arm_a=round(-front * 0.5))
        front = [-3, -2, 0, 3, 2, 0][f]
        return Pose(body_dy=[1, 0, -1, 1, 0, -1][f], leg_a=front, leg_b=-front,
                    arm_a=round(-front * 0.7), lean=-1)
    if anim == "walk":
        l, r = [(1, -1), (1, 0), (0, 0), (-1, 1), (0, 1), (0, 0)][f]
        return Pose(body_dy=[0, 0, -1, 0, 0, -1][f], leg_a=l, leg_b=r, arm_a=clamp1(r), arm_b=clamp1(l))
    l, r = [(1, -1), (1, -1), (0, 0), (-1, 1), (-1, 1), (0, 0)][f]
    return Pose(body_dy=[1, 0, -1, 1, 0, -1][f], leg_a=l, leg_b=r, arm_a=2 * r, arm_b=2 * l)


# --- shared geometry -----------------------------------------------------------

def head_center(direction: str, p: Pose) -> tuple[float, float]:
    cx = HEAD_CX - (0.5 if direction == "side" else 0.0) + p.lean
    return cx, HEAD_CY + p.body_dy


def in_ellipse(x: int, y: int, cx: float, cy: float, rx: float, ry: float) -> bool:
    dx = (x + 0.5 - cx) / rx
    dy = (y + 0.5 - cy) / ry
    return dx * dx + dy * dy <= 1.0


def leg_columns(direction: str, p: Pose) -> list[tuple[int, int, int, str]]:
    """Legs as (x_top, x_bottom, bottom_y, key). Drawn back-to-front."""
    top = 25 + p.body_dy
    if direction == "side":
        # back leg first (darker), then front leg
        return [(12, 12 + p.leg_b, 28, "key_4"), (10, 10 + p.leg_a, 28, "key_3")]
    return [(9, 9, 28 + p.leg_a, "key_3"), (13, 13, 28 + p.leg_b, "key_3")]


def draw_leg(c: Canvas, x_top: int, x_bot: int, top: int, bottom: int, key: str) -> None:
    rows = max(1, bottom - top)
    for i, y in enumerate(range(top, bottom + 1)):
        x = round(x_top + (x_bot - x_top) * (i / rows))
        c.rect(x, y, 2, 1, key)


def draw_shoe(c: Canvas, x: int, bottom: int, direction: str) -> None:
    if direction == "side":
        c.rect(x - 1, bottom + 1, 3, 1, "dark_wood")
        c.rect(x - 1, bottom + 2, 3, 1, "soil_dark")
    else:
        c.rect(x, bottom + 1, 2, 1, "dark_wood")
        c.rect(x, bottom + 2, 2, 1, "soil_dark")


# --- layers -------------------------------------------------------------------

def draw_body(direction: str, p: Pose, female: bool) -> Canvas:
    c = Canvas(FW, FH)
    cx, cy = head_center(direction, p)
    rx = HEAD_RX - (0.5 if direction == "side" else 0.0)
    # Hands first (under the head silhouette never overlaps them).
    if direction == "side":
        hx = 11 + p.lean + p.arm_a
        hy = 22 + p.body_dy + p.arm_b
        c.rect(hx, hy, 2, 2, "key_2")
        c.set(hx + 1, hy + 1, "key_3")
    else:
        for hx, dy in ((6, p.arm_a), (16, p.arm_b)):
            c.rect(hx, 22 + p.body_dy + dy, 2, 2, "key_2")
            c.set(hx + 1, 23 + p.body_dy + dy, "key_3")
    # Head with soft shading: shade where the shape shifted up-left misses.
    for y in range(FH):
        for x in range(FW):
            if not in_ellipse(x, y, cx, cy, rx, HEAD_RY):
                continue
            key = "key_2"
            if not in_ellipse(x, y, cx - 0.9, cy - 0.9, rx, HEAD_RY):
                key = "key_3"
            elif in_ellipse(x, y, cx - 1.8, cy - 2.2, rx * 0.45, HEAD_RY * 0.35):
                key = "key_1"
            c.set(x, y, key)
    ey = 13 + p.body_dy
    if direction == "down":
        for ex, lash in ((9, 8), (14, 15)):
            if p.blink:
                c.set(ex, ey + 1, "ui_dark")
            else:
                c.set(ex, ey, "ui_dark")
                c.set(ex, ey + 1, "ui_dark")
                if female:
                    c.set(lash, ey, "ui_dark")
        c.set(8, ey + 2, "flower_pink")
        c.set(15, ey + 2, "flower_pink")
    elif direction == "side":
        ex = 8 + p.lean
        if p.blink:
            c.set(ex, ey + 1, "ui_dark")
        else:
            c.set(ex, ey, "ui_dark")
            c.set(ex, ey + 1, "ui_dark")
            if female:
                c.set(ex - 1, ey, "ui_dark")
        c.set(ex + 1, ey + 2, "flower_pink")
    c.outline("ui_dark")
    return c


def draw_outfit(direction: str, p: Pose, style: str) -> Canvas:
    c = Canvas(FW, FH)
    dy = p.body_dy
    top_y = 18 + dy
    # Legs and shoes (behind the torso).
    for x_top, x_bot, bottom, key in leg_columns(direction, p):
        leg_key = "key_4" if style == "dress" else ("key_2" if style == "overalls" and key == "key_3" else key)
        draw_leg(c, x_top, x_bot, 25 + dy, bottom, leg_key)
        draw_shoe(c, x_bot, bottom, direction)
    if direction == "side":
        x0, x1 = 9 + p.lean, 14 + p.lean
    else:
        x0, x1 = 8, 15
    # Torso.
    for y in range(top_y, 25 + dy):
        for x in range(x0, x1 + 1):
            key = "key_2"
            if x == x1 or y == 24 + dy:
                key = "key_3"
            elif direction == "down" and x == x0 + 1 and y <= top_y + 3:
                key = "key_1"
            c.set(x, y, key)
    if direction == "down":
        c.set(11, top_y, "key_3")       # small neckline
        c.set(12, top_y, "key_3")
    if style == "overalls":
        # A cream shirt with the coloured bib and straps over it.
        for y in range(top_y, 22 + dy):
            for x in range(x0, x1 + 1):
                c.set(x, y, "cream" if x != x1 else "sand")
        if direction == "down":
            c.rect(x0 + 2, top_y + 2, x1 - x0 - 3, 2, "key_2")
            c.set(x0 + 1, top_y, "key_3")
            c.set(x1 - 1, top_y, "key_3")
            c.set(x0 + 1, top_y + 1, "key_3")
            c.set(x1 - 1, top_y + 1, "key_3")
            c.set(x0 + 2, top_y + 3, "gold")
            c.set(x1 - 2, top_y + 3, "gold")
        elif direction == "up":
            for i in range(4):
                c.set(x0 + 1 + i, top_y + i, "key_3")
                c.set(x1 - 1 - i, top_y + i, "key_3")
        else:
            c.rect(x0 + 1, top_y + 2, x1 - x0 - 1, 2, "key_2")
            c.set(x0 + 2, top_y, "key_3")
            c.set(x0 + 2, top_y + 1, "key_3")
    if style == "hoodie":
        if direction == "down":
            c.rect(x0 + 2, 22 + dy, x1 - x0 - 3, 2, "key_3")     # front pocket
            c.set(11, top_y + 1, "cream")                         # drawstrings
            c.set(12, top_y + 2, "cream")
        elif direction == "up":
            c.rect(x0 + 1, top_y - 1, x1 - x0 - 1, 3, "key_3")   # the hood on the back
            c.rect(x0 + 2, top_y - 1, x1 - x0 - 3, 1, "key_1")
        else:
            c.rect(x1 - 2, top_y - 1, 3, 3, "key_3")
    # Skirt for the dress.
    if style == "dress":
        for i, y in enumerate(range(24 + dy, 27 + dy)):
            grow = 0 if i == 0 else 1
            for x in range(x0 - grow, x1 + grow + 1):
                c.set(x, y, "key_3" if (y == 26 + dy or x >= x1 + grow - 1) else "key_2")
    # Sleeves.
    if direction == "side":
        sx = 11 + p.lean + (p.arm_a // 2)
        sy = 19 + dy + (p.arm_b // 2)
        c.rect(sx, sy, 2, 3, "key_2")
        c.set(sx + 1, sy + 2, "key_3")
    else:
        for sx, ady in ((6, p.arm_a), (16, p.arm_b)):
            c.rect(sx, 19 + dy + ady, 2, 3, "key_2")
            c.set(sx + 1 if sx == 6 else sx, 21 + dy + ady, "key_3")
    c.outline("ui_dark")
    return c


def hair_masks(style: str, direction: str, p: Pose) -> tuple[set, set]:
    """Return (front_pixels, back_pixels) for a hairstyle."""
    cx, cy = head_center(direction, p)
    rx = HEAD_RX - (0.5 if direction == "side" else 0.0) + 0.6
    ry = HEAD_RY + 0.6
    front: set = set()
    back: set = set()
    top = int(cy - ry)
    for y in range(FH):
        for x in range(FW):
            if not in_ellipse(x, y, cx, cy, rx, ry):
                continue
            if style == "curly" and not in_ellipse(x, y, cx, cy - 0.5, rx + 0.4, ry + 0.4):
                continue
            if direction == "up":
                limit = cy + (3 if style in ("short", "spiky", "ponytail") else 4)
                if y <= limit:
                    front.add((x, y))
            elif direction == "down":
                if y <= cy - 2.5:
                    front.add((x, y))
                elif y <= cy - 1.5 and style != "curly" and (x % 3 != 0 or style == "bob"):
                    front.add((x, y))       # fringe (its outline sits above the eyes)
                elif style in ("bob", "long") and y <= cy + 4 and (x <= cx - 4.5 or x >= cx + 3.5):
                    front.add((x, y))       # side locks
                elif style in ("short", "spiky", "ponytail") and y <= cy + 1.5 and (x <= cx - 5 or x >= cx + 4):
                    front.add((x, y))       # sideburns
                elif style == "curly" and y <= cy + 3 and (x <= cx - 4.5 or x >= cx + 3.5):
                    front.add((x, y))       # curls framing the face
            else:  # side, facing left
                if y <= cy - 2.5:
                    front.add((x, y))
                elif x >= cx - 0.5 and y <= cy + (3 if style in ("short", "spiky", "ponytail") else 4):
                    front.add((x, y))       # back of the head
                elif x <= cx - 3.5 and y <= cy - 1.5:
                    front.add((x, y))       # fringe over the forehead
    if style == "spiky":
        tips = [(-4, 1), (-2, 2), (0, 2), (2, 2), (4, 1)] if direction != "side" else [(-3, 1), (-1, 2), (1, 2), (3, 2)]
        for ox, h in tips:
            for k in range(1, h + 1):
                front.add((round(cx + ox), top - k + 1))
    if style == "curly":
        # Extra puff around the crown.
        for x in range(FW):
            for y in range(FH):
                if in_ellipse(x, y, cx, cy - 1.5, rx + 1.2, ry) and y <= cy - 2.5 and (x + y) % 2 == 0:
                    front.add((x, y))
    if style == "ponytail":
        tail_top = int(cy) - 2
        if direction == "up":
            for y in range(tail_top, tail_top + 9):
                w = 2 if y < tail_top + 6 else 1
                for x in range(round(cx) - w + 1, round(cx) + w):
                    front.add((x, y))
        elif direction == "side":
            for i, y in enumerate(range(tail_top, tail_top + 8)):
                for x in range(round(cx + 5 + min(i, 2) - 1), round(cx + 6 + min(i, 2))):
                    back.add((x, y))
        else:
            for y in range(tail_top + 1, tail_top + 7):
                back.add((round(cx + 5), y))
    if style == "long":
        bottom = 23 + p.body_dy
        if direction == "down":
            for y in range(int(cy), bottom + 1):
                for x in range(round(cx - 6), round(cx + 6)):
                    back.add((x, y))
        elif direction == "up":
            for y in range(int(cy), bottom + 1):
                taper = 1 if y > bottom - 2 else 0
                for x in range(round(cx - 5) + taper, round(cx + 5) - taper):
                    front.add((x, y))
        else:
            for y in range(int(cy), bottom + 1):
                for x in range(round(cx), round(cx + 5)):
                    back.add((x, y))
    return front, back


def paint_hair(pixels: set, direction: str, p: Pose, deep: bool) -> Canvas:
    c = Canvas(FW, FH)
    if not pixels:
        return c
    cx, cy = head_center(direction, p)
    top = min(y for _, y in pixels)
    for x, y in pixels:
        key = "key_3" if deep else "key_2"
        below_missing = (x, y + 1) not in pixels
        right_edge = (x + 1, y) not in pixels and x > cx
        if below_missing or right_edge:
            key = "key_4" if deep else "key_3"
        elif not deep and y == top + 2 and cx - 3.5 <= x <= cx - 0.5:
            key = "key_1"           # highlight streak
        c.set(x, y, key)
    c.outline("ui_dark")
    # No outline where hair lies over the face: the hair's own shade marks
    # that edge, so eyes stay clear of dark lines.
    rx = HEAD_RX - (0.5 if direction == "side" else 0.0)
    for y in range(FH):
        for x in range(FW):
            if c.is_color(x, y, "ui_dark") and in_ellipse(x, y, cx, cy, rx - 0.5, HEAD_RY - 0.5) and y > top + 1:
                c.px[x, y] = (0, 0, 0, 0)
    return c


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


# --- sheets -----------------------------------------------------------------

def build_sheet(draw_frame) -> Canvas:
    sheet = Canvas(FW * COLS, FH * len(ANIMS) * len(DIRS))
    for ai, (anim, frames) in enumerate(ANIMS):
        for di, direction in enumerate(DIRS):
            row = ai * len(DIRS) + di
            for f in range(frames):
                sheet.blit(draw_frame(direction, pose_for(anim, direction, f)), f * FW, row * FH)
    return sheet


def shadow() -> Canvas:
    c = Canvas(12, 5)
    c.ellipse(6, 2.5, 6, 2.5, "ui_dark")
    return c


def main() -> None:
    out = "assets/sprites/characters/"
    for gender in ("f", "m"):
        print(build_sheet(lambda d, p, g=gender: draw_body(d, p, g == "f")).save(f"{out}body_{gender}.png"))
    for style in OUTFIT_STYLES:
        print(build_sheet(lambda d, p, s=style: draw_outfit(d, p, s)).save(f"{out}outfit_{style}.png"))
    for style in HAIR_STYLES:
        front = build_sheet(lambda d, p, s=style: paint_hair(hair_masks(s, d, p)[0], d, p, False))
        back = build_sheet(lambda d, p, s=style: paint_hair(hair_masks(s, d, p)[1], d, p, True))
        print(front.save(f"{out}hair_{style}_front.png"))
        print(back.save(f"{out}hair_{style}_back.png"))
    for hat in HATS:
        print(build_sheet(lambda d, p, h=hat: draw_hat(h, d, p)).save(f"{out}hat_{hat}.png"))
        if hat == "dev_cap":
            continue                     # the secret dev_hat item has its own icon
        # Bag icon: the hat seen from the front, centred in 16x16.
        icon = Canvas(16, 16)
        frame = draw_hat(hat, "down", Pose())
        xs = [x for x in range(FW) for y in range(FH) if frame.get_alpha(x, y)]
        ys = [y for x in range(FW) for y in range(FH) if frame.get_alpha(x, y)]
        ox = (16 - (max(xs) - min(xs) + 1)) // 2 - min(xs)
        oy = (16 - (max(ys) - min(ys) + 1)) // 2 - min(ys)
        icon.blit(frame, ox, oy)
        print(icon.save(f"assets/sprites/items/hat_{hat}.png"))
    print(shadow().save(f"{out}shadow.png"))


if __name__ == "__main__":
    main()
