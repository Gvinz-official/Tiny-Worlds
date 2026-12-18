extends TestCase
## Milestone 8: rare colourings, the creature box, lures, bulbs, buying.

const C := Vector2i(28, 28)
const P := CreatureDirector.Place

var island: IslandState
var objects: ObjectLayer
var terrain: TerrainLayer
var eco: EcologyMap
var holder: Node2D
var director: CreatureDirector
var keeper: LureKeeper
var butterfly: CreatureData


func before_each() -> void:
	island = IslandState.create_new(11)
	objects = ObjectLayer.new(island, Database.placeable)
	terrain = TerrainLayer.new(island)
	terrain.objects = objects
	objects.terrain = terrain
	eco = EcologyMap.new(Database.placeable)
	eco.attach(objects, terrain)
	GameSession.new_game()
	holder = Node2D.new()
	Engine.get_main_loop().root.add_child(holder)
	director = CreatureDirector.new()
	director.setup(eco, island, Database.all_creatures(), holder)
	keeper = LureKeeper.new()
	keeper.director = director
	keeper.parent = holder
	butterfly = Database.creature(&"butterfly")


func after_each() -> void:
	holder.free()
	director.free()
	keeper.free()


func _add(id: StringName, cell: Vector2i) -> int:
	var o := PlacedObject.create(objects.next_uid(), id, cell, 0, 0)
	assert_eq(objects.add(o), ObjectLayer.Result.OK, "place %s" % id)
	return o.uid


func _meadow() -> Array[int]:
	var uids: Array[int] = []
	for x in 3:
		uids.append(_add(&"flowers", C + Vector2i(x, 0)))
	director.step()
	return uids


func _capacity() -> int:
	var h := director.habitat(&"butterfly")
	return butterfly.capacity((h.zones[0] as Array).size())


func test_homeless_animals_go_to_the_bag_keeping_their_colour() -> void:
	var uids := _meadow()
	director.spawn(butterfly, Vector2(C * 16) + Vector2(8, 12), true, true)
	director.spawn(butterfly, Vector2(C * 16) + Vector2(24, 12), true, false)
	var boxed_events := []
	director.creature_boxed.connect(func(s: CreatureData, rare: bool) -> void: boxed_events.append([s.id, rare]))
	for uid in uids:
		objects.remove(uid)
	director.step()
	assert_eq(director.count_of(&"butterfly"), 0)
	assert_eq(GameSession.boxed_count(&"butterfly", true), 1)
	assert_eq(GameSession.boxed_count(&"butterfly", false), 1)
	assert_eq(boxed_events.size(), 2)


func test_release_needs_a_home_with_room() -> void:
	GameSession.box(&"butterfly", false)
	# Nothing planted: the answer says what is missing.
	var r := keeper.release(&"butterfly", false, C)
	assert_eq(r["place"], P.NO_HOME)
	assert_eq((r["missing"] as Array).size(), 1)
	assert_eq(r["missing"][0]["tag"], &"flowers")
	assert_eq(GameSession.boxed_count(&"butterfly", false), 1, "still in the bag")
	_meadow()
	r = keeper.release(&"butterfly", false, C + Vector2i(1, 0))
	assert_eq(r["place"], P.OK)
	assert_eq(GameSession.boxed_count(&"butterfly", false), 0)
	assert_eq(director.count_of(&"butterfly"), 1)
	# Fill the meadow, then one more does not fit.
	while director.count_of(&"butterfly") < _capacity():
		director.spawn(butterfly, Vector2(C * 16) + Vector2(16, 12), true)
	GameSession.box(&"butterfly", false)
	assert_eq(keeper.release(&"butterfly", false, C)["place"], P.FULL)
	assert_eq(keeper.release(&"frog", false, C)["place"], LureKeeper.NOTHING, "none of those in the bag")


func test_lure_calls_one_more_after_a_wait() -> void:
	assert_eq(keeper.use_lure(&"lure_nectar", C)["place"], LureKeeper.NOTHING, "bag has none")
	GameSession.inventory.add(&"lure_nectar", 2)
	var r := keeper.use_lure(&"lure_nectar", C)
	assert_eq(r["place"], P.NO_HOME, "no flowers yet")
	assert_true(r["species"] != null)
	assert_eq(GameSession.inventory.count(&"lure_nectar"), 2, "a failed lure is not used up")
	_meadow()
	r = keeper.use_lure(&"lure_nectar", C + Vector2i(1, 0))
	assert_eq(r["place"], P.OK)
	assert_eq(r["species"], butterfly, "only butterflies fit 3 flowers (bees need 4)")
	assert_eq(GameSession.inventory.count(&"lure_nectar"), 1)
	assert_eq(keeper.pending_count(), 1)
	var left: float = keeper.pending_left()[0]
	assert_true(left >= LureKeeper.ARRIVE_SECONDS.x and left <= LureKeeper.ARRIVE_SECONDS.y)
	var arrived := []
	keeper.lure_arrived.connect(func(c: Creature) -> void: arrived.append(c))
	# Asleep at night: the wait does not count down for day species.
	director.night = true
	keeper._process(500.0)
	assert_eq(arrived.size(), 0)
	director.night = false
	keeper._process(LureKeeper.ARRIVE_SECONDS.y + 1.0)
	assert_eq(arrived.size(), 1)
	assert_eq(keeper.pending_count(), 0)
	assert_true(GameSession.is_discovered(&"butterfly"), "a lured first animal is a discovery too")


