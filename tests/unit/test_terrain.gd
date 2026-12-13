extends TestCase

const R := ObjectLayer.Result
const W := TerrainLayer.Type.WATER
const DIRT := TerrainLayer.Type.PATH_DIRT
const NONE := TerrainLayer.Type.NONE
const CENTRE := Vector2i(28, 28)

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
	assert_eq(brushes.size(), 7)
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
	# Middle of the pond is deep water; the bank above it is soil.
	var local := (CENTRE + Vector2i(1, 1)) * TerrainRenderer.TILE + Vector2i(8, 8) \
		- TerrainRenderer.chunk_of(CENTRE) * TerrainRenderer.CHUNK_PX
	var mid := image.get_pixelv(local)
	assert_true(mid.is_equal_approx(Palette.DEEP_WATER) or mid.is_equal_approx(Palette.LIGHT_WATER), str(mid))
	var allowed: Array[Color] = []
	for c: Variant in Palette.new().get_script().get_script_constant_map().values():
		if c is Color:
			allowed.append(c)
	for y in image.get_height():
		for x in image.get_width():
			var px := image.get_pixel(x, y)
			if px.a > 0.0:
				assert_true(allowed.any(func(a: Color) -> bool: return a.is_equal_approx(px)), "off-palette %s" % px)
				return
