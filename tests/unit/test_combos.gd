extends TestCase
## Secret combinations and the story letters.

const C := Vector2i(28, 28)

var island: IslandState
var objects: ObjectLayer
var terrain: TerrainLayer


func before_each() -> void:
	island = IslandState.create_new(11)
	objects = ObjectLayer.new(island, Database.placeable)
	terrain = TerrainLayer.new(island)
	terrain.objects = objects
	objects.terrain = terrain
	GameSession.new_game()


func after_each() -> void:
	GameSession.new_game()


func _add(id: StringName, cell: Vector2i) -> void:
	var o := PlacedObject.create(objects.next_uid(), id, cell, 0, 0)
	assert_eq(objects.add(o), ObjectLayer.Result.OK, "add %s" % id)


func test_every_combo_names_real_objects_and_has_texts() -> void:
	for c: Dictionary in Combos.LIST:
		for id: StringName in c.needs:
			assert_true(Database.has_placeable(id), "%s needs %s" % [c.id, id])
		var key := String(c.id).to_upper()
		for suffix in ["", "_DESC", "_RIDDLE"]:
			assert_true(TranslationServer.translate(&"COMBO_" + key + suffix) != "COMBO_" + key + suffix, "text %s%s" % [key, suffix])


func test_glow_glade_forms_only_when_close_together() -> void:
	_add(&"glow_mushrooms", C)
	_add(&"stone_lantern", C + Vector2i(2, 0))
	assert_false(Combos.active(objects, terrain).has(&"glow_glade"), "missing mushrooms")
	assert_eq(Combos.missing(Combos.get_combo(&"glow_glade"), objects, terrain), {&"mushrooms": 1})
	_add(&"mushrooms", C + Vector2i(6, 0))
	assert_false(Combos.active(objects, terrain).has(&"glow_glade"), "too far")
	_add(&"mushrooms", C + Vector2i(0, 2))
	assert_true(Combos.active(objects, terrain).has(&"glow_glade"), "formed")


func test_sakura_pond_needs_water() -> void:
	_add(&"cherry_tree", C)
	for x in 3:
		for y in 2:
			terrain.paint(C + Vector2i(1 + x, 1 + y), TerrainLayer.Type.WATER)
	_add(&"lily", C + Vector2i(2, 1))
	assert_true(Combos.active(objects, terrain).has(&"sakura_pond"))


func test_finding_a_combo_pays_once_and_is_saved() -> void:
	var before := GameSession.wallet.amount(&"diamonds")
	GameSession.find_combo(&"wishing_well")
	GameSession.find_combo(&"wishing_well")
	assert_eq(GameSession.wallet.amount(&"diamonds"), before + 2, "paid once")
	assert_eq(GameSession.stat(&"combos"), 1)
	var d := GameSession.to_dict()
	GameSession.new_game()
	GameSession.load_dict(d)
	assert_true(GameSession.combos_found.has(&"wishing_well"))


func test_letters_come_in_order_and_stop_at_the_last() -> void:
	for i in range(1, GameSession.LETTERS + 1):
		assert_eq(GameSession.next_letter(), i)
	assert_eq(GameSession.next_letter(), 0, "no more")
	var d := GameSession.to_dict()
	GameSession.new_game()
	assert_eq(GameSession.letters, 0)
	GameSession.load_dict(d)
	assert_eq(GameSession.letters, GameSession.LETTERS)
	for i in range(1, GameSession.LETTERS + 1):
		assert_true(TranslationServer.translate(&"LETTER_%d" % i) != "LETTER_%d" % i)
