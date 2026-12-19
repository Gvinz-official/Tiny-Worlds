"""Layered player character sprite sheets (HD, 48x64 frames).

Every layer is drawn with recolour keys (key_1..key_4 = highlight, base,
shade, deep) where the player can pick colours; a palette-swap shader maps
the keys to the chosen ramp at runtime. Fixed colours (eyes, mouth, blush,
shoes, belts, buttons, outlines) are drawn directly.

Sheet layout (shared by every layer, must match CharacterVisual.gd):
  frame 48x64, feet on row 62 (shoe soles on 61), body centred on x = 24
  columns = frame index (max 6)
  rows    = anim * 3 + dir   anims: idle(4) walk(6) run(6) action(4)
                             dirs: down, up, side
  side frames face LEFT; the game mirrors them for RIGHT.

Outputs (assets/sprites/characters/):
  body_f.png body_m.png                  skin layer (head, face, neck, hands)
  outfit_<style>.png                     clothes, legs and shoes
  hair_<style>_front.png / _back.png     hair in front of / behind the body
  hat_<id>.png                           hats (fixed colours, over the hair)
  shadow.png
The hats' 16x16 bag icons keep their original art (hd_people_icons.py).
"""

from __future__ import annotations

from canvas import Canvas
from hd_people_geom import (
    ANKLE_Y, CROTCH_Y, FW, FH, FOOT_Y, HEAD_RY, SHOULDER_Y, WAIST_Y, Pose, arm_points, build_sheet,
    capsule_pixels, clear, head_center, head_rx, in_ellipse, leg_points, leg_radius, outline2,
    sphere_light, tapered_pixels, torso_rows,
)
from hd_people_hair import HAIR_STYLES, hair_layer
from hd_people_hats import HATS, draw_hat
from hd_people_icons import save_icons

OUTFIT_STYLES = ["tunic", "dress", "overalls", "hoodie"]


# --- body (skin layer) -------------------------------------------------------

def hand_pixels(direction: str, p: Pose, gender: str = "m") -> dict[str, set]:
    """Hand discs per arm id; the outfit cuts them out of the torso."""
    out = {}
    for which, _shoulder, (hx, hy) in arm_points(direction, p, gender):
        px = set()
        for y in range(int(hy) - 4, int(hy) + 5):
            for x in range(int(hx) - 4, int(hx) + 5):
                if in_ellipse(x, y, hx, hy, 2.6, 2.5):
                    px.add((x, y))
        out[which] = px
    return out


def draw_hand(c: Canvas, pixels: set, hx: float, hy: float, back: bool) -> None:
    for x, y in pixels:
        light = sphere_light(x, y, hx, hy, 2.6, 2.5)
        key = "key_1" if light > 0.8 else ("key_2" if light > 0.45 else "key_3")
        if back:
            key = {"key_1": "key_2", "key_2": "key_3", "key_3": "key_3"}[key]
        c.set(x, y, key)


EYE_F = ["eee", "wee", "eei", ".e."]
EYE_M = ["eee", "wee", "eei", ".e."]


def draw_eye(c: Canvas, x: int, y: int, female: bool, blink: bool, mirror: bool, profile: bool) -> None:
    """3x4 eye at its top-left corner; the highlight always sits top-left."""
    if blink:
        for i in range(3 if not profile else 2):
            c.set(x + i, y + 2, "hd_ppl_eye")
        c.set(x + (3 if mirror else -1) if not profile else x - 1, y + 1, "hd_ppl_eye") if female else None
        return
    rows = [r[:2] for r in EYE_F] if profile else EYE_F
    if profile:
        rows = ["ee", "we", "ei", "e."]
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            col = {"e": "hd_ppl_eye", "w": "white", "i": "hd_ppl_iris"}.get(ch)
            if col:
                c.set(x + i, y + j, col)
    if female:
        # one lash flicking out at the outer corner
        if profile:
            c.set(x - 1, y, "hd_ppl_eye")
            c.set(x - 2, y - 1, "hd_ppl_eye")
        elif mirror:
            c.set(x + 3, y, "hd_ppl_eye")
            c.set(x + 4, y - 1, "hd_ppl_eye")
        else:
            c.set(x - 1, y, "hd_ppl_eye")
            c.set(x - 2, y - 1, "hd_ppl_eye")


