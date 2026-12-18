"""Placeable objects: nature, decor and buildings.

Each object is a horizontal strip of frames (rotations or visual variants),
saved to assets/sprites/objects/<id>.png. Sprites are anchored by the game
at the bottom-centre of their footprint. A 16x16-ish catalog icon is saved to
assets/sprites/icons/<id>.png.
"""

from __future__ import annotations

import math
import random

from PIL import Image

from canvas import Canvas


def strip(frames: list[Canvas]) -> Canvas:
    w, h = frames[0].width, frames[0].height
    out = Canvas(w * len(frames), h)
    for i, f in enumerate(frames):
        out.blit(f, i * w, 0)
    return out


def blob_canopy(c: Canvas, blobs: list[tuple[float, float, float]], seed: int,
                dark: str = "deep_green", base: str = "forest", light: str = "grass",
                speck: str = "light_green") -> None:
    rng = random.Random(seed)
    for cx, cy, r in blobs:                     # shadow mass
        c.ellipse(cx + 1, cy + 1.5, r, r * 0.92, dark)
    for cx, cy, r in blobs:                     # body
        c.ellipse(cx, cy, r - 0.6, r * 0.88, base)
    for cx, cy, r in blobs:                     # lit tops
        c.ellipse(cx - r * 0.25, cy - r * 0.32, r * 0.55, r * 0.45, light)
    for _ in range(len(blobs) * 3):             # leaf specks
        cx, cy, r = rng.choice(blobs)
        x = round(cx + rng.uniform(-r * 0.5, r * 0.2))
        y = round(cy + rng.uniform(-r * 0.6, 0))
        if c.is_color(x, y, light):
            c.set(x, y, speck)


# --- nature -----------------------------------------------------------------

def oak(variant: int) -> Canvas:
    c = Canvas(32, 48)
    c.rect(14, 33, 4, 14, "dark_wood")
    c.rect(14, 33, 1, 14, "wood")
    c.set(13, 46, "dark_wood")
    c.set(18, 46, "dark_wood")
    layouts = [
        [(16, 24, 11), (8, 29, 7), (24, 29, 7), (11, 17, 7), (21, 17, 7)],
        [(16, 23, 10), (9, 27, 8), (23, 28, 8), (16, 15, 8), (12, 32, 6), (21, 33, 6)],
    ]
    blob_canopy(c, layouts[variant], seed=10 + variant)
    if variant == 1:                            # a few apples
        for x, y in [(9, 23), (22, 18), (15, 27), (24, 27)]:
            c.set(x, y + 5, "flower_red")
    c.outline("ui_dark")
    return c


def pine(variant: int) -> Canvas:
    c = Canvas(24, 44)
    c.rect(11, 36, 3, 7, "dark_wood")
    c.set(11, 36, "wood")
    tiers = [(37, 11), (29, 9), (21, 7), (14, 4.5)]
    for base_y, half in tiers:
        top = base_y - 12
        for y in range(top, base_y + 1):
            t = (y - top) / (base_y - top)
            w = max(0.6, half * t)
            for x in range(round(12 - w), round(12 + w)):
                key = "deep_green" if x >= 12 or y >= base_y - 1 else "forest"
                if x < 12 and y < base_y - 2 and (x + y) % 5 == 0:
                    key = "grass"
                c.set(x, y, key)
    if variant == 1:                            # snowy-white tips (frosty pine)
        for base_y, half in tiers:
            for x in range(round(12 - half * 0.6), 12):
                if (x * 3 + base_y) % 4 == 0:
                    c.set(x, base_y - 1, "white")
    c.outline("ui_dark")
    return c


def bush(variant: int, berries: bool = False) -> Canvas:
    c = Canvas(16, 16)
    blob_canopy(c, [(8, 10, 6.5), (5, 9, 4), (11, 9, 4)], seed=30 + variant)
    if berries:
        colors = ["flower_red", "flower_violet"]
        for x, y in [(5, 9), (10, 8), (8, 12), (12, 11), (4, 12)]:
            c.set(x, y, colors[variant % 2])
    elif variant == 1:
        for x, y in [(5, 8), (10, 7), (8, 11)]:
            c.set(x, y, "flower_pink")
    elif variant == 2:
        for x, y in [(6, 10), (11, 9), (8, 7)]:
            c.set(x, y, "flower_yellow")
    c.outline("ui_dark")
    return c


