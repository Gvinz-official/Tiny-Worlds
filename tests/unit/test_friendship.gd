extends TestCase
## Friendship levels with each species, their gifts, and names.

var session: Node


func before_each() -> void:
	session = Engine.get_main_loop().root.get_node("GameSession")
	session.new_game()


func test_levels_follow_the_steps() -> void:
	assert_eq(session.friend_level_of(0), 1)
	assert_eq(session.friend_level_of(4), 1)
	assert_eq(session.friend_level_of(5), 2)
	assert_eq(session.friend_level_of(30), 4)
	assert_eq(session.friend_level_of(999), 5)
	assert_eq(session.friend_points_to_next(&"rabbit"), 5)


func test_each_level_gift_comes_once() -> void:
	var seen: Array = []
	var on_up := func(_id: StringName, lvl: int, _r: Array) -> void: seen.append(lvl)
	session.friend_level_up.connect(on_up)
	var dust: int = session.wallet.amount(&"stardust")
	session.add_friendship(&"rabbit", 20)          # jumps past levels 2 and 3
	assert_eq(seen, [2, 3])
	assert_eq(session.wallet.amount(&"stardust"), dust + 8, "level 3 gift")
	session.add_friendship(&"rabbit", 1)
	assert_eq(seen, [2, 3], "no repeat gifts")
	assert_eq(session.stat(&"friends_3"), 1)
	var gems: int = session.wallet.amount(&"diamonds")
	session.add_friendship(&"rabbit", 100)
	assert_eq(seen, [2, 3, 4, 5])
	assert_true(session.wallet.amount(&"diamonds") >= gems + 1, "best friends give a diamond")
	assert_eq(session.stat(&"best_friends"), 1)
	assert_eq(session.friend_points_to_next(&"rabbit"), 0)
	session.friend_level_up.disconnect(on_up)


func test_names_are_cleaned_and_saved() -> void:
	assert_eq(Creature.clean_name("  Пушок  "), "Пушок")
	assert_eq(Creature.clean_name("a\tb\nc"), "abc")
	assert_eq(Creature.clean_name("x".repeat(40)).length(), Creature.NAME_MAX)
	var c := Creature.new()
	c.data = Database.creature(&"rabbit")
	c.nickname = "Пушок"
	assert_eq(c.display_name(), "Пушок")
	assert_eq(c.to_dict().get("name"), "Пушок")
	c.nickname = ""
	assert_false(c.to_dict().has("name"))
	c.free()