def draw_face(c: Canvas, direction: str, p: Pose, female: bool) -> None:
    cx, cy = head_center(direction, p)
    ey = int(cy) + 2
    if direction == "down":
        for ex, mirror in ((17, False), (28, True)):
            draw_eye(c, ex, ey, female, p.blink, mirror, False)
        # brows (often hidden by the fringe)
        for bx in (17, 28):
            c.hline(bx, bx + 2, ey - 3, "key_4")
            if not female:
                c.hline(bx, bx + 2, ey - 2, "key_3")
        # blush, nose glint, mouth
        c.hline(14, 16, ey + 5, "flower_pink")
        c.hline(31, 33, ey + 5, "flower_pink")
        c.set(24, ey + 4, "key_3")
        c.hline(23, 24, ey + 7, "hd_ppl_mouth")
        if female:
            c.set(22, ey + 6, "key_3")
            c.set(25, ey + 6, "key_3")
    elif direction == "side":
        ex = int(cx) - 8
        draw_eye(c, ex, ey, female, p.blink, False, True)
        c.hline(ex, ex + 2, ey - 3, "key_4")
        c.hline(ex + 1, ex + 3, ey + 5, "flower_pink")
        # little nose bump and mouth
        nx = int(cx - head_rx(direction)) - 1
        while not c.get_alpha(nx + 1, ey + 3):
            nx += 1
        c.set(nx, ey + 3, "key_2")
        c.set(nx, ey + 4, "key_3")
        mx = nx + 2
        while not c.get_alpha(mx - 1, ey + 7):
            mx += 1
        c.set(mx + 1, ey + 7, "hd_ppl_mouth")
        c.set(mx + 2, ey + 6, "key_3")


def draw_body(direction: str, p: Pose, female: bool) -> Canvas:
    c = Canvas(FW, FH)
    cx, cy = head_center(direction, p)
    rx = head_rx(direction)
    hands = hand_pixels(direction, p, "f" if female else "m")
    arms = arm_points(direction, p, "f" if female else "m")
    # Back hand under everything; the others are drawn after the head.
    for which, _s, (hx, hy) in arms:
        if which == "back":
            draw_hand(c, hands[which], hx, hy, back=True)
    # Neck (mostly under the collar, shaded by the chin).
    nw = 5 if female else 7
    nx0 = int(cx) - nw // 2 if direction != "side" else int(cx) - 1
    neck_end = SHOULDER_Y + p.bob + 2
    c.rect(nx0, int(cy) + 9, nw, neck_end - int(cy) - 8, "key_3")
    c.rect(nx0, int(cy + HEAD_RY) - 1, nw, 2, "key_4")
    if direction == "down":
        c.vline(nx0, int(cy) + 11, neck_end, "key_2")   # lit side of the neck
    # Ears (down: both, side: one, up: both from behind).
    if direction in ("down", "up"):
        ears = [(cx - rx + 0.3, cy + 2.5), (cx + rx - 0.3, cy + 2.5)]
    else:
        ears = [(cx + 3.0, cy + 2.5)]
    for ex, ey in ears:
        for y in range(int(ey) - 4, int(ey) + 4):
            for x in range(int(ex) - 3, int(ex) + 4):
                if in_ellipse(x, y, ex, ey, 2.2, 3.0):
                    c.set(x, y, "key_2" if x + 0.5 < ex else "key_3")
    # Head: flat base, highlight high on the left, shade rim bottom/right.
    for y in range(FH):
        for x in range(FW):
            if not in_ellipse(x, y, cx, cy, rx, HEAD_RY):
                continue
            key = "key_2"
            if not in_ellipse(x, y, cx - 1.3, cy - 1.4, rx, HEAD_RY):
                key = "key_4" if (y > cy + 8 and not in_ellipse(x, y, cx - 2.2, cy - 2.4, rx, HEAD_RY)) else "key_3"
            elif in_ellipse(x, y, cx - 4.5, cy - 4.0, rx * 0.42, HEAD_RY * 0.36):
                key = "key_1"
            c.set(x, y, key)
    if direction == "side":
        ex, ey = ears[0]
        c.set(int(ex), int(ey), "key_3")
        c.set(int(ex), int(ey) + 1, "key_3")
        c.set(int(ex) + 1, int(ey) - 1, "key_3")
    draw_face(c, direction, p, female)
    for which, _s, (hx, hy) in arms:
        if which != "back":
            draw_hand(c, hands[which], hx, hy, back=False)
    outline2(c, "key_4")
    return c


