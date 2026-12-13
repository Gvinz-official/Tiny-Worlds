"""Regenerate every sprite. Run from anywhere: python3 tools/art/build_all.py"""

import gen_emblem

GENERATORS = [gen_emblem]


def main() -> None:
    for gen in GENERATORS:
        print(f"== {gen.__name__}")
        gen.main()


if __name__ == "__main__":
    main()
