extends TestCase

const R := ObjectLayer.Result

var island: IslandState
var layer: ObjectLayer


func before_each() -> void:
	island = IslandState.create_new(4242)
	layer = ObjectLayer.new(island, Database.placeable)


func test_obstacles_load_and_are_hidden_from_catalog() -> void:
	var obstacles := Database.obstacles()
	assert_eq(obstacles.size(), 5)
	for o in obstacles:
		assert_eq(o.validate(), PackedStringArray(), String(o.id))
		assert_false(o.is_catalog_item())
		assert_false(o.drops.is_empty(), "%s drops nothing" % o.id)
	for cat in PlaceableData.CATEGORIES:
		for def in Database.placeables_in(cat):
			assert_false(def is ObstacleData)


func test_spawner_is_deterministic_and_respects_clear_zone() -> void:
	var keep := Rect2i(Vector2i(25, 25), Vector2i(7, 7))
	var total := 0
	for plot in island.unlocked_plots():
		total += ObstacleSpawner.populate_plot(layer, Database.obstacles(), plot, keep)
	assert_true(total >= 20, "only %d obstacles" % total)
	assert_eq(layer.count(), 0, "obstacles don't use the object limit")
	assert_eq(layer.total_count(), total)
	for o in layer.objects():
		for c in ObjectLayer.cells_for(layer.lookup.call(o.id), o.cell, 0):
			assert_false(keep.has_point(c), "obstacle in the start area")
	var again := ObjectLayer.new(island, Database.placeable)
	for plot in island.unlocked_plots():
		ObstacleSpawner.populate_plot(again, Database.obstacles(), plot, keep)
	assert_eq(JSON.stringify(again.to_array()), JSON.stringify(layer.to_array()))


func test_obstacle_blocks_building_until_removed() -> void:
	var stump := Database.placeable(&"stump")
	var cell := Vector2i(28, 28)
	layer.add(PlacedObject.create(layer.next_uid(), &"stump", cell, 0, 0))
	assert_eq(layer.obstacle_at(cell), layer.uid_at(cell))
	assert_eq(layer.check(Database.placeable(&"oak"), cell, 0), R.OCCUPIED)
	layer.remove(layer.obstacle_at(cell))
	assert_eq(layer.check(Database.placeable(&"oak"), cell, 0), R.OK)
	assert_true(stump is ObstacleData)


func test_drop_rolls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var boulder := Database.placeable(&"boulder") as ObstacleData
	var leaves := 0
	var stardust := 0
	for i in 2000:
		for d in boulder.roll_drops(rng):
			if d["reward"] == &"leaves":
				leaves += 1
				assert_true(d["amount"] >= 6 and d["amount"] <= 10)
			elif d["reward"] == &"stardust":
				stardust += 1
	assert_eq(leaves, 2000, "leaves always drop")
	assert_true(stardust > 120 and stardust < 290, "stardust about 10%%: %d" % stardust)


func test_obstacle_limit_does_not_block_catalog_items() -> void:
	layer.max_objects = 1
	layer.add(PlacedObject.create(layer.next_uid(), &"stump", Vector2i(26, 26), 0, 0))
	assert_eq(layer.add(PlacedObject.create(layer.next_uid(), &"oak", Vector2i(28, 28), 0, 0)), R.OK)
	assert_eq(layer.add(PlacedObject.create(layer.next_uid(), &"oak", Vector2i(30, 28), 0, 0)), R.LIMIT)
