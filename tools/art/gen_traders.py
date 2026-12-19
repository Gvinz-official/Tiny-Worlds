"""Traders: dressed-up characters facing the viewer in their 4 idle frames.

Each trader is the HD player layers (recoloured with fixed ramps) plus
clothes and props of its own, drawn in HD on top:
  tailor     measuring tape round the neck, round glasses, big scissors
  gardener   straw sun hat, apron with a trowel, basket of flowers and veg
  fisher     yellow sou'wester, rain cape collar, fishing rod with a bobber
  collector  violet hooded cloak with gold trim, glowing lantern
Output: assets/sprites/traders/<id>.png, 4 frames of 48x84 in a row
(feet on row 82). Run gen_character.py first: the layers are read from disk.
"""
from PIL import Image

from canvas import Canvas, REPO_ROOT
import palette
from palette import PALETTE, RAMPS
from hd_people_geom import CROTCH_Y, FH as FRAME_H, FW as FRAME_W, SHOULDER_Y, arm_points, head_center, outline2, pose_for
from hd_people_hats import brim, dome, tone, RAMP

FRAMES = 4
SRC = REPO_ROOT / "assets/sprites/characters"
KEYS = {(0x33, 0, 0xFF): 0, (0x66, 0, 0xFF): 1, (0x99, 0, 0xFF): 2, (0xCC, 0, 0xFF): 3}

palette.register({
    "hd_trd_yellow_3": "#D9A852",
    "hd_trd_yellow_4": "#A87A3E",
    "hd_trd_metal_1": "#E4E1DA",
    "hd_trd_glow": "#FFF1B8",
    "hd_trd_rod_hi": "#B98457",
})
RAMP["rain"] = ("flower_yellow", "flower_yellow", "hd_trd_yellow_3", "hd_trd_yellow_4")
RAMP["cloak"] = ("hd_hat_violet_1", "flower_violet", "hd_hat_violet_3", "hd_hat_violet_4")
RAMP["apron"] = ("ui_light_cream", "ui_cream", "gold", "hd_hat_straw_3")


def _rgb(h: str) -> tuple:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def _recolor(img: Image.Image, ramp: list) -> Image.Image:
    img = img.copy()
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in KEYS:
                px[x, y] = _rgb(ramp[KEYS[(r, g, b)]]) + (255,)
    return img


def _base(gender: str, hair: str, outfit: str, skin: str, hcol: str, ocol: str) -> Image.Image:
    layers = [(f"hair_{hair}_back.png", RAMPS["hair"][hcol]), (f"body_{gender}.png", RAMPS["skin"][skin]),
              (f"outfit_{outfit}_{gender}.png", RAMPS["outfit"][ocol]), (f"hair_{hair}_front.png", RAMPS["hair"][hcol])]
    out = None
    for name, ramp in layers:
        im = _recolor(Image.open(SRC / name).convert("RGBA"), ramp)
        out = im if out is None else Image.alpha_composite(out, im)
    return out


# --- props (drawn per frame from the idle pose) -------------------------------------

_GENDER = ["f"]     # body type of the trader being drawn


def _hand(p, which: str) -> tuple[int, int]:
    for w, _s, (hx, hy) in arm_points("down", p, _GENDER[0]):
        if w == which:
            return round(hx), round(hy)
    raise KeyError(which)


