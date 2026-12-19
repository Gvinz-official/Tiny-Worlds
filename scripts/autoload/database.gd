extends Node
## Registry of all game data resources, loaded once at startup.
## Look things up by id; never load data files directly elsewhere.

const PLACEABLES_DIR := "res://data/placeables"
const OBSTACLES_DIR := "res://data/obstacles"
const TERRAIN_DIR := "res://data/terrain"
const ITEMS_DIR := "res://data/items"
const CREATURES_DIR := "res://data/creatures"
const LEVELS_DIR := "res://data/levels"
const QUESTS_DIR := "res://data/quests"
const ACHIEVEMENTS_DIR := "res://data/achievements"
const TRADERS_DIR := "res://data/traders"
const FISH_DIR := "res://data/fish"
## Display order of the "Land" tab.
const _BRUSH_ORDER: Array[StringName] = [&"water", &"pond_2", &"pond_3", &"path_dirt", &"path_stone", &"path_wood", &"sand", &"eraser"]

var _placeables: Dictionary = {}          # StringName -> PlaceableData
var _placeable_order: Array[StringName] = []
var _obstacles: Array[ObstacleData] = []
var _brushes: Array[TerrainBrushData] = []
var _items: Dictionary = {}               # StringName -> ItemData
var _creatures: Dictionary = {}           # StringName -> CreatureData
var _creature_order: Array[CreatureData] = []
var _levels: Array[LevelData] = []        # sorted by level, index = level - 1
var _quests: Array[QuestData] = []
var _achievements: Array[AchievementData] = []   # sorted by order
var _traders: Array[TraderData] = []
var _fish: Array[FishData] = []          # album order: by sell price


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
	_levels.clear()
	_quests.clear()
	_achievements.clear()
	_traders.clear()
	_fish.clear()
	for path in _resource_paths(FISH_DIR):
		var f := load(path) as FishData
		if f == null or not f.validate().is_empty():
			push_error("Database: %s is not a valid FishData" % path)
			continue
		_fish.append(f)
	for path in _resource_paths(TRADERS_DIR):
		var t := load(path) as TraderData
		if t == null or not t.validate().is_empty():
			push_error("Database: %s is not a valid TraderData: %s" % [path, t.validate() if t else ""])
			continue
		_traders.append(t)
	for path in _resource_paths(QUESTS_DIR):
		var q := load(path) as QuestData
		if q == null or not q.validate().is_empty():
			push_error("Database: %s is not a valid QuestData" % path)
			continue
		_quests.append(q)
	for path in _resource_paths(ACHIEVEMENTS_DIR):
		var a := load(path) as AchievementData
		if a == null or not a.validate().is_empty():
			push_error("Database: %s is not a valid AchievementData" % path)
			continue
		_achievements.append(a)
	_achievements.sort_custom(func(a: AchievementData, b: AchievementData) -> bool: return a.order < b.order)
	for path in _resource_paths(LEVELS_DIR):
		var l := load(path) as LevelData
		if l == null or not l.validate().is_empty():
			push_error("Database: %s is not a valid LevelData" % path)
			continue
		_levels.append(l)
	_levels.sort_custom(func(a: LevelData, b: LevelData) -> bool: return a.level < b.level)
	for path in _resource_paths(CREATURES_DIR):
		var c := load(path) as CreatureData
		if c == null or not c.validate().is_empty() or _creatures.has(c.id):
			push_error("Database: %s is not a valid, unique CreatureData: %s" % [path, c.validate() if c else ""])
			continue
		_creatures[c.id] = c
		_creature_order.append(c)
	_creature_order.sort_custom(func(a: CreatureData, b: CreatureData) -> bool:
		return a.album_order < b.album_order if a.album_order != b.album_order else String(a.id) < String(b.id))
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


## Every kind of catch, cheapest first (the album's order).
func all_fish() -> Array[FishData]:
	var out := _fish.duplicate()
	out.sort_custom(func(a: FishData, b: FishData) -> bool:
		var pa := item(a.item).sell_price if item(a.item) else 0
		var pb := item(b.item).sell_price if item(b.item) else 0
		return pa < pb if pa != pb else String(a.item) < String(b.item))
	return out


func fish(item_id: StringName) -> FishData:
	for f in _fish:
		if f.item == item_id:
			return f
	return null


## Island levels in order (index 0 = level 1).
func quests() -> Array[QuestData]:
	return _quests.duplicate()


func traders() -> Array[TraderData]:
	return _traders.duplicate()


func trader(id: StringName) -> TraderData:
	for t in _traders:
		if t.id == id:
			return t
	return null


func achievements() -> Array[AchievementData]:
	return _achievements.duplicate()


func achievement(id: StringName) -> AchievementData:
	for a in _achievements:
		if a.id == id:
			return a
	return null


func levels() -> Array[LevelData]:
	return _levels.duplicate()


## Data of island level [param n], or null past the last one.
func level(n: int) -> LevelData:
	return _levels[n - 1] if n >= 1 and n <= _levels.size() else null


func max_level() -> int:
	return _levels.size()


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
