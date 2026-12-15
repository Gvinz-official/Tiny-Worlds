extends TestCase

const R := ObjectLayer.Result
const CENTRE := Vector2i(28, 28)      # inside the start island

var island: IslandState
var layer: ObjectLayer


func before_each() -> void:
	island = IslandState.create_new(1234)
	layer = ObjectLayer.new(island, Database.placeable)


func _obj(id: StringName, cell: Vector2i, rot: int = 0, variant: int = 0) -> PlacedObject:
	return PlacedObject.create(layer.next_uid(), id, cell, rot, variant)


func test_database_loads_all_placeables() -> void:
	var all := Database.all_placeables()
	assert_true(all.size() >= 14, "got %d" % all.size())
	for def in all:
		assert_eq(def.validate(), PackedStringArray(), String(def.id))
		assert_true(def.icon != null, "icon for %s" % def.id)
	for cat in PlaceableData.CATEGORIES:
		assert_false(Database.placeables_in(cat).is_empty(), "category %s empty" % cat)


func test_place_and_overlap() -> void:
	assert_eq(layer.add(_obj(&"oak", CENTRE)), R.OK)
	assert_eq(layer.add(_obj(&"rock", CENTRE)), R.OCCUPIED)
	assert_eq(layer.add(_obj(&"rock", CENTRE + Vector2i.RIGHT)), R.OK)
	assert_eq(layer.count(), 2)
	assert_true(layer.uid_at(CENTRE) != 0)


func test_multi_tile_footprint_and_bounds() -> void:
	assert_eq(layer.add(_obj(&"house", CENTRE)), R.OK)
	for y in 3:
		for x in 3:
			assert_true(layer.uid_at(CENTRE + Vector2i(x, y)) != 0)
	assert_eq(layer.add(_obj(&"well", CENTRE + Vector2i(2, 2))), R.OCCUPIED, "overlaps house corner")
	assert_eq(layer.add(_obj(&"well", Vector2i(2, 2))), R.NOT_LAND, "far outside the island")


func test_rotation_swaps_footprint() -> void:
	var bench := Database.placeable(&"bench")
	assert_eq(bench.footprint_for(0), Vector2i(2, 1))
	assert_eq(bench.footprint_for(1), Vector2i(1, 2))
	assert_eq(layer.add(_obj(&"bench", CENTRE, 1)), R.OK)
	assert_true(layer.uid_at(CENTRE + Vector2i(0, 1)) != 0)
	assert_eq(layer.uid_at(CENTRE + Vector2i(1, 0)), 0)


func test_update_moves_and_frees_old_cells() -> void:
	var o := _obj(&"oak", CENTRE)
	layer.add(o)
	assert_eq(layer.update(o.uid, CENTRE + Vector2i(3, 0), 0, 1), R.OK)
	assert_eq(layer.uid_at(CENTRE), 0)
	assert_eq(layer.uid_at(CENTRE + Vector2i(3, 0)), o.uid)
	assert_eq(layer.get_object(o.uid).variant, 1)
	# Moving onto itself (overlapping its own old cells) is allowed.
	var h := _obj(&"house", CENTRE + Vector2i(-6, -6))
	layer.add(h)
	assert_eq(layer.update(h.uid, CENTRE + Vector2i(-5, -6), 0, 0), R.OK)


func test_variant_and_rotation_wrap() -> void:
	var o := _obj(&"flowers", CENTRE, 0, 99)
	assert_eq(layer.add(o), R.OK)
	assert_eq(layer.get_object(o.uid).variant, 99 % 5)


func test_limit() -> void:
	layer.max_objects = 2
	assert_eq(layer.add(_obj(&"rock", CENTRE)), R.OK)
	assert_eq(layer.add(_obj(&"rock", CENTRE + Vector2i(1, 0))), R.OK)
	assert_eq(layer.add(_obj(&"rock", CENTRE + Vector2i(2, 0))), R.LIMIT)
	var first := layer.uid_at(CENTRE)
	assert_eq(layer.update(first, CENTRE + Vector2i(4, 0), 0, 0), R.OK, "moving is fine at the limit")


func test_player_blocks_only_solid_objects() -> void:
	layer.blocked_cells = func() -> Array[Vector2i]: return [CENTRE]
	assert_eq(layer.add(_obj(&"rock", CENTRE)), R.PLAYER_IN_WAY)
	assert_eq(layer.add(_obj(&"flowers", CENTRE)), R.OK, "flowers don't block")
	assert_false(layer.is_blocking(CENTRE))


