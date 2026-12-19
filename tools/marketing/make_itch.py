"""Lays out the itch.io page art from the raw 1x renders of render_itch.gd
and the full-size stills of record_trailer.gd (TRAILER_STILLS).

    python3 tools/marketing/make_itch.py <raw folder> marketing/itch

Pixel art is only ever scaled by whole numbers with nearest-neighbour.
"""
import shutil
import sys
from pathlib import Path

from PIL import Image

N = Image.NEAREST


def trim(im, pad=2):
    l, t, r, b = im.getbbox()
    return im.crop((l - pad, t - pad, r + pad, b + pad))


def up(im, k):
    return im.resize((im.width * k, im.height * k), N)


def main(raw: Path, out: Path):
    out.mkdir(parents=True, exist_ok=True)
    (out / "screenshots").mkdir(exist_ok=True)
    backdrop = Image.open(raw / "backdrop.png").convert("RGBA")
    logo = {loc: trim(Image.open(raw / f"logo_{loc}.png").convert("RGBA")) for loc in ("en", "ru")}

    # Logos: transparent, two sizes each.
    for loc, im in logo.items():
        suffix = "" if loc == "en" else "_ru"
        up(im, 4).save(out / f"logo{suffix}.png")
        up(im, 2).save(out / f"logo{suffix}_small.png")

    # Cover 630x500: the island under the logo. The island sits at
    # (70..246, 112..248) in the backdrop; crop 315x250 around it.
    for loc, im in logo.items():
        cover = backdrop.crop((1, 40, 316, 290))
        cover.alpha_composite(im, ((cover.width - im.width) // 2, 5))
        suffix = "" if loc == "en" else "_ru"
        up(cover, 2).convert("RGB").save(out / f"cover{suffix}.png")

    # Banner 960x240 for the page header: sky with the sun glowing behind
    # the logo, the island's top peeking in from the left.
    banner = backdrop.crop((80, 0, 560, 120))
    im = logo["en"]
    banner.alpha_composite(im, ((banner.width - im.width) // 2, (banner.height - im.height) // 2))
    up(banner, 2).convert("RGB").save(out / "banner.png")

    # Page background 1920x1080 (no logo).
    up(backdrop, 3).convert("RGB").save(out / "background.png")

    # Screenshots, in the order they should appear on the page.
    order = ["menu", "bloom", "night", "fishing", "build", "rain", "album"]
    for i, name in enumerate(order, 1):
        src = raw / f"shot_{name}.png"
        if src.exists():
            Image.open(src).convert("RGB").save(out / "screenshots" / f"{i:02d}_{name}.png", optimize=True)

    # The game icon, for the itch.io app / embeds.
    shutil.copy(Path(__file__).resolve().parents[2] / "assets" / "icon.png", out / "icon.png")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
