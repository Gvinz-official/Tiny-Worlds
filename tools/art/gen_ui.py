"""Wood-and-parchment UI skin, drawn from scratch in detail.

Nine-patch frames for windows, HUD panels, plank buttons, bookmark tabs,
sewn slots, rarity frames, tooltips, title ribbons, sliders and switches,
plus 10x10 tab icons.

  window      carved frame: bevelled wood with grain running along each
              side, mitred corners, a carved groove, brass corner brackets
              and leaf sprigs; textured parchment with a soft inner shadow
              and a dog-eared bottom-right corner
  button      a light wooden plank with grain, two nails and a thick base
  tab         a bookmark: wooden when idle, parchment with a green ribbon
              edge when selected
  slot        a sewn pocket (dashed stitches)
  rarity_<n>  frames laid over a slot for rarity 1..5

Outputs assets/ui/skin/<name>.png and assets/ui/icons/<name>.png at UI
pixel density (the UI is 640x360, shown 3x on a 1080p screen).
tools/ui/build_theme.gd turns them into the project theme; the margins
noted on each function must match it.

    python3 tools/art/gen_ui.py
"""

from __future__ import annotations

from canvas import Canvas
from palette import register
import hd_people_hats  # noqa: F401  (registers the violet and red ramps)

register({
    "ui_wood_light": "#E0AD78",
    "ui_wood_dark": "#6E4636",
    "ui_wood_mid": "#C48A5C",
    "ui_wood_grain": "#9C6545",
    "ui_parch_shade": "#DCCBA2",
    "ui_parch_speck": "#E3D3AE",
    "ui_parch_fibre": "#EFE2C2",
    "ui_parch_deep": "#CDB88C",
    "ui_gold_light": "#F3E2A8",
    "ui_brass": "#C9A15A",
    "ui_brass_dark": "#8E6A35",
    "ui_leaf_light": "#9BCB6E",
    "ui_plank": "#E8C28E",
    "ui_plank_hi": "#F6DDB3",
    "ui_plank_grain": "#D2A472",
    "ui_plank_hover": "#F3D4A2",
    "ui_plank_press": "#D7AA6E",
    "ui_plank_off": "#CDBFA6",
    "ui_plank_off_dk": "#A99B84",
})

OUT = "assets/ui/skin/"
ICONS = "assets/ui/icons/"


def h01(*vals: int) -> float:
    h = 2166136261
    for v in vals:
        h = ((h ^ (v & 0xFFFF)) * 16777619) & 0xFFFFFFFF
    return (h % 1000) / 1000.0


def cut(c: Canvas, pts) -> None:
    for x, y in pts:
        if c.inside(x, y):
            c.px[x, y] = (0, 0, 0, 0)


def round_corners(c: Canvas, r: int = 1) -> None:
    w, h = c.width, c.height
    pts = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]
    if r > 1:
        pts += [(1, 0), (0, 1), (w - 2, 0), (w - 1, 1), (0, h - 2), (1, h - 1), (w - 1, h - 2), (w - 2, h - 1)]
    cut(c, pts)


def ring(c: Canvas, inset: int, color: str, x0=None, y0=None, x1=None, y1=None) -> None:
    x0 = inset if x0 is None else x0
    y0 = inset if y0 is None else y0
    x1 = c.width - 1 - inset if x1 is None else x1
    y1 = c.height - 1 - inset if y1 is None else y1
    c.hline(x0, x1, y0, color)
    c.hline(x0, x1, y1, color)
    c.vline(x0, y0, y1, color)
    c.vline(x1, y0, y1, color)


