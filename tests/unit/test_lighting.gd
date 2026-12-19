extends TestCase
## HD art scale, crisp camera zoom and the sun's path through the day.


func test_world_art_is_twice_as_dense() -> void:
	assert_eq(ArtScale.DENSITY, 2)
	assert_eq(ArtScale.SPRITE_SCALE, Vector2(0.5, 0.5))
	assert_almost_eq(ArtScale.world(64.0), 32.0)


func test_sprites_get_their_normal_maps() -> void:
	var tex := load("res://assets/sprites/objects/oak.png") as Texture2D
	var lit := ArtScale.lit(tex)
	assert_true(lit is CanvasTexture, "oak has oak_n.png next to it")
	assert_eq((lit as CanvasTexture).diffuse_texture, tex)
	assert_true((lit as CanvasTexture).normal_texture != null)
	assert_eq(ArtScale.lit(tex), lit, "cached")


func test_camera_zoom_keeps_texels_on_whole_screen_pixels() -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]:
		var s := CameraRig.ui_scale(size)
		for level: float in CameraRig.ZOOM_LEVELS:
			var texel_px := CameraRig.zoom_for(level, size) * s / ArtScale.DENSITY
			assert_almost_eq(texel_px, roundf(texel_px), 0.0001, "%s at zoom %s" % [size, level])
			assert_true(texel_px >= 1.0)
	# 1920x1080 at zoom 1 shows 30 tiles across: 2 screen px per texel.
	assert_almost_eq(CameraRig.zoom_for(1.0, Vector2i(1920, 1080)), 4.0 / 3.0)


func test_sun_moves_from_left_to_right() -> void:
	var morning := WorldLighting.sun_at(40.0)
	var noon := WorldLighting.sun_at(330.0)
	var evening := WorldLighting.sun_at(620.0)
	assert_true(float(morning.lean) > 0.5, "morning sun on the left")
	assert_true(absf(float(noon.lean)) < 0.05, "noon sun overhead")
	assert_true(float(evening.lean) < -0.5, "evening sun on the right")
	assert_true(float(noon.length) < float(morning.length), "short noon shadows")
	assert_true(float(noon.length) < float(evening.length))
	assert_true(float(evening.rays) > float(noon.rays), "sunbeams at dusk")


func test_night_is_moonlit_and_dim() -> void:
	var night := WorldLighting.sun_at(800.0)
	var noon := WorldLighting.sun_at(330.0)
	assert_true(float(night.energy) < float(noon.energy))
	assert_true(float(night.strength) < float(noon.strength), "faint moon shadows")
	assert_eq(float(night.rays), 0.0)
	assert_eq(Color(night.color), WorldLighting.COLOR_MOON)


func test_sun_fades_smoothly_at_sunrise_and_nightfall() -> void:
	var start: float = DayNightCycle.PHASE_STARTS[DayNightCycle.Phase.NIGHT]
	var prev := WorldLighting.sun_at(0.0)
	for i in range(1, 97):
		var t := i * 10.0
		var cur := WorldLighting.sun_at(t)
		assert_true(absf(float(cur.energy) - float(prev.energy)) < 0.08, "no jump at %s s" % t)
		prev = cur
	assert_almost_eq(float(WorldLighting.sun_at(start - 0.01).energy), 0.0, 0.01)


func test_house_windows_light_up_at_night() -> void:
	var db: Node = Engine.get_main_loop().root.get_node("Database")
	var house: PlaceableData = db.placeable(&"house")
	var lantern: PlaceableData = db.placeable(&"lantern")
	assert_true(ObjectsView.window_glow_of(house) != null, "the house has lit panes")
	assert_eq(ObjectsView.window_glow_of(lantern), null, "no windows, no panes")
	var layer := ObjectLayer.new(IslandState.create_new(1234), db.placeable)
	var parent := Node2D.new()
	var view := ObjectsView.new(layer, parent, db.placeable)
	assert_eq(layer.add(PlacedObject.create(layer.next_uid(), &"house", Vector2i(28, 28), 0, 0)), ObjectLayer.Result.OK)
	var glow := parent.find_child("WindowGlow", true, false) as Sprite2D
	assert_true(glow != null, "panes are added with the house")
	assert_false(glow.visible, "dark by day")
	view.set_night(true)
	assert_true(glow.visible, "lit at night")
	parent.free()
