class_name ItemData
extends Resource
## Something that lives in the bag: produce, materials, rare finds.
## One .tres per item in res://data/items/.

enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY, SECRET }

const RARITY_KEYS: Array[StringName] = [
	&"RARITY_COMMON", &"RARITY_UNCOMMON", &"RARITY_RARE",
	&"RARITY_EPIC", &"RARITY_LEGENDARY", &"RARITY_SECRET",
]
const RARITY_COLORS: Array[Color] = [
	Palette.STONE, Palette.LIGHT_GREEN, Palette.WATER,
	Palette.FLOWER_VIOLET, Palette.GOLD, Palette.FLOWER_RED,
]

@export var id: StringName
@export var name_key: StringName
@export var desc_key: StringName
@export var icon: Texture2D
@export var rarity: Rarity = Rarity.COMMON
@export_range(1, 99) var max_stack := 99
## Leaves paid when sold (0 = can't be sold).
@export var sell_price := 1


static func rarity_color(r: int) -> Color:
	return RARITY_COLORS[clampi(r, 0, RARITY_COLORS.size() - 1)]


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"":
		problems.append("missing id")
	if icon == null:
		problems.append("missing icon")
	if sell_price < 0:
		problems.append("negative sell price")
	return problems
