"""Regenerate every sprite. Run from anywhere: python3 tools/art/build_all.py"""

import gen_character
import gen_clouds_hd
import gen_creatures
import gen_creatures2
import gen_emblem
import gen_seasonal
import gen_homes
import gen_icons
import gen_items
import gen_objects
import gen_objects2
import gen_object_icons
import gen_obstacles
import gen_palette_gd
import gen_sky
import gen_spirit
import gen_traders
import gen_treasure
import gen_ui
import normals
import window_glow

GENERATORS = [gen_palette_gd, gen_emblem, gen_sky, gen_clouds_hd, gen_character, gen_objects, gen_objects2, gen_homes, gen_seasonal, gen_obstacles, gen_object_icons, gen_icons, gen_items, gen_creatures, gen_creatures2, gen_traders, gen_treasure, gen_spirit, gen_ui]


def main() -> None:
    for gen in GENERATORS:
        print(f"== {gen.__name__}")
        gen.main()
    print("== window glow")
    window_glow.main()
    print("== normals")
    normals.main()


if __name__ == "__main__":
    main()
