class_name ObstacleData
extends PlaceableData
## Something that blocks building until the player clears it: stumps,
## boulders, thickets... Lives in res://data/obstacles/. Spawned by
## ObstacleSpawner, never sold in the catalog.

## Seconds the interact key must be held.
@export_range(0.2, 10.0, 0.1) var clear_seconds := 1.5
@export var drops: Array[DropEntry] = []
## Relative weight when the spawner picks an obstacle.
@export var spawn_weight := 1.0
## Tool needed to clear it (&"axe", &"pickaxe"), granted by an island
## level; empty = bare hands.
@export var tool: StringName


## Rolls the drop table: Array of {"reward": StringName, "amount": int}.
func roll_drops(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for d in drops:
		if rng.randf() < d.chance:
			result.append({"reward": d.reward, "amount": rng.randi_range(d.amount_min, d.amount_max)})
	return result


func validate() -> PackedStringArray:
	var problems := super()
	if category != &"obstacle":
		problems.append("obstacles must use the 'obstacle' category")
	if spawn_weight <= 0.0:
		problems.append("spawn_weight must be positive")
	for d in drops:
		if d == null:
			problems.append("empty drop entry")
		else:
			problems.append_array(d.validate())
	return problems
