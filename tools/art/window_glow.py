"""Night window glow: for every object sprite with window glass, write
`<name>_glow.png`, the same frames with only the glass pixels left, recoloured
to warm lamplight. The game draws it over the house at night, unshaded, so
the windows stay bright while the night darkens everything else.

Run after the object generators (build_all does):
    python3 tools/art/window_glow.py
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[2]
OBJECTS = REPO / "assets" / "sprites" / "objects"
# hd_objects_kit "glass" ramp (tones 0-4; the darkest frame tone stays dark)
GLASS = ["#EAF8F2", "#B6E8EC", "#86CEDE", "#62AFCD", "#4790B5"]
# warm light, brightest where the glass glint was
WARM = ["#FFF3C4", "#FBD98A", "#F5BE5E", "#E89A44", "#C9762F"]
MIN_PIXELS = 6   # ignore stray glints


def _rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


SWAP = {_rgb(g): _rgb(w) for g, w in zip(GLASS, WARM)}


def glow_for(path: Path) -> Image.Image | None:
    src = Image.open(path).convert("RGBA")
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    sp, op = src.load(), out.load()
    n = 0
    for y in range(src.height):
        for x in range(src.width):
            r, g, b, a = sp[x, y]
            if a and (r, g, b) in SWAP:
                op[x, y] = SWAP[(r, g, b)] + (255,)
                n += 1
    return out if n >= MIN_PIXELS else None


def main() -> None:
    for path in sorted(OBJECTS.glob("*.png")):
        if path.stem.endswith(("_n", "_glow")):
            continue
        target = path.with_name(path.stem + "_glow.png")
        img = glow_for(path)
        if img is None:
            if target.exists():
                target.unlink()
            continue
        img.save(target)
        print(target.relative_to(REPO))


if __name__ == "__main__":
    main()
