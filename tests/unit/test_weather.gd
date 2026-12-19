extends TestCase
## Weather spells, seasons, rainbows and their effects on creatures.


func after_each() -> void:
	Season.forced = -1
	Season.forced_holiday = &"auto"


func test_seasons_follow_the_calendar() -> void:
	assert_eq(Season.of_month(1), Season.Kind.WINTER)
	assert_eq(Season.of_month(4), Season.Kind.SPRING)
	assert_eq(Season.of_month(7), Season.Kind.SUMMER)
	assert_eq(Season.of_month(10), Season.Kind.AUTUMN)
	assert_eq(Season.holiday_on(12, 31), &"new_year")
	assert_eq(Season.holiday_on(1, 5), &"new_year")
	assert_eq(Season.holiday_on(10, 31), &"halloween")
	assert_eq(Season.holiday_on(7, 1), &"")


func test_snow_only_in_winter_and_no_storms_in_winter() -> void:
	var w := Weather.new()
	w.rng.seed = 5
	for i in 500:
		assert_true(w.roll(Season.Kind.SUMMER) != Weather.Kind.SNOW, "no summer snow")
		assert_true(w.roll(Season.Kind.WINTER) != Weather.Kind.STORM, "no winter storms")


func test_rain_clearing_by_day_leaves_a_rainbow() -> void:
	Season.forced = Season.Kind.SUMMER
	var w := Weather.new()
	w.bias = {Weather.Kind.RAIN: 0.0, Weather.Kind.STORM: 0.0, Weather.Kind.FOG: 0.0}
	w.set_kind(Weather.Kind.RAIN, 1.0)
	w.step(2.0, true)
	assert_eq(w.kind, Weather.Kind.CLEAR)
	assert_true(w.has_rainbow(), "rainbow after rain")
	w.step(Weather.RAINBOW_SECONDS + 1.0, true)
	assert_false(w.has_rainbow(), "fades")
	w.set_kind(Weather.Kind.RAIN, 1.0)
	w.step(2.0, false)
	assert_false(w.has_rainbow(), "no rainbow at night")


func test_save_round_trip_and_snow_melts_out_of_season() -> void:
	var w := Weather.new()
	w.set_kind(Weather.Kind.FOG, 100.0)
	var w2 := Weather.new()
	w2.load_dict(w.to_dict())
	assert_eq(w2.kind, Weather.Kind.FOG)
	assert_true(absf(w2.time_left - 100.0) < 0.01)
	Season.forced = Season.Kind.SUMMER
	var w3 := Weather.new()
	w3.load_dict({"kind": int(Weather.Kind.SNOW), "left": 50.0})
	assert_eq(w3.kind, Weather.Kind.CLEAR, "snow melts in summer")


func test_fog_lets_night_animals_out_by_day() -> void:
	var d := CreatureDirector.new()
	d.weather = Weather.new()
	d.night = false
	var owl := Database.creature(&"owl")
	assert_false(d.active_now(owl), "owl sleeps by day")
	d.weather.set_kind(Weather.Kind.FOG)
	assert_true(d.active_now(owl), "owl out in fog")
	d.free()


func test_rainbow_triples_rare_chance() -> void:
	var d := CreatureDirector.new()
	d.weather = Weather.new()
	var s := Database.creature(&"butterfly")
	var plain := 0
	var bow := 0
	d._rng.seed = 1
	for i in 4000:
		plain += 1 if d.roll_rare(s, false) else 0
	d.weather.rainbow_left = 50.0
	d._rng.seed = 1
	for i in 4000:
		bow += 1 if d.roll_rare(s, false) else 0
	assert_true(bow > plain * 2, "rainbow: %d vs %d" % [bow, plain])
	d.free()


func test_seasonal_decor_is_only_buildable_in_its_season() -> void:
	var session: Node = Engine.get_main_loop().root.get_node("GameSession")
	session.new_game()
	var snowman := Database.placeable(&"snowman")
	var arch := Database.placeable(&"flower_arch")
	Season.forced = Season.Kind.WINTER
	assert_true(session.is_unlocked(snowman), "snowman in winter")
	assert_false(session.is_unlocked(arch), "no arch in winter")
	Season.forced = Season.Kind.SPRING
	assert_false(session.is_unlocked(snowman), "no snowman in spring")
	assert_true(session.is_unlocked(arch), "arch in spring")
	Season.forced_holiday = &"halloween"
	assert_true(session.is_unlocked(Database.placeable(&"pumpkin_lantern")))
	Season.forced_holiday = &""
	assert_false(session.is_unlocked(Database.placeable(&"pumpkin_lantern")))
	assert_true(session.is_unlocked(Database.placeable(&"oak")), "ordinary items unaffected")


func test_holiday_gift_day_is_saved() -> void:
	var session: Node = Engine.get_main_loop().root.get_node("GameSession")
	session.new_game()
	session.holiday_gift_day = "2026-12-31"
	var d: Dictionary = session.to_dict()
	session.new_game()
	assert_eq(session.holiday_gift_day, "")
	session.load_dict(d)
	assert_eq(session.holiday_gift_day, "2026-12-31")
