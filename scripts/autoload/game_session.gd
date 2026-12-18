extends Node
## State of the running game that isn't the island itself: the wallet and the
## bag (later: album, Harmony, quests...). Data only, no nodes. Saved with the
## island through IslandSave. Its signals stay valid across new games and
## loads, so the HUD connects once.

signal wallet_changed(currency: StringName, amount: int, delta: int)
signal inventory_changed()
## Rewards were granted: list of {"reward", "amount"} that went in, and
## {"reward", "amount", "leaves"} that didn't fit and were sold instead.
signal rewards_granted(granted: Array, auto_sold: Array)
## Album / creature box / revealed recipes changed.
signal collection_changed()
## Harmony, level or plot tokens changed.
signal progress_changed()
## The island reached [param level] (rewards already granted).
signal level_reached(level: LevelData)

const START_LEAVES := 200
## A bulb reveals one species' exact conditions in the album.
const BULB_PRICE := {&"diamonds": 1}
## Leaves for a plot bought without a token: base + step per plot bought.
const PLOT_PRICE_BASE := 300
const PLOT_PRICE_STEP := 200

var wallet: Wallet
var inventory: Inventory
## Species seen at least once (id -> true).
var discovered: Dictionary = {}
## Friendship points per species (id -> int).
var friendship: Dictionary = {}
## Rare colourings met at least once (species id -> true).
var rare_found: Dictionary = {}
## Species whose conditions were revealed with a bulb (id -> true).
var revealed: Dictionary = {}
## Animals waiting in the bag: species id -> [normal count, rare count].
var boxed: Dictionary = {}
## Island level reached (never goes down).
var island_level := 1
## Free plot unlocks earned with levels and not used yet.
var plot_tokens := 0
## Plots bought for leaves (raises the next price).
var plots_bought := 0
## Last computed Harmony and its breakdown (not saved: recomputed).
var harmony := 0
var harmony_parts: Dictionary = {}


func _ready() -> void:
	new_game()


## Fresh wallet and bag for a new island.
func new_game() -> void:
	var w := Wallet.new()
	w.add(&"leaves", START_LEAVES)
	discovered = {}
	friendship = {}
	rare_found = {}
	revealed = {}
	boxed = {}
	island_level = 1
	plot_tokens = 0
	plots_bought = 0
	harmony = 0
	harmony_parts = {}
	_set_state(w, Inventory.new(Database.item))


func load_dict(data: Dictionary) -> void:
	var w: Variant = data.get("wallet")
	var inv: Variant = data.get("inventory")
	discovered = {}
	friendship = {}
	island_level = clampi(_int_of(data.get("level"), 1), 1, maxi(1, Database.max_level()))
	plot_tokens = clampi(_int_of(data.get("plot_tokens"), 0), 0, 99)
	plots_bought = clampi(_int_of(data.get("plots_bought"), 0), 0, 99)
	harmony = 0
	harmony_parts = {}
	rare_found = _species_set(data.get("rare_found", []))
	revealed = _species_set(data.get("revealed", []))
	boxed = {}
	var bx: Variant = data.get("boxed", {})
	if bx is Dictionary:
		for id: Variant in bx:
			var v: Variant = bx[id]
			if id is String and v is Array and v.size() == 2 and Database.creature(StringName(id)) != null:
				var n := clampi(int(v[0]) if (v[0] is int or v[0] is float) else 0, 0, 999)
				var r := clampi(int(v[1]) if (v[1] is int or v[1] is float) else 0, 0, 999)
				if n + r > 0:
					boxed[StringName(id)] = [n, r]
	var disc: Variant = data.get("discovered", [])
	if disc is Array:
		for id: Variant in disc:
			if id is String and Database.creature(StringName(id)) != null:
				discovered[StringName(id)] = true
	var fr: Variant = data.get("friendship", {})
	if fr is Dictionary:
		for id: Variant in fr:
			var v: Variant = fr[id]
			if id is String and (v is int or v is float) and Database.creature(StringName(id)) != null:
				friendship[StringName(id)] = maxi(0, int(v))
	_set_state(Wallet.from_dict(w if w is Dictionary else {}),
		Inventory.from_dict(inv if inv is Dictionary else {}, Database.item))


