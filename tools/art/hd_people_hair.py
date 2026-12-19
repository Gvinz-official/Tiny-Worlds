"""HD hairstyles for the player character (front and back layers).

Each style is a mask in head-local coordinates (u, v = texels from the head
centre), split into the part drawn over the face/body (front) and the part
drawn behind the body (back). Painting is shared: the mass is lit like a
ball from the top-left, broken into strands that fan out from the parting,
so the light band becomes a row of lit lock tops instead of a flat stripe.
Only the recolour keys key_1..key_4 are used, plus the fixed outline.
"""

from __future__ import annotations

import math

from canvas import Canvas
import hd_people_hats  # noqa: F401  (registers the tie's red shades)
from hd_people_geom import FH, FW, HEAD_RY, Pose, clear, hash01, head_center, head_rx, in_ellipse, outline2

HAIR_STYLES = ["short", "spiky", "bob", "long", "ponytail", "curly"]


def saw(u: float, width: float, depth: float, phase: float = 0.0) -> float:
    """Pointed locks: 0 at a lock tip, `depth` between locks."""
    t = ((u + phase) / width) % 1.0
    return depth * (1.0 - abs(t * 2.0 - 1.0))


def in_cap(u: float, v: float, rx: float, ry: float, grow: float = 1.6) -> bool:
    a = (u / (rx + grow)) ** 2
    b = ((v + 0.8) / (ry + grow - 0.2)) ** 2
    return a + b <= 1.0


def spikes(fu: float, fv: float, rx: float, tilt: float = 0.0) -> bool:
    """Crown with big pointed spikes: the cap edge is pushed out by up to 5
    texels at each spike tip (upper half of the head only)."""
    if fv > -3.0:
        return False
    su = fu + tilt * (fv + 3.0)
    lift = 5.0 - saw(su, 6.0, 5.0, 3.0)
    a = (fu / (rx + 1.8)) ** 2
    b = ((fv + 0.8 + lift * min(1.0, (-fv - 3.0) / 6.0)) / (HEAD_RY + 1.4)) ** 2
    return a + b <= 1.0


# --- masks ---------------------------------------------------------------------------

def masks_down(style: str, rx: float, lag: int):
    front, back = set(), set()
    for v in range(-17, 30):
        for u in range(-17, 17):
            fu, fv = u + 0.5, v + 0.5
            cap = in_cap(fu, fv, rx, HEAD_RY, 2.4 if style == "curly" else 1.6)
            face = abs(fu) < 9.6
            if style == "curly":
                ang = math.atan2(fv + 1, fu)
                cap = cap or (in_cap(fu, fv, rx, HEAD_RY, 3.4) and math.cos(ang * 9) > 0.1)
            if style == "short":
                fr = -3.5 - saw(fu, 5.0, 2.5, 1.5) + (1 if fu < -4 else 0)
                if cap and ((face and fv <= fr) or (not face and fv <= 1.5)):
                    front.add((u, v))
            elif style == "spiky":
                fr = -2.5 - saw(fu, 4.0, 3.5, 2.0)
                if cap and ((face and fv <= fr) or (not face and fv <= 1.0)):
                    front.add((u, v))
                if spikes(fu, fv, rx):
                    front.add((u, v))
            elif style == "bob":
                fr = -2.0 - saw(fu, 3.0, 1.0)
                wide = (fu / (rx + 2.6)) ** 2 + ((fv + 0.8) / (HEAD_RY + 1.4)) ** 2 <= 1.0
                if cap and face and fv <= fr:
                    front.add((u, v))
                elif not face and (cap or (wide and fv > -2)) and fv <= 8.5 - saw(fu, 3, 1):
                    front.add((u, v))
                elif abs(fu) < 14.2 and abs(fu) >= 8.5 and 0 < fv <= 8.5 - saw(fu, 3, 1):
                    front.add((u, v))
            elif style == "long":
                fr = -2.5 - saw(fu, 4.0, 2.0, 1.0) - (2.0 if fu > 2 else 0)
                if cap and face and fv <= fr:
                    front.add((u, v))
                elif cap and not face:
                    front.add((u, v))
                elif 9.0 <= abs(fu) < 13.4 and 0 <= fv <= 14 - saw(fu, 2.5, 2):
                    front.add((u, v))
                # long fall behind the shoulders
                if abs(fu) < 13.5 - max(0, fv - 20) * 0.45 and 0 <= fv <= 28 + lag - saw(fu, 3, 2):
                    back.add((u, v))
            elif style == "ponytail":
                fr = -3.0 - saw(fu, 4.5, 2.0, 0.5)
                if cap and ((face and fv <= fr) or (not face and fv <= 2.0)):
                    front.add((u, v))
                # the tail peeks out on the right
                if 10 <= fu <= 15.0 - max(0, fv - 4) * 0.3 and -6 <= fv <= 10 + lag:
                    back.add((u, v))
            elif style == "curly":
                fr = -3.0 - (1.2 if math.cos(fu * 1.25) > 0.3 else 0)
                side = 5.0 - (1.5 if math.cos(fv * 1.3) > 0.5 else 0)
                if cap and ((face and fv <= fr) or (not face and fv <= side)):
                    front.add((u, v))
                if 8 <= abs(fu) <= 15 and 0 <= fv <= 9 and (fu / 15.5) ** 2 + ((fv - 2) / 8) ** 2 <= 1:
                    back.add((u, v))
    return front, back


