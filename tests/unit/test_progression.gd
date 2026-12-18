extends TestCase
## Milestone 9: Harmony, island levels, unlocks, tools and plots.

const C := Vector2i(28, 28)

var island: IslandState
var objects: ObjectLayer
var terrain: TerrainLayer
var eco: EcologyMap
var holder: Node2D
var director: CreatureDirector


func before_each() -> void:
	island = IslandState.create_new(5)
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


func after_each() -> void:
	holder.free()
	director.free()


func _add(id: StringName, cell: Vector2i) -> void:
	assert_eq(objects.add(PlacedObject.create(objects.next_uid(), id, cell, 0, 0)), ObjectLayer.Result.OK, "place %s" % id)


func _harmony() -> Dictionary:
	return Harmony.compute(objects, terrain, eco, director.creatures(), director.land(), Database.placeable)


func test_level_table() -> void:
	var levels := Database.levels()
	assert_eq(levels.size(), 10)
	for i in levels.size():
		assert_eq(levels[i].level, i + 1)
		if i > 0:
			assert_true(levels[i].harmony > levels[i - 1].harmony, "harmony rises")
			assert_true(levels[i].max_objects > levels[i - 1].max_objects, "limit rises")
			assert_true(levels[i].plot_tokens >= 1, "every level gives land")
	for def in Database.all_placeables():
		if def.is_catalog_item():
			assert_true(def.unlock_level >= 1 and def.unlock_level <= 10, String(def.id))
	var at_one := 0
	for def in Database.all_placeables():
		if def.is_catalog_item() and def.unlock_level == 1:
			at_one += 1
	assert_true(at_one >= 5, "enough to start with: %d" % at_one)
	for o in Database.obstacles():
		assert_true(o.tool == &"" or GameSession.level_of_tool(o.tool) <= 10, "%s tool is reachable" % o.id)


func test_variety_has_diminishing_returns() -> void:
	assert_eq(Harmony.variety_points(0), 0.0)
	assert_true(absf(Harmony.variety_points(1) - Harmony.VARIETY_FIRST) < 0.001)
	var last := 0.0
	for n in range(1, 12):
		var p := Harmony.variety_points(n)
		assert_true(p > last, "more copies never take away")
		assert_true(p - last <= Harmony.VARIETY_FIRST * pow(Harmony.VARIETY_DECAY, n - 1) + 0.001, "each copy adds less")
		last = p
	assert_true(Harmony.variety_points(1) * 2 >= Harmony.variety_points(50) - 0.001,
		"two kinds are worth at least as much as any number of copies of one")


func test_harmony_breakdown() -> void:
	assert_eq(_harmony()["total"], 0, "an empty island")
	for x in 3:
		for y in 2:
			_add(&"flowers", C + Vector2i(x, y))
	var h := _harmony()
	assert_eq(h["variety"], roundi(Harmony.variety_points(6)))
	assert_true(&"garden" in h["biome_list"], "a flower garden")
	assert_eq(h["species"], 0)
	director.spawn(Database.creature(&"butterfly"), Vector2(C * 16), true, true)
	director.spawn(Database.creature(&"butterfly"), Vector2(C * 16), true)
	h = _harmony()
	assert_eq(h["species"], Harmony.SPECIES_POINTS, "one species, however many animals")
	assert_eq(h["rare"], Harmony.RARE_POINTS)
	for x in 2:
		for y in 2:
			terrain.paint(C + Vector2i(6 + x, y), TerrainLayer.Type.WATER)
	terrain.paint(C + Vector2i(0, 4), TerrainLayer.Type.PATH_DIRT)
	terrain.paint(C + Vector2i(1, 4), TerrainLayer.Type.PATH_STONE)
	h = _harmony()
	assert_true(&"pond" in h["biome_list"])
	assert_eq(h["paths"], 2 * Harmony.PATH_POINTS)
	var sum := 0
	for k in ["species", "rare", "biomes", "variety", "paths"]:
		sum += int(h[k])
	assert_eq(h["total"], sum)


