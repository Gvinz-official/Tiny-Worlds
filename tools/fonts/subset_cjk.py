"""Cuts the Chinese and Japanese Fusion Pixel 12px fonts down to the characters
the game uses, so they stay small. Run again after changing translations.

    python3 tools/fonts/subset_cjk.py <folder with fusion-pixel-12px-proportional-*.ttf>

Source: https://github.com/TakWolf/fusion-pixel-font (SIL OFL 1.1).
"""
import csv, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = Path(sys.argv[1])
VARIANTS = {"zh": ("zh_hans", "zh_CN"), "ja": ("ja", "ja")}
# Shown in the language list in every language, and punctuation the texts use.
EXTRA = "简体中文日本語（）：、。・「」『』！？～—…·✦"

rows = list(csv.reader(open(ROOT / "localization/translations.csv", encoding="utf-8")))
head = rows[0]
for short, (variant, column) in VARIANTS.items():
    col = head.index(column)
    chars = set(EXTRA)
    for r in rows[1:]:
        chars |= set(r[col])
    chars = {c for c in chars if ord(c) > 0x2000}     # Latin comes from the main font
    text = ROOT / f"tools/fonts/.chars_{short}.txt"
    text.write_text("".join(sorted(chars)), encoding="utf-8")
    out = ROOT / f"assets/fonts/fusion-pixel-12-{short}.ttf"
    subprocess.run(["pyftsubset", str(SRC / f"fusion-pixel-12px-proportional-{variant}.ttf"),
        f"--text-file={text}", f"--output-file={out}", "--no-hinting",
        "--layout-features=*", "--name-IDs=*", "--notdef-outline"], check=True)
    text.unlink()
    print(out.name, len(chars), "chars,", out.stat().st_size // 1024, "KiB")