def masks_up(style: str, rx: float, lag: int):
    front, back = set(), set()
    for v in range(-17, 30):
        for u in range(-17, 17):
            fu, fv = u + 0.5, v + 0.5
            grow = 2.4 if style == "curly" else 1.6
            cap = in_cap(fu, fv, rx, HEAD_RY, grow)
            if style == "curly":
                ang = math.atan2(fv + 1, fu)
                cap = cap or (in_cap(fu, fv, rx, HEAD_RY, 3.4) and math.cos(ang * 9) > 0.1)
            if style in ("short", "spiky"):
                if cap and fv <= 6.5 - saw(fu, 4.0, 2.0):
                    front.add((u, v))
                if style == "spiky" and spikes(fu, fv, rx):
                    front.add((u, v))
            elif style == "ponytail":
                if cap and fv <= 6.5 - saw(fu, 4.0, 1.5):
                    front.add((u, v))
                tail_x = fu - lag * 0.4 * max(0.0, fv - 4.0) / 10.0
                width = 3.2 - max(0.0, fv - 6.0) * 0.22
                if abs(tail_x) <= width and 0.0 <= fv <= 17 + lag:
                    front.add((u, v))
            elif style == "bob":
                if (fu / (rx + 2.6)) ** 2 + ((fv + 0.8) / (HEAD_RY + 1.6)) ** 2 <= 1.0 and fv <= 8.5 - saw(fu, 3, 1):
                    front.add((u, v))
            elif style == "long":
                # From behind: the fall narrows below the head so the
                # shoulders show, and ends in pointed locks (not a block).
                if fv <= 0:
                    width = rx + 1.4
                elif fv <= 7:
                    width = rx + 1.4 - (rx + 1.4 - 8.2) * (fv / 7.0)
                else:
                    width = 8.2 - (fv - 7.0) * 0.12
                end = 21 + lag - saw(fu, 3.4, 3.5, 1.7)
                if cap or (abs(fu) < width and 0 <= fv <= end):
                    front.add((u, v))
            elif style == "curly":
                if cap and fv <= 8.0 - (1.5 if math.cos(fu * 1.25) > 0.3 else 0):
                    front.add((u, v))
    return front, back


