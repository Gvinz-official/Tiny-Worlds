extends TestCase


func _land_set(state: IslandState) -> Dictionary:
	var result := {}
	var size := state.size_in_tiles()
	for y in size.y:
		for x in size.x:
			if state.is_land(Vector2i(x, y)):
				result[Vector2i(x, y)] = true
	return result


func test_start_island_size_is_reasonable() -> void:
	var state := IslandState.create_new(1)
	var n := state.count_land_tiles()
	# 24x24 = 576 tiles minus coastline erosion and corner cuts.
	assert_true(n > 420 and n < 576, "got %d land tiles" % n)
	assert_eq(state.land_rect(), Rect2i(16, 16, 24, 24))


func test_interior_is_always_land_and_locked_is_never() -> void:
	var state := IslandState.create_new(99)
	assert_true(state.is_land(Vector2i(28, 28)), "centre of start island")
	assert_false(state.is_land(Vector2i(5, 5)), "locked plot")
	assert_false(state.is_land(Vector2i(-3, 4)), "outside grid")


func test_unlocking_only_adds_land() -> void:
	var state := IslandState.create_new(7)
	var before := _land_set(state)
	assert_true(state.unlock_plot(Vector2i(5, 3)))
	var after := _land_set(state)
	for tile: Vector2i in before:
		assert_true(after.has(tile), "tile %s lost after unlock" % tile)
	assert_true(after.size() > before.size())


func test_unlock_rejects_invalid() -> void:
	var state := IslandState.create_new(7)
	assert_false(state.unlock_plot(Vector2i(3, 3)), "already unlocked")
	assert_false(state.unlock_plot(Vector2i(8, 0)), "outside grid")
	assert_false(state.unlock_plot(Vector2i(-1, 0)), "outside grid")


func test_expandable_plots_border_the_island() -> void:
	var state := IslandState.create_new(7)
	var options := state.expandable_plots()
	assert_eq(options.size(), 12, "3x3 start has 12 edge neighbours")
	for p in options:
		assert_false(state.is_plot_unlocked(p))


func test_shape_is_deterministic_per_seed() -> void:
	var a := _land_set(IslandState.create_new(42))
	var b := _land_set(IslandState.create_new(42))
	var c := _land_set(IslandState.create_new(43))
	assert_eq(a, b)
	assert_true(a != c, "different seeds should give different coasts")


func test_serialization_roundtrip() -> void:
	var state := IslandState.create_new(555)
	state.unlock_plot(Vector2i(1, 3))
	var copy := IslandState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_true(copy != null)
	assert_eq(copy.island_seed, 555)
	assert_eq(_land_set(copy), _land_set(state))


func test_from_dict_rejects_garbage() -> void:
	assert_true(IslandState.from_dict({}) == null)
	assert_true(IslandState.from_dict({"seed": "x", "plots": []}) == null)
	assert_true(IslandState.from_dict({"seed": 1, "plots": "nope"}) == null)
	assert_true(IslandState.from_dict({"seed": 1, "plots": [[99, 99], "bad"]}) == null, "no valid plots")
	var partial := IslandState.from_dict({"seed": 1, "plots": [[2, 2], [99, 0], [3]]})
	assert_true(partial != null)
	assert_eq(partial.unlocked_plots().size(), 1)
