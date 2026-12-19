extends TestCase
## Message bottles, the X on the map and the chest underneath.

var session: Node


func before_each() -> void:
	session = Engine.get_main_loop().root.get_node("GameSession")
	session.new_game()


func _hunt() -> TreasureHunt:
	var h := TreasureHunt.new()
	h.state = IslandState.create_new(1234)
	h.rng.seed = 7
	return h


func test_loot_always_pays_and_only_names_real_rewards() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var diamonds := 0
	for i in 400:
		var loot := TreasureLoot.roll(rng, 1 + i % 10)
		assert_true(loot.size() >= 3, "leaves, stardust and a find")
		assert_eq(loot[0]["reward"], &"leaves")
		for r: Dictionary in loot:
			var id: StringName = r["reward"]
			assert_true(int(r["amount"]) > 0, "amount of %s" % id)
			if id == &"diamonds":
				diamonds += 1
			elif id != &"leaves" and id != &"stardust":
				assert_true(Database.item(id) != null, "%s is an item" % id)
	assert_true(diamonds > 10 and diamonds < 70, "diamonds are rare but real: %d" % diamonds)


func test_star_shards_wait_for_level_six() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 300:
		for r: Dictionary in TreasureLoot.roll(rng, 3):
			assert_true(r["reward"] != &"star_shard", "no star shard below level 6")


func test_bottles_land_on_the_edge_and_maps_point_inland() -> void:
	var h := _hunt()
	var edges := h.edge_cells()
	assert_true(edges.size() > 10, "the coast has room: %d" % edges.size())
	for c in edges:
		assert_true(h.state.is_land(c), "bottle on land")
	assert_true(h.free_cells().size() > edges.size(), "the X can be anywhere")
	h.free()


func test_bottle_then_map_then_chest() -> void:
	var h := _hunt()
	assert_true(h.spawn_bottle())
	assert_true(h.bottle_cell != TreasureHunt.NONE)
	h.open_bottle()
	assert_eq(h.bottle_cell, TreasureHunt.NONE, "the bottle is used up")
	assert_true(h.spot_cell != TreasureHunt.NONE, "the map marks an X")
	h.dig_up()
	assert_eq(h.spot_cell, TreasureHunt.NONE)
	assert_eq(session.stat(&"treasures"), 1)
	assert_true(h.timer >= TreasureHunt.NEXT_MIN, "the next bottle comes later")
	h.free()


func test_save_roundtrip_keeps_the_x() -> void:
	var h := _hunt()
	h.set_spot(Vector2i(20, 20))
	h.timer = 99.0
	var again := _hunt()
	again.load_dict(h.to_dict())
	assert_eq(again.spot_cell, Vector2i(20, 20))
	assert_eq(again.bottle_cell, TreasureHunt.NONE)
	assert_eq(again.timer, 99.0)
	again.load_dict({"spot": "junk", "timer": -5})
	assert_eq(again.timer, 0.0, "bad values are clamped")
	h.free()
	again.free()
