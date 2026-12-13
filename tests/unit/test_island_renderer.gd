extends TestCase

var _palette := {}


func before_each() -> void:
	var script := load("res://scripts/art/palette.gd") as GDScript
	for value: Variant in script.get_script_constant_map().values():
		if value is Color:
			var col: Color = value
			_palette[col.to_rgba32()] = true


func test_render_kinds_match_island_shape() -> void:
	var state := IslandState.create_new(3)
	var renderer := IslandRenderer.new()
	var result := renderer.render(state)
	var centre := Vector2i(28, 28) * IslandRenderer.TILE + Vector2i(8, 8)
	assert_eq(renderer.kind_at(centre), IslandRenderer.Kind.LAND)
	assert_eq(renderer.kind_at(Vector2i(0, 0)), IslandRenderer.Kind.EMPTY)
	# Directly below the island's bottom edge there is cliff, then underside.
	var below := Vector2i(centre.x, (state.land_rect().end.y) * IslandRenderer.TILE + 4)
	var k := renderer.kind_at(below)
	assert_true(k == IslandRenderer.Kind.CLIFF or k == IslandRenderer.Kind.UNDER, "got kind %d" % k)
	assert_eq(result.origin, Vector2i(16, 16) * IslandRenderer.TILE - Vector2i(2, 2))


func test_output_is_palette_locked_and_crisp() -> void:
	var result := IslandRenderer.new().render(IslandState.create_new(11))
	var img := result.image
	var bad := 0
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var c := img.get_pixel(x, y)
			if c.a8 == 0:
				continue
			if c.a8 != 255 or not _palette.has(c.to_rgba32()):
				bad += 1
	assert_eq(bad, 0, "pixels outside palette or semi-transparent")
