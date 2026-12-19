class_name PlaceableData
extends Resource
## Definition of something the player can place on the island.
## One .tres per object in res://data/placeables/. No per-object scripts.

## Catalog categories, in display order.
const CATEGORIES: Array[StringName] = [&"nature", &"flowers", &"decor", &"buildings", &"special"]
## Categories that exist on the island but are not sold in the catalog.
const HIDDEN_CATEGORIES: Array[StringName] = [&"obstacle", &"landmark"]
const SURFACES: Array[StringName] = [&"ground", &"water"]

@export var id: StringName
## Translation key of the display name.
@export var name_key: StringName
@export var category: StringName = &"nature"
## Horizontal strip of frames: one per rotation, or one per visual variant.
@export var texture: Texture2D
@export var icon: Texture2D
@export_range(1, 16) var frames := 1
## Size in tiles at rotation 0.
@export var footprint := Vector2i.ONE
## 1 = no rotation (R cycles variants), 2 or 4 = rotatable (frame = rotation).
@export_enum("1:1", "2:2", "4:4") var rotations := 1
## Whether the player can walk through it (flowers: no; trees: yes).
@export var blocks_movement := true
## Price in leaves (economy arrives in milestone 6).
@export var cost := 0
## What it stands on: &"ground" (grass/paths) or &"water" (lilies).
@export var surface: StringName = &"ground"
## Gathering: seconds until it can be gathered again (0 = never).
@export var harvest_seconds := 0.0
## What gathering yields (items or currencies).
@export var harvest: Array[DropEntry] = []
## Extra amount of the first harvest entry when gathered up close (E).
@export var harvest_near_bonus := 1
## Ecology: tag -> strength this object adds around itself (see EcologyMap).
@export var eco_tags: Dictionary = {}
## Radius of the influence in tiles (0 = only its own tiles).
@export_range(0, 6) var eco_radius := 2
## Joins up with neighbouring pieces of the same object (fences): the
## frame is then picked from which of the 4 neighbours match (see
## ObjectLayer.connection_mask), so it needs 16 frames and a 1x1 footprint.
@export var connects := false
## Island level that opens it in the catalog (milestone 9).
@export_range(1, 10) var unlock_level := 1
## ItemData.Rarity. Epic and above ask before being removed.
@export_range(0, 5) var rarity := 0
## Only buildable in a season or holiday: &"spring", &"summer", &"autumn",
## &"winter", &"new_year", &"halloween", &"spring_fest" (empty = always).
## Once placed it stays all year.
@export var season_only: StringName = &""


const SEASON_IDS := [&"spring", &"summer", &"autumn", &"winter"]


func in_season() -> bool:
	if season_only == &"":
		return true
	var i := SEASON_IDS.find(season_only)
	if i >= 0:
		return Season.current() == i
	return Season.holiday() == season_only

var _visible_height := -1

## Share of the price given back when the object is removed.
const REFUND_SHARE := 0.75


func frame_size() -> Vector2i:
	if texture == null:
		return Vector2i.ZERO
	return Vector2i(floori(texture.get_width() / float(frames)), texture.get_height())


## Height in world units of the drawn part of the first frame above the anchor
## (frames have empty space on top). Cached per resource.
func visible_height() -> int:
	if _visible_height < 0:
		_visible_height = frame_size().y
		if texture:
			var used := texture.get_image().get_region(Rect2i(Vector2i.ZERO, frame_size())).get_used_rect()
			if used.size.y > 0:
				_visible_height = frame_size().y - used.position.y
	return ceili(_visible_height / float(ArtScale.DENSITY))


## Leaves returned on removal: 75% of the price, rounded up.
func refund() -> int:
	return ceili(cost * REFUND_SHARE)


## Removing it asks for confirmation (epic and rarer).
func needs_delete_confirm() -> bool:
	return rarity >= ItemData.Rarity.EPIC


func is_harvestable() -> bool:
	return harvest_seconds > 0.0 and not harvest.is_empty()


## Rolls the harvest; [param near] adds the up-close bonus.
func roll_harvest(rng: RandomNumberGenerator, near: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in harvest.size():
		var d := harvest[i]
		if rng.randf() < d.chance:
			var amount := rng.randi_range(d.amount_min, d.amount_max)
			if near and i == 0:
				amount += harvest_near_bonus
			result.append({"reward": d.reward, "amount": amount})
	return result


## Special objects come from traders: placed from the bag (an ItemData with
## the same id), and going back into it when removed.
func is_special() -> bool:
	return category == &"special"


func is_catalog_item() -> bool:
	return CATEGORIES.has(category)


func is_rotatable() -> bool:
	return rotations > 1


## Number of distinct looks R cycles through.
func look_count() -> int:
	if connects:
		return 1
	return rotations if is_rotatable() else frames


## Footprint in tiles for [param rotation] (odd quarter-turns swap axes).
func footprint_for(rotation: int) -> Vector2i:
	if is_rotatable() and rotation % 2 == 1:
		return Vector2i(footprint.y, footprint.x)
	return footprint


## Sheet frame for a given rotation / variant.
func frame_for(rotation: int, variant: int) -> int:
	if is_rotatable():
		return clampi(rotation, 0, frames - 1)
	return clampi(variant, 0, frames - 1)


## Returns a list of problems; empty means the definition is usable.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"":
		problems.append("missing id")
	if texture == null:
		problems.append("missing texture")
	elif texture.get_width() % frames != 0:
		problems.append("texture width not divisible by frames")
	if footprint.x < 1 or footprint.y < 1:
		problems.append("footprint must be at least 1x1")
	if connects and (frames != 16 or footprint != Vector2i.ONE or is_rotatable()):
		problems.append("connecting objects need 16 frames, a 1x1 footprint and no rotation")
	elif is_rotatable() and frames != rotations:
		problems.append("rotatable objects need one frame per rotation")
	if not CATEGORIES.has(category) and not HIDDEN_CATEGORIES.has(category):
		problems.append("unknown category '%s'" % category)
	if not SURFACES.has(surface):
		problems.append("unknown surface '%s'" % surface)
	return problems
