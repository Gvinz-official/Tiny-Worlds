extends TestCase

const R := ObjectLayer.Result
const CENTRE := Vector2i(28, 28)

var session: Node


func before_each() -> void:
	session = Engine.get_main_loop().root.get_node("GameSession")
	session.new_game()


func test_wallet_spend_and_convert() -> void:
	var w := Wallet.new()
	w.add(&"leaves", 100)
	assert_false(w.spend({&"leaves": 101}))
	assert_eq(w.amount(&"leaves"), 100, "failed spend changes nothing")
	assert_true(w.spend({&"leaves": 40}))
	w.add(&"diamonds", 2)
	assert_true(w.convert_down(&"diamonds"))
	assert_eq(w.amount(&"stardust"), 25)
	assert_true(w.convert_down(&"stardust", 2))
	assert_eq(w.amount(&"leaves"), 60 + 2 * Wallet.LEAVES_PER_STARDUST)
	assert_false(w.convert_down(&"leaves"), "no conversion up or sideways")
	assert_false(w.convert_down(&"diamonds", 5), "not enough")
	var back := Wallet.from_dict({"leaves": -5, "stardust": "x", "diamonds": 1.0})
	assert_eq(back.amount(&"leaves"), 0)
	assert_eq(back.amount(&"stardust"), 0)
	assert_eq(back.amount(&"diamonds"), 1)


func test_inventory_stacks_overflow_and_remove() -> void:
	var inv := Inventory.new(Database.item, 3)
	assert_eq(inv.add(&"berries", 150), 0)
	assert_eq(inv.used_slots(), 2)
	assert_eq(inv.add(&"dev_hat", 2), 1, "dev cap stacks to 1, one slot left")
	assert_eq(inv.add(&"wood", 5), 5, "bag is full")
	assert_eq(inv.space_for(&"berries"), 48)
	assert_true(inv.remove(&"berries", 120))
	assert_eq(inv.count(&"berries"), 30)
	assert_false(inv.remove(&"berries", 31))
	assert_eq(inv.add(&"no_such_item", 3), 3)


func test_inventory_sort_merges_and_orders_by_rarity() -> void:
	var inv := Inventory.new(Database.item, 6)
	inv.add(&"wood", 3)
	inv.add(&"berries", 2)
	inv.remove_from_slot(0, 3)        # leave a gap in front
	inv.add(&"stone", 2)              # fills the gap
	inv.add(&"amber", 1)
	inv.remove_from_slot(1, 2)        # a gap in the middle (berries gone)
	inv.add(&"berries", 2)
	inv.add(&"wood", 4)
	inv.sort()
	assert_eq(inv.count(&"wood"), 4, "sorting never changes counts")
	assert_eq(inv.count(&"stone"), 2)
	assert_eq(inv.count(&"amber"), 1)
	assert_eq(inv.count(&"berries"), 2)
	assert_eq(StringName(inv.slot(0)["id"]), &"amber", "rarest first")
	assert_eq(inv.used_slots(), 4, "gaps closed")
	assert_eq(inv.slot(5), null, "empty slots at the back")


func test_inventory_save_roundtrip_and_upgrades() -> void:
	var inv := Inventory.new(Database.item)
	inv.add(&"acorn", 7)
	inv.add(&"amber", 1)
	assert_eq(inv.next_upgrade_price(), {&"leaves": 300})
	assert_true(inv.expand())
	var data: Dictionary = JSON.parse_string(JSON.stringify(inv.to_dict()))
	data["slots"].append(["bogus", 3])
	var back := Inventory.from_dict(data, Database.item)
	assert_eq(back.size(), 30)
	assert_eq(back.count(&"acorn"), 7)
	assert_eq(back.count(&"amber"), 1)
	assert_eq(back.upgrade_level(), 1)
	var big := Inventory.from_dict({"size": 9999}, Database.item)
	assert_eq(big.size(), 48, "size clamped")
	assert_true(big.next_upgrade_price().is_empty())


func test_grant_sells_what_does_not_fit() -> void:
	session.inventory = Inventory.new(Database.item, 1)
	session.achievements.check(func(_k: StringName) -> int: return 1000000)  # keep achievement rewards out
	var before: int = session.wallet.amount(&"leaves")
	session.grant([{"reward": &"stardust", "amount": 2}, {"reward": &"wood", "amount": 100}])
	assert_eq(session.wallet.amount(&"stardust"), 2)
	assert_eq(session.inventory.count(&"wood"), 99)
	assert_eq(session.wallet.amount(&"leaves"), before + 1 * Database.item(&"wood").sell_price)


func test_selling() -> void:
	session.inventory.add(&"old_coin", 3)
	var before: int = session.wallet.amount(&"leaves")
	assert_eq(session.sell_from_slot(0, 2), 80)
	assert_eq(session.wallet.amount(&"leaves"), before + 80)
	assert_eq(session.inventory.count(&"old_coin"), 1)
	session.inventory.add(&"dev_hat", 1)
	assert_eq(session.sell_from_slot(1, 1), 0, "secret items can't be sold")


