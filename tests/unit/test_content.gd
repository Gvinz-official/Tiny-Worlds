extends TestCase
## Milestone 14: the full roster, swimmers, beaches, level gates, products.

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


func after_each() -> void:
	if holder:
		holder.free()
		holder = null
	if director:
		director.free()
		director = null
	GameSession.new_game()


func _director() -> void:
	holder = Node2D.new()
	Engine.get_main_loop().root.add_child(holder)
	director = CreatureDirector.new()
	director.tile_water = terrain.is_water
	director.swimmable = func(p: Vector2) -> bool:
		return terrain.is_water(Vector2i(floori(p.x / 16.0), floori(p.y / 16.0)))
	director.setup(eco, island, Database.all_creatures(), holder)


func _paint(type: TerrainLayer.Type, from: Vector2i, size: Vector2i) -> void:
	var cells: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			cells.append(from + Vector2i(x, y))
	for c in cells:
		terrain.paint(c, type)


func _add(id: StringName, cell: Vector2i) -> void:
	assert_eq(objects.add(PlacedObject.create(objects.next_uid(), id, cell, 0, 0)), ObjectLayer.Result.OK, "add %s" % id)


## Every tag a species needs comes from something the player can build or
## paint by island level 10, and the species' own level is reachable.
func test_every_species_can_be_attracted() -> void:
	var sources := {&"water": 1, &"moisture": 2, &"sand": 4}   # painted terrain: tag -> level
	for def in Database.all_placeables():
		if not def.is_catalog_item() and not def.is_special():
			continue
		for tag: Variant in def.eco_tags:
			var t := StringName(tag)
			sources[t] = mini(int(sources.get(t, 99)), def.unlock_level)
	for s in Database.all_creatures():
		assert_true(s.min_level <= Database.max_level(), "%s level" % s.id)
		for tag: Variant in s.requires:
			assert_true(int(sources.get(StringName(tag), 99)) <= Database.max_level(),
				"%s needs '%s' that nothing gives" % [s.id, tag])


func test_ducks_live_on_the_pond_only() -> void:
	GameSession.island_level = 3
	_paint(TerrainLayer.Type.WATER, C, Vector2i(3, 3))
	_add(&"lily", C + Vector2i(1, 1))
	_director()
	director.step()
	var h := director.habitat(&"duck")
	assert_false(h.is_empty(), "the pond is a duck zone")
	for zone: Array in h.zones:
		for t: Vector2i in zone:
			assert_true(terrain.is_water(t), "duck zone tile %s is water" % t)
	var duck := director.spawn(Database.creature(&"duck"), Vector2(C * 16) + Vector2(24, 26))
	assert_false(duck.walkable.call(Vector2((C + Vector2i(5, 0)) * 16)), "no swimming on grass")
	assert_true(duck.walkable.call(Vector2((C + Vector2i(1, 1)) * 16) + Vector2(4, 4)))


func test_sand_makes_a_beach_for_crabs() -> void:
	GameSession.island_level = 4
	_paint(TerrainLayer.Type.SAND, C, Vector2i(3, 2))
	assert_eq(eco.value(&"sand", C), 1.0)
	_director()
	director.step()
	assert_true(director.habitat(&"crab").is_empty(), "sand alone is not enough")
	_add(&"rock", C + Vector2i(3, 0))
	director.step()
	assert_false(director.habitat(&"crab").is_empty(), "sand + stones = a crab beach")
	_paint(TerrainLayer.Type.NONE, C, Vector2i(3, 2))
	assert_eq(eco.value(&"sand", C), 0.0, "erasing sand removes the tag")


func test_level_gate_and_hint() -> void:
	_add(&"flowers", C)
	_add(&"flowers", C + Vector2i(1, 0))
	_add(&"oak", C + Vector2i(0, 2))
	_add(&"oak", C + Vector2i(2, 2))
	_add(&"tall_grass", C + Vector2i(-1, 1))
	_director()
	var fox := Database.creature(&"fox")
	GameSession.island_level = 1
	director.step()
	assert_true(director.habitat(&"fox").is_empty(), "too young for foxes")
	var missing := director.missing_at(fox, C)
	assert_eq(missing[0]["tag"], &"level")
	GameSession.island_level = fox.min_level
	director.mark_dirty()
	director.step()
	assert_true(director.missing_at(fox, C).all(func(m: Dictionary) -> bool: return m["tag"] != &"level"))


func test_products_grow_while_awake_and_are_saved() -> void:
	_director()
	var bee := director.spawn(Database.creature(&"bee"), Vector2(C * 16), true)
	assert_true(bee.product_left > 0.0)
	assert_false(bee.has_product())
	bee.resting = true
	bee.grow_product(10000.0)
	assert_false(bee.has_product(), "asleep: nothing grows")
	bee.resting = false
	bee.grow_product(10000.0)
	assert_true(bee.has_product())
	var saved := director.to_array()
	assert_eq(float(saved[0]["product"]), 0.0)
	assert_eq(bee.take_product(), &"honey")
	assert_false(bee.has_product())
	assert_eq(bee.take_product(), &"", "only once")
	# Round trip keeps a ready product ready.
	holder.get_child(0).free()
	director.load_array(saved)
	var back: Creature = director.creatures()[0]
	assert_true(back.has_product())


func test_legendaries_count_more_harmony_and_stat() -> void:
	assert_eq(GameSession.stat(&"legendaries"), 0)
	GameSession.discover(&"moon_deer")
	GameSession.discover(&"rabbit")
	assert_eq(GameSession.stat(&"legendaries"), 1)
	assert_true(Harmony.LEGENDARY_POINTS > Harmony.SPECIES_POINTS)


func test_level_ten_is_reachable_with_the_roster() -> void:
	# Before level 10: every species that comes earlier, every biome and path,
	# and three of each catalog object open by level 9 - no rares needed.
	# (Level 10 asks for a decorated island, not just one of everything.)
	var points := 0
	for s in Database.all_creatures():
		if s.min_level < 10:
			points += Harmony.LEGENDARY_POINTS if s.legendary else Harmony.SPECIES_POINTS
	points += Harmony.BIOME_ORDER.size() * Harmony.BIOME_POINTS
	points += Harmony.PATH_TYPES.size() * Harmony.PATH_POINTS
	var variety := 0.0
	for def in Database.all_placeables():
		if def.is_catalog_item() and def.unlock_level < 10:
			variety += Harmony.variety_points(3)
	points += roundi(variety)
	assert_true(points >= Database.level(10).harmony + 30,
		"%d points possible, level 10 needs %d" % [points, Database.level(10).harmony])