def flowers(variant: int) -> Canvas:
    petal, centre = [("flower_pink", "flower_yellow"), ("flower_yellow", "wood"),
                     ("flower_violet", "flower_yellow"), ("flower_red", "flower_yellow"),
                     ("white", "flower_yellow")][variant]
    c = Canvas(16, 16)
    spots = [(4, 7), (11, 5), (8, 11), (13, 12), (3, 13)]
    for x, y in spots:                          # stems and leaves first
        c.set(x, y + 1, "deep_green")
        c.set(x, y + 2, "deep_green")
        c.set(x + 1, y + 2, "forest")
    for x, y in spots:
        for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            c.set(x + dx, y + dy, petal)
        c.set(x, y, centre)
    return c


def tall_grass(variant: int) -> Canvas:
    rng = random.Random(50 + variant)
    c = Canvas(16, 16)
    for i in range(7 + variant):
        x = 2 + (i * 2 + rng.randint(0, 1)) % 12
        h = rng.randint(5, 10)
        lean = rng.choice([-1, 0, 1])
        for k in range(h):
            y = 15 - k
            xx = x + (lean if k > h * 0.6 else 0)
            c.set(xx, y, "deep_green" if k < h * 0.4 else "forest")
        c.set(x + lean, 15 - h, "grass")
    if variant == 2:                            # seed heads
        for x, y in [(4, 7), (9, 6), (12, 8)]:
            c.set(x, y, "cream")
    return c


def rock(variant: int) -> Canvas:
    c = Canvas(16, 16)
    shapes = [[(8, 11, 5.5, 3.8)], [(6, 12, 4, 3), (11, 11, 3.6, 3.4)], [(8, 10.5, 6, 4.5)]]
    for cx, cy, rx, ry in shapes[variant]:
        c.ellipse(cx, cy, rx, ry, "stone_dark")
        c.ellipse(cx - 0.6, cy - 0.8, rx - 0.8, ry - 0.9, "stone")
        c.set(round(cx - rx * 0.4), round(cy - ry * 0.5), "white")
    if variant == 2:                            # mossy top
        c.ellipse(7, 7.5, 3, 1.4, "grass")
        c.set(6, 7, "light_green")
    c.outline("ui_dark")
    return c


# --- decor ------------------------------------------------------------------

# Fence pieces connect to their neighbours: frame index = mask of
# N=1, E=2, S=4, W=8 (which neighbouring tiles hold fence too).
FENCE_N, FENCE_E, FENCE_S, FENCE_W = 1, 2, 4, 8


def fence(mask: int) -> Canvas:
    c = Canvas(16, 20)
    # Rails running east / west at two heights, drawn first so the post
    # sits in front of them.
    for y in (9, 14):
        x0 = 0 if mask & FENCE_W else 7
        x1 = 16 if mask & FENCE_E else 9
        if x1 - x0 > 2:
            c.rect(x0, y, x1 - x0, 2, "wood")
            c.rect(x0, y + 1, x1 - x0, 1, "dark_wood")
    # Rails running north / south: seen from above as a plank band.
    if mask & FENCE_N:
        c.rect(7, 0, 2, 8, "wood")
        c.rect(8, 0, 1, 8, "dark_wood")
    if mask & FENCE_S:
        c.rect(7, 18, 2, 2, "wood")
        c.rect(8, 18, 1, 2, "dark_wood")
    # The post: a little wider than the rails, with a lit cap.
    c.rect(5, 6, 6, 13, "wood")
    c.rect(9, 6, 2, 13, "dark_wood")
    c.rect(5, 6, 4, 1, "cream")
    c.rect(5, 8, 6, 1, "dark_wood")
    c.outline("ui_dark")
    return c