# --- outfit ----------------------------------------------------------------------

PANTS = {  # (lit, base, shade) for the legs of each style
    "tunic": ("key_2", "key_3", "key_4"),
    "dress": ("key_3", "key_4", "key_4"),
    "overalls": ("key_1", "key_2", "key_3"),
    "hoodie": ("key_2", "key_3", "key_4"),
}
SKIRT_END = 68          # dress hem row (just above the knee), before the bob


def draw_leg(c: Canvas, hip, ankle, tones, back: bool, gender: str) -> None:
    lit, base, shade = tones
    if back:
        lit, base = base, shade
    pix = tapered_pixels(hip, ankle, lambda t: leg_radius(gender, t))
    for (x, y), (side, t) in pix.items():
        key = lit if side < -0.35 else (shade if side > 0.45 else base)
        if 0.47 < t < 0.53 and side > -0.2 and not back:
            key = shade                         # knee crease
        c.set(x, y, key)


def draw_shoe(c: Canvas, ax: float, sole: int, direction: str, style: str, back: bool, gender: str) -> None:
    x = round(ax)
    body = "soil" if back else "dark_wood"
    hi = "dark_wood" if back else "hd_ppl_shoe_hi"
    if style == "dress":
        body = "soil_dark" if back else "soil"
        hi = "soil" if back else "dark_wood"
    small = gender == "f"
    if direction == "side":
        length = 6 if small else 8
        c.rect(x - 4, sole - 2, length, 2, body)       # foot, toe pointing left
        c.rect(x - 2, sole - 3, length - 2, 1, body)
        if not small:
            c.rect(x - 1, sole - 4, 4, 1, body)        # boot cuff
        c.hline(x - 3, x - 1, sole - 2, hi)
        c.hline(x - 4, x + length - 5, sole, "soil_dark")
        if style == "dress":
            c.hline(x - 2, x + 1, sole - 3, "soil_dark")    # strap
    else:
        half = 3 if small else 4
        c.rect(x - half, sole - 2, half * 2, 2, body)
        c.rect(x - half + 1, sole - 3, half * 2 - 2, 1, body)
        if not small:
            c.rect(x - 2, sole - 4, 4, 1, body)
        if direction == "down":
            c.hline(x - half + 1, x - 1, sole - 2, hi)
            c.set(x - 1, sole - 3, hi)
            if style == "dress":
                c.hline(x - 2, x + 1, sole - 3, "soil_dark")
        c.hline(x - half, x + half - 1, sole, "soil_dark")
        if direction == "up":
            c.hline(x - half, x + half - 1, sole - 1, "soil_dark")


def shade_key(u: float) -> str:
    if u < 0.2:
        return "key_1"
    if u > 0.88:
        return "key_4"
    if u > 0.7:
        return "key_3"
    return "key_2"


