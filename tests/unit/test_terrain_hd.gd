extends TestCase
## HD ground: island and terrain images at ArtScale.DENSITY texels per world
## unit, still addressed in world units; seamless chunks; water shader.

const GroundPaletteRef := preload("res://scripts/art/ground_palette.gd")
const T := TerrainLayer.Type


func _big_island() -> IslandState:
	var state := IslandState.create_new(7)
	for py in IslandState.PLOT_GRID.y:
		for px in IslandState.PLOT_GRID.x:
			state.unlock_plot(Vector2i(px, py))
	return state


func test_island_is_hd_but_addressed_in_world_units() -> void:
	var state := _big_island()
	var renderer := IslandRenderer.new()
	var start := Time.get_ticks_msec()
	var result := renderer.render(state)
	var ms := Time.get_ticks_msec() - start
	assert_true(ms < 3000, "64x64 island took %d ms" % ms)
	var rect := state.land_rect()
	assert_eq(result.world_size().x, float(rect.size.x * IslandRenderer.TILE + IslandRenderer.MARGIN * 2))
	assert_eq(result.image.get_width(), int(result.world_size().x) * ArtScale.DENSITY)
	# Every tile centre on the island is land; just outside the rect is not.
	var land_tiles := 0
	for ty in range(rect.position.y, rect.end.y, 5):
		for tx in range(rect.position.x, rect.end.x, 5):
			var tile := Vector2i(tx, ty)
			if state.is_land(tile):
				land_tiles += 1
				var p := tile * IslandRenderer.TILE + Vector2i(8, 8)
				assert_eq(renderer.kind_at(p), IslandRenderer.Kind.LAND, "tile %s" % tile)
				# The texel under that world point is grass coloured, not empty.
				var texel := (p - result.origin) * ArtScale.DENSITY
				assert_eq(result.image.get_pixelv(texel).a8, 255)
	assert_true(land_tiles > 50)
	assert_eq(renderer.kind_at(rect.position * IslandRenderer.TILE - Vector2i(3, 3)), IslandRenderer.Kind.EMPTY)
	# Below the south coast: cliff, then the rocky underside.
	var x := (rect.position.x + rect.size.x / 2) * IslandRenderer.TILE
	var bottom := rect.end.y * IslandRenderer.TILE
	var kinds := {}
	for dy in range(0, 60):
		kinds[renderer.kind_at(Vector2i(x, bottom + dy))] = true
	assert_true(kinds.has(IslandRenderer.Kind.CLIFF) and kinds.has(IslandRenderer.Kind.UNDER), str(kinds))


func test_terrain_chunks_are_hd_and_seamless() -> void:
	var island := IslandState.create_new(3)
	var terrain := TerrainLayer.new(island)
	# A dirt road crossing the border between two chunks, at tile row 28.
	var border := TerrainRenderer.CHUNK * 4          # first tile of chunk x = 4
	for x in range(border - 3, border + 3):
		assert_eq(terrain.paint(Vector2i(x, 28), T.PATH_DIRT), ObjectLayer.Result.OK)
	var land := func(_p: Vector2i) -> bool: return true
	var renderer := TerrainRenderer.new()
	var left := renderer.render_chunk(terrain, Vector2i(3, 3), land)
	var right := renderer.render_chunk(terrain, Vector2i(4, 3), land)
	assert_eq(left.get_size(), Vector2i(TerrainRenderer.CHUNK_TX, TerrainRenderer.CHUNK_TX))
	# Along the road centre both sides of the border are painted.
	var y := 28 * TerrainRenderer.TILE_TX + TerrainRenderer.TILE_TX / 2 - 3 * TerrainRenderer.CHUNK_TX
	for dy in range(-6, 7):
		assert_true(left.get_pixel(TerrainRenderer.CHUNK_TX - 1, y + dy).a8 == 255, "left gap %d" % dy)
		assert_true(right.get_pixel(0, y + dy).a8 == 255, "right gap %d" % dy)
	# The road edge (where it frays into grass) continues across the border:
	# the painted rows on both sides of the seam start within a texel or two.
	var top_left := _first_painted_row(left, TerrainRenderer.CHUNK_TX - 1, y)
	var top_right := _first_painted_row(right, 0, y)
	assert_true(absi(top_left - top_right) <= 3, "edge jumps %d -> %d" % [top_left, top_right])


func _first_painted_row(img: Image, x: int, from_y: int) -> int:
	var row := from_y
	while row > 0 and img.get_pixel(x, row - 1).a8 == 255:
		row -= 1
	return row


func test_fast_classifier_matches_pick() -> void:
	TerrainRenderer.warm_up()
	var configs := [
		[T.NONE, T.PATH_DIRT, T.NONE, T.PATH_DIRT],
		[T.PATH_DIRT, T.PATH_STONE, T.PATH_STONE, T.PATH_WOOD],
		[T.WATER, T.SAND, T.NONE, T.WATER],
		[T.SAND, T.PATH_DIRT, T.WATER, T.NONE],
	]
	var cls := PackedByteArray()
	cls.resize(TerrainRenderer.TILE_TX * TerrainRenderer.TILE_TX)
	for cfg: Array in configs:
		TerrainRenderer._classify_fast(cls, cfg[0], cfg[1], cfg[2], cfg[3], 48, -80)
		var bad := 0
		for ky in TerrainRenderer.TILE_TX:
			for kx in TerrainRenderer.TILE_TX:
				var u := (kx + 0.5) / TerrainRenderer.TILE_TX
				var v := (ky + 0.5) / TerrainRenderer.TILE_TX
				if TerrainRenderer._pick(cfg[0], cfg[1], cfg[2], cfg[3], u, v, 48 + kx, -80 + ky) != cls[ky * TerrainRenderer.TILE_TX + kx]:
					bad += 1
		assert_eq(bad, 0, "config %s" % str(cfg))


func test_only_water_colours_are_animated() -> void:
	# The water shader animates texels with b - r > 0.15: every water band
	# colour, and nothing that sits next to water (bank, foam, sand, grass).
	var shader := load("res://assets/shaders/water.gdshader") as Shader
	assert_true(shader != null and shader.get_mode() == Shader.MODE_CANVAS_ITEM)
	for c: Color in [Palette.WATER, GroundPaletteRef.WATER_MID, Palette.DEEP_WATER, Palette.DARK_WATER, Palette.LIGHT_WATER]:
		assert_true(c.b - c.r > 0.15, "water %s" % c)
	for c: Color in [Palette.WHITE, Palette.SOIL, Palette.SOIL_DARK, GroundPaletteRef.SOIL_LIGHT, Palette.SAND,
			Palette.CREAM, Palette.DEEP_GREEN, Palette.STONE, Palette.STONE_DARK, GroundPaletteRef.STONE_LIGHT]:
		assert_false(c.b - c.r > 0.15, "not water %s" % c)


func test_terrain_view_shows_chunks_at_world_scale() -> void:
	var island := IslandState.create_new(3)
	var terrain := TerrainLayer.new(island)
	var view := TerrainView.new()
	view.setup(terrain, func(_p: Vector2i) -> bool: return true)
	terrain.paint(Vector2i(28, 28), T.WATER)
	view.flush()
	assert_eq(view.chunk_count(), 1)
	var sprite := view.get_child(0) as Sprite2D
	assert_eq(sprite.scale, ArtScale.SPRITE_SCALE)
	assert_eq(sprite.position, Vector2(TerrainRenderer.chunk_of(Vector2i(28, 28)) * TerrainRenderer.CHUNK_PX))
	assert_true(sprite.material is ShaderMaterial)
	view.free()
