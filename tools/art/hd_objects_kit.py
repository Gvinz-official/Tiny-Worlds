"""Shared drawing kit for the HD object generators (32 texels per tile).

Used by gen_objects.py, gen_objects2.py and gen_obstacles.py. Everything is
drawn in *tone space*: each pixel holds a material ramp and a tone index,

    0 highlight . 1 light . 2 mid . 3 shade . 4 deep shade . 5 line

and is turned into palette colours only at the end (``Sprite.canvas()``).
That keeps light and outlines identical across every object:

- light comes from the top-left (``LIGHT``); round forms are shaded from
  their surface normal, so leaves, stones and pots all agree;
- ``Sprite.outline()`` puts a 1-texel selective outline around the sprite in
  a dark shade of the neighbouring material: tone 4 on top/left edges and
  the darker tone 5 on bottom/right edges;
- ``Sprite.cleanup()`` removes lone single texels so no salt noise is left.

All ramps are registered with ``palette.register`` under ``hd_obj_*`` names.
"""

from __future__ import annotations

import math
import random

import palette
from canvas import Canvas

# --- material ramps: highlight, light, mid, shade, deep, line -----------------
RAMPS: dict[str, list[str]] = {
    # foliage
    "leaf": ["#B9DC8A", "#8CC46A", "#68A85C", "#4C8C55", "#376F4C", "#264E3C"],
    "pine": ["#88BE6C", "#62A25E", "#478657", "#356C4F", "#265444", "#1B3C36"],
    "birch_leaf": ["#DCEFAA", "#B6DA88", "#91C36C", "#6EA65E", "#518752", "#386646"],
    "autumn": ["#FBEBA9", "#F3D27A", "#E2B45E", "#C9914A", "#A2703E", "#6E4A35"],
    "blossom": ["#FCE6DA", "#F6C6BA", "#E99B91", "#D27A7C", "#AE5C68", "#7C4152"],
    "thorn": ["#6FA25C", "#518A53", "#3C7150", "#2E5A47", "#22463D", "#183330"],
    "stem": ["#9CCB72", "#74B05E", "#579452", "#417848", "#305E3F", "#224433"],
    # wood
    "bark": ["#BE8A5C", "#A0704C", "#865B42", "#6D4838", "#553830", "#3C2829"],
    "plank": ["#F2C88E", "#E0A96C", "#C98B52", "#A8704A", "#87573F", "#5F3E34"],
    "darkwood": ["#B47E54", "#986648", "#7E523F", "#664237", "#4F3330", "#382529"],
    "cutwood": ["#FCEBC6", "#F2D5A0", "#E7B66F", "#CF9858", "#AE7A48", "#7E5838"],
    "birch_bark": ["#FFF9EC", "#F1E9D7", "#DCD2BF", "#BEB4A3", "#958C80", "#625B58"],
    # stone, earth, metal
    "stone": ["#E6E2D8", "#CBC7BD", "#ADAAA3", "#908E8D", "#727179", "#504F5B"],
    "soil": ["#A57560", "#8C604D", "#7A5140", "#64433A", "#503433", "#3A272B"],
    "iron": ["#8EA5A6", "#6B8486", "#4F6769", "#3D5357", "#2D4047", "#202E35"],
    "gold": ["#FDF0BC", "#F3D27A", "#DDB86E", "#BC955A", "#926F45", "#654B36"],
    # built
    "plaster": ["#FFF9EC", "#F7EBCF", "#EADDBB", "#D8C6A0", "#B9A27F", "#8B7560"],
    "plaster_warm": ["#FDEFCF", "#F5DCAC", "#EBC994", "#D4AD7A", "#B28C64", "#80634C"],
    "roof_red": ["#F4A894", "#E58478", "#D06A64", "#B05559", "#8A434D", "#61323F"],
    "roof_blue": ["#A6DCE6", "#74BAD6", "#4E9AC2", "#3C7DAA", "#2E618C", "#214562"],
    "roof_green": ["#AED784", "#84BF68", "#5FA35A", "#468852", "#356C4A", "#24493B"],
    "roof_violet": ["#DCCDEE", "#C0A9DF", "#A88BC9", "#8B70AE", "#6D5890", "#4C3E67"],
    "roof_brown": ["#C79468", "#A97752", "#8D5F44", "#734C3A", "#5A3A31", "#40292A"],
    "glass": ["#EAF8F2", "#B6E8EC", "#86CEDE", "#62AFCD", "#4790B5", "#30668A"],
    "water": ["#C6F0F0", "#A4E2E9", "#6CBEDA", "#4597C0", "#2F75A2", "#22557A"],
    "lamp": ["#FFF9EC", "#FDF0C0", "#F8DE8E", "#EDC26A", "#D39C52", "#9C6E3E"],
    "cloth": ["#FFF9EC", "#F7EBCF", "#E8D9B8", "#D1BE98", "#AF9A78", "#7F6E58"],
    # flowers and small things
    "red": ["#F7B7A8", "#EC8E84", "#D86A6A", "#B9525B", "#94424F", "#69323F"],
    "yellow": ["#FFF5C8", "#FBE59C", "#F3D27A", "#E0B358", "#BE8E46", "#866236"],
    "violet": ["#E4D8F2", "#C7B2E2", "#A88BC9", "#8B70AE", "#6D5890", "#4C3E67"],
    "petal_white": ["#FFF9EC", "#FBF0DA", "#EEE1C6", "#D9C9AA", "#B6A487", "#857660"],
    "glow_cyan": ["#F0FBF6", "#C8F2F2", "#A4E2E9", "#7CC7DA", "#58A6C6", "#3B7A9B"],
    "glow_violet": ["#F2E9FA", "#DCCBF0", "#C2A8E4", "#A88BC9", "#8569AA", "#5C4A7E"],
    "pumpkin": ["#FFD08A", "#F7A85A", "#E8873F", "#C96A33", "#9A4C2C", "#683226"],
}

