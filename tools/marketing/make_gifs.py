"""Assembles trailer GIFs from frame folders recorded in the game.

    python3 tools/marketing/make_gifs.py <frames dir> <out dir>

Each sub-folder of <frames dir> (bloom, night, rain, fishing) holds numbered
640×360 PNGs captured at 15 fps by a recording script. One shared palette per
GIF keeps the pixel art crisp and the file small.
"""
import sys
from pathlib import Path
from PIL import Image

SRC, OUT = Path(sys.argv[1]), Path(sys.argv[2])
CLIPS = {"bloom": None, "night": None, "rain": None, "fishing": 118}   # name -> last frame
FRAME_MS = 66

OUT.mkdir(parents=True, exist_ok=True)
for name, last in CLIPS.items():
    files = sorted((SRC / name).glob("*.png"))[: last]
    if not files:
        continue
    frames = [Image.open(f).convert("RGB") for f in files]
    # palette from a strip of sample frames, so colours stay stable through the clip
    samples = frames[:: max(1, len(frames) // 6)]
    strip = Image.new("RGB", (640, 360 * len(samples)))
    for i, f in enumerate(samples):
        strip.paste(f, (0, 360 * i))
    pal = strip.quantize(colors=128, method=Image.Quantize.MEDIANCUT)
    q = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
    path = OUT / f"tiny_worlds_{name}.gif"
    q[0].save(path, save_all=True, append_images=q[1:], duration=FRAME_MS, loop=0, optimize=True, disposal=1)
    print(path.name, len(q), "frames,", path.stat().st_size // 1024, "KiB")