func to_dict() -> Dictionary:
	var disc: Array = []
	for id: StringName in discovered:
		disc.append(String(id))
	disc.sort()
	var fr := {}
	for id: StringName in friendship:
		fr[String(id)] = friendship[id]
	var bx := {}
	for id: StringName in boxed:
		bx[String(id)] = (boxed[id] as Array).duplicate()
	return {"wallet": wallet.to_dict(), "inventory": inventory.to_dict(),
		"discovered": disc, "friendship": fr, "rare_found": _sorted_ids(rare_found),
		"revealed": _sorted_ids(revealed), "boxed": bx, "level": island_level,
		"plot_tokens": plot_tokens, "plots_bought": plots_bought}


func is_discovered(species_id: StringName) -> bool:
	return discovered.has(species_id)


func discover(species_id: StringName) -> void:
	discovered[species_id] = true


# --- progression -------------------------------------------------------------

func level_data() -> LevelData:
	return Database.level(island_level)


func max_objects() -> int:
	var l := level_data()
	return l.max_objects if l else ObjectLayer.DEFAULT_MAX_OBJECTS


## Harmony needed for the next level, or -1 at the top.
func next_level_harmony() -> int:
	var next := Database.level(island_level + 1)
	return next.harmony if next else -1


## Whether a catalog object or brush (anything with unlock_level) is open.
func is_unlocked(def: Resource) -> bool:
	var need: Variant = def.get(&"unlock_level")
	return need == null or int(need) <= island_level


## Tools come with levels (axe, pickaxe).
func has_tool(tool: StringName) -> bool:
	if tool == &"":
		return true
	return level_of_tool(tool) <= island_level


## Level that grants [param tool] (99 if none does).
func level_of_tool(tool: StringName) -> int:
	for l in Database.levels():
		if l.tool == tool:
			return l.level
	return 99


## New Harmony value: reaches every level it is enough for, granting their
## rewards and plot tokens. Returns the levels reached (often empty).
func apply_harmony(value: int, parts: Dictionary = {}) -> Array[LevelData]:
	harmony = maxi(0, value)
	harmony_parts = parts
	var reached: Array[LevelData] = []
	var next := Database.level(island_level + 1)
	while next and harmony >= next.harmony:
		island_level = next.level
		plot_tokens += next.plot_tokens
		grant(next.rewards())
		reached.append(next)
		next = Database.level(island_level + 1)
	for l in reached:
		level_reached.emit(l)
	progress_changed.emit()
	return reached


func plot_price() -> int:
	return PLOT_PRICE_BASE + PLOT_PRICE_STEP * plots_bought


## Pays for one plot: a token if there is one, else leaves. Returns &"token",
## &"leaves" or &"" (can't pay).
func pay_for_plot() -> StringName:
	if plot_tokens > 0:
		plot_tokens -= 1
		progress_changed.emit()
		return &"token"
	if wallet.spend({&"leaves": plot_price()}):
		plots_bought += 1
		progress_changed.emit()
		return &"leaves"
	return &""


static func _int_of(v: Variant, fallback: int) -> int:
	return int(v) if v is int or v is float else fallback


## Whether the album may show this species' exact conditions.
func knows_recipe(species_id: StringName) -> bool:
	return discovered.has(species_id) or revealed.has(species_id)


## Spends a bulb on [param species_id]. False if already known or no diamonds.
func reveal(species_id: StringName) -> bool:
	if knows_recipe(species_id) or not wallet.spend(BULB_PRICE):
		return false
	revealed[species_id] = true
	collection_changed.emit()
	return true


## First meeting with a rare colouring? Marks it found and returns true once.
func find_rare(species_id: StringName) -> bool:
	if rare_found.has(species_id):
		return false
	rare_found[species_id] = true
	collection_changed.emit()
	return true