def masks_side(style: str, rx: float, lag: int):
    """Facing left: negative u is the face side."""
    front, back = set(), set()
    for v in range(-17, 30):
        for u in range(-17, 17):
            fu, fv = u + 0.5, v + 0.5
            grow = 2.4 if style == "curly" else 1.6
            cap = in_cap(fu + 0.5, fv, rx, HEAD_RY, grow)
            if style == "curly":
                ang = math.atan2(fv + 1, fu)
                cap = cap or (in_cap(fu, fv, rx, HEAD_RY, 3.4) and math.cos(ang * 9) > 0.1)
            facing = fu < 0.5
            ear = (fu - 3.0) ** 2 / 9 + (fv - 2.5) ** 2 / 12 <= 1.0
            if style in ("short", "spiky", "ponytail"):
                fr = -3.0 - saw(fu, 4.0, 2.0, 1.0)
                if cap and ((facing and fv <= fr) or (fu > 2.5 and (fv <= 0.5 or (fv <= 5.5 - saw(fv, 3, 1) and fu > 5.0)) and not ear)):
                    front.add((u, v))
                if cap and 0.5 <= fu <= 2.5 and fv <= 2.5:
                    front.add((u, v))   # sideburn in front of the ear
                if style == "spiky" and spikes(fu + 0.5, fv, rx, tilt=0.5):
                    front.add((u, v))
                if style == "ponytail":
                    # tied high at the back, hanging down in a soft curve
                    t = max(0.0, fv + 5.0)
                    tx = 11.5 + min(t, 5.0) * 0.5 + max(0.0, t - 7.0) * 0.12 * (1 + lag)
                    width = 2.6 - max(0.0, fv - 4.0) * 0.18 + (0.6 if fv < -2 else 0)
                    if -6.5 <= fv <= 12 + lag and abs(fu - tx) <= width:
                        front.add((u, v))
            elif style == "bob":
                fr = -2.0 - saw(fu, 3.0, 1.0)
                wide = ((fu + 0.5) / (rx + 2.4)) ** 2 + ((fv + 0.8) / (HEAD_RY + 1.4)) ** 2 <= 1.0
                if cap and facing and fv <= fr:
                    front.add((u, v))
                elif not facing and (cap or wide) and fv <= 8.5 - saw(fu, 3, 1):
                    front.add((u, v))
            elif style == "long":
                fr = -2.5 - saw(fu, 4.0, 2.0, 1.0)
                if cap and facing and fv <= fr:
                    front.add((u, v))
                elif cap and not facing:
                    front.add((u, v))
                if -2 <= fu <= 13.5 - max(0, fv - 16) * 0.3 + lag * 0.5 and 0 <= fv <= 28 + lag - saw(fu, 3, 2):
                    back.add((u, v))
            elif style == "curly":
                fr = -3.0 - (1.2 if math.cos(fu * 1.25) > 0.3 else 0)
                if cap and ((facing and fv <= fr) or (not facing and fv <= 6.0 - (1.5 if math.cos(fv * 1.3) > 0.5 else 0))):
                    front.add((u, v))
    return front, back


# --- painting --------------------------------------------------------------------------