def bench(rotation: int) -> Canvas:
    c = Canvas(32, 32)
    if rotation == 0:                           # 2x1, faces the camera
        c.rect(3, 13, 26, 6, "dark_wood")       # backrest
        c.rect(3, 13, 26, 1, "wood")
        c.rect(3, 16, 26, 1, "wood")
        c.rect(2, 20, 28, 6, "wood")            # seat
        c.rect(2, 22, 28, 1, "dark_wood")
        c.rect(2, 25, 28, 1, "dark_wood")
        for x in (4, 26):
            c.rect(x, 26, 2, 5, "dark_wood")
    else:                                       # 1x2, side on
        c.rect(10, 3, 9, 26, "wood")            # seat
        for y in range(5, 29, 4):
            c.rect(10, y, 9, 1, "dark_wood")
        c.rect(19, 1, 3, 28, "dark_wood")       # backrest
        c.rect(19, 1, 1, 28, "wood")
        for y in (4, 25):
            c.rect(11, y + 3, 2, 3, "soil_dark")
    c.outline("ui_dark")
    return c


def lantern(variant: int) -> Canvas:
    c = Canvas(16, 32)
    c.rect(6, 28, 4, 3, "stone")
    c.rect(6, 30, 4, 1, "stone_dark")
    c.rect(7, 11, 2, 18, "dark_wood")
    c.rect(7, 11, 1, 18, "wood")
    c.rect(4, 4, 8, 8, "dark_wood")             # lamp housing
    c.rect(5, 5, 6, 6, "flower_yellow")
    c.rect(5, 5, 2, 2, "white")
    c.rect(3, 3, 10, 1, "ui_secondary")         # cap
    c.rect(5, 2, 6, 1, "ui_secondary")
    c.outline("ui_dark")
    return c


def signpost(variant: int) -> Canvas:
    c = Canvas(16, 24)
    c.rect(7, 12, 2, 11, "dark_wood")
    c.rect(2, 4, 12, 8, "wood")
    c.rect(2, 11, 12, 1, "dark_wood")
    c.rect(4, 6, 6, 1, "dark_wood")             # "writing"
    c.rect(4, 8, 8, 1, "dark_wood")
    c.set(13, 4, "cream")
    c.outline("ui_dark")
    return c


