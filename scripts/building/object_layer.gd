class_name ObjectLayer
extends RefCounted
## All objects standing on the island, plus tile occupancy. Pure data:
## the view and the placement controller listen to its signals.
## Every change goes through [method check], so the rules live in one place.

signal object_added(obj: PlacedObject)
signal object_removed(obj: PlacedObject)
signal object_changed(obj: PlacedObject)

## Neighbour order used by connection masks: N, E, S, W.
const NEIGHBOURS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

enum Result { OK, NOT_LAND, OCCUPIED, LIMIT, PLAYER_IN_WAY, UNKNOWN_OBJECT, NO_SUCH_OBJECT, NOTHING_TO_DO, ON_WATER, NEEDS_WATER, NO_MONEY, NO_ITEM, BAG_FULL }

const DEFAULT_MAX_OBJECTS := 150

var max_objects := DEFAULT_MAX_OBJECTS
var island: IslandState
## Painted water/paths. Optional: without it everything counts as ground.
var terrain: TerrainLayer
## (StringName) -> PlaceableData
var lookup: Callable
## () -> Array[Vector2i]: tiles where movement-blocking objects may not go
## (where the player stands). Optional.
var blocked_cells: Callable

var _objects: Dictionary = {}      # uid -> PlacedObject
var _occupancy: Dictionary = {}    # Vector2i -> uid
var _next_uid := 1
var _limited := 0                  # objects that count toward max_objects


func _init(state: IslandState, def_lookup: Callable) -> void:
	island = state
	lookup = def_lookup


## Objects that count toward the limit (obstacles don't).
func count() -> int:
	return _limited


func total_count() -> int:
	return _objects.size()


## uid of the obstacle covering [param cell], or 0.
func obstacle_at(cell: Vector2i) -> int:
	var uid := uid_at(cell)
	return uid if uid != 0 and _def(_objects[uid].id) is ObstacleData else 0


func next_uid() -> int:
	var uid := _next_uid
	_next_uid += 1
	return uid


## A copy of the object (mutating it changes nothing), or null.
func get_object(uid: int) -> PlacedObject:
	var o: PlacedObject = _objects.get(uid)
	return o.duplicate_object() if o else null


func objects() -> Array[PlacedObject]:
	var result: Array[PlacedObject] = []
	for o: PlacedObject in _objects.values():
		result.append(o.duplicate_object())
	return result


## uid of the object covering [param cell], or 0.
func uid_at(cell: Vector2i) -> int:
	return _occupancy.get(cell, 0)


## Id of the object covering [param cell], or an empty name.
func id_at(cell: Vector2i) -> StringName:
	var o: PlacedObject = _objects.get(_occupancy.get(cell, 0))
	return o.id if o else &""


## Which neighbours of [param cell] hold an object with [param object_id]:
## N = 1, E = 2, S = 4, W = 8. [param ignore_uid] is left out (an object
## being dragged does not connect to its own old spot).
func connection_mask(object_id: StringName, cell: Vector2i, ignore_uid: int = 0) -> int:
	var mask := 0
	for i in NEIGHBOURS.size():
		var n := cell + NEIGHBOURS[i]
		var uid: int = _occupancy.get(n, 0)
		if uid != 0 and uid != ignore_uid and id_at(n) == object_id:
			mask |= 1 << i
	return mask


func is_blocking(cell: Vector2i) -> bool:
	var uid := uid_at(cell)
	if uid == 0:
		return false
	var def := _def(_objects[uid].id)
	return def != null and def.blocks_movement


static func cells_for(def: PlaceableData, cell: Vector2i, rotation: int) -> Array[Vector2i]:
	var size := def.footprint_for(rotation)
	var cells: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			cells.append(cell + Vector2i(x, y))
	return cells


## Can [param def] stand at [param cell]? [param ignore_uid] lets an object
## being moved overlap its own old position.
func check(def: PlaceableData, cell: Vector2i, rotation: int, ignore_uid: int = 0) -> Result:
	if def == null:
		return Result.UNKNOWN_OBJECT
	var cells := cells_for(def, cell, rotation)
	for c in cells:
		if not island.is_land(c):
			return Result.NOT_LAND
		var other: int = _occupancy.get(c, 0)
		if other != 0 and other != ignore_uid:
			return Result.OCCUPIED
		var wet := terrain != null and terrain.is_water(c)
		if def.surface == &"water" and not wet:
			return Result.NEEDS_WATER
		if def.surface != &"water" and wet:
			return Result.ON_WATER
	if def.blocks_movement and blocked_cells.is_valid():
		var blocked: Array = blocked_cells.call()
		for c in cells:
			if blocked.has(c):
				return Result.PLAYER_IN_WAY
	if ignore_uid == 0 and def.is_catalog_item() and count() >= max_objects:
		return Result.LIMIT
	return Result.OK


## Adds [param obj] (its uid must be unused). Emits object_added on success.
func add(obj: PlacedObject) -> Result:
	if _objects.has(obj.uid):
		return Result.OCCUPIED
	var def := _def(obj.id)
	var result := check(def, obj.cell, obj.rotation)
	if result != Result.OK:
		return result
	var stored := obj.duplicate_object()
	stored.rotation = posmod(stored.rotation, def.rotations)
	stored.variant = posmod(stored.variant, def.frames)
	_objects[stored.uid] = stored
	if def.is_catalog_item():
		_limited += 1
	_occupy(stored, def)
	_next_uid = maxi(_next_uid, stored.uid + 1)
	object_added.emit(stored.duplicate_object())
	return Result.OK


## Removes the object; returns its data, or null if it did not exist.
func remove(uid: int) -> PlacedObject:
	var obj: PlacedObject = _objects.get(uid)
	if obj == null:
		return null
	var def := _def(obj.id)
	_vacate(obj, def)
	_objects.erase(uid)
	if def and def.is_catalog_item():
		_limited -= 1
	object_removed.emit(obj.duplicate_object())
	return obj.duplicate_object()


## Moves / rotates / restyles an existing object.
func update(uid: int, cell: Vector2i, rotation: int, variant: int) -> Result:
	var obj: PlacedObject = _objects.get(uid)
	if obj == null:
		return Result.NO_SUCH_OBJECT
	var def := _def(obj.id)
	rotation = posmod(rotation, def.rotations)
	variant = posmod(variant, def.frames)
	var result := check(def, cell, rotation, uid)
	if result != Result.OK:
		return result
	_vacate(obj, def)
	obj.cell = cell
	obj.rotation = rotation
	obj.variant = variant
	_occupy(obj, def)
	object_changed.emit(obj.duplicate_object())
	return Result.OK


func to_array() -> Array:
	var result: Array = []
	for o: PlacedObject in _objects.values():
		result.append(o.to_dict())
	return result


## Loads objects saved by [method to_array]. Invalid or no-longer-fitting
## entries are skipped; returns how many were skipped.
func load_array(data: Array) -> int:
	var skipped := 0
	for entry: Variant in data:
		var obj: PlacedObject = PlacedObject.from_dict(entry) if entry is Dictionary else null
		if obj == null or add(obj) != Result.OK:
			skipped += 1
	return skipped


func _def(def_id: StringName) -> PlaceableData:
	return lookup.call(def_id) as PlaceableData


func _occupy(obj: PlacedObject, def: PlaceableData) -> void:
	for c in cells_for(def, obj.cell, obj.rotation):
		_occupancy[c] = obj.uid


func _vacate(obj: PlacedObject, def: PlaceableData) -> void:
	for c in cells_for(def, obj.cell, obj.rotation):
		if _occupancy.get(c, 0) == obj.uid:
			_occupancy.erase(c)