func test_lures_on_the_way_count_against_capacity() -> void:
	_meadow()
	var cap := _capacity()
	GameSession.inventory.add(&"lure_nectar", cap + 2)
	for i in cap:
		assert_eq(keeper.use_lure(&"lure_nectar", C)["place"], P.OK, "lure %d" % i)
	assert_eq(keeper.use_lure(&"lure_nectar", C)["place"], P.FULL)
	assert_eq(GameSession.inventory.count(&"lure_nectar"), 2)


func test_lure_comes_back_if_the_place_is_gone() -> void:
	var uids := _meadow()
	GameSession.inventory.add(&"lure_nectar", 1)
	assert_eq(keeper.use_lure(&"lure_nectar", C)["place"], P.OK)
	for uid in uids:
		objects.remove(uid)
	keeper._process(LureKeeper.ARRIVE_SECONDS.y + 1.0)
	assert_eq(GameSession.inventory.count(&"lure_nectar"), 1, "back in the bag")
	assert_eq(director.count_of(&"butterfly"), 0)


func test_rare_colouring_chance_and_discovery() -> void:
	var plain := 0
	var lured := 0
	for i in 4000:
		if director.roll_rare(butterfly, false):
			plain += 1
		if director.roll_rare(butterfly, true):
			lured += 1
	assert_true(plain > 60 and plain < 190, "about 3%%: %d / 4000" % plain)
	assert_true(lured > 330 and lured < 640, "about 12%% with a lure: %d / 4000" % lured)
	GameSession.achievements.check(func(_k: StringName) -> int: return 1000000)  # keep achievement rewards out
	var dust := GameSession.wallet.amount(&"stardust")
	var c := director.spawn(butterfly, Vector2(C * 16), false, true)
	assert_true(c.rare)
	assert_true(GameSession.rare_found.has(&"butterfly"))
	assert_eq(GameSession.wallet.amount(&"stardust") - dust, butterfly.discover_reward + butterfly.rare_reward)
	director.spawn(butterfly, Vector2(C * 16), false, true)
	assert_eq(GameSession.wallet.amount(&"stardust") - dust, butterfly.discover_reward + butterfly.rare_reward,
		"rewards only the first time")
	assert_eq(c.display_name(), tr(butterfly.rare_name_key))


func test_bulbs_cost_diamonds_once() -> void:
	var price := int(GameSession.BULB_PRICE[&"diamonds"])
	assert_true(price >= 2, "hints are a real choice, not one per species for free")
	GameSession.wallet.add(&"diamonds", price - 1)
	assert_false(GameSession.reveal(&"frog"), "not enough diamonds")
	GameSession.wallet.add(&"diamonds", 2)
	assert_true(GameSession.reveal(&"frog"))
	assert_true(GameSession.knows_recipe(&"frog"))
	assert_false(GameSession.reveal(&"frog"), "already known")
	assert_eq(GameSession.wallet.amount(&"diamonds"), 1)
	GameSession.discover(&"bee")
	assert_false(GameSession.reveal(&"bee"), "discovered species show their recipe for free")
	assert_eq(GameSession.wallet.amount(&"diamonds"), 1)


func test_buying_lures() -> void:
	var price := Database.item(&"lure_nectar").buy_price
	var start := GameSession.wallet.amount(&"leaves")
	assert_true(GameSession.buy(&"lure_nectar", 2))
	assert_eq(GameSession.wallet.amount(&"leaves"), start - 2 * price)
	assert_eq(GameSession.inventory.count(&"lure_nectar"), 2)
	assert_false(GameSession.buy(&"berries"), "not for sale")
	assert_false(GameSession.buy(&"lure_nectar", 999), "too expensive / too many")
	assert_eq(GameSession.inventory.count(&"lure_nectar"), 2)


func test_collection_survives_save_and_load() -> void:
	_meadow()
	GameSession.box(&"frog", true)
	GameSession.box(&"frog", false)
	GameSession.box(&"frog", false)
	GameSession.wallet.add(&"diamonds", int(GameSession.BULB_PRICE[&"diamonds"]))
	GameSession.reveal(&"squirrel")
	director.spawn(butterfly, Vector2(C * 16) + Vector2(8, 12), false, true)
	GameSession.inventory.add(&"lure_nectar", 1)
	keeper.use_lure(&"lure_nectar", C)
	var session := JSON.parse_string(JSON.stringify(GameSession.to_dict())) as Dictionary
	var animals := JSON.parse_string(JSON.stringify(director.to_array())) as Array
	var lures := JSON.parse_string(JSON.stringify(keeper.to_array())) as Array
	GameSession.new_game()
	GameSession.load_dict(session)
	assert_eq(GameSession.boxed_count(&"frog", true), 1)
	assert_eq(GameSession.boxed_count(&"frog", false), 2)
	assert_true(GameSession.revealed.has(&"squirrel"))
	assert_true(GameSession.rare_found.has(&"butterfly"))
	for c in director.creatures():
		c.free()
	director.load_array(animals)
	assert_true(director.creatures()[0].rare, "rare colouring kept")
	var keeper2 := LureKeeper.new()
	keeper2.director = director
	keeper2.load_array(lures)
	keeper2.load_array([{"item": "lure_pond", "species": "butterfly", "x": 1, "y": 1, "left": 5}, "junk"])
	assert_eq(keeper2.pending_count(), 1, "wrong lure for the species is dropped")
	assert_true(absf(keeper2.pending_left()[0] - keeper.pending_left()[0]) <= 0.05, "wait kept")
	keeper2.free()
	# Garbage in the box is ignored.
	GameSession.load_dict({"boxed": {"frog": [1, "x"], "dragon": [1, 1], "bee": "no"}})
	assert_eq(GameSession.boxed_count(&"frog", false), 1)
	assert_eq(GameSession.boxed.size(), 1)
