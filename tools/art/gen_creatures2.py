"""Creature sheets, part 2 (HD): 14 more species and 3 legendaries.

Same layout as gen_creatures: 4 frames x 4 rows (idle, move, sleep,
interact), facing right. Small fliers 20x20 frames, ground/water animals
(owl and fox too) 32x32, legendaries 64x64. Drawings live in the
hd_creatures_* modules; rare colourings re-render them with other ramps.
"""

from __future__ import annotations

import hd_creatures_fliers as fl
import hd_creatures_ground as gr
import hd_creatures_legend as lg
import hd_creatures_mammals as mm
import hd_creatures_water as wt
from hd_creatures_kit import write_species

SPECIES = {
    "ladybug": (20, 20, fl.ladybug, fl.LADYBUG_MATS, fl.LADYBUG_RARE),
    "sparrow": (20, 20, fl.sparrow, fl.SPARROW_MATS, fl.SPARROW_RARE),
    "dragonfly": (20, 20, fl.dragonfly, fl.DRAGONFLY_MATS, fl.DRAGONFLY_RARE),
    "duck": (32, 32, wt.duck, wt.DUCK_MATS, wt.DUCK_RARE),
    "fish": (32, 32, wt.fish, wt.FISH_MATS, wt.FISH_RARE),
    "snail": (32, 32, gr.snail, gr.SNAIL_MATS, gr.SNAIL_RARE),
    "hedgehog": (32, 32, gr.hedgehog, gr.HEDGEHOG_MATS, gr.HEDGEHOG_RARE),
    "vole": (32, 32, gr.vole, gr.VOLE_MATS, gr.VOLE_RARE),
    "turtle": (32, 32, gr.turtle, gr.TURTLE_MATS, gr.TURTLE_RARE),
    "crab": (32, 32, gr.crab, gr.CRAB_MATS, gr.CRAB_RARE),
    "cat": (32, 32, mm.cat, mm.CAT_MATS, mm.CAT_RARE),
    "chicken": (32, 32, mm.chicken, mm.CHICKEN_MATS, mm.CHICKEN_RARE),
    "fox": (32, 32, mm.fox, mm.FOX_MATS, mm.FOX_RARE),
    "owl": (32, 32, mm.owl, mm.OWL_MATS, mm.OWL_RARE),
    "moon_deer": (64, 64, lg.moon_deer, lg.DEER_MATS, lg.DEER_RARE),
    "sky_whale": (64, 64, lg.sky_whale, lg.WHALE_MATS, lg.WHALE_RARE),
    "star_moth": (64, 64, lg.star_moth, lg.MOTH_MATS, lg.MOTH_RARE),
}


def main() -> None:
    for sid, (w, h, fn, mats, rare) in SPECIES.items():
        write_species(sid, w, h, fn, mats, rare)


if __name__ == "__main__":
    main()
