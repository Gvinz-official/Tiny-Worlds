extends TestCase

const R := ObjectLayer.Result
const W := TerrainLayer.Type.WATER
const DIRT := TerrainLayer.Type.PATH_DIRT
const NONE := TerrainLayer.Type.NONE
const CENTRE := Vector2i(28, 28)
const GroundPaletteRef := preload("res://scripts/art/ground_palette.gd")

var island: IslandState
var layer: ObjectLayer
var terrain: TerrainLayer
var history: CommandHistory


func before_each() -> void:
	island = IslandState.create_new(77)
	layer = ObjectLayer.new(island, Database.placeable)
	terrain = TerrainLayer.new(island)
	terrain.objects = layer
	layer.terrain = terrain
	history = CommandHistory.new()


func _add(id: StringName, cell: Vector2i) -> R:
	return layer.add(PlacedObject.create(layer.next_uid(), id, cell, 0, 0))


func test_paint_rules() -> void:
	assert_eq(terrain.paint(CENTRE, W), R.OK)
	assert_eq(terrain.paint(CENTRE, W), R.NOTHING_TO_DO)
	assert_eq(terrain.paint(Vector2i(1, 1), W), R.NOT_LAND, "off the island")
	assert_eq(_add(&"oak", CENTRE + Vector2i.RIGHT), R.OK)
	assert_eq(terrain.paint(CENTRE + Vector2i.RIGHT, W), R.OCCUPIED, "no water under a tree")
	assert_eq(terrain.paint(CENTRE + Vector2i.RIGHT, DIRT), R.OK, "paths may run under objects")


func test_objects_respect_surface() -> void:
	terrain.paint(CENTRE, W)
	assert_eq(_add(&"rock", CENTRE), R.ON_WATER)
	assert_eq(_add(&"lily", CENTRE + Vector2i.DOWN), R.NEEDS_WATER)
	assert_eq(_add(&"lily", CENTRE), R.OK)
	assert_eq(terrain.paint(CENTRE, NONE), R.OCCUPIED, "a lily keeps its water")


func test_player_blocks_water() -> void:
	terrain.player_cells = func() -> Array[Vector2i]: return [CENTRE]
	assert_eq(terrain.paint(CENTRE, W), R.PLAYER_IN_WAY)
	assert_eq(terrain.paint(CENTRE, DIRT), R.OK, "paths are fine under the player")


func test_stroke_is_one_undo_step() -> void:
	var brush := TerrainBrushData.new()
	brush.terrain_type = W
	var stroke := TerrainStroke.new(terrain, brush)
	for x in 4:
		assert_eq(stroke.paint(CENTRE + Vector2i(x, 0)), R.OK)
	history.push_applied(stroke.to_command())
	assert_eq(terrain.count(W), 4)
	assert_eq(history.undo(layer), R.OK)
	assert_eq(terrain.count(W), 0)
	assert_eq(history.redo(layer), R.OK)
	assert_eq(terrain.count(W), 4)


func test_pond_stamp_is_all_or_nothing() -> void:
	var pond := TerrainBrushData.new()
	pond.terrain_type = W
	pond.size = 3
	assert_eq(pond.cells_at(CENTRE).size(), 9)
	_add(&"rock", CENTRE + Vector2i(1, 1))
	var stroke := TerrainStroke.new(terrain, pond)
	assert_eq(stroke.paint(CENTRE), R.OCCUPIED)
	assert_eq(terrain.count(W), 0, "nothing painted when one tile fails")
	assert_eq(stroke.paint(CENTRE + Vector2i(-4, 0)), R.OK)
	assert_eq(terrain.count(W), 9)


func test_save_roundtrip_skips_bad_entries() -> void:
	terrain.paint(CENTRE, W)
	terrain.paint(CENTRE + Vector2i.RIGHT, DIRT)
	var data := JSON.parse_string(JSON.stringify(terrain.to_array())) as Array
	data.append([1, 1, 1])        # off-island
	data.append("junk")
	data.append([CENTRE.x, CENTRE.y + 1, 99])
	var copy := TerrainLayer.new(island)
	assert_eq(copy.load_array(data), 3)
	assert_eq(copy.cells(), terrain.cells())


func test_brushes_load_in_order() -> void:
	var brushes := Database.terrain_brushes()
	assert_eq(brushes.size(), 8)
	assert_eq(brushes[0].id, &"water")
	assert_eq(brushes.back().id, &"eraser")


