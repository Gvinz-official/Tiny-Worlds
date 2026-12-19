"""Tiny pixel canvas used by all sprite generators.

Draws with palette colour *names* only, never raw RGB, so every asset stays
inside the approved palette. No anti-aliasing anywhere.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

from palette import ALLOWED_RGB, rgba

TRANSPARENT = (0, 0, 0, 0)
REPO_ROOT = Path(__file__).resolve().parents[2]


class Canvas:
    def __init__(self, width: int, height: int) -> None:
        self.width = width
        self.height = height
        self.img = Image.new("RGBA", (width, height), TRANSPARENT)
        self.px = self.img.load()

    # --- primitives -------------------------------------------------------
    def inside(self, x: int, y: int) -> bool:
        return 0 <= x < self.width and 0 <= y < self.height

    def set(self, x: int, y: int, color: str) -> None:
        if self.inside(x, y):
            self.px[x, y] = rgba(color)

    def get_alpha(self, x: int, y: int) -> int:
        return self.px[x, y][3] if self.inside(x, y) else 0

    def is_color(self, x: int, y: int, color: str) -> bool:
        return self.inside(x, y) and self.px[x, y] == rgba(color)

    def rect(self, x: int, y: int, w: int, h: int, color: str) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.set(xx, yy, color)

    def vline(self, x: int, y0: int, y1: int, color: str) -> None:
        for y in range(y0, y1 + 1):
            self.set(x, y, color)

    def hline(self, x0: int, x1: int, y: int, color: str) -> None:
        for x in range(min(x0, x1), max(x0, x1) + 1):
            self.set(x, y, color)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, color: str) -> None:
        """Filled ellipse, pixel centres tested against the equation."""
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                dx = (x + 0.5 - cx) / rx
                dy = (y + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1.0:
                    self.set(x, y, color)

    def outline(self, color: str, diagonal: bool = False) -> None:
        """Draw a 1px outline around every opaque region (outside only)."""
        offsets = [(1, 0), (-1, 0), (0, 1), (0, -1)]
        if diagonal:
            offsets += [(1, 1), (-1, -1), (1, -1), (-1, 1)]
        targets = [
            (x, y)
            for y in range(self.height)
            for x in range(self.width)
            if self.get_alpha(x, y) == 0
            and any(self.get_alpha(x + dx, y + dy) > 0 for dx, dy in offsets)
        ]
        for x, y in targets:
            self.set(x, y, color)

    def blit(self, other: "Canvas", ox: int, oy: int) -> None:
        for y in range(other.height):
            for x in range(other.width):
                p = other.px[x, y]
                if p[3] > 0 and self.inside(ox + x, oy + y):
                    self.px[ox + x, oy + y] = p

    # --- output -----------------------------------------------------------
    def validate_palette(self) -> None:
        for y in range(self.height):
            for x in range(self.width):
                r, g, b, a = self.px[x, y]
                if a not in (0, 255):
                    raise ValueError(f"semi-transparent pixel at {x},{y}")
                if a == 255 and (r, g, b) not in ALLOWED_RGB:
                    raise ValueError(f"off-palette colour {(r, g, b)} at {x},{y}")

    def recolored(self, swaps: dict[str, str]) -> "Canvas":
        """Copy with palette colours swapped (name -> name), e.g. rare variants."""
        out = Canvas(self.width, self.height)
        table = {rgba(a): rgba(b) for a, b in swaps.items()}
        for y in range(self.height):
            for x in range(self.width):
                p = self.px[x, y]
                out.px[x, y] = table.get(p, p)
        return out

    def save(self, rel_path: str, scale: int = 1) -> Path:
        """Validate and save under the repo root. Upscales with nearest only."""
        self.validate_palette()
        out = REPO_ROOT / rel_path
        out.parent.mkdir(parents=True, exist_ok=True)
        img = self.img
        if scale != 1:
            img = img.resize((self.width * scale, self.height * scale), Image.NEAREST)
        img.save(out)
        return out
