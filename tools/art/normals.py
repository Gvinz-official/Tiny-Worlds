"""Normal maps for world sprites, so Light2D nodes shade them.

For every `name.png` in the world sprite folders this writes `name_n.png`
(OpenGL / Y+ convention, which Godot's 2D lighting uses). The height field
is built from the sprite itself:

- a rounded bevel from each opaque pixel's distance to the transparent edge,
  so silhouettes read as soft, pillowy volumes (trees, bodies, rocks);
- a little of the colour's brightness, so painted highlights and shadows
  (leaf clusters, planks, fur) become small bumps.

Sprite sheets work as they are: frames are separated by transparency, so
each frame gets its own bevel.

Run on its own or as the last step of build_all.py:

    python3 tools/art/normals.py
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
SPRITES = REPO_ROOT / "assets" / "sprites"
# Folders drawn in the world (UI icons are not lit).
WORLD_FOLDERS = ["characters", "creatures", "objects", "traders"]

BEVEL = 5.0          # texels of rounded edge
EDGE_WEIGHT = 1.0    # how strongly the bevel bends normals
DETAIL_WEIGHT = 0.9  # how strongly painted brightness bumps them


def _distance_to_edge(alpha: np.ndarray, limit: int) -> np.ndarray:
    """Chebyshev-ish distance (in texels) of each opaque pixel to a clear one."""
    opaque = alpha > 0
    dist = np.zeros(alpha.shape, dtype=np.float32)
    current = opaque.copy()
    for step in range(1, limit + 1):
        dist[current] = step
        p = np.pad(current, 1, constant_values=False)
        # Erode with a plus-shaped neighbourhood.
        current = (
            p[1:-1, 1:-1] & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
        )
        if not current.any():
            break
    return dist


def normal_map(img: Image.Image) -> Image.Image:
    rgba = np.asarray(img.convert("RGBA"), dtype=np.float32) / 255.0
    alpha = rgba[..., 3]
    limit = int(BEVEL) + 1
    d = _distance_to_edge(alpha, limit)
    # Quarter-circle profile: steep at the rim, flat in the middle.
    t = np.clip(d / BEVEL, 0.0, 1.0)
    bevel = np.sqrt(1.0 - (1.0 - t) ** 2) * BEVEL
    lum = rgba[..., 0] * 0.3 + rgba[..., 1] * 0.55 + rgba[..., 2] * 0.15
    height = bevel * EDGE_WEIGHT + lum * DETAIL_WEIGHT * 2.0
    height[alpha <= 0] = 0.0

    p = np.pad(height, 1, mode="edge")
    gx = (p[1:-1, 2:] - p[1:-1, :-2]) * 0.5
    gy = (p[2:, 1:-1] - p[:-2, 1:-1]) * 0.5
    # Image y points down; tangent-space y points up.
    nx, ny, nz = -gx, gy, np.ones_like(gx)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / length, ny / length, nz / length], axis=-1)
    out = np.zeros(rgba.shape, dtype=np.uint8)
    out[..., :3] = np.clip((n * 0.5 + 0.5) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    out[..., 3] = (alpha * 255.0 + 0.5).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def build(folders: list[str] | None = None) -> int:
    count = 0
    for folder in folders or WORLD_FOLDERS:
        for path in sorted((SPRITES / folder).glob("*.png")):
            if path.stem.endswith(("_n", "_glow")):
                continue
            normal_map(Image.open(path)).save(path.with_name(path.stem + "_n.png"))
            count += 1
    return count


def main() -> None:
    folders = sys.argv[1:] or None
    print(f"normal maps: {build(folders)}")


if __name__ == "__main__":
    main()
