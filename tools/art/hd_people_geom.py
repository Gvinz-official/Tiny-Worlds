"""Shared geometry, poses and shading helpers for the HD player character.

Everything here is in texels of a 48x64 frame (2 texels per world unit).
The feet stand on row 61 (outline on 62, the game's FEET point), the body is
centred on the line x = 24. Side frames face LEFT.

Every layer (body, outfit, hair, hat) asks these helpers where the head,
hands and feet are, so the layers always line up.
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field

from canvas import Canvas
import palette

FW, FH = 48, 64
COLS = 6
ANIMS = [("idle", 4), ("walk", 6), ("run", 6), ("action", 4)]
DIRS = ["down", "up", "side"]

# Fixed (never recoloured) colours used by the character layers.
palette.register({
    "hd_ppl_line": "#3B2A33",      # outline, bottom / right side
    "hd_ppl_line_lt": "#5C4350",   # outline, top / left side
    "hd_ppl_eye": "#2E2636",       # pupils
    "hd_ppl_iris": "#5D5480",      # lower iris glint
    "hd_ppl_mouth": "#A4505A",     # mouth
    "hd_ppl_shoe_hi": "#B07A50",   # shoe highlight
})

KEYS = ("key_1", "key_2", "key_3", "key_4")
HEAD_RY = 11.0
FOOT_Y = 61            # lowest shoe row


def head_rx(direction: str) -> float:
    return 11.5 if direction == "side" else 12.0


@dataclass
class Pose:
    bob: int = 0                 # upper body vertical shift (feet stay)
    # down / up: per-leg foot offset (+ = toward the viewer, - = lifted)
    foot_l: int = 0
    foot_r: int = 0
    # down / up: per-hand vertical offset and inward shift
    hand_l: int = 0
    hand_r: int = 0
    hand_in: int = 0
    # side: leg stride (front = near leg) and lift; arm swing angles (deg)
    front_dx: int = 0
    front_lift: int = 0
    back_dx: int = 0
    back_lift: int = 0
    arm_front: float = 0.0
    arm_back: float = 0.0
    lean: int = 0                # side: whole upper body shift (- = forward)
    hair_lag: int = 0            # long hair / ponytail ends trail behind the bob
    blink: bool = False
    extra: dict = field(default_factory=dict)


def pose_for(anim: str, direction: str, f: int) -> Pose:
    side = direction == "side"
    if anim == "idle":
        bob = [0, 0, 1, 1][f]
        return Pose(bob=bob, hair_lag=[0, 0, 1, 0][f], blink=(f == 3),
                    hand_l=[0, 0, 1, 1][f], hand_r=[0, 0, 1, 1][f],
                    arm_front=[2, 2, 0, 0][f], arm_back=[-2, -2, 0, 0][f])
    if anim == "walk":
        bob = [0, 0, -1, 0, 0, -1][f]
        lag = [0, 1, 1, 0, 1, 1][f]
        if side:
            fdx, flift, bdx, blift = [(-5, 0, 5, 0), (-3, 0, 2, 1), (0, 0, -1, 3),
                                      (5, 0, -5, 0), (2, 1, -3, 0), (-1, 3, 0, 0)][f]
            swing = [-26, -14, 0, 26, 14, 0][f]
            return Pose(bob=bob, front_dx=fdx, front_lift=flift, back_dx=bdx, back_lift=blift,
                        arm_front=-swing, arm_back=swing, hair_lag=lag)
        fl, fr = [(1, -2), (1, -1), (0, -3), (-2, 1), (-1, 1), (-3, 0)][f]
        return Pose(bob=bob, foot_l=fl, foot_r=fr, hand_l=max(-2, min(2, -fl)),
                    hand_r=max(-2, min(2, -fr)), hair_lag=lag)
    if anim == "run":
        bob = [1, 0, -1, 1, 0, -1][f]
        lag = [-1, 1, 2, -1, 1, 2][f]
        if side:
            fdx, flift, bdx, blift = [(-7, 0, 6, 2), (-4, 0, 3, 4), (0, 1, -2, 5),
                                      (6, 2, -7, 0), (3, 4, -4, 0), (-2, 5, 0, 1)][f]
            swing = [-45, -25, 5, 45, 25, -5][f]
            return Pose(bob=bob, front_dx=fdx, front_lift=flift, back_dx=bdx, back_lift=blift,
                        arm_front=-swing, arm_back=swing, lean=-1, hair_lag=lag)
        fl, fr = [(1, -3), (0, -4), (0, -1), (-3, 1), (-4, 0), (-1, 0)][f]
        hl, hr = [(-3, 3), (-2, 2), (0, 0), (3, -3), (2, -2), (0, 0)][f]
        return Pose(bob=bob, foot_l=fl, foot_r=fr, hand_l=hl, hand_r=hr, hair_lag=lag)
    # action: wind up, raise, strike, recover (clearing / gathering)
    bob = [0, -1, 1, 0][f]
    if side:
        return Pose(bob=bob, arm_front=[100, 128, 62, 25][f], arm_back=[80, 110, 45, 10][f],
                    lean=[0, 1, -1, 0][f], front_dx=[0, 0, -3, -3][f], back_dx=[0, 0, 2, 2][f],
                    hair_lag=[0, 1, -1, 0][f])
    dy = [-8, -12, 2, 0][f]
    return Pose(bob=bob, hand_l=dy, hand_r=dy, hand_in=[2, 3, 4, 1][f],
                blink=(f == 2), hair_lag=[0, 1, -1, 0][f])


# --- landmarks ------------------------------------------------------------------

def head_center(direction: str, p: Pose) -> tuple[float, float]:
    cx = 24.0 - (1.0 if direction == "side" else 0.0) + p.lean
    return cx, 25.0 + p.bob


def torso_box(direction: str, p: Pose) -> tuple[int, int, int, int]:
    """x0, x1 (inclusive columns), top row, waist row."""
    if direction == "side":
        return 17 + p.lean, 30 + p.lean, 36 + p.bob, 50 + p.bob
    return 16, 31, 36 + p.bob, 50 + p.bob


def arm_points(direction: str, p: Pose) -> list[tuple[str, tuple[float, float], tuple[float, float]]]:
    """(which, shoulder, hand) for each arm, back-most first.
    Down/up: 'l' and 'r'. Side: 'back' then 'front'."""
    dy = p.bob
    if direction == "side":
        out = []
        for which, ang in (("back", p.arm_back), ("front", p.arm_front)):
            sx = 24.5 + p.lean + (1.5 if which == "back" else 0.0)
            sy = 39.0 + dy
            a = math.radians(ang)
            length = 8.5
            hx = sx - math.sin(a) * length
            hy = sy + math.cos(a) * length
            out.append((which, (sx, sy), (hx, hy)))
        return out
    left_hand = (14.0 + p.hand_in * 0.6, 47.0 + dy + p.hand_l)
    right_hand = (34.0 - p.hand_in * 0.6, 47.0 + dy + p.hand_r)
    return [("l", (14.5, 39.5 + dy), left_hand), ("r", (33.5, 39.5 + dy), right_hand)]


def leg_points(direction: str, p: Pose) -> list[tuple[str, tuple[float, float], tuple[float, float]]]:
    """(which, hip, ankle) for each leg, back-most first. The shoe sits below
    the ankle: its sole is on FOOT_Y + foot offset."""
    hip_y = 49.0 + p.bob
    if direction == "side":
        out = []
        for which, dx, lift in (("back", p.back_dx, p.back_lift), ("front", p.front_dx, p.front_lift)):
            hx = 24.0 + p.lean * 0.5 + (1.5 if which == "back" else -1.0)
            out.append((which, (hx, hip_y), (24.0 + dx + (1.0 if which == "back" else -1.0), 57.5 - lift)))
        return out
    return [("l", (20.0, hip_y), (20.0, 57.5 + p.foot_l)), ("r", (28.0, hip_y), (28.0, 57.5 + p.foot_r))]


# --- maths ---------------------------------------------------------------------------

def in_ellipse(x: int, y: int, cx: float, cy: float, rx: float, ry: float) -> bool:
    dx = (x + 0.5 - cx) / rx
    dy = (y + 0.5 - cy) / ry
    return dx * dx + dy * dy <= 1.0


def seg_dist(px: float, py: float, a: tuple[float, float], b: tuple[float, float]) -> tuple[float, float]:
    """Distance from a point to segment ab, and t along it (0..1)."""
    ax, ay = a
    bx, by = b
    vx, vy = bx - ax, by - ay
    ll = vx * vx + vy * vy
    t = 0.0 if ll == 0 else max(0.0, min(1.0, ((px - ax) * vx + (py - ay) * vy) / ll))
    qx, qy = ax + vx * t, ay + vy * t
    return math.hypot(px - qx, py - qy), t


def capsule_pixels(a, b, r: float) -> dict[tuple[int, int], tuple[float, float]]:
    """Pixels of a rounded limb from a to b. Value: (signed side, t) where
    side < 0 is the top/left (lit) side of the limb axis."""
    out = {}
    x0 = int(min(a[0], b[0]) - r - 1)
    x1 = int(max(a[0], b[0]) + r + 1)
    y0 = int(min(a[1], b[1]) - r - 1)
    y1 = int(max(a[1], b[1]) + r + 1)
    vx, vy = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(vx, vy) or 1.0
    # normal pointing to the lit (top-left) side
    nx, ny = -vy / ln, vx / ln
    if nx + ny > 0:
        nx, ny = -nx, -ny
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            d, t = seg_dist(x + 0.5, y + 0.5, a, b)
            if d <= r:
                side = (x + 0.5 - a[0]) * nx + (y + 0.5 - a[1]) * ny
                out[(x, y)] = (-side / r, t)
    return out


def sphere_light(x: int, y: int, cx: float, cy: float, rx: float, ry: float) -> float:
    """Lambert light on an ellipsoid lit from the top-left (0 = dark, 1 = lit)."""
    nx = (x + 0.5 - cx) / rx
    ny = (y + 0.5 - cy) / ry
    nz2 = 1.0 - nx * nx - ny * ny
    nz = math.sqrt(nz2) if nz2 > 0 else 0.0
    lx, ly, lz = -0.55, -0.62, 0.56
    return max(0.0, nx * lx + ny * ly + nz * lz)


def hash01(*vals: int) -> float:
    h = 2166136261
    for v in vals:
        h = ((h ^ (v & 0xFFFF)) * 16777619) & 0xFFFFFFFF
    return (h % 1000) / 1000.0


# --- outlines ----------------------------------------------------------------------

def outline2(c: Canvas, light: str = "hd_ppl_line_lt", dark: str = "hd_ppl_line",
             skip=None) -> None:
    """Selective two-tone outline: lighter on the top/left of a shape, darker
    on its bottom/right. `skip(x, y)` returns True where no line is wanted."""
    targets = []
    for y in range(c.height):
        for x in range(c.width):
            if c.get_alpha(x, y):
                continue
            right = c.get_alpha(x + 1, y) > 0
            below = c.get_alpha(x, y + 1) > 0
            left = c.get_alpha(x - 1, y) > 0
            above = c.get_alpha(x, y - 1) > 0
            if not (right or below or left or above):
                continue
            if skip and skip(x, y):
                continue
            # The pixel is on the top/left side of the shape when the shape
            # is to its right or below it (and not also on the other side).
            lit = (right or below) and not (left or above)
            targets.append((x, y, light if lit else dark))
    for x, y, col in targets:
        c.set(x, y, col)


def clear(c: Canvas, x: int, y: int) -> None:
    if c.inside(x, y):
        c.px[x, y] = (0, 0, 0, 0)


def build_sheet(draw_frame) -> Canvas:
    sheet = Canvas(FW * COLS, FH * len(ANIMS) * len(DIRS))
    for ai, (anim, frames) in enumerate(ANIMS):
        for di, direction in enumerate(DIRS):
            row = ai * len(DIRS) + di
            for f in range(frames):
                sheet.blit(draw_frame(direction, pose_for(anim, direction, f)), f * FW, row * FH)
    return sheet