TONES = 6
for _name, _hexes in RAMPS.items():
    palette.register({f"hd_obj_{_name}_{i}": h for i, h in enumerate(_hexes)})


def color(ramp: str, tone: int) -> str:
    return f"hd_obj_{ramp}_{max(0, min(TONES - 1, tone))}"


_l = (-0.52, -0.62, 0.59)
_n = math.sqrt(sum(v * v for v in _l))
LIGHT = tuple(v / _n for v in _l)
THRESHOLDS = (0.90, 0.72, 0.42, 0.08)   # brightness -> tone 0..4


def tone_for(d: float, bias: float = 0.0) -> int:
    d += bias
    for i, th in enumerate(THRESHOLDS):
        if d >= th:
            return i
    return 4


def lit(nx: float, ny: float, nz: float) -> float:
    n = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
    return (nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]) / n


def sphere_normal(dx: float, dy: float) -> tuple[float, float, float]:
    r2 = dx * dx + dy * dy
    return dx, dy, math.sqrt(max(0.0, 1.0 - min(1.0, r2)))


NO_OUTLINE = 1   # pixel flags
KEEP = 2         # protected from cleanup (glints, nail heads, eyes)


class Sprite:
    """A frame drawn in tone space."""

    def __init__(self, width: int, height: int) -> None:
        self.w = width
        self.h = height
        self.ramp: list[list[str | None]] = [[None] * width for _ in range(height)]
        self.tone = [[0] * width for _ in range(height)]
        self.flag = [[0] * width for _ in range(height)]

    # --- access -------------------------------------------------------------
    def inside(self, x: int, y: int) -> bool:
        return 0 <= x < self.w and 0 <= y < self.h

    def opaque(self, x: int, y: int) -> bool:
        return self.inside(x, y) and self.ramp[y][x] is not None

    def put(self, x: int, y: int, ramp: str, tone: int, flags: int = 0) -> None:
        x, y = int(x), int(y)
        if self.inside(x, y):
            self.ramp[y][x] = ramp
            self.tone[y][x] = max(0, min(TONES - 1, tone))
            self.flag[y][x] = flags

    def erase(self, x: int, y: int) -> None:
        if self.inside(x, y):
            self.ramp[y][x] = None
            self.flag[y][x] = 0

    def shift(self, x: int, y: int, delta: int, lo: int = 0, hi: int = 5) -> None:
        """Lighten (<0) or darken (>0) an existing pixel within its ramp."""
        if self.opaque(x, y):
            self.tone[y][x] = max(lo, min(hi, self.tone[y][x] + delta))

    def is_ramp(self, x: int, y: int, ramp: str) -> bool:
        return self.opaque(x, y) and self.ramp[y][x] == ramp

    # --- primitives -----------------------------------------------------------
    def rect(self, x: int, y: int, w: int, h: int, ramp: str, tone: int, flags: int = 0) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.put(xx, yy, ramp, tone, flags)

    def hline(self, x0: int, x1: int, y: int, ramp: str, tone: int, flags: int = 0) -> None:
        for x in range(min(x0, x1), max(x0, x1) + 1):
            self.put(x, y, ramp, tone, flags)

    def vline(self, x: int, y0: int, y1: int, ramp: str, tone: int, flags: int = 0) -> None:
        for y in range(min(y0, y1), max(y0, y1) + 1):
            self.put(x, y, ramp, tone, flags)

    def line(self, x0: float, y0: float, x1: float, y1: float, ramp: str, tone: int,
             flags: int = 0) -> None:
        steps = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(steps + 1):
            t = i / steps
            self.put(round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t), ramp, tone, flags)

    def ellipse_px(self, cx: float, cy: float, rx: float, ry: float):
        """Yield (x, y, dx, dy) for pixels inside, dx/dy normalised to -1..1."""
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                dx = (x + 0.5 - cx) / rx
                dy = (y + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1.0 and self.inside(x, y):
                    yield x, y, dx, dy

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, ramp: str, tone: int,
                flags: int = 0) -> None:
        for x, y, _, _ in self.ellipse_px(cx, cy, rx, ry):
            self.put(x, y, ramp, tone, flags)

    def sphere(self, cx: float, cy: float, rx: float, ry: float, ramp: str,
               bias: float = 0.0, lo: int = 0, hi: int = 4, tilt: float = 0.0) -> None:
        """Shaded ellipsoid. ``tilt`` > 0 turns the top towards the sky (flatter look)."""
        for x, y, dx, dy in self.ellipse_px(cx, cy, rx, ry):
            nx, ny, nz = sphere_normal(dx, dy)
            t = tone_for(lit(nx, ny - tilt, nz), bias)
            self.put(x, y, ramp, max(lo, min(hi, t)))

    def poly(self, pts: list[tuple[float, float]], ramp: str, tone: int, flags: int = 0) -> None:
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(math.ceil(max(ys))) + 1):
            yc = y + 0.5
            xs = []
            for i in range(len(pts)):
                (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % len(pts)]
                if (y0 <= yc < y1) or (y1 <= yc < y0):
                    xs.append(x0 + (yc - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for a, b in zip(xs[::2], xs[1::2]):
                for x in range(int(math.floor(a + 0.5)), int(math.floor(b + 0.5))):
                    self.put(x, y, ramp, tone, flags)

    def cyl_v(self, x0: int, y0: int, w: int, h: int, ramp: str, bias: float = 0.0,
              lo: int = 0, hi: int = 4) -> None:
        """Upright cylinder (post, trunk): shaded across its width."""
        for x in range(x0, x0 + w):
            dx = ((x + 0.5 - x0) / w) * 2 - 1
            t = tone_for(lit(dx * 0.95, -0.15, math.sqrt(max(0.0, 1 - dx * dx * 0.9))), bias)
            for y in range(y0, y0 + h):
                self.put(x, y, ramp, max(lo, min(hi, t)))

    def cyl_h(self, x0: int, y0: int, w: int, h: int, ramp: str, bias: float = 0.0,
              lo: int = 0, hi: int = 4) -> None:
        """Lying cylinder (log, rail): shaded across its height."""
        for y in range(y0, y0 + h):
            dy = ((y + 0.5 - y0) / h) * 2 - 1
            t = tone_for(lit(-0.1, dy * 0.95, math.sqrt(max(0.0, 1 - dy * dy * 0.9))), bias)
            for x in range(x0, x0 + w):
                self.put(x, y, ramp, max(lo, min(hi, t)))

    def box(self, x: int, y: int, w: int, h: int, top: int, ramp: str, side: int = 0,
            tones: tuple[int, int, int] = (1, 2, 3)) -> None:
        """A block seen from the front-top: lid band ``top`` high, front, right side."""
        self.rect(x, y, w, top, ramp, tones[0])
        self.rect(x, y + top, w, h - top, ramp, tones[1])
        if side:
            self.rect(x + w - side, y + top, side, h - top, ramp, tones[2])

    # --- materials --------------------------------------------------------------
    def bark_lines(self, x0: int, y0: int, w: int, h: int, seed: int, ramp: str = "bark",
                   spacing: int = 3) -> None:
        """Vertical grooves on a trunk already shaded with cyl_v."""
        rng = random.Random(seed)
        for x in range(x0 + 1, x0 + w - 1, spacing):
            y = y0 + rng.randint(0, 3)
            while y < y0 + h - 2:
                ln = rng.randint(3, 7)
                xx = x + rng.choice((0, 0, 1))
                for k in range(ln):
                    if y + k < y0 + h and self.is_ramp(xx, y + k, ramp):
                        self.shift(xx, y + k, 2, hi=4)
                        if self.is_ramp(xx - 1, y + k, ramp) and xx - 1 >= x0 and k % 3 != 2:
                            self.shift(xx - 1, y + k, -1, lo=self.tone[y + k][xx - 1] if xx > x0 + w // 2 else 0)
                y += ln + rng.randint(2, 5)

    def knot(self, cx: int, cy: int, ramp: str = "bark") -> None:
        for x, y in ((cx, cy - 1), (cx - 1, cy), (cx + 1, cy), (cx, cy + 1)):
            self.put(x, y, ramp, 4)
        self.put(cx, cy, ramp, 5)
        self.put(cx - 1, cy - 1, ramp, 1)

    def planks_h(self, x0: int, y0: int, w: int, h: int, ramp: str = "plank", board: int = 5,
                 seed: int = 0, bias: int = 0, grain: bool = True) -> None:
        """Horizontal boards: lit top edge, seam line, wood grain dashes."""
        rng = random.Random(seed)
        for y in range(y0, y0 + h):
            ly = (y - y0) % board
            t = 1 if ly == 0 else (4 if ly == board - 1 else 2)
            if ly == board - 2 and board > 3:
                t = 3 if board <= 4 else 2
            for x in range(x0, x0 + w):
                self.put(x, y, ramp, min(4, t + bias))
        if grain:
            for by in range(y0, y0 + h - 2, board):
                for _ in range(max(1, w // 9)):
                    gy = by + rng.randint(1, max(1, board - 3))
                    gx = x0 + rng.randint(1, max(1, w - 6))
                    for k in range(rng.randint(3, 6)):
                        if x0 <= gx + k < x0 + w - 1 and gy < y0 + h:
                            self.put(gx + k, gy, ramp, min(4, 3 + bias))

    def planks_v(self, x0: int, y0: int, w: int, h: int, ramp: str = "plank", board: int = 5,
                 seed: int = 0, bias: int = 0, grain: bool = True) -> None:
        """Vertical boards: lit left edge, dark seam on the right."""
        rng = random.Random(seed)
        for x in range(x0, x0 + w):
            lx = (x - x0) % board
            t = 1 if lx == 0 else (4 if lx == board - 1 else 2)
            for y in range(y0, y0 + h):
                self.put(x, y, ramp, min(4, t + bias))
        if grain:
            for bx in range(x0, x0 + w - 2, board):
                for _ in range(max(1, h // 10)):
                    gx = bx + rng.randint(1, max(1, board - 3))
                    gy = y0 + rng.randint(1, max(1, h - 6))
                    for k in range(rng.randint(3, 6)):
                        if y0 <= gy + k < y0 + h - 1 and gx < x0 + w:
                            self.put(gx, gy + k, ramp, min(4, 3 + bias))

    def nail(self, x: int, y: int) -> None:
        self.put(x, y, "iron", 4, KEEP)
        self.put(x, y - 1, "iron", 1, KEEP)

    def canopy(self, clumps: list[tuple[float, float, float]], ramp: str, seed: int,
               micro: float = 2.6, bias: float = 0.0, wg: float = 0.35,
               shadow: bool = True, fringe: bool = True) -> list[list[int]]:
        """Leafy mass from overlapping clumps (back first, front last).

        Each pixel mixes the clump's own roundness, the whole canopy's
        roundness and a small leaf-cluster bump, so clumps get lit tops,
        shaded undersides and a leafy texture without single-pixel noise.
        Returns the owner map (clump index per pixel, -1 outside).
        """
        rng = random.Random(seed)
        owner = [[-1] * self.w for _ in range(self.h)]
        for i, (cx, cy, r) in enumerate(clumps):
            for x, y, _, _ in self.ellipse_px(cx, cy, r, r * 0.9):
                owner[y][x] = i
        if fringe:   # small leaf bumps around the rim make the edge leafy
            for i, (cx, cy, r) in enumerate(clumps):
                n = max(6, int(r * math.tau / 5.5))
                for k in range(n):
                    a = (k + rng.uniform(-0.2, 0.2)) / n * math.tau
                    br = rng.uniform(2.2, 2.9)
                    bx = cx + math.cos(a) * (r - 0.8)
                    by = cy + math.sin(a) * (r * 0.9 - 0.8)
                    for x, y, _, _ in self.ellipse_px(bx, by, br, br):
                        if owner[y][x] < 0:
                            owner[y][x] = i
        xs = [x for y in range(self.h) for x in range(self.w) if owner[y][x] >= 0]
        ys = [y for y in range(self.h) for x in range(self.w) if owner[y][x] >= 0]
        if not xs:
            return owner
        gx0, gx1, gy0, gy1 = min(xs), max(xs) + 1, min(ys), max(ys) + 1
        gcx, gcy = (gx0 + gx1) / 2, (gy0 + gy1) / 2
        grx, gry = (gx1 - gx0) / 2, (gy1 - gy0) / 2
        # leaf-cluster centres on a jittered grid
        step = micro * 1.7
        cells = []
        yy = gy0 - step
        row = 0
        while yy < gy1 + step:
            xx = gx0 - step + (step / 2 if row % 2 else 0)
            while xx < gx1 + step:
                cells.append((xx + rng.uniform(-0.6, 0.6), yy + rng.uniform(-0.6, 0.6)))
                xx += step
            yy += step * 0.85
            row += 1
        for y in range(self.h):
            for x in range(self.w):
                i = owner[y][x]
                if i < 0:
                    continue
                cx, cy, r = clumps[i]
                ln = sphere_normal(max(-1, min(1, (x + 0.5 - cx) / r)),
                                   max(-1, min(1, (y + 0.5 - cy) / (r * 0.9))))
                gn = sphere_normal((x + 0.5 - gcx) / (grx + 1), (y + 0.5 - gcy) / (gry + 1))
                mx, my = min(cells, key=lambda c: (c[0] - x - 0.5) ** 2 + (c[1] - y - 0.5) ** 2)
                mn = sphere_normal(max(-1, min(1, (x + 0.5 - mx) / (micro * 1.25))),
                                   max(-1, min(1, (y + 0.5 - my) / (micro * 1.25))))
                d = (1 - wg - 0.25) * lit(*ln) + wg * lit(*gn) + 0.25 * lit(*mn)
                self.put(x, y, ramp, tone_for(d, bias + 0.03))
        if shadow:   # dark crevice under the lower edge of front clumps
            for y in range(self.h):
                for x in range(self.w):
                    i = owner[y][x]
                    if i < 0:
                        continue
                    for dx, dy, k in ((0, -1, 2), (-1, -1, 2), (0, -2, 1), (1, -2, 1), (0, -3, 1)):
                        j = owner[y + dy][x + dx] if self.inside(x + dx, y + dy) else -1
                        if j > i:
                            self.shift(x, y, k, lo=2, hi=4)
                            break
                    else:
                        for dx, dy in ((0, -1), (-1, 0)):
                            j = owner[y + dy][x + dx] if self.inside(x + dx, y + dy) else -1
                            if 0 <= j < i and self.tone[y][x] <= 3:
                                self.shift(x, y, -1, lo=1)
                                break
        return owner

    def scatter(self, pts: list[tuple[int, int]], ramp: str, shape: str = "dot2",
                base_tone: int = 2) -> None:
        """Small 2-4 texel accents (berries, apples, blossoms) with a lit texel."""
        for x, y in pts:
            if shape == "dot2":
                self.rect(x, y, 2, 2, ramp, base_tone, KEEP)
                self.put(x, y, ramp, max(0, base_tone - 2), KEEP)
                self.put(x + 1, y + 1, ramp, base_tone + 1, KEEP)
            elif shape == "dot3":
                self.ellipse(x + 1.5, y + 1.5, 1.6, 1.6, ramp, base_tone, KEEP)
                self.put(x + 1, y + 1, ramp, max(0, base_tone - 2), KEEP)
                self.put(x + 2, y + 2, ramp, base_tone + 1, KEEP)

    # --- compositing and finishing -----------------------------------------------
    def blit(self, other: "Sprite", ox: int = 0, oy: int = 0, cast: bool = False) -> None:
        """Paste another sprite; with ``cast`` it darkens what it overlaps just
        below/right of its edge (where forms overlap)."""
        if cast:
            for y in range(other.h):
                for x in range(other.w):
                    if other.ramp[y][x] is None:
                        continue
                    for dx, dy in ((1, 0), (0, 1), (1, 1)):
                        tx, ty = x + dx, y + dy
                        if (not other.inside(tx, ty) or other.ramp[ty][tx] is None) and \
                                self.opaque(ox + tx, oy + ty):
                            self.shift(ox + tx, oy + ty, 1, hi=4)
        for y in range(other.h):
            for x in range(other.w):
                if other.ramp[y][x] is not None:
                    self.put(ox + x, oy + y, other.ramp[y][x], other.tone[y][x], other.flag[y][x])

    def cleanup(self, passes: int = 2) -> None:
        """Replace lone texels (all 4 neighbours of one other tone) of a ramp."""
        for _ in range(passes):
            changes = []
            for y in range(self.h):
                for x in range(self.w):
                    r = self.ramp[y][x]
                    if r is None or self.flag[y][x] & KEEP:
                        continue
                    t = self.tone[y][x]
                    ns = [(self.tone[y + dy][x + dx]) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                          if self.inside(x + dx, y + dy) and self.ramp[y + dy][x + dx] == r]
                    if len(ns) >= 3 and all(n != t for n in ns):
                        best = max(set(ns), key=ns.count)
                        if ns.count(best) >= 2:
                            changes.append((x, y, best))
            for x, y, t in changes:
                self.tone[y][x] = t

    def outline(self, skip_bottom: bool = False) -> None:
        """Selective outline: dark shade of the touching material."""
        adds = []
        for y in range(self.h):
            for x in range(self.w):
                if self.ramp[y][x] is not None:
                    continue
                found = None
                # neighbour below/right of us -> we're on its top/left edge
                for dx, dy, tone in ((1, 0, 4), (0, 1, 4), (-1, 0, 5), (0, -1, 5)):
                    nx, ny = x + dx, y + dy
                    if self.opaque(nx, ny) and not self.flag[ny][nx] & NO_OUTLINE:
                        if skip_bottom and dy == -1 and y == self.h - 1:
                            continue
                        if found is None or tone > found[1]:
                            found = (self.ramp[ny][nx], tone)
                if found:
                    adds.append((x, y, found))
        for x, y, (r, t) in adds:
            self.put(x, y, r, t)

    def canvas(self) -> Canvas:
        c = Canvas(self.w, self.h)
        for y in range(self.h):
            for x in range(self.w):
                r = self.ramp[y][x]
                if r is not None:
                    c.set(x, y, color(r, self.tone[y][x]))
        return c


def strip(frames: list[Sprite]) -> Canvas:
    """Frames side by side into one palette canvas."""
    w, h = frames[0].w, frames[0].h
    out = Canvas(w * len(frames), h)
    for i, f in enumerate(frames):
        out.blit(f.canvas(), i * w, 0)
    return out


def save_strip(oid: str, frames: list[Sprite]) -> None:
    print(strip(frames).save(f"assets/sprites/objects/{oid}.png"))
