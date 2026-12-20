"""Android launcher icons from the 32x32 game emblem (assets/icon.png is it at x8).

    python3 tools/android/make_icons.py

Writes assets/android/: icon_192.png (classic, x6), icon_foreground_432.png
(adaptive: the emblem at x8 centred, inside the 66% safe zone) and
icon_background_432.png (sky colour).
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SKY = (95, 175, 207, 255)    # #5FAFCF, the menu sky

base = Image.open(ROOT / "assets/icon.png").convert("RGBA").resize((32, 32), Image.NEAREST)
out = ROOT / "assets/android"
out.mkdir(parents=True, exist_ok=True)

classic = Image.new("RGBA", (192, 192), SKY)
classic.alpha_composite(base.resize((192, 192), Image.NEAREST))
classic.save(out / "icon_192.png")

fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
fg.alpha_composite(base.resize((256, 256), Image.NEAREST), (88, 88))
fg.save(out / "icon_foreground_432.png")

Image.new("RGBA", (432, 432), SKY).save(out / "icon_background_432.png")
print("icons written to", out)
