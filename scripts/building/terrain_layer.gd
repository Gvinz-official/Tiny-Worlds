class_name TerrainLayer
extends RefCounted
## Painted ground: water and paths on top of the island's grass. Pure data;
## TerrainRenderer listens to [signal cells_changed]. Rules (what may be
## painted where) live in [method check] and need the ObjectLayer, because
## water may not go under ground objects and may not leave water objects
## (lilies) stranded.

signal cells_changed(cells: Array[Vector2i])

enum Type { NONE, WATER, PATH_DIRT, PATH_STONE, PATH_WOOD, SAND }

const TYPE_COUNT := 6

var island: IslandState
## Set by the world after both layers exist.
var objects: ObjectLayer
## () -> Array[Vector2i]: tiles the player stands on (no water there).
var player_cells: Callable

var _cells: Dictionary = {}   # Vector2i -> Type (NONE is never stored)


func _init(state: IslandState) -> void:
	island = state


func type_at(cell: Vector2i) -> Type:
	return _cells.get(cell, Type.NONE)


func is_water(cell: Vector2i) -> bool:
	return type_at(cell) == Type.WATER


func count(type: Type) -> int:
	var n := 0
	for t: int in _cells.values():
		if t == type:
			n += 1
	return n


## Can [param cell] become [param type]?
func check(cell: Vector2i, type: Type) -> ObjectLayer.Result:
	if type < 0 or type >= TYPE_COUNT:
		return ObjectLayer.Result.UNKNOWN_OBJECT
	if not island.is_land(cell):
		return ObjectLayer.Result.NOT_LAND
	var current := type_at(cell)
	if current == type:
		return ObjectLayer.Result.NOTHING_TO_DO
	var surface := _surface_on(cell)
	if type == Type.WATER:
		if surface == &"ground":
			return ObjectLayer.Result.OCCUPIED
		if player_cells.is_valid() and (player_cells.call() as Array).has(cell):
			return ObjectLayer.Result.PLAYER_IN_WAY
	elif current == Type.WATER and surface == &"water":
		return ObjectLayer.Result.OCCUPIED
	return ObjectLayer.Result.OK


## Sets one cell. Returns the check result; emits cells_changed on success.
func paint(cell: Vector2i, type: Type) -> ObjectLayer.Result:
	var result := check(cell, type)
	if result == ObjectLayer.Result.OK:
		_store(cell, type)
		var changed: Array[Vector2i] = [cell]
		cells_changed.emit(changed)
	return result


## Sets many cells at once: all of them must pass, or nothing changes.
## [param changes]: Vector2i -> Type.
func paint_all(changes: Dictionary) -> ObjectLayer.Result:
	for cell: Vector2i in changes:
		var result := check(cell, changes[cell])
		if result != ObjectLayer.Result.OK and result != ObjectLayer.Result.NOTHING_TO_DO:
			return result
	var changed: Array[Vector2i] = []
	for cell: Vector2i in changes:
		if type_at(cell) != changes[cell]:
			_store(cell, changes[cell])
			changed.append(cell)
	if changed.is_empty():
		return ObjectLayer.Result.NOTHING_TO_DO
	cells_changed.emit(changed)
	return ObjectLayer.Result.OK


func cells() -> Dictionary:
	return _cells.duplicate()


## Compact form for saves: [[x, y, type], ...].
func to_array() -> Array:
	var result: Array = []
	for cell: Vector2i in _cells:
		result.append([cell.x, cell.y, _cells[cell]])
	return result


## Loads [method to_array] data into an empty layer (no object checks: call
## before objects are loaded). Returns how many entries were skipped.
func load_array(data: Array) -> int:
	var skipped := 0
	var changed: Array[Vector2i] = []
	for entry: Variant in data:
		if not (entry is Array) or (entry as Array).size() != 3:
			skipped += 1
			continue
		var a: Array = entry
		if not (_is_int(a[0]) and _is_int(a[1]) and _is_int(a[2])):
			skipped += 1
			continue
		var cell := Vector2i(int(a[0]), int(a[1]))
		var type := int(a[2])
		if type <= Type.NONE or type >= TYPE_COUNT or not island.is_land(cell):
			skipped += 1
			continue
		_cells[cell] = type
		changed.append(cell)
	if not changed.is_empty():
		cells_changed.emit(changed)
	return skipped


func _store(cell: Vector2i, type: Type) -> void:
	if type == Type.NONE:
		_cells.erase(cell)
	else:
		_cells[cell] = type


## Surface of the object on [param cell]: &"ground", &"water" or &"".
func _surface_on(cell: Vector2i) -> StringName:
	if objects == null:
		return &""
	var uid := objects.uid_at(cell)
	if uid == 0:
		return &""
	var obj := objects.get_object(uid)
	var def := objects.lookup.call(obj.id) as PlaceableData
	return def.surface if def else &"ground"


static func _is_int(v: Variant) -> bool:
	return (v is int) or (v is float and is_equal_approx(v, roundf(v)))