def torso_pixels(direction: str, p: Pose, gender: str, bottom: int) -> dict[tuple[int, int], str]:
    """Shaded torso (cylinder lit from the left), shoulders down to `bottom`."""
    rows = torso_rows(direction, p, gender)
    top = min(rows)
    out = {}
    for y, (x0, x1) in rows.items():
        if y > bottom:
            continue
        if gender == "m":
            inset = 1 if y == top else 0             # square shoulders
        else:
            inset = 2 if y == top else (1 if y == top + 1 else 0)
        w = max(1, x1 - x0)
        for x in range(x0 + inset, x1 - inset + 1):
            u = (x - x0) / w
            key = shade_key(u)
            if y == top and u < 0.6:
                key = "key_1"
            out[(x, y)] = key
    if direction == "down":
        for x in range(21, 27):                 # chin shadow on the chest
            for y in (top, top + 1):
                if (x, y) in out:
                    out[(x, y)] = "key_3"
    if gender == "f" and direction != "up":
        # soft shading under the bust and at the waist curve
        by = top + 6
        pts = [(18, by), (19, by + 1), (20, by + 1), (27, by + 1), (28, by + 1), (29, by)] if direction == "down" \
            else [(min(x for x, yy in out if yy == by) + 1, by + 1), (min(x for x, yy in out if yy == by) + 2, by + 1)]
        for q in pts:
            if q in out and out[q] in ("key_1", "key_2"):
                out[q] = "key_3"
    return out


def sleeve(c: Canvas, shoulder, hand, style: str, back: bool, gender: str) -> None:
    sx, sy = shoulder
    hx, hy = hand
    reach = 0.38 if style == "dress" else 0.8
    end = (sx + (hx - sx) * reach, sy + (hy - sy) * reach)
    radius = (3.3 if style == "dress" else (2.7 if gender == "m" else 2.2))
    fixed = style == "overalls"
    for (x, y), (side, t) in capsule_pixels(shoulder, end, radius).items():
        if fixed:
            key = "white" if side < -0.4 else ("ui_cream" if side < 0.4 else "sand")
            if t > 0.92:
                key = "sand"
        else:
            key = "key_1" if side < -0.4 else ("key_2" if side < 0.45 else "key_3")
            if back:
                key = {"key_1": "key_2", "key_2": "key_3", "key_3": "key_4"}[key]
            if t > 0.9 and style in ("hoodie", "tunic"):
                key = "key_3" if side < 0.3 else "key_4"     # cuff
            if style == "dress" and t > 0.85:
                key = "key_3"                                 # puff sleeve hem
        c.set(x, y, key)


def flare(c: Canvas, rows: dict, y0: int, y1: int, grow_every: int, pleat_step: int, mid: int) -> None:
    """A skirt / hem from row y0 to y1 that widens downwards, with pleats."""
    x0, x1 = rows.get(y0, rows[max(rows)])
    for y in range(y0, y1 + 1):
        grow = (y - y0) // grow_every + 1
        a, b = x0 - grow, x1 + grow
        for x in range(a, b + 1):
            c.set(x, y, shade_key((x - a) / max(1, b - a)))
        if y > y0 + 1:
            for k in range(x0 + 2, x1, pleat_step):
                px = k + (k - mid) * (y - y0) // 14
                c.set(px, y, "key_3")
    for x in range(x0 - 12, x1 + 13):          # scalloped hem
        if c.get_alpha(x, y1):
            c.set(x, y1, "key_4" if x % 3 else "key_3")
            if x % 3 == 1:
                c.set(x, y1 + 1, "key_4")


