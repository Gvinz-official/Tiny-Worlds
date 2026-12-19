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
    FW, FH, FOOT_Y, HEAD_RY, Pose, arm_points, build_sheet, capsule_pixels, clear,
    head_center, head_rx, in_ellipse, leg_points, outline2, sphere_light, torso_box,
)
from hd_people_hair import HAIR_STYLES, hair_layer
from hd_people_hats import HATS, draw_hat
from hd_people_icons import save_icons

OUTFIT_STYLES = ["tunic", "dress", "overalls", "hoodie"]


# --- body (skin layer) -------------------------------------------------------

def hand_pixels(direction: str, p: Pose) -> dict[str, set]:
    """Hand discs per arm id; the outfit cuts them out of the torso."""
    out = {}
    for which, _shoulder, (hx, hy) in arm_points(direction, p):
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
    hands = hand_pixels(direction, p)
    arms = arm_points(direction, p)
    # Back hand under everything; the others are drawn after the head.
    for which, _s, (hx, hy) in arms:
        if which == "back":
            draw_hand(c, hands[which], hx, hy, back=True)
    # Neck (mostly under the collar, shaded by the chin).
    nx0 = int(cx) - 3 if direction != "side" else int(cx) - 1
    c.rect(nx0, int(cy) + 9, 6, 5, "key_3")
    c.rect(nx0, int(cy + HEAD_RY) - 1, 6, 2, "key_4")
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


def draw_leg(c: Canvas, hip, ankle, tones, back: bool) -> None:
    lit, base, shade = tones
    if back:
        lit, base = base, shade
    for (x, y), (side, _t) in capsule_pixels(hip, ankle, 2.05).items():
        c.set(x, y, lit if side < -0.35 else (shade if side > 0.45 else base))


def draw_shoe(c: Canvas, ax: float, sole: int, direction: str, style: str, back: bool) -> None:
    x = round(ax)
    body = "soil" if back else "dark_wood"
    hi = "dark_wood" if back else "hd_ppl_shoe_hi"
    if style == "dress":
        body = "soil_dark" if back else "soil"
        hi = "soil" if back else "dark_wood"
    if direction == "side":
        c.rect(x - 4, sole - 2, 7, 2, body)       # foot, toe pointing left
        c.rect(x - 2, sole - 3, 5, 1, body)
        c.hline(x - 3, x - 1, sole - 2, hi)
        c.hline(x - 4, x + 2, sole, "soil_dark")
        if style == "dress":
            c.hline(x - 2, x + 1, sole - 3, "soil_dark")    # strap
    else:
        c.rect(x - 3, sole - 2, 6, 2, body)
        c.rect(x - 2, sole - 3, 4, 1, body)
        if direction == "down":
            c.hline(x - 2, x - 1, sole - 2, hi)
            c.set(x - 1, sole - 3, hi)
            if style == "dress":
                c.hline(x - 2, x + 1, sole - 3, "soil_dark")
        c.hline(x - 3, x + 2, sole, "soil_dark")
        if direction == "up":
            c.hline(x - 3, x + 2, sole - 1, "soil_dark")


def torso_pixels(direction: str, p: Pose, style: str) -> dict[tuple[int, int], str]:
    """Shaded torso (cylinder lit from the left)."""
    x0, x1, top, waist = torso_box(direction, p)
    out = {}
    w = x1 - x0
    for y in range(top, waist + 1):
        inset = 2 if y == top else (1 if y == top + 1 else 0)
        for x in range(x0 + inset, x1 - inset + 1):
            u = (x - x0) / w
            key = "key_2"
            if u < 0.2:
                key = "key_1"
            elif u > 0.88:
                key = "key_4"
            elif u > 0.7:
                key = "key_3"
            if y == top and u < 0.6:
                key = "key_1"
            out[(x, y)] = key
    # chin shadow on the chest
    if direction == "down":
        for x in range(21, 27):
            for y in (top, top + 1):
                if (x, y) in out:
                    out[(x, y)] = "key_3"
    return out


def sleeve(c: Canvas, shoulder, hand, style: str, back: bool) -> None:
    sx, sy = shoulder
    hx, hy = hand
    reach = 0.62 if style == "dress" else 0.78
    end = (sx + (hx - sx) * reach, sy + (hy - sy) * reach)
    radius = 2.6 if style == "dress" else 2.3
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
        c.set(x, y, key)


