"""Tiny Worlds master palette.

Every generated sprite must use only these colours (plus full transparency).
Base colours come from the approved art direction; extras are marked and
exist only where the base palette had no suitable shade.
"""

PALETTE: dict[str, str] = {
    # Nature
    "grass": "#7DBD65",
    "forest": "#579B58",
    "deep_green": "#397C55",
    "light_green": "#B4D98A",
    "soft_green": "#D4E9A2",
    # Water
    "water": "#64B9D5",
    "deep_water": "#398FB7",
    "dark_water": "#286B98",
    "light_water": "#A4E2E9",
    # Decor
    "wood": "#C98B52",
    "dark_wood": "#966348",
    "sand": "#E7B66F",
    "cream": "#F2D5A0",
    "flower_pink": "#E99B91",
    # UI
    "ui_dark": "#283B42",
    "ui_secondary": "#40585B",
    "ui_cream": "#EADDBB",
    "ui_light_cream": "#F7EBCF",
    "gold": "#D9B875",
    # Extras (supporting shades)
    "darkest_green": "#25553F",   # extra: deepest foliage shadow / outlines on green
    "soil": "#7A5140",            # extra: island underside soil
    "soil_dark": "#5A3A35",       # extra: deep soil / rock shadow
    "soil_deep": "#43303A",       # extra: island underside depth
    "stone": "#A9A6A0",           # extra: rocks
    "stone_dark": "#77767A",      # extra: rock shadow
    "flower_red": "#D86A6A",      # extra: flower accent
    "flower_yellow": "#F3D27A",   # extra: flower centre / sunlight
    "flower_violet": "#A88BC9",   # extra: flower accent / night tones
    "white": "#FFF9EC",           # extra: warm highlight (never pure white)
    # Recolour keys: character layers are drawn with these and a shader swaps
    # them for the chosen ramp at runtime. They never appear on screen.
    # Encoding: R = 0.2 * index, G = 0, B = 1.
    "key_1": "#3300FF",           # ramp tone 1: highlight
    "key_2": "#6600FF",           # ramp tone 2: base
    "key_3": "#9900FF",           # ramp tone 3: shade
    "key_4": "#CC00FF",           # ramp tone 4: deep shade
}

# Character colour ramps: [highlight, base, shade, deep]. Shown via the
# palette-swap shader; they extend the master palette for characters only.
RAMPS: dict[str, dict[str, list[str]]] = {
    "skin": {
        "porcelain": ["#FBE5D6", "#F2C8B0", "#DBA28E", "#B97C6C"],
        "peach": ["#F7D2B0", "#E8AE8A", "#C98A6E", "#A56A55"],
        "golden": ["#EBC08F", "#D19C6C", "#AD7A52", "#8A5C3D"],
        "tan": ["#D49C6E", "#B37A50", "#8E5C3C", "#6E452D"],
        "brown": ["#A86F4C", "#87553A", "#66402D", "#4C2F22"],
        "deep": ["#7D4E36", "#5F3A29", "#44291F", "#331E17"],
    },
    "hair": {
        "chestnut": ["#C98B52", "#966348", "#7A5140", "#5A3A35"],
        "black": ["#5B4F5A", "#3E3440", "#2B2430", "#1E1922"],
        "blonde": ["#F8E3A0", "#F3D27A", "#D9B875", "#B8935A"],
        "ginger": ["#EE9A5A", "#D0703F", "#A6522F", "#7E3D25"],
        "pink": ["#F2C4BD", "#E99B91", "#C9766E", "#A05A57"],
        "sky": ["#A4E2E9", "#64B9D5", "#398FB7", "#286B98"],
        "lavender": ["#D8C8EC", "#A88BC9", "#7E66A3", "#5B4A7D"],
        "silver": ["#FFF9EC", "#D6D2CA", "#A9A6A0", "#77767A"],
    },
    "outfit": {
        "leaf": ["#B4D98A", "#7DBD65", "#579B58", "#397C55"],
        "sky": ["#A4E2E9", "#64B9D5", "#398FB7", "#286B98"],
        "rose": ["#F2C4BD", "#E99B91", "#D86A6A", "#A84E57"],
        "cream": ["#F7EBCF", "#EADDBB", "#D9B875", "#B08E57"],
        "wood": ["#E0AD78", "#C98B52", "#966348", "#6E4636"],
        "lavender": ["#D8C8EC", "#A88BC9", "#7E66A3", "#5B4A7D"],
        "slate": ["#7C969A", "#40585B", "#2F4449", "#1C2A30"],
        "sunny": ["#F8E3A0", "#F3D27A", "#D9B875", "#B8935A"],
    },
}


def rgba(name: str, alpha: int = 255) -> tuple[int, int, int, int]:
    """Return an RGBA tuple for a palette colour name."""
    hex_value = PALETTE[name].lstrip("#")
    r, g, b = (int(hex_value[i:i + 2], 16) for i in (0, 2, 4))
    return (r, g, b, alpha)


ALLOWED_RGB: set[tuple[int, int, int]] = {rgba(n)[:3] for n in PALETTE}


def register(colors: dict[str, str]) -> None:
    """Add named shades for the HD (32 px) art. A generator calls this at
    import time for the extra tones its detail needs; names must be new or
    keep their value, so two generators never disagree about a colour."""
    for name, value in colors.items():
        if name in PALETTE and PALETTE[name].upper() != value.upper():
            raise ValueError(f"palette colour {name} already means {PALETTE[name]}")
        PALETTE[name] = value
        ALLOWED_RGB.add(rgba(name)[:3])
