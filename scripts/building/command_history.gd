class_name CommandHistory
extends RefCounted
## Undo/redo for building. Each command can apply and revert itself on an
## ObjectLayer; both directions are validated by the layer, so an undo that
## no longer fits (e.g. the player now stands there) fails cleanly.
## Commands carry a leaves delta (price paid, refund received) that is applied
## with them and reversed on undo, so undo/redo never create or lose money.

const MAX_STEPS := 100

## () -> Wallet, or invalid for free building (tests, dev mode).
var wallet: Callable
## () -> Inventory: special objects are placed from the bag and go back
## into it. Invalid = no bag (tests).
var bag: Callable

var _undo: Array[Command] = []
var _redo: Array[Command] = []


class Command:
	extends RefCounted
	## Leaves added to the wallet when applied (negative = price).
	var leaves := 0
	## Bag items added when applied (negative = taken), for special objects.
	var item: StringName
	var items := 0
	func apply(_layer: ObjectLayer) -> ObjectLayer.Result:
		return ObjectLayer.Result.NOTHING_TO_DO
	func revert(_layer: ObjectLayer) -> ObjectLayer.Result:
		return ObjectLayer.Result.NOTHING_TO_DO


class PlaceCommand:
	extends Command
	var obj: PlacedObject
	func _init(placed: PlacedObject) -> void:
		obj = placed.duplicate_object()
	func apply(layer: ObjectLayer) -> ObjectLayer.Result:
		return layer.add(obj)
	func revert(layer: ObjectLayer) -> ObjectLayer.Result:
		return ObjectLayer.Result.OK if layer.remove(obj.uid) else ObjectLayer.Result.NO_SUCH_OBJECT


class RemoveCommand:
	extends Command
	var obj: PlacedObject
	func _init(removed: PlacedObject) -> void:
		obj = removed.duplicate_object()
	func apply(layer: ObjectLayer) -> ObjectLayer.Result:
		return ObjectLayer.Result.OK if layer.remove(obj.uid) else ObjectLayer.Result.NO_SUCH_OBJECT
	func revert(layer: ObjectLayer) -> ObjectLayer.Result:
		return layer.add(obj)


## Move, rotate or change variant.
class ChangeCommand:
	extends Command
	var before: PlacedObject
	var after: PlacedObject
	func _init(from: PlacedObject, to: PlacedObject) -> void:
		before = from.duplicate_object()
		after = to.duplicate_object()
	func apply(layer: ObjectLayer) -> ObjectLayer.Result:
		return layer.update(after.uid, after.cell, after.rotation, after.variant)
	func revert(layer: ObjectLayer) -> ObjectLayer.Result:
		return layer.update(before.uid, before.cell, before.rotation, before.variant)


## A painted stroke: tile -> type before and after.
class TerrainCommand:
	extends Command
	var before: Dictionary
	var after: Dictionary
	func _init(from: Dictionary, to: Dictionary) -> void:
		before = from.duplicate()
		after = to.duplicate()
	func apply(layer: ObjectLayer) -> ObjectLayer.Result:
		return _ok(layer.terrain.paint_all(after))
	func revert(layer: ObjectLayer) -> ObjectLayer.Result:
		return _ok(layer.terrain.paint_all(before))
	static func _ok(result: ObjectLayer.Result) -> ObjectLayer.Result:
		return ObjectLayer.Result.OK if result == ObjectLayer.Result.NOTHING_TO_DO else result


## Applies [param command]; it enters the history only if it succeeded.
func run(command: Command, layer: ObjectLayer) -> ObjectLayer.Result:
	var check := _check(command, 1)
	if check != ObjectLayer.Result.OK:
		return check
	var result := command.apply(layer)
	if result == ObjectLayer.Result.OK:
		_settle(command, 1)
		_undo.append(command)
		if _undo.size() > MAX_STEPS:
			_undo.pop_front()
		_redo.clear()
	return result


## Records a command whose effect is already applied (painting applies
## tile by tile while the mouse moves, then the whole stroke is recorded).
func push_applied(command: Command) -> void:
	_undo.append(command)
	if _undo.size() > MAX_STEPS:
		_undo.pop_front()
	_redo.clear()


func undo(layer: ObjectLayer) -> ObjectLayer.Result:
	if _undo.is_empty():
		return ObjectLayer.Result.NOTHING_TO_DO
	var command: Command = _undo.back()
	var check := _check(command, -1)
	if check != ObjectLayer.Result.OK:
		return check
	var result := command.revert(layer)
	if result == ObjectLayer.Result.OK:
		_settle(command, -1)
		_undo.pop_back()
		_redo.append(command)
	return result


func redo(layer: ObjectLayer) -> ObjectLayer.Result:
	if _redo.is_empty():
		return ObjectLayer.Result.NOTHING_TO_DO
	var command: Command = _redo.back()
	var check := _check(command, 1)
	if check != ObjectLayer.Result.OK:
		return check
	var result := command.apply(layer)
	if result == ObjectLayer.Result.OK:
		_settle(command, 1)
		_redo.pop_back()
		_undo.append(command)
	return result


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func _wallet() -> Wallet:
	return wallet.call() as Wallet if wallet.is_valid() else null


## Can [param command] run in [param direction] (1 apply, -1 revert)?
func _check(command: Command, direction: int) -> ObjectLayer.Result:
	if not _affordable(command.leaves * direction):
		return ObjectLayer.Result.NO_MONEY
	var n := command.items * direction
	var b := _bag()
	if b and command.item != &"" and n != 0:
		if n < 0 and b.count(command.item) < -n:
			return ObjectLayer.Result.NO_ITEM
		if n > 0 and b.space_for(command.item) < n:
			return ObjectLayer.Result.BAG_FULL
	return ObjectLayer.Result.OK


func _settle(command: Command, direction: int) -> void:
	_pay(command.leaves * direction)
	var n := command.items * direction
	var b := _bag()
	if b and command.item != &"" and n != 0:
		if n > 0:
			b.add(command.item, n)
		else:
			b.remove(command.item, -n)


func _bag() -> Inventory:
	return bag.call() as Inventory if bag.is_valid() else null


func _affordable(delta: int) -> bool:
	var w := _wallet()
	return w == null or delta >= 0 or w.amount(&"leaves") >= -delta


func _pay(delta: int) -> void:
	var w := _wallet()
	if w and delta != 0:
		w.add(&"leaves", delta)


func clear() -> void:
	_undo.clear()
	_redo.clear()
