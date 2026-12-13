extends Node
## Registry of all game data resources, loaded once at startup.
## Look things up by id; never load data files directly elsewhere.

const PLACEABLES_DIR := "res://data/placeables"

var _placeables: Dictionary = {}          # StringName -> PlaceableData
var _placeable_order: Array[StringName] = []


func _ready() -> void:
	reload()


func reload() -> void:
	_placeables.clear()
	_placeable_order.clear()
	for path in _resource_paths(PLACEABLES_DIR):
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
