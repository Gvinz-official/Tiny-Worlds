"""Traders: a dressed-up character (the character layers, recoloured) facing
the viewer in its 4 idle frames, plus a hat / prop of its own.
Output: assets/sprites/traders/<id>.png, 4 frames of 24x32 in a row."""
from PIL import Image

from canvas import Canvas, REPO_ROOT
from palette import PALETTE, RAMPS

FRAME_W, FRAME_H, FRAMES = 24, 32, 4
SRC = REPO_ROOT / "assets/sprites/characters"
KEYS = {(0x33, 0, 0xFF): 0, (0x66, 0, 0xFF): 1, (0x99, 0, 0xFF): 2, (0xCC, 0, 0xFF): 3}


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
              (f"outfit_{outfit}.png", RAMPS["outfit"][ocol]), (f"hair_{hair}_front.png", RAMPS["hair"][hcol])]
    out = None
    for name, ramp in layers:
        im = _recolor(Image.open(SRC / name).convert("RGBA"), ramp)
        out = im if out is None else Image.alpha_composite(out, im)
    return out


def _top_row(frame: Image.Image) -> int:
    for y in range(frame.height):
        for x in range(frame.width):
            if frame.getpixel((x, y))[3]:
                return y
    return 0


def straw_hat(c: Canvas, top: int) -> None:
    c.rect(5, top + 3, 14, 2, "sand")           # brim
    c.rect(8, top - 1, 8, 4, "flower_yellow")   # crown
    c.rect(8, top + 2, 8, 1, "flower_red")      # band
    c.set(15, top, "forest")                    # leaf


def rain_hat(c: Canvas, top: int) -> None:
    c.rect(6, top, 12, 4, "flower_yellow")
    c.rect(4, top + 3, 16, 2, "sand")
    c.rect(7, top + 1, 4, 1, "white")


def hood(c: Canvas, top: int) -> None:
    for y in range(top - 1, top + 9):
        w = min(14, 6 + (y - top + 1) * 2)
        x0 = 12 - w // 2
        for x in range(x0, x0 + w):
            if y > top + 2 and 8 <= x <= 15:   # the face stays visible
                continue
            edge = x == x0 + w - 1 or y == top + 8
            c.set(x, y, "ui_secondary" if edge else "flower_violet")
    c.set(12, top - 2, "gold")


def basket(c: Canvas, top: int) -> None:
    c.rect(17, top + 15, 5, 4, "wood")
    c.rect(17, top + 15, 5, 1, "dark_wood")
    c.set(18, top + 14, "flower_pink")
    c.set(20, top + 14, "flower_yellow")


def rod(c: Canvas, top: int) -> None:
    for i in range(14):
        c.set(19 + i // 7, top + 18 - i, "dark_wood")
    c.set(20, top + 3, "light_water")


def lantern(c: Canvas, top: int) -> None:
    c.rect(18, top + 15, 4, 5, "gold")
    c.rect(19, top + 16, 2, 3, "flower_yellow")
    c.set(19, top + 14, "ui_dark")


def tape(c: Canvas, top: int) -> None:
    for i in range(7):
        c.set(8 + i, top + 12 + (i % 2), "flower_yellow")
    c.set(15, top + 13, "flower_yellow")
    c.set(15, top + 14, "flower_yellow")


def scissors(c: Canvas, top: int) -> None:
    c.set(18, top + 16, "stone")
    c.set(19, top + 15, "stone")
    c.set(19, top + 17, "stone")
    c.set(17, top + 17, "flower_red")
    c.set(17, top + 15, "flower_red")


TRADERS = {
    "tailor": (("f", "curly", "dress", "brown", "pink", "sky"), [tape, scissors]),
    "gardener": (("f", "bob", "dress", "golden", "chestnut", "leaf"), [straw_hat, basket]),
    "fisher": (("m", "short", "tunic", "tan", "black", "sunny"), [rain_hat, rod]),
    "collector": (("m", "long", "tunic", "porcelain", "silver", "lavender"), [hood, lantern]),
}


def make(trader_id: str) -> Image.Image:
    look, props = TRADERS[trader_id]
    sheet = _base(*look)
    out = Image.new("RGBA", (FRAME_W * FRAMES, FRAME_H))
    for f in range(FRAMES):
        frame = sheet.crop((f * FRAME_W, 0, f * FRAME_W + FRAME_W, FRAME_H))
        top = _top_row(frame)
        extra = Canvas(FRAME_W, FRAME_H)
        for draw in props:
            draw(extra, top)
        extra.outline("ui_dark")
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
        path = REPO_ROOT / f"assets/sprites/traders/{tid}.png"
        path.parent.mkdir(parents=True, exist_ok=True)
        img.save(path)
        print(path)


if __name__ == "__main__":
    main()