func test_undo_redo_place_move_remove() -> void:
	var history := CommandHistory.new()
	var o := _obj(&"oak", CENTRE)
	assert_eq(history.run(CommandHistory.PlaceCommand.new(o), layer), R.OK)
	var moved := o.duplicate_object()
	moved.cell = CENTRE + Vector2i(2, 2)
	assert_eq(history.run(CommandHistory.ChangeCommand.new(o, moved), layer), R.OK)
	assert_eq(history.run(CommandHistory.RemoveCommand.new(moved), layer), R.OK)
	assert_eq(layer.count(), 0)

	assert_eq(history.undo(layer), R.OK)          # un-remove
	assert_eq(layer.uid_at(CENTRE + Vector2i(2, 2)), o.uid)
	assert_eq(history.undo(layer), R.OK)          # un-move
	assert_eq(layer.uid_at(CENTRE), o.uid)
	assert_eq(history.undo(layer), R.OK)          # un-place
	assert_eq(layer.count(), 0)
	assert_eq(history.undo(layer), R.NOTHING_TO_DO)

	assert_eq(history.redo(layer), R.OK)
	assert_eq(history.redo(layer), R.OK)
	assert_eq(layer.uid_at(CENTRE + Vector2i(2, 2)), o.uid)


func test_new_command_clears_redo() -> void:
	var history := CommandHistory.new()
	history.run(CommandHistory.PlaceCommand.new(_obj(&"rock", CENTRE)), layer)
	history.undo(layer)
	assert_true(history.can_redo())
	history.run(CommandHistory.PlaceCommand.new(_obj(&"rock", CENTRE + Vector2i.DOWN)), layer)
	assert_false(history.can_redo())


func test_blocked_undo_stays_in_history() -> void:
	var history := CommandHistory.new()
	var o := _obj(&"rock", CENTRE)
	history.run(CommandHistory.PlaceCommand.new(o), layer)
	history.run(CommandHistory.RemoveCommand.new(o), layer)
	layer.add(_obj(&"flowers", CENTRE))           # something else took the spot
	assert_eq(history.undo(layer), R.OCCUPIED)
	assert_true(history.can_undo(), "failed undo is kept for later")


func test_failed_command_is_not_recorded() -> void:
	var history := CommandHistory.new()
	assert_eq(history.run(CommandHistory.PlaceCommand.new(_obj(&"rock", Vector2i(0, 0))), layer), R.NOT_LAND)
	assert_false(history.can_undo())


func test_serialization_roundtrip_and_garbage() -> void:
	layer.add(_obj(&"house", CENTRE))
	layer.add(_obj(&"bench", CENTRE + Vector2i(4, 0), 1))
	var data: Array = JSON.parse_string(JSON.stringify(layer.to_array()))
	data.append({"uid": 99, "id": "no_such_thing", "x": 1, "y": 1, "r": 0, "v": 0})
	data.append("garbage")
	var other := ObjectLayer.new(island, Database.placeable)
	assert_eq(other.load_array(data), 2, "two entries skipped")
	assert_eq(other.count(), 2)
	assert_eq(other.uid_at(CENTRE + Vector2i(4, 1)), layer.uid_at(CENTRE + Vector2i(4, 1)))
	assert_true(other.next_uid() > 2, "uid counter continues after loaded ids")


func test_fence_pieces_connect_to_neighbours() -> void:
	var parent := Node2D.new()
	var view := ObjectsView.new(layer, parent, Database.placeable)
	var history := CommandHistory.new()
	var left := _obj(&"fence", CENTRE)
	assert_eq(layer.add(left), R.OK)
	var lone := view.sprite_of(left.uid)
	assert_eq(lone.frame, 0, "a lone post")
	var right := _obj(&"fence", CENTRE + Vector2i.RIGHT)
	assert_eq(history.run(CommandHistory.PlaceCommand.new(right), layer), R.OK)
	assert_eq(view.sprite_of(left.uid).frame, 2, "left now joins east")
	assert_eq(view.sprite_of(right.uid).frame, 8, "right joins west")
	var below := _obj(&"fence", CENTRE + Vector2i.DOWN)
	assert_eq(layer.add(below), R.OK)
	assert_eq(view.sprite_of(left.uid).frame, 2 | 4, "corner: east + south")
	assert_eq(view.sprite_of(below.uid).frame, 1, "joins north")
	assert_eq(layer.connection_mask(&"fence", CENTRE + Vector2i(1, 1)), 1 | 8,
			"a ghost in the gap would join north and west")
	# Other objects next to a fence do not join it.
	assert_eq(layer.add(_obj(&"rock", CENTRE + Vector2i.LEFT)), R.OK)
	assert_eq(view.sprite_of(left.uid).frame, 2 | 4)
	# Moving a piece away re-picks both the old and the new neighbours.
	assert_eq(layer.update(right.uid, CENTRE + Vector2i(5, 0), 0, 0), R.OK)
	assert_eq(view.sprite_of(left.uid).frame, 4)
	assert_eq(view.sprite_of(right.uid).frame, 0)
	# Undo puts it back and joins again.
	assert_eq(layer.update(right.uid, CENTRE + Vector2i.RIGHT, 0, 0), R.OK)
	assert_eq(history.undo(layer), R.OK, "undo the placement")
	assert_eq(view.sprite_of(left.uid).frame, 4, "east piece gone")
	assert_eq(history.redo(layer), R.OK)
	assert_eq(view.sprite_of(left.uid).frame, 2 | 4)
	assert_eq(Database.placeable(&"fence").look_count(), 1, "R has nothing to cycle")
	parent.free()
