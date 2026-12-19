extends TestCase
## Milestone 12: appearance options, hats, the editor, key rebinding.


func after_each() -> void:
	Settings.reset_keys()
	GameSession.new_game()


func test_new_styles_and_hats_exist() -> void:
	for g in CharacterAppearance.GENDERS:
		assert_true(ResourceLoader.exists(CharacterVisual.SPRITE_DIR + "body_%s.png" % g), g)
	for h in CharacterAppearance.HAIR_STYLES:
		assert_true(ResourceLoader.exists(CharacterVisual.SPRITE_DIR + "hair_%s_front.png" % h), h)
		assert_true(ResourceLoader.exists(CharacterVisual.SPRITE_DIR + "hair_%s_back.png" % h), h)
	for o in CharacterAppearance.OUTFIT_STYLES:
		for g in CharacterAppearance.GENDERS:
			assert_true(ResourceLoader.exists(CharacterVisual.SPRITE_DIR + "outfit_%s_%s.png" % [o, g]), o + g)
	for hat in CharacterAppearance.HATS:
		assert_true(ResourceLoader.exists(CharacterVisual.SPRITE_DIR + "hat_%s.png" % hat), hat)
	assert_eq(CharacterAppearance.HAIR_STYLES.size(), 6)
	assert_eq(CharacterAppearance.OUTFIT_STYLES.size(), 4)


func test_every_hat_can_be_got() -> void:
	for hat in CharacterAppearance.HATS:
		var item_for := false
		for item in Database.all_items():
			if String(item.hat) == hat:
				item_for = true
		assert_true(item_for, "an item gives %s" % hat)
	var tailor := Database.trader(&"tailor")
	assert_true(tailor != null, "the tailor sells hats")
	for o in tailor.offers:
		assert_true(Database.item(o.item).hat != &"", "%s is a hat" % o.item)


func test_hat_saves_and_bad_values_are_dropped() -> void:
	var a := CharacterAppearance.new()
	a.hat = "wizard"
	a.outfit_style = "hoodie"
	a.hair_style = "curly"
	var back := CharacterAppearance.from_dict(a.to_dict())
	assert_eq(back.hat, "wizard")
	assert_eq(back.outfit_style, "hoodie")
	assert_eq(back.hair_style, "curly")
	var bad := CharacterAppearance.from_dict({"hat": "crown_of_cheating", "outfit_style": 3})
	assert_eq(bad.hat, "", "unknown hat: bare head")
	assert_eq(bad.outfit_style, "dress")


func test_owning_hats() -> void:
	assert_false(GameSession.owns_hat("straw"))
	GameSession.inventory.add(&"hat_straw", 1)
	assert_true(GameSession.owns_hat("straw"))
	GameSession.inventory.add(&"dev_hat", 1)
	assert_true(GameSession.owns_hat("dev_cap"), "the secret dev hat is wearable")


func test_editor_steps_and_wardrobe_hats() -> void:
	var editor := CharacterEditor.new()
	Engine.get_main_loop().root.add_child(editor)
	editor.open(CharacterEditor.Mode.NEW)
	var start := editor.look.hair_style
	editor.step(&"hair_style", 1)
	assert_true(editor.look.hair_style != start, "the arrow changes the style")
	for i in CharacterAppearance.HAIR_STYLES.size() - 1:
		editor.step(&"hair_style", 1)
	assert_eq(editor.look.hair_style, start, "wraps around")
	editor.step(&"skin", -1)
	assert_true(CharacterAppearance.ramp_names("skin").has(editor.look.skin))
	assert_eq(editor.island_name(), String(TranslationServer.translate(&"EDITOR_NAME_DEFAULT")), "default name")
	editor.close()
	editor.hat_allowed = GameSession.owns_hat
	assert_eq(editor.choices(&"hat"), ["" as String], "no hats owned: bare head only")
	GameSession.inventory.add(&"hat_bow", 1)
	assert_eq(editor.choices(&"hat"), ["", "bow"] as Array[String])
	var worn := CharacterAppearance.new()
	worn.hat = "wizard"
	editor.open(CharacterEditor.Mode.WARDROBE, worn)
	assert_eq(editor.look.hat, "", "a hat not owned comes off")
	editor.close()
	editor.free()


func test_rebinding_swaps_and_resets() -> void:
	var e_key := Settings.key_for(&"interact")
	var b_key := Settings.key_for(&"toggle_build_mode")
	assert_eq(e_key, KEY_E)
	assert_eq(Settings.rebind(&"interact", KEY_F), &"")
	assert_eq(Settings.key_for(&"interact"), KEY_F)
	assert_true(_has_key(&"interact", KEY_F), "the InputMap follows")
	assert_false(_has_key(&"interact", KEY_E))
	assert_eq(Settings.rebind(&"interact", b_key), &"toggle_build_mode", "taken key swaps")
	assert_eq(Settings.key_for(&"toggle_build_mode"), KEY_F)
	Settings.rebind(&"move_left", KEY_J)
	assert_eq(Settings.key_for(&"quests"), KEY_A, "J was the board's: it gets A")
	assert_true(_has_key(&"cam_left", KEY_J), "the build camera moves with it")
	assert_true(_has_key(&"move_left", KEY_LEFT), "arrows stay")
	Settings.reset_keys()
	assert_eq(Settings.key_for(&"interact"), KEY_E)
	assert_true(_has_key(&"interact", KEY_E))
	assert_true(_has_key(&"cam_left", KEY_A))


func test_rebinding_is_saved() -> void:
	var path := "user://test_keys.cfg"
	Settings.rebind(&"run", KEY_CTRL)
	assert_true(Settings.save_to(path))
	Settings.reset_keys()
	assert_true(Settings.load_from(path))
	assert_eq(Settings.key_for(&"run"), KEY_CTRL)
	Settings.load_from("user://no_such_file.cfg")
	assert_eq(Settings.key_for(&"run"), KEY_SHIFT, "defaults without a file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _has_key(action: StringName, code: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and int((e as InputEventKey).physical_keycode) == code:
			return true
	return false