def parchment(c: Canvas, x0: int, y0: int, x1: int, y1: int, base: str = "ui_cream", period: int = 20) -> None:
    """Paper with fibres and specks. The pattern repeats every `period`
    texels so a tiled centre has no seams."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            u, v = x % period, y % period
            n = h01(u, v, 3)
            col = base
            if n < 0.05:
                col = "ui_parch_speck"
            elif n > 0.965:
                col = "ui_parch_fibre"
            # short horizontal fibres
            if h01(u // 4, v, 9) > 0.93 and base == "ui_cream":
                col = "ui_parch_speck"
            c.set(x, y, col)


# --- window ----------------------------------------------------------------------

def wood_band(c: Canvas, x: int, y: int, along: int, across: int, horizontal: bool, outer_lit: bool) -> None:
    """One side of a carved frame: bevelled wood with grain running along it.
    `across` texels thick; texel 0 is the outer edge."""
    for i in range(along):
        for j in range(across):
            px, py = (x + i, y + j) if horizontal else (x + j, y + i)
            jj = j if outer_lit else across - 1 - j
            col = "wood"
            if jj == 0:
                col = "ui_wood_light" if outer_lit else "ui_wood_dark"
            elif j == across - 1 and outer_lit:
                col = "dark_wood"                # inner bevel in shade
            elif j == 0 and not outer_lit:
                col = "ui_wood_dark"
            else:
                g = h01(i // 3 + (j * 7), j, 5)
                if g > 0.86:
                    col = "ui_wood_grain"         # grain streak
                elif g < 0.12:
                    col = "ui_wood_mid"
                if j == across // 2 and h01(i // 5, 1) > 0.25:
                    col = "ui_wood_grain"         # long grain line
            c.set(px, py, col)


def window() -> Canvas:
    """48x48, margin 14."""
    s, f = 48, 9                      # size, frame thickness (incl. outline)
    c = Canvas(s, s)
    c.rect(0, 0, s, s, "ui_dark")
    band = f - 1
    wood_band(c, 1, 1, s - 2, band, True, True)                 # top
    wood_band(c, 1, s - 1 - band, s - 2, band, True, False)     # bottom
    wood_band(c, 1, 1, s - 2, band, False, True)                # left
    wood_band(c, s - 1 - band, 1, s - 2, band, False, False)    # right
    # Mitre joints: a fine dark diagonal in each corner.
    for k in range(1, f):
        c.set(k, k, "ui_wood_dark")
        c.set(s - 1 - k, k, "ui_wood_dark")
        c.set(k, s - 1 - k, "ui_wood_dark")
        c.set(s - 1 - k, s - 1 - k, "ui_wood_dark")
    # Carved groove half way across the band.
    g = 4
    ring(c, g, "ui_wood_dark")
    c.hline(g + 1, s - 2 - g, g + 1, "ui_wood_light")
    c.vline(g + 1, g + 1, s - 2 - g, "ui_wood_light")
    # Inner dark line, then parchment with a soft inner shadow.
    ring(c, f, "ui_dark")
    parchment(c, f + 1, f + 1, s - 2 - f, s - 2 - f)
    c.hline(f + 1, s - 2 - f, f + 1, "ui_parch_shade")
    c.vline(f + 1, f + 1, s - 2 - f, "ui_parch_shade")
    c.hline(f + 2, s - 3 - f, f + 2, "ui_parch_speck")
    # Dog-eared bottom-right corner of the paper.
    ex, ey = s - 2 - f, s - 2 - f
    for k in range(5):
        for m in range(5 - k):
            c.set(ex - k, ey - m, "ui_parch_deep" if k + m == 4 else "ui_light_cream")
    for k in range(5):
        c.set(ex - k, ey - (4 - k), "ui_parch_deep")
    c.set(ex, ey, "ui_dark")
    c.set(ex - 1, ey, "ui_dark")
    c.set(ex, ey - 1, "ui_dark")
    round_corners(c, 2)
    # Brass corner brackets with a rivet, and leaf sprigs.
    for fx, fy in ((False, False), (True, False), (False, True), (True, True)):
        bracket(c, fx, fy, s)
    leaf_sprig(c, 0, 0, False, False)
    leaf_sprig(c, s - 7, 0, True, False)
    return c


def bracket(c: Canvas, flip_x: bool, flip_y: bool, s: int) -> None:
    pat = [
        "BBBBBB.",
        "BHHHHd.",
        "BHrRd..",
        "BHRd...",
        "BHd....",
        "Bd.....",
        ".......",
    ]
    cols = {"B": "ui_brass_dark", "H": "ui_brass", "d": "ui_brass_dark", "r": "ui_gold_light", "R": "ui_brass_dark"}
    for j, row in enumerate(pat):
        for i, ch in enumerate(row):
            if ch == ".":
                continue
            x = s - 1 - i if flip_x else i
            y = s - 1 - j if flip_y else j
            c.set(x, y, cols[ch])


def leaf_sprig(c: Canvas, x: int, y: int, flip_x: bool, flip_y: bool) -> None:
    pattern = [
        ".......",
        "...LL..",
        "..LGgL.",
        ".LGGgL.",
        "..LgL..",
        "...L...",
        ".......",
    ]
    colors = {"L": "darkest_green", "G": "ui_leaf_light", "g": "forest"}
    for j, row in enumerate(pattern):
        for i, ch in enumerate(row):
            if ch == ".":
                continue
            px = x + (6 - i if flip_x else i) + (8 if not flip_x else -8)
            py = y + (6 - j if flip_y else j) - 1
            c.set(px, py, colors[ch])


def hud() -> Canvas:
    """16x16, margin 5: a slim bevelled wood rim around light parchment."""
    s = 16
    c = Canvas(s, s)
    c.rect(0, 0, s, s, "ui_dark")
    c.rect(1, 1, s - 2, s - 2, "wood")
    c.hline(1, s - 2, 1, "ui_wood_light")
    c.vline(1, 1, s - 2, "ui_wood_light")
    c.hline(1, s - 2, s - 2, "ui_wood_dark")
    c.vline(s - 2, 2, s - 2, "ui_wood_dark")
    for x in range(3, s - 3, 3):
        c.set(x, 2, "ui_wood_grain")
        c.set(x + 1, s - 3, "ui_wood_mid")
    ring(c, 3, "ui_dark")
    parchment(c, 4, 4, s - 5, s - 5, "ui_light_cream", 8)
    c.hline(4, s - 5, 4, "ui_parch_speck")
    round_corners(c, 1)
    for (x, y) in ((1, 1), (s - 2, 1), (1, s - 2), (s - 2, s - 2)):
        c.set(x, y, "ui_brass")
    return c


def field(focus: bool) -> Canvas:
    """12x12, margin 3: an inset paper box for text fields and menu rows."""
    s = 12
    c = Canvas(s, s)
    c.rect(0, 0, s, s, "ui_brass_dark" if focus else "dark_wood")
    parchment(c, 1, 1, s - 2, s - 2, "ui_light_cream" if focus else "cream", 6)
    c.hline(1, s - 2, 1, "ui_parch_deep")
    c.vline(1, 1, s - 2, "ui_parch_shade")
    c.hline(2, s - 2, s - 2, "ui_light_cream")
    round_corners(c, 1)
    return c


# --- buttons & tabs ------------------------------------------------------------------

PLANK = {
    "normal": ("ui_plank", "ui_plank_hi", "ui_plank_grain", "ui_wood_dark"),
    "hover": ("ui_plank_hover", "white", "ui_plank", "dark_wood"),
    "pressed": ("ui_plank_press", "ui_plank", "ui_wood_mid", "ui_wood_dark"),
    "disabled": ("ui_plank_off", "ui_parch_fibre", "ui_plank_off_dk", "ui_plank_off_dk"),
}


def button(state: str) -> Canvas:
    """18x18, margin 6: a light wooden plank on a thick base."""
    s = 18
    c = Canvas(s, s)
    face, hi, grain, base = PLANK[state]
    c.rect(0, 0, s, s, "ui_dark" if state != "disabled" else "ui_secondary")
    pressed = state == "pressed"
    top = 2 if pressed else 1
    depth = 1 if pressed else 3
    fb = s - 2 - depth                 # last face row
    c.rect(1, top, s - 2, fb - top + 1, face)
    # Grain only in the top and bottom borders: the stretched middle stays
    # plain so it never runs through the text like a strike-through.
    for y in (top + 2, fb - 1):
        for x in range(2, s - 2):
            if h01(x // 3, y, 4) > 0.45:
                c.set(x, y, grain)
    c.hline(2, s - 3, top, hi)
    c.vline(1, top, fb, hi)
    c.vline(s - 2, top + 1, fb, grain)
    # nails
    if state != "disabled":
        for nx in (3, s - 4):
            c.set(nx, top + 2, "ui_wood_dark")
            c.set(nx - 1, top + 2 - 0, hi)
    # base (plank thickness)
    c.rect(1, fb + 1, s - 2, depth, base)
    if not pressed:
        c.hline(1, s - 2, fb + 1, "dark_wood" if state != "disabled" else "ui_plank_off_dk")
    if state == "hover":
        ring(c, 0, "ui_brass_dark")
    round_corners(c, 1)
    return c


def tab(state: str) -> Canvas:
    """18x18, margin 6: a bookmark tab, open at the bottom."""
    s = 18
    c = Canvas(s, s)
    sel = state == "selected"
    face = {"normal": "ui_wood_mid", "hover": "ui_wood_light", "selected": "ui_light_cream"}[state]
    c.rect(0, 0, s, s, "ui_dark")
    c.rect(1, 1, s - 2, s - 1, face)
    if sel:
        c.rect(1, 1, s - 2, 2, "forest")           # ribbon edge
        c.hline(1, s - 2, 1, "ui_leaf_light")
        parchment(c, 1, 3, s - 2, s - 1, "ui_light_cream", 12)
        c.hline(1, s - 2, 3, "ui_parch_fibre")
    else:
        for y in range(4, s, 3):
            for x in range(2, s - 2):
                if h01(x // 3, y, 8) > 0.35:
                    c.set(x, y, "ui_wood_grain" if state == "normal" else "ui_wood_mid")
        c.hline(2, s - 3, 1, "ui_wood_light" if state == "normal" else "ui_plank_hi")
        c.rect(1, s - 2, s - 2, 1, "ui_wood_dark")  # shadow where it tucks in
    cut(c, [(0, 0), (1, 0), (0, 1), (s - 1, 0), (s - 2, 0), (s - 1, 1)])
    c.set(1, 1, "ui_dark")
    c.set(s - 2, 1, "ui_dark")
    return c


# --- slots & rarity -------------------------------------------------------------------

def slot(state: str) -> Canvas:
    """22x22, margin 7: a sewn pocket in the parchment."""
    s = 22
    c = Canvas(s, s)
    edge = {"normal": "dark_wood", "hover": "ui_brass_dark", "selected": "ui_brass_dark"}[state]
    c.rect(0, 0, s, s, edge)
    inner = "ui_parch_shade" if state != "selected" else "ui_gold_light"
    parchment(c, 1, 1, s - 2, s - 2, "cream" if state != "selected" else "ui_gold_light", 10)
    c.hline(1, s - 2, 1, inner)
    c.vline(1, 1, s - 2, inner)
    c.hline(1, s - 2, 2, "ui_parch_deep" if state != "selected" else "gold")
    c.hline(2, s - 2, s - 2, "ui_light_cream")
    c.vline(s - 2, 2, s - 2, "ui_light_cream")
    stitch = {"normal": "ui_wood_grain", "hover": "ui_brass", "selected": "gold"}[state]
    for k in range(4, s - 4):
        if k % 3 != 0:
            c.set(k, 3, stitch)
            c.set(k, s - 4, stitch)
            c.set(3, k, stitch)
            c.set(s - 4, k, stitch)
    if state == "selected":
        ring(c, 0, "ui_dark")
        ring(c, 1, "flower_yellow")
    round_corners(c, 1)
    return c


RARITY = {  # (main, light, dark)
    1: ("light_green", "ui_leaf_light", "forest"),
    2: ("water", "light_water", "deep_water"),
    3: ("flower_violet", "hd_hat_violet_1", "hd_hat_violet_3"),
    4: ("gold", "ui_gold_light", "ui_brass_dark"),
    5: ("flower_red", "flower_pink", "hd_hat_red_3"),
}


def rarity_frame(r: int) -> Canvas:
    """22x22, margin 7: a frame laid over a slot; the centre stays clear."""
    s = 22
    c = Canvas(s, s)
    main, light, dark = RARITY[r]
    ring(c, 1, main)
    if r >= 3:
        ring(c, 2, dark)
    c.hline(2, s - 3, 1, light)
    # corner ornaments, richer with rarity
    for fx in (False, True):
        for fy in (False, True):
            def p(x, y, col):
                c.set(s - 1 - x if fx else x, s - 1 - y if fy else y, col)
            p(1, 1, light)
            if r >= 2:
                p(2, 2, main)
                p(3, 1, dark)
                p(1, 3, dark)
            if r >= 3:
                p(0, 0, dark)
                p(3, 3, light)
            if r >= 4:
                p(4, 1, main)
                p(1, 4, main)
                p(4, 2, dark)
                p(2, 4, dark)
            if r >= 5:
                p(5, 1, light)
                p(1, 5, light)
    if r >= 4:     # a gem at the top centre
        m = s // 2
        c.set(m - 1, 1, light)
        c.set(m, 1, light)
        c.set(m - 1, 2, main)
        c.set(m, 2, dark)
        c.set(m - 1, 0, dark)
        c.set(m, 0, dark)
    return c


# --- small parts ---------------------------------------------------------------------

def tooltip() -> Canvas:
    """12x12, margin 4."""
    s = 12
    c = Canvas(s, s)
    c.rect(0, 0, s, s, "ui_dark")
    parchment(c, 1, 1, s - 2, s - 2, "ui_light_cream", 6)
    c.hline(1, s - 2, s - 2, "ui_parch_shade")
    c.vline(s - 2, 1, s - 2, "ui_parch_shade")
    c.hline(1, s - 3, 1, "white")
    round_corners(c, 1)
    return c


def ribbon() -> Canvas:
    """36x16, margins 10/3: a green ribbon banner with folded, notched tails."""
    w, h = 36, 16
    c = Canvas(w, h)
    # tails, lower than the band, with a V notch cut into the outer end
    mid = 4 + (h - 5) / 2
    for y in range(4, h - 1):
        for x in range(0, 8):
            if x < 3 - abs(y + 0.5 - mid) * 0.9:
                continue
            col = "deep_green"
            if y == 4:
                col = "forest"
            elif y == h - 2 or x == 0 or x < 3.2 - abs(y + 0.5 - mid) * 0.9:
                col = "darkest_green"
            c.set(x, y, col)
            c.set(w - 1 - x, y, col)
    # fold shadows where the tails go behind the band
    for y in range(h - 5, h - 1):
        c.set(7, y, "darkest_green")
        c.set(w - 8, y, "darkest_green")
    # main band
    c.rect(5, 0, w - 10, h - 3, "darkest_green")
    c.rect(6, 1, w - 12, h - 5, "forest")
    c.hline(6, w - 7, 1, "ui_leaf_light")
    c.hline(6, w - 7, 2, "light_green")
    c.hline(6, w - 7, h - 5, "deep_green")
    for x in range(7, w - 7):              # stitched edges
        if x % 2:
            c.set(x, 3, "deep_green")
            c.set(x, h - 6, "darkest_green")
    return c


def slider_track() -> Canvas:
    """12x8, margin 3: a carved groove."""
    c = Canvas(12, 8)
    c.rect(0, 0, 12, 8, "dark_wood")
    c.rect(1, 1, 10, 6, "ui_parch_shade")
    c.hline(1, 10, 1, "ui_wood_dark")
    c.hline(1, 10, 2, "ui_parch_deep")
    c.hline(1, 10, 6, "ui_light_cream")
    round_corners(c, 1)
    return c


def slider_fill() -> Canvas:
    """12x8, margin 3: the filled part of a slider."""
    c = Canvas(12, 8)
    c.rect(0, 0, 12, 8, "dark_wood")
    c.rect(1, 1, 10, 6, "forest")
    c.hline(1, 10, 1, "ui_leaf_light")
    c.hline(1, 10, 2, "light_green")
    c.hline(1, 10, 6, "deep_green")
    round_corners(c, 1)
    return c


def grabber(hover: bool) -> Canvas:
    """10x12 wooden knob with a brass cap."""
    c = Canvas(10, 12)
    c.rect(0, 0, 10, 12, "ui_dark")
    c.rect(1, 1, 8, 10, "ui_plank_hover" if hover else "ui_plank")
    c.hline(1, 8, 9, "ui_wood_mid")
    c.hline(1, 8, 10, "dark_wood")
    c.hline(2, 7, 1, "white" if hover else "ui_plank_hi")
    for y in (4, 6):
        c.hline(3, 6, y, "ui_wood_grain")
    c.rect(4, 2, 2, 1, "ui_brass")
    round_corners(c, 1)
    return c


def toggle(on: bool) -> Canvas:
    """20x11 switch: green with the knob right when on."""
    w, h = 20, 11
    c = Canvas(w, h)
    c.rect(0, 0, w, h, "ui_dark")
    c.rect(1, 1, w - 2, h - 2, "forest" if on else "ui_parch_shade")
    c.hline(1, w - 2, 1, "ui_leaf_light" if on else "ui_parch_deep")
    c.hline(1, w - 2, h - 2, "deep_green" if on else "ui_light_cream")
    round_corners(c, 2)
    kx = w - 10 if on else 1
    c.rect(kx, 1, 9, h - 2, "ui_dark")
    c.rect(kx + 1, 2, 7, h - 4, "ui_plank")
    c.hline(kx + 1, kx + 7, 2, "ui_plank_hi")
    c.hline(kx + 1, kx + 7, h - 3, "ui_wood_mid")
    c.set(kx + 4, 5, "ui_brass")
    return c


# --- tab icons (10x10) -------------------------------------------------------------------

ICON_PATTERNS = {
    "bag": (["...dd.....", "..d..d....", ".dddddddd.", ".dWWWWWWd.", ".dWwwwwWd.", ".dWwGGwWd.", ".dWwGGwWd.", ".dWwwwwWd.", ".ddddddd d", ".........."],
            {"d": "ui_wood_dark", "W": "wood", "w": "ui_wood_light", "G": "gold"}),
    "paw": (["..d....d..", ".dWd..dWd.", ".dWd..dWd.", "..d.dd.d..", "....dWd...", "...dWWWd..", "..dWWWWWd.", "..dWWWWWd.", "...ddddd..", ".........."],
            {"d": "ui_wood_dark", "W": "wood"}),
    "fish": ([".........", "...dddd...", "..dBBBBd.d", ".dBwBBBBdd", ".dBBBBBBBd", "..dbbbbd.d", "...dddd...", "..........", "..........", ".........."],
             {"d": "deep_water", "B": "water", "b": "light_water", "w": "white"}),
    "sparkle": (["....d.....", "....Y.....", "...dYd....", "dYYYwYYYd.", "...dYd....", "....Y...d.", "....d..dYd", "........d.", "..........", ".........."],
                {"d": "ui_brass_dark", "Y": "gold", "w": "white"}),
    "letter": (["..........", ".dddddddd.", ".dwWWWWwd.", ".dWwWWwWd.", ".dWWwwWWd.", ".dWWWWWWd.", ".dWWWWWWd.", ".dddddddd.", "..........", ".........."],
               {"d": "ui_wood_dark", "W": "ui_light_cream", "w": "flower_red"}),
    "tree": (["...dddd...", "..dGGGgd..", ".dGGGGggd.", ".dGGGggggd", ".dGgggggd.", "..ddggdd..", "....dd....", "....WW....", "...dWWd...", ".........."],
             {"d": "darkest_green", "G": "ui_leaf_light", "g": "forest", "W": "wood"}),
    "flower": (["...pp.....", "..pPPp....", ".pPyyPp...", ".pPyyPp...", "..pPPp....", "...gg.....", "..gGg.....", "....g.....", "....g.....", ".........."],
               {"p": "hd_hat_red_3", "P": "flower_pink", "y": "flower_yellow", "g": "forest", "G": "ui_leaf_light"}),
    "lantern": (["...dddd...", "....dd....", "...dddd...", "..dYYYYd..", "..dYwYYd..", "..dYYYYd..", "..dYYYYd..", "...dddd...", "..........", ".........."],
                {"d": "stone_dark", "Y": "flower_yellow", "w": "white"}),
    "house": (["....dd....", "...dRRd...", "..dRRRRd..", ".dRRRRRRd.", "dddddddddd", ".dWWWWWWd.", ".dWwWdWWd.", ".dWWWdWWd.", ".dddddddd.", ".........."],
              {"d": "ui_wood_dark", "R": "flower_red", "W": "ui_light_cream", "w": "light_water"}),
    "star": (["....d.....", "...dYd....", "...dYd....", "ddYYwYYdd.", ".dYYYYYd..", "..dYYYd...", ".dYYdYYd..", ".dYd.dYd..", ".dd...dd..", ".........."],
             {"d": "ui_brass_dark", "Y": "gold", "w": "white"}),
    "shovel": (["......dd..", ".....dWd..", "....dWd...", "...dWd....", "..ddd.....", ".dSSd.....", "dSsSd.....", "dSSd......", ".dd.......", ".........."],
               {"d": "ui_dark", "W": "wood", "S": "stone", "s": "white"}),
    "screen": (["..........", "dddddddddd", "dBBBBBBBBd", "dBbBBBBBBd", "dBBBBBGBBd", "dBBBBGGGBd", "dddddddddd", "....dd....", "..dddddd..", ".........."],
               {"d": "ui_dark", "B": "water", "b": "white", "G": "forest"}),
    "sound": (["......d...", ".....dd...", "..ddd.d...", ".dWWd.d.d.", ".dWWd.d..d", ".dWWd.d.d.", "..ddd.d...", ".....dd...", "......d...", ".........."],
              {"d": "ui_dark", "W": "ui_plank"}),
    "gear": (["...d..d...", "..dWddWd..", ".dWWWWWWd.", "ddWWddWWdd", ".dWd..dWd.", ".dWd..dWd.", "ddWWddWWdd", ".dWWWWWWd.", "..dWddWd..", "...d..d..."],
             {"d": "ui_dark", "W": "stone"}),
    "key": ([".dddd.....", "dYYYYd....", "dYddYd....", "dYddYd....", "dYYYYd....", ".dYYddddd.", "..ddYYYYYd", ".....dYdYd", ".....d.d.d", ".........."],
            {"d": "ui_brass_dark", "Y": "gold"}),
    "scroll": (["..dddddd..", ".dWWWWWWd.", "dWdddddWd.", ".dWWWWWWd.", ".dWddddWd.", ".dWWWWWWd.", ".dWdddWWd.", ".dWWWWWWd.", "dWddddddWd", ".dddddddd."],
               {"d": "ui_wood_dark", "W": "ui_light_cream"}),
    "trophy": (["dddddddd..", "dYYwYYYd..", "dYYYYYYd..", ".dYYYYd...", "..dYYd....", "...dd.....", "...dd.....", "..dddd....", ".dWWWWd...", ".dddddd..."],
               {"d": "ui_brass_dark", "Y": "gold", "w": "white", "W": "wood"}),
    "play": ([".dd.......", ".dGdd.....", ".dGGGdd...", ".dGgGGGdd.", ".dGggGGGGd", ".dGgGGGdd.", ".dGGGdd...", ".dGdd.....", ".dd.......", ".........."],
             {"d": "darkest_green", "G": "ui_leaf_light", "g": "forest"}),
    "heart": (["..........", ".dd...dd..", "dRRd.dRRd.", "dRwRdRRRd.", "dRRRRRRRd.", ".dRRRRRd..", "..dRRRd...", "...dRd....", "....d.....", ".........."],
              {"d": "hd_hat_red_3", "R": "flower_red", "w": "white"}),
    "door": (["..dddddd..", ".dWWWWWWd.", ".dWwWWwWd.", ".dWwWWwWd.", ".dWWWWYWd.", ".dWwWWwWd.", ".dWwWWwWd.", ".dWWWWWWd.", "dddddddddd", ".........."],
             {"d": "ui_wood_dark", "W": "wood", "w": "ui_wood_grain", "Y": "gold"}),
    "pointer": (["..........", "...dd.....", "...dGd....", "dddGGGd...", "dGGGGgGd..", "dGggggGGd.", "dddGgGGd..", "...dGgd...", "...dd.....", ".........."],
                {"d": "darkest_green", "G": "ui_leaf_light", "g": "forest"}),
}


def icon(name: str) -> Canvas:
    rows, cols = ICON_PATTERNS[name]
    c = Canvas(10, 10)
    for j, row in enumerate(rows[:10]):
        for i, ch in enumerate(row[:10]):
            if ch in cols:
                c.set(i, j, cols[ch])
    return c


def main() -> None:
    print(window().save(OUT + "window.png"))
    print(hud().save(OUT + "hud.png"))
    for st in ["normal", "hover", "pressed", "disabled"]:
        print(button(st).save(OUT + f"button_{st}.png"))
    for st in ["normal", "hover", "selected"]:
        print(tab(st).save(OUT + f"tab_{st}.png"))
        print(slot(st).save(OUT + f"slot_{st}.png"))
    for r in RARITY:
        print(rarity_frame(r).save(OUT + f"rarity_{r}.png"))
    print(tooltip().save(OUT + "tooltip.png"))
    print(field(False).save(OUT + "field.png"))
    print(field(True).save(OUT + "field_focus.png"))
    print(ribbon().save(OUT + "ribbon.png"))
    print(slider_track().save(OUT + "slider_track.png"))
    print(slider_fill().save(OUT + "slider_fill.png"))
    print(grabber(False).save(OUT + "grabber.png"))
    print(grabber(True).save(OUT + "grabber_hover.png"))
    print(toggle(True).save(OUT + "toggle_on.png"))
    print(toggle(False).save(OUT + "toggle_off.png"))
    for name in ICON_PATTERNS:
        print(icon(name).save(ICONS + f"{name}.png"))


if __name__ == "__main__":
    main()
