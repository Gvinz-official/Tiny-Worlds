class_name Inventory
extends RefCounted
## The bag: a fixed number of slots, each empty or {id, count}. Stacks fill
## up to the item's max_stack. Pure data; emits [signal changed].

signal changed()

const START_SLOTS := 24
const SLOTS_PER_UPGRADE := 6
## Price of each bag upgrade, in order. Past the last one the bag is full size.
const UPGRADE_PRICES: Array[Dictionary] = [
	{&"leaves": 300}, {&"leaves": 900}, {&"stardust": 40}, {&"stardust": 120},
]

## (StringName) -> ItemData
var lookup: Callable
var _slots: Array = []     # null or {"id": StringName, "count": int}


func _init(item_lookup: Callable, size: int = START_SLOTS) -> void:
	lookup = item_lookup
	_slots.resize(size)


func size() -> int:
	return _slots.size()


func used_slots() -> int:
	var n := 0
	for s: Variant in _slots:
		if s != null:
			n += 1
	return n


## {"id", "count"} copy of slot [param i], or null.
func slot(i: int) -> Variant:
	var s: Variant = _slots[i]
	return (s as Dictionary).duplicate() if s != null else null


func count(id: StringName) -> int:
	var n := 0
	for s: Variant in _slots:
		if s != null and s["id"] == id:
			n += int(s["count"])
	return n


## How many of [param id] still fit.
func space_for(id: StringName) -> int:
	var def := _def(id)
	if def == null:
		return 0
	var room := 0
	for s: Variant in _slots:
		if s == null:
			room += def.max_stack
		elif s["id"] == id:
			room += def.max_stack - int(s["count"])
	return room


## Adds up to [param amount]; returns how many did NOT fit.
func add(id: StringName, amount: int) -> int:
	var def := _def(id)
	if def == null or amount <= 0:
		return amount
	var left := amount
	for i in _slots.size():          # top up existing stacks first
		var s: Variant = _slots[i]
		if left > 0 and s != null and s["id"] == id:
			var put := mini(left, def.max_stack - int(s["count"]))
			s["count"] = int(s["count"]) + put
			left -= put
	for i in _slots.size():
		if left > 0 and _slots[i] == null:
			var put := mini(left, def.max_stack)
			_slots[i] = {"id": id, "count": put}
			left -= put
	if left != amount:
		changed.emit()
	return left


## Removes [param amount] of [param id] (from the last stacks first).
## Returns false and changes nothing if there are not enough.
func remove(id: StringName, amount: int) -> bool:
	if amount <= 0 or count(id) < amount:
		return false
	var left := amount
	for i in range(_slots.size() - 1, -1, -1):
		var s: Variant = _slots[i]
		if left > 0 and s != null and s["id"] == id:
			var take := mini(left, int(s["count"]))
			s["count"] = int(s["count"]) - take
			left -= take
			if int(s["count"]) == 0:
				_slots[i] = null
	changed.emit()
	return true


## Merges stacks and orders the bag: rarest first, then by id. Empty
## slots end up at the back. Counts never change, only where things sit.
func sort() -> void:
	var totals: Dictionary = {}
	for s: Variant in _slots:
		if s != null:
			totals[s["id"]] = int(totals.get(s["id"], 0)) + int(s["count"])
	var ids: Array = totals.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		var da := _def(a)
		var db := _def(b)
		var ra := da.rarity if da else 0
		var rb := db.rarity if db else 0
		if ra != rb:
			return ra > rb
		return String(a) < String(b))
	var before := _slots.duplicate(true)
	for i in _slots.size():
		_slots[i] = null
	var at := 0
	for id: StringName in ids:
		var left := int(totals[id])
		var stack := _def(id).max_stack if _def(id) else left
		while left > 0 and at < _slots.size():
			var put := mini(left, stack)
			_slots[at] = {"id": id, "count": put}
			left -= put
			at += 1
	if _slots != before:
		changed.emit()


## Takes [param amount] from slot [param i] only.
func remove_from_slot(i: int, amount: int) -> bool:
	var s: Variant = _slots[i]
	if s == null or amount <= 0 or int(s["count"]) < amount:
		return false
	s["count"] = int(s["count"]) - amount
	if int(s["count"]) == 0:
		_slots[i] = null
	changed.emit()
	return true


## Upgrades done so far.
func upgrade_level() -> int:
	return clampi(floori((size() - START_SLOTS) / float(SLOTS_PER_UPGRADE)), 0, UPGRADE_PRICES.size())


## Price of the next upgrade, or {} when the bag is at full size.
func next_upgrade_price() -> Dictionary:
	var lvl := upgrade_level()
	return UPGRADE_PRICES[lvl] if lvl < UPGRADE_PRICES.size() else {}


## Adds a row of slots (price is paid by the caller).
func expand() -> bool:
	if next_upgrade_price().is_empty():
		return false
	_slots.resize(_slots.size() + SLOTS_PER_UPGRADE)
	changed.emit()
	return true


func to_dict() -> Dictionary:
	var slots: Array = []
	for s: Variant in _slots:
		slots.append(null if s == null else [String(s["id"]), int(s["count"])])
	return {"size": size(), "slots": slots}


## Unknown items and bad entries are dropped; size is clamped to valid values.
static func from_dict(data: Dictionary, item_lookup: Callable) -> Inventory:
	var max_size := START_SLOTS + SLOTS_PER_UPGRADE * UPGRADE_PRICES.size()
	var size_v: Variant = data.get("size", START_SLOTS)
	var n := START_SLOTS
	if size_v is int or size_v is float:
		n = clampi(int(size_v), START_SLOTS, max_size)
		n = START_SLOTS + floori((n - START_SLOTS) / float(SLOTS_PER_UPGRADE)) * SLOTS_PER_UPGRADE
	var inv := Inventory.new(item_lookup, n)
	var slots: Variant = data.get("slots", [])
	if slots is Array:
		for i in mini((slots as Array).size(), n):
			var e: Variant = slots[i]
			if not (e is Array and (e as Array).size() == 2 and e[0] is String and (e[1] is int or e[1] is float)):
				continue
			var def := inv._def(StringName(e[0]))
			if def == null or int(e[1]) <= 0:
				continue
			inv._slots[i] = {"id": def.id, "count": mini(int(e[1]), def.max_stack)}
	return inv


func _def(id: StringName) -> ItemData:
	return lookup.call(id) as ItemData if lookup.is_valid() else null