## An animal whose home disappeared goes into the bag.
func box(species_id: StringName, rare: bool) -> void:
	var entry: Array = boxed.get(species_id, [0, 0])
	entry[1 if rare else 0] = int(entry[1 if rare else 0]) + 1
	boxed[species_id] = entry
	collection_changed.emit()


func boxed_count(species_id: StringName, rare: bool) -> int:
	var entry: Array = boxed.get(species_id, [0, 0])
	return int(entry[1 if rare else 0])


## Takes one animal out of the bag. False if there is none of that kind.
func unbox(species_id: StringName, rare: bool) -> bool:
	if boxed_count(species_id, rare) <= 0:
		return false
	var entry: Array = boxed[species_id]
	entry[1 if rare else 0] = int(entry[1 if rare else 0]) - 1
	if int(entry[0]) + int(entry[1]) == 0:
		boxed.erase(species_id)
	collection_changed.emit()
	return true


## Buys [param count] of an item for leaves into the bag. False if it is not
## for sale, too expensive or doesn't fit.
func buy(item_id: StringName, count: int = 1) -> bool:
	var item := Database.item(item_id)
	if item == null or item.buy_price <= 0 or count <= 0:
		return false
	if inventory.space_for(item_id) < count:
		return false
	if not wallet.spend({&"leaves": item.buy_price * count}):
		return false
	inventory.add(item_id, count)
	return true


func add_friendship(species_id: StringName, points: int) -> int:
	friendship[species_id] = int(friendship.get(species_id, 0)) + points
	return friendship[species_id]


## Puts rewards ([{"reward", "amount"}]) into the wallet or the bag. Items that
## don't fit are sold on the spot, so nothing is ever lost.
func grant(rewards: Array) -> void:
	var granted: Array = []
	var auto_sold: Array = []
	for r: Dictionary in rewards:
		var id: StringName = r["reward"]
		var amount := int(r["amount"])
		if amount <= 0:
			continue
		if Wallet.is_currency(id):
			wallet.add(id, amount)
			granted.append({"reward": id, "amount": amount})
			continue
		var item := Database.item(id)
		if item == null:
			push_warning("GameSession: unknown reward '%s'" % id)
			continue
		var left := inventory.add(id, amount)
		if left < amount:
			granted.append({"reward": id, "amount": amount - left})
		if left > 0:
			var leaves := left * item.sell_price
			wallet.add(&"leaves", leaves)
			auto_sold.append({"reward": id, "amount": left, "leaves": leaves})
	rewards_granted.emit(granted, auto_sold)


## Sells [param amount] from bag slot [param i]. Returns leaves earned (0 = no sale).
func sell_from_slot(i: int, amount: int) -> int:
	var s: Variant = inventory.slot(i)
	if s == null:
		return 0
	var item := Database.item(s["id"])
	if item == null or item.sell_price <= 0:
		return 0
	amount = mini(amount, int(s["count"]))
	if not inventory.remove_from_slot(i, amount):
		return 0
	var leaves := amount * item.sell_price
	wallet.add(&"leaves", leaves)
	return leaves


## Buys the next bag upgrade. False when maxed out or too expensive.
func buy_bag_upgrade() -> bool:
	var price := inventory.next_upgrade_price()
	if price.is_empty() or not wallet.spend(price):
		return false
	return inventory.expand()


static func _species_set(value: Variant) -> Dictionary:
	var result := {}
	if value is Array:
		for id: Variant in value:
			if id is String and Database.creature(StringName(id)) != null:
				result[StringName(id)] = true
	return result


static func _sorted_ids(id_set: Dictionary) -> Array:
	var ids: Array = []
	for id: StringName in id_set:
		ids.append(String(id))
	ids.sort()
	return ids


func _set_state(w: Wallet, inv: Inventory) -> void:
	wallet = w
	inventory = inv
	wallet.changed.connect(func(c: StringName, a: int, d: int) -> void: wallet_changed.emit(c, a, d))
	inventory.changed.connect(func() -> void: inventory_changed.emit())
	for c in Wallet.CURRENCIES:
		wallet_changed.emit(c, wallet.amount(c), 0)
	inventory_changed.emit()
	collection_changed.emit()
	progress_changed.emit()
