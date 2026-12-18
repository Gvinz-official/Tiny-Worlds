class_name EcologyMap
extends RefCounted
## Influence map: for every tile, how strong each ecological tag is nearby.
## Objects add (and on removal subtract) tag strength in a circle around
## their footprint; painted water adds "water" on its tile and "moisture"
## around it. Updates are incremental, never a full rebuild.

const SIZE := IslandState.PLOT_SIZE * 8          # 64 tiles, the max island
const WATER_MOISTURE_RADIUS := 2

signal changed()

## (StringName) -> PlaceableData
var lookup: Callable
var _maps: Dictionary = {}           # tag -> PackedFloat32Array(SIZE * SIZE)
var _contrib: Dictionary = {}        # uid -> [def, cell, rotation]
var _water: Dictionary = {}          # Vector2i -> true
var _sand: Dictionary = {}           # Vector2i -> true
var _terrain: TerrainLayer


func _init(def_lookup: Callable) -> void:
	lookup = def_lookup


## Strength of [param tag] at [param cell].
func value(tag: StringName, cell: Vector2i) -> float:
	if not _maps.has(tag) or not _inside(cell):
		return 0.0
	return (_maps[tag] as PackedFloat32Array)[cell.y * SIZE + cell.x]


func tags() -> Array:
	return _maps.keys()


## Connects to the layers and takes in what is already there.
func attach(objects: ObjectLayer, terrain: TerrainLayer) -> void:
	# Plain method connections: lambdas capturing the layers would keep them
	# alive through their own signals (a reference cycle).
	_terrain = terrain
	objects.object_added.connect(add_object)
	objects.object_removed.connect(_on_object_removed)
	objects.object_changed.connect(add_object)
	terrain.cells_changed.connect(_on_cells_changed)
	for obj in objects.objects():
		add_object(obj)
	for cell: Vector2i in terrain.cells():
		set_water(cell, terrain.is_water(cell))
		set_sand(cell, terrain.type_at(cell) == TerrainLayer.Type.SAND)


func _on_object_removed(obj: PlacedObject) -> void:
	remove_object(obj.uid)


func _on_cells_changed(cells: Array[Vector2i]) -> void:
	for c in cells:
		set_water(c, _terrain.is_water(c))
		set_sand(c, _terrain.type_at(c) == TerrainLayer.Type.SAND)
	changed.emit()


func add_object(obj: PlacedObject) -> void:
	if _contrib.has(obj.uid):
		remove_object(obj.uid)
	var def := lookup.call(obj.id) as PlaceableData
	if def == null or def.eco_tags.is_empty():
		return
	_contrib[obj.uid] = [def, obj.cell, obj.rotation]
	_apply(def, obj.cell, obj.rotation, 1.0)
	changed.emit()


func remove_object(uid: int) -> void:
	if not _contrib.has(uid):
		return
	var c: Array = _contrib[uid]
	_contrib.erase(uid)
	_apply(c[0], c[1], c[2], -1.0)
	changed.emit()


func set_water(cell: Vector2i, is_water: bool) -> void:
	if _water.has(cell) == is_water:
		return
	var factor := 1.0 if is_water else -1.0
	if is_water:
		_water[cell] = true
	else:
		_water.erase(cell)
	var single: Array[Vector2i] = [cell]
	_add(&"water", single, factor)
	_add(&"moisture", disc(cell, Vector2i.ONE, WATER_MOISTURE_RADIUS), factor)


## Painted sand: "sand" on its own tile (beaches for crabs and turtles).
func set_sand(cell: Vector2i, is_sand: bool) -> void:
	if _sand.has(cell) == is_sand:
		return
	if is_sand:
		_sand[cell] = true
	else:
		_sand.erase(cell)
	var single: Array[Vector2i] = [cell]
	_add(&"sand", single, 1.0 if is_sand else -1.0)


## Tiles within [param radius] of a footprint (circle around its edge).
static func disc(cell: Vector2i, size: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var r2 := (radius + 0.5) * (radius + 0.5)
	for y in range(cell.y - radius, cell.y + size.y + radius):
		for x in range(cell.x - radius, cell.x + size.x + radius):
			var dx := maxi(0, maxi(cell.x - x, x - (cell.x + size.x - 1)))
			var dy := maxi(0, maxi(cell.y - y, y - (cell.y + size.y - 1)))
			if dx * dx + dy * dy <= r2:
				result.append(Vector2i(x, y))
	return result


func _apply(def: PlaceableData, cell: Vector2i, rotation: int, factor: float) -> void:
	var cells := disc(cell, def.footprint_for(rotation), def.eco_radius)
	for tag: Variant in def.eco_tags:
		_add(StringName(tag), cells, float(def.eco_tags[tag]) * factor)


## Adds [param amount] of [param tag] on every cell. The packed array is taken
## out of the dictionary while it is edited, so it is not copied per write.
func _add(tag: StringName, cells: Array[Vector2i], amount: float) -> void:
	var arr: PackedFloat32Array
	if _maps.has(tag):
		arr = _maps[tag]
		_maps.erase(tag)
	else:
		arr.resize(SIZE * SIZE)
	for cell in cells:
		if _inside(cell):
			var i := cell.y * SIZE + cell.x
			# Clamp at 0 so float error from add/remove never leaves tiny negatives.
			arr[i] = maxf(0.0, arr[i] + amount)
	_maps[tag] = arr


static func _inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE and cell.y < SIZE
