class_name CreatureData
extends Resource
## One species. One .tres per species in res://data/creatures/.
## Habitat: every tile of a zone must have each tag in [member requires] at
## least at the given strength (EcologyMap). Zones are connected groups of
## such tiles; small ones (< min_zone_tiles) don't count.

enum Activity { DAY, NIGHT, ANY }
## SWIM: lives on water tiles (ducks, fish), moves only over water.
enum Movement { GROUND, AIR, SWIM }

## Sheet rows: idle, move, sleep, interact; FRAMES columns each, facing right.
const ROWS := 4
const FRAMES := 4

@export var id: StringName
@export var name_key: StringName
@export var desc_key: StringName
## Shown in the album before discovery (milestone 8).
@export var hint_key: StringName
@export var texture: Texture2D
@export var frame_size := Vector2i(16, 16)
@export var requires: Dictionary = {}
@export var activity: Activity = Activity.DAY
@export var movement: Movement = Movement.GROUND
@export var speed := 18.0
## Smallest zone (tiles) the species lives in.
@export var min_zone_tiles := 4
## Tiles of zone per individual (zone capacity = tiles / this, at least 1).
@export var tiles_per_creature := 8
## Individuals that arrive on their own per zone (lures go up to capacity).
@export var natural_per_zone := 1
## Runs away from a running player.
@export var skittish := false
## Gives off light at night.
@export var glows := false
## Favourite food (item id) for feeding.
@export var favorite_food: StringName
## Leaves for petting (once per individual per cooldown).
@export var pet_reward := 2
## Stardust for discovering the species.
@export var discover_reward := 3
## Lure item that calls one more of this species (item id).
@export var lure: StringName
## Rare colouring: own sheet (same layout), name and chance per arrival.
@export var rare_texture: Texture2D
@export var rare_name_key: StringName
@export_range(0.0, 1.0, 0.001) var rare_chance := 0.03
## Stardust for meeting the rare colouring for the first time.
@export var rare_reward := 10
## Island level the species needs before it can come at all.
@export_range(1, 10) var min_level := 1
## Place in the album (lower first).
@export var album_order := 100
## Legendary: a final goal (gold frame in the album, more Harmony).
@export var legendary := false
## What each individual makes now and then (item id; empty = nothing) and
## how many seconds of play that takes. Collected from its card.
## Placeable id of the home it moves into ("" = none): a housed animal
## makes its product faster, its zone holds more, and the home sometimes
## has a morning gift.
@export var home: StringName
## A far sky region this species lives in (empty: the home sky). It only
## comes while the island floats there (SkyRegions).
@export var region: StringName = &""
@export var product: StringName
@export var product_seconds := 240.0

## A lure multiplies the chance of the rare colouring.
const LURE_RARE_MULTIPLIER := 4.0


func is_active(night: bool) -> bool:
	match activity:
		Activity.DAY:
			return not night
		Activity.NIGHT:
			return night
	return true


## First idle frame as a texture for the UI (album, bag, card).
func icon(rare: bool = false) -> Texture2D:
	var sheet := rare_texture if rare and rare_texture else texture
	if sheet == null:
		return null
	var a := AtlasTexture.new()
	a.atlas = sheet
	a.region = Rect2(Vector2.ZERO, Vector2(frame_size))
	return a


func display_name(rare: bool = false) -> String:
	return TranslationServer.translate(rare_name_key if rare and rare_name_key != &"" else name_key)


func capacity(zone_tiles: int) -> int:
	return maxi(1, floori(zone_tiles / float(tiles_per_creature)))


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"":
		problems.append("missing id")
	if texture == null:
		problems.append("missing texture")
	elif texture.get_width() != frame_size.x * FRAMES or texture.get_height() != frame_size.y * ROWS:
		problems.append("sheet must be %d x %d frames of %s" % [FRAMES, ROWS, frame_size])
	if requires.is_empty():
		problems.append("no habitat requirements")
	if rare_texture and texture and rare_texture.get_size() != texture.get_size():
		problems.append("rare sheet must match the normal sheet")
	return problems
