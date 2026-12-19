extends TestCase
## Sky regions (GDD "Остров летит"): unlocks, refusals, residents, director filter.


func before_each() -> void:
	GameSession.new_game()


func test_regions_list() -> void:
	var ids: Array = SkyRegions.LIST.map(func(r: Dictionary) -> StringName: return r.id)
	assert_eq(ids.size(), 5)
	assert_eq(ids[0], SkyRegions.HOME)
	for id: StringName in ids:
		assert_true(SkyRegions.is_valid(id), String(id))
		if id != SkyRegions.HOME:
			assert_eq(SkyRegions.species_of(id).size(), 2, "%s has 2 residents" % id)
	assert_false(SkyRegions.is_valid(&"nowhere"))


func test_refusals() -> void:
	GameSession.island_level = 1
	assert_eq(SkyRegions.refusal(&"cloud_sea", SkyRegions.HOME), &"REGION_LOCKED")
	GameSession.island_level = 5
	assert_eq(SkyRegions.refusal(&"cloud_sea", &"cloud_sea"), &"REGION_HERE")
	assert_eq(SkyRegions.refusal(&"cloud_sea", SkyRegions.HOME), &"REGION_NO_DUST")
	GameSession.wallet.add(&"stardust", SkyRegions.FLY_COST)
	assert_eq(SkyRegions.refusal(&"cloud_sea", SkyRegions.HOME), &"")
	assert_eq(SkyRegions.refusal(&"aurora", SkyRegions.HOME), &"REGION_LOCKED")


func test_species_have_regions() -> void:
	for s in Database.all_creatures():
		if s.region != &"":
			assert_true(SkyRegions.is_valid(s.region), String(s.id))
			assert_true(s.region in SkyRegions.LIST.map(func(r: Dictionary) -> StringName: return r.id))


func test_visit_region_counts_once() -> void:
	GameSession.visit_region(&"cloud_sea")
	GameSession.visit_region(&"cloud_sea")
	GameSession.visit_region(SkyRegions.HOME)
	assert_eq(int(GameSession.stats.get(&"regions", 0)), 1)
	GameSession.visit_region(&"aurora")
	assert_eq(int(GameSession.stats.get(&"regions", 0)), 2)


func test_wanderer_only_in_far_sky() -> void:
	var t := Database.trader(&"sky_wanderer")
	assert_true(t != null)
	assert_eq(t.validate(), PackedStringArray())
	assert_true(t.requires.has("far_sky"))