def tape(c: Canvas, p) -> None:
    """Measuring tape hung round the neck, ends dangling on the chest."""
    top = SHOULDER_Y + p.bob
    for side, x0 in ((-1, 20), (1, 27)):
        for i in range(10):
            x = x0 + (side * (i // 6))
            y = top + i
            c.set(x, y, "flower_yellow")
            c.set(x + 1, y, "hd_trd_yellow_3")
            if i % 2 == 0:
                c.set(x + (1 if side < 0 else 0), y, "hd_trd_yellow_4")   # tick marks
    c.hline(21, 26, top, "flower_yellow")


def glasses(c: Canvas, p) -> None:
    y = 26 + p.bob
    for x0 in (16, 27):
        for dx, dy in ((1, 0), (2, 0), (3, 0), (0, 1), (4, 1), (0, 2), (4, 2), (0, 3), (4, 3), (1, 4), (2, 4), (3, 4)):
            c.set(x0 + dx, y + dy, "gold")
    c.hline(21, 26, y + 1, "gold")


def scissors(c: Canvas, p) -> None:
    hx, hy = _hand(p, "r")
    # blades pointing up past the hand, red finger loops below
    for i in range(6):
        c.set(hx - 1 + i // 3, hy - 3 - i, "hd_trd_metal_1")
        c.set(hx + 1 - i // 3 + 1, hy - 3 - i, "stone")
    c.set(hx, hy - 9, "white")
    c.set(hx + 1, hy - 2, "stone_dark")
    for dx, dy in ((-2, 2), (-3, 3), (-2, 4), (-1, 3), (2, 2), (3, 3), (2, 4), (1, 3)):
        c.set(hx + dx, hy + dy, "flower_red")


def straw_hat(c: Canvas, p) -> None:
    cx, cy = head_center("down", p)
    brim(c, cx, cy - 7.5, 19.0, 4.6, "straw")
    dome(c, cx, cy - 11.0, 11.0, 7.5, "straw", cy - 8)
    for x in range(int(cx) - 11, int(cx) + 12):
        if c.get_alpha(x, int(cy) - 10):
            c.set(x, int(cy) - 10, "forest")
            c.set(x, int(cy) - 9, "deep_green")
    # a daisy tucked in the band
    x, y = int(cx) + 6, int(cy) - 11
    for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
        c.set(x + dx, y + dy, "white")
    c.set(x, y, "flower_yellow")


def apron(c: Canvas, p) -> None:
    top = SHOULDER_Y + 4 + p.bob
    for y in range(top, CROTCH_Y + 8 + p.bob):
        half = 6 if y < top + 4 else 7 + (y - top - 4) // 4
        for x in range(24 - half, 24 + half):
            u = (x - (24 - half)) / (2 * half)
            c.set(x, y, tone("apron", 0.85 - u * 0.7))
    c.hline(18, 29, top, "ui_light_cream")
    # neck straps
    for i in range(4):
        c.set(19 + (i // 2), top - 1 - i, "ui_cream")
        c.set(28 - (i // 2), top - 1 - i, "gold")
    # pocket with a trowel handle peeking out
    c.rect(20, top + 6, 8, 4, "gold")
    c.hline(20, 27, top + 6, "hd_hat_straw_3")
    c.rect(25, top + 3, 2, 4, "wood")
    c.set(25, top + 3, "hd_trd_rod_hi")
    c.rect(24, top + 2, 4, 1, "stone")


def basket(c: Canvas, p) -> None:
    hx, hy = _hand(p, "r")
    x0, y0 = hx - 3, hy + 1
    # handle arcing over the hand
    for dx, dy in ((0, 0), (0, -1), (1, -2), (2, -3), (3, -3), (4, -3), (5, -2), (6, -1), (6, 0)):
        c.set(x0 + dx, y0 + dy - 1, "dark_wood")
    # flowers and a carrot poking out
    c.set(x0 + 1, y0, "flower_pink")
    c.set(x0 + 2, y0 - 1, "flower_pink")
    c.set(x0 + 4, y0 - 1, "flower_yellow")
    c.set(x0 + 5, y0, "flower_red")
    c.set(x0 + 3, y0, "light_green")
    c.set(x0 + 6, y0 - 2, "forest")
    # woven body
    for y in range(y0 + 1, y0 + 7):
        for x in range(x0 - 1, x0 + 8):
            if y == y0 + 6 and x in (x0 - 1, x0 + 7):
                continue
            weave = (x + y) % 3 == 0
            u = (x - x0 + 1) / 9
            col = "sand" if u < 0.35 else ("wood" if u < 0.75 else "dark_wood")
            if weave:
                col = "dark_wood" if col != "dark_wood" else "soil"
            c.set(x, y, col)
    c.hline(x0 - 1, x0 + 7, y0 + 1, "wood")


def rain_hat(c: Canvas, p) -> None:
    cx, cy = head_center("down", p)
    # sou'wester: round crown, brim wider at the back and sides
    brim(c, cx, cy - 6.0, 17.5, 4.8, "rain")
    dome(c, cx, cy - 9.5, 11.5, 8.0, "rain", cy - 6)
    for x in range(int(cx) - 11, int(cx) + 12):
        if c.get_alpha(x, int(cy) - 7):
            c.set(x, int(cy) - 7, "hd_trd_yellow_3")
    c.hline(int(cx) - 6, int(cx) - 2, int(cy) - 15, "white")


def rain_collar(c: Canvas, p) -> None:
    top = SHOULDER_Y + p.bob
    for y in range(top, top + 4):
        half = 9 + (y - top)
        for x in range(24 - half, 24 + half):
            u = (x - (24 - half)) / (2 * half)
            c.set(x, y, tone("rain", 0.9 - u * 0.8 - (0.3 if y == top + 3 else 0)))
    c.set(23, top + 1, "hd_trd_yellow_4")
    c.set(24, top + 2, "hd_trd_yellow_4")


def rod(c: Canvas, p) -> None:
    hx, hy = _hand(p, "r")
    # rod from below the hand up and out to the right, line and bobber
    for i in range(-3, 30):
        x = hx + (i * 10) // 30
        y = hy - i
        if 0 <= y < FRAME_H:
            c.set(x, y, "dark_wood" if i > 1 else "soil")
            if i % 6 == 0 and i > 0:
                c.set(x + 1, y, "hd_trd_rod_hi")
    tip_x, tip_y = hx + 9, hy - 29
    sway = p.bob
    for y in range(tip_y + 1, tip_y + 12):
        c.set(tip_x + 1, y, "light_water")
    by = tip_y + 12 + sway
    c.rect(tip_x, by, 3, 2, "flower_red")
    c.rect(tip_x, by + 2, 3, 1, "white")


def hood(c: Canvas, p) -> None:
    cx, cy = head_center("down", p)
    x0 = int(cx)
    y0 = int(cy)
    for y in range(y0 - 15, y0 + 14):
        for x in range(x0 - 16, x0 + 16):
            u, v = x + 0.5 - cx, y + 0.5 - cy
            outer = (u / 14.5) ** 2 + ((v + 1.5) / 13.5) ** 2 <= 1.0
            cape = v > 6 and abs(u) < 10 + (v - 6) * 0.9
            face = (u / 10.0) ** 2 + ((v - 2.5) / 10.0) ** 2 <= 1.0 and v > -5
            if (outer or cape) and not face:
                light = 0.75 - u / 30.0 - v / 30.0
                c.set(x, y, tone("cloak", light))
    # gold trim round the face opening, and the cape clasp
    for y in range(y0 - 15, y0 + 14):
        for x in range(x0 - 16, x0 + 16):
            u, v = x + 0.5 - cx, y + 0.5 - cy
            if c.get_alpha(x, y) and (u / 10.0) ** 2 + ((v - 2.5) / 10.0) ** 2 <= 1.25 and v > -6:
                c.set(x, y, "gold" if u < 3 else "hd_hat_straw_3")
    c.rect(x0 - 1, y0 + 12, 2, 2, "gold")
    c.set(x0 - 1, y0 + 12, "flower_yellow")
    c.set(x0, y0 - 17, "gold")


def lantern(c: Canvas, p) -> None:
    hx, hy = _hand(p, "r")
    x0, y0 = hx - 2, hy + 2
    c.set(hx, hy, "stone_dark")
    c.hline(x0, x0 + 4, y0, "stone_dark")
    c.hline(x0 + 1, x0 + 3, y0 - 1, "stone_dark")
    for y in range(y0 + 1, y0 + 7):
        c.set(x0, y, "gold")
        c.set(x0 + 4, y, "hd_hat_straw_3")
        for x in range(x0 + 1, x0 + 4):
            c.set(x, y, "hd_trd_glow" if (x, y) != (x0 + 3, y0 + 6) else "flower_yellow")
    c.set(x0 + 2, y0 + 3, "white")
    c.set(x0 + 2, y0 + 4, "flower_yellow")
    c.hline(x0, x0 + 4, y0 + 7, "stone_dark")


TRADERS = {
    "tailor": (("f", "curly", "dress", "brown", "pink", "sky"), [tape, glasses, scissors]),
    "gardener": (("f", "bob", "dress", "golden", "chestnut", "leaf"), [apron, straw_hat, basket]),
    "fisher": (("m", "short", "tunic", "tan", "black", "sunny"), [rain_collar, rain_hat, rod]),
    "collector": (("m", "long", "tunic", "porcelain", "silver", "lavender"), [hood, lantern]),
    "sky_wanderer": (("f", "long", "dress", "peach", "sky", "slate"), [rain_collar, lantern]),
}


def make(trader_id: str) -> Image.Image:
    look, props = TRADERS[trader_id]
    _GENDER[0] = look[0]
    sheet = _base(*look)
    out = Image.new("RGBA", (FRAME_W * FRAMES, FRAME_H))
    for f in range(FRAMES):
        frame = sheet.crop((f * FRAME_W, 0, f * FRAME_W + FRAME_W, FRAME_H))
        p = pose_for("idle", "down", f)
        for draw in props:
            extra = Canvas(FRAME_W, FRAME_H)
            draw(extra, p)
            outline2(extra)
            frame = Image.alpha_composite(frame, extra.img)
        out.alpha_composite(frame, (f * FRAME_W, 0))
    return out


def main() -> None:
    allowed = {_rgb(v) for v in PALETTE.values()}
    for group in RAMPS.values():               # the character ramps are part of the palette too
        for ramp in group.values():
            allowed |= {_rgb(v) for v in ramp}
    for tid in TRADERS:
        img = make(tid)
        for x in range(img.width):
            for y in range(img.height):
                r, g, b, a = img.getpixel((x, y))
                assert not a or (r, g, b) in allowed, f"{tid}: colour off palette at {x},{y}"
                assert a in (0, 255), f"{tid}: semi-transparent pixel at {x},{y}"
        path = REPO_ROOT / f"assets/sprites/traders/{tid}.png"
        path.parent.mkdir(parents=True, exist_ok=True)
        img.save(path)
        print(path)


if __name__ == "__main__":
    main()
