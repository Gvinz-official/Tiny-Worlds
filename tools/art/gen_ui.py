"""Wood-and-parchment UI skin: nine-patch frames for windows, HUD panels,
buttons, slots, tooltips and title ribbons.

Outputs assets/ui/skin/<name>.png at UI pixel density (the UI is 640x360,
shown 3x on a 1080p screen). tools/ui/build_theme.gd turns them into the
project theme; the margins below must match MARGINS there.

    python3 tools/art/gen_ui.py
"""

from __future__ import annotations

from canvas import Canvas
from palette import register

register({
    "ui_wood_light": "#E0AD78",
    "ui_wood_dark": "#6E4636",
    "ui_parch_shade": "#DCCBA2",
    "ui_parch_speck": "#E3D3AE",
    "ui_gold_light": "#F3E2A8",
    "ui_leaf_light": "#9BCB6E",
})

OUT = "assets/ui/skin/"


def _cut_corners(c: Canvas, r: int = 1) -> None:
    """Make the outermost corners transparent (rounded look)."""
    w, h = c.width, c.height
    for x, y in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        c.px[x, y] = (0, 0, 0, 0)
    if r > 1:
        for x, y in [(1, 0), (0, 1), (w - 2, 0), (w - 1, 1), (0, h - 2), (1, h - 1), (w - 1, h - 2), (w - 2, h - 1)]:
            c.px[x, y] = (0, 0, 0, 0)


def _ring(c: Canvas, inset: int, color: str) -> None:
    w, h = c.width, c.height
    c.hline(inset, w - 1 - inset, inset, color)
    c.hline(inset, w - 1 - inset, h - 1 - inset, color)
    for y in range(inset, h - inset):
        c.set(inset, y, color)
        c.set(w - 1 - inset, y, color)


def _parchment(c: Canvas, x0: int, y0: int, x1: int, y1: int, base: str = "ui_cream") -> None:
    c.rect(x0, y0, x1 - x0, y1 - y0, base)
    # Sparse fibres; positions repeat with the tile so the centre tiles cleanly.
    for (sx, sy) in [(2, 3), (9, 1), (5, 8), (12, 6), (1, 11), (8, 12), (13, 13), (4, 14)]:
        x, y = x0 + sx % max(1, x1 - x0), y0 + sy % max(1, y1 - y0)
        c.set(x, y, "ui_parch_speck")
        c.set(x + 1, y, "ui_parch_speck")


def _leaf_sprig(c: Canvas, x: int, y: int, flip_x: bool, flip_y: bool) -> None:
    """Two little leaves on a frame corner (7x7 area at x, y)."""
    pattern = [
        "..LL...",
        ".LGGL..",
        ".LGgL.L",
        "..LgLLG",
        "...DGgL",
        "...LgL.",
        "....L..",
    ]
    colors = {"L": "darkest_green", "G": "ui_leaf_light", "g": "forest", "D": "dark_wood"}
    for j, row in enumerate(pattern):
        for i, ch in enumerate(row):
            if ch == ".":
                continue
            px = x + (6 - i if flip_x else i)
            py = y + (6 - j if flip_y else j)
            c.set(px, py, colors[ch])


