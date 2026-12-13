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
}


def rgba(name: str, alpha: int = 255) -> tuple[int, int, int, int]:
    """Return an RGBA tuple for a palette colour name."""
    hex_value = PALETTE[name].lstrip("#")
    r, g, b = (int(hex_value[i:i + 2], 16) for i in (0, 2, 4))
    return (r, g, b, alpha)


ALLOWED_RGB: frozenset[tuple[int, int, int]] = frozenset(rgba(n)[:3] for n in PALETTE)