def outfit_details(c: Canvas, direction: str, p: Pose, style: str, gender: str) -> None:
    rows = torso_rows(direction, p, gender)
    top = SHOULDER_Y + p.bob
    waist = WAIST_Y + p.bob
    crotch = CROTCH_Y + p.bob
    mid = 24 if direction != "side" else (rows[waist][0] + rows[waist][1] + 1) // 2
    down, up, side = direction == "down", direction == "up", direction == "side"
    wx0, wx1 = rows[waist]
    if style == "tunic":
        flare(c, rows, crotch - 1, crotch + 4, 2, 4, mid)
        c.hline(wx0, wx1, waist, "dark_wood")             # belt
        c.hline(wx0, wx1, waist + 1, "soil")
        if down:
            c.rect(mid - 2, waist, 3, 2, "gold")
            c.set(mid - 1, waist, "flower_yellow")
            for fx in (wx0 + 2, mid, wx1 - 2):            # folds under the belt
                for k in range(3, 6):
                    c.set(fx, waist + k, "key_3")
            c.hline(21, 26, top, "key_3")                 # neckline trim
            c.set(22, top + 1, "key_3")
            c.set(25, top + 1, "key_3")
            c.vline(mid, top + 1, top + 4, "key_3")       # placket
        elif side:
            c.rect(wx0 + 1, waist, 2, 2, "gold")
            c.vline(wx0 + 5, waist + 3, waist + 6, "key_3")
        else:
            for fx in (wx0 + 2, wx1 - 2):
                c.vline(fx, top + 5, top + 8, "key_3")
    elif style == "dress":
        c.hline(wx0, wx1, waist, "key_1")                 # sash
        c.hline(wx0, wx1, waist + 1, "key_3")
        flare(c, rows, waist + 2, SKIRT_END + p.bob, 2 if gender == "f" else 3, 4 if not side else 3, mid)
        if down:
            c.rect(mid - 2, waist - 1, 4, 3, "key_1")     # bow on the sash
            c.set(mid - 1, waist, "key_3")
            c.set(mid, waist, "key_3")
            c.rect(mid - 1, waist + 2, 1, 3, "key_2")
            c.rect(mid, waist + 2, 1, 3, "key_3")
            for x, y in ((20, top), (21, top + 1), (22, top + 1), (25, top + 1), (26, top + 1), (27, top),
                         (21, top), (26, top), (22, top + 2), (25, top + 2)):
                c.set(x, y, "ui_light_cream")            # round collar
            c.set(23, top + 2, "ui_cream")
            c.set(24, top + 2, "ui_cream")
        elif up:
            c.rect(mid - 3, waist - 1, 6, 3, "key_1")
            c.set(mid - 1, waist, "key_3")
            c.set(mid, waist, "key_3")
            c.rect(mid - 3, waist + 2, 2, 4, "key_2")
            c.rect(mid + 1, waist + 2, 2, 4, "key_3")
        else:
            c.rect(wx1 - 1, waist - 1, 3, 3, "key_1")
            c.rect(wx1, waist + 2, 2, 4, "key_3")
            c.set(rows[top][0] + 1, top, "ui_light_cream")
            c.set(rows[top][0] + 2, top, "ui_light_cream")
    elif style == "overalls":
        shirt_end = top + 5
        for y in range(top, shirt_end + 1):
            x0, x1 = rows[y]
            for x in range(x0, x1 + 1):
                if c.get_alpha(x, y):
                    u = (x - x0) / max(1, x1 - x0)
                    c.set(x, y, "white" if u < 0.2 else ("ui_cream" if u < 0.75 else "sand"))
        bx0, bx1 = (mid - 5, mid + 4) if not side else (rows[top + 6][0] + 1, rows[top + 6][1] - 1)
        for y in range(top + 6, waist):
            for x in range(bx0, bx1 + 1):
                if c.get_alpha(x, y):
                    c.set(x, y, shade_key((x - bx0) / max(1, bx1 - bx0)))
            # shirt shows at the sides of the bib
            x0, x1 = rows[y]
            for x in list(range(x0, bx0)) + list(range(bx1 + 1, x1 + 1)):
                if c.get_alpha(x, y) and not side:
                    c.set(x, y, "ui_cream" if x < mid else "sand")
        if down:
            c.hline(21, 26, top, "sand")
            c.hline(bx0, bx1, top + 6, "key_1")
            for i in range(7):                           # straps
                for sx, k in ((bx0, "key_2"), (bx0 + 1, "key_3"), (bx1, "key_3"), (bx1 - 1, "key_2")):
                    c.set(sx, top + i, k)
            c.set(bx0, top + 6, "gold")
            c.set(bx1, top + 6, "gold")
            c.rect(mid - 2, top + 8, 4, 3, "key_3")      # bib pocket
            c.hline(mid - 2, mid + 1, top + 8, "key_4")
            c.hline(wx0, wx1, waist, "key_3")            # waistband seam
            c.vline(mid - 1, crotch - 3, crotch + 1, "key_3")
        elif up:
            for i in range(9):                           # crossed straps
                c.set(mid - 6 + i, top + i, "key_2")
                c.set(mid - 5 + i, top + i, "key_3")
                c.set(mid + 5 - i, top + i, "key_2")
                c.set(mid + 4 - i, top + i, "key_3")
            c.hline(wx0, wx1, waist, "key_3")
            c.rect(mid - 6, waist + 3, 4, 3, "key_3")    # back pockets
            c.rect(mid + 2, waist + 3, 4, 3, "key_3")
        else:
            for i in range(7):
                c.set(rows[top][0] + 4, top + i, "key_2")
                c.set(rows[top][0] + 5, top + i, "key_3")
            c.set(rows[top][0] + 4, top + 6, "gold")
            c.hline(wx0, wx1, waist, "key_3")
    elif style == "hoodie":
        cx0, cx1 = rows[crotch]
        for x in range(cx0, cx1 + 1):                    # ribbed band
            c.set(x, crotch, "key_3" if x < cx1 - 1 else "key_4")
            if x % 2 == 0:
                c.set(x, crotch - 1, "key_3")
        if down:
            for x in range(18, 30):                      # hood rim behind the neck
                c.set(x, top, "key_3" if 20 < x < 27 else "key_2")
            c.set(18, top + 1, "key_3")
            c.set(29, top + 1, "key_4")
            for y in range(top + 1, top + 8):            # laces
                c.set(22, y, "ui_cream" if y < top + 7 else "white")
                c.set(25, y + (1 if y == top + 7 else 0), "ui_cream")
            c.set(22, top + 8, "sand")
            c.set(25, top + 8, "sand")
            c.rect(mid - 5, waist + 1, 10, 5, "key_3")   # front pocket
            c.hline(mid - 4, mid + 3, waist + 1, "key_2")
            c.set(mid - 5, waist + 1, "key_4")
            c.set(mid + 4, waist + 1, "key_4")
            c.hline(mid - 5, mid + 4, waist + 6, "key_4")
        elif up:
            for y in range(top - 2, top + 8):            # the hood hangs down the back
                half = 7 - max(0, y - top - 3)
                for x in range(mid - half, mid + half):
                    u = (x - (mid - half)) / max(1, 2 * half)
                    c.set(x, y, "key_1" if u < 0.25 else ("key_2" if u < 0.7 else "key_3"))
            c.hline(mid - 4, mid + 3, top + 2, "key_3")
            c.hline(mid - 3, mid + 2, top + 3, "key_4")
        else:
            x1 = rows[top][1]
            for y in range(top - 2, top + 5):            # hood bunched at the back
                for x in range(x1 - 4, x1 + 2):
                    if (x - x1 + 4) + (top + 5 - y) > 1:
                        c.set(x, y, "key_2" if x < x1 - 1 else "key_3")
            c.set(x1 - 3, top + 1, "key_4")
            c.set(x1 - 2, top + 2, "key_4")
            c.rect(wx0 + 1, waist + 1, 6, 5, "key_3")
            c.hline(wx0 + 1, wx0 + 6, waist + 1, "key_2")
            c.set(rows[top][0] + 1, top + 1, "ui_cream")
            c.set(rows[top][0] + 1, top + 2, "ui_cream")


