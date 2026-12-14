class_name CreatureData
extends Resource
## One species. One .tres per species in res://data/creatures/.
## Habitat: every tile of a zone must have each tag in [member requires] at
## least at the given strength (EcologyMap). Zones are connected groups of
## such tiles; small ones (< min_zone_tiles) don't count.

enum Activity { DAY, NIGHT, ANY }
enum Movement { GROUND, AIR }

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


func is_active(night: bool) -> bool:
	match activity:
		Activity.DAY:
			return not night
		Activity.NIGHT:
			return night
	return true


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
	return problems