func test_levels_are_reached_and_never_lost() -> void:
	var reached := []
	GameSession.level_reached.connect(func(l: LevelData) -> void: reached.append(l.level))
	var leaves := GameSession.wallet.amount(&"leaves")
	var l2 := Database.level(2)
	var l3 := Database.level(3)
	GameSession.apply_harmony(l2.harmony - 1)
	assert_eq(GameSession.island_level, 1)
	GameSession.apply_harmony(l3.harmony + 5)
	assert_eq(GameSession.island_level, 3, "two levels at once")
	assert_eq(reached, [2, 3])
	assert_eq(GameSession.wallet.amount(&"leaves") - leaves, l2.leaves + l3.leaves)
	assert_eq(GameSession.plot_tokens, l2.plot_tokens + l3.plot_tokens)
	assert_eq(GameSession.max_objects(), l3.max_objects)
	GameSession.apply_harmony(0)
	assert_eq(GameSession.island_level, 3, "Harmony fell, the level stays")
	assert_eq(reached.size(), 2, "no rewards twice")
	GameSession.apply_harmony(99999)
	assert_eq(GameSession.island_level, Database.max_level())
	assert_eq(GameSession.next_level_harmony(), -1)


func test_unlocks_and_tools_follow_the_level() -> void:
	assert_true(GameSession.is_unlocked(Database.placeable(&"flowers")))
	assert_false(GameSession.is_unlocked(Database.placeable(&"house")))
	var water: TerrainBrushData = null
	for b in Database.terrain_brushes():
		if b.id == &"water":
			water = b
	assert_false(GameSession.is_unlocked(water))
	assert_false(GameSession.has_tool(&"axe"))
	assert_true(GameSession.has_tool(&""), "bare hands")
	GameSession.apply_harmony(Database.level(GameSession.level_of_tool(&"axe")).harmony)
	assert_true(GameSession.has_tool(&"axe"))
	assert_true(GameSession.is_unlocked(water))
	GameSession.apply_harmony(Database.level(5).harmony)
	assert_true(GameSession.is_unlocked(Database.placeable(&"house")))


func test_object_limit_follows_the_level() -> void:
	var progress := ProgressionDirector.new()
	progress.setup(objects, terrain, eco, director)
	assert_eq(objects.max_objects, Database.level(1).max_objects)
	GameSession.apply_harmony(Database.level(4).harmony)
	assert_eq(objects.max_objects, Database.level(4).max_objects, "applied on level up")
	progress.free()


func test_plots_cost_a_token_or_leaves() -> void:
	GameSession.plot_tokens = 1
	var leaves := GameSession.wallet.amount(&"leaves")
	assert_eq(GameSession.pay_for_plot(), &"token")
	assert_eq(GameSession.wallet.amount(&"leaves"), leaves, "tokens are free")
	assert_eq(GameSession.pay_for_plot(), &"", "200 leaves are not enough for 300")
	GameSession.wallet.add(&"leaves", 2000)
	var price := GameSession.plot_price()
	leaves = GameSession.wallet.amount(&"leaves")
	assert_eq(GameSession.pay_for_plot(), &"leaves")
	assert_eq(leaves - GameSession.wallet.amount(&"leaves"), price)
	assert_true(GameSession.plot_price() > price, "each bought plot costs more")


func test_progress_survives_save_and_load() -> void:
	GameSession.apply_harmony(Database.level(4).harmony)
	GameSession.wallet.add(&"leaves", 1000)
	GameSession.pay_for_plot()
	GameSession.pay_for_plot()
	var data := JSON.parse_string(JSON.stringify(GameSession.to_dict())) as Dictionary
	var tokens := GameSession.plot_tokens
	var bought := GameSession.plots_bought
	GameSession.new_game()
	GameSession.load_dict(data)
	assert_eq(GameSession.island_level, 4)
	assert_eq(GameSession.plot_tokens, tokens)
	assert_eq(GameSession.plots_bought, bought)
	GameSession.load_dict({"level": 999, "plot_tokens": "x"})
	assert_eq(GameSession.island_level, Database.max_level(), "clamped")
	assert_eq(GameSession.plot_tokens, 0)
	GameSession.load_dict({})
	assert_eq(GameSession.island_level, 1, "old saves start at level 1 and level up from their Harmony")
