extends Node
## Registry of all game data resources, loaded once at startup.
## Look things up by id; never load data files directly elsewhere.

const PLACEABLES_DIR := "res://data/placeables"
const OBSTACLES_DIR := "res://data/obstacles"
const TERRAIN_DIR := "res://data/terrain"
const ITEMS_DIR := "res://data/items"
const CREATURES_DIR := "res://data/creatures"
## Display order of the "Land" tab.
const _BRUSH_ORDER: Array[StringName] = [&"water", &"pond_2", &"pond_3", &"path_dirt", &"path_stone", &"path_wood", &"eraser"]

var _placeables: Dictionary = {}          # StringName -> PlaceableData
var _placeable_order: Array[StringName] = []
var _obstacles: Array[ObstacleData] = []
var _brushes: Array[TerrainBrushData] = []
var _items: Dictionary = {}               # StringName -> ItemData
var _creatures: Dictionary = {}           # StringName -> CreatureData
var _creature_order: Array[CreatureData] = []


func _ready() -> void:
	reload()


func reload() -> void:
	_placeables.clear()
	_placeable_order.clear()
	_obstacles.clear()
	_brushes.clear()
	_items.clear()
	_creatures.clear()
	_creature_order.clear()
	for path in _resource_paths(CREATURES_DIR):
		var c := load(path) as CreatureData
		if c == null or not c.validate().is_empty() or _creatures.has(c.id):
			push_error("Database: %s is not a valid, unique CreatureData: %s" % [path, c.validate() if c else ""])
			continue
		_creatures[c.id] = c
		_creature_order.append(c)
	for path in _resource_paths(ITEMS_DIR):
		var item := load(path) as ItemData
		if item == null or not item.validate().is_empty() or _items.has(item.id):
			push_error("Database: %s is not a valid, unique ItemData" % path)
			continue
		_items[item.id] = item
	for path in _resource_paths(PLACEABLES_DIR) + _resource_paths(OBSTACLES_DIR):
		var def := load(path) as PlaceableData
		if def == null:
			push_error("Database: %s is not a PlaceableData" % path)
			continue
		var problems := def.validate()
		if not problems.is_empty():
			push_error("Database: %s invalid: %s" % [path, ", ".join(problems)])
			continue
		if _placeables.has(def.id):
			push_error("Database: duplicate placeable id '%s'" % def.id)
			continue
		_placeables[def.id] = def
		_placeable_order.append(def.id)
		if def is ObstacleData:
			_obstacles.append(def)
	for path in _resource_paths(TERRAIN_DIR):
		var brush := load(path) as TerrainBrushData
		if brush == null or not brush.validate().is_empty():
			push_error("Database: %s is not a valid TerrainBrushData" % path)
			continue
		_brushes.append(brush)
	_brushes.sort_custom(func(a: TerrainBrushData, b: TerrainBrushData) -> bool:
		return _BRUSH_ORDER.find(a.id) < _BRUSH_ORDER.find(b.id))


func placeable(id: StringName) -> PlaceableData:
	return _placeables.get(id) as PlaceableData


func has_placeable(id: StringName) -> bool:
	return _placeables.has(id)


func placeables_in(category: StringName) -> Array[PlaceableData]:
	var result: Array[PlaceableData] = []
	for id in _placeable_order:
		var def: PlaceableData = _placeables[id]
		if def.category == category:
			result.append(def)
	return result


func creature(id: StringName) -> CreatureData:
	return _creatures.get(id) as CreatureData


func all_creatures() -> Array[CreatureData]:
	return _creature_order.duplicate()


func item(id: StringName) -> ItemData:
	return _items.get(id) as ItemData


func all_items() -> Array[ItemData]:
	var result: Array[ItemData] = []
	for i: ItemData in _items.values():
		result.append(i)
	return result


func obstacles() -> Array[ObstacleData]:
	return _obstacles.duplicate()


func terrain_brushes() -> Array[TerrainBrushData]:
	return _brushes.duplicate()


func all_placeables() -> Array[PlaceableData]:
	var result: Array[PlaceableData] = []
	for id in _placeable_order:
		result.append(_placeables[id])
	return result


## Resource files in [param dir], sorted. Handles exported builds, where
## resources are listed as "*.tres.remap".
static func _resource_paths(dir: String) -> Array[String]:
	var paths: Array[String] = []
	for file in DirAccess.get_files_at(dir):
		var name := file.trim_suffix(".remap")
		if name.ends_with(".tres") or name.ends_with(".res"):
			paths.append(dir.path_join(name))
	paths.sort()
	return paths