func test_bag_upgrade_costs() -> void:
	session.wallet.add(&"leaves", 100)    # 300 total
	assert_true(session.buy_bag_upgrade())
	assert_eq(session.wallet.amount(&"leaves"), 0)
	assert_eq(session.inventory.size(), 30)
	assert_false(session.buy_bag_upgrade(), "900 needed")


func test_place_remove_undo_moves_money_exactly() -> void:
	var island := IslandState.create_new(5)
	var layer := ObjectLayer.new(island, Database.placeable)
	var history := CommandHistory.new()
	var w := Wallet.new()
	var oak := Database.placeable(&"oak")
	var start := oak.cost + 30
	w.add(&"leaves", start)
	history.wallet = func() -> Wallet: return w
	var place := CommandHistory.PlaceCommand.new(PlacedObject.create(layer.next_uid(), &"oak", CENTRE, 0, 0))
	place.leaves = -oak.cost
	assert_eq(history.run(place, layer), R.OK)
	assert_eq(w.amount(&"leaves"), 30)
	var remove := CommandHistory.RemoveCommand.new(layer.get_object(layer.uid_at(CENTRE)))
	remove.leaves = oak.refund()
	for def in Database.all_placeables():
		assert_eq(def.refund(), ceili(def.cost * 0.75), "75%% of %s, rounded up" % def.id)
	assert_eq(history.run(remove, layer), R.OK)
	assert_eq(w.amount(&"leaves"), 30 + oak.refund())
	assert_eq(history.undo(layer), R.OK)
	assert_eq(w.amount(&"leaves"), 30, "undo remove takes the refund back")
	assert_eq(history.undo(layer), R.OK)
	assert_eq(w.amount(&"leaves"), start, "undo place gives the price back")
	w.spend({&"leaves": start - 5})
	assert_eq(history.redo(layer), R.NO_MONEY, "can't redo a purchase without money")
	var house := CommandHistory.PlaceCommand.new(PlacedObject.create(layer.next_uid(), &"house", CENTRE, 0, 0))
	house.leaves = -Database.placeable(&"house").cost
	assert_eq(history.run(house, layer), R.NO_MONEY)
	assert_eq(layer.count(), 0)


func test_stroke_charges_per_changed_tile() -> void:
	var island := IslandState.create_new(6)
	var terrain := TerrainLayer.new(island)
	var w := Wallet.new()
	w.add(&"leaves", 5)
	var brush := TerrainBrushData.new()
	brush.terrain_type = TerrainLayer.Type.WATER
	brush.cost = 2
	var stroke := TerrainStroke.new(terrain, brush, w)
	assert_eq(stroke.paint(CENTRE), R.OK)
	assert_eq(stroke.paint(CENTRE), R.NOTHING_TO_DO)
	assert_eq(stroke.paint(CENTRE + Vector2i.RIGHT), R.OK)
	assert_eq(stroke.paint(CENTRE + Vector2i.LEFT), R.NO_MONEY)
	assert_eq(w.amount(&"leaves"), 1)
	assert_eq(stroke.to_command().leaves, -4)


func test_harvest_tracker_and_rolls() -> void:
	var t := HarvestTracker.new()
	t.start(7, 10.0, 90.0)
	assert_false(t.is_ready(7, 50.0))
	assert_true(t.is_ready(7, 100.0))
	assert_eq(t.time_left(7, 40.0), 60.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(t.to_dict(40.0)))
	var t2 := HarvestTracker.new()
	t2.load_dict(saved, 1000.0)
	assert_eq(t2.time_left(7, 1000.0), 60.0, "saved as seconds left")
	t2.load_dict({"7": 1e9, "x": 3}, 0.0)
	assert_eq(t2.time_left(7, 0.0), 3600.0, "absurd timers clamped")
	assert_false(t2.is_tracked(0))
	var bush := Database.placeable(&"berry_bush")
	assert_true(bush.is_harvestable())
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var far := bush.roll_harvest(rng, false)
	rng.seed = 1
	var near := bush.roll_harvest(rng, true)
	assert_eq(int(near[0]["amount"]), int(far[0]["amount"]) + bush.harvest_near_bonus)
	assert_false(Database.placeable(&"house").is_harvestable())


func test_all_rewards_exist() -> void:
	var defs: Array = Database.all_placeables()
	for def: PlaceableData in defs:
		var entries: Array[DropEntry] = def.harvest.duplicate()
		if def is ObstacleData:
			entries.append_array((def as ObstacleData).drops)
		for d in entries:
			assert_true(Wallet.is_currency(d.reward) or Database.item(d.reward) != null,
				"%s drops unknown '%s'" % [def.id, d.reward])
	assert_eq(Database.all_items().size(), 38)
	for s in Database.all_creatures():
		var lure := Database.item(s.lure)
		assert_true(lure != null and lure.is_lure, "%s has a lure" % s.id)
		# Shop lures cost more than they sell for; star lures come only from a trader.
		assert_true(lure.buy_price == 0 or lure.buy_price > lure.sell_price, "%s: no profit from reselling" % s.lure)
	assert_eq(Database.item(&"dev_hat").rarity, ItemData.Rarity.SECRET)
	assert_true(Database.item(&"dev_hat").sell_price == 0)
