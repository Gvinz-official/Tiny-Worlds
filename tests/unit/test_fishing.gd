extends TestCase

var session: Node


func before_each() -> void:
	session = Engine.get_main_loop().root.get_node("GameSession")
	session.new_game()


func _water(cells: Array) -> Callable:
	var set := {}
	for c: Vector2i in cells:
		set[c] = true
	return func(c: Vector2i) -> bool: return set.has(c)


func test_every_fish_is_an_item_and_has_a_hint() -> void:
	var all: Array = Database.all_fish()
	assert_true(all.size() >= 8, "eight kinds of catch")
	for f: FishData in all:
		assert_true(Database.item(f.item) != null, "%s is an item" % f.item)
		assert_true(f.junk or f.hint_key != &"", "%s has an album hint" % f.item)


func test_pond_size_counts_connected_water_only() -> void:
	var cells := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(5, 5)]
	assert_eq(FishPond.pond_size(_water(cells), Vector2i(0, 0)), 3)
	assert_eq(FishPond.pond_size(_water(cells), Vector2i(5, 5)), 1)
	assert_eq(FishPond.pond_size(_water(cells), Vector2i(9, 9)), 0, "not water")


func test_what_bites_depends_on_pond_time_and_surroundings() -> void:
	var all: Array = Database.all_fish()
	var nothing := func(_t: StringName) -> float: return 0.0
	var small_day: Array = FishPond.candidates(all, 1, false, nothing, 1).map(func(f: FishData) -> StringName: return f.item)
	assert_true(small_day.has(&"fish_crucian"), "crucians bite anywhere")
	assert_false(small_day.has(&"fish_perch"), "perch needs a bigger pond")
	assert_false(small_day.has(&"fish_catfish"), "catfish only at night")
	var big_night: Array = FishPond.candidates(all, 12, true, nothing, 10).map(func(f: FishData) -> StringName: return f.item)
	assert_true(big_night.has(&"fish_catfish"))
	assert_false(big_night.has(&"fish_trout"), "trout only by day")
	assert_false(big_night.has(&"fish_glow"), "glowfish need a light by the water")
	var lit := func(t: StringName) -> float: return 2.0 if t == &"light" or t == &"lily" else 0.0
	var lit_night: Array = FishPond.candidates(all, 12, true, lit, 10).map(func(f: FishData) -> StringName: return f.item)
	assert_true(lit_night.has(&"fish_glow"))
	assert_true(lit_night.has(&"fish_golden"), "golden fish: big pond with lilies")
	var low: Array = FishPond.candidates(all, 12, true, lit, 2).map(func(f: FishData) -> StringName: return f.item)
	assert_false(low.has(&"fish_golden"), "golden fish waits for level 6")


func test_roll_follows_weights() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var options: Array[FishData] = [Database.fish(&"fish_crucian"), Database.fish(&"fish_golden")]
	var golden := 0
	for i in 640:
		if FishPond.roll(rng, options).item == &"fish_golden":
			golden += 1
	# weights 30 : 2 -> about 40 of 640
	assert_true(golden > 15 and golden < 80, "rare fish stay rare (%d)" % golden)
	assert_eq(FishPond.roll(rng, [] as Array[FishData]), null)


func test_timing_bar_is_harder_for_rarer_fish() -> void:
	assert_true(FishPond.zone_width(0.9) < FishPond.zone_width(0.1))
	assert_true(FishPond.needle_speed(0.9) > FishPond.needle_speed(0.1))
	assert_eq(FishPond.needle_at(0.0, 1.0), 0.0)
	assert_eq(FishPond.needle_at(1.0, 1.0), 1.0)
	assert_eq(FishPond.needle_at(1.5, 1.0), 0.5, "the needle swings back")
	assert_true(FishPond.in_zone(0.5, 0.5, 0.2))
	assert_false(FishPond.in_zone(0.7, 0.5, 0.2))


func test_catches_fill_the_album_and_survive_saving() -> void:
	assert_true(session.record_catch(&"fish_perch"), "first perch is new")
	assert_false(session.record_catch(&"fish_perch"), "second is not")
	assert_false(session.record_catch(&"driftwood"), "junk has no album entry")
	assert_eq(session.stat(&"fish"), 3, "every catch counts")
	assert_eq(session.stat(&"fish_kinds"), 1)
	var data: Dictionary = session.to_dict()
	session.new_game()
	session.load_dict(data)
	assert_eq(int(session.fish_caught.get(&"fish_perch", 0)), 2)
