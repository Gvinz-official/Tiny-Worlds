class_name TerrainStroke
extends RefCounted
## One drag of a terrain brush: paints as the mouse moves and remembers every
## touched tile, so the whole stroke becomes a single undo step.

var terrain: TerrainLayer
var brush: TerrainBrushData
## Pays for painted tiles; null = free.
var wallet: Wallet

var _spent := 0

var _before: Dictionary = {}   # Vector2i -> type before the stroke
var _after: Dictionary = {}    # Vector2i -> type now


func _init(layer: TerrainLayer, with_brush: TerrainBrushData, pay_from: Wallet = null) -> void:
	terrain = layer
	brush = with_brush
	wallet = pay_from


## Paints the brush centred on [param cell]. Size-1 brushes paint the tile;
## stamps (ponds) paint all their tiles or nothing.
func paint(cell: Vector2i) -> ObjectLayer.Result:
	var type := brush.terrain_type as TerrainLayer.Type
	var cells := brush.cells_at(cell)
	var before: Dictionary = {}
	var changes: Dictionary = {}
	var changing := 0
	for c in cells:
		before[c] = terrain.type_at(c)
		changes[c] = type
		if before[c] != type:
			changing += 1
	var price := changing * brush.cost
	if wallet and price > wallet.amount(&"leaves"):
		return ObjectLayer.Result.NO_MONEY
	var result := terrain.paint(cells[0], type) if cells.size() == 1 else terrain.paint_all(changes)
	if result == ObjectLayer.Result.OK:
		if wallet and price > 0:
			wallet.add(&"leaves", -price)
			_spent += price
		for c in cells:
			if not _before.has(c):
				_before[c] = before[c]
			_after[c] = terrain.type_at(c)
	return result


## The stroke as a command (already applied), or null if nothing changed.
func to_command() -> CommandHistory.TerrainCommand:
	var before: Dictionary = {}
	var after: Dictionary = {}
	for c: Vector2i in _after:
		if _before[c] != _after[c]:
			before[c] = _before[c]
			after[c] = _after[c]
	if after.is_empty():
		return null
	var command := CommandHistory.TerrainCommand.new(before, after)
	command.leaves = -_spent
	return command


## Leaves spent so far in this stroke.
func spent() -> int:
	return _spent


## OK if the brush would change something at [param cells], NOTHING_TO_DO if
## they already have that type, otherwise the first problem found.
static func check(layer: TerrainLayer, with_brush: TerrainBrushData, cells: Array[Vector2i]) -> ObjectLayer.Result:
	var all_same := true
	for c in cells:
		var r := layer.check(c, with_brush.terrain_type as TerrainLayer.Type)
		if r == ObjectLayer.Result.OK:
			all_same = false
		elif r != ObjectLayer.Result.NOTHING_TO_DO:
			return r
	return ObjectLayer.Result.NOTHING_TO_DO if all_same else ObjectLayer.Result.OK