def draw_outfit(direction: str, p: Pose, style: str, gender: str) -> Canvas:
    c = Canvas(FW, FH)
    side = direction == "side"
    arms = arm_points(direction, p, gender)
    legs = leg_points(direction, p, gender)
    hands = hand_pixels(direction, p, gender)
    if side:                                     # back arm behind everything
        which, s, h = arms[0]
        sleeve(c, s, h, style, back=True, gender=gender)
    for which, hip, ankle in legs:
        back = side and which == "back"
        draw_leg(c, hip, ankle, PANTS[style], back, gender)
    for which, hip, ankle in legs:
        back = side and which == "back"
        sole = FOOT_Y + round(ankle[1] - ANKLE_Y)
        draw_shoe(c, ankle[0], sole, direction, style, back, gender)
    bottom = (WAIST_Y if style == "dress" else CROTCH_Y) + p.bob
    for (x, y), key in torso_pixels(direction, p, gender, bottom).items():
        c.set(x, y, key)
    outfit_details(c, direction, p, style, gender)
    # Front sleeves, with a shadow seam where they meet the clothes.
    before = {(x, y) for y in range(FH) for x in range(FW) if c.get_alpha(x, y)}
    sleeve_px: set = set()
    for which, s, h in arms:
        if which == "back":
            continue
        tmp = Canvas(FW, FH)
        sleeve(tmp, s, h, style, back=False, gender=gender)
        c.blit(tmp, 0, 0)
        sleeve_px |= {(x, y) for y in range(FH) for x in range(FW) if tmp.get_alpha(x, y)}
    for (x, y) in sleeve_px:
        for dx, dy, key in ((1, 0, "key_4"), (0, 1, "key_4"), (-1, 0, "key_3")):
            q = (x + dx, y + dy)
            if q in before and q not in sleeve_px:
                fixed = style == "overalls" and not c.px[q[0], q[1]][2] == 255
                if not fixed:
                    c.set(q[0], q[1], key)
    hand_cut = set()
    for which, px in hands.items():
        if which != "back":
            hand_cut |= px
    for (x, y) in hand_cut:
        clear(c, x, y)
    cx, cy = head_center(direction, p)
    rx = head_rx(direction)

    def skip(x: int, y: int) -> bool:
        if (x, y) in hand_cut:
            return True
        return in_ellipse(x, y, cx, cy, rx, HEAD_RY) and y < cy + HEAD_RY - 2

    outline2(c, skip=skip)
    return c


