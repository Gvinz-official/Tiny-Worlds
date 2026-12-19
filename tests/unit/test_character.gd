extends TestCase


func test_appearance_roundtrip() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var a := CharacterAppearance.random(rng)
	var b := CharacterAppearance.from_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
	assert_eq(b.to_dict(), a.to_dict())


func test_appearance_rejects_unknown_values() -> void:
	var a := CharacterAppearance.from_dict({"gender": "x", "skin": 3, "hair_style": "mohawk", "outfit_color": "rose"})
	var d := CharacterAppearance.new()
	assert_eq(a.gender, d.gender)
	assert_eq(a.skin, d.skin)
	assert_eq(a.hair_style, d.hair_style)
	assert_eq(a.outfit_color, "rose", "valid values are kept")


func test_every_style_has_sheets_with_expected_layout() -> void:
	var size := Vector2i(CharacterVisual.FRAME_SIZE.x * CharacterVisual.COLUMNS,
		CharacterVisual.FRAME_SIZE.y * CharacterVisual.DIR_ROWS * CharacterVisual.ANIM_INDEX.size())
	var files: Array[String] = []
	for g in CharacterAppearance.GENDERS:
		files.append("body_%s.png" % g)
	for o in CharacterAppearance.OUTFIT_STYLES:
		for g in CharacterAppearance.GENDERS:
			files.append("outfit_%s_%s.png" % [o, g])
	for h in CharacterAppearance.HAIR_STYLES:
		files.append("hair_%s_front.png" % h)
		files.append("hair_%s_back.png" % h)
	for f in files:
		var tex := load(CharacterVisual.SPRITE_DIR + f) as Texture2D
		assert_true(tex != null, "missing %s" % f)
		if tex:
			assert_eq(Vector2i(tex.get_size()), size, f)


func test_every_ramp_has_four_tones() -> void:
	for group: String in Palette.RAMPS:
		var ramps: Dictionary = Palette.RAMPS[group]
		for name: String in ramps:
			var ramp: Array = ramps[name]
			assert_eq(ramp.size(), 4, "%s/%s" % [group, name])


func test_facing_rules() -> void:
	var F := CharacterVisual.Facing
	assert_eq(Player.facing_for(Vector2.ZERO, F.UP), F.UP, "no input keeps facing")
	assert_eq(Player.facing_for(Vector2(1, 0.2), F.DOWN), F.RIGHT)
	assert_eq(Player.facing_for(Vector2(-0.1, 1), F.UP), F.DOWN)
	var diag := Vector2(1, 1).normalized()
	assert_eq(Player.facing_for(diag, F.DOWN), F.DOWN, "diagonal keeps matching axis")
	assert_eq(Player.facing_for(diag, F.LEFT), F.RIGHT, "diagonal with no match picks horizontal")


func _make_player() -> Player:
	var player: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	return player


func test_player_moves_and_animates() -> void:
	var player := _make_player()
	player.place_at(Vector2(100, 100))
	for i in 60:
		player.step(Vector2.RIGHT, false, 1.0 / 60.0)
	assert_true(player.position.x > 140 and player.position.x < 160, "walked ~55px, at %s" % player.position)
	assert_eq(player.current_anim(), &"walk")
	for i in 30:
		player.step(Vector2.ZERO, false, 1.0 / 60.0)
	assert_eq(player.current_anim(), &"idle")
	player.free()


func test_running_is_faster() -> void:
	var walker := _make_player()
	var runner := _make_player()
	for i in 60:
		walker.step(Vector2.DOWN, false, 1.0 / 60.0)
		runner.step(Vector2.DOWN, true, 1.0 / 60.0)
	assert_true(runner.position.y > walker.position.y + 30)
	assert_eq(runner.current_anim(), &"run")
	walker.free()
	runner.free()


func test_player_slides_along_blocked_axis() -> void:
	var player := _make_player()
	player.place_at(Vector2(0, 0))
	player.walkable = func(p: Vector2) -> bool: return p.x <= 10.0
	for i in 120:
		player.step(Vector2(1, 1).normalized(), false, 1.0 / 60.0)
	assert_true(player.position.x <= 10.0, "stopped at wall, x=%s" % player.position.x)
	assert_true(player.position.y > 50.0, "kept sliding down, y=%s" % player.position.y)
	player.free()


func test_working_plays_action_and_stops_movement() -> void:
	var player := _make_player()
	player.working = true
	player.step(Vector2.ZERO, false, 0.1)
	assert_eq(player.current_anim(), &"action")
	assert_true(player.current_frame() < CharacterVisual.frame_count(&"action"))
	player.working = false
	player.step(Vector2.RIGHT, false, 0.1)
	assert_eq(player.current_anim(), &"walk")
	player.face_toward(player.position + Vector2(0, -20))
	assert_eq(player.facing, CharacterVisual.Facing.UP)
	assert_eq(player.front_point(10), player.position + Vector2(0, -10))
	player.free()