def window() -> Canvas:
    """32x32, margin 10: wood frame, leaf sprigs in the corners, parchment."""
    s = 32
    c = Canvas(s, s)
    c.rect(0, 0, s, s, "ui_dark")
    # Wood band (rows 1..4): lit top-left, shaded bottom-right.
    c.rect(1, 1, s - 2, s - 2, "wood")
    c.hline(1, s - 2, 1, "ui_wood_light")
    for y in range(1, s - 1):
        c.set(1, y, "ui_wood_light")
    c.hline(1, s - 2, s - 2, "ui_wood_dark")
    c.hline(1, s - 2, s - 3, "dark_wood")
    for y in range(2, s - 1):
        c.set(s - 2, y, "ui_wood_dark")
        c.set(s - 3, y, "dark_wood")
    # Grain flecks along the band.
    for x in range(4, s - 4, 5):
        c.set(x, 3, "dark_wood")
        c.set(x + 2, s - 4, "ui_wood_light")
    for y in range(5, s - 4, 6):
        c.set(3, y, "dark_wood")
        c.set(s - 4, y + 2, "ui_wood_light")
    # Inner dark line and parchment.
    _ring(c, 5, "ui_dark")
    _parchment(c, 6, 6, s - 6, s - 6)
    c.hline(6, s - 7, 6, "ui_parch_shade")   # soft inner shadow under the frame
    for y in range(6, s - 6):
        c.set(6, y, "ui_parch_shade")
    _cut_corners(c, 2)
    # Corner sprigs sit over the wood.
    _leaf_sprig(c, 0, 0, False, False)
    _leaf_sprig(c, s - 7, 0, True, False)
    _leaf_sprig(c, 0, s - 7, False, True)
    _leaf_sprig(c, s - 7, s - 7, True, True)
    return c


def hud() -> Canvas:
    """16x16, margin 4: slim wood rim around light parchment."""
    s = 16
    c = Canvas(s, s)
    c.rect(0, 0, s, s, "ui_dark")
    c.rect(1, 1, s - 2, s - 2, "wood")
    c.hline(1, s - 2, s - 2, "dark_wood")
    for y in range(1, s - 1):
        c.set(s - 2, y, "dark_wood")
    c.hline(1, s - 3, 1, "ui_wood_light")
    _ring(c, 2, "ui_wood_dark")
    _parchment(c, 3, 3, s - 3, s - 3, "ui_light_cream")
    _cut_corners(c, 1)
    return c


def button(state: str) -> Canvas:
    """14x14, margin 5: a parchment tile on a little wooden base."""
    s = 14
    c = Canvas(s, s)
    face = {"normal": "ui_light_cream", "hover": "white", "pressed": "gold", "disabled": "ui_parch_shade"}[state]
    rim = {"normal": "ui_wood_dark", "hover": "dark_wood", "pressed": "ui_wood_dark", "disabled": "ui_secondary"}[state]
    c.rect(0, 0, s, s, rim)
    top = 2 if state == "pressed" else 1
    depth = 1 if state == "pressed" else 3
    c.rect(1, top, s - 2, s - top - depth, face)
    # Wooden base under the tile (the "thickness").
    c.rect(1, s - depth - 1, s - 2, depth, "dark_wood" if state != "disabled" else "ui_secondary")
    if state != "pressed":
        c.hline(1, s - 2, s - depth - 1, "wood" if state != "disabled" else "stone_dark")
    # Highlight on the top edge of the face.
    hi = {"normal": "white", "hover": "white", "pressed": "ui_gold_light", "disabled": "ui_cream"}[state]
    c.hline(2, s - 3, top, hi)
    if state == "hover":
        _ring(c, 0, "ui_wood_dark")
        c.hline(2, s - 3, top + 1, "ui_gold_light")
    _cut_corners(c, 1)
    return c


def slot(state: str) -> Canvas:
    """18x18, margin 5: an inset pocket in the parchment."""
    s = 18
    c = Canvas(s, s)
    edge = {"normal": "dark_wood", "hover": "gold", "selected": "flower_yellow"}[state]
    c.rect(0, 0, s, s, edge)
    c.rect(1, 1, s - 2, s - 2, "cream" if state != "selected" else "ui_gold_light")
    # Inset: shade on top/left, light on bottom/right.
    c.hline(1, s - 2, 1, "ui_parch_shade" if state != "selected" else "gold")
    for y in range(1, s - 1):
        c.set(1, y, "ui_parch_shade" if state != "selected" else "gold")
    c.hline(2, s - 2, s - 2, "ui_light_cream")
    for y in range(2, s - 1):
        c.set(s - 2, y, "ui_light_cream")
    if state == "selected":
        _ring(c, 0, "dark_wood")
        _ring(c, 1, "flower_yellow")
    _cut_corners(c, 1)
    return c


