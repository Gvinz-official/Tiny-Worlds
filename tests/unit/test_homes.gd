extends TestCase
## Creature homes: who lives where, the housed bonus, morning gifts.

const C := Vector2i(28, 28)

var island: IslandState
var objects: ObjectLayer
var terrain: TerrainLayer
var eco: EcologyMap
var holder: Node2D
var director: CreatureDirector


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
	director.objects = objects
	director.setup(eco, island, Database.all_creatures(), holder)


func after_each() -> void:
	holder.free()
	director.free()
	GameSession.new_game()


func _add(id: StringName, cell: Vector2i) -> PlacedObject:
	var o := PlacedObject.create(objects.next_uid(), id, cell, 0, 0)
	assert_eq(objects.add(o), ObjectLayer.Result.OK, "add %s" % id)
	return o


func test_every_home_is_a_buildable_object() -> void:
	var homes := {}
	for s in Database.all_creatures():
		if s.home != &"":
			var def := Database.placeable(s.home)
			assert_true(def != null and def.is_catalog_item(), "%s home %s" % [s.id, s.home])
			homes[s.home] = true
	assert_true(homes.size() >= 5, "several kinds of homes: %d" % homes.size())


func _garden() -> void:
	for y in range(-2, 3):
		for x in range(-3, 0):
			_add(&"flowers", C + Vector2i(x, y))


func test_a_home_nearby_houses_and_speeds_up_production() -> void:
	_garden()
	var bee := director.spawn(Database.creature(&"bee"), Vector2(C * 16) + Vector2(8, 8), true)
	bee.product_left = 100.0
	director.step()
	assert_false(bee.housed)
	var left := bee.product_left
	_add(&"insect_hotel", C + Vector2i(2, 0))
	director.step()
	assert_true(bee.housed, "the hotel is close enough")
	assert_true(left - bee.product_left > CreatureDirector.TICK * 1.2, "faster product when housed")
	assert_eq(director.residents_of(objects.get_object(objects.uid_at(C + Vector2i(2, 0)))).size(), 1)


func test_morning_gifts_need_a_resident_and_can_be_taken_once() -> void:
	var gifts := HomeGifts.new()
	gifts.objects = objects
	gifts.director = director
	gifts.rng.seed = 1
	_garden()
	var hotel := _add(&"insect_hotel", C)
	assert_eq(gifts.roll_morning(), 0, "an empty home has nothing")
	director.spawn(Database.creature(&"bee"), Vector2(C * 16) + Vector2(24, 8), true)
	gifts.rng.seed = 2
	var made := 0
	for i in 8:
		made += gifts.roll_morning()
	assert_eq(made, 1, "one gift waits until it is taken")
	var friend_before := int(GameSession.friendship.get(&"bee", 0))
	var loot := gifts.take(hotel.uid)
	assert_true(loot.size() >= 1 and loot[0]["reward"] == &"leaves")
	assert_eq(int(GameSession.friendship.get(&"bee", 0)), friend_before + HomeGifts.FRIENDSHIP)
	assert_eq(gifts.take(hotel.uid).size(), 0, "already taken")
	assert_eq(GameSession.stat(&"home_gifts"), 1)
	gifts.gifts[hotel.uid] = &"bee"
	var again := HomeGifts.new()
	again.load_array(gifts.to_array())
	assert_eq(again.gifts.get(hotel.uid), &"bee", "saved")
	gifts.free()
	again.free()
