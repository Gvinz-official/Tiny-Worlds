"""Creature sprite sheets, part 1 (HD, 2 texels per world unit).

Each sheet: 4 columns (frames) x 4 rows (idle, move, sleep, interact),
facing right (the game mirrors for left). Small fliers use 20x20 frames,
ground animals 32x32. The drawings live in the hd_creatures_* modules;
each species also gets a rare colouring (same drawing, other colour ramps).
Outputs assets/sprites/creatures/<id>.png and <id>_rare.png.
"""

from __future__ import annotations

import hd_creatures_fliers as fl
import hd_creatures_ground as gr
from hd_creatures_kit import FRAMES, ROWS, build_sheet, write_species  # noqa: F401

# id: (frame w, frame h, draw, colour roles, rare colour roles)
SPECIES = {
    "butterfly": (20, 20, fl.butterfly, fl.BUTTERFLY_MATS, fl.BUTTERFLY_RARE),
    "bee": (20, 20, fl.bee, fl.BEE_MATS, fl.BEE_RARE),
    "firefly": (20, 20, fl.firefly, fl.FIREFLY_MATS, fl.FIREFLY_RARE),
    "frog": (32, 32, gr.frog, gr.FROG_MATS, gr.FROG_RARE),
    "rabbit": (32, 32, gr.rabbit, gr.RABBIT_MATS, gr.RABBIT_RARE),
    "squirrel": (32, 32, gr.squirrel, gr.SQUIRREL_MATS, gr.SQUIRREL_RARE),
}


def main() -> None:
    for sid, (w, h, fn, mats, rare) in SPECIES.items():
        write_species(sid, w, h, fn, mats, rare)


if __name__ == "__main__":
    main()
