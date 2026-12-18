extends TestCase
## Milestone 11: traders and special objects placed from the bag.

const C := Vector2i(28, 28)

var island: IslandState
var objects: ObjectLayer
var terrain: TerrainLayer
var director: TraderDirector
var holder: Node2D


func before_each() -> void:
	island = IslandState.create_new(7)
	objects = ObjectLayer.new(island, Database.placeable)
	terrain = TerrainLayer.new(island)
	terrain.objects = objects
	objects.terrain = terrain
	GameSession.new_game()
	holder = Node2D.new()
	Engine.get_main_loop().root.add_child(holder)
	director = TraderDirector.new()
	director.objects = objects
	director.terrain = terrain
	director.parent = holder
	holder.add_child(director)
	director.rng.seed = 11


func after_each() -> void:
	holder.free()
	GameSession.new_game()


func _trader(id: StringName) -> TraderData:
	return Database.trader(id)


func test_data_is_valid() -> void:
	var list := Database.traders()
	assert_eq(list.size(), 4)
	for t in list:
		assert_true(t.validate().is_empty(), String(t.id))
		var has_rare := false
		for o in t.offers:
			var item := Database.item(o.item)
			assert_true(item != null, "%s sells a real item %s" % [t.id, o.item])
			if item and o.currency == &"leaves" and item.sell_price > 0:
				assert_true(o.price >= item.sell_price, "%s: %s can't be resold at a profit" % [t.id, o.item])
			if o.chance < 0.5:
				has_rare = true
		assert_true(has_rare, "%s has rare lines" % t.id)
	for def in Database.placeables_in(&"special"):
		var item := Database.item(def.id)
		assert_true(item != null and item.places == def.id, "%s has its bag item" % def.id)


func test_conditions() -> void:
	var gardener := _trader(&"gardener")
	var fisher := _trader(&"fisher")
	var collector := _trader(&"collector")
	assert_true(director.eligible().is_empty(), "nobody comes to a new island")
	GameSession.island_level = 4
	GameSession.harmony_parts = {"biome_list": [&"garden"]}
	assert_true(director.conditions_met(gardener), "garden at level 2+")
	assert_false(director.conditions_met(fisher), "no pond yet")
	for x in range(3):
		for y in range(2):
			terrain.paint(C + Vector2i(x, y), TerrainLayer.Type.WATER)
	assert_false(director.conditions_met(fisher), "pond but no bridge")
	terrain.paint(C + Vector2i(3, 0), TerrainLayer.Type.PATH_WOOD)
	assert_eq(director.bridge_tiles(), 1)
	assert_true(director.conditions_met(fisher), "pond and a pier")
	assert_false(director.conditions_met(collector))
	for id: StringName in [&"butterfly", &"bee", &"frog", &"rabbit"]:
		GameSession.discover(id)
	assert_true(director.conditions_met(collector), "four kinds of animals")
	GameSession.island_level = 3
	assert_false(director.conditions_met(collector), "level too low")


func test_first_visit_is_sure_then_rare_and_one_day_long() -> void:
	GameSession.island_level = 2
	GameSession.harmony_parts = {"biome_list": [&"garden"]}
	director.new_day()
	assert_eq(director.visitor.get("id"), &"gardener", "the first trader comes for sure")
	assert_true(GameSession.traders_met.has(&"gardener"))
	assert_true(GameSession.achievements.is_earned(&"trader_1"))
	assert_true(director.npc() != null, "stands on the island")
	assert_false((director.visitor["stock"] as Array).is_empty())
	director.new_day()
	assert_true(director.visitor.is_empty(), "leaves the next morning")
	assert_true(director.npc() == null)
	# Afterwards: rare, but never more than PITY_DAYS days apart.
	var gaps: Array[int] = []
	var since := 0
	for day in 200:
		director.new_day()
		since += 1
		if not director.visitor.is_empty() and int(director.visitor["days_left"]) == TraderDirector.STAY_DAYS:
			gaps.append(since)
			since = 0
	var longest := 0
	var total := 0
	for g in gaps:
		longest = maxi(longest, g)
		total += g
	assert_true(longest <= TraderDirector.PITY_DAYS + 1, "pity: longest gap %d" % longest)
	assert_true(float(total) / gaps.size() >= 2.5, "rare: about every few days (%.1f)" % (float(total) / gaps.size()))


func test_buying() -> void:
	director.arrive(_trader(&"gardener"))
	director.visitor["stock"] = [{"item": &"sunflower", "currency": &"leaves", "price": 40, "count": 2},
		{"item": &"cherry_tree", "currency": &"stardust", "price": 25, "count": 1}]
	var leaves := GameSession.wallet.amount(&"leaves")
	assert_true(director.buy(0))
	assert_eq(GameSession.wallet.amount(&"leaves"), leaves - 40)
	assert_eq(GameSession.inventory.count(&"sunflower"), 1)
	assert_eq(int(director.visitor["stock"][0]["count"]), 1)
	assert_false(director.buy(1), "no stardust yet")
	GameSession.wallet.add(&"stardust", 30)
	assert_true(director.buy(1))
	assert_false(director.buy(1), "sold out")
	assert_eq(GameSession.stat(&"bought"), 2)


func test_save_roundtrip() -> void:
	director.arrive(_trader(&"fisher"))
	var saved := director.to_dict()
	var copy := TraderDirector.new()
	copy.parent = holder
	holder.add_child(copy)
	copy.load_dict(saved)
	assert_eq(copy.visitor["id"], &"fisher")
	assert_eq((copy.visitor["stock"] as Array).size(), (director.visitor["stock"] as Array).size())
	assert_true(copy.npc() != null, "stands there again after loading")
	copy.load_dict({"visitor": {"id": "nobody"}, "days_without": "x"})
	assert_true(copy.visitor.is_empty())
	assert_eq(copy.days_without, 0)
	var data := GameSession.to_dict()
	GameSession.new_game()
	GameSession.load_dict(data)
	assert_true(GameSession.traders_met.has(&"fisher"), "who visited is remembered")


func test_special_objects_come_from_the_bag_and_go_back() -> void:
	var history := CommandHistory.new()
	history.wallet = func() -> Wallet: return GameSession.wallet
	history.bag = func() -> Inventory: return GameSession.inventory
	var obj := PlacedObject.create(objects.next_uid(), &"sunflower", C, 0, 0)
	var place := CommandHistory.PlaceCommand.new(obj)
	place.item = &"sunflower"
	place.items = -1
	assert_eq(history.run(place, objects), ObjectLayer.Result.NO_ITEM, "nothing in the bag")
	assert_eq(objects.total_count(), 0)
	GameSession.inventory.add(&"sunflower", 1)
	assert_eq(history.run(place, objects), ObjectLayer.Result.OK)
	assert_eq(GameSession.inventory.count(&"sunflower"), 0, "taken from the bag")
	assert_eq(history.undo(objects), ObjectLayer.Result.OK)
	assert_eq(GameSession.inventory.count(&"sunflower"), 1, "undo gives it back")
	assert_eq(history.redo(objects), ObjectLayer.Result.OK)
	assert_eq(GameSession.inventory.count(&"sunflower"), 0)
	var remove := CommandHistory.RemoveCommand.new(objects.get_object(obj.uid))
	remove.item = &"sunflower"
	remove.items = 1
	assert_eq(history.run(remove, objects), ObjectLayer.Result.OK)
	assert_eq(GameSession.inventory.count(&"sunflower"), 1, "removing returns it")
	assert_true(Database.placeable(&"sunflower").is_special())
	assert_true(Database.placeable(&"sunflower").is_catalog_item(), "counts for Harmony and the limit")
