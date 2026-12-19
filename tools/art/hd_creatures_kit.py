"""Shared toolkit for the HD creature sprites (2 texels per world unit).

A creature frame is built from soft 3D primitives (ellipsoids, capsules,
flat polygons) on a `Sprite`. Every texel remembers its material *role*
(fur, belly, wing, ...) and how much top-left light it receives; the frame is
then rendered into a palette-locked `Canvas`:

* each role maps to a 5-tone ramp (highlight, mid, shade, deep, line),
  registered with `palette.register` under `hd_cr_<ramp>_<n>`;
* light comes from the top-left, tones are banded (no noise); fur/feather
  roles get a small stable tuft pattern so the band edges form 2-3 texel
  clusters instead of smooth arcs;
* a selective outline in the creature's own colour: the deep tone on the
  top/left, the darker line tone on the bottom/right;
* "crease" lines where a front form overlaps one behind it (head over body,
  near leg over belly).

Rare colourings render the very same drawing with other ramps per role, so
their poses are identical by construction.
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field

import palette
from canvas import Canvas

ROWS = ["idle", "move", "sleep", "interact"]
FRAMES = 4

# --- colour ramps: highlight, mid, shade, deep, line -------------------------------

RAMPS: dict[str, list[str]] = {
    "cream_fur": ["#FFF7E8", "#F4E3C4", "#E0C49E", "#BF9C7A", "#7F5E4E"],
    "belly": ["#FFF9EC", "#F7EBCF", "#E6D2AE", "#C7AB86", "#806250"],
    "orange_fur": ["#F2B271", "#DB8C4E", "#BA6B3E", "#8F4F33", "#5C3229"],
    "brown_fur": ["#D9A676", "#B98456", "#946445", "#714A38", "#4A302B"],
    "wood": ["#E3B27C", "#C98B52", "#A46E46", "#7E523A", "#513430"],
    "dark_brown": ["#A97E5F", "#85603F", "#664834", "#4B342B", "#30211F"],
    "grey_fur": ["#E0DDD5", "#BDB9B1", "#9A9692", "#77757A", "#4A4852"],
    "frog_green": ["#B4D98A", "#7DBD65", "#579B58", "#397C55", "#25553F"],
    "frog_belly": ["#F0F2C6", "#D4E9A2", "#B4D98A", "#8DBA6F", "#4F7A4C"],
    "leaf_skin": ["#D4E9A2", "#B4D98A", "#8DBA6F", "#6A9A5A", "#3E6A45"],
    "shell_green": ["#9FCB78", "#6FAE5E", "#4E8E55", "#36704C", "#234A38"],
    "pink": ["#F8CABD", "#EBA092", "#CC786F", "#A35B58", "#6E3B3E"],
    "red": ["#F29484", "#DA6B69", "#B54F56", "#8B3A49", "#5A2636"],
    "yellow": ["#FFF0B2", "#F5D57C", "#DDB259", "#B38842", "#6E4F2E"],
    "gold": ["#FAE7A8", "#EBC56C", "#CB9C4B", "#9C7239", "#5E4426"],
    "ink": ["#6A6270", "#48404D", "#352F3A", "#28232D", "#1C181F"],
    "white_feather": ["#FFF9EC", "#F1EADC", "#DCD2C3", "#B8AD9F", "#6F6869"],
    "water": ["#A4E2E9", "#6CC0DA", "#4498BE", "#2D739E", "#1E4A70"],
    "light_water": ["#E6FAF9", "#BDEDF0", "#94D6E2", "#6DB6CF", "#3F7E9C"],
    "violet": ["#DCCDEE", "#B096CF", "#8A70AE", "#654F86", "#3E3159"],
    "slate": ["#82A0A3", "#5E7A7D", "#45605F", "#334A4C", "#1F2D33"],
    "moon": ["#FFFBF2", "#EEEAE2", "#D4D0DC", "#AEAAC2", "#5E5A7A"],
    "snail_skin": ["#EEDDBE", "#D7C09D", "#B59F84", "#8E7C6D", "#5A4C4A"],
    "sand": ["#F6D79A", "#E7B66F", "#C99558", "#A27445", "#664633"],
    "stone": ["#CFCCC5", "#A9A6A0", "#8A8886", "#6A696E", "#43424B"],
    "glow": ["#FFFDE0", "#FFF3A6", "#F6DA78", "#D9B25A", "#8A6A35"],
    "glow_blue": ["#F2FFFE", "#C9F4F4", "#97E0E8", "#6DC0D6", "#3C7C9A"],
    "night_blue": ["#6E7FA8", "#52628C", "#3D4A70", "#2D3858", "#1C2340"],
    "rose_gold": ["#FBD9C0", "#EFB494", "#D48E74", "#AD6C5C", "#6E4040"],
    "mint": ["#E2F6E2", "#BFE6C4", "#93CDA3", "#6BAA84", "#3C6B57"],
    "lavender_fur": ["#ECE2F4", "#D2C2E4", "#B29FCB", "#8C7AA8", "#56496E"],
    "silver": ["#F2F0EC", "#D3D1CE", "#AFADB0", "#8A8992", "#55545F"],
    "black_fur": ["#6E6774", "#514A57", "#3C3642", "#2C2731", "#1B171E"],
    "rust": ["#E39467", "#C2704A", "#9C5539", "#76402E", "#4A2822"],
    "teal": ["#8FD5C6", "#5DB4A6", "#3F8F87", "#2D6D6B", "#1C4447"],
    "coral": ["#FFB9A2", "#F38E7C", "#D06B66", "#A64F55", "#6C3240"],
}

EYE_INK = "#2A2430"      # pupils (warm near-black, never pure)
EYE_SHINE = "#FFF9EC"    # eye highlight
HEART = ["#F29484", "#D86A6A", "#8B3A49"]

palette.register({f"hd_cr_{k}_{i}": v for k, ramp in RAMPS.items() for i, v in enumerate(ramp)})
palette.register({"hd_cr_eye": EYE_INK, "hd_cr_shine": EYE_SHINE,
                  "hd_cr_heart_0": HEART[0], "hd_cr_heart_1": HEART[1], "hd_cr_heart_2": HEART[2]})

_LX, _LY, _LZ = -0.52, -0.62, 0.59
_n = math.sqrt(_LX * _LX + _LY * _LY + _LZ * _LZ)
LIGHT = (_LX / _n, _LY / _n, _LZ / _n)

# Tone thresholds on the light value (dot of normal and light).
TONE_CUTS = (0.78, 0.38, -0.05)

# Texture patterns (local coordinates, so they move with the body part).
_FUR = [
    [1, 1, 0, 0, -1, 0],
    [0, 0, -1, -1, 0, 1],
    [-1, 0, 0, 1, 1, 0],
    [0, -1, 1, 0, 0, -1],
]
_FEATHER = [
    [1, 1, 1, 0, -1, 0],
    [0, 0, -1, -1, 0, 0],
    [0, 1, 1, 1, 0, -1],
    [-1, 0, 0, -1, -1, 0],
]
TEXTURES = {"fur": (_FUR, 0.16), "feather": (_FEATHER, 0.16), "soft": (_FUR, 0.08)}


def ramp_name(key: str, i: int) -> str:
    return f"hd_cr_{key}_{i}"


@dataclass
class Cell:
    role: str
    light: float
    depth: int
    crease: bool = False
    fixed: str | None = None       # palette name that ignores lighting


@dataclass
class Sprite:
    """One creature frame under construction (w x h texels)."""

    w: int
    h: int
    mats: dict[str, str] = field(default_factory=dict)
    cells: dict[tuple[int, int], Cell] = field(default_factory=dict)
    depth: int = 0
    overlay: list[tuple[int, int, str]] = field(default_factory=list)

    # --- helpers ----------------------------------------------------------------
    def ramp(self, role: str) -> str:
        return self.mats.get(role, role)

    def _tex(self, tex: str | None, lx: int, ly: int) -> float:
        if not tex:
            return 0.0
        pat, amp = TEXTURES[tex]
        return pat[ly % len(pat)][lx % len(pat[0])] * amp

    def _put(self, x: int, y: int, role: str, light: float, crease: bool) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.cells[(x, y)] = Cell(role, light, self.depth, crease)

    def _next(self) -> None:
        self.depth += 1

    # --- 3D primitives -------------------------------------------------------------
    def ell(self, cx: float, cy: float, rx: float, ry: float, role: str, *,
            rot: float = 0.0, tex: str | None = None, lift: float = 0.0,
            crease: bool = False, flat: float = 1.0) -> None:
        """Ellipsoid lit from the top-left. rot in degrees; flat<1 flattens it."""
        self._next()
        ca, sa = math.cos(math.radians(rot)), math.sin(math.radians(rot))
        r = max(rx, ry) + 1
        ox, oy = round(cx), round(cy)
        for y in range(int(cy - r) - 1, int(cy + r) + 2):
            for x in range(int(cx - r) - 1, int(cx + r) + 2):
                dx, dy = x + 0.5 - cx, y + 0.5 - cy
                u = (dx * ca + dy * sa) / rx
                v = (-dx * sa + dy * ca) / ry
                d2 = u * u + v * v
                if d2 > 1.0:
                    continue
                nx = u * ca - v * sa
                ny = u * sa + v * ca
                nz = math.sqrt(max(0.0, 1.0 - d2)) * flat + (1 - flat) * 0.6
                ln = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
                light = (nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]) / ln
                light += lift + self._tex(tex, x - ox, y - oy)
                self._put(x, y, role, light, crease)

    def capsule(self, x0: float, y0: float, x1: float, y1: float, r0: float, r1: float,
                role: str, *, tex: str | None = None, lift: float = 0.0,
                crease: bool = False) -> None:
        """Rounded limb/tube from (x0,y0) radius r0 to (x1,y1) radius r1."""
        self._next()
        vx, vy = x1 - x0, y1 - y0
        ll = vx * vx + vy * vy or 1e-6
        rr = max(r0, r1) + 1
        ox, oy = round(x0), round(y0)
        for y in range(int(min(y0, y1) - rr) - 1, int(max(y0, y1) + rr) + 2):
            for x in range(int(min(x0, x1) - rr) - 1, int(max(x0, x1) + rr) + 2):
                px, py = x + 0.5 - x0, y + 0.5 - y0
                t = max(0.0, min(1.0, (px * vx + py * vy) / ll))
                dx, dy = px - t * vx, py - t * vy
                rad = r0 + (r1 - r0) * t
                d = math.sqrt(dx * dx + dy * dy)
                if d > rad:
                    continue
                nx, ny = dx / rad, dy / rad
                nz = math.sqrt(max(0.0, 1 - nx * nx - ny * ny))
                light = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
                light += lift + self._tex(tex, x - ox, y - oy)
                self._put(x, y, role, light, crease)

    def poly(self, pts: list[tuple[float, float]], role: str, *, lift: float = 0.0,
             crease: bool = False, grad: float = 0.35, tex: str | None = None) -> None:
        """Flat polygon (wings, fins, ears) with a soft top-left gradient."""
        self._next()
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        sx, sy = max(1.0, (x1 - x0) / 2), max(1.0, (y1 - y0) / 2)
        for y in range(int(y0) - 1, int(y1) + 2):
            for x in range(int(x0) - 1, int(x1) + 2):
                if _inside(pts, x + 0.5, y + 0.5):
                    g = -((x + 0.5 - cx) / sx * 0.5 + (y + 0.5 - cy) / sy * 0.6) * grad
                    self._put(x, y, role, 0.5 + g + lift + self._tex(tex, x, y), crease)

    # --- painting on top ---------------------------------------------------------
    def mark(self, cx: float, cy: float, rx: float, ry: float, role: str, *,
             rot: float = 0.0, lift: float = 0.0) -> None:
        """Recolour existing texels inside an ellipse; keeps their light (belly
        patches, spots, masks)."""
        ca, sa = math.cos(math.radians(rot)), math.sin(math.radians(rot))
        for (x, y), c in self.cells.items():
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            u = (dx * ca + dy * sa) / rx
            v = (-dx * sa + dy * ca) / ry
            if u * u + v * v <= 1.0 and c.fixed is None:
                c.role = role
                c.light += lift

    def shade(self, cx: float, cy: float, rx: float, ry: float, amount: float) -> None:
        """Darken (negative) or lighten existing texels inside an ellipse."""
        for (x, y), c in self.cells.items():
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if dx * dx + dy * dy <= 1.0:
                c.light += amount

    def px(self, x: int, y: int, role: str, tone: int = 1) -> None:
        """One texel with a fixed tone of a role (no lighting)."""
        if 0 <= x < self.w and 0 <= y < self.h:
            name = ramp_name(self.ramp(role), tone)
            old = self.cells.get((x, y))
            depth = old.depth if old else self.depth
            self.cells[(x, y)] = Cell(role, 0.0, depth, False, name)

    def color(self, x: int, y: int, name: str, role: str | None = None) -> None:
        """One texel with a raw palette name (eye ink, shine)."""
        if 0 <= x < self.w and 0 <= y < self.h:
            old = self.cells.get((x, y))
            r = role or (old.role if old else "ink")
            depth = old.depth if old else self.depth
            self.cells[(x, y)] = Cell(r, 0.0, depth, False, name)

    def line(self, pts: list[tuple[int, int]], role: str, tone: int = 3) -> None:
        for x, y in pts:
            self.px(x, y, role, tone)

    def hline(self, x0: int, x1: int, y: int, role: str, tone: int = 3) -> None:
        for x in range(min(x0, x1), max(x0, x1) + 1):
            self.px(x, y, role, tone)

    def erase(self, cx: float, cy: float, rx: float, ry: float) -> None:
        for key in [k for k in self.cells
                    if ((k[0] + 0.5 - cx) / rx) ** 2 + ((k[1] + 0.5 - cy) / ry) ** 2 <= 1.0]:
            del self.cells[key]

    # --- features ---------------------------------------------------------------------
    def eye(self, x: int, y: int, size: int = 2, *, closed: bool = False,
            happy: bool = False, role: str = "fur") -> None:
        """A big cute eye: top-left at (x, y). size 1 (tiny), 2 (2x3) or 3 (3x3)."""
        if closed:                                    # sleepy curve
            for i, dy in enumerate((0, 1, 1, 0)[: max(3, size + 1)] if size >= 3 else (0, 1, 0)):
                self.px(x + i, y + 1 + dy, role, 4)
            return
        if happy:                                     # smiling eye ^
            for i, dy in enumerate((1, 0, 0, 1)[: max(3, size + 1)] if size >= 3 else (1, 0, 1)):
                self.px(x + i, y + dy, role, 4)
            return
        if size == 1:
            self.color(x, y, "hd_cr_eye")
            return
        hgt = 3 if size >= 2 else 2
        for yy in range(hgt):
            for xx in range(size):
                self.color(x + xx, y + yy, "hd_cr_eye")
        self.color(x, y, "hd_cr_shine")
        if size >= 3:
            self.color(x + 1, y, "hd_cr_shine")
            self.color(x, y + 1, "hd_cr_shine")

    def heart(self, x: int, y: int) -> None:
        """Small floating heart (interact row)."""
        shape = [(0, 0), (2, 0), (0, 1), (1, 1), (2, 1), (1, 2)]
        for dx, dy in shape:
            self.color(x + dx, y + dy, "hd_cr_heart_1", "red")
        self.color(x, y, "hd_cr_heart_0", "red")

    def sparkle(self, x: int, y: int, role: str = "glow", big: bool = False) -> None:
        self.px(x, y, role, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            self.px(x + dx, y + dy, role, 1)
        if big:
            for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)):
                self.px(x + dx, y + dy, role, 2)

    # --- output -------------------------------------------------------------------------
    def render(self, outline: bool = True) -> Canvas:
        c = Canvas(self.w, self.h)
        names: dict[tuple[int, int], str] = {}
        for (x, y), cell in self.cells.items():
            if cell.fixed:
                names[(x, y)] = cell.fixed
                continue
            t = cell.light
            tone = 0 if t > TONE_CUTS[0] else 1 if t > TONE_CUTS[1] else 2 if t > TONE_CUTS[2] else 3
            # crease: a form in front casts a thin line onto this one
            for (dx, dy), add in (((-1, 0), 2), ((0, -1), 2), ((1, 0), 1), ((0, 1), 1)):
                n = self.cells.get((x + dx, y + dy))
                if n and n.crease and n.depth > cell.depth and n.fixed is None:
                    tone = min(3, tone + add)
                    break
            names[(x, y)] = ramp_name(self.ramp(cell.role), tone)
        for (x, y), name in names.items():
            c.set(x, y, name)
        if outline:
            for y in range(self.h):
                for x in range(self.w):
                    if (x, y) in self.cells:
                        continue
                    src = None
                    dark = False
                    for dx, dy, d in ((-1, 0, True), (0, -1, True), (1, 0, False), (0, 1, False)):
                        n = self.cells.get((x + dx, y + dy))
                        if n:
                            if src is None or d:
                                src, dark = n, d or dark
                    if src is not None:
                        c.set(x, y, ramp_name(self.ramp(src.role), 4 if dark else 3))
        for x, y, name in self.overlay:
            c.set(x, y, name)
        return c


def _inside(pts: list[tuple[float, float]], x: float, y: float) -> bool:
    res = False
    j = len(pts) - 1
    for i in range(len(pts)):
        xi, yi = pts[i]
        xj, yj = pts[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            res = not res
        j = i
    return res


def build_sheet(fw: int, fh: int, draw, mats: dict[str, str] | None = None) -> Canvas:
    """4 frames x 4 rows sheet; draw(sprite, row, frame) draws one frame."""
    out = Canvas(fw * FRAMES, fh * len(ROWS))
    for r, row in enumerate(ROWS):
        for f in range(FRAMES):
            s = Sprite(fw, fh, dict(mats or {}))
            draw(s, row, f)
            out.blit(s.render(), f * fw, r * fh)
    return out


def write_species(sid: str, fw: int, fh: int, draw, mats: dict[str, str],
                  rare: dict[str, str]) -> None:
    """Base sheet and its rare colouring (same drawing, other ramps per role)."""
    print(build_sheet(fw, fh, draw, mats).save(f"assets/sprites/creatures/{sid}.png"))
    rmats = dict(mats)
    rmats.update(rare)
    print(build_sheet(fw, fh, draw, rmats).save(f"assets/sprites/creatures/{sid}_rare.png"))
