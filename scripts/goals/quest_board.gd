class_name QuestBoard
extends RefCounted
## The notice board: three order slots. Every 10-15 real minutes the board
## refreshes: empty slots get new orders and the free replacement comes back.
## Unfinished orders stay. ~10% of orders are rare and pay much more.
## Real (wall clock) time, so the board also refreshes while the game is
## closed. A clock turned back never pushes the refresh further than one
## interval away.
##
## A quest is a Dictionary: {"id", "kind", "target", "amount", "base",
## "rare", "leaves", "stardust", "diamonds"}; an empty slot is {}.

signal changed()

const SLOTS := 3
const REFRESH_MIN := 600.0
const REFRESH_MAX := 900.0
const RARE_CHANCE := 0.1
const RARE_AMOUNT := 1.5
const RARE_LEAVES := 2.5
const RARE_DIAMOND_CHANCE := 0.05
## Deliver quests pay this many times the items' sell price.
const DELIVER_PAY := 2.5
const BASE_LEAVES := 10
const REPLACE_PRICE := 25

## (stat key) -> int: how far the player is in a counter.
var stat: Callable
## () -> int: the island level.
var level: Callable
var inventory: Inventory
var item_lookup: Callable
var templates: Array[QuestData] = []
var rng := RandomNumberGenerator.new()

var slots: Array[Dictionary] = []
## Unix time of the next refresh.
var next_refresh := 0.0
var free_replace := true


func _init() -> void:
	rng.randomize()
	for i in SLOTS:
		slots.append({})


## Refreshes when due. Returns true if it did. Call often (cheap).
func update(now: float) -> bool:
	if next_refresh - now > REFRESH_MAX:
		next_refresh = now + REFRESH_MAX     # the clock went back
	if now < next_refresh:
		return false
	refresh(now)
	return true


func refresh(now: float) -> void:
	for i in SLOTS:
		if slots[i].is_empty():
			slots[i] = roll()
	free_replace = true
	next_refresh = now + rng.randf_range(REFRESH_MIN, REFRESH_MAX)
	changed.emit()


func seconds_left(now: float) -> float:
	return maxf(0.0, next_refresh - now)


## A new order for the current level ({} when no template fits).
func roll(exclude: StringName = &"") -> Dictionary:
	var lvl := _level()
	var pool: Array[QuestData] = []
	var total := 0
	var taken := {}
	for s in slots:
		if not s.is_empty():
			taken[s["id"]] = true
	for q in templates:
		if q.min_level <= lvl and q.id != exclude and not taken.has(q.id):
			pool.append(q)
			total += q.weight
	if pool.is_empty():
		return {}
	var pick := rng.randi_range(1, total)
	var chosen: QuestData = pool[-1]
	for q in pool:
		pick -= q.weight
		if pick <= 0:
			chosen = q
			break
	return make(chosen, rng.randf() < RARE_CHANCE)


## A concrete order from [param q].
func make(q: QuestData, rare: bool) -> Dictionary:
	var amount := rng.randi_range(q.amount_min, q.amount_max) + q.amount_per_level * ((_level() - 1) / 2)
	if rare:
		amount = ceili(amount * RARE_AMOUNT)
	var leaves := BASE_LEAVES
	if q.kind == &"deliver":
		var item := _item(q.target)
		leaves += ceili(amount * (item.sell_price if item else 3) * DELIVER_PAY)
	else:
		leaves += amount * q.leaves_per_unit
	var stardust := 0
	var diamonds := 0
	if rare:
		leaves = ceili(leaves * RARE_LEAVES)
		stardust = rng.randi_range(3, 8) + _level() / 2
		diamonds = 1 if rng.randf() < RARE_DIAMOND_CHANCE else 0
	return {"id": q.id, "kind": q.kind, "target": q.target, "amount": amount,
		"base": _stat(q.target) if q.kind == &"stat" else 0, "rare": rare,
		"leaves": leaves, "stardust": stardust, "diamonds": diamonds}