def outfit_details(c: Canvas, direction: str, p: Pose, style: str) -> None:
    x0, x1, top, waist = torso_box(direction, p)
    mid = (x0 + x1 + 1) // 2           # 24 when facing the viewer
    down, up, side = direction == "down", direction == "up", direction == "side"
    if style == "tunic":
        belt = waist - 5
        c.hline(x0, x1, belt, "dark_wood")
        c.hline(x0, x1, belt + 1, "soil")
        if down:
            c.rect(mid - 2, belt, 3, 2, "gold")
            c.set(mid - 1, belt, "flower_yellow")
            for fx in (19, 23, 28):              # folds under the belt
                c.set(fx, belt + 3, "key_3")
                c.set(fx, belt + 4, "key_3")
            # neckline trim
            c.hline(21, 26, top, "key_3")
        elif side:
            c.rect(x0 + 1, belt, 2, 2, "gold")
            c.set(x0 + 5, belt + 3, "key_3")
            c.set(x0 + 5, belt + 4, "key_3")
        else:
            for fx in (20, 27):
                c.set(fx, top + 4, "key_3")
                c.set(fx, top + 5, "key_3")
        # hem flare
        for x in range(x0 - 1, x1 + 2):
            c.set(x, waist + 1, "key_3" if x < x1 else "key_4")
    elif style == "dress":
        sash = waist - 6
        for x in range(x0, x1 + 1):
            c.set(x, sash, "key_1")
            c.set(x, sash + 1, "key_3")
        if down:
            c.rect(mid - 2, sash - 1, 4, 3, "key_1")      # bow on the sash
            c.set(mid - 1, sash, "key_3")
            c.set(mid, sash, "key_3")
            c.rect(mid - 1, sash + 2, 1, 2, "key_2")
            c.rect(mid, sash + 2, 1, 2, "key_3")
            # round collar
            for x, y in ((20, top), (21, top + 1), (22, top + 1), (25, top + 1), (26, top + 1), (27, top),
                         (21, top), (26, top)):
                c.set(x, y, "ui_light_cream")
            c.set(22, top + 2, "ui_cream")
            c.set(25, top + 2, "ui_cream")
        elif up:
            c.rect(mid - 3, sash - 1, 6, 3, "key_1")
            c.set(mid - 1, sash, "key_3")
            c.set(mid, sash, "key_3")
            c.rect(mid - 3, sash + 2, 2, 3, "key_2")
            c.rect(mid + 1, sash + 2, 2, 3, "key_3")
        else:
            c.rect(x1 - 1, sash - 1, 3, 3, "key_1")
            c.rect(x1, sash + 2, 2, 3, "key_3")
            c.set(x0 + 1, top, "ui_light_cream")
            c.set(x0 + 2, top, "ui_light_cream")
        # skirt: flares from the sash to just above the knees
        s0, s1 = sash + 2, waist + 4
        for y in range(s0, s1 + 1):
            grow = (y - s0) // 2 + 1
            for x in range(x0 - grow, x1 + grow + 1):
                u = (x - (x0 - grow)) / (x1 - x0 + 2 * grow)
                key = "key_2"
                if u < 0.18:
                    key = "key_1"
                elif u > 0.85:
                    key = "key_4"
                elif u > 0.68:
                    key = "key_3"
                c.set(x, y, key)
            # pleats
            for k in range(x0 + 2, x1, 4 if not side else 3):
                px = k + (k - mid) * (y - s0) // 12
                if y > s0 + 1:
                    c.set(px, y, "key_3")
        # scalloped hem
        for x in range(x0 - 6, x1 + 7):
            if c.get_alpha(x, s1):
                c.set(x, s1, "key_4" if x % 3 else "key_3")
                if x % 3 == 1:
                    c.set(x, s1 + 1, "key_4")
    elif style == "overalls":
        shirt_end = top + 5
        for y in range(top, shirt_end + 1):
            for x in range(x0, x1 + 1):
                if c.get_alpha(x, y):
                    u = (x - x0) / (x1 - x0)
                    c.set(x, y, "white" if u < 0.2 else ("ui_cream" if u < 0.75 else "sand"))
        if down:
            c.hline(21, 26, top, "sand")
            c.rect(19, top + 4, 10, 3, "key_2")            # bib
            c.hline(19, 28, top + 4, "key_1")
            for i in range(5):                              # straps
                c.set(18, top + i, "key_2")
                c.set(19, top + i, "key_3")
                c.set(29, top + i, "key_3")
                c.set(28, top + i, "key_2")
            c.set(19, top + 4, "gold")
            c.set(28, top + 4, "gold")
            c.rect(22, top + 6, 4, 3, "key_3")              # bib pocket
            c.hline(22, 25, top + 6, "key_4")
            c.hline(x0, x1, waist - 3, "key_3")            # waistband seam
            c.set(mid - 1, waist + 1, "key_3")
        elif up:
            for i in range(6):                              # crossed straps
                c.set(18 + i, top + i, "key_2")
                c.set(19 + i, top + i, "key_3")
                c.set(29 - i, top + i, "key_2")
                c.set(28 - i, top + i, "key_3")
            c.hline(x0, x1, waist - 3, "key_3")
            c.rect(18, waist - 1, 4, 3, "key_3")            # back pockets
            c.rect(26, waist - 1, 4, 3, "key_3")
        else:
            c.rect(x0 + 1, top + 4, x1 - x0 - 1, 3, "key_2")
            for i in range(5):
                c.set(x0 + 4, top + i, "key_2")
                c.set(x0 + 5, top + i, "key_3")
            c.set(x0 + 4, top + 4, "gold")
            c.hline(x0, x1, waist - 3, "key_3")
    elif style == "hoodie":
        band = waist
        for x in range(x0, x1 + 1):
            c.set(x, band, "key_3" if x < x1 - 1 else "key_4")
            if x % 2 == 0:
                c.set(x, band - 1, "key_3")
        if down:
            # hood rim behind the neck, laces and the front pocket
            for x in range(18, 30):
                c.set(x, top, "key_3" if 20 < x < 27 else "key_2")
            c.set(18, top + 1, "key_3")
            c.set(29, top + 1, "key_4")
            for y in range(top + 1, top + 6):
                c.set(22, y, "ui_cream" if y < top + 5 else "white")
                c.set(25, y + (1 if y == top + 5 else 0), "ui_cream")
            c.set(22, top + 6, "sand")
            c.set(25, top + 6, "sand")
            c.rect(19, waist - 6, 10, 4, "key_3")
            c.hline(20, 27, waist - 6, "key_2")
            c.set(19, waist - 6, "key_4")
            c.set(28, waist - 6, "key_4")
            c.hline(19, 28, waist - 2, "key_4")
        elif up:
            # the hood hangs down the back
            for y in range(top - 2, top + 7):
                half = 7 - max(0, y - top - 2)
                for x in range(mid - half, mid + half):
                    u = (x - (mid - half)) / max(1, 2 * half)
                    c.set(x, y, "key_1" if u < 0.25 else ("key_2" if u < 0.7 else "key_3"))
            c.hline(mid - 4, mid + 3, top + 2, "key_3")
            c.hline(mid - 3, mid + 2, top + 3, "key_4")
        else:
            for y in range(top - 2, top + 5):          # hood bunched at the back
                for x in range(x1 - 4, x1 + 2):
                    if (x - x1 + 4) + (top + 5 - y) > 1:
                        c.set(x, y, "key_2" if x < x1 - 1 else "key_3")
            c.set(x1 - 3, top + 1, "key_4")
            c.set(x1 - 2, top + 2, "key_4")
            c.rect(x0 + 1, waist - 6, 6, 4, "key_3")
            c.hline(x0 + 1, x0 + 6, waist - 6, "key_2")
            c.set(x0 + 1, top + 1, "ui_cream")
            c.set(x0 + 1, top + 2, "ui_cream")


