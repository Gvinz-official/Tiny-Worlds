"""HD clouds for the island sky (2 texels per world unit, like the world art).

assets/sprites/fx/cloud_hd_<i>.png. Each cloud is a cluster of shaded puffs:
a bright sunlit top, cream body, cool blue-grey underside and a flat base,
no outline so they stay soft. The 1x clouds (gen_sky.py) stay for the menu.
"""

from __future__ import annotations

import random

import hd_objects_kit as kit
import palette
from hd_objects_kit import Sprite

kit.RAMPS["cloud"] = ["#FFF9EC", "#FBF3E2", "#F2EADB", "#DDE4EA", "#C0D1E1", "#9EB6D0"]
palette.register({f"hd_obj_cloud_{i}": h for i, h in enumerate(kit.RAMPS["cloud"])})


def cloud(w: int, h: int, seed: int) -> Sprite:
    rng = random.Random(seed)
    s = Sprite(w, h)
    base = h - 5
    puffs = []
    x = 9.0
    while x < w - 9:
        t = x / w
        r = h * 0.30 * (0.55 + 0.9 * (1 - abs(t - 0.5) * 2)) + rng.uniform(-1.5, 1.5)
        puffs.append((x, base - r * 0.55, r))
        x += r * rng.uniform(0.75, 1.05)
    # a second, higher row of smaller puffs on top for depth
    for px, py, r in list(puffs)[1:-1]:
        if rng.random() < 0.6:
            puffs.append((px + rng.uniform(-3, 3), py - r * 0.55, r * 0.62))
    puffs.sort(key=lambda p: p[1])          # back (high) puffs first
    for px, py, r in puffs:
        s.sphere(px, py, r, r * 0.82, "cloud", bias=0.12, lo=0, hi=4, tilt=0.3)
    # flat, cool base
    for yy in range(base + 1, h):
        for xx in range(w):
            s.erase(xx, yy)
    for xx in range(w):
        for yy, tone in ((base, 4), (base - 1, 3)):
            if s.opaque(xx, yy):
                s.put(xx, yy, "cloud", max(tone, s.tone[yy][xx]))
    s.cleanup(1)
    return s


def main() -> None:
    for i, (w, h, seed) in enumerate([(96, 36, 100), (64, 28, 101), (128, 44, 102)]):
        print(cloud(w, h, seed).canvas().save(f"assets/sprites/fx/cloud_hd_{i}.png"))


if __name__ == "__main__":
    main()