func test_renderer_draws_pond_and_skips_empty_chunks() -> void:
	var renderer := TerrainRenderer.new()
	var land := func(_p: Vector2i) -> bool: return true
	assert_true(renderer.render_chunk(terrain, TerrainRenderer.chunk_of(CENTRE), land) == null)
	for y in 3:
		for x in 3:
			terrain.paint(CENTRE + Vector2i(x, y), W)
	var image := renderer.render_chunk(terrain, TerrainRenderer.chunk_of(CENTRE), land)
	assert_true(image != null)
	# Middle of the pond is open water (no foam or bank).
	assert_eq(image.get_size(), Vector2i(TerrainRenderer.CHUNK_TX, TerrainRenderer.CHUNK_TX))
	var local := ((CENTRE + Vector2i(1, 1)) * TerrainRenderer.TILE + Vector2i(8, 8) \
		- TerrainRenderer.chunk_of(CENTRE) * TerrainRenderer.CHUNK_PX) * ArtScale.DENSITY
	var mid := image.get_pixelv(local)
	assert_true(mid.is_equal_approx(Palette.WATER) or mid.is_equal_approx(GroundPaletteRef.WATER_MID), str(mid))
	var allowed: Array[Color] = []
	for script: GDScript in [Palette.new().get_script(), GroundPaletteRef]:
		for c: Variant in script.get_script_constant_map().values():
			if c is Color:
				allowed.append(c)
	for y in image.get_height():
		for x in image.get_width():
			var px := image.get_pixel(x, y)
			if px.a > 0.0:
				assert_true(allowed.any(func(a: Color) -> bool: return a.is_equal_approx(px)), "off-palette %s" % px)
				return


func test_different_paths_join_without_gaps() -> void:
	var renderer := TerrainRenderer.new()
	var land := func(_p: Vector2i) -> bool: return true
	var cell := Vector2i(24, 28)      # left edge of a chunk, room to the right
	terrain.paint(cell, DIRT)
	terrain.paint(cell + Vector2i.RIGHT, TerrainLayer.Type.PATH_STONE)
	terrain.paint(cell + Vector2i(2, 0), TerrainLayer.Type.PATH_WOOD)
	var image := renderer.render_chunk(terrain, TerrainRenderer.chunk_of(cell), land)
	var chunk_px := TerrainRenderer.chunk_of(cell) * TerrainRenderer.CHUNK_TX
	var tile := TerrainRenderer.TILE_TX
	# Along the middle of the road, from the dirt centre to the plank centre,
	# every texel is painted (no grass showing through at the joins).
	var y := cell.y * tile + tile / 2 - chunk_px.y
	var x0 := cell.x * tile + tile / 2 - chunk_px.x
	for x in range(x0, x0 + 2 * tile + 1):
		assert_true(image.get_pixel(x, y).a > 0.0, "gap at x=%d" % x)
	# Dirt and stone mix in a dithered band; stone and planks do not.
	var R2 := TerrainRenderer
	var mixed := {}
	for wx in range(0, 16):
		var u := (wx + 0.5) / 16.0
		for wy in 4:
			mixed[R2._pick(DIRT, R2.STONE, DIRT, R2.STONE, u, 0.5, wx, wy)] = true
	assert_true(mixed.has(DIRT) and mixed.has(R2.STONE) and not mixed.has(NONE), str(mixed))
	var last := R2.STONE
	for wx in range(0, 16):
		var t := R2._pick(R2.STONE, R2.PLANKS, R2.STONE, R2.PLANKS, (wx + 0.5) / 16.0, 0.5, wx, 0)
		assert_true(t == R2.STONE or t == R2.PLANKS)
		if last == R2.PLANKS:
			assert_eq(t, R2.PLANKS, "planks have one clean edge")
		last = t
	# Water still wins its half against a path.
	assert_eq(R2._pick(DIRT, W, DIRT, W, 0.9, 0.5, 0, 0), W)
	assert_eq(R2._pick(DIRT, W, DIRT, W, 0.1, 0.5, 0, 0), DIRT)


func test_loose_paths_fray_into_grass_but_planks_stay_straight() -> void:
	var R2 := TerrainRenderer
	for i in 200:
		var n := R2._edge_noise(i * 7 - 300, i * 13 - 500)
		assert_true(n >= -0.5 and n <= 0.5, "noise %f" % n)
	# Walk across the top edge of a straight east-west road at many x and
	# note where it starts: dirt frays (several rows), planks do not.
	for t: int in [DIRT, R2.PLANKS]:
		var starts := {}
		for wx in range(0, 160):
			for row in range(0, 16):
				var v := (row + 0.5) / 16.0      # NONE above (v=0), path below (v=1)
				if R2._pick(NONE, NONE, t, t, 0.5, v, wx, row) != NONE:
					starts[row] = true
					break
		if t == DIRT:
			assert_true(starts.size() >= 3, "dirt edge rows %s" % str(starts.keys()))
		else:
			assert_eq(starts.size(), 1, "planks edge rows %s" % str(starts.keys()))
