extends RefCounted
## Extra shades for the procedural ground (IslandRenderer, TerrainRenderer).
## Each sits between or just beyond master Palette colours, so the ground
## keeps the soft, warm palette mood. Tests accept Palette + GroundPalette.

const GRASS_LIGHT := Color("#98CB73")     # between GRASS and LIGHT_GREEN
const GRASS_DARK := Color("#6AAD5E")      # between GRASS and FOREST
const SOIL_LIGHT := Color("#9C6B49")      # between SOIL and WOOD
const ROCK_LIGHT := Color("#8A6E66")      # lit rock facet
const ROCK_MID := Color("#6B5052")
const ROCK_DEEP := Color("#33252F")       # deepest underside shade
const ROCK_OUTLINE := Color("#291E27")
const DIRT_WORN := Color("#D9A262")       # between SAND and WOOD
const STONE_LIGHT := Color("#C8C3BA")     # cobble highlight
const STONE_SHADE := Color("#8E8A86")     # cobble shade
const STONE_WARM := Color("#B3A99C")      # warm cobble
const WOOD_LIGHT := Color("#E0AD78")      # sunlit board edge
const WOOD_GRAIN := Color("#B47A4C")
const SAND_SHADE := Color("#EBC88A")      # ripple trough
const WATER_MID := Color("#4CA4C9")       # between WATER and DEEP_WATER
