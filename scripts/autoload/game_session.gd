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

const START_LEAVES := 200

var wallet: Wallet
var inventory: Inventory
## Species seen at least once (id -> true).
var discovered: Dictionary = {}
## Friendship points per species (id -> int).
var friendship: Dictionary = {}


func _ready() -> void:
	new_game()


## Fresh wallet and bag for a new island.
func new_game() -> void:
	var w := Wallet.new()
	w.add(&"leaves", START_LEAVES)
	discovered = {}
	friendship = {}
	_set_state(w, Inventory.new(Database.item))


func load_dict(data: Dictionary) -> void:
	var w: Variant = data.get("wallet")
	var inv: Variant = data.get("inventory")
	discovered = {}
	friendship = {}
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
	return {"wallet": wallet.to_dict(), "inventory": inventory.to_dict(),
		"discovered": disc, "friendship": fr}


func is_discovered(species_id: StringName) -> bool:
	return discovered.has(species_id)


func discover(species_id: StringName) -> void:
	discovered[species_id] = true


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


func _set_state(w: Wallet, inv: Inventory) -> void:
	wallet = w
	inventory = inv
	wallet.changed.connect(func(c: StringName, a: int, d: int) -> void: wallet_changed.emit(c, a, d))
	inventory.changed.connect(func() -> void: inventory_changed.emit())
	for c in Wallet.CURRENCIES:
		wallet_changed.emit(c, wallet.amount(c), 0)
	inventory_changed.emit()
