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


func _reel(difficulty: float, seed_value: int) -> ReelGame:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return ReelGame.new(difficulty, rng)


func test_reel_zone_rises_when_held_and_sinks_when_released() -> void:
	var g := _reel(0.2, 1)
	var start := g.zone
	for i in 30:
		g.step(1.0 / 60.0, true)
	assert_true(g.zone > start, "holding pushes the zone right")
	var high := g.zone
	for i in 60:
		g.step(1.0 / 60.0, false)
	assert_true(g.zone < high, "letting go lets it sink back")
	assert_true(g.zone >= g.width * 0.5 - 0.001, "it stays on the bar")


## A player who holds while the zone (with its drift) is left of the fish.
func _play(g: ReelGame, skill: float) -> ReelGame.Result:
	for i in 60 * 60:
		var hold := g.zone + g.zone_vel * 0.18 < g.fish if randf() < skill else randf() < 0.5
		var r := g.step(1.0 / 60.0, hold)
		if r != ReelGame.Result.GOING:
			return r
	return ReelGame.Result.GOING


func test_a_careful_player_lands_easy_and_hard_fish() -> void:
	seed(5)
	for d: float in [0.15, 0.5, 0.9]:
		var wins := 0
		for s in 20:
			if _play(_reel(d, s), 1.0) == ReelGame.Result.CAUGHT:
				wins += 1
		assert_true(wins >= 14, "difficulty %.2f caught %d / 20" % [d, wins])


func test_random_mashing_mostly_loses_hard_fish() -> void:
	seed(9)
	var wins := 0
	for s in 20:
		if _play(_reel(0.9, s), 0.0) == ReelGame.Result.CAUGHT:
			wins += 1
	assert_true(wins <= 6, "hard fish need skill: %d / 20" % wins)


func test_harder_fish_have_a_narrower_zone_and_move_faster() -> void:
	assert_true(_reel(0.9, 1).width < _reel(0.1, 1).width)
	assert_true(_reel(0.9, 1).fish_speed() > _reel(0.1, 1).fish_speed())


func test_losing_ground_spoils_a_perfect_catch() -> void:
	var g := _reel(0.5, 2)
	g.fish = 0.95
	g.zone = g.width * 0.5
	g.step(0.1, false)
	assert_false(g.perfect)