# --- shadow & sheets -------------------------------------------------------------

def shadow() -> Canvas:
    c = Canvas(24, 10)
    c.ellipse(12, 5, 12, 5, "ui_dark")
    return c


def main() -> None:
    out = "assets/sprites/characters/"
    for gender in ("f", "m"):
        print(build_sheet(lambda d, p, g=gender: draw_body(d, p, g == "f")).save(f"{out}body_{gender}.png"))
    for style in OUTFIT_STYLES:
        for gender in ("f", "m"):
            sheet = build_sheet(lambda d, p, s=style, g=gender: draw_outfit(d, p, s, g))
            print(sheet.save(f"{out}outfit_{style}_{gender}.png"))
    for style in HAIR_STYLES:
        front = build_sheet(lambda d, p, s=style: hair_layer(s, d, p, front=True))
        back = build_sheet(lambda d, p, s=style: hair_layer(s, d, p, front=False))
        print(front.save(f"{out}hair_{style}_front.png"))
        print(back.save(f"{out}hair_{style}_back.png"))
    for hat in HATS:
        print(build_sheet(lambda d, p, h=hat: draw_hat(h, d, p)).save(f"{out}hat_{hat}.png"))
    save_icons(HATS)
    print(shadow().save(f"{out}shadow.png"))


if __name__ == "__main__":
    main()