def tooltip() -> Canvas:
    """10x10, margin 3."""
    s = 10
    c = Canvas(s, s)
    c.rect(0, 0, s, s, "ui_dark")
    c.rect(1, 1, s - 2, s - 2, "ui_light_cream")
    c.hline(1, s - 2, s - 2, "ui_parch_shade")
    _cut_corners(c, 1)
    return c


def ribbon() -> Canvas:
    """28x14, margins 8/3: a green ribbon banner for window titles."""
    w, h = 28, 14
    c = Canvas(w, h)
    # Tails.
    for y in range(3, h - 1):
        for x in range(0, 6):
            if abs((y - 3) - (h - 4) / 2) + x * 0.6 < 6:
                c.set(x, y, "deep_green")
                c.set(w - 1 - x, y, "deep_green")
    c.set(1, h // 2 + 1, "darkest_green")
    c.set(w - 2, h // 2 + 1, "darkest_green")
    # Main band.
    c.rect(4, 0, w - 8, h - 2, "darkest_green")
    c.rect(5, 1, w - 10, h - 4, "forest")
    c.hline(5, w - 6, 1, "ui_leaf_light")
    c.hline(5, w - 6, h - 4, "deep_green")
    return c


def slider_track() -> Canvas:
    """10x6, margin 3: a groove for sliders and scroll bars."""
    c = Canvas(10, 6)
    c.rect(0, 0, 10, 6, "dark_wood")
    c.rect(1, 1, 8, 4, "ui_parch_shade")
    c.hline(1, 8, 1, "ui_wood_dark")
    _cut_corners(c, 1)
    return c


def slider_fill() -> Canvas:
    """10x6, margin 3: the filled part of a slider."""
    c = Canvas(10, 6)
    c.rect(0, 0, 10, 6, "dark_wood")
    c.rect(1, 1, 8, 4, "forest")
    c.hline(1, 8, 1, "ui_leaf_light")
    _cut_corners(c, 1)
    return c


def grabber(hover: bool) -> Canvas:
    """8x10 wooden knob."""
    c = Canvas(8, 10)
    c.rect(0, 0, 8, 10, "ui_wood_dark")
    c.rect(1, 1, 6, 8, "ui_wood_light" if hover else "wood")
    c.hline(1, 6, 8, "dark_wood")
    c.hline(1, 6, 1, "white" if hover else "ui_wood_light")
    c.set(3, 4, "dark_wood"); c.set(4, 4, "dark_wood")
    c.set(3, 6, "dark_wood"); c.set(4, 6, "dark_wood")
    _cut_corners(c, 1)
    return c


def toggle(on: bool) -> Canvas:
    """18x10 switch: green with the knob right when on."""
    c = Canvas(18, 10)
    c.rect(0, 0, 18, 10, "ui_wood_dark")
    c.rect(1, 1, 16, 8, "forest" if on else "ui_parch_shade")
    c.hline(1, 16, 1, "ui_leaf_light" if on else "stone")
    _cut_corners(c, 2)
    kx = 9 if on else 1
    c.rect(kx, 1, 8, 8, "ui_wood_dark")
    c.rect(kx + 1, 2, 6, 6, "ui_light_cream")
    c.hline(kx + 1, kx + 6, 7, "gold")
    return c


def main() -> None:
    print(window().save(OUT + "window.png"))
    print(hud().save(OUT + "hud.png"))
    for st in ["normal", "hover", "pressed", "disabled"]:
        print(button(st).save(OUT + f"button_{st}.png"))
    for st in ["normal", "hover", "selected"]:
        print(slot(st).save(OUT + f"slot_{st}.png"))
    print(tooltip().save(OUT + "tooltip.png"))
    print(ribbon().save(OUT + "ribbon.png"))
    print(slider_track().save(OUT + "slider_track.png"))
    print(slider_fill().save(OUT + "slider_fill.png"))
    print(grabber(False).save(OUT + "grabber.png"))
    print(grabber(True).save(OUT + "grabber_hover.png"))
    print(toggle(True).save(OUT + "toggle_on.png"))
    print(toggle(False).save(OUT + "toggle_off.png"))


if __name__ == "__main__":
    main()