def paint(pixels: set, cx: float, cy: float, rx: float, direction: str, style: str, deep: bool) -> Canvas:
    c = Canvas(FW, FH)
    if not pixels:
        return c
    part_u = -3.5 if direction == "down" else (2.0 if direction == "side" else 0.0)
    part_v = -13.0 if direction != "up" else -16.0
    if direction == "up":
        part_v = -2.0       # crown whorl seen from behind
    rxh, ryh = rx + 2.0, HEAD_RY + 2.0
    top = min(v for _, v in pixels)
    for (u, v) in pixels:
        fu, fv = u + 0.5, v + 0.5
        nx = max(-1.0, min(1.0, fu / rxh))
        outside = (fu / rxh) ** 2 + ((fv + 1.0) / ryh) ** 2 > 0.8
        if (fv > 3.0 and outside) or (direction == "up" and fv > 0) or (outside and fv > -8 and abs(fu) > rxh):
            # hanging locks: each run of hair across a row is lit like a
            # cylinder (left lit, right shaded), darker further down
            a = b = u
            while (a - 1, v) in pixels:
                a -= 1
            while (b + 1, v) in pixels:
                b += 1
            t = (u - a + 0.5) / (b - a + 1)
            light = 0.86 - 0.62 * t - 0.01 * max(0.0, fv - 3.0)
            if direction == "up" and b - a > 8:
                # a wide fall from behind reads as several locks, each one
                # a little cylinder, on top of the overall left-lit shape
                lock = ((fu + 100.0) % 4.5) / 4.5
                light = 0.55 * light + 0.45 * (0.95 - 0.7 * lock)
        else:
            ny = max(-1.0, min(0.95, (fv + 1.0) / ryh))
            nz2 = 1.0 - nx * nx - ny * ny
            nz = math.sqrt(nz2) if nz2 > 0 else 0.05
            light = max(0.0, nx * -0.55 + ny * -0.62 + nz * 0.56)
        # strands fanning out from the parting
        ang = math.atan2(fu - part_u, fv - part_v)
        dist = math.hypot(fu - part_u, fv - part_v)
        step = 0.26 if style != "curly" else 0.5
        sid = math.floor(ang / step)
        if style == "curly":
            # round curls: each 5x5 cell is a little lit ball
            col = int((fu + 100) // 5)
            oy = 2.5 if col % 2 else 0.0
            row = int((fv + 100 + oy) // 5)
            gx = (fu + 100) % 5.0 - 2.5 - (hash01(col, row) - 0.5)
            gy = (fv + 100 + oy) % 5.0 - 2.5 - (hash01(row, col, 7) - 0.5)
            if gx * gx + gy * gy < 2.6 and gx + gy < 0.5:
                light += 0.16       # lit top-left of each curl
            elif gx + gy > 2.2:
                light -= 0.16       # shadow tucked under it
        elif dist > 4:
            light += (hash01(sid, len(style)) - 0.5) * 0.22
        key = 4
        if light > 0.8:
            key = 1
        elif light > 0.5:
            key = 2
        elif light > 0.24:
            key = 3
        # dark gap between strands in the lit/mid parts, away from the parting
        nxt = math.floor(math.atan2(fu + 1 - part_u, fv - part_v) / step)
        if nxt != sid and key <= 2 and dist > 7 and style != "curly" and hash01(sid, v // 3) > 0.35:
            key += 1
        # lock tips and the underside are darker
        if (u, v + 1) not in pixels:
            key = max(key, 3)
        if deep:
            key = min(4, key + 1)
        c.set(int(cx) + u, int(cy) + v, f"key_{key}")
    return c


def tie(c: Canvas, direction: str, x: int, y: int) -> None:
    """A red hair tie where the ponytail is gathered."""
    if direction == "up":
        pts = [(x - 3, y), (x - 2, y), (x - 1, y), (x, y), (x + 1, y), (x + 2, y)]
        lit = 3
    else:
        pts = [(x + 11, y - 5), (x + 12, y - 5), (x + 13, y - 4), (x + 12, y - 4), (x + 11, y - 4)]
        lit = 2
    for i, (px, py) in enumerate(pts):
        c.set(px, py, "flower_red" if i < lit else "hd_hat_red_3")


def hair_layer(style: str, direction: str, p: Pose, front: bool) -> Canvas:
    cx, cy = head_center(direction, p)
    rx = head_rx(direction)
    lag = p.hair_lag
    if direction == "down":
        f, b = masks_down(style, rx, lag)
    elif direction == "up":
        f, b = masks_up(style, rx, lag)
    else:
        f, b = masks_side(style, rx, lag)
    pixels = f if front else b
    if not front:
        pixels = pixels - f if direction != "up" else pixels
    c = paint(pixels, cx, cy, rx, direction, style, deep=not front)
    if not pixels:
        return c
    outline2(c, "key_4")
    if style == "ponytail" and front and direction != "down":
        tie(c, direction, int(cx), int(cy))
    if front and direction != "up":
        # No outline where hair lies over the face: the hair's own shade
        # marks that edge, so the eyes stay clear of dark lines.
        top = int(cy) + min(v for _, v in pixels)
        for y in range(FH):
            for x in range(FW):
                if c.px[x, y][3] and (x - int(cx), y - int(cy)) not in pixels and \
                        in_ellipse(x, y, cx, cy, rx - 0.6, HEAD_RY - 0.6) and y > top + 3:
                    clear(c, x, y)
    return c