func progress(i: int) -> int:
	var s := _slot(i)
	if s.is_empty():
		return 0
	if s["kind"] == &"deliver":
		return mini(inventory.count(s["target"]) if inventory else 0, int(s["amount"]))
	return clampi(_stat(s["target"]) - int(s["base"]), 0, int(s["amount"]))


func is_ready(i: int) -> bool:
	var s := _slot(i)
	return not s.is_empty() and progress(i) >= int(s["amount"])


func any_ready() -> bool:
	for i in SLOTS:
		if is_ready(i):
			return true
	return false


## Hands order [param i] in. Returns its rewards, or [] when not ready.
## Deliver orders take the items out of the bag. The slot stays empty until
## the next refresh.
func complete(i: int) -> Array:
	if not is_ready(i):
		return []
	var s := slots[i]
	if s["kind"] == &"deliver" and not inventory.remove(s["target"], int(s["amount"])):
		return []
	slots[i] = {}
	changed.emit()
	return rewards_of(s)


static func rewards_of(s: Dictionary) -> Array:
	var result: Array = []
	for c: StringName in [&"leaves", &"stardust", &"diamonds"]:
		if int(s.get(c, 0)) > 0:
			result.append({"reward": c, "amount": int(s[c])})
	return result


## Empties slot [param i] until the next refresh.
func skip(i: int) -> void:
	if not _slot(i).is_empty():
		slots[i] = {}
		changed.emit()


## Leaves a replacement costs right now (0 = the free one is still there).
func replace_price() -> int:
	return 0 if free_replace else REPLACE_PRICE


## Swaps order [param i] for another one. [param pay] takes the price
## (Callable(int) -> bool); returns false when it refused.
func replace(i: int, pay: Callable) -> bool:
	var s := _slot(i)
	if s.is_empty():
		return false
	var price := replace_price()
	if price > 0 and not bool(pay.call(price)):
		return false
	free_replace = false
	slots[i] = {}
	var fresh := roll(s["id"])
	slots[i] = fresh if not fresh.is_empty() else s
	changed.emit()
	return true


func to_dict() -> Dictionary:
	var out: Array = []
	for s in slots:
		var d := {}
		for k: String in s:
			var v: Variant = s[k]
			d[k] = String(v) if v is StringName else v
		out.append(d)
	return {"slots": out, "next": next_refresh, "free": free_replace}


func load_dict(data: Dictionary) -> void:
	slots.clear()
	var raw: Variant = data.get("slots", [])
	for i in SLOTS:
		var s: Variant = raw[i] if raw is Array and i < raw.size() else {}
		slots.append(_valid_quest(s))
	var n: Variant = data.get("next", 0.0)
	next_refresh = float(n) if (n is float or n is int) else 0.0
	free_replace = data.get("free", true) == true


## A saved quest if it still makes sense (known template, sane numbers), else {}.
func _valid_quest(s: Variant) -> Dictionary:
	if not s is Dictionary or (s as Dictionary).is_empty():
		return {}
	var d := s as Dictionary
	var q := _template(StringName(str(d.get("id", ""))))
	if q == null:
		return {}
	var out := {"id": q.id, "kind": q.kind, "target": q.target, "rare": d.get("rare", false) == true}
	for k: String in ["amount", "base", "leaves", "stardust", "diamonds"]:
		var v: Variant = d.get(k, 0)
		out[k] = clampi(int(v) if (v is int or v is float) else 0, 0, 1000000)
	if int(out["amount"]) <= 0:
		return {}
	return out


func _template(id: StringName) -> QuestData:
	for q in templates:
		if q.id == id:
			return q
	return null


func _slot(i: int) -> Dictionary:
	return slots[i] if i >= 0 and i < slots.size() else {}


func _level() -> int:
	return int(level.call()) if level.is_valid() else 1


func _stat(key: StringName) -> int:
	return int(stat.call(key)) if stat.is_valid() else 0


func _item(id: StringName) -> ItemData:
	return item_lookup.call(id) as ItemData if item_lookup.is_valid() else null
