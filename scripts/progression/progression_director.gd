class_name ProgressionDirector
extends Node
## Keeps Harmony and the island level up to date: recomputes Harmony every
## TICK seconds (cheap: one pass over land tiles and objects), lets
## GameSession reach new levels, and applies the level's object limit.

const TICK := 2.0

## A secret combination was made for the first time (id, centre in px).
signal combo_found(id: StringName, at: Vector2)
## Combos standing now: id -> centre (px), for sparkles.
var combo_spots: Dictionary = {}
var objects: ObjectLayer
var terrain: TerrainLayer
var eco: EcologyMap
var creatures: CreatureDirector

var _tick := 0.0


func setup(object_layer: ObjectLayer, terrain_layer: TerrainLayer, map: EcologyMap, director: CreatureDirector) -> void:
	objects = object_layer
	terrain = terrain_layer
	eco = map
	creatures = director
	GameSession.progress_changed.connect(_apply_limit)
	refresh()


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK
		refresh()


## Recomputes Harmony now (public for tests and after big changes).
func refresh() -> Dictionary:
	if objects == null:
		return {}
	var parts := Harmony.compute(objects, terrain, eco, creatures.creatures(), creatures.land(), Database.placeable)
	GameSession.apply_harmony(int(parts["total"]), parts)
	var spots: Dictionary = parts.get("combo_spots", {})
	combo_spots = spots
	for id: StringName in spots:
		if not GameSession.combos_found.has(id):
			GameSession.find_combo(id)
			combo_found.emit(id, spots[id])
	_apply_limit()
	return parts


func _apply_limit() -> void:
	if objects:
		objects.max_objects = GameSession.max_objects()