def draw_outfit(direction: str, p: Pose, style: str) -> Canvas:
    c = Canvas(FW, FH)
    side = direction == "side"
    arms = arm_points(direction, p)
    legs = leg_points(direction, p)
    hands = hand_pixels(direction, p)
    # Back arm (side) behind everything.
    if side:
        which, s, h = arms[0]
        sleeve(c, s, h, style, back=True)
    # Legs and shoes.
    for which, hip, ankle in legs:
        back = side and which == "back"
        draw_leg(c, hip, ankle, PANTS[style], back)
    for which, hip, ankle in legs:
        back = side and which == "back"
        sole = FOOT_Y + (round(ankle[1] - 57.5) if not side else -round(57.5 - ankle[1]))
        draw_shoe(c, ankle[0], sole, direction, style, back)
    # Torso.
    for (x, y), key in torso_pixels(direction, p, style).items():
        c.set(x, y, key)
    outfit_details(c, direction, p, style)
    # Front sleeves, with a shadow seam where they meet the torso.
    before = {(x, y) for y in range(FH) for x in range(FW) if c.get_alpha(x, y)}
    front_arms = [a for a in arms if a[0] != "back"]
    sleeve_px: set = set()
    for which, s, h in front_arms:
        tmp = Canvas(FW, FH)
        sleeve(tmp, s, h, style, back=False)
        c.blit(tmp, 0, 0)
        sleeve_px |= {(x, y) for y in range(FH) for x in range(FW) if tmp.get_alpha(x, y)}
    # Shadow seam on the clothes right next to / under each sleeve.
    for (x, y) in sleeve_px:
        for dx, dy, key in ((1, 0, "key_4"), (0, 1, "key_4"), (-1, 0, "key_3")):
            q = (x + dx, y + dy)
            if q in before and q not in sleeve_px:
                fixed = style == "overalls" and not c.px[q[0], q[1]][2] == 255
                if not fixed:
                    c.set(q[0], q[1], key)
    # Hands show through: cut them out of the torso / sleeves.
    hand_cut = set()
    for which, px in hands.items():
        if which == "back":
            continue
        hand_cut |= px
    sleeve_free = set()
    for (x, y) in hand_cut:
        clear(c, x, y)
        sleeve_free.add((x, y))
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
        print(build_sheet(lambda d, p, s=style: draw_outfit(d, p, s)).save(f"{out}outfit_{style}.png"))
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
