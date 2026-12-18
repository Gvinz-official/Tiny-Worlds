extends TestCase
## Milestone 10: notice board orders, achievements, passive / offline income.

var fake_now := 1_000_000.0


func before_each() -> void:
	fake_now = 1_000_000.0
	GameSession.clock = func() -> float: return fake_now
	GameSession.new_game()


func after_each() -> void:
	GameSession.clock = Callable()
	GameSession.new_game()


func _template(id: StringName) -> QuestData:
	for q in Database.quests():
		if q.id == id:
			return q
	return null


func test_data_is_valid() -> void:
	assert_true(Database.quests().size() >= 10, "enough order templates")
	var at_one := 0
	for q in Database.quests():
		assert_true(q.validate().is_empty(), String(q.id))
		if q.kind == &"deliver":
			assert_true(Database.item(q.target) != null, "%s asks for a real item" % q.id)
		if q.min_level == 1:
			at_one += 1
	assert_true(at_one >= QuestBoard.SLOTS, "level 1 can fill the board")
	var list := Database.achievements()
	assert_true(list.size() >= 35, "~35 achievements: %d" % list.size())
	var secret := 0
	var diamonds := 0
	var ids := {}
	for a in list:
		assert_false(ids.has(a.id), "unique %s" % a.id)
		ids[a.id] = true
		secret += 1 if a.secret else 0
		diamonds += a.diamonds
	assert_true(secret >= 6, "secret achievements: %d" % secret)
	assert_true(diamonds >= 30, "achievements are the main diamond source: %d" % diamonds)


func test_new_board_has_three_different_orders() -> void:
	var board := GameSession.quests
	var seen := {}
	for s in board.slots:
		assert_false(s.is_empty(), "filled")
		assert_false(seen.has(s["id"]), "no duplicates")
		seen[s["id"]] = true
		assert_true(_template(s["id"]).min_level <= GameSession.island_level, "fits the level")
		assert_true(int(s["leaves"]) > 0, "pays")
	var left := board.seconds_left(fake_now)
	assert_true(left >= QuestBoard.REFRESH_MIN and left <= QuestBoard.REFRESH_MAX, "refresh in 10-15 min: %f" % left)


func test_deliver_order_takes_items_and_pays_more_than_selling() -> void:
	var board := GameSession.quests
	var q := board.make(_template(&"q_petals"), false)
	board.slots[0] = q
	var amount := int(q["amount"])
	GameSession.inventory.add(&"petals", amount - 1)
	assert_false(board.is_ready(0), "one short")
	assert_eq(GameSession.complete_quest(0), [], "not handed in")
	GameSession.inventory.add(&"petals", 3)
	assert_true(board.is_ready(0))
	var before := GameSession.wallet.amount(&"leaves")
	var rewards := GameSession.complete_quest(0)
	assert_eq(GameSession.inventory.count(&"petals"), 2, "items taken")
	var sell := amount * Database.item(&"petals").sell_price
	assert_true(GameSession.wallet.amount(&"leaves") - before > sell, "pays more than selling")
	assert_eq(rewards[0]["reward"], &"leaves")
	assert_true(board.slots[0].is_empty(), "slot waits for refresh")
	assert_eq(GameSession.stat(&"quests_done"), 1)


func test_stat_order_counts_only_after_posting() -> void:
	var board := GameSession.quests
	GameSession.count(&"petted", 5)
	board.slots[1] = board.make(_template(&"q_pet"), false)
	var need := int(board.slots[1]["amount"])
	assert_eq(board.progress(1), 0, "earlier pets don't count")
	GameSession.count(&"petted", need)
	assert_true(board.is_ready(1))
	assert_false(GameSession.complete_quest(1).is_empty())


func test_rare_orders_pay_more() -> void:
	var board := GameSession.quests
	board.rng.seed = 3
	var normal := board.make(_template(&"q_harvest"), false)
	board.rng.seed = 3
	var rare := board.make(_template(&"q_harvest"), true)
	assert_true(rare["rare"])
	assert_true(int(rare["amount"]) > int(normal["amount"]))
	assert_true(int(rare["leaves"]) > int(normal["leaves"]) * 2, "rare pays much more")
	assert_true(int(rare["stardust"]) > 0, "rare gives stardust")


func test_skip_replace_and_refresh() -> void:
	var board := GameSession.quests
	var first: StringName = board.slots[0]["id"]
	assert_eq(board.replace_price(), 0, "first replacement is free")
	assert_true(GameSession.replace_quest(0))
	assert_false(board.slots[0].is_empty())
	assert_true(board.slots[0]["id"] != first, "a different order")
	assert_eq(board.replace_price(), QuestBoard.REPLACE_PRICE)
	var leaves := GameSession.wallet.amount(&"leaves")
	assert_true(GameSession.replace_quest(0))
	assert_eq(GameSession.wallet.amount(&"leaves"), leaves - QuestBoard.REPLACE_PRICE, "paid")
	GameSession.wallet.spend({&"leaves": GameSession.wallet.amount(&"leaves")})
	assert_false(GameSession.replace_quest(0), "can't pay")
	board.skip(2)
	assert_true(board.slots[2].is_empty())
	var kept: Dictionary = board.slots[1]
	assert_false(board.update(fake_now + 60.0), "not due yet")
	fake_now += QuestBoard.REFRESH_MAX + 1.0
	assert_true(board.update(fake_now), "due")
	assert_false(board.slots[2].is_empty(), "empty slot refilled")
	assert_eq(board.slots[1], kept, "unfinished orders stay")
	assert_eq(board.replace_price(), 0, "free replacement is back")


