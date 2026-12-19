extends TestCase
## Several islands in one save: travel, founding, stars, shared unlocks.

var session: Node


func before_each() -> void:
	session = Engine.get_main_loop().root.get_node("GameSession")
	session.new_game()


func _save(name: String, wallet_leaves: int) -> Dictionary:
	return {
		"island": {"seed": 1, "plots": []}, "terrain": [["t", name]], "objects": [],
		"player": {"appearance": {"look": name}, "x": 1.0, "y": 2.0},
		"time": {"day": 3}, "playtime": 10.0, "creatures": [name],
		"session": {"wallet": {"leaves": wallet_leaves}, "level": 7},
	}


func test_an_old_save_is_one_island() -> void:
	var a := Archipelago.of(_save("a", 0))
	assert_eq(Archipelago.count(a), 1)
	assert_eq(a["current"], 0)
	assert_eq(Archipelago.found_price(a), 1500)


func test_founding_packs_the_old_island_and_starts_a_new_one() -> void:
	var meta := {"level": 7, "plot_tokens": 0, "plots_bought": 2, "name": "Первый"}
	var next := Archipelago.found(_save("a", 500), "Второй", meta)
	assert_false(next.has("island"), "a new island is built on load")
	assert_true(next.has("session"), "the shared session travels along")
	assert_eq(next["island_meta"]["name"], "Второй")
	assert_eq(next["island_meta"]["level"], 1)
	assert_eq(next["player"]["appearance"], {"look": "a"}, "same look on the new island")
	var arch := Archipelago.of(next)
	assert_eq(Archipelago.count(arch), 2)
	assert_eq(arch["current"], 1)
	var first: Dictionary = arch["islands"][0]
	assert_eq(first["meta"]["name"], "Первый")
	assert_eq(first["data"]["creatures"], ["a"], "the first island is kept whole")
	assert_false(first["data"].has("session"), "but not the shared session")


func test_travelling_back_restores_the_island_and_keeps_the_wallet() -> void:
	var meta_a := {"level": 7, "name": "A"}
	var on_b := Archipelago.found(_save("a", 500), "B", meta_a)
	# play on B: it gets an island and the wallet changes
	on_b["island"] = {"seed": 2, "plots": []}
	on_b["creatures"] = ["b"]
	on_b["session"] = {"wallet": {"leaves": 900}, "level": 2}
	var back := Archipelago.travel(on_b, 0, {"level": 2, "name": "B"})
	assert_eq(back["creatures"], ["a"])
	assert_eq(back["terrain"], [["t", "a"]])
	assert_eq(back["session"]["wallet"]["leaves"], 900, "the wallet is shared")
	assert_eq(back["island_meta"]["level"], 7)
	var arch := Archipelago.of(back)
	assert_eq(arch["current"], 0)
	assert_eq(arch["islands"][1]["data"]["creatures"], ["b"])
	var names := Archipelago.summaries(arch, {"level": 7, "name": "A"}).map(func(d: Dictionary) -> String: return d["name"])
	assert_eq(names, ["A", "B"])


func test_stars_count_islands_at_the_top() -> void:
	var arch := {"current": 0, "islands": [{"meta": {}, "data": {}}, {"meta": {"level": 10}, "data": {}}, {"meta": {"level": 4}, "data": {}}]}
	assert_eq(Archipelago.stars(arch, 10, 10), 2)
	assert_eq(Archipelago.stars(arch, 9, 10), 1)


func test_a_new_island_keeps_unlocks_but_starts_at_level_one() -> void:
	session.island_level = 8
	session.best_level = 8
	session.apply_island_meta({"level": 1, "plot_tokens": 1, "name": "Новый"})
	assert_eq(session.island_level, 1)
	assert_eq(session.unlock_level(), 8, "what was found stays open")
	assert_true(session.has_tool(&"pickaxe") or session.level_of_tool(&"pickaxe") > 8)
	var house := Database.placeable(&"house")
	assert_true(session.is_unlocked(house), "the house stays in the catalog")
	session.archipelago_stars = 2
	assert_true(absf(session.income_bonus() - 1.2) < 0.001)
	var saved: Dictionary = session.to_dict()
	session.new_game()
	session.load_dict(saved)
	assert_eq(session.best_level, 8, "best level is saved")