def notice_board(variant: int) -> Canvas:
    """2x1 tiles: two posts, a little roof and pinned notes."""
    c = Canvas(32, 32)
    for x in (4, 26):                              # posts
        c.rect(x, 8, 2, 23, "dark_wood")
    c.rect(2, 11, 28, 15, "wood")                  # board
    c.rect(2, 25, 28, 1, "dark_wood")
    c.rect(3, 12, 26, 1, "cream")                  # light top edge
    for y in range(4, 10):                         # roof
        inset = 9 - y
        c.rect(inset, y, 32 - 2 * inset, 1, "dark_wood" if y >= 8 else "forest")
    c.rect(1, 9, 30, 1, "darkest_green")
    notes = [(5, 14, 7, 8, "ui_light_cream"), (13, 15, 6, 7, "flower_yellow"),
             (21, 14, 7, 9, "ui_light_cream")]
    for x, y, w, h, col in notes:
        c.rect(x, y, w, h, col)
        c.rect(x + 1, y + 2, w - 2, 1, "ui_secondary")
        c.rect(x + 1, y + 4, w - 3, 1, "ui_secondary")
        c.set(x + w // 2, y, "flower_red")         # pin
    c.outline("ui_dark")
    return c


def barrel(variant: int) -> Canvas:
    c = Canvas(16, 20)
    for y in range(5, 19):
        bulge = 0.6 * math.sin((y - 5) / 13 * math.pi)
        x0, x1 = round(2.5 - bulge), round(13.5 + bulge)
        for x in range(x0, x1):
            c.set(x, y, "dark_wood" if x >= x1 - 3 else "wood")
    for y in (8, 15):
        c.rect(2, y, 12, 1, "soil_dark")
    c.ellipse(8, 5, 6, 2.6, "dark_wood")
    c.ellipse(8, 5, 4.6, 1.6, "soil_dark" if variant == 0 else "deep_water")
    c.outline("ui_dark")
    return c


# --- special (sold by traders, placed from the bag) ----------------------------

def cherry_tree(variant: int) -> Canvas:
    c = Canvas(32, 48)
    c.rect(14, 33, 4, 14, "dark_wood")
    c.rect(14, 33, 1, 14, "wood")
    c.set(13, 46, "dark_wood")
    c.set(18, 46, "dark_wood")
    blob_canopy(c, [(16, 24, 11), (8, 29, 7), (24, 29, 7), (11, 17, 7), (21, 17, 7)], seed=31,
                dark="flower_red", base="flower_pink", light="cream", speck="white")
    rng = random.Random(32)
    for _ in range(5):                          # petals drifting below
        c.set(rng.randint(4, 27), rng.randint(40, 46), "flower_pink")
    c.outline("ui_dark")
    return c


def sunflower(variant: int) -> Canvas:
    c = Canvas(16, 32)
    c.rect(7, 12, 2, 19, "forest")
    c.rect(8, 12, 1, 19, "deep_green")
    for x, y, d in [(4, 20, 1), (10, 24, -1)]:  # leaves
        c.rect(x, y, 3, 2, "forest")
        c.set(x + (2 if d > 0 else 0), y - 1, "grass")
    c.ellipse(8, 8, 6, 6, "flower_yellow")
    for x, y in [(2, 8), (14, 8), (8, 2), (8, 14), (4, 4), (12, 4), (4, 12), (12, 12)]:
        c.set(x, y, "sand")
    c.ellipse(8, 8, 3, 3, "dark_wood")
    c.set(7, 7, "wood")
    c.outline("ui_dark")
    return c


def glow_mushrooms(variant: int) -> Canvas:
    c = Canvas(16, 16)
    for cx, cy, r, h in [(5, 9, 3, 4), (11, 11, 2.4, 3), (8, 13, 1.8, 2)]:
        c.rect(round(cx) - 1, cy, 2, h, "cream")
        c.ellipse(cx, cy, r, r * 0.7, "light_water" if variant == 0 else "flower_violet")
        c.set(round(cx - r * 0.4), cy - 1, "white")
    c.outline("ui_dark")
    return c


def reeds(variant: int) -> Canvas:
    rng = random.Random(70 + variant)
    c = Canvas(16, 24)
    for i in range(6):
        x = 2 + i * 2 + rng.randint(0, 1)
        h = rng.randint(12, 20)
        for k in range(h):
            c.set(x, 23 - k, "forest" if k < h - 4 else "deep_green")
        if i % 2 == 0:                          # cattail heads
            c.rect(x, 23 - h, 2, 4, "dark_wood")
    c.outline("ui_dark")
    return c


def fountain(variant: int) -> Canvas:
    c = Canvas(32, 32)
    c.ellipse(16, 24, 14, 6, "stone")
    c.ellipse(16, 23, 12, 4.6, "water")
    c.ellipse(13, 22, 5, 1.6, "light_water")
    c.rect(14, 10, 4, 13, "stone")
    c.rect(17, 10, 1, 13, "stone_dark")
    c.ellipse(16, 10, 5, 2, "stone")
    c.ellipse(16, 9, 3.4, 1.2, "water")
    for x, y in [(12, 6), (20, 6), (10, 12), (22, 12), (16, 4)]:   # spray
        c.set(x, y, "light_water")
    c.outline("ui_dark")
    return c


def statue(variant: int) -> Canvas:
    c = Canvas(16, 32)
    c.rect(2, 25, 12, 6, "stone_dark")          # plinth
    c.rect(2, 25, 12, 1, "stone")
    c.rect(5, 12, 6, 13, "stone")               # robed figure
    c.rect(10, 12, 1, 13, "stone_dark")
    c.ellipse(8, 8, 3, 3.2, "stone")
    c.set(9, 9, "stone_dark")
    c.rect(3, 13, 2, 6, "stone")                # raised arm with a star
    c.set(3, 11, "gold")
    c.set(2, 10, "gold")
    c.set(4, 10, "gold")
    c.set(3, 9, "gold")
    c.outline("ui_dark")
    return c


# --- buildings ----------------------------------------------------------------

def well(variant: int) -> Canvas:
    c = Canvas(32, 40)
    c.ellipse(16, 30, 14, 8, "stone_dark")      # stone ring
    c.ellipse(16, 29, 13, 7, "stone")
    for i in range(10):
        a = i / 10 * math.tau
        c.set(round(16 + math.cos(a) * 11), round(29 + math.sin(a) * 5.5), "stone_dark")
    c.ellipse(16, 28, 9, 4.2, "dark_water")
    c.ellipse(15, 27.5, 6, 2.4, "deep_water")
    for x in (4, 26):                           # posts
        c.rect(x, 9, 2, 20, "dark_wood")
        c.rect(x, 9, 1, 20, "wood")
    c.rect(6, 13, 20, 1, "soil_dark")           # crossbar + bucket rope
    c.rect(15, 14, 1, 7, "cream")
    c.rect(13, 20, 5, 4, "wood")
    c.rect(13, 23, 5, 1, "dark_wood")
    for y in range(1, 10):                      # little roof
        half = 4 + (y - 1) * 1.6
        for x in range(round(16 - half), round(16 + half)):
            c.set(x, y, "flower_red" if (x + y) % 4 else "soil")
    c.rect(2, 9, 28, 1, "soil")
    c.outline("ui_dark")
    return c


def house(variant: int) -> Canvas:
    c = Canvas(48, 64)
    wall = "ui_cream" if variant == 0 else "cream"
    c.rect(5, 32, 38, 30, wall)                 # walls
    c.rect(5, 32, 2, 30, "wood")
    c.rect(41, 32, 2, 30, "dark_wood")
    c.rect(5, 60, 38, 2, "stone_dark")          # foundation
    c.rect(19, 44, 10, 16, "dark_wood")         # door
    c.rect(20, 45, 8, 15, "wood")
    c.set(26, 52, "gold")
    for wx in (9, 32):                          # windows
        c.rect(wx, 38, 8, 8, "dark_wood")
        c.rect(wx + 1, 39, 6, 6, "light_water")
        c.rect(wx + 1, 39, 2, 2, "white")
        c.rect(wx + 4, 39, 1, 6, "dark_wood")
        c.rect(wx - 1, 46, 10, 1, "wood")
        c.set(wx + 1, 45, "flower_pink")
        c.set(wx + 6, 45, "flower_yellow")
    roof, roof_dark = ("flower_red", "soil") if variant == 0 else ("deep_water", "dark_water")
    for y in range(4, 36):                      # roof
        half = min(24, 6 + (y - 4) * 0.62)
        for x in range(round(24 - half), round(24 + half)):
            key = roof_dark if (y % 5 == 0 or x >= 24 + half - 3) else roof
            c.set(x, y, key)
    c.rect(32, 6, 5, 10, "stone")               # chimney
    c.rect(35, 6, 2, 10, "stone_dark")
    c.rect(31, 5, 7, 2, "stone_dark")
    c.outline("ui_dark")
    return c


# --- icons ------------------------------------------------------------------

def make_icon(frame: Canvas, size: int = 18) -> Image.Image:
    """Fit a frame into a size x size icon (integer downscale only)."""
    img = frame.img.crop(frame.img.getbbox())
    factor = max(1, math.ceil(max(img.width, img.height) / size))
    if factor > 1:
        img = img.resize((max(1, img.width // factor), max(1, img.height // factor)), Image.NEAREST)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(img, ((size - img.width) // 2, (size - img.height) // 2), img)
    return out


ICON_FRAME = {"fence": FENCE_E | FENCE_W}

OBJECTS = {
    # id: (draw function, frame count)
    "oak": (oak, 2),
    "pine": (pine, 2),
    "bush": (lambda v: bush(v), 3),
    "berry_bush": (lambda v: bush(v, berries=True), 2),
    "flowers": (flowers, 5),
    "tall_grass": (tall_grass, 3),
    "rock": (rock, 3),
    "fence": (fence, 16),
    "bench": (bench, 2),
    "lantern": (lantern, 1),
    "signpost": (signpost, 1),
    "barrel": (barrel, 2),
    "notice_board": (notice_board, 1),
    "cherry_tree": (cherry_tree, 1),
    "sunflower": (sunflower, 1),
    "glow_mushrooms": (glow_mushrooms, 2),
    "reeds": (reeds, 2),
    "fountain": (fountain, 1),
    "statue": (statue, 1),
    "well": (well, 1),
    "house": (house, 2),
}


def main() -> None:
    from canvas import REPO_ROOT
    for oid, (fn, count) in OBJECTS.items():
        frames = [fn(i) for i in range(count)]
        print(strip(frames).save(f"assets/sprites/objects/{oid}.png"))
        icon_path = REPO_ROOT / f"assets/sprites/icons/{oid}.png"
        icon_path.parent.mkdir(parents=True, exist_ok=True)
        make_icon(frames[ICON_FRAME.get(oid, 0)]).save(icon_path)


if __name__ == "__main__":
    main()
