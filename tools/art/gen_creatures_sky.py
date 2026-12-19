"""Sky-region creatures (HD): eight species of the far sky regions.

They reuse the drawings of island species with their own ramps, so each
region has its own look: cloud white, storm violet and gold, aurora teal,
starry night blue. Same sheet layout as gen_creatures2.
"""

from __future__ import annotations

import hd_creatures_fliers as fl
import hd_creatures_ground as gr
import hd_creatures_mammals as mm
from hd_creatures_kit import write_species


def mats(base: dict[str, str], **over: str) -> dict[str, str]:
    out = dict(base)
    out.update(over)
    return out


SPECIES = {
    # Cloud sea
    "cloud_bunny": (32, 32, gr.rabbit, mats(gr.RABBIT_MATS, fur="white_feather", belly="silver"),
                    {"fur": "lavender_fur", "belly": "white_feather"}),
    "cloud_swift": (20, 20, fl.sparrow, mats(fl.SPARROW_MATS, feather="silver", cap="slate", belly="white_feather",
                                              wing="light_water"),
                    {"feather": "rose_gold", "cap": "coral", "wing": "pink"}),
    # Storm peaks
    "storm_firefly": (20, 20, fl.firefly, mats(fl.FIREFLY_MATS, body="violet", head="night_blue", glow="yellow"),
                      {"glow": "glow_blue", "body": "slate"}),
    "spark_dragonfly": (20, 20, fl.dragonfly, mats(fl.DRAGONFLY_MATS, body="yellow", head="gold", eye="glow",
                                                    wing="light_water"),
                        {"body": "violet", "head": "lavender_fur", "eye": "glow_blue"}),
    # Aurora
    "aurora_fox": (32, 32, mm.fox, mats(mm.FOX_MATS, fur="teal", belly="mint", sock="night_blue", tip="mint"),
                   {"fur": "lavender_fur", "sock": "violet", "tip": "white_feather"}),
    "aurora_butterfly": (20, 20, fl.butterfly, mats(fl.BUTTERFLY_MATS, wing="mint", hind="teal", spot="glow_blue"),
                         {"wing": "lavender_fur", "hind": "violet", "spot": "pink"}),
    # Starry night
    "star_snail": (32, 32, gr.snail, mats(gr.SNAIL_MATS, skin="lavender_fur", shell="night_blue",
                                          eyeball="lavender_fur"),
                   {"shell": "rose_gold", "skin": "white_feather", "eyeball": "white_feather"}),
    "night_cat": (32, 32, mm.cat, mats(mm.CAT_MATS, fur="night_blue", stripe="slate", iris="glow"),
                  {"fur": "black_fur", "stripe": "black_fur", "iris": "glow_blue"}),
}


def main() -> None:
    for sid, (w, h, fn, m, rare) in SPECIES.items():
        write_species(sid, w, h, fn, m, rare)


if __name__ == "__main__":
    main()