func test_clock_turned_back_does_not_freeze_the_board() -> void:
	var board := GameSession.quests
	fake_now -= 100000.0
	board.update(fake_now)
	assert_true(board.seconds_left(fake_now) <= QuestBoard.REFRESH_MAX, "at most one interval away")


func test_board_save_roundtrip_drops_bad_entries() -> void:
	var board := GameSession.quests
	var saved := board.to_dict()
	var copy := QuestBoard.new()
	copy.templates = Database.quests()
	copy.load_dict(saved)
	for i in QuestBoard.SLOTS:
		assert_eq(copy.slots[i]["id"], board.slots[i]["id"])
		assert_eq(int(copy.slots[i]["amount"]), int(board.slots[i]["amount"]))
	assert_eq(copy.next_refresh, board.next_refresh)
	copy.load_dict({"slots": [{"id": "no_such_quest", "amount": 3}, "junk", {"id": "q_pet", "amount": -2}]})
	for s in copy.slots:
		assert_true(s.is_empty(), "invalid entries dropped")


func test_achievements_reward_once_and_survive_saving() -> void:
	var diamonds := GameSession.wallet.amount(&"diamonds")
	var earned: Array[StringName] = []
	GameSession.achievement_earned.connect(func(a: AchievementData) -> void: earned.append(a.id))
	var top := Database.achievement(&"cleared_150")
	GameSession.count(&"cleared", 150)
	assert_true(earned.has(&"cleared_10") and earned.has(&"cleared_50") and earned.has(&"cleared_150"), "all steps at once")
	assert_eq(GameSession.wallet.amount(&"diamonds"), diamonds + top.diamonds, "cleared_150 gives diamonds")
	assert_true(top.diamonds > 0)
	GameSession.count(&"cleared", 1)
	assert_eq(GameSession.wallet.amount(&"diamonds"), diamonds + top.diamonds, "only once")
	var data := GameSession.to_dict()
	GameSession.new_game()
	assert_false(GameSession.achievements.is_earned(&"cleared_150"))
	GameSession.load_dict(data)
	assert_true(GameSession.achievements.is_earned(&"cleared_150"))
	assert_eq(GameSession.stat(&"cleared"), 151)
	assert_eq(GameSession.wallet.amount(&"diamonds"), diamonds + top.diamonds, "loading grants nothing twice")


func test_derived_stats_feed_achievements() -> void:
	GameSession.discover(&"butterfly")
	assert_true(GameSession.achievements.is_earned(&"species_1"))
	assert_eq(GameSession.stat(&"level"), 1)
	GameSession.harmony_parts = {"biome_list": [&"meadow", &"garden", &"woods"]}
	GameSession.check_achievements()
	assert_true(GameSession.achievements.is_earned(&"biomes_3"))


func test_secret_triggers() -> void:
	GameSession.grant([{"reward": &"dev_hat", "amount": 1}])
	assert_true(GameSession.achievements.is_earned(&"secret_dev"))
	GameSession.wallet.add(&"diamonds", 1)
	GameSession.reveal(&"frog")
	assert_true(GameSession.achievements.is_earned(&"secret_bulb"))


func test_income_rate_grows() -> void:
	var start := Income.rate_per_hour(0, 1)
	assert_true(start > 0)
	assert_true(Income.rate_per_hour(200, 4) > start * 3, "Harmony and level raise it")


func test_offline_seconds_guards_the_clock() -> void:
	assert_eq(Income.offline_seconds(0.0, 5000.0), 0.0, "no mark - nothing")
	assert_eq(Income.offline_seconds(5000.0, 4000.0), -1.0, "clock went back")
	assert_eq(Income.offline_seconds(5000.0, 5030.0), 0.0, "short break")
	assert_eq(Income.offline_seconds(5000.0, 5000.0 + 7200.0), 7200.0)
	assert_eq(Income.offline_seconds(5000.0, 5000.0 + 999999.0), Income.OFFLINE_CAP, "4 hours at most")


func test_offline_income_on_load() -> void:
	var data := GameSession.to_dict()
	fake_now += 3.0 * 3600.0
	GameSession.load_dict(data)
	assert_true(absf(GameSession.offline_pending - 3.0 * 3600.0) < 1.0)
	GameSession.harmony = 100
	var before := GameSession.wallet.amount(&"leaves")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var got := GameSession.collect_offline(rng)
	var expected := floori(Income.rate_per_hour(100, 1) * 3.0)
	assert_eq(GameSession.wallet.amount(&"leaves") - before, expected, "leaves for 3 hours")
	assert_true((got["rewards"] as Array).size() >= 2, "plus gathered items")
	assert_true(GameSession.collect_offline(rng).is_empty(), "only once")
	assert_true(GameSession.achievements.is_earned(&"secret_return"))
	# Clock turned back: nothing.
	data = GameSession.to_dict()
	fake_now -= 10.0 * 3600.0
	GameSession.load_dict(data)
	assert_true(GameSession.collect_offline(rng).is_empty(), "clock turned back gives nothing")
