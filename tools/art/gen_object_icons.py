"""18x18 catalog icons for placeables and obstacles, made from their sprites.

For every icon in assets/sprites/icons/<id>.png that has a matching sprite
sheet in assets/sprites/objects/<id>.png, this takes the sheet's icon frame
(frame 0; the straight east-west piece for the fence), crops it to its drawn
area and shrinks it by a whole factor with nearest-neighbour, so the icon
stays inside the palette. Run after the object generators:

    python3 tools/art/gen_object_icons.py
"""

from __future__ import annotations

import math
import re
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
OBJECTS = REPO_ROOT / "assets/sprites/objects"
ICONS = REPO_ROOT / "assets/sprites/icons"
DATA = [REPO_ROOT / "data/placeables", REPO_ROOT / "data/obstacles"]
SIZE = 18
FENCE_E, FENCE_W = 2, 8
ICON_FRAME = {"fence": FENCE_E | FENCE_W}


def frame_count(oid: str) -> int:
    for folder in DATA:
        res = folder / f"{oid}.tres"
        if res.exists():
            m = re.search(r"^frames = (\d+)", res.read_text(), re.M)
            return int(m.group(1)) if m else 1
    return 1


def make_icon(frame: Image.Image, size: int = SIZE) -> Image.Image:
    """Fit a frame into a size x size icon (integer downscale only)."""
    img = frame.crop(frame.getbbox())
    factor = max(1, math.ceil(max(img.width, img.height) / size))
    if factor > 1:
        img = img.resize((max(1, img.width // factor), max(1, img.height // factor)), Image.NEAREST)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(img, ((size - img.width) // 2, (size - img.height) // 2), img)
    return out


def main() -> None:
    count = 0
    for icon in sorted(ICONS.glob("*.png")):
        sheet = OBJECTS / icon.name
        if not sheet.exists():
            continue
        img = Image.open(sheet).convert("RGBA")
        frames = frame_count(icon.stem)
        w = img.width // frames
        i = ICON_FRAME.get(icon.stem, 0)
        make_icon(img.crop((i * w, 0, (i + 1) * w, img.height))).save(icon)
        count += 1
    print(f"object icons: {count}")


if __name__ == "__main__":
    main()
